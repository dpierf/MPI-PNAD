# ==============================================================================
# MPI_PNAD - Funções e tabelas comuns
#
# Reúne o que é usado por mais de um script:
#   1. Tabelas de referência (salário mínimo, pesos, UFs)
#   2. Dicionário do MPI-LA: variáveis e códigos de cada ano
#   3. Leitura e recodificação
#   4. Regras compartilhadas pelas três fases da pesquisa
#
# O gabarito das regras é a aba 'MPI-LA final' de auditoria/dicionarios_x_codigo.xlsx
# ==============================================================================


# 1. TABELAS DE REFERÊNCIA -----------------------------------------------------

# Salário mínimo nominal: setembro (1981-2015) e valor do ano (2016-2025)
.sm_pnad <- data.table::data.table(
  ano   = 1981:2025,
  valor = as.double(c(
    8464.80, 16608, 34776, 97176, 333120, 804, 2400, 18960, 249.48, 6056.31,
    42000, 522186.90, 9606, 70, 100, 112, 120, 130, 136, 151, 180, 200, 240,
    260, 300, 350, 380, 415, 465, 510, 545, 622, 678, 724, 788,
    880, 937, 954, 998, 1045, 1100, 1212, 1320, 1412, 1518
  ))
)

# IPCA mensal (BCB, série 433), completado sozinho a cada ano novo por atualizar_ipca()
.ipca <- (function(x) stats::setNames(cumprod(1 + x$variacao / 100), x$mes))(
  data.table::fread(here::here('config', 'ipca.csv'), colClasses = c(mes = 'character'))
)

# Valores reais são sempre a preços deste mês. Mudá-lo não altera quem é pobre
.PRECOS_DE <- '2025-12'

# Mês de referência da renda: setembro na PNAD anual, julho na PNAD Contínua
.mes_referencia <- function(ano) paste0(ano, ifelse(ano <= 2015, '-09', '-07'))

# Quantas unidades da moeda de cada ano valem um real
.moeda <- function(ano) {
  data.table::fcase(ano <= 1985, 2.75e12,  # cruzeiro
                    ano <= 1988, 2.75e9,   # cruzado
                    ano <= 1992, 2.75e6,   # cruzado novo e cruzeiro
                    ano == 1993, 2750,     # cruzeiro real
                    ano >= 1994, 1)        # real
}

# Leva um valor da época a reais de .PRECOS_DE: conversão da moeda x inflação
.fator_real <- function(ano) {
  indice <- .ipca[.mes_referencia(ano)]
  if (anyNA(indice)) stop('Falta o IPCA de ', paste(ano[is.na(indice)], collapse = ', '), ' em config/ipca.csv', call. = FALSE)
  unname(.ipca[[.PRECOS_DE]] / indice) / .moeda(ano)
}

# Período de referência da linha de renda. Em 2012-2019 o salário mínimo real ficou quase
# estável; a média evita depender de um único ano
.periodo_linha <- 2012:2019

# Pesos dos indicadores. O lixo (B4) divide com os outros três serviços os mesmos 2/9
.w_pnad <- c(
  D1 = 2/27, D2 = 2/27, D3 = 2/27,
  B1 = 1/18, B2 = 1/18, B3 = 1/18, B4 = 1/18,
  V1 = 4/27, V2 = 2/27,
  E1 = 2/27, E2 = 2/27, E3 = 2/27,
  P1 = 2/27, P2 = 1/27
)

# Indicadores de cada dimensão
.DIMENSOES <- list(moradia = c('D1', 'D2', 'D3'), servicos = c('B1', 'B2', 'B3', 'B4'), padrao = c('V1', 'V2'),
                   educacao = c('E1', 'E2', 'E3'), protecao = c('P1', 'P2'))

# Códigos de UF: próprios da PNAD até 1990, e os do IBGE a partir de 1992
.uf_pnad_antiga <- c(
  '71' = 'RO', '72' = 'AC', '73' = 'AM', '74' = 'RR', '75' = 'PA', '76' = 'AP',
  '51' = 'MA', '52' = 'PI', '53' = 'CE', '54' = 'RN', '55' = 'PB', '56' = 'PE',
  '57' = 'AL', '58' = 'SE', '59' = 'BA', '60' = 'BA',
  '41' = 'MG', '42' = 'MG', '44' = 'MG', '43' = 'ES',
  stats::setNames(rep('RJ', 4), 11:14), stats::setNames(rep('SP', 10), 20:29),
  '30' = 'PR', '31' = 'PR', '37' = 'PR', '32' = 'SC', stats::setNames(rep('RS', 3), 33:35),
  '81' = 'MS', '82' = 'MT', '83' = 'GO', '61' = 'DF'
)

