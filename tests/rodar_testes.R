# ==============================================================================
# MPI-PNAD: testes automáticos
#
# Não usam internet nem alteram dados. Rode depois de mudar uma regra:
#   source('tests/rodar_testes.R')
#
# Os códigos abaixo foram digitados a partir da tabela final das regras, sem consultar
# .dicionario(): se alguém errar um código lá, o teste acusa.
# ==============================================================================

if (!'mpi_pnad' %in% search()) {
  source(here::here('R', 'orquestrador', '00_orquestrador.R'), encoding = 'UTF-8')
  carregar_projeto()
}
mpi <- as.environment('mpi_pnad')

FALHAS <- character(0)
TOTAL  <- 0L

testar <- function(nome, expr) {
  TOTAL <<- TOTAL + 1L
  ok <- tryCatch(isTRUE(expr), error = function(e) { message('   erro: ', conditionMessage(e)); FALSE })
  if (!ok) { FALHAS <<- c(FALHAS, nome); message('[FALHOU] ', nome) }
}
erra <- function(expr) inherits(try(expr, silent = TRUE), 'try-error')

ANOS <- c(1981:1990, 1992, 1993, 1995:1999, 2001:2009, 2011:2019, 2022:2025)


# --- Moradores de mentira -----------------------------------------------------

# Um adulto de 40 anos sem nenhuma privação, em cada fase da pesquisa
SEM_PRIVACAO <- list(
  antiga = list(v0107 = 2, v9981 = 1, v1091 = 1, v0303 = 1, v6302 = 1, v2201 = 2, v0304 = 2, v0010 = 11, v0003 = 1,
                v0005 = 1, v0305 = 1, v0211 = 5, v0205 = 0, v0212 = 0, v0210 = 1, v0209 = 0, v0410 = 1e12 / 1e3,
                v0216 = 1, v0207 = 0, v0208 = 1, v0805 = 40, v0314 = 0, v0318 = 11, v0501 = 1, v0505 = 1,
                v0511 = 1, v5280 = NA, v5281 = NA, v0203 = 0, v0206 = 1, v0101 = 110019004, v0102 = 110019),
  anual  = list(uf = 11, v0104 = 1, v0105 = 2, v4729 = 1, v0302 = 2, v0404 = 2, v4105 = 1, v4107 = 1, v0401 = 1,
                v0205 = 5, v0204 = 1, v0207 = 1, v0219 = 1, v0218 = 1, v4614 = 1e8, v0228 = 2, v0230 = 2, v8005 = 40,
                v0602 = 4, v4703 = 16, v4803 = 16, v4705 = 1, v4805 = 1, v4755 = 1, v4706 = 1, v4756 = 1,
                v4704 = 1, v4754 = 1, v4711 = 1, v4761 = 1, v9122 = 4, v9123 = 3, v0203 = 1, v0211 = 1,
                v0212 = 2, v0213 = NA, v0214 = NA, v0215 = 1, v0216 = 2, v0217 = 1, v4617 = 1, v4618 = 1,
                psu = 1, strat = 1),
  continua = list(uf = 11, v1022 = 1, v1023 = 1, v1032 = 1, upa = 1, v1008 = 1, v1014 = 1, estrato = 1, v2001 = 2,
                  v2005 = 1, v2007 = 1, v2009 = 40, v2010 = 1, vd5007 = 1e6, s01002 = 1, s01003 = 1, s01005 = 5,
                  s01007 = 1, s01010 = 1, s01011 = 1, s01011a = 1, s01012 = 1, s01012a = 1, s01013 = 1, s01014 = 1,
                  s01017 = 1, s01023 = 1, s01024 = 1, v3002 = 2, vd3005 = 16, vd4001 = 1, vd4002 = 1, v4012 = 3,
                  vd4012 = 1, v5004a = 2)
)
fase <- function(ano) if (ano <= 1990) 'antiga' else if (ano <= 2015) 'anual' else 'continua'

