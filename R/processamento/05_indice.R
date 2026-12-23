# ==============================================================================
# Base do índice: um domicílio por linha, todos os anos empilhados
# ==============================================================================

# Regiões, cor e períodos na forma numérica usada nos gráficos, modelos e painel
.REGIAO <- c(AC = 1L, AP = 1L, AM = 1L, PA = 1L, RO = 1L, RR = 1L, TO = 1L,
             AL = 2L, BA = 2L, CE = 2L, MA = 2L, PB = 2L, PE = 2L, PI = 2L, RN = 2L, SE = 2L,
             ES = 3L, MG = 3L, RJ = 3L, SP = 3L,
             PR = 4L, RS = 4L, SC = 4L,
             DF = 5L, GO = 5L, MS = 5L, MT = 5L)

.COR <- c(Br = 1L, Pr = 2L, Pd = 3L, Am = 4L, In = 5L, Nd = 9L)

# Arranjo do domicílio: dezena = tipo, unidade = sexo da pessoa de referência (1 = homem,
# 2 = mulher). Sem cônjuge nem filhos, separa quem mora sozinho (3) de quem mora com
# parentes ou não parentes (5). Pensionista e empregado doméstico não contam como companhia
.arranjo <- function(arranjo_familiar, pessoas_fam) {
  tipo <- c(SS = 1L, SN = 2L, NN = 3L, NS = 4L)[substr(arranjo_familiar, 2, 3)]
  tipo <- fifelse(tipo == 3L & pessoas_fam > 1, 5L, unname(tipo))
  tipo * 10L + fifelse(substr(arranjo_familiar, 1, 1) == 'H', 1L, 2L)
}

.INICIO_PERIODO <- c(1981, 1995, 2003, 2008, 2015, 2019)

# Rótulos dos códigos. O último período termina no ano mais recente da base
.rotulos <- function(ultimo_ano) {
  fim <- c(1993, 2002, 2007, 2014, 2018, ultimo_ano)
  list(
    sexo_dec    = c('1' = 'Homem', '2' = 'Mulher'),
    arranjo_dec = c('1' = 'Casal Com', '2' = 'Casal Sem', '3' = 'Unipessoal', '4' = 'Monoparental', '5' = 'Outros'),
    setor_dec   = c('1' = 'Urbano', '2' = 'Rural'),
    area_dec    = c('1' = 'Reg. Metropolitana', '2' = 'Resto da UF'),
    regiao      = c('1' = 'Norte', '2' = 'Nordeste', '3' = 'Sudeste', '4' = 'Sul', '5' = 'Centro-Oeste'),
    raca        = c('1' = 'Branco', '2' = 'Preto', '3' = 'Pardo', '4' = 'Amarelo', '5' = 'Indígena', '9' = 'Não definido'),
    periodo     = stats::setNames(paste0(.INICIO_PERIODO, '\u2013', fim), 1:6),
    arranjo_full = c('11' = 'Casal Com: Homem',    '12' = 'Casal Com: Mulher',
                     '21' = 'Casal Sem: Homem',    '22' = 'Casal Sem: Mulher',
                     '31' = 'Unipessoal: Homem',   '32' = 'Unipessoal: Mulher',
                     '41' = 'Monoparental: Homem', '42' = 'Monoparental: Mulher',
                     '51' = 'Outros: Homem',       '52' = 'Outros: Mulher')
  )
}

# Um ano: indicadores, score, situação de pobreza em cada corte e renda real
.indice_do_ano <- function(arquivo, ks) {
  d <- aggcalc_pnad(rowcalc_pnad(arrow::read_parquet(arquivo)))
  a <- d$ano[1]
  
  # A folga evita que um score igual ao corte fique de fora por arredondamento
  for (k in ks) d[, paste0('pobre_k', k * 100) := as.integer(score >= k - 1e-9)]
  
  # Renda como múltiplo da linha: NP = duas linhas ou mais, VP = de uma a duas,
  # PB = de meia a uma, EP = menos de meia. Pobre de renda = PB ou EP
  vezes <- d$rpc / .linha_renda(a)
  d[, `:=`(
    multiplicador = .fator_real(a),
    rpc_real      = rpc * .fator_real(a),
    linha_real    = .linha_renda_real(),
    NP = vezes >= 2,
    VP = vezes >= 1   & vezes < 2,
    PB = vezes >= 0.5 & vezes < 1,
    EP = vezes < 0.5
  )][]
}

# Calcula o MPI-LA de todos os anos disponíveis e grava a base e os rótulos
#   input_dir: pasta com os arquivos anuais filtrados
#   output_file, dict_file: onde gravar a base (.parquet) e os rótulos (.rds)
#   ks: cortes de pobreza; anos: NULL usa todos; nucleos: anos calculados ao mesmo tempo
# Devolve: lista com a base (mpi_pnad) e os rótulos (dicts)
create_mpi <- function(input_dir, output_file, dict_file,
                       ks = c(0.10, 0.20, 0.25, 0.33, 0.40, 0.50), anos = NULL, nucleos = 3) {
  
  arquivos <- list.files(input_dir, pattern = '^pnadc?_\\d{4}_filtered\\.parquet$', full.names = TRUE)
  ano_arq  <- as.integer(stringr::str_extract(basename(arquivos), '\\d{4}'))
  if (!is.null(anos)) arquivos <- arquivos[ano_arq %in% anos]
  if (length(arquivos) == 0) stop('Nenhum arquivo anual encontrado em ', input_dir)
  
  plano_anterior <- future::plan(future::multisession, workers = min(nucleos, length(arquivos)))
  on.exit(future::plan(plano_anterior), add = TRUE)
  base <- furrr::future_map(arquivos, .indice_do_ano, ks = ks,
                            .options = furrr::furrr_options(packages = 'data.table')) |>
    data.table::rbindlist()
  
  base[, `:=`(
    sexo_dec    = fifelse(substr(arranjo_familiar, 1, 1) == 'H', 1L, 2L),
    arranjo_full = .arranjo(arranjo_familiar, pessoas_fam),
    setor_dec   = fifelse(setor == 'U', 1L, 2L),
    area_dec    = fifelse(area == 'RM', 1L, 2L),
    regiao      = .REGIAO[uf],
    raca        = .COR[raca],
    periodo     = findInterval(ano, .INICIO_PERIODO)
  )]
  
  colunas <- c('ano', 'periodo', 'regiao', 'uf', 'setor_dec', 'area_dec',
               'domicilioid', 'psu', 'strata', 'peso',
               'pessoas_dom', 'pessoas_fam', 'arranjo_full', 'agregados',
               'sexo_dec', 'raca', 'idade', 'escol',
               names(.w_pnad), 'score', paste0('pobre_k', ks * 100),
               'rpc', 'multiplicador', 'rpc_real', 'linha_real', 'NP', 'VP', 'PB', 'EP')
  base <- base[, ..colunas]
  data.table::setkey(base, ano, periodo, regiao, uf, setor_dec, area_dec, sexo_dec, raca, arranjo_full)
  
  rotulos <- .rotulos(max(base$ano))
  arrow::write_parquet(base, output_file)
  saveRDS(rotulos, dict_file)
  invisible(list(mpi_pnad = base, dicts = rotulos))
}
