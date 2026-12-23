# ==============================================================================
# Consulta às fontes: arquivos do IBGE, dicionário da PNAD Contínua e IPCA
#
# O IBGE muda códigos entre os anos. Em 1992, por exemplo, inverteu 'parda' e 'amarela'.
# conferir_dicionario() compara o dicionário do ano novo com o do ano anterior, só nas
# variáveis usadas no índice, e interrompe a coleta se algo tiver mudado.
# ==============================================================================

URL_VISITA1 <- paste0('https://ftp.ibge.gov.br/Trabalho_e_Rendimento/',
                      'Pesquisa_Nacional_por_Amostra_de_Domicilios_continua/Anual/Microdados/Visita/Visita_1/')


# --- Arquivos -----------------------------------------------------------------

# Nomes dos arquivos de uma pasta do IBGE ('Dados' ou 'Documentacao')
listar_ibge <- function(pasta, espera = 20) {
  opcoes <- options(timeout = espera)
  on.exit(options(opcoes), add = TRUE)
  pagina <- tempfile()
  ok <- tryCatch(download.file(paste0(URL_VISITA1, pasta, '/'), pagina, quiet = TRUE) == 0,
                 error = function(e) FALSE, warning = function(w) FALSE)
  if (!ok) stop('o servidor de arquivos do IBGE não respondeu', call. = FALSE)
  html <- paste(readLines(pagina, warn = FALSE), collapse = ' ')
  utils::URLdecode(gsub('href="|"', '', regmatches(html, gregexpr('href="[^"?/][^"/]*"', html))[[1]]))
}

# O arquivo mais recente de um ano. O nome termina com a data de divulgação (AAAAMMDD)
mais_recente <- function(nomes, padrao) {
  nomes <- grep(padrao, nomes, value = TRUE)
  if (length(nomes) == 0) return(NULL)
  nomes[order(sub('.*_(\\d{8})\\.\\w+$', '\\1', nomes), grepl('\\.xlsx$', nomes), decreasing = TRUE)][1]
}

arquivo_local <- function(pasta, padrao) {
  nome <- mais_recente(list.files(pasta), padrao)
  if (is.null(nome)) NULL else file.path(pasta, nome)
}

padrao_dados      <- function(ano) paste0('^PNADC_', ano, '_visita1.*\\.zip$')
padrao_input      <- function(ano) paste0('^input_PNADC_', ano, '_visita1.*\\.txt$')
padrao_dicionario <- function(ano) paste0('^dicionario_PNADC_microdados_', ano, '_visita1.*\\.xlsx?$')

baixar_dicionario <- function(ano, pasta) {
  nome <- mais_recente(listar_ibge('Documentacao'), padrao_dicionario(ano))
  if (is.null(nome)) stop('o IBGE ainda não publicou o dicionário de ', ano, call. = FALSE)
  fs::dir_create(pasta)
  opcoes <- options(timeout = 300)
  on.exit(options(opcoes), add = TRUE)
  download.file(paste0(URL_VISITA1, 'Documentacao/', nome), file.path(pasta, nome), mode = 'wb', quiet = TRUE)
  file.path(pasta, nome)
}

# Anos que o IBGE relançou depois da versão guardada no computador
anos_relancados <- function(pasta) {
  no_ibge <- listar_ibge('Dados')
  locais  <- list.files(pasta, padrao_dados('\\d{4}'))
  anos    <- as.integer(unique(stringr::str_extract(locais, '\\d{4}')))
  data_de <- function(nome) as.integer(stringr::str_extract(nome, '\\d{8}(?=\\.zip$)'))
  Filter(function(a) {
    novo  <- mais_recente(no_ibge, padrao_dados(a))
    velho <- mais_recente(locais,  padrao_dados(a))
    !is.null(novo) && isTRUE(data_de(novo) > data_de(velho))
  }, anos)
}


# --- Dicionário ---------------------------------------------------------------