morador <- function(ano, ..., casa = 1) {
  p <- utils::modifyList(SEM_PRIVACAO[[fase(ano)]], list(...), keep.null = TRUE)
  p$ano <- ano
  if (ano <= 2015) p$domicilioid <- casa else p$upa <- casa
  data.table::as.data.table(p)
}
moradia <- function(...) mpi$aggcalc_pnad(mpi$rowcalc_pnad(data.table::rbindlist(list(...), fill = TRUE)))
vale    <- function(ano, indicador, ...) moradia(morador(ano, ...))[[indicador]]


# --- 1. Tabela final: que códigos são privação em cada ano ----------------------

# anos, indicador, variável, códigos com privação, códigos sem privação, ajustes.
# Só registra os casos: cada código vira uma casa, e as casas de um ano rodam juntas
CASOS <- list()
regra <- function(anos, ind, var, com, sem, ...) {
  for (a in intersect(anos, ANOS)) {
    chave <- as.character(a)
    CASOS[[chave]] <<- c(CASOS[[chave]], list(list(ind = ind, var = var, com = com, codigos = c(com, sem), aj = list(...))))
  }
}
rodar_regras <- function() {
  for (chave in names(CASOS)) {
    a <- as.integer(chave); regras <- CASOS[[chave]]
    casas <- unlist(lapply(regras, function(r) lapply(r$codigos, function(k) c(r$aj, stats::setNames(list(k), r$var)))), recursive = FALSE)
    d <- do.call(moradia, lapply(seq_along(casas), function(n) do.call(morador, c(list(a), casas[[n]], casa = n))))
    fim <- cumsum(lengths(lapply(regras, `[[`, 'codigos')))
    for (n in seq_along(regras)) {
      r <- regras[[n]]; linhas <- seq(fim[n] - length(r$codigos) + 1, fim[n])
      testar(paste(a, r$ind, r$var), identical(as.numeric(d[[r$ind]][linhas]), as.numeric(r$codigos %in% r$com)))
    }
  }
}
A <- 1981:1990; B <- 1992:2015; C <- 2016:2025

regra(A, 'D1', 'v0203', c(4, 6, 8), c(0, 2));   regra(A, 'D1', 'v0205', 7:8, c(0, 2, 4, 6))
regra(B, 'D1', 'v0203', 3:6, 1:2);              regra(B, 'D1', 'v0204', 5:7, 1:4)
regra(C, 'D1', 's01002', c(3, 5, 6), c(1, 2, 4)); regra(C, 'D1', 's01003', 6, 1:5)

regra(A, 'D2', 'v0107', 15:16, 1:14); regra(B, 'D2', 'v0105', 15:16, 1:14); regra(C, 'D2', 'v2001', 15:16, 1:14)

regra(A, 'D3', 'v0212', c(6, 8), c(0, 2, 4)); regra(B, 'D3', 'v0207', 4:6, 1:3); regra(C, 'D3', 's01017', 4:7, 1:3)

regra(A, 'B1', 'v0206', 2:6, 1);                                     regra(A, 'B1', 'v0206', c(3, 6), c(1, 2, 4, 5), v0003 = 5)
regra(B, 'B1', 'v0212', c(4, 6), 2);                                 regra(B, 'B1', 'v0212', 6, c(2, 4), v4105 = 8)
regra(B, 'B1', 'v0213', c(1, 3), numeric(0), v0211 = 3, v0212 = NA, v0214 = 4)
regra(B, 'B1', 'v0213', 3, 1, v0211 = 3, v0212 = NA, v0214 = 4, v4105 = 8)
regra(B, 'B1', 'v0214', 4, 2, v0211 = 3, v0212 = NA, v0213 = 3, v4105 = 8)
regra(C, 'B1', 's01007', 2:6, 1);                                    regra(C, 'B1', 's01007', 5:6, 1:4, v1022 = 2)
regra(C, 'B1', 's01010', 2:3, 1);                                    regra(C, 'B1', 's01010', 3, 1:2, v1022 = 2)