.uf_ibge <- c(
  '11' = 'RO', '12' = 'AC', '13' = 'AM', '14' = 'RR', '15' = 'PA', '16' = 'AP', '17' = 'TO',
  '21' = 'MA', '22' = 'PI', '23' = 'CE', '24' = 'RN', '25' = 'PB', '26' = 'PE', '27' = 'AL',
  '28' = 'SE', '29' = 'BA', '31' = 'MG', '32' = 'ES', '33' = 'RJ', '35' = 'SP',
  '41' = 'PR', '42' = 'SC', '43' = 'RS', '50' = 'MS', '51' = 'MT', '52' = 'GO', '53' = 'DF'
)


# 2. DICIONÁRIO DO MPI-LA ------------------------------------------------------

# Variáveis (v) e códigos (k) de um ano. O IBGE muda nomes e códigos entre os anos:
# toda mudança deve ser feita aqui, e só aqui.
.dicionario <- function(ano) {
  if (ano %in% 1981:1990) return(.dicionario_1981_1990(ano))
  if (ano %in% 1992:2015) return(.dicionario_1992_2015(ano))
  if (ano >= 2016)        return(.dicionario_pnadc(ano))
  stop('Ano sem PNAD: ', ano)
}

.dicionario_1981_1990 <- function(ano) {
  v <- c(
    peso = if (ano == 1990) 'v1091' else 'v9981',
    uf = 'v0010', situacao = 'v0003', tipo_area = 'v0005', pessoas = 'v0107',
    cond_dom = 'v0305', sexo = 'v0303', idade = 'v0805',
    cor = if (ano == 1982) 'v6302' else if (ano == 1986) 'v2201' else if (ano >= 1987) 'v0304' else NA,
    parede = 'v0203', telhado = 'v0205', comodos = 'v0211', posse = 'v0212',
    agua = 'v0206', esgoto = 'v0207', uso_banheiro = 'v0208', luz = 'v0210', lixo = 'v0209',
    renda = 'v0410', geladeira = 'v0216',
    frequenta = 'v0314', estudo = 'v0318',
    atividade = 'v0501', posicao = 'v0505',
    contribui = 'v0511', aposentado = 'v5280', pensionista = 'v5281'
  )
  k <- list(
    uf = .uf_pnad_antiga, urbano = c(1, 3), metropole = 1, sexo = c('1' = 'H', '3' = 'M'),
    # 1982 e 1986 têm códigos próprios; não há cor em 1981, 1983, 1984 e 1985
    cor = if (ano == 1982) c('1' = 'Br', '3' = 'Pr', '5' = 'Pd', '7' = 'Am')
          else             c('2' = 'Br', '4' = 'Pr', '6' = 'Pd', '8' = 'Am'),
    conjuge = 2, filho = 3, nao_parente = 5:8, fora_da_renda = 6:8,
    parede = c(4, 6, 8), telhado = c(7, 8), posse = c(6, 8),
    luz = 3, lixo = c(2, 4, 6, 8), sem_geladeira = 3,
    renda_ignorada = if (ano <= 1984) 9999999 else 999999999,
    fora_da_escola = 0, frequencia_ignorada = 99,  # aqui, 9 é supletivo de 1º grau
    # 1 = sem instrução ... 9 = 8 anos; 10 = 9 a 11 anos e 11 = 12 ou mais (vale o piso da faixa)
    estudo = stats::setNames(c(0:8, 9, 12), 1:11), entrada = 7, minimo = c(adulto = 8, idoso = 4),
    contribui = 1, aposentado = 1, pensionista = 2
  )
  list(v = v, k = k)
}

