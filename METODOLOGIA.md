# Metodologia do MPI-PNAD

Este documento descreve como o índice é calculado, o que foi adaptado e quais são os limites dos resultados. As regras em código estão em `R/comum/comum.R` (variáveis e códigos de cada ano) e `R/processamento/` (cálculo). Os resultados estão em [dpierf.github.io/MPI-PNAD](https://dpierf.github.io/MPI-PNAD/).

---

## 1. Resumo

| Item | Escolha |
|---|---|
| Índice | MPI-LA, índice de pobreza multidimensional para a América Latina (Santos *et al.*, 2015) |
| Método | Alkire-Foster, com 14 indicadores que valem 0 ou 1 |
| Corte de pobreza | *k* = 25% das privações ponderadas, o corte do artigo |
| Unidade | Domicílio |
| Dados | PNAD (1981–2015) e PNAD Contínua, visita 1 (2016 em diante) |
| Cobertura | 39 anos e 4,29 milhões de domicílios, até 2025 |
| Linha de renda | R$ 684 por pessoa, a preços de dezembro de 2025, fixa em termos reais |

**Anos sem resultado:** 1991, 1994, 2000 e 2010, sem PNAD, e 2020 e 2021, fora da série porque a pandemia afetou a coleta da visita 1.

---

## 2. Como o índice é calculado

1. Em cada domicílio, verificam-se 14 privações. Cada uma vale 1 (há privação) ou 0 (não há).
2. As privações são somadas com seus pesos. O resultado é o **score**, de 0 a 1.
3. O domicílio é **pobre** quando o score é de 0,25 ou mais.
4. Os resultados são resumidos em três medidas, sempre com os pesos amostrais do IBGE:

| Medida | O que diz |
|---|---|
| **H**, incidência | % de domicílios pobres |
| **A**, intensidade | % média de privações entre os domicílios pobres |
| **MPI** = H × A | Junta quantos são pobres e o quanto são pobres |

Se falta resposta em qualquer indicador, o domicílio fica sem score e sai do cálculo. Isso acontece com 1% a 5% dos domicílios, conforme o ano, até 2015 e com praticamente nenhum desde 2016.

Duas situações têm regra própria. Sem ninguém de 20 anos ou mais, não há privação em escolaridade. Sem ninguém de 16 anos ou mais, há privação em proteção social.

---

## 3. Os 14 indicadores

| Dimensão | Indicador | Peso | Há privação quando |
|---|---|---|---|
| **Moradia** (2/9) | Materiais (D1) | 2/27 | A parede ou o telhado é de material não durável |
| | Espaço (D2) | 2/27 | Há três ou mais pessoas por cômodo |
| | Posse (D3) | 2/27 | O imóvel é cedido ou está em outra condição que não própria ou alugada |
| **Serviços básicos** (2/9) | Água (B1) | 1/18 | Urbano: não há rede geral canalizada dentro de casa. Rural: não há rede, poço nem nascente na propriedade |
| | Saneamento (B2) | 1/18 | Não há banheiro, o banheiro é compartilhado ou o esgoto não vai para rede nem fossa séptica |
| | Energia (B3) | 1/18 | Não há eletricidade |
| | Lixo (B4) | 1/18 | Não há coleta, direta ou indireta |
| **Padrão de vida** (2/9) | Renda (V1) | 4/27 | A renda por pessoa fica abaixo da linha |
| | Bens (V2) | 2/27 | Não há geladeira nem máquina de lavar |
| **Educação** (2/9) | Frequência (E1) | 2/27 | Alguém de 6 a 17 anos está fora da escola |
| | Atraso (E2) | 2/27 | Alguém de 6 a 17 anos tem mais de dois anos de atraso |
| | Escolaridade (E3) | 2/27 | Ninguém de 20 anos ou mais atingiu o mínimo: 8 anos de estudo, ou 4 para quem tem 60 anos ou mais |
| **Emprego e proteção social** (1/9) | Emprego (P1) | 2/27 | Alguém de 15 a 65 anos está sem trabalho, fora da força de trabalho ou trabalha sem remuneração |
| | Proteção (P2) | 1/27 | Ninguém de 16 anos ou mais contribui para a previdência nem recebe aposentadoria ou pensão |

Fonte: adaptado de Santos *et al.* (2015, Tabela 2, p. 7-8, e errata) e de Maria (2016, Quadro 2, p. 141-142).

### Variáveis usadas em cada período

O IBGE muda nomes e códigos entre os anos. As variáveis abaixo foram conferidas nos dicionários de cada ano, e os códigos estão em `.dicionario()`, no `comum.R`.

| Indicador | 1981–1990 | 1992–2015 | 2016 em diante |
|---|---|---|---|
| D1 | V0203, V0205 | V0203, V0204 | S01002, S01003 |
| D2 | V0107, V0211 | V0105, V0205 | V2001, S01005 |
| D3 | V0212 | V0207 | S01017 |
| B1 | V0206 | V0211 a V0214 | S01007, S01010 |
| B2 | V0207, V0208 | V0215, V0216, V0217 | S01011 ou S01011A; S01012 ou S01012A |
| B3 | V0210 | V0219 | S01014 |
| B4 | V0209 | V0218 | S01013 |
| V1 | V0410 | V4614 | VD5007 |
| V2 | V0216 | V0228, V0230 | S01023, S01024 |
| E1 | V0314 | V0602 | V3002 |
| E2, E3 | V0318 | V4703 (até 2006), V4803 | VD3005 |
| P1 | V0501, V0505 | V4704, V4705 ou V4805, V4706 | VD4001, VD4002, V4012 |
| P2 | V0511, V5280, V5281 | V4711, V9122, V9123 | VD4012, V5004A |

Em 2001, as variáveis de trabalho têm outros nomes: V4754, V4755, V4756 e V4761.

---

## 4. A linha de renda

A linha é **metade do salário mínimo real médio de 2012 a 2019**: R$ 684,21 por pessoa, a preços de dezembro de 2025. É a mesma, em termos reais, em todos os anos.

**Por que uma linha fixa.** Com meio salário mínimo de cada ano, a linha subiria junto com o próprio mínimo. A pobreza poderia aumentar só porque o mínimo teve ganho real.

**Por que 2012–2019.** Nesse período, o mínimo real ficou quase estável, e a média evita depender de um único ano. A ideia vem dos períodos de referência usados em estudos do clima, como os do IPCC.

**Como a renda é corrigida.** Usa-se o IPCA (Banco Central, série 433), com referência em setembro na PNAD e em julho na PNAD Contínua. As trocas de moeda até o real são convertidas antes. A renda do domicílio é dividida pelos moradores, sem contar pensionistas, empregados domésticos e seus parentes.

---

## 5. O que muda em relação ao MPI-LA original

| Tema | Santos *et al.* (2015) | MPI-PNAD | Motivo |
|---|---|---|---|
| Unidade | Pessoas | Domicílios | As privações são do domicílio, e a unidade dá continuidade à pesquisa de origem |
| Lixo | Não existe | Incluído | Mede acesso a um serviço básico; os quatro serviços dividem os mesmos 2/9 |
| Energia | Inclui o combustível de cozinha | Só eletricidade | Permite comparar todos os anos |
| Emprego | Inclui só os desalentados entre os inativos | Inclui todos os inativos | Escolha do autor |
| Proteção social | Também há privação se ninguém tem seguro-saúde contributivo | Só previdência, aposentadoria e pensão | A PNAD não pergunta sobre seguro-saúde contributivo. Planos de saúde aparecem só em suplementos, como os de 1998, 2003 e 2008 |
| Materiais | Inclui o piso | Só parede e telhado | O piso não é perguntado em todos os anos |
| Bens | Inclui o carro | Geladeira e máquina de lavar | O carro não é perguntado em todos os anos |
| Cômodos | Desconta um cômodo no Brasil | Sem desconto | Usa o número informado na pesquisa |

**Por que o MPI-LA de 2015.** Em 2025, a CEPAL e o PNUD lançaram um novo índice de pobreza multidimensional para a região, com 12 indicadores em quatro dimensões (CEPAL; PNUD, 2025). Este projeto segue o de 2015 porque é um esforço de atualização, aperfeiçoamento e aprofundamento da dissertação que o usou, viabilizado por ferramentas de IA generativa. Não se trata de preferir um índice ao outro.

O corte de 25% é o do artigo. Outros cortes aparecem só na análise de sensibilidade (seção 8).

---

## 6. Adaptações entre os anos

- **Água, na zona rural.** "Na propriedade" só é perguntado de 1992 a 2015. Nos outros anos, a condição é aproximada pelo tipo de fonte e pela canalização.
- **Bens.** De 1981 a 1990, a pesquisa só pergunta pela geladeira. TV, fogão, carro e moto foram testados e não melhoram o indicador.
- **Saneamento, de 2016 a 2018.** Uma única resposta reúne fossa séptica e rudimentar. Ela conta como adequada no urbano e como privação no rural. **Não compare urbano e rural nesses anos.**
- **Fossa rudimentar no rural** é sempre privação, embora seja comum nessas áreas.
- **Banheiro compartilhado** só é identificado até 2015.
- **Anos de estudo.** A PNAD Contínua segue o ensino fundamental de nove anos. O mínimo passa de 8 para 9 anos e de 4 para 5 anos, e a idade de entrada, de 7 para 6. No perfil dos moradores, tudo é apresentado no padrão antigo, de oito anos.
- **Cor ou raça.** Os códigos de parda e amarela foram trocados pelo IBGE em 1992, e o cálculo leva isso em conta. Não há o dado em 1981 e de 1983 a 1985.
- **Desenho amostral até 1990.** Unidade primária e estrato são reconstruídos do número de controle, e o estrato é só a UF. As margens de erro desses anos são aproximadas.
- **1993.** O arquivo de origem traz 1.101 domicílios com o identificador danificado, religados aos moradores por UF, controle e série.

### Arranjos domiciliares

| Arranjo | Definição |
|---|---|
| Casal com filhos | Há cônjuge e filhos |
| Casal sem filhos | Há cônjuge, sem filhos |
| Monoparental | Há filhos, sem cônjuge |
| Unipessoal | A pessoa mora sozinha |
| Outros | Não há cônjuge nem filhos, mas há outros parentes ou não parentes |

Cada arranjo é separado pelo sexo da pessoa de referência. Enteados contam como filhos, como o próprio IBGE fazia até 2015. Pensionistas e empregados domésticos não contam como companhia.

---

## 7. Como ler os resultados

- **Mulheres como referência em casais.** Até os anos 1990, são poucas entrevistas. O aumento posterior reflete também uma mudança estrutural na percepção do papel da mulher nos lares. A classificação é mantida em toda a série para permitir a comparação no longo prazo.
- **Região Norte.** O Tocantins entra na região em 1992: sem ele, a alta do MPI entre 1990 e 1992 cairia de 0,061 para 0,034. Em 2004, entra a área rural de Rondônia, Acre, Amazonas, Roraima, Pará e Amapá, o que explica toda a alta daquele ano: só na área urbana desses estados, o MPI cai de 0,217 para 0,196.
- **Quem mora sozinho.** Cerca de 20% têm renda de exatamente um salário mínimo. Em valores de dezembro de 2025, o mínimo passou de R$ 651 em 1999 para R$ 751 em 2001 e cruzou a linha. A pobreza de renda do grupo caiu de 34% para 12%.
- **1986.** A queda e a reversão em 1987 acompanham o Plano Cruzado e são conhecidas na literatura (seção 9).
- **Mapas.** Grupos com menos de 30 entrevistas aparecem em cinza.
- **Quebra de 2016.** As regras foram ajustadas para tornar as duas pesquisas comparáveis: 20,6% de domicílios pobres em 2015 e 20,5% em 2016. Pequenas diferenças ainda podem existir.

---

## 8. Sensibilidade ao corte

| % de domicílios pobres | 1981 | 1995 | 2005 | 2015 | 2025 |
|---|---|---|---|---|---|
| ***k* = 25% (oficial)** | **63,2** | **48,7** | **36,0** | **20,6** | **14,8** |
| *k* = 33% | 55,2 | 38,4 | 24,2 | 11,0 | 6,7 |

A tendência é a mesma em todos os cortes, mas o nível recente depende bastante do valor de *k*. Em 2025, 4,6% dos domicílios têm score de 25,9%, logo acima do corte. Sem eles, a pobreza seria de 10,1%. Três em cada quatro somam exatamente três privações: renda, emprego e proteção social.

---

## 9. Comparação com outras medidas

### Banco Mundial

A Plataforma de Pobreza e Desigualdade (PIP), do Banco Mundial (World Bank, 2026), calcula a pobreza **monetária** do Brasil com a PNAD e a PNAD Contínua. A comparação usa a linha de US$ 8,30 por dia, em paridade de poder de compra de 2021, de 1981 a 2024. Os níveis não são comparáveis: o Banco Mundial conta pessoas e só olha a renda, e o MPI-PNAD conta domicílios e reúne 14 privações. Interessa se **as duas séries se movem juntas**.

| | 1981 | 1983 | 1986 | 1987 | 1993 | 1995 | 2003 | 2014 | 2019 | 2024 |
|---|---|---|---|---|---|---|---|---|---|---|
| Banco Mundial, % de pessoas | 68,9 | 73,9 | 51,6 | 61,3 | 66,0 | 54,8 | 50,9 | 26,4 | 28,0 | 20,6 |
| MPI-PNAD, % de domicílios (H) | 63,2 | 63,4 | 54,0 | 57,3 | 55,8 | 48,7 | 39,4 | 19,8 | 19,3 | 15,3 |

- **Trajetória.** A correlação entre as séries é de 0,99, em 38 anos.
- **Movimentos.** Entre anos seguidos, a correlação das variações é de 0,86, e as duas vão na mesma direção em 78% das vezes.
- **Por fase.** A correlação é de 0,79 até 1993, de 0,98 entre 1995 e 2014 e de 0,96 desde 2015. É menor no início porque a renda oscilou muito com a inflação, e as demais privações, não.

**Onde elas diferem:** em 1986, com o Plano Cruzado, a pobreza monetária cai 18 pontos em um ano, e a multidimensional, 5. De 1995 a 2003, a monetária recua 4 pontos, e a multidimensional, 9. No primeiro caso, o índice filtra um choque passageiro. No segundo, registra melhoras em serviços, bens e educação que a renda não mostra.

### Sonia Rocha

Sonia Rocha é referência no estudo da pobreza de longo prazo no Brasil. Em trabalho apresentado no XXV Fórum Nacional, em maio de 2013, e citado por Alves (2013), ela mostra a pobreza de renda caindo de cerca de 70% em 1970 para 10% em 2011. As fases são parecidas com as encontradas aqui: queda pontual em 1986, redução com o Plano Real e queda contínua a partir de 2003. O nível é outro, porque a linha dela é mais baixa.

Seu livro sobre transferências de renda (Rocha, 2013) complementa essa leitura: trata da história desses programas desde os anos 1970, com medidas de tamanho, focalização e custo.

Rocha (2000) também critica linhas definidas como fração do salário mínimo, porque não garantem as necessidades básicas e ignoram o custo de vida de cada região. A crítica vale, em parte, para a linha usada aqui. Fixá-la em termos reais evita as oscilações do mínimo, e a renda é só um dos 14 indicadores, mas **a diferença de custo entre regiões continua como limitação**.

---

## 10. Modelos

Os modelos mostram quais características estão **associadas** à pobreza, com as demais iguais. Não indicam causa. Cada período tem os seus: 1981–1993, 1995–2002, 2003–2007, 2008–2014, 2015–2018 e 2019 em diante.

| Pergunta | Modelo |
|---|---|
| Quem é pobre? | Logit para score de 25% ou mais (modelo principal) |
| A desigualdade muda com a gravidade? | O mesmo logit em vários cortes: alguma privação, 10%, 20%, 25%, 33%, 40% e 50% (regressão de distribuição) |
| Entre os pobres, quem acumula mais? | Logit fracionário do score, só entre os domicílios pobres |

**Características:** arranjo por sexo da referência, região, situação urbana ou rural, área metropolitana, cor ou raça, faixa de idade da pessoa de referência e presença de agregados.

**O que levar em conta:**

- **A escolaridade fica fora do modelo principal**, porque já faz parte do índice. Uma segunda versão a inclui. Com ela, a razão de chances de pretos em relação a brancos em 2019–2025 cai de 1,63 para 1,27.
- **Domicílios sem cor definida não entram.** Por isso, os modelos do primeiro período não usam 1981 nem 1983 a 1985.
- **Erros-padrão** são agrupados pela unidade primária de amostragem. Os estratos não são usados, o que tende a deixar as margens um pouco maiores.
- **As porcentagens estimadas** supõem que todos os domicílios do período tivessem aquela característica, mantendo o resto como é.

### Estimativa por perfil

Para cada combinação de características que existe na pesquisa, há uma porcentagem estimada, com margem, ao lado da observada. Esse modelo inclui combinações de arranjo com idade e situação, e de região com situação e área. Nas combinações com 300 entrevistas ou mais, o erro médio no corte de 25% é de 2,2 pontos, ponderado pelo número de entrevistas (sem ponderação, é de 2,6).

**A margem reflete só a amostra, e não a simplificação do modelo.** Nessas combinações, a porcentagem observada fica dentro dela em apenas 26% dos casos. Por isso, as duas devem ser lidas juntas.

---

## 11. Níveis de pobreza

Os domicílios são reunidos em 2.427 grupos, por período, UF, situação, área e arranjo. Os grupos com privações parecidas nas cinco dimensões são juntados pelo método de Ward, em que cada grupo pesa conforme o número de domicílios.

Com quatro níveis, o agrupamento explica 77% das diferenças entre os grupos:

| Nível | % dos domicílios | % de pobres |
|---|---|---|
| 1 | 39 | 11 |
| 2 | 39 | 32 |
| 3 | 15 | 66 |
| 4 | 8 | 92 |

São **faixas de uma escala**, e não tipos bem separados: a silhueta média é de 0,23, um valor baixo. Os níveis são calculados uma única vez para toda a série, para que o nível 1 signifique o mesmo em qualquer ano.

---

## 12. Painel

O painel mostra resultados já calculados, e não microdados. Só são publicados recortes com **30 entrevistas ou mais**. A intensidade aparece quando há ao menos 30 domicílios pobres no recorte.

A aba Explorar traz valores **observados**. A aba Modelos traz valores **estimados**, com as demais características iguais. Por isso, os dois não coincidem.

---

## 13. Relação com a dissertação

O projeto atualiza e amplia a dissertação de mestrado do autor (Maria, 2016), que cobria de 1995 a 2014. **Os resultados não são diretamente comparáveis:**

- a dissertação contava famílias, e aqui se contam domicílios, porque a PNAD Contínua não permite identificar adequadamente as famílias dentro do domicílio;
- as regras agora seguem o artigo original, com as mudanças da seção 5;
- os cálculos, antes feitos à mão em SAS e SPSS, foram refeitos em R e conferidos por testes automáticos.

---

## 14. Limitações

- O índice mede privações, e não suas causas.
- Privações dentro do domicílio, como as diferenças entre homens e mulheres da mesma casa, não aparecem.
- A qualidade dos serviços não é avaliada: ter rede de água não garante água todos os dias.
- As margens de erro não são publicadas. Diferenças pequenas entre grupos ou anos devem ser lidas com cautela.
- A linha de renda não considera o custo de vida de cada região.
- Sem a área rural do Norte até 2003, a pobreza da região é subestimada nesse período.

---

## Referências

Elaboradas conforme a ABNT NBR 6023:2025.

ALVES, José Eustáquio Diniz. A redução da pobreza no Brasil entre 1970 e 2011. **EcoDebate**, [S. l.], 26 jul. 2013. Disponível em: https://www.ecodebate.com.br/2013/07/26/a-reducao-da-pobreza-no-brasil-entre-1970-e-2011-artigo-de-jose-eustaquio-diniz-alves/. Acesso em: 23 dez. 2026.

CEPAL; PNUD. **Índice de pobreza multidimensional para América Latina**. Santiago: CEPAL, 2025. (LC/PUB.2025/3-P). Disponível em: https://www.cepal.org/es/publicaciones/81425-indice-pobreza-multidimensional-america-latina. Acesso em: 23 dez. 2026.

MARIA, Pier Francesco De. **Família e pobreza**: arranjos no Pós-Real (1995-2014). 2016. Dissertação (Mestrado em Demografia) – Instituto de Filosofia e Ciências Humanas, Universidade Estadual de Campinas, Campinas, 2016. DOI: https://doi.org/10.47749/T/UNICAMP.2016.971027.

ROCHA, Sonia. **Pobreza e desigualdade no Brasil**: o esgotamento dos efeitos distributivos do Plano Real. Rio de Janeiro: Ipea, 2000. (Texto para discussão, n. 721). Disponível em: https://repositorio.ipea.gov.br/server/api/core/bitstreams/c93e8aa0-4dbd-4136-aad9-63ac5b2c1d18/content. Acesso em: 23 dez. 2026.

ROCHA, Sonia. **Transferências de renda no Brasil**: o fim da pobreza? Rio de Janeiro: Elsevier, 2013.

SANTOS, Maria Emma; VILLATORO, Pablo; MANCERO, Xavier; GERSTENFELD, Pascual. **A multidimensional poverty index for Latin America**. Oxford: OPHI, 2015. (OPHI working paper, n. 79). Disponível em: https://www.ophi.org.uk/sites/default/files/2024-01/OPHIWP079_0.pdf. Acesso em: 23 dez. 2026.

WORLD BANK. **Poverty and Inequality Platform**. Versão 20260922_2021_01_02_PROD. Washington, DC, 2026. Base de dados. Disponível em: https://pip.worldbank.org. Acesso em: 23 dez. 2026.

---

## Referências sugeridas

Leituras para aprofundar os temas deste projeto. A lista não é exaustiva.

**Medição da pobreza multidimensional**

- ALKIRE, Sabina; FOSTER, James. Counting and multidimensional poverty measurement. **Journal of Public Economics**, Amsterdam, v. 95, n. 7-8, p. 476-487, 2011. DOI: https://doi.org/10.1016/j.jpubeco.2010.11.006.
- ALKIRE, Sabina; FOSTER, James; SETH, Suman; SANTOS, Maria Emma; ROCHE, José Manuel; BALLON, Paola. **Multidimensional poverty measurement and analysis**. Oxford: Oxford University Press, 2015. DOI: https://doi.org/10.1093/acprof:oso/9780199689491.001.0001.
- PNUD; OPHI. **2025 Global Multidimensional Poverty Index (MPI)**: overlapping hardships: poverty and climate hazards. New York: PNUD, 2025. Disponível em: https://hdr.undp.org/content/2025-global-multidimensional-poverty-index-mpi. Acesso em: 23 dez. 2026.
- SANTOS, Maria Emma; VILLATORO, Pablo. A multidimensional poverty index for Latin America. **Review of Income and Wealth**, [S. l.], v. 64, n. 1, p. 52-82, Mar. 2018. DOI: https://doi.org/10.1111/roiw.12275. Versão publicada em periódico do índice usado aqui.

**Pobreza no Brasil**

- BARROS, Ricardo Paes de; CARVALHO, Mirela de; FRANCO, Samuel. **Pobreza multidimensional no Brasil**. Rio de Janeiro: Ipea, 2006. (Texto para discussão, n. 1227). Disponível em: https://repositorio.ipea.gov.br/bitstream/11058/1688/1/TD_1227.pdf. Acesso em: 23 dez. 2026.
- IBGE. **Pesquisa de orçamentos familiares 2017-2018**: perfil das despesas no Brasil: indicadores de qualidade de vida. Rio de Janeiro: IBGE, 2021. Disponível em: https://biblioteca.ibge.gov.br/visualizacao/livros/liv101886.pdf. Acesso em: 23 dez. 2026.
- KAGEYAMA, Angela; HOFFMANN, Rodolfo. Pobreza no Brasil: uma perspectiva multidimensional. **Economia e Sociedade**, Campinas, v. 15, n. 1, p. 79-112, jan./jun. 2006. Disponível em: https://www.eco.unicamp.br/images/arquivos/artigos/603/05-kageyama_hoffmann.pdf. Acesso em: 23 dez. 2026.
- ROCHA, Sonia. **Pobreza no Brasil**: afinal, de que se trata? Rio de Janeiro: FGV, 2003.

**Arranjos domiciliares e pobreza**

- BARROS, Ricardo Paes de; FOX, Louise; MENDONÇA, Rosane. Female-headed households, poverty, and the welfare of children in urban Brazil. **Economic Development and Cultural Change**, Chicago, v. 45, n. 2, p. 231-257, 1997. DOI: https://doi.org/10.1086/452272.

**Modelos usados**

- CHERNOZHUKOV, Victor; FERNÁNDEZ-VAL, Iván; MELLY, Blaise. Inference on counterfactual distributions. **Econometrica**, [S. l.], v. 81, n. 6, p. 2205-2268, 2013. DOI: https://doi.org/10.3982/ECTA10582. Base dos modelos em vários cortes.
- PAPKE, Leslie E.; WOOLDRIDGE, Jeffrey M. Econometric methods for fractional response variables with an application to 401(k) plan participation rates. **Journal of Applied Econometrics**, [S. l.], v. 11, n. 6, p. 619-632, Nov. 1996. DOI: https://doi.org/10.1002/(SICI)1099-1255(199611)11:6%3C619::AID-JAE418%3E3.0.CO;2-1. Base do modelo de intensidade.