for (rural in c(FALSE, TRUE)) {
  local <- function(ur, ru, nome) stats::setNames(list(if (rural) ru else ur), nome)
  do.call(regra, c(list(A, 'B2', 'v0207', c(4, 6, 8), c(0, 2)), local(1, 5, 'v0003')))
  do.call(regra, c(list(B, 'B2', 'v0217', 4:7, 1:3), local(1, 8, 'v4105')))
  do.call(regra, c(list(2016:2018, 'B2', 's01012', if (rural) 2:5 else 3:5, if (rural) 1 else 1:2), local(1, 2, 'v1022')))
  do.call(regra, c(list(2019:2025, 'B2', 's01012a', 4:7, 1:3), local(1, 2, 'v1022')))
}
regra(A, 'B2', 'v0208', c(3, 5), 1); regra(B, 'B2', 'v0216', 4, 2)
regra(B, 'B2', 'v0215', 3, 1);       regra(2016, 'B2', 's01011', 0, 1:3); regra(2017:2025, 'B2', 's01011a', 0, 1:3)

regra(A, 'B3', 'v0210', 3, 1);                regra(B, 'B3', 'v0219', c(3, 5), 1); regra(C, 'B3', 's01014', 2, 1)
regra(A, 'B4', 'v0209', c(2, 4, 6, 8), 0);    regra(B, 'B4', 'v0218', 3:6, 1:2);   regra(C, 'B4', 's01013', 3:6, 1:2)

regra(A, 'V2', 'v0216', 3, 1)
regra(B, 'V2', 'v0228', 6, c(2, 4), v0230 = 4); regra(B, 'V2', 'v0230', 4, 2, v0228 = 6)
regra(C, 'V2', 's01023', 3, 1:2, s01024 = 2);   regra(C, 'V2', 's01024', 2, 1, s01023 = 3)

regra(A, 'E1', 'v0314', 0, 4:15, v0805 = 10); regra(B, 'E1', 'v0602', 4, 2, v8005 = 10); regra(C, 'E1', 'v3002', 2, 1, v2009 = 10)

# Atraso aos 14 anos: em dia, 7 anos completos (8 no padrão de 9 anos); privado com menos de 5 (6)
regra(A, 'E2', 'v0318', 1:5, 6:11, v0805 = 14)
regra(1992:2006, 'E2', 'v4703', 1:5, 6:16, v8005 = 14); regra(2007:2015, 'E2', 'v4803', 1:5, 6:16, v8005 = 14)
regra(C, 'E2', 'vd3005', 0:5, 6:16, v2009 = 14)

regra(A, 'E3', 'v0318', 1:8, 9:11);                     regra(A, 'E3', 'v0318', 1:4, 5:11, v0805 = 60)
regra(1992:2006, 'E3', 'v4703', 1:8, 9:16);             regra(1992:2006, 'E3', 'v4703', 1:4, 5:16, v8005 = 60)
regra(2007:2015, 'E3', 'v4803', 1:8, 9:16);             regra(2007:2015, 'E3', 'v4803', 1:4, 5:16, v8005 = 60)
regra(C, 'E3', 'vd3005', 0:8, 9:16);                    regra(C, 'E3', 'vd3005', 0:4, 5:16, v2009 = 60)

regra(A, 'P1', 'v0501', 3:7, 1:2); regra(A, 'P1', 'v0505', 0, 1:8)
regra(setdiff(B, 2001), 'P1', 'v4704', 2, 1); regra(setdiff(B, 2001), 'P1', 'v4706', 11:13, 1:10)
regra(1992:1999, 'P1', 'v4705', 2, 1); regra(2002:2006, 'P1', 'v4705', 2, 1); regra(2007:2015, 'P1', 'v4805', 2, 1)
regra(2001, 'P1', 'v4754', 2, 1); regra(2001, 'P1', 'v4755', 2, 1); regra(2001, 'P1', 'v4756', 11:13, 1:10)
regra(C, 'P1', 'vd4001', 2, 1);   regra(C, 'P1', 'vd4002', 2, 1);   regra(C, 'P1', 'v4012', 7, 1:6)

