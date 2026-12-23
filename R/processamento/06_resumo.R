# Atualiza a tabela de resultados do README, entre as marcas resultados:inicio e resultados:fim
#   resumo: tabela por ano no corte oficial; arquivo: caminho do README
# Devolve: TRUE se a tabela mudou
atualizar_readme <- function(resumo, arquivo) {
  if (!file.exists(arquivo)) return(FALSE)
  bruto  <- readChar(arquivo, file.size(arquivo), useBytes = TRUE)
  Encoding(bruto) <- 'UTF-8'
  quebra <- if (grepl('\r\n', bruto, fixed = TRUE)) '\r\n' else '\n'
  linhas <- strsplit(bruto, quebra, fixed = TRUE)[[1]]
  marcas <- c(grep('<!-- resultados:inicio', linhas, fixed = TRUE), grep('<!-- resultados:fim', linhas, fixed = TRUE))
  if (length(marcas) != 2 || marcas[1] > marcas[2]) stop('README sem as marcas da tabela de resultados')

  anos <- unique(c(intersect(c(1981, 1995, 2005, 2015), resumo$ano), max(resumo$ano)))
  r    <- resumo[match(anos, resumo$ano), ]
  virgula <- function(x, casas) formatC(x, format = 'f', digits = casas, decimal.mark = ',')
  linha   <- function(x) paste0('| ', paste(x, collapse = ' | '), ' |')
  tabela  <- c(paste0('| ', linha(anos)), paste0('|', strrep('---|', length(anos) + 1)),
               linha(c('Domicílios pobres (H)', paste0(virgula(100 * r$H, 1), '%'))), linha(c('Índice (MPI)', virgula(r$MPI, 3))))
  novas <- c(linhas[seq_len(marcas[1])], tabela, linhas[marcas[2]:length(linhas)])
  if (identical(enc2utf8(novas), enc2utf8(linhas))) return(FALSE)
  writeBin(charToRaw(enc2utf8(paste0(paste(novas, collapse = quebra), quebra))), arquivo)
  TRUE
}

# Cria tabela-resumo dos resultados do MPI-LA, conforme parametros indicados
#   dt: Banco de dados que foi carregado, pelo usuario, ao ler o arquivo `pnad_completa.parquet`
#   grupos: Nome dos atributos (default = 'ano') pelos quais serao feitas as analises segmentadas
#   k_output: Valor escolhido (default = 0.33) para apresentacao do report
#   ks: Valores de cutoff K utilizados para os calculos do binario de pobreza
# Devolve: data.table unico, com calculos de pobreza unidimensional (RPC) e multidimensional (MPI usando cutoff K)

resume_mpi <- function(
    dt = NULL,
    grupos = 'ano',
    k_output = 0.33,
    ks = c(0.10, 0.20, 0.25, 0.33, 0.40, 0.50)
) {
  
  # Validações
  if (is.null(dt)) {
    stop("dt não pode ser NULL")
  }
  
  cols_disponiveis <- names(dt)
  invalid_groups <- setdiff(grupos, cols_disponiveis)
  if (length(invalid_groups) > 0) {
    stop("Colunas não encontradas em dt: ", paste(invalid_groups, collapse = ", "))
  }
  
  # Força plano sequencial
  plano_original <- future::plan()
  future::plan(future::sequential)
  on.exit({
    future::plan(plano_original)
    gc(verbose = FALSE)
  }, add = TRUE)
  
  ks_cols <- paste0('pobre_k', ks * 100)
  grupos_nao_ano <- setdiff(grupos, 'ano')
  grupos_ano <- intersect(grupos, 'ano')
  
  # Função auxiliar para métricas que NÃO dependem de k
  calc_metricas_fixas <- function(grps) {
    dt[, .(
      P0  = weighted.mean(PB | EP, peso, na.rm = TRUE),
      P1t = weighted.mean(pmax(0, 1 - rpc_real / linha_real), peso, na.rm = TRUE),
      P1c = weighted.mean((1 - rpc_real / linha_real)[PB | EP], 
                          peso[PB | EP], na.rm = TRUE)
    ), by = grps]
  }
  
  # Função auxiliar para métricas que dependem de k
  calc_metricas_k <- function(grps, col, k_val) {
    dt[, .(
      H = weighted.mean(.SD[[col]], peso, na.rm = TRUE),
      A = {
        pobres <- .SD[[col]] == 1
        if (any(pobres, na.rm = TRUE)) {
          weighted.mean(score[pobres], peso[pobres], na.rm = TRUE)
        } else NA_real_
      }
    ), by = grps]
  }
  
  # Função principal
  calc <- function(grps) {
    metricas_fixas <- calc_metricas_fixas(grps)
    
    purrr::map_dfr(ks_cols, function(col) {
      k_val <- as.numeric(stringr::str_extract(col, '[\\d.]+$')) / 100
      metricas_k <- calc_metricas_k(grps, col, k_val)
      
      metricas_k[, `:=`(k = k_val, MPI = H * A)]
      merge(metricas_k, metricas_fixas, by = grps)
    })
  }
  
  # Cálculo principal
  res_principal <- calc(grupos)
  
  # Adiciona totais se houver grupos não-ano
  if (length(grupos_nao_ano) > 0) {
    res_total <- calc(if (length(grupos_ano) > 0) grupos_ano else NULL)
    data.table::setDT(res_total)
    res_total[, (grupos_nao_ano) := 'Total']
    
    # Reordena colunas
    todas_cols <- c(grupos_nao_ano, grupos_ano, names(res_total)[!names(res_total) %in% c(grupos_nao_ano, grupos_ano)])
    res_total <- res_total[, ..todas_cols]
    
    res_principal <- data.table::rbindlist(list(res_principal, res_total), 
                                           use.names = TRUE, fill = TRUE)
  }
  
  # Filtra pelo k de saída
  res_principal[k == k_output]
}
