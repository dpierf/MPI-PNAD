# ==============================================================================
# Modelos: quem é pobre, em que gravidade e com que intensidade
#
# Um logit por período e por desfecho:
#   alguma, k10, k20, ... : ter ao menos uma privação, ou ao menos k das privações.
#                           O do corte oficial é o modelo principal; os demais mostram se a
#                           desigualdade muda com a gravidade (regressão de distribuição)
#   intensidade           : logit fracionário do score, só entre os domicílios pobres
#
# Como todas as características são categorias, domicílios iguais são reunidos em células.
# O resultado é idêntico ao do ajuste linha a linha, em segundos. Os erros-padrão são
# agrupados por PSU, a unidade de amostragem da pesquisa.
# ==============================================================================

# Características, com a categoria de referência em primeiro lugar
.CATEGORIAS <- list(
  arranjo = c('11', '12', '21', '22', '31', '32', '41', '42', '51', '52'),
  regiao  = c('3', '1', '2', '4', '5'),
  setor   = c('1', '2'),
  area    = c('2', '1'),
  cor     = c('1', '2', '3', '4', '5'),
  faixa   = c('30-49', '15-29', '50-64', '65+'),
  agregado = c('N', 'S'),
  escolaridade = c('1-4', '0', '5-7', '8-10', '11-14', '15+')
)

# Principal: sem a escolaridade da pessoa de referência, que já faz parte do índice.
# Perfis: com as combinações que mais melhoram a previsão
.FORMULAS <- list(
  principal        = ~ arranjo + regiao + setor + area + cor + faixa + agregado,
  com_escolaridade = ~ arranjo + regiao + setor + area + cor + faixa + agregado + escolaridade,
  perfis           = ~ arranjo * (faixa + setor) + regiao * (setor + area) + cor + agregado
)

.desfecho_k <- function(k) paste0('k', round(k * 100))

# Domicílios de um período reunidos em células. Ficam de fora os sem score, sem cor definida
# ou com pessoa de referência de menos de 15 anos
.celulas <- function(dt, k, ks) {
  d <- dt[!is.na(score) & idade >= 15 & raca != 9 & !is.na(escol)]
  d <- d[, .(
    peso, psu, n54 = round(score * 54),
    arranjo = as.character(arranjo_full), regiao = as.character(regiao), setor = as.character(setor_dec),
    area = as.character(area_dec), cor = as.character(raca), agregado = agregados,
    faixa = c('15-29', '30-49', '50-64', '65+')[findInterval(idade, c(15, 30, 50, 65))],
    escolaridade = c('0', '1-4', '5-7', '8-10', '11-14', '15+')[findInterval(escol, c(-Inf, 1, 5, 8, 11, 15))]
  )]
  d[, celula := .GRP, by = c(names(.CATEGORIAS))]

  # O score é múltiplo de 1/54: comparar inteiros evita erro de arredondamento
  desfechos <- c(alguma = 1, stats::setNames(ceiling(ks * 54 - 1e-9), .desfecho_k(ks)))
  for (y in names(desfechos)) d[, (y) := peso * (n54 >= desfechos[[y]])]
  d[, `:=`(todos = peso, pobres = peso * (n54 >= ceiling(k * 54 - 1e-9)))]
  d[, intensidade := pobres * n54 / 54]

  somas <- c('todos', 'pobres', names(desfechos), 'intensidade')
  cel <- d[, c(.SD[1], .(entrevistas = .N, entrevistas_pobres = sum(pobres > 0))), by = celula, .SDcols = names(.CATEGORIAS)]
  cel <- merge(cel, d[, lapply(.SD, sum), by = celula, .SDcols = somas], by = 'celula')
  for (v in names(.CATEGORIAS)) cel[, (v) := factor(get(v), levels = intersect(.CATEGORIAS[[v]], unique(get(v))))]
  list(cel = cel, psu = d[, lapply(.SD, sum), by = .(psu, celula), .SDcols = somas], desfechos = names(desfechos))
}

# Logit em células. y: soma ponderada dos casos; w: soma ponderada da base
# Devolve: coeficientes, matriz de covariância agrupada por PSU e as células usadas
.ajustar_logit <- function(formula, cel, psu, y, w = 'todos') {
  cel <- cel[cel[[w]] > 0]
  X <- Matrix::sparse.model.matrix(formula, cel)
  escala <- mean(cel[[w]])
  Y <- cel[[y]] / cel[[w]]
  W <- cel[[w]] / escala
  # Penalidade ínfima: só evita que o cálculo quebre quando uma categoria não tem nenhum caso
  pena <- Matrix::Diagonal(ncol(X), 1e-7)
  b <- numeric(ncol(X))
  for (i in 1:50) {
    p <- stats::plogis(as.numeric(X %*% b))
    H <- Matrix::crossprod(X, X * (W * p * (1 - p))) + pena
    passo <- as.numeric(Matrix::solve(H, Matrix::crossprod(X, W * (Y - p)) - pena %*% b))
    passo <- pmax(pmin(passo, 5), -5)
    b <- b + passo
    if (max(abs(passo)) < 1e-9) break
  }
  convergiu <- max(abs(passo)) < 1e-6
  p <- stats::plogis(as.numeric(X %*% b))

  s  <- psu[celula %in% cel$celula]
  id <- match(s$celula, cel$celula)
  u  <- match(s$psu, unique(s$psu))
  residuo <- (s[[y]] - s[[w]] * p[id]) / escala
  G <- Matrix::sparseMatrix(i = u, j = id, x = residuo, dims = c(max(u), nrow(cel))) %*% X
  B <- Matrix::solve(Matrix::crossprod(X, X * (W * p * (1 - p))) + pena)
  V <- as.matrix(B %*% Matrix::crossprod(G) %*% B) * max(u) / (max(u) - 1)

  list(formula = formula, cel = cel, w = cel[[w]], b = stats::setNames(b, colnames(X)), V = V, convergiu = convergiu)
}