regra(A, 'P2', 'v0511', 3, 1); regra(A, 'P2', 'v5280', NULL, 1, v0511 = 3); regra(A, 'P2', 'v5281', NULL, 2, v0511 = 3)
regra(setdiff(B, 2001), 'P2', 'v4711', 2, 1); regra(2001, 'P2', 'v4761', 2, 1)
regra(setdiff(B, 2001), 'P2', 'v9122', 4, 2, v4711 = 2); regra(setdiff(B, 2001), 'P2', 'v9123', 3, 1, v4711 = 2)
regra(C, 'P2', 'vd4012', 2, 1); regra(C, 'P2', 'v5004a', 2, 1, vd4012 = 2)


rodar_regras()


# --- 2. Cor ---------------------------------------------------------------------

cor <- function(ano, var, k) do.call(vale, c(list(ano, 'raca'), stats::setNames(list(k), var)))
testar('1982: 5 é parda e 7 é amarela',             cor(1982, 'v6302', 5) == 'Pd' && cor(1982, 'v6302', 7) == 'Am')
for (a in c(1986:1990)) testar(paste(a, '6 é parda e 8 é amarela'), {
  v <- if (a == 1986) 'v2201' else 'v0304'; cor(a, v, 6) == 'Pd' && cor(a, v, 8) == 'Am' })
for (a in intersect(B, ANOS)) testar(paste(a, '6 é amarela e 8 é parda'), cor(a, 'v0404', 6) == 'Am' && cor(a, 'v0404', 8) == 'Pd')
for (a in intersect(C, ANOS)) testar(paste(a, '3 é amarela e 4 é parda'), cor(a, 'v2010', 3) == 'Am' && cor(a, 'v2010', 4) == 'Pd')


# --- 3. Domicílio ---------------------------------------------------------------

for (a in c(1985, 2005, 2020 - 1)) {
  v <- if (a <= 1990) list(c = 'v0305', i = 'v0805', e = 'v0318', p = 'v0511', baixa = 1, alta = 11, nao = 3)
       else if (a <= 2015) list(c = 'v0401', i = 'v8005', e = 'v4703', p = 'v4711', baixa = 1, alta = 16, nao = 2)
       else list(c = 'v2005', i = 'v2009', e = 'vd3005', p = 'vd4012', baixa = 0, alta = 16, nao = 2)
  filho <- if (a <= 2015) 3 else 4
  p <- function(...) { x <- list(...); names(x) <- unlist(v[names(x)]); do.call(morador, c(list(a), x)) }

  testar(paste(a, 'escolaridade: basta um adulto ter atingido o mínimo'), moradia(p(c = 1, e = v$baixa), p(c = 2, e = v$alta))$E3 == 0)
  testar(paste(a, 'escolaridade: privado se nenhum adulto atingiu'),      moradia(p(c = 1, e = v$baixa), p(c = 2, e = v$baixa))$E3 == 1)
  testar(paste(a, 'proteção: basta um coberto'),                          moradia(p(c = 1, p = v$nao), p(c = 2))$P2 == 0)
  testar(paste(a, 'proteção: criança não protege o domicílio'),           moradia(p(c = 1, p = v$nao), p(c = filho, i = 12))$P2 == 1)
  testar(paste(a, 'uma linha por domicílio'),                             nrow(moradia(p(c = 1), p(c = 2), p(c = filho, i = 5))) == 1)
  testar(paste(a, 'dois responsáveis interrompem'),                       erra(moradia(p(c = 1), p(c = 1))))
}
testar('enteado conta como filho em 2016+',        vale(2016, 'arranjo_familiar') == 'HNN' &&
         moradia(morador(2016), morador(2016, v2005 = 6, v2009 = 9))$arranjo_familiar == 'HNS')
testar('quem mora sozinho é unipessoal, mesmo com empregado; com parente é outros', {
  a <- function(...) { d <- moradia(...); mpi$.arranjo(d$arranjo_familiar, d$pessoas_fam) }
  a(morador(2016)) == 31 && a(morador(2016), morador(2016, v2005 = 18)) == 31 && a(morador(2016), morador(2016, v2005 = 12)) == 51 &&
    a(morador(1985, v0303 = 3), morador(1985, v0305 = 4)) == 52 && a(morador(2005), morador(2005, v0401 = 2)) == 21 &&
    a(morador(2005, v0302 = 4), morador(2005, v0401 = 3, v8005 = 9)) == 42 })
