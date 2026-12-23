# ==============================================================================
# Dados do painel (GitHub Pages, docs/painel/)
#
# A página não tem servidor: tudo o que ela mostra sai pronto daqui. Cada combinação de
# filtros vira uma linha, e só são publicadas as que têm 30 entrevistas ou mais.
#
#   basico.gz    : chaves dos filtros, entrevistas, domicílios, H e A no corte oficial
#   corte_NN.gz  : H e A nos outros cortes, na mesma ordem de linhas do básico
#   ano_AAAA.gz  : indicadores, renda e H em todos os cortes, só das linhas daquele ano
#   perfis.gz    : estimativa dos modelos por perfil
#   painel_dados.js : rótulos, modelos e níveis de pobreza
#
# Os .gz são colunas de inteiros, uma depois da outra. O navegador os abre em milissegundos.
# ==============================================================================

.MIN_ENTREVISTAS <- 30L

# Grava colunas de inteiros. tipos: bytes de cada coluna (1, 2 ou 4)
.gravar_colunas <- function(d, tipos, arquivo) {
  con <- gzfile(arquivo, 'wb', compression = 9)
  on.exit(close(con))
  for (v in names(tipos)) {
    x <- as.integer(round(d[[v]]))
    limite <- c(`1` = 127, `2` = 32767, `4` = .Machine$integer.max)[[as.character(tipos[[v]])]]
    if (anyNA(x) || max(abs(x)) > limite) stop('Coluna ', v, ' não cabe em ', tipos[[v]], ' byte(s)')
    writeBin(x, con, size = tipos[[v]], endian = 'little')
  }
}

# Somas de cada combinação de filtros. 0 quer dizer 'todos'
#   lugar: 0 = Brasil, 1 a 5 = região, 11 em diante = UF, em ordem alfabética
.somas_recortes <- function(base, ks) {
  degraus <- ceiling(ks * 54 - 1e-9)
  ufs <- sort(unique(base$uf))
  d <- base[!is.na(score), .(ano, regiao, uf = 10L + match(uf, ufs), setor = setor_dec, area = area_dec, cor = raca,
                             arranjo = arranjo_full %/% 10L, sexo = arranjo_full %% 10L, n54 = as.integer(round(score * 54)), peso, rpc_real)]
  inds <- names(.w_pnad)
  d[, (inds) := lapply(base[!is.na(score), .SD, .SDcols = inds], function(x) x * d$peso)]
  for (j in seq_along(ks)) d[, paste0(c('h', 'a', 'p'), j) := { pobre <- n54 >= degraus[j]; .(peso * pobre, peso * pobre * n54 / 54, as.integer(pobre)) }]
  d[, `:=`(n = 1L, renda = fifelse(is.na(rpc_real), 0, peso * rpc_real), peso_renda = fifelse(is.na(rpc_real), 0, peso))]
  valores <- c('n', 'peso', 'renda', 'peso_renda', inds, paste0(rep(c('h', 'a', 'p'), length(ks)), rep(seq_along(ks), each = 3)))

  filtros <- c('setor', 'area', 'cor', 'arranjo', 'sexo')
  celulas <- d[, lapply(.SD, sum), by = c('ano', 'regiao', 'uf', filtros), .SDcols = valores]
  subconjuntos <- unlist(lapply(0:length(filtros), function(m) utils::combn(filtros, m, simplify = FALSE)), recursive = FALSE)

  r <- data.table::rbindlist(lapply(c('brasil', 'regiao', 'uf'), function(nivel) {
    x <- data.table::copy(celulas)[, lugar := if (nivel == 'brasil') 0L else get(nivel)]
    data.table::rbindlist(lapply(subconjuntos, function(s) x[, lapply(.SD, sum), by = c('ano', 'lugar', s), .SDcols = valores]), fill = TRUE)
  }))
  for (v in filtros) data.table::set(r, which(is.na(r[[v]])), v, 0L)
  r <- r[n >= .MIN_ENTREVISTAS & cor != 9]                       # 9 = cor não definida
  data.table::setorderv(r, c('lugar', filtros, 'ano'))
  list(dados = r, ufs = ufs, indicadores = inds)
}

