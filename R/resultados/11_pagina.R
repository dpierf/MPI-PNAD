# ==============================================================================
# Dados da página descritiva (GitHub Pages)
#
# Gera docs/dados.js e as tabelas em CSV lidas por docs/index.html. A página em si não muda:
# a cada ano, basta atualizar esses arquivos. Só saem resultados agregados, nunca microdados.
# ==============================================================================

.DIMENSOES <- list(moradia = c('D1', 'D2', 'D3'), servicos = c('B1', 'B2', 'B3', 'B4'), padrao = c('V1', 'V2'),
                   educacao = c('E1', 'E2', 'E3'), protecao = c('P1', 'P2'))

# Resultado com menos entrevistas que isto não é mostrado nos mapas
.MIN_ENTREVISTAS_UF <- 30

# H = % de domicílios pobres, A = intensidade entre os pobres, MPI = H x A
#   d: base do índice; por: colunas de agrupamento; k: corte de pobreza
medir_mpi <- function(d, por, k) {
  d[!is.na(score), {
    pobre <- score >= k - 1e-9
    .(H = weighted.mean(pobre, peso), A = weighted.mean(score[pobre], peso[pobre]),
      MPI = weighted.mean(score * pobre, peso), entrevistas = .N)
  }, by = por]
}

# Contorno das UFs em SVG. É gravado uma vez, porque não muda e depende de internet
.gravar_contornos <- function(arquivo, largura = 300) {
  uf <- geobr::read_state(year = 2020, simplified = TRUE, showProgress = FALSE)
  polos <- sf::st_coordinates(sf::st_cast(sf::st_geometry(uf), 'MULTIPOLYGON'))
  p <- data.table::data.table(x = polos[, 'X'], y = polos[, 'Y'], anel = polos[, 'L1'], parte = polos[, 'L2'], uf = uf$abbrev_state[polos[, 'L3']])
  p <- p[, if (min(x) < -34.5) .SD, by = .(uf, parte, anel)]                    # sem as ilhas oceânicas
  esc <- largura / (diff(range(p$x)) * cos(14 * pi / 180))
  # Arredondar a meio ponto junta vértices vizinhos e mantém iguais as divisas entre UFs
  meio <- function(v) round(v * 2) / 2
  p[, `:=`(px = meio((x - min(x)) * cos(14 * pi / 180) * esc), py = meio((max(y) - y) * esc))]
  p <- p[, .SD[c(TRUE, diff(px) != 0 | diff(py) != 0)], by = .(uf, parte, anel)]
  p <- p[, if (.N > 3) .SD, by = .(uf, parte, anel)]
  tracos <- p[, .(d = paste0('M', paste(px, py, collapse = 'L'), 'Z')), by = .(uf, parte, anel)][, .(d = paste(d, collapse = '')), by = uf]
  mapa <- list(largura = largura, altura = ceiling(max(p$py)), uf = as.list(stats::setNames(tracos$d, tracos$uf)))
  writeLines(paste0('window.MAPA_UF = ', jsonlite::toJSON(mapa, auto_unbox = TRUE), ';'), arquivo, useBytes = TRUE)
}