testar('parente não é agregado; não parente é',    moradia(morador(2016), morador(2016, v2005 = 10))$agregados == 'N' &&
         moradia(morador(2016), morador(2016, v2005 = 15))$agregados == 'S')
testar('pensionista e empregado fora da renda per capita', moradia(morador(2016), morador(2016, v2005 = 18))$pessoas_fam == 1)
testar('sem nenhuma privação, score 0',            all(vapply(ANOS, function(a) isTRUE(all.equal(vale(a, 'score'), 0)), logical(1))))
testar('pesos somam 1',                            isTRUE(all.equal(sum(mpi$.w_pnad), 1)))


# --- 4. Renda -------------------------------------------------------------------

testar('linha de renda: R$ 684 de dez/2025',       abs(mpi$.linha_renda_real() - 684.21) < 0.01)
testar('linha igual em termos reais todo ano',     diff(range(mpi$.linha_renda(ANOS) * mpi$.fator_real(ANOS))) < 1e-6)
for (a in ANOS) testar(paste(a, 'renda logo abaixo e logo acima da linha'), {
  v <- if (a <= 1990) 'v0410' else if (a <= 2015) 'v4614' else 'vd5007'; L <- mpi$.linha_renda(a)
  r <- function(x) do.call(vale, c(list(a, 'V1'), stats::setNames(list(x), v)))
  r(L * 0.98) == 1 && r(L * 1.02) == 0 })

# IPCA de setembro (dez/1993 = 100) usado na dissertação, independente do Banco Central
SAS <- c('1995' = 1190.58, '1999' = 1545.83, '2002' = 1914.18, '2005' = 2493.79, '2009' = 2985.83, '2014' = 3991.24)
testar('inflação igual à da dissertação', {
  a <- as.integer(names(SAS)); max(abs(mpi$.fator_real(a) / mpi$.fator_real(2014) / (SAS[['2014']] / SAS) - 1)) < 1e-4 })
testar('renda ignorada fica sem valor', is.na(vale(1983, 'V1', v0410 = 9999999)) && is.na(vale(1989, 'V1', v0410 = 999999999)) &&
         is.na(vale(2005, 'V1', v4614 = 999999999999)))
testar('ano sem IPCA interrompe', erra(mpi$.fator_real(2090)))


# --- 5. Leitura -----------------------------------------------------------------

testar('muito idoso com ano de nascimento',        mpi$.idade(884, 1981) == 97 && is.na(mpi$.idade(999, 1981)) && mpi$.idade(45, 1981) == 45)
testar('coluna ausente interrompe',                erra(mpi$rowcalc_pnad(morador(2001)[, !'psu'])))
testar('sem resposta não vira privação',           is.na(vale(2003, 'D3', v0207 = 9)) && is.na(vale(1985, 'B4', v0209 = 9)))
testar('domicílio com código truncado é religado', {
  dom <- data.table::data.table(domicilioid = bit64::as.integer64(c('32003000001', '32003000002')), uf = 32L, v0102 = 3000L, v0103 = 1:2)
  pes <- data.table::data.table(domicilioid = c(3.2003e10, 3.2003e10), uf = 32L, v0102 = 3000L, v0103 = 1:2)
  identical(as.character(suppressMessages(mpi$.religar_domicilios(pes, dom))$domicilioid), c('32003000001', '32003000002')) })


# --- 6. Conferência do dicionário -------------------------------------------------

variavel <- function(...) list(pergunta = 'Cor ou raça', codigos = c(...))
base  <- variavel('1' = 'Branca', '2' = 'Preta', '3' = 'Amarela', '4' = 'Parda')
troca <- variavel('1' = 'Branca', '2' = 'Preta', '3' = 'Parda', '4' = 'Amarela')
grav  <- function(novo, nome = 'v2010') mpi$.comparar_variavel('cor', base, novo, 'v2010', nome)$gravidade
testar('dicionário igual não acusa nada',          is.null(grav(base)))
testar('parda e amarela trocadas bloqueiam',       'BLOQUEIO' %in% grav(troca))
testar('código novo bloqueia',                     'BLOQUEIO' %in% grav(variavel('1' = 'Branca', '2' = 'Preta', '3' = 'Amarela', '4' = 'Parda', '5' = 'Indígena')))
testar('variável ausente ou trocada bloqueia',     'BLOQUEIO' %in% grav(NULL) && 'BLOQUEIO' %in% grav(base, 'v2010a'))
testar('mudança só de redação é aviso',            identical(unique(grav(variavel('1' = 'Branca (cor)', '2' = 'Preta', '3' = 'Amarela', '4' = 'Parda, segundo o morador'))), 'AVISO'))