.gravar_recortes <- function(s, ks, k, dir_out) {
  r <- s$dados
  anos <- sort(unique(r$ano))
  r[, ano_i := match(ano, anos) - 1L]
  razao <- function(a, b) fifelse(b > 0, 1e4 * a / b, 0)
  # A intensidade com menos de 30 domicílios pobres vai com sinal negativo: a página não a mostra
  H <- function(j) razao(r[[paste0('h', j)]], r$peso)
  A <- function(j) razao(r[[paste0('a', j)]], r[[paste0('h', j)]]) * fifelse(r[[paste0('p', j)]] >= .MIN_ENTREVISTAS, 1, -1)

  oficial <- match(k, ks)
  chaves <- c('lugar', 'setor', 'area', 'cor', 'arranjo', 'sexo', 'ano_i')
  .gravar_colunas(data.table::data.table(r[, ..chaves], n = r$n, domicilios = r$peso, H = H(oficial), A = A(oficial)),
                  c(stats::setNames(rep(1, 7), chaves), n = 4, domicilios = 4, H = 2, A = 2), file.path(dir_out, 'basico.gz'))
  for (j in setdiff(seq_along(ks), oficial))
    .gravar_colunas(data.table::data.table(H = H(j), A = A(j)), c(H = 2, A = 2), file.path(dir_out, sprintf('corte_%02d.gz', round(ks[j] * 100))))

  detalhe <- data.table::as.data.table(lapply(stats::setNames(s$indicadores, s$indicadores), function(v) razao(r[[v]], r$peso)))
  detalhe[, renda := razao(r$renda, r$peso_renda) / 1e4]
  for (j in seq_along(ks)) detalhe[, paste0('H', j) := H(j)]
  tipos <- stats::setNames(ifelse(names(detalhe) == 'renda', 4, 2), names(detalhe))
  for (a in anos) .gravar_colunas(detalhe[r$ano == a], tipos, file.path(dir_out, paste0('ano_', a, '.gz')))
  list(linhas = nrow(r), anos = anos, linhas_ano = as.integer(table(factor(r$ano, anos))), colunas_ano = names(detalhe))
}

# Estimativas dos modelos, por desfecho, atributo e período, em listas para a página
.dados_modelos <- function(dir_modelos, dir_out) {
  ler <- function(t) data.table::setDT(arrow::read_parquet(file.path(dir_modelos, paste0('modelos_', t, '.parquet'))))
  # Uma linha por período, na ordem, e uma coluna por medida
  por_periodo <- function(x, medidas) unname(as.matrix(x[order(periodo), lapply(.SD, round, 4), .SDcols = medidas]))
  
  e <- ler('estimativas')
  medidas <- c('pct', 'pct_de', 'pct_ate', 'vezes', 'dif', 'dif_de', 'dif_ate')
  est <- lapply(split(e, by = 'desfecho'), function(x) lapply(split(x, by = 'atributo'), function(y) lapply(split(y, by = 'categoria'), por_periodo, medidas)))
  
  co <- ler('coeficientes')[termo != '(Intercept)']
  co <- co[desfecho %in% unique(desfecho[modelo == 'com_escolaridade'])]
  coef <- lapply(split(co, by = 'desfecho'), function(x) lapply(split(x, by = 'modelo'), function(y) lapply(split(y, by = 'termo'), por_periodo, c('razao', 'razao_de', 'razao_ate'))))
  
  p <- ler('perfis')[entrevistas >= .MIN_ENTREVISTAS]
  desfechos <- unique(e$desfecho)
  niveis <- .CATEGORIAS[setdiff(names(.CATEGORIAS), 'escolaridade')]
  p[, desfecho := match(desfecho, desfechos) - 1L]
  for (v in names(niveis)) p[, (v) := match(as.character(get(v)), niveis[[v]]) - 1L]
  cols <- c('desfecho', 'periodo', names(niveis))
  for (v in c('pct', 'pct_de', 'pct_ate', 'observado')) p[, (v) := 1e4 * get(v)]
  data.table::setorderv(p, cols)
  .gravar_colunas(p, c(stats::setNames(rep(1, length(cols)), cols), pct = 2, pct_de = 2, pct_ate = 2, observado = 2, entrevistas = 4), file.path(dir_out, 'perfis.gz'))

  list(estimativas = est, coeficientes = coef, desfechos = desfechos, categorias = niveis, perfis_linhas = nrow(p), perfis_chaves = cols)
}

