# ── Função pública ────────────────────────────────────────────────────────────

#' Calcula os indicadores do MPI-LA e o score de privação a nível domiciliar
#'
#' A unidade é o domicílio: cada um aparece uma única vez, representado pelo seu
#' responsável, mesmo quando abriga mais de uma família.
#' Detecta automaticamente o tipo de pesquisa a partir do ano presente nos dados.
#' @param df data.frame ou data.table, criado por `rowcalc_pnad`, com atributos intermediários
#' @param type Tipo de pesquisa: `'anual'` ou `'continua'`. Se `NULL` (padrão),
#'   detectado automaticamente a partir de `max(df$ano)`
#' @return data.table com score de privação e indicadores do MPI-LA a nível domiciliar
#' @export

aggcalc_pnad <- function(df, type = NULL) {

  dt <- data.table::as.data.table(df)
  .tipo_pesquisa(dt[['ano']], type)  # valida o argumento

  w    <- .w_pnad
  inds <- names(w)

  # DOMICÍLIO (linha do responsável) ----
  cols_ref <- c(
    'domicilioid', 'ano', 'uf', 'setor', 'area', 'psu', 'strata', 'peso',
    'pessoas_dom', 'pessoas_fam', 'arranjo_familiar', 'agregados',
    'sexo', 'raca', 'idade', 'escol', 'rpc',
    'D1', 'D2', 'D3', 'B1', 'B2', 'B3', 'B4', 'V1', 'V2'
  )
  ref <- dt[cond_dom == 1, .SD, .SDcols = cols_ref]

  if (anyDuplicated(ref, by = c('ano', 'domicilioid')) > 0) {
    stop('Domicílio com mais de um responsável em ', paste(unique(ref$ano), collapse = ', '))
  }

  # INDICADORES INDIVIDUAIS (todos os moradores) ----
  # Alguém privado: E1, E2 e P1. Ninguém atende: E3 (20+ anos) e P2 (16+ anos)
  mor <- dt[, .(
    e1 = sum(E1 == 1, na.rm = TRUE), n_e1 = sum(!is.na(E1)),
    e2 = sum(E2 == 1, na.rm = TRUE), n_e2 = sum(!is.na(E2)),
    e3 = sum(E3 == 1, na.rm = TRUE), n_e3 = sum(!is.na(E3)),
    p1 = sum(P1 == 1, na.rm = TRUE), n_p1 = sum(!is.na(P1)),
    p2 = sum(P2 == 1, na.rm = TRUE), n_p2 = sum(!is.na(P2))
  ), by = .(ano, domicilioid)]

  mor <- mor[, .(
    ano, domicilioid,
    E1 = .alguem(e1, n_e1),
    E2 = .alguem(e2, n_e2),
    E3 = .ninguem(e3, n_e3, vazio = 0),
    P1 = .alguem(p1, n_p1),
    P2 = .ninguem(p2, n_p2, vazio = 1)
  )]

  # JOIN E CÁLCULO DO SCORE ----
  result <- mor[ref, on = c('ano', 'domicilioid')]

  mat <- as.matrix(result[, .SD, .SDcols = inds])
  result[, score := as.numeric(mat %*% w)]

  # SELECT FINAL ----
  result[, .SD, .SDcols = c(
    'ano', 'uf', 'setor', 'area', 'domicilioid', 'psu', 'strata', 'peso',
    'pessoas_dom', 'pessoas_fam', 'arranjo_familiar', 'agregados',
    'sexo', 'raca', 'idade', 'escol', 'rpc',
    'D1', 'D2', 'D3', 'B1', 'B2', 'B3', 'B4',
    'V1', 'V2', 'E1', 'E2', 'E3', 'P1', 'P2', 'score'
  )]
}