# --- 7. Modelos e níveis de pobreza ------------------------------------------------

# 3.000 domicílios sorteados, com pesos e PSUs. A conta em células é comparada à do R, linha a linha
set.seed(186)
AM <- data.table::data.table(a = factor(sample(1:3, 3000, TRUE)), b = factor(sample(1:2, 3000, TRUE)), peso = runif(3000, 1, 5), psu = sample(80, 3000, TRUE))
AM[, `:=`(s = round(runif(.N) * 54) / 54, y = rbinom(.N, 1, plogis(-1 + .8 * (a == 2) + .5 * (b == 2))))]
AM[, celula := .GRP, by = .(a, b)]
celulas <- function(v) { d <- data.table::copy(AM)[, `:=`(todos = peso, alvo = peso * get(v))]; list(
  cel = d[, .(a = a[1], b = b[1], todos = sum(todos), alvo = sum(alvo)), by = celula], psu = d[, .(todos = sum(todos), alvo = sum(alvo)), by = .(psu, celula)]) }
for (v in c('y', 's')) testar(paste('logit em células igual ao do R, com erro-padrão por PSU:', if (v == 'y') 'binário' else 'fracionário'), {
  x <- celulas(v); aj <- mpi$.ajustar_logit(~ a + b, x$cel, x$psu, 'alvo')
  g <- glm(reformulate(c('a', 'b'), v), quasibinomial, AM, weights = peso, control = list(epsilon = 1e-12)); X <- model.matrix(g); p <- fitted(g)
  B <- solve(crossprod(X, X * (AM$peso * p * (1 - p)))); G <- rowsum(X * (AM$peso * (AM[[v]] - p)), AM$psu); n <- nrow(G)
  aj$convergiu && max(abs(aj$b - coef(g))) < 1e-6 && max(abs(aj$V / (B %*% crossprod(G) %*% B * n / (n - 1)) - 1)) < 1e-4 })
testar('categoria sem nenhum caso não derruba o modelo nem é mostrada', {
  x <- celulas('y'); x$cel[a == 3, alvo := 0]; x$psu[celula %in% x$cel[a == 3]$celula, alvo := 0]
  t <- mpi$.tabela_coeficientes(mpi$.ajustar_logit(~ a + b, x$cel, x$psu, 'alvo')); is.na(t[termo == 'a3']$coef) && !is.na(t[termo == 'a2']$coef) })
testar('no Ward, peso 2 equivale a dois grupos iguais', {
  z <- matrix(runif(60), 20); w <- rep(1:2, 10); i <- rep(1:20, w)
  um <- cutree(mpi$.ward_ponderado(z, w), 4)[i]; dois <- cutree(mpi$.ward_ponderado(z[i, ], rep(1, 30)), 4); all(rowSums(table(um, dois) > 0) == 1) })
testar('níveis numerados do menos ao mais pobre', identical(mpi$.ordenar_niveis(c(1, 1, 2, 3), c(.5, .5, .1, .9), rep(1, 4)), c(2L, 2L, 1L, 3L)))
testar('níveis explicam entre 0 e 100% das diferenças', { z <- matrix(runif(40), 20); e <- mpi$.explicado(z, rep(1, 20), 1:20); abs(e - 1) < 1e-9 && abs(mpi$.explicado(z, rep(1, 20), rep(1, 20))) < 1e-9 })