# Categoria sem casos (ou só com casos) não tem coeficiente finito: não é mostrada
.sem_estimativa <- function(b, ep) !is.finite(ep) | abs(b) > 12 | ep > 10

.tabela_coeficientes <- function(aj) {
  ep <- sqrt(diag(aj$V))
  t  <- data.table::data.table(termo = names(aj$b), coef = unname(aj$b), ep = unname(ep))
  t[.sem_estimativa(coef, ep), c('coef', 'ep') := NA_real_]
  t[, `:=`(razao = exp(coef), razao_de = exp(coef - 1.96 * ep), razao_ate = exp(coef + 1.96 * ep))][]
}

# % estimada em cada categoria, como se todos os domicílios do período fossem dela e o resto
# ficasse igual, e a diferença para a referência em pontos. Margens pelo método delta
.tabela_estimativas <- function(aj, atributos) {
  data.table::rbindlist(lapply(atributos, function(v) {
    niveis <- levels(aj$cel[[v]])
    r <- lapply(niveis, function(cat) {
      h <- data.table::copy(aj$cel)
      data.table::set(h, j = v, value = factor(rep(cat, nrow(h)), levels = niveis))
      X <- Matrix::sparse.model.matrix(aj$formula, h)
      p <- stats::plogis(as.numeric(X %*% aj$b))
      list(p = stats::weighted.mean(p, aj$w), g = as.numeric(Matrix::crossprod(X, aj$w * p * (1 - p))) / sum(aj$w))
    })
    ep <- function(g) sqrt(max(0, as.numeric(t(g) %*% aj$V %*% g)))
    casos <- aj$cel[, .(n = sum(entrevistas)), by = v]
    data.table::rbindlist(lapply(seq_along(niveis), function(i) {
      e <- ep(r[[i]]$g); dif <- r[[i]]$p - r[[1]]$p; ed <- ep(r[[i]]$g - r[[1]]$g)
      data.table::data.table(atributo = v, categoria = niveis[i], entrevistas = casos$n[match(niveis[i], casos[[v]])],
                             pct = r[[i]]$p, pct_de = r[[i]]$p - 1.96 * e, pct_ate = r[[i]]$p + 1.96 * e,
                             vezes = r[[i]]$p / r[[1]]$p,
                             dif = dif, dif_de = dif - 1.96 * ed, dif_ate = dif + 1.96 * ed)
    }))
  }))
}

# % estimada e observada em cada combinação de características que existe na pesquisa
.tabela_perfis <- function(aj, y, w, n) {
  v <- all.vars(aj$formula)
  o <- aj$cel[, .(entrevistas = sum(.SD[[1]]), casos = sum(.SD[[2]]), total = sum(.SD[[3]])), by = v, .SDcols = c(n, y, w)]
  X <- Matrix::sparse.model.matrix(aj$formula, o)
  e <- as.numeric(X %*% aj$b)
  ep <- sqrt(pmax(0, Matrix::rowSums((X %*% aj$V) * X)))
  o[, `:=`(pct = stats::plogis(e), pct_de = stats::plogis(e - 1.96 * ep), pct_ate = stats::plogis(e + 1.96 * ep), observado = casos / total)]
  o[, c('casos', 'total') := NULL][]
}

# Estima os modelos e grava as tabelas usadas no painel
#   dt: base do índice; k: corte oficial; ks: cortes da sensibilidade; output_dir: pasta de saída
# Devolve: lista com as tabelas de estimativas, coeficientes e perfis
models_mpi <- function(dt, output_dir, k, ks) {
  fs::dir_create(output_dir)
  oficial <- .desfecho_k(k)

  partes <- lapply(sort(unique(dt$periodo)), function(pe) {
    x <- .celulas(dt[periodo == pe], k, ks)
    r <- lapply(c(x$desfechos, 'intensidade'), function(y) {
      w <- if (y == 'intensidade') 'pobres' else 'todos'
      n <- if (y == 'intensidade') 'entrevistas_pobres' else 'entrevistas'
      ajuste  <- function(f) .ajustar_logit(.FORMULAS[[f]], x$cel, x$psu, y, w)
      modelos <- c('principal', if (y %in% c(oficial, 'intensidade')) 'com_escolaridade')
      aj <- lapply(stats::setNames(modelos, modelos), ajuste)
      pf <- ajuste('perfis')
      if (!all(vapply(c(aj, list(pf)), `[[`, TRUE, 'convergiu'))) warning('Modelo sem convergência: período ', pe, ', ', y)
      list(
        estimativas  = .tabela_estimativas(aj$principal, all.vars(.FORMULAS$principal))[, `:=`(periodo = pe, desfecho = y)],
        coeficientes = data.table::rbindlist(lapply(aj, .tabela_coeficientes), idcol = 'modelo')[, `:=`(periodo = pe, desfecho = y)],
        perfis       = .tabela_perfis(pf, y, w, n)[, `:=`(periodo = pe, desfecho = y)]
      )
    })
    message('  período ', pe, ': ', length(r), ' desfechos')
    r
  })
  partes <- unlist(partes, recursive = FALSE)

  saida <- lapply(c(estimativas = 'estimativas', coeficientes = 'coeficientes', perfis = 'perfis'),
                  function(t) data.table::rbindlist(lapply(partes, `[[`, t)))
  for (t in names(saida)) {
    data.table::setcolorder(saida[[t]], c('periodo', 'desfecho'))
    arrow::write_parquet(saida[[t]], file.path(output_dir, paste0('modelos_', t, '.parquet')))
  }
  invisible(saida)
}