# Níveis de pobreza. De cada grupo saem só as características, o peso e o nível
.dados_niveis <- function(dir_modelos) {
  ler <- function(t) data.table::setDT(arrow::read_parquet(file.path(dir_modelos, paste0('clusters_', t, '.parquet'))))
  g <- ler('grupos')
  arvore <- readRDS(file.path(dir_modelos, 'clusters_arvore.rds'))
  niveis <- sort(as.integer(sub('nivel_', '', grep('^nivel_', names(g), value = TRUE))))
  ufs <- sort(unique(g$uf))
  perfil <- ler('perfil')
  # Do maior número de níveis para o menor: quais dois se juntam a cada passo, e a que altura
  juncoes <- lapply(seq(max(niveis), 2L), function(n) {
    if (n == 2L) return(list(de = 2L, juntos = 1:2, altura = max(arvore$height)))
    de <- g[[paste0('nivel_', n)]]; para <- g[[paste0('nivel_', n - 1L)]]
    pares <- split(de, para)
    list(de = n, juntos = sort(unique(pares[[which(vapply(pares, data.table::uniqueN, 1L) == 2L)]])), altura = rev(arvore$height)[n - 1L])
  })
  list(
    opcoes = niveis,
    grupos = c(list(periodo = g$periodo, lugar = 10L + match(g$uf, ufs), regiao = g$regiao, setor = g$setor_dec, area = g$area_dec,
                    arranjo = g$arranjo_dec, domicilios = round(g$domicilios)),
               stats::setNames(lapply(niveis, function(n) g[[paste0('nivel_', n)]]), paste0('n', niveis))),
    perfil = lapply(split(perfil, by = 'niveis'), function(x) unname(as.matrix(x[order(nivel), lapply(.SD, round, 4),
      .SDcols = c('pct_domicilios', 'pobre', names(.DIMENSOES), 'silhueta')]))),
    qualidade = ler('qualidade')[order(niveis), .(niveis, explicado = round(explicado, 4), silhueta = round(silhueta, 4), negativa = round(pct_silhueta_negativa, 4))],
    juncoes = juncoes
  )
}

#   base: base do índice; k, ks: cortes; dir_modelos: saída das etapas modelos e clusters; dir_out: pasta do painel
gerar_painel <- function(base, k, ks, dir_modelos, dir_out) {
  precisa <- c('modelos_estimativas.parquet', 'modelos_coeficientes.parquet', 'modelos_perfis.parquet',
               'clusters_grupos.parquet', 'clusters_perfil.parquet', 'clusters_qualidade.parquet', 'clusters_arvore.rds')
  faltam <- precisa[!file.exists(file.path(dir_modelos, precisa))]
  if (length(faltam) > 0) stop('o painel usa os modelos e os níveis de pobreza: ligue as etapas modelos e clusters')
  fs::dir_create(dir_out)

  somas <- .somas_recortes(base, ks)
  info  <- .gravar_recortes(somas, ks, k, dir_out)
  rot   <- .rotulos(max(info$anos))
  dados <- c(list(edicao = format(Sys.Date(), '%Y-%m-%d'), k = k, ks = ks, minimo = .MIN_ENTREVISTAS, ufs = somas$ufs,
                  regiao_uf = as.list(.REGIAO[somas$ufs]), periodos = unname(rot$periodo), pesos = as.list(round(.w_pnad, 6))),
             info, list(modelos = .dados_modelos(dir_modelos, dir_out), niveis = .dados_niveis(dir_modelos)))
  json <- jsonlite::toJSON(dados, auto_unbox = TRUE, na = 'null', digits = NA)
  writeLines(enc2utf8(paste0('window.PAINEL = ', json, ';')), file.path(dir_out, 'painel_dados.js'), useBytes = TRUE)
  invisible(dados)
}
