# ==============================================================================
# Indicadores do MPI-LA por morador. Todos valem 1 (com privação) ou 0 (sem privação).
#
# Variáveis e códigos de cada ano ficam em .dicionario(), no comum.R. Aqui ficam só as
# regras. D, B e V são do domicílio (repetidos em cada morador); E e P são da pessoa e
# viram do domicílio em aggcalc_pnad().
# ==============================================================================


# ── Regras que mudam entre as fases da pesquisa ───────────────────────────────

# B1 - ÁGUA. Urbano: rede geral canalizada dentro de casa. Rural: aceita também a rede ou
# o poço/nascente na propriedade. 'Na propriedade' só é perguntado em 1992-2015; nos
# demais anos, é aproximado.
.agua <- function(x, ano, urbano) {
  if (ano <= 1990) {
    # 1-3: rede, poço e outra, com canalização interna; 4-6: os mesmos, sem canalização
    adequada <- fifelse(urbano, x('agua') == 1, x('agua') %in% c(1, 2, 4, 5))
    return(fifelse(is.na(.privado(x('agua'), 0)), NA_real_, as.double(!adequada)))
  }
  interna <- x('agua_interna')
  if (ano <= 2015) {
    return(fcase(
      interna == 1 & (is.na(x('agua')) | x('agua') == 9), NA_real_,
      interna == 1 & urbano,  as.double(x('agua') != 2),
      interna == 1 & !urbano, as.double(!x('agua') %in% c(2, 4)),
      interna == 3 & urbano,  1,
      # Quem não tem canalização não responde a origem (v0212): vale a rede ou o poço
      interna == 3 & !urbano, as.double(!(x('agua_rede') %in% 1 | x('agua_poco') %in% 2))
    ))
  }
  adequada <- fifelse(urbano, x('agua') == 1 & interna == 1, x('agua') %in% 1:4 & interna %in% 1:2)
  fifelse(is.na(x('agua')) | is.na(interna), NA_real_, as.double(!adequada))
}

# B2 - SANEAMENTO. Privado sem banheiro, com banheiro compartilhado ou com esgoto fora da
# rede e de fossa séptica
.saneamento <- function(x, ano, urbano, k) {
  if (ano <= 1990) {
    return(.alguma(.privado(x('esgoto'), c(4, 6, 8)), .privado(x('uso_banheiro'), c(3, 5))))
  }
  if (ano <= 2015) {
    return(fcase(
      x('banheiro') == 3,     1,
      x('uso_banheiro') == 4, 1,
      x('banheiro') == 1,     .privado(x('esgoto'), 4:7)
    ))
  }
  fcase(
    x('banheiros') == 0, 1,
    x('banheiros') > 0,  fifelse(urbano, .privado(x('esgoto'), k$esgoto_urbano),
                                         .privado(x('esgoto'), k$esgoto_rural))
  )
}

# V2 - BENS DURÁVEIS. Privado sem geladeira nem máquina de lavar. Até 1990, a pesquisa
# só pergunta da geladeira
.bens <- function(x, ano, k) {
  sem_geladeira <- .privado(x('geladeira'), k$sem_geladeira)
  if (ano <= 1990) return(sem_geladeira)
  sem_maquina <- .privado(x('maquina'), k$sem_maquina)
  fcase(sem_geladeira == 0 | sem_maquina == 0, 0,
        sem_geladeira == 1 & sem_maquina == 1, 1)
}

# P1 - EMPREGO. De 15 a 65 anos: inativo, desocupado ou ocupado sem remuneração (inclui
# a produção e a construção para o próprio consumo)
.emprego <- function(x, ano, idade) {
  posicao <- x('posicao')
  privado <- if (ano <= 1990) {
    fcase(x('atividade') %in% 3:7,                       1,
          x('atividade') %in% 1:2 & posicao == 0,        1,
          x('atividade') %in% 1:2 & posicao %in% 1:8,    0)
  } else {
    sem_renda <- if (ano <= 2015) 11:13 else 7
    com_renda <- if (ano <= 2015) 1:10  else 1:6
    fcase(x('atividade') == 2,      1,
          x('ocupacao')  == 2,      1,
          posicao %in% sem_renda,   1,
          posicao %in% com_renda,   0)
  }
  fifelse(idade %in% 15:65, privado, 0)
}