.dicionario_1992_2015 <- function(ano) {
  v <- c(
    peso = 'v4729',
    uf = 'uf', situacao = 'v4105', tipo_area = 'v4107', pessoas = 'v0105',
    cond_dom = 'v0401', sexo = 'v0302', idade = 'v8005', cor = 'v0404',
    parede = 'v0203', telhado = 'v0204', comodos = 'v0205', posse = 'v0207',
    agua_interna = 'v0211', agua = 'v0212', agua_rede = 'v0213', agua_poco = 'v0214',
    banheiro = 'v0215', uso_banheiro = 'v0216', esgoto = 'v0217', luz = 'v0219', lixo = 'v0218',
    renda = 'v4614', geladeira = 'v0228', maquina = 'v0230',
    frequenta = 'v0602', estudo = if (ano <= 2006) 'v4703' else 'v4803',
    # Em 2001, as variáveis derivadas de trabalho têm outros nomes
    atividade  = if (ano == 2001) 'v4754' else 'v4704',
    ocupacao   = if (ano == 2001) 'v4755' else if (ano <= 2006) 'v4705' else 'v4805',
    posicao    = if (ano == 2001) 'v4756' else 'v4706',
    contribui  = if (ano == 2001) 'v4761' else 'v4711',
    aposentado = 'v9122', pensionista = 'v9123'
  )
  k <- list(
    uf = .uf_ibge, urbano = 1:3, metropole = 1, sexo = c('2' = 'H', '4' = 'M'),
    # Atenção: em 1992 o IBGE inverteu parda e amarela em relação aos anos anteriores
    cor = c('2' = 'Br', '4' = 'Pr', '6' = 'Am', '8' = 'Pd', '0' = 'In'),
    conjuge = 2, filho = 3, nao_parente = 5:8, fora_da_renda = 6:8,
    parede = 3:6, telhado = 5:7, posse = 4:6,
    luz = 2:5, lixo = 3:6, sem_geladeira = 6, sem_maquina = 4,
    renda_ignorada = 999999999999,
    fora_da_escola = 4, frequencia_ignorada = 9,
    estudo = stats::setNames(0:15, 1:16), entrada = 7, minimo = c(adulto = 8, idoso = 4),
    contribui = 1, aposentado = 2, pensionista = 1
  )
  list(v = v, k = k)
}

.dicionario_pnadc <- function(ano) {
  v <- c(
    peso = 'v1032',
    uf = 'uf', situacao = 'v1022', tipo_area = 'v1023', pessoas = 'v2001',
    cond_dom = 'v2005', sexo = 'v2007', idade = 'v2009', cor = 'v2010',
    parede = 's01002', telhado = 's01003', comodos = 's01005', posse = 's01017',
    agua = 's01007', agua_interna = 's01010',
    banheiros = if (ano == 2016) 's01011' else 's01011a',
    esgoto    = if (ano <= 2018) 's01012' else 's01012a',
    luz = 's01014', lixo = 's01013',
    renda = 'vd5007', geladeira = 's01023', maquina = 's01024',
    frequenta = 'v3002', estudo = 'vd3005',
    atividade = 'vd4001', ocupacao = 'vd4002', posicao = 'v4012',
    contribui = 'vd4012', aposentado = 'v5004a'
  )
  k <- list(
    uf = .uf_ibge, urbano = 1, metropole = 1:2, sexo = c('1' = 'H', '2' = 'M'),
    cor = c('1' = 'Br', '2' = 'Pr', '3' = 'Am', '4' = 'Pd', '5' = 'In'),
    # Enteado (6) conta como filho; não parente = agregado, convivente, pensionista e empregado
    conjuge = 2:3, filho = 4:6, nao_parente = 15:19, fora_da_renda = 17:19,
    parede = c(3, 5, 6), telhado = 6, posse = 4:7,
    luz = 2, lixo = 3:6, sem_geladeira = 3, sem_maquina = 2,
    # Em 2016-2018, o código 2 junta fossa séptica e rudimentar: adequado no urbano e
    # privação no rural (ver o descritivo metodológico)
    esgoto_urbano = if (ano <= 2018) 3:5 else 4:7,
    esgoto_rural  = if (ano <= 2018) 2:5 else 4:7,
    renda_ignorada = numeric(0),
    fora_da_escola = 2, frequencia_ignorada = 9,
    # Anos de estudo no padrão de 9 anos do ensino fundamental, com entrada aos 6
    estudo = stats::setNames(0:16, 0:16), entrada = 6, minimo = c(adulto = 9, idoso = 5),
    contribui = 1, aposentado = 1
  )
  list(v = v, k = k)
}


# 3. LEITURA E RECODIFICAÇÃO ---------------------------------------------------

# Tipo de pesquisa, informado ou deduzido do ano
.tipo_pesquisa <- function(anos, type = NULL) {
  if (!is.null(type)) return(match.arg(type, c('anual', 'continua')))
  if (max(anos, na.rm = TRUE) >= 2016) 'continua' else 'anual'
}