testar('tabela do README é atualizada entre as marcas, sem mexer no resto', {
  f <- tempfile(); writeBin(charToRaw(enc2utf8('Início\r\n<!-- resultados:inicio -->\r\nvelha\r\n<!-- resultados:fim -->\r\nFim é aqui\r\n')), f)
  r <- data.table::data.table(ano = c(1981, 2005, 2026), H = c(.6323, .36, .1), MPI = c(.3394, .144, .03))
  uma <- mpi$atualizar_readme(r, f); outra <- mpi$atualizar_readme(r, f); t <- readLines(f, encoding = 'UTF-8')
  uma && !outra && t[3] == '| | 1981 | 2005 | 2026 |' && t[5] == '| Domicílios pobres (H) | 63,2% | 36,0% | 10,0% |' && t[6] == '| Índice (MPI) | 0,339 | 0,144 | 0,030 |' && t[1] == 'Início' && t[8] == 'Fim é aqui' && length(t) == 8 })


testar('links do CEM: usa o código da página e, sem ele, a reserva', {
  l <- suppressMessages(mpi$links_cem('<a href="/pt-br/file/16141/download?token=Novo_1-a">PNAD 1981</a>'))
  length(l) == 16 && l[['1981']] == 'https://centrodametropole.fflch.usp.br/pt-br/file/16141/download?token=Novo_1-a' &&
    l[['1999']] == paste0('https://centrodametropole.fflch.usp.br/pt-br/file/', mpi$.ARQUIVOS_CEM[['1999']]) })


# --- 8. Dados do painel -----------------------------------------------------------

# 900 domicílios sorteados em dois estados e dois anos
PN <- data.table::data.table(ano = sample(c(1995L, 2025L), 900, TRUE), uf = sample(c('AC', 'SP'), 900, TRUE), setor_dec = sample(1:2, 900, TRUE), area_dec = 1L,
                             raca = sample(c(1:3, 9L), 900, TRUE), arranjo_full = sample(c(11L, 42L), 900, TRUE), peso = runif(900, 100, 900), rpc_real = runif(900, 0, 3000))
PN[, `:=`(regiao = mpi$.REGIAO[uf], rpc_real = replace(rpc_real, 1:5, NA))]
for (v in names(mpi$.w_pnad)) PN[, (v) := rbinom(.N, 1, .3)]
PN[, score := as.numeric(as.matrix(.SD) %*% mpi$.w_pnad), .SDcols = names(mpi$.w_pnad)]
SR <- mpi$.somas_recortes(data.table::copy(PN), c(.1, .25, .5))
recorte <- function(...) { f <- utils::modifyList(list(lugar = 0, setor = 0, area = 0, cor = 0, arranjo = 0, sexo = 0), list(...)); SR$dados[ano == 2025 & Reduce(`&`, Map(function(k, v) SR$dados[[k]] == v, names(f), f))] }
testar('painel só publica recortes com 30 entrevistas ou mais, e nunca cor não definida', min(SR$dados$n) >= 30 && !9 %in% SR$dados$cor)
testar('recorte do painel igual à conta direta', {
  r <- recorte(lugar = 12, setor = 1, arranjo = 4); y <- PN[ano == 2025 & uf == 'SP' & setor_dec == 1 & arranjo_full == 42]
  nrow(r) == 1 && r$n == nrow(y) && abs(r$h2 / r$peso - weighted.mean(y$score >= .25 - 1e-9, y$peso)) < 1e-9 && abs(r$V1 / r$peso - weighted.mean(y$V1, y$peso)) < 1e-9 })
testar('total do painel inclui quem não tem cor definida; renda ignora os vazios', {
  r <- recorte(); y <- PN[ano == 2025]; r$n == nrow(y) && abs(r$renda / r$peso_renda - weighted.mean(y$rpc_real, y$peso, na.rm = TRUE)) < 1e-6 })
testar('valor que não cabe no arquivo interrompe', erra(mpi$.gravar_colunas(data.frame(x = 200), c(x = 1), tempfile())) && erra(mpi$.gravar_colunas(data.frame(x = NA), c(x = 2), tempfile())))


# --- Resultado ------------------------------------------------------------------

message('[TESTES] ', TOTAL, ' testes, ', length(FALHAS), ' falha(s)')