# Lê a planilha do IBGE: lista com a pergunta e os códigos de cada variável
ler_dicionario_ibge <- function(arquivo) {
  d <- suppressMessages(readxl::read_excel(arquivo, col_names = FALSE, col_types = 'text', .name_repair = 'minimal'))
  d <- as.data.frame(d)[, 1:7]
  names(d) <- c('posicao', 'tamanho', 'variavel', 'quesito', 'pergunta', 'codigo', 'categoria')
  d[] <- lapply(d, function(x) trimws(gsub('\\s+', ' ', ifelse(is.na(x), '', x))))

  inicio <- grepl('^\\d+(\\.0)?$', d$posicao) & grepl('^[A-Za-z]\\w*$', d$variavel)
  bloco  <- cumsum(inicio)
  usar   <- bloco > 0
  lapply(split(d[usar, ], factor(tolower(d$variavel[inicio])[bloco[usar]], levels = unique(tolower(d$variavel[inicio])))), function(b) {
    k <- b[b$codigo != '' | b$categoria != '', ]
    codigo <- sub('^0+(?=\\d)', '', sub('\\.0$', '', k$codigo), perl = TRUE)
    list(pergunta = b$pergunta[1], codigos = stats::setNames(k$categoria, codigo))
  })
}

.sem_acento <- function(x) {
  x <- gsub('\\([^)]*\\)', ' ', x)  # o que está entre parênteses é detalhe
  trimws(gsub('[^a-z0-9]+', ' ', tolower(iconv(x, 'UTF-8', 'ASCII//TRANSLIT', sub = ''))))
}

# Mesma ideia escrita de outro jeito ('Sim' e 'Sim, está frequentando')
.texto_equivalente <- function(a, b) {
  a <- .sem_acento(a); b <- .sem_acento(b)
  iguais <- a == b
  contem <- nzchar(a) & nzchar(b) & (startsWith(a, b) | startsWith(b, a))
  perto  <- diag(as.matrix(utils::adist(a, b))) / pmax(nchar(a), nchar(b), 1) < 0.25
  iguais | contem | perto
}

# Compara uma variável em dois anos. Devolve NULL se nada mudou
.comparar_variavel <- function(uso, antes, depois, nome_antes, nome_depois) {
  linha <- function(gravidade, mudanca, a = '', d = '') {
    data.frame(uso = uso, variavel = toupper(nome_depois), gravidade, mudanca, antes = a, depois = d)
  }
  if (is.null(depois)) return(linha('BLOQUEIO', 'variável ausente no dicionário novo'))
  if (is.null(antes))  return(linha('BLOQUEIO', 'variável sem referência no ano anterior'))

  r <- NULL
  if (nome_antes != nome_depois) r <- rbind(r, linha('BLOQUEIO', 'variável trocada', toupper(nome_antes), toupper(nome_depois)))
  if (!.texto_equivalente(antes$pergunta, depois$pergunta)) r <- rbind(r, linha('AVISO', 'texto da pergunta', antes$pergunta, depois$pergunta))

  for (k in union(names(antes$codigos), names(depois$codigos))) {
    a <- antes$codigos[match(k, names(antes$codigos))]
    d <- depois$codigos[match(k, names(depois$codigos))]
    rotulo <- function(x) if (is.na(x)) '(não existe)' else paste(k, '=', x)
    if (is.na(a) || is.na(d)) {
      r <- rbind(r, linha('BLOQUEIO', 'código criado ou extinto', rotulo(a), rotulo(d)))
    } else if (!.texto_equivalente(a, d)) {
      r <- rbind(r, linha('BLOQUEIO', 'código com outro significado', rotulo(a), rotulo(d)))
    } else if (.sem_acento(a) != .sem_acento(d)) {
      r <- rbind(r, linha('AVISO', 'texto do código', rotulo(a), rotulo(d)))
    }
  }
  r
}

