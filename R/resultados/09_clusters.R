# ==============================================================================
# Níveis de pobreza: agrupamento hierárquico (Ward) das cinco dimensões
#
# Os domicílios são reunidos por período, UF, situação, área e arranjo. O agrupamento junta
# os grupos com privações parecidas, e o peso de cada um é o número de domicílios.
# Os níveis vão do menos ao mais pobre: são faixas de uma escala, e não tipos bem separados.
# ==============================================================================

.grupos_domicilios <- function(dt, k) {
  media <- function(v) as.numeric(as.matrix(d[, ..v]) %*% .w_pnad[v]) / sum(.w_pnad[v])
  d <- dt[!is.na(score)]
  g <- data.table::data.table(
    d[, .(periodo, regiao, uf, setor_dec, area_dec, arranjo_dec = arranjo_full %/% 10L, peso, pobre = score >= k - 1e-9)],
    data.table::as.data.table(lapply(.DIMENSOES, media))
  )
  g[, c(lapply(.SD, stats::weighted.mean, w = peso), .(domicilios = sum(peso), entrevistas = .N)),
    keyby = .(periodo, regiao, uf, setor_dec, area_dec, arranjo_dec), .SDcols = c(names(.DIMENSOES), 'pobre')]
}

# Ward com pesos: juntar dois grupos custa ab/(a+b) vezes a distância ao quadrado. Um grupo de
# peso 2 equivale a dois grupos iguais de peso 1
.ward_ponderado <- function(m, peso) {
  d2 <- as.matrix(stats::dist(m))^2
  stats::hclust(stats::as.dist(d2 * outer(peso, peso, function(a, b) 2 * a * b / (a + b))), method = 'ward.D', members = peso)
}

# Numera os níveis do menos ao mais pobre
.ordenar_niveis <- function(corte, score, peso) {
  medias <- vapply(split(seq_along(corte), corte), function(i) stats::weighted.mean(score[i], peso[i]), 1)
  unname(match(corte, as.integer(names(medias))[order(medias)]))
}

# Parte das diferenças entre os grupos explicada pelos níveis
.explicado <- function(m, peso, nivel) {
  soma <- function(i) { x <- m[i, , drop = FALSE]; p <- peso[i]; sum(p * rowSums(sweep(x, 2, colSums(x * p) / sum(p))^2)) }
  1 - sum(vapply(split(seq_along(nivel), nivel), soma, 1)) / soma(seq_along(nivel))
}

# Calcula os níveis e grava as tabelas usadas no painel
#   dt: base do índice; k: corte de pobreza; output_dir: pasta de saída; niveis: quantidades testadas
# Devolve: lista com grupos (nível de cada um, por quantidade), perfil, qualidade e a árvore
cluster_mpi <- function(dt, output_dir, k, niveis = 2:8) {
  fs::dir_create(output_dir)
  g <- .grupos_domicilios(dt, k)
  m <- as.matrix(g[, names(.DIMENSOES), with = FALSE])
  pesos_dim <- vapply(.DIMENSOES, function(v) sum(.w_pnad[v]), 1)
  score <- as.numeric(m %*% pesos_dim)
  arvore <- .ward_ponderado(m, g$domicilios)
  distancia <- stats::dist(m)

  grupos <- data.table::copy(g); perfil <- list(); qualidade <- list()
  for (n in niveis) {
    nivel <- .ordenar_niveis(stats::cutree(arvore, n), score, g$domicilios)
    data.table::set(grupos, j = paste0('nivel_', n), value = nivel)
    sil <- cluster::silhouette(nivel, distancia)[, 'sil_width']
    x <- data.table::data.table(g, nivel = nivel, sil = sil)
    total <- sum(x$domicilios)
    perfil[[as.character(n)]] <- x[, c(.(grupos = .N, pct_domicilios = sum(domicilios) / total, silhueta = mean(sil)),
                                       lapply(.SD, stats::weighted.mean, w = domicilios)),
                                   keyby = nivel, .SDcols = c('pobre', names(.DIMENSOES))]
    qualidade[[as.character(n)]] <- data.table::data.table(explicado = .explicado(m, g$domicilios, nivel), silhueta = mean(sil), pct_silhueta_negativa = mean(sil < 0))
  }
  saida <- list(grupos = grupos, perfil = data.table::rbindlist(perfil, idcol = 'niveis'),
                qualidade = data.table::rbindlist(qualidade, idcol = 'niveis'))
  for (t in names(saida)) {
    if ('niveis' %in% names(saida[[t]])) saida[[t]][, niveis := as.integer(niveis)]
    arrow::write_parquet(saida[[t]], file.path(output_dir, paste0('clusters_', t, '.parquet')))
  }
  saveRDS(arvore, file.path(output_dir, 'clusters_arvore.rds'))
  invisible(c(saida, list(arvore = arvore)))
}
