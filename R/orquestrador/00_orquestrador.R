# ==============================================================================
# MPI-PNAD: orquestrador
#
# Lê a configuração, carrega as funções do projeto e roda as etapas em ordem. Se a coleta,
# o índice ou o resumo falhar, as seguintes não rodam. Página, painel, gráficos, modelos e clusters são
# independentes entre si: a falha de um não impede os outros.
# ==============================================================================

ANOS_PNAD_ANUAL <- c(1981:1990, 1992, 1993, 1995:1999, 2001:2009, 2011:2015)

# Anos da PNAD Contínua cujos dicionários já foram conferidos à mão, um a um (dez/2026)
ANOS_CONFERIDOS <- 2016:2025

ARQUIVOS_CALCULO <- c(
  'comum/comum.R',
  'coleta/00_ibge.R', 'coleta/01_baixar.R', 'coleta/02_processar.R',
  'processamento/03_moradores.R', 'processamento/04_domicilios.R',
  'processamento/05_indice.R', 'processamento/06_resumo.R',
  'resultados/07_graficos.R', 'resultados/08_modelos.R', 'resultados/09_clusters.R',
  'resultados/11_pagina.R', 'resultados/12_painel.R'
)

PACOTES <- c(
  'archive', 'arrow', 'bit64', 'data.table', 'dplyr', 'fs', 'furrr', 'future', 'glue', 'googledrive',
  'here', 'jsonlite', 'PNADcIBGE', 'purrr', 'rbcb', 'readxl', 'stringr', 'tibble', 'tidyr', 'yaml'
)
PACOTES_GRAFICOS <- c('geobr', 'ggplot2', 'ggrepel', 'gt', 'progressr', 'RColorBrewer', 'scales', 'sf', 'showtext', 'sysfonts')
PACOTES_MODELOS  <- c('cluster', 'Matrix')


# --- Configuração -------------------------------------------------------------

# A variável de ambiente MPI_CONFIG permite usar outro arquivo, como nos testes
ler_config <- function(arquivo = Sys.getenv('MPI_CONFIG', here::here('config', 'pipeline.yml'))) {
  cfg <- yaml::read_yaml(arquivo)
  cfg$refazer_anos <- as.integer(unlist(cfg$refazer_anos))
  cfg$dicionario_conferido <- as.integer(unlist(cfg$dicionario_conferido))

  anos_pedidos <- c(cfg$ano_novo, cfg$refazer_anos)
  ano_atual    <- as.integer(format(Sys.Date(), '%Y'))
  problemas <- c(
    if (length(cfg$ano_novo) > 1)                              'ano_novo aceita um ano só',
    if (!is.null(cfg$ano_novo) && cfg$ano_novo < 2016)         'ano_novo é só para a PNAD Contínua (2016 em diante)',
    if (any(anos_pedidos > ano_atual))                         'há um ano no futuro',
    if (any(cfg$refazer_anos < 2016 & !cfg$refazer_anos %in% ANOS_PNAD_ANUAL)) 'refazer_anos tem ano sem PNAD',
    if (!cfg$corte_k %in% cfg$cortes_sensibilidade)            'cortes_sensibilidade precisa incluir o corte_k',
    if (!all(vapply(cfg$etapas, is.logical, logical(1))))      'cada etapa deve ser true ou false'
  )
  if (length(problemas) > 0) stop('[ERRO] config/pipeline.yml: ', paste(problemas, collapse = '; '), call. = FALSE)

  completar    <- function(p) if (fs::is_absolute_path(p)) p else here::here(p)
  cfg$pastas   <- lapply(cfg$pastas, completar)
  cfg$arquivos <- lapply(cfg$arquivos, completar)
  cfg
}

mostrar_configuracao <- function(cfg) {
  lista <- function(x) if (length(x) == 0) 'nenhum' else paste(x, collapse = ', ')
  ligadas <- names(cfg$etapas)[unlist(cfg$etapas)]
  message('[CONFIGURACAO] ano novo: ', lista(cfg$ano_novo), ' | refazer: ', lista(cfg$refazer_anos),
          ' | etapas: ', lista(ligadas), ' | corte k: ', cfg$corte_k)
  invisible(cfg)
}

exigir_pacotes <- function(pacotes) {
  faltam <- pacotes[!vapply(pacotes, requireNamespace, logical(1), quietly = TRUE)]
  if (length(faltam) > 0) {
    stop('[ERRO] Pacotes não instalados. Rode: install.packages(c(',
         paste0("'", faltam, "'", collapse = ', '), '))', call. = FALSE)
  }
}