# Coluna como número. Uma coluna ausente interrompe: se virasse 'sem valor' em silêncio,
# o indicador sairia errado sem ninguém perceber.
.coluna <- function(dt, nome) {
  if (!nome %in% names(dt)) {
    stop('Coluna ausente: ', nome, ' (ano ', paste(unique(dt[['ano']]), collapse = ', '), ')', call. = FALSE)
  }
  x <- dt[[nome]]
  if (is.numeric(x)) as.double(x) else suppressWarnings(as.double(as.character(x)))
}

# Troca código por rótulo ou valor, com um vetor c(codigo = resultado)
.traduzir <- function(x, tabela, padrao = NA) {
  y <- unname(tabela[match(x, as.double(names(tabela)))])
  if (!is.na(padrao)) y[is.na(y)] <- padrao
  y
}

# 1 se o código indica privação, 0 se não, NA se não há resposta (vazio, 9 ou 99)
.privado <- function(x, codigos, ignorados = c(9, 99)) {
  data.table::fifelse(is.na(x) | x %in% ignorados, NA_real_, as.double(x %in% codigos))
}

# 1 se alguma das respostas indica privação; NA só quando nenhuma foi dada
.alguma <- function(...) {
  x <- do.call(cbind, list(...))
  data.table::fifelse(rowSums(!is.na(x)) == 0, NA_real_, as.double(rowSums(x == 1, na.rm = TRUE) > 0))
}

# Idade em anos. Até 2000, parte dos muito idosos tem o ano de nascimento (884 = 1884)
.idade <- function(x, ano) {
  data.table::fcase(x %between% c(850, 998), ano - (x + 1000),
                    x <= 130,                as.double(x))
}

# Pessoas do CEM cujo código do domicílio perdeu dígitos (1993: '3.2003e+10') são
# religadas ao domicílio por UF, controle e série
.religar_domicilios <- function(pes, dom) {
  chaves <- c('uf', 'v0102', 'v0103')
  soltas <- which(!as.character(pes$domicilioid) %in% as.character(dom$domicilioid))
  if (length(soltas) == 0 || !all(chaves %in% intersect(names(pes), names(dom)))) return(pes)

  certo <- dom[pes[soltas, ..chaves], on = chaves, mult = 'first']$domicilioid
  novo  <- as.character(pes$domicilioid)
  novo[soltas] <- data.table::fifelse(is.na(certo), novo[soltas], as.character(certo))
  message('  ', length(soltas), ' pessoas religadas ao domicilio por UF, controle e serie')
  pes[, domicilioid := bit64::as.integer64(novo)][]
}


# 4. REGRAS COMPARTILHADAS -----------------------------------------------------

# Linha de renda per capita, em moeda da época: metade do salário mínimo real médio do
# período de referência. É a mesma em termos reais em todos os anos (R$ 684 de dez/2025)
.linha_renda_real <- function(periodo = .periodo_linha) {
  minimo <- .sm_pnad$valor[match(periodo, .sm_pnad$ano)]
  0.5 * mean(minimo * .fator_real(periodo))
}

.linha_renda <- function(ano) .linha_renda_real() / .fator_real(ano)

# Indicadores individuais iguais em todos os anos. 'estudo' = anos de estudo completos
.educacao <- function(idade, frequenta, estudo, k) {
  crianca <- idade %in% 6:17
  adulto  <- idade %in% 20:59
  idoso   <- !is.na(idade) & idade >= 60
  abaixo  <- !is.na(estudo) & estudo < data.table::fifelse(idoso, k$minimo[['idoso']], k$minimo[['adulto']])
  atraso  <- idade - k$entrada - estudo
  list(
    E1 = data.table::fifelse(crianca, .privado(frequenta, k$fora_da_escola, k$frequencia_ignorada), 0),
    E2 = data.table::fifelse(crianca, as.double(!is.na(atraso) & atraso > 2), 0),
    # NA fora da faixa etária: o domicílio só é privado se NENHUM adulto atingiu o mínimo
    E3 = data.table::fifelse(adulto | idoso, as.double(abaixo), NA_real_)
  )
}

# Junta os moradores: 'alguém' (E1, E2, P1) ou 'ninguém' (E3, P2)
.alguem  <- function(privados, validos) data.table::fifelse(validos == 0, NA_real_, as.double(privados > 0))
.ninguem <- function(privados, validos, vazio) data.table::fifelse(validos == 0, vazio, as.double(privados == validos))
