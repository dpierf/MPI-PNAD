# MPI-PNAD: pobreza multidimensional no Brasil

**[Resultados](https://dpierf.github.io/MPI-PNAD/)** · **[Painel](https://dpierf.github.io/MPI-PNAD/painel/)** · **[Metodologia](METODOLOGIA.md)** · **[Uso anual](#uso-anual)** · **[Como citar](#como-citar)**

Calcula e acompanha a pobreza multidimensional nos domicílios brasileiros desde 1981, com os microdados da PNAD e da PNAD Contínua, do IBGE. O índice é o **MPI-LA** (Santos *et al.*, 2015), adaptado para que os 39 anos da série sejam comparáveis.

O projeto é um *pipeline* em R, executado uma vez por ano, quando o IBGE divulga a visita 1 da PNAD Contínua.

---

## Resultados

**[dpierf.github.io/MPI-PNAD](https://dpierf.github.io/MPI-PNAD/)**: evolução, dimensões, arranjos domiciliares, cor ou raça, urbano e rural, mapas por estado, análise de sensibilidade e dados para baixar.

<!-- resultados:inicio (tabela atualizada pelo pipeline) -->
| | 1981 | 1995 | 2005 | 2015 | 2025 |
|---|---|---|---|---|---|
| Domicílios pobres (H) | 63,2% | 48,7% | 36,0% | 20,6% | 14,8% |
| Índice (MPI) | 0,339 | 0,224 | 0,144 | 0,072 | 0,049 |
<!-- resultados:fim -->

As regras, as adaptações entre os anos e as limitações estão em **[METODOLOGIA.md](METODOLOGIA.md)**.

O **[painel](https://dpierf.github.io/MPI-PNAD/painel/)** permite escolher recortes por estado, ano, cor, arranjo e outras características, e traz os modelos e os níveis de pobreza. Ele substitui o [painel anterior](https://huggingface.co/spaces/dpierf/mpi-pnad), que tem números e regras antigos.

---

## Autoria

**Pier Francesco De Maria**  
Doutor em Demografia (2018), pela Universidade Estadual de Campinas (Unicamp)

[![Lattes](https://img.shields.io/badge/Lattes-CNPq-blue)](http://lattes.cnpq.br/8532403786219091)   [![ORCID](https://img.shields.io/badge/ORCID-0000--0003--1389--3082-green)](https://orcid.org/0000-0003-1389-3082)   [![Email](https://img.shields.io/badge/Email-dpierf%40gmail.com-red)](mailto:dpierf@gmail.com)   [![LinkedIn](https://img.shields.io/badge/LinkedIn-Pier%20F.%20De%20Maria-blue?logo=linkedin)](https://www.linkedin.com/in/dpierf)

---

## Uso anual

1. Abra `MPI-PNAD.Rproj` no RStudio.
2. Em `config/pipeline.yml`, informe o ano divulgado. Exemplo: `ano_novo: 2026`.
3. Rode `R/rodar_pipeline.R`.
4. Leia o relatório em `logs/`, na pasta com a data da execução.
5. Abra `docs/index.html` e confira a página, inclusive as ressalvas escritas, que não mudam sozinhas. O painel só abre por um servidor; para vê-lo antes de publicar, instale o pacote `servr` e rode `servr::httd('docs')` no R.
6. Envie as mudanças ao GitHub. A página é atualizada em seguida.

Antes de calcular, o pipeline **compara o dicionário do ano novo com o do ano anterior**. Se o IBGE mudou algum código que afeta o índice, ele para e lista as mudanças. Depois de ajustar o que for preciso em `R/comum/comum.R`, inclua o ano em `dicionario_conferido` e rode de novo.

### Se o servidor do IBGE não responder

Algumas redes bloqueiam o servidor de arquivos do IBGE. Nesse caso, baixe os arquivos em outra rede e coloque-os nestas pastas:

| Arquivo | Pasta |
|---|---|
| `PNADC_<ano>_visita1*.zip` e `input_PNADC_<ano>_visita1*.txt` | `data/01_raw/pnadc` |
| `dicionario_PNADC_microdados_<ano>_visita1*.xls` | `data/01_raw/pnadc/dicts` |

A leitura a partir de arquivos locais foi testada de ponta a ponta. O *download* direto do IBGE ainda não foi, por esse mesmo bloqueio.

---

## Etapas do pipeline

Cada etapa é ligada ou desligada em `config/pipeline.yml`.

| Etapa | O que faz | Padrão |
|---|---|---|
| `testes` | Confere as regras com mais de mil testes, em segundos | ligada |
| `coleta` | Confere o dicionário, baixa e lê os anos que faltam e atualiza o IPCA | ligada |
| `indice` | Calcula os indicadores e o índice, um domicílio por linha | ligada |
| `resumo` | Grava a tabela por ano e avisa se algum ano já publicado mudou | ligada |
| `pagina` | Atualiza os dados da página em `docs/` | ligada |
| `graficos` | Gera as figuras da análise descritiva em `output/figures` | desligada |
| `modelos` | Estima quem é pobre, em que gravidade e com que intensidade | ligada |
| `clusters` | Agrupa os domicílios em níveis de pobreza | ligada |
| `painel` | Atualiza os dados do painel em `docs/painel/`, a partir das duas anteriores | ligada |

Se uma das quatro primeiras falhar, as seguintes não rodam. As demais são independentes entre si.

### Outras opções

| Opção | Para que serve |
|---|---|
| `refazer_anos` | Refaz anos já processados, por exemplo quando o IBGE relança uma pesquisa |
| `corte_k` | Corte de pobreza. O oficial é 0,25 |
| `cortes_sensibilidade` | Cortes calculados para comparação |
| `nucleos` | Quantos anos são calculados ao mesmo tempo |

---

## Primeira execução

Os microdados não estão no repositório. Sem eles, o pipeline baixa a PNAD de 1981 a 2015 da página do [Centro de Estudos da Metrópole (CEM/USP)](https://centrodametropole.fflch.usp.br/pt-br/download-de-dados), que guarda parte dos arquivos no Google Drive. Para a PNAD Contínua, use `refazer_anos` com os anos desejados, de 2016 em diante, ou coloque os arquivos nas pastas indicadas acima.

Pacotes necessários:

```r
install.packages(c(
  'archive', 'arrow', 'bit64', 'data.table', 'dplyr', 'fs', 'furrr', 'future', 'glue', 'googledrive',
  'here', 'jsonlite', 'PNADcIBGE', 'purrr', 'rbcb', 'readxl', 'stringr', 'tibble', 'tidyr', 'yaml'
))

# Só para os modelos e os níveis de pobreza (já vêm com o R)
install.packages(c('cluster', 'Matrix'))

# Só para as figuras
install.packages(c('geobr', 'ggplot2', 'ggrepel', 'gt', 'progressr', 'RColorBrewer', 'scales', 'sf', 'showtext', 'sysfonts'))
```

Se faltar algum, o pipeline avisa e mostra o comando para instalar.

---

## Estrutura de pastas

```
MPI-PNAD/
├── config/
│   ├── pipeline.yml               # único arquivo a editar no uso anual
│   └── ipca.csv                   # IPCA mensal, atualizado pelo pipeline
├── R/
│   ├── rodar_pipeline.R           # execução
│   ├── orquestrador/              # ordem das etapas, validações e relatório
│   ├── comum/comum.R              # variáveis e códigos de cada ano, pesos, linha de renda
│   ├── coleta/                    # 00 a 02: IBGE, download e leitura
│   ├── processamento/             # 03 a 06: moradores, domicílios, índice e resumo
│   ├── resultados/                # 07 a 09, 11 e 12: figuras, modelos, clusters, página e painel
│   └── painel/                    # 10: painel anterior (Shiny), guardado como referência
├── tests/rodar_testes.R           # testes das regras
├── docs/                          # página de resultados e, em painel/, o painel
├── output/tables/                 # tabela-resumo por ano
├── exemplos/                      # uso dos resultados com um modelo de linguagem
├── METODOLOGIA.md
└── data/, logs/, output/figures/, output/modelos/  # criadas pelo pipeline, fora do repositório
```

O repositório traz só código e resultados agregados. Microdados e bases por domicílio ficam em `data/`, fora do GitHub.

---

## Como citar

> MARIA, Pier Francesco De. **MPI-PNAD**: pobreza multidimensional no Brasil. [S. l.]: GitHub, 2026. Disponível em: https://github.com/dpierf/MPI-PNAD. Acesso em: dia mês ano.

Ao citar um número, informe também a data da edição, que aparece no fim da página.

O projeto dá continuidade à dissertação de mestrado do autor:

> MARIA, Pier Francesco De. **Família e pobreza**: arranjos no Pós-Real (1995-2014). 2016. Dissertação (Mestrado em Demografia) – Instituto de Filosofia e Ciências Humanas, Universidade Estadual de Campinas, Campinas, 2016. DOI: https://doi.org/10.47749/T/UNICAMP.2016.971027.

O índice segue:

> SANTOS, Maria Emma; VILLATORO, Pablo; MANCERO, Xavier; GERSTENFELD, Pascual. **A multidimensional poverty index for Latin America**. Oxford: OPHI, 2015. (OPHI working paper, n. 79). Disponível em: https://www.ophi.org.uk/sites/default/files/2024-01/OPHIWP079_0.pdf. Acesso em: 23 dez. 2026.

---

## Uso de Inteligência Artificial Generativa (GenAI)

Este projeto foi desenvolvido em colaboração extensiva com grandes modelos de linguagem (LLMs) da Anthropic. Ele atualiza, aperfeiçoa e aprofunda uma dissertação de mestrado de 2016, feita sem essas ferramentas. Esta seção declara como elas foram usadas.

### Normas seguidas

| Norma | O que pede |
|---|---|
| [Portaria CNPq nº 3.004](https://ses.sp.bvs.br/wp-content/uploads/2026/11/U_PT-MCTI-CNPq-3004_161126.pdf), de 16/11/2026 | Declarar a ferramenta e a versão, a fase da pesquisa e a finalidade (art. 4º). O pesquisador responde por todo o conteúdo e pela validação final (art. 6º) |
| [Portaria CNPq nº 2.664](https://ppgcs.ufba.br/sites/ppgcs.ufba.br/files/portaria_cnpq_no_2.664_de_6_de_marco_de_2026_-_portaria_cnpq_no_2.664_de_6_de_marco_de_2026_-_dou_-_imprensa_nacional.pdf), de 06/03/2026 | Declarar o uso em qualquer fase da pesquisa (art. 9º) |
| [Portaria Capes nº 494](https://www.gov.br/capes/pt-br/assuntos/noticias/capes-publica-portaria-com-diretrizes-para-o-uso-da-inteligencia-artificial-na-pos-graduacao-e-em-pesquisas), de 10/12/2026 | Declarar, no próprio trabalho, os sistemas e a finalidade (art. 14). Manter supervisão humana e não substituir nem ocultar a participação intelectual do autor (arts. 29 e 30) |
| [Deliberação CONSU-A-005/2026](https://www.pg.unicamp.br/norma/32327/0), da Unicamp | Declarar o uso de forma explícita, manter a autoria humana e verificar os resultados (art. 3º) |
| Recomendações do ICMJE, do COPE e da WAME | Identificar a ferramenta, descrever o uso e não listar a IA como autora |

O autor é usuário da Plataforma Lattes e, por isso, está entre os agentes a que se aplica a Política de Integridade do CNPq (Portaria nº 2.664, art. 4º, II). O projeto não é uma tese nem tem financiamento de agência; as demais normas são adotadas como referência.

### Declaração de uso

**Claude Sonnet 4.6** (16/03/2026 a 11/06/2026)

| Fase | Finalidade |
|---|---|
| Concepção | Arquitetura inicial, como pacote R |
| Coleta e tratamento | Primeiras versões dos códigos de *download*, leitura e filtragem da PNAD e da PNAD Contínua |
| Análise | Primeiras versões dos indicadores, do índice, dos gráficos, dos modelos (logit, ZOIB e quantílica), dos clusters e do painel em Shiny |
| Atualização | Inclusão da PNAD Contínua de 2025 |
| Redação | Documentação da primeira versão |

**Claude Opus 5.6**, por meio do Claude Code (23/12/2026)

| Fase | Finalidade |
|---|---|
| Revisão | Comparação dos dicionários do IBGE de todos os anos com o código e correção de erros |
| Concepção | Medição de alternativas metodológicas, com decisão do autor |
| Análise | Reescrita do cálculo, dos modelos e dos níveis de pobreza; testes automáticos |
| Divulgação | Orquestrador anual, página de resultados e painel |
| Redação | Busca de referências e normas, *README* e metodologia |

### Participação e responsabilidade do autor

- **Escolhas metodológicas.** As decisões foram todas do autor: unidade de análise, indicadores, cortes, linha de renda, adaptações entre os anos, arranjos e modelos. Parte das alternativas foi proposta e medida pelos modelos de linguagem. Depois de propostas, elas foram questionadas e postas à prova, e só foram implementadas com a aprovação do autor.
- **Validação da primeira versão.** O código foi lido linha a linha pelo autor, que testou casos de borda e questionou as escolhas.
- **Validação da revisão de 23/12/2026.** O autor definiu as regras e aprovou os resultados, comparados com a versão anterior. Os cálculos foram verificados por mais de mil testes automáticos, por contas independentes e pela comparação com os microdados.
- **Dados.** Os resultados usam microdados públicos do IBGE: a PNAD (1981 a 2015), obtida na página do CEM/USP, e a PNAD Contínua. A linha de renda usa o salário mínimo e o IPCA. Nenhum resultado usa dados gerados ou simulados por IA.
- **Referências.** As fontes foram localizadas com apoio de IA e conferidas quanto à existência. O que foi citado por meio de outra fonte está indicado no texto. O autor responde por todas as citações.

O autor mantém responsabilidade integral pela exatidão, integridade e originalidade deste trabalho, incluindo código, resultados e interpretações. As ferramentas de IA não são autoras.

---

## Licença

**GPL-3.0 © Pier Francesco De Maria.** Você pode usar, copiar e modificar o código, desde que atribua o trabalho ao autor, mantenha a mesma licença nas versões que distribuir e disponibilize o código-fonte delas. O texto completo está em [LICENSE.md](LICENSE.md).