# Põe as funções do projeto num ambiente próprio, sem encher o Global Environment
carregar_projeto <- function() {
  exigir_pacotes(PACOTES)
  suppressPackageStartupMessages(library(data.table))
  if ('mpi_pnad' %in% search()) detach('mpi_pnad', character.only = TRUE)

  ambiente <- new.env(parent = .GlobalEnv)
  for (arq in ARQUIVOS_CALCULO) source(here::here('R', arq), local = ambiente, encoding = 'UTF-8')
  attach(ambiente, name = 'mpi_pnad', warn.conflicts = FALSE)
  invisible(ambiente)
}


# --- Etapas -------------------------------------------------------------------

# Anos a ler do arquivo original: os que faltam, o ano novo e os que o usuário pediu
anos_a_processar <- function(cfg) {
  prontos <- function(prefixo) {
    f <- list.files(cfg$pastas$filtrado, pattern = paste0('^', prefixo, '_\\d{4}_filtered\\.parquet$'))
    as.integer(stringr::str_extract(f, '\\d{4}'))
  }
  baixados <- as.integer(stringr::str_extract(
    list.files(cfg$pastas$bruto_continua, pattern = '^PNADC_\\d{4}_visita1.*\\.zip$'), '\\d{4}'))

  list(
    anual    = sort(union(setdiff(ANOS_PNAD_ANUAL, prontos('pnad')), intersect(cfg$refazer_anos, ANOS_PNAD_ANUAL))),
    continua = sort(unique(c(setdiff(baixados, prontos('pnadc')), cfg$ano_novo, cfg$refazer_anos[cfg$refazer_anos >= 2016])))
  )
}

etapa_testes <- function(cfg) {
  ambiente <- new.env(parent = globalenv())
  source(here::here('tests', 'rodar_testes.R'), local = ambiente, encoding = 'UTF-8')
  falhas <- ambiente$FALHAS
  if (length(falhas) > 0) stop(length(falhas), ' teste(s) com falha: ', paste(falhas, collapse = '; '))
  paste(ambiente$TOTAL, 'testes, todos passaram')
}

# Aviso, e não erro: sem internet, o pipeline segue com o que está no computador
aviso_relancados <- function(cfg) {
  tryCatch({
    anos <- setdiff(anos_relancados(cfg$pastas$bruto_continua), cfg$refazer_anos)
    if (length(anos) > 0) paste0('ATENÇÃO: o IBGE relançou ', paste(anos, collapse = ', '), ' (use refazer_anos)')
    else 'nenhum ano relançado pelo IBGE'
  }, error = function(e) paste('não foi possível ver se houve relançamento:', conditionMessage(e)))
}

etapa_coleta <- function(cfg) {
  anos   <- anos_a_processar(cfg)
  avisos <- aviso_relancados(cfg)
  if (length(unlist(anos)) == 0) return(paste('nenhum ano a processar;', avisos))
  
  # Antes de baixar ou calcular qualquer coisa: os códigos do IBGE continuam os mesmos?
  for (ano in anos$continua) {
    avisos <- c(avisos, conferir_dicionario(ano, cfg$pastas$dicionarios, ano %in% c(ANOS_CONFERIDOS, cfg$dicionario_conferido),
                                            cfg$pasta_execucao))
  }
  if (atualizar_ipca(unlist(anos))) {
    carregar_projeto()
    avisos <- c(avisos, 'IPCA atualizado')
  }

  processar <- function(arquivo, ...) {
    process_pnad(arquivo, proc_dir = cfg$pastas$completo, out_dir = cfg$pastas$filtrado, skip_exists = FALSE, ...)
    invisible(NULL)
  }

  for (ano in anos$anual) {
    padrao <- paste0('documentoPNAD_', ano, '\\.(rar|zip|7z)$')
    if (length(list.files(cfg$pastas$bruto_anual, padrao)) == 0) download_pnad(ano, destino = cfg$pastas$bruto_anual)
    arquivo <- list.files(cfg$pastas$bruto_anual, padrao, full.names = TRUE)
    if (length(arquivo) != 1) stop('Esperado um arquivo da PNAD ', ano, ', encontrados ', length(arquivo))
    processar(arquivo)
  }
  # Na PNAD Contínua, a leitura baixa o arquivo do IBGE quando ele ainda não existe. Um ano
  # pedido em refazer_anos é baixado de novo, porque o IBGE pode tê-lo relançado
  for (ano in anos$continua) {
    processar(file.path(cfg$pastas$bruto_continua, paste0('PNADC_', ano, '_visita1.zip')),
              baixar_de_novo = ano %in% cfg$refazer_anos)
  }

  paste(c(paste('anos processados:', paste(unlist(anos), collapse = ', ')), avisos), collapse = '; ')
}