#   base: base do índice; k: corte oficial; ks: cortes da sensibilidade; dir_out: pasta da página
gerar_pagina <- function(base, k, ks, dir_out) {
  fs::dir_create(dir_out)
  ultimo <- max(base$ano)
  anos   <- sort(unique(base$ano))
  r      <- function(x) round(x, 4)

  # Brasil, em todos os cortes
  brasil <- data.table::rbindlist(lapply(ks, function(corte) medir_mpi(base, 'ano', corte)[, k := corte]))
  data.table::setorder(brasil, k, ano)
  corte_k <- k
  oficial <- brasil[k == corte_k]

  # Privação em cada indicador e em cada dimensão (% do máximo possível), todos os domicílios
  ind <- base[, lapply(.SD, stats::weighted.mean, w = peso, na.rm = TRUE), keyby = ano, .SDcols = names(.w_pnad)]
  dim <- lapply(.DIMENSOES, function(v) r(as.numeric(as.matrix(ind[, ..v]) %*% .w_pnad[v]) / sum(.w_pnad[v])))

  # Arranjos: um valor por ano, com o número de entrevistas ao lado
  arr <- medir_mpi(base, c('ano', 'arranjo_full'), k)
  por_arranjo <- lapply(split(arr, by = 'arranjo_full', sorted = TRUE), function(d) {
    d <- d[match(anos, ano)]
    list(H = r(d$H), n = d$entrevistas)
  })

  # Os cinco arranjos sem separar por sexo (a dezena do código é o tipo) e as cinco regiões
  tipo <- medir_mpi(base[, .(ano, tipo = arranjo_full %/% 10L, score, peso)], c('ano', 'tipo'), k)
  regiao <- medir_mpi(base[, .(ano, regiao = .REGIAO[uf], score, peso)], c('ano', 'regiao'), k)
  setor  <- medir_mpi(base, c('ano', 'setor_dec'), k)
  # Brancos, pretos e pardos: os outros grupos têm poucas entrevistas. Sem o dado em 1981 e 1983-1985
  cor    <- medir_mpi(base[raca %in% 1:3], c('ano', 'raca'), k)
  em_serie <- function(d, grupo, medida) lapply(split(d, by = grupo, sorted = TRUE), function(g) r(g[match(anos, ano)][[medida]]))

  # UFs, nos anos dos mapas
  anos_mapa <- unique(c(1981, 1995, 2009, ultimo))
  uf <- medir_mpi(base, c('ano', 'uf'), k)
  por_uf <- lapply(stats::setNames(anos_mapa, anos_mapa), function(a) {
    d <- uf[ano == a & entrevistas >= .MIN_ENTREVISTAS_UF]
    as.list(stats::setNames(r(d$H), d$uf))
  })

  # Domicílios logo acima do corte: quanto o resultado depende do valor exato de k
  degrau <- ceiling(k * 54 - 1e-9)
  borda  <- base[ano == ultimo & !is.na(score), .(peso, no_degrau = round(score * 54) == degrau, tres = V1 == 1 & P1 == 1 & P2 == 1)]
  limite <- list(score = r(degrau / 54), pct = borda[, r(stats::weighted.mean(no_degrau, peso))],
                 renda_emprego_protecao = borda[no_degrau == TRUE, r(stats::weighted.mean(tres %in% TRUE, peso))])

  dados <- list(
    edicao = format(Sys.Date(), '%Y-%m-%d'), k = k, anos = anos,
    linha_renda = round(.linha_renda_real(), 2),
    H = r(oficial$H), A = r(oficial$A), MPI = r(oficial$MPI), entrevistas = oficial$entrevistas,
    dimensoes = dim, indicadores = lapply(ind[, -'ano'], r), pesos = as.list(round(.w_pnad, 6)),
    arranjos = por_arranjo, tipos = em_serie(tipo, 'tipo', 'H'), regioes = em_serie(regiao, 'regiao', 'MPI'),
    cor = em_serie(cor, 'raca', 'H'), setor = em_serie(setor, 'setor_dec', 'H'), uf = por_uf, minimo_uf = .MIN_ENTREVISTAS_UF,
    sensibilidade = lapply(split(brasil, by = 'k'), function(d) r(d$H)), limite = limite
  )
  json <- jsonlite::toJSON(dados, auto_unbox = TRUE, na = 'null', digits = NA)
  writeLines(enc2utf8(paste0('window.MPI = ', json, ';')), file.path(dir_out, 'dados.js'), useBytes = TRUE)

  contornos <- file.path(dir_out, 'mapa_uf.js')
  if (!file.exists(contornos)) .gravar_contornos(contornos)
  sem_jekyll <- file.path(dir_out, '.nojekyll')
  if (!file.exists(sem_jekyll)) file.create(sem_jekyll)

  # Tabelas para baixar
  gravar <- function(d, nome) data.table::fwrite(d, file.path(dir_out, nome), bom = TRUE)
  arredondar <- function(d) d[, `:=`(H = r(H), A = r(A), MPI = r(MPI))]
  gravar(arredondar(data.table::copy(brasil))[, .(ano, k, H, A, MPI, entrevistas)], 'mpi_brasil.csv')
  gravar(arredondar(data.table::copy(uf))[order(ano, uf), .(ano, uf, k = corte_k, H, A, MPI, entrevistas)], 'mpi_uf.csv')
  rotulo <- .rotulos(ultimo)$arranjo_full
  nome_regiao <- .rotulos(ultimo)$regiao
  gravar(arredondar(data.table::copy(regiao))[order(ano, regiao), .(ano, regiao = nome_regiao[as.character(regiao)], k = corte_k, H, A, MPI, entrevistas)], 'mpi_regiao.csv')
  gravar(arredondar(data.table::copy(arr))[order(ano, arranjo_full), .(ano, arranjo = rotulo[as.character(arranjo_full)], k = corte_k, H, A, MPI, entrevistas)], 'mpi_arranjo.csv')
  nomes <- .rotulos(ultimo)
  gravar(arredondar(data.table::copy(cor))[order(ano, raca), .(ano, cor = nomes$raca[as.character(raca)], k = corte_k, H, A, MPI, entrevistas)], 'mpi_cor.csv')
  gravar(arredondar(data.table::copy(setor))[order(ano, setor_dec), .(ano, situacao = nomes$setor_dec[as.character(setor_dec)], k = corte_k, H, A, MPI, entrevistas)], 'mpi_situacao.csv')
  gravar(data.table::copy(ind)[, (names(.w_pnad)) := lapply(.SD, r), .SDcols = names(.w_pnad)], 'privacao_por_indicador.csv')

  invisible(dados)
}