# Compara os dicionários de dois anos nas variáveis usadas no índice
comparar_dicionarios <- function(novo, referencia, ano_novo, ano_ref) {
  amostra <- c(upa = 'upa', domicilio = 'v1008', painel = 'v1014', estrato = 'estrato')
  v_novo  <- c(.dicionario(ano_novo)$v, amostra)
  v_ref   <- c(.dicionario(ano_ref)$v,  amostra)
  r <- lapply(names(v_novo), function(uso) {
    .comparar_variavel(uso, referencia[[v_ref[[uso]]]], novo[[v_novo[[uso]]]], v_ref[[uso]], v_novo[[uso]])
  })
  r <- do.call(rbind, r)
  if (is.null(r)) data.frame(uso = character(), variavel = character(), gravidade = character()) else r
}

# Confere o ano com o anterior mais próximo que tenha dicionário no computador
conferir_dicionario <- function(ano, pasta, aceito = FALSE, pasta_log = NULL) {
  novo <- arquivo_local(pasta, padrao_dicionario(ano))
  if (is.null(novo)) {
    novo <- tryCatch(baixar_dicionario(ano, pasta), error = function(e) {
      stop('Dicionário de ', ano, ' não encontrado: ', conditionMessage(e),
           '. Baixe-o do site do IBGE e coloque em ', pasta, call. = FALSE)
    })
  }
  anteriores <- as.integer(stringr::str_extract(list.files(pasta, padrao_dicionario('\\d{4}')), '\\d{4}'))
  ano_ref    <- suppressWarnings(max(anteriores[anteriores < ano]))
  if (!is.finite(ano_ref)) return('sem ano anterior para comparar')

  dif <- comparar_dicionarios(ler_dicionario_ibge(novo),
                              ler_dicionario_ibge(arquivo_local(pasta, padrao_dicionario(ano_ref))), ano, ano_ref)
  if (!is.null(pasta_log) && nrow(dif) > 0) {
    data.table::fwrite(dif, file.path(pasta_log, paste0('dicionario_', ano, '.csv')), sep = ';', bom = TRUE)
  }
  n <- sum(dif$gravidade == 'BLOQUEIO')
  if (n > 0 && !aceito) {
    stop('O dicionário de ', ano, ' tem ', n, ' mudança(s) em relação a ', ano_ref, ' que afeta(m) o índice: ',
         paste(unique(paste0(dif$variavel, ' (', dif$mudanca, ')')[dif$gravidade == 'BLOQUEIO']), collapse = '; '),
         '. Veja dicionario_', ano, '.csv na pasta do relatório, ajuste .dicionario() em comum.R se preciso e ',
         'inclua o ano em dicionario_conferido', call. = FALSE)
  }
  paste0('dicionário de ', ano, ' conferido com ', ano_ref, ': ', n, ' mudança(s) relevante(s), ',
         nrow(dif) - n, ' de texto', if (n > 0) ' (aceitas na configuração)')
}


# --- IPCA ---------------------------------------------------------------------

# Completa config/ipca.csv (Banco Central, série 433) até o mês de que os anos precisam.
# Os meses já gravados não mudam. Devolve TRUE se algo foi acrescentado
atualizar_ipca <- function(anos, arquivo = here::here('config', 'ipca.csv')) {
  atual  <- data.table::fread(arquivo, colClasses = c(mes = 'character'))
  faltam <- setdiff(.mes_referencia(anos), atual$mes)
  if (length(faltam) == 0) return(FALSE)

  novo <- as.data.frame(rbcb::get_series(code = 433, start_date = paste0(max(atual$mes), '-01'), end_date = Sys.Date()))
  novo <- data.table::data.table(mes = format(novo[[1]], '%Y-%m'), variacao = novo[[2]])[!mes %in% atual$mes]
  if (!all(faltam %in% novo$mes)) stop('O IPCA de ', paste(faltam, collapse = ', '), ' ainda não foi publicado')
  data.table::fwrite(rbind(atual, novo)[order(mes)], arquivo)
  TRUE
}