etapa_indice <- function(cfg) {
  base <- create_mpi(
    input_dir = cfg$pastas$filtrado, output_file = cfg$arquivos$base, dict_file = cfg$arquivos$rotulos,
    ks = cfg$cortes_sensibilidade, nucleos = cfg$nucleos
  )$mpi_pnad
  paste0(format(nrow(base), big.mark = '.', decimal.mark = ','), ' domicílios, ',
         data.table::uniqueN(base$ano), ' anos (', min(base$ano), ' a ', max(base$ano), ')')
}

# colunas: NULL lê todas. Pedir só as necessárias economiza memória
ler_base <- function(cfg, colunas = NULL) {
  if (!file.exists(cfg$arquivos$base)) stop('Base do índice não encontrada: ligue a etapa indice')
  if (is.null(colunas)) return(data.table::setDT(arrow::read_parquet(cfg$arquivos$base)))
  data.table::setDT(arrow::read_parquet(cfg$arquivos$base, col_select = dplyr::all_of(colunas)))
}

etapa_resumo <- function(cfg) {
  resumo  <- resume_mpi(ler_base(cfg), grupos = 'ano', k_output = cfg$corte_k, ks = cfg$cortes_sensibilidade)
  arquivo <- file.path(cfg$pastas$tabelas, 'mpi_por_ano.csv')
  mudou   <- comparar_edicao(resumo, arquivo)
  data.table::fwrite(resumo, arquivo)
  leia <- if (atualizar_readme(resumo, here::here('README.md'))) '; tabela do README atualizada' else ''
  paste0('tabela gravada: ', basename(arquivo), '; ', mudou, leia)
}

# Anos já publicados só deveriam mudar se foram refeitos ou se uma regra mudou
comparar_edicao <- function(resumo, arquivo, tolerancia = 0.0005) {
  if (!file.exists(arquivo)) return('primeira edição')
  antes <- data.table::fread(arquivo)
  if (!all(c('ano', 'k', 'H', 'MPI') %in% names(antes))) return('edição anterior em outro formato')
  junto <- merge(resumo, antes, by = c('ano', 'k'), suffixes = c('', '_antes'))
  if (nrow(junto) == 0) return('edição anterior com outro corte k')
  anos  <- junto[abs(H - H_antes) > tolerancia | abs(MPI - MPI_antes) > tolerancia, ano]
  if (length(anos) == 0) 'nenhum ano anterior mudou' else paste('ATENÇÃO, mudaram:', paste(anos, collapse = ', '))
}

# Os contornos das UFs só são baixados se docs/mapa_uf.js não existir
etapa_pagina <- function(cfg) {
  if (!file.exists(file.path(cfg$pastas$pagina, 'mapa_uf.js'))) exigir_pacotes(c('geobr', 'sf'))
  base <- ler_base(cfg, c('ano', 'uf', 'setor_dec', 'raca', 'arranjo_full', 'peso', 'score', names(.w_pnad)))
  gerar_pagina(base, k = cfg$corte_k, ks = cfg$cortes_sensibilidade, dir_out = cfg$pastas$pagina)
  paste('dados da página atualizados em', cfg$pastas$pagina)
}

# Usa o que as etapas modelos e clusters gravaram
etapa_painel <- function(cfg) {
  base <- ler_base(cfg, c('ano', 'regiao', 'uf', 'setor_dec', 'area_dec', 'raca', 'arranjo_full', 'peso', 'score', 'rpc_real', names(.w_pnad)))
  r <- gerar_painel(base, k = cfg$corte_k, ks = cfg$cortes_sensibilidade, dir_modelos = cfg$pastas$modelos, dir_out = cfg$pastas$painel)
  paste(format(r$linhas, big.mark = '.', decimal.mark = ','), 'recortes gravados em', cfg$pastas$painel)
}

etapa_graficos <- function(cfg) {
  exigir_pacotes(PACOTES_GRAFICOS)
  base <- ler_base(cfg, c('ano', 'uf', 'arranjo_full', 'peso', 'score', names(.w_pnad)))
  analyse_mpi(base, k_ref = cfg$corte_k, cutoffs = cfg$cortes_sensibilidade, dir_out = cfg$pastas$graficos)
  paste('figuras em', cfg$pastas$graficos)
}