# P2 - PROTEÇÃO SOCIAL. De 16 anos ou mais: não contribui nem recebe aposentadoria ou
# pensão. Menores ficam de fora (NA): criança não deve trabalhar nem 'protege' o domicílio
.protecao <- function(x, idade, k, tem_pensao) {
  coberto <- x('contribui') %in% k$contribui | x('aposentado') %in% k$aposentado
  if (tem_pensao) coberto <- coberto | x('pensionista') %in% k$pensionista
  fifelse(!is.na(idade) & idade >= 16, as.double(!coberto), NA_real_)
}

# PSU e estrato. Até 1990, vêm do número de controle: UF (2 dígitos) + setor (4)
.desenho_amostral <- function(dt, ano) {
  if (ano <= 1990) {
    controle <- if (ano %in% c(1983, 1990)) .coluna(dt, 'v0102') else .coluna(dt, 'v0101') %/% 1000
    controle <- sprintf('%06.0f', controle)
    return(list(psu = substr(controle, 3, 6), strata = substr(controle, 1, 2)))
  }
  nomes <- if (ano == 2001) c('psu', 'strat') else if (ano <= 2015) c('v4618', 'v4617') else c('upa', 'estrato')
  faltam <- setdiff(nomes, names(dt))
  if (length(faltam) > 0) stop('Colunas da amostra ausentes em ', ano, ': ', paste(faltam, collapse = ', '))
  list(psu = as.character(dt[[nomes[1]]]), strata = as.character(dt[[nomes[2]]]))
}


# ── Implementação interna: um ano por vez ─────────────────────────────────────