etapa_modelos <- function(cfg) {
  exigir_pacotes(PACOTES_MODELOS)
  base <- ler_base(cfg, c('periodo', 'regiao', 'setor_dec', 'area_dec', 'raca', 'idade', 'escol', 'arranjo_full', 'agregados', 'psu', 'peso', 'score'))
  models_mpi(base, output_dir = cfg$pastas$modelos, k = cfg$corte_k, ks = cfg$cortes_sensibilidade)
  paste('modelos em', cfg$pastas$modelos)
}

etapa_clusters <- function(cfg) {
  exigir_pacotes(PACOTES_MODELOS)
  base <- ler_base(cfg, c('periodo', 'regiao', 'uf', 'setor_dec', 'area_dec', 'arranjo_full', 'peso', 'score', names(.w_pnad)))
  r <- cluster_mpi(base, output_dir = cfg$pastas$modelos, k = cfg$corte_k)
  paste(nrow(r$grupos), 'grupos de domicílios classificados; resultados em', cfg$pastas$modelos)
}


# --- Execução -----------------------------------------------------------------

ETAPAS         <- c('testes', 'coleta', 'indice', 'resumo', 'pagina', 'modelos', 'clusters', 'painel', 'graficos')
INDISPENSAVEIS <- c('testes', 'coleta', 'indice', 'resumo')

executar_pipeline <- function(cfg) {
  carregar_projeto()
  inicio <- Sys.time()
  cfg$pasta_execucao <- file.path(cfg$pastas$logs, format(inicio, '%Y-%m-%d_%Hh%Mm%Ss'))
  fs::dir_create(cfg$pasta_execucao)
  for (p in c(cfg$pastas[c('completo', 'filtrado', 'tabelas')], dirname(cfg$arquivos$base))) fs::dir_create(p)

  registro <- list()
  parou    <- FALSE
  for (etapa in ETAPAS) {
    if (!isTRUE(cfg$etapas[[etapa]])) next
    if (parou) { registro[[etapa]] <- list(situacao = 'NAO RODOU', minutos = 0, detalhe = 'etapa anterior falhou'); next }

    message('\n[', toupper(etapa), '] ', format(Sys.time(), '%H:%M'))
    t0 <- Sys.time()
    r  <- tryCatch(list(situacao = 'OK', detalhe = get(paste0('etapa_', etapa))(cfg)),
                   error = function(e) list(situacao = 'FALHA', detalhe = conditionMessage(e)))
    r$minutos <- round(as.numeric(difftime(Sys.time(), t0, units = 'mins')), 1)
    message('[', toupper(etapa), '] ', r$situacao, ': ', r$detalhe, ' (', r$minutos, ' min)')
    registro[[etapa]] <- r
    parou <- r$situacao == 'FALHA' && etapa %in% INDISPENSAVEIS
  }

  relatorio <- escrever_relatorio(registro, cfg, inicio)
  falhas    <- names(registro)[vapply(registro, function(r) r$situacao != 'OK', logical(1))]
  message('\n[PIPELINE] ', if (length(falhas) == 0) 'completo' else paste('com falha em:', paste(falhas, collapse = ', ')),
          '. Relatório: ', relatorio)
  if (length(falhas) > 0 && !interactive()) quit(save = 'no', status = 1)
  invisible(registro)
}

escrever_relatorio <- function(registro, cfg, inicio) {
  linhas <- vapply(names(registro), function(n) with(registro[[n]], paste0(
    '| ', n, ' | ', situacao, ' | ', format(minutos, decimal.mark = ','), ' | ', gsub('[|\n]+', ' ', detalhe), ' |')), character(1))
  texto <- c(
    paste('# MPI-PNAD: execução de', format(inicio, '%d/%m/%Y, %Hh%M')), '',
    paste0('- Ano novo: ', if (is.null(cfg$ano_novo)) 'nenhum' else cfg$ano_novo),
    paste0('- Anos refeitos: ', if (length(cfg$refazer_anos) == 0) 'nenhum' else paste(cfg$refazer_anos, collapse = ', ')),
    paste0('- Corte de pobreza: k = ', format(cfg$corte_k, decimal.mark = ',')), '',
    '| Etapa | Situação | Minutos | Detalhe |', '|---|---|---|---|', linhas
  )
  arquivo <- file.path(cfg$pasta_execucao, 'relatorio.md')
  writeLines(enc2utf8(texto), arquivo, useBytes = TRUE)
  arquivo
}