.rowcalc_ano <- function(dt) {

  a   <- dt[['ano']][1]  # o ano deste bloco
  dic <- .dicionario(a)
  k   <- dic$k

  # Só entrevistas realizadas
  if (a <= 1990)      dt <- dt[!is.na(v0107)]
  else if (a <= 2015) dt <- dt[v0104 == 1]

  x <- function(nome) .coluna(dt, dic$v[[nome]])

  # IDENTIFICAÇÃO E PERFIL ----
  id <- if (a <= 2015) as.character(dt$domicilioid) else paste0(dt$upa, dt$v1008, dt$v1014)
  am <- .desenho_amostral(dt, a)

  uf     <- .traduzir(x('uf'), k$uf)
  urbano <- x('situacao') %in% k$urbano
  idade  <- .idade(x('idade'), a)
  estudo <- .traduzir(x('estudo'), k$estudo)
  cond   <- x('cond_dom')
  sexo   <- .traduzir(x('sexo'), k$sexo)

  res <- data.table(
    ano         = a,
    uf          = uf,
    setor       = fifelse(urbano, 'U', 'R'),
    area        = fifelse(x('tipo_area') %in% k$metropole, 'RM', 'UF'),
    domicilioid = id,
    psu         = paste(a, uf, am$psu,    sep = '_'),
    strata      = paste(a, uf, am$strata, sep = '_'),
    peso        = x('peso'),
    pessoas_dom = x('pessoas'),
    cond_dom    = cond,
    sexo        = sexo,
    raca        = if (is.na(dic$v[['cor']])) 'Nd' else .traduzir(x('cor'), k$cor, padrao = 'Nd'),
    idade       = idade,
    # Em todos os anos, no padrão de 8 anos do ensino fundamental
    escol       = pmax(estudo - (7 - k$entrada), 0)
  )

  # ARRANJO E COMPOSIÇÃO DO DOMICÍLIO ----
  comp <- data.table(
    domicilioid = id,
    na_renda    = !cond %in% k$fora_da_renda,  # moradores cuja renda entra no total
    conjuge     = cond %in% k$conjuge,
    filho       = cond %in% k$filho,
    outros      = cond %in% k$nao_parente
  )[, lapply(.SD, sum), by = domicilioid]
  comp[, sexo_resp := res[cond_dom == 1][comp, on = 'domicilioid', mult = 'first']$sexo]
  comp <- comp[match(id, domicilioid)]

  res[, `:=`(
    pessoas_fam      = comp$na_renda,
    arranjo_familiar = paste0(comp$sexo_resp, fifelse(comp$conjuge > 0, 'S', 'N'), fifelse(comp$filho > 0, 'S', 'N')),
    agregados        = fifelse(comp$outros > 0, 'S', 'N')
  )]

  # MORADIA ----
  comodos <- x('comodos')
  comodos[!comodos %between% c(1, 30)] <- NA

  res[, `:=`(
    D1 = .alguma(.privado(x('parede'), k$parede), .privado(x('telhado'), k$telhado)),
    D2 = as.double(fifelse(pessoas_dom > 0, pessoas_dom, NA_real_) / comodos >= 3),
    D3 = .privado(x('posse'), k$posse)
  )]

  # SERVIÇOS BÁSICOS ----
  res[, `:=`(
    B1 = .agua(x, a, urbano),
    B2 = .saneamento(x, a, urbano, k),
    B3 = .privado(x('luz'), k$luz),
    B4 = .privado(x('lixo'), k$lixo)
  )]

  # PADRÃO DE VIDA ----
  renda <- x('renda')
  renda[renda %in% k$renda_ignorada | renda < 0] <- NA

  res[, rpc := round(renda / fifelse(pessoas_fam > 0, as.double(pessoas_fam), NA_real_), 2)]
  res[, `:=`(
    V1 = as.double(rpc < .linha_renda(a)),
    V2 = .bens(x, a, k)
  )]

  # EDUCAÇÃO, EMPREGO E PROTEÇÃO SOCIAL ----
  res[, c('E1', 'E2', 'E3') := .educacao(idade, x('frequenta'), estudo, k)]
  res[, `:=`(
    P1 = .emprego(x, a, idade),
    P2 = .protecao(x, idade, k, tem_pensao = 'pensionista' %in% names(dic$v))
  )]

  # SELECT FINAL ----
  res[, .(ano, uf, setor, area, domicilioid, psu, strata, peso, pessoas_dom, pessoas_fam,
          arranjo_familiar, agregados, cond_dom,
          sexo, raca, idade, escol, rpc,
          D1, D2, D3, B1, B2, B3, B4, V1, V2, E1, E2, E3, P1, P2)]
}


# ── Função pública ────────────────────────────────────────────────────────────

#' Prepara os indicadores intermediários para cálculo do MPI-LA a nível individual
#'
#' Detecta automaticamente o tipo de pesquisa a partir do ano presente nos dados.
#' Anos até 2015 → PNAD Anual; anos a partir de 2016 → PNAD Contínua.
#'
#' @param df data.frame ou data.table, criado por `process_pnad`, já filtrado
#' @param type Tipo de pesquisa: `'anual'` ou `'continua'`. Se `NULL` (padrão),
#'   detectado automaticamente a partir de `max(df$ano)`
#' @return data.table com indicadores intermediários do MPI-LA
#' @export

rowcalc_pnad <- function(df, type = NULL) {

  dt   <- data.table::as.data.table(df)
  anos <- sort(unique(dt[['ano']]))
  tipo <- .tipo_pesquisa(anos, type)

  if (any((anos >= 2016) != (tipo == 'continua'))) {
    stop('Anos incompatíveis com type = "', tipo, '": ', paste(anos, collapse = ', '))
  }

  data.table::rbindlist(lapply(anos, \(a) .rowcalc_ano(dt[ano == a])))
}
