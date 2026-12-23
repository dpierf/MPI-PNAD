// MPI-PNAD: painel. Os dados vêm prontos de R/resultados/12_painel.R; aqui só se consulta e desenha

// Claro ou escuro: na primeira visita vale a configuração do aparelho; depois, a escolha da pessoa
(() => {
  const raiz = document.documentElement, botao = document.getElementById('tema'), sistema = matchMedia('(prefers-color-scheme: dark)');
  const escuro = () => raiz.dataset.tema ? raiz.dataset.tema === 'escuro' : sistema.matches;
  const rotular = () => { botao.textContent = escuro() ? 'Modo claro' : 'Modo escuro'; };
  botao.addEventListener('click', () => {
    raiz.dataset.tema = escuro() ? 'claro' : 'escuro';
    try { localStorage.setItem('mpi-tema', raiz.dataset.tema); } catch (e) {}
    rotular();
  });
  sistema.addEventListener('change', rotular);
  rotular();
})();

(async () => {
const D = window.PAINEL, MAPA = window.MAPA_UF;
const $ = id => document.getElementById(id);
const falhar = t => { $('espera').hidden = false; $('espera').textContent = t; };
if (!D || !MAPA) return falhar('Os dados não carregaram. Recarregue a página.');
if (typeof DecompressionStream === 'undefined') return falhar('Este navegador é antigo e não consegue abrir o painel. Atualize-o ou use outro. A página Resultados funciona normalmente.');

/* ---------- Ferramentas ---------- */
const el = (tag, props = {}, ...filhos) => { const e = document.createElement(tag); Object.assign(e, props); e.append(...filhos); return e; };
const NS = 'http://www.w3.org/2000/svg';
const sv = (tag, at) => { const e = document.createElementNS(NS, tag); for (const k in at) e.setAttribute(k, at[k]); return e; };
const num = (v, c = 1) => { if (v == null) return '–'; const t = Math.abs(v).toFixed(c); return (v < 0 && +t ? '−' : '') + t.replace('.', ','); };
const pct = (v, c = 1) => v == null ? '–' : num(100 * v, c) + '%';
const sinal = v => (v > 0 && +v.toFixed(1) ? '+' : '') + num(v);
const inteiro = v => v == null ? '–' : v.toLocaleString('pt-BR');
const teto = (v, passo = .1) => Math.max(passo, Math.ceil(v / passo - 1e-9) * passo);
// Topo do eixo: um múltiplo do espaço entre as linhas de grade
const passoGrade = m => m > .5 ? .2 : m > .2 ? .1 : .05, maximo = v => { const m = Math.max(...v); return Math.min(1, teto(m, passoGrade(m))); };
const cor = (v, max) => `background: color-mix(in srgb, var(--s1) ${Math.round(Math.min(1, Math.max(0, v / max)) * 42)}%, transparent)`;

const ANOS = D.anos, U = ANOS.length - 1, A0 = ANOS[0], A1 = ANOS[U], OFICIAL = D.ks.indexOf(D.k), PER = D.periodos, PU = PER.length - 1;
const REGIOES = ['Norte', 'Nordeste', 'Sudeste', 'Sul', 'Centro-Oeste'];
const UFS = { AC: 'Acre', AL: 'Alagoas', AM: 'Amazonas', AP: 'Amapá', BA: 'Bahia', CE: 'Ceará', DF: 'Distrito Federal', ES: 'Espírito Santo', GO: 'Goiás', MA: 'Maranhão', MG: 'Minas Gerais', MS: 'Mato Grosso do Sul', MT: 'Mato Grosso', PA: 'Pará', PB: 'Paraíba', PE: 'Pernambuco', PI: 'Piauí', PR: 'Paraná', RJ: 'Rio de Janeiro', RN: 'Rio Grande do Norte', RO: 'Rondônia', RR: 'Roraima', RS: 'Rio Grande do Sul', SC: 'Santa Catarina', SE: 'Sergipe', SP: 'São Paulo', TO: 'Tocantins' };
const TIPOS = ['Casal com filhos', 'Casal sem filhos', 'Unipessoal', 'Monoparental', 'Outros'];
const LUGARES = [[0, 'Brasil'], ...REGIOES.map((r, i) => [i + 1, r]), ...D.ufs.map((u, i) => [11 + i, UFS[u]]).sort((a, b) => a[1].localeCompare(b[1], 'pt-BR'))];
const NOME_LUGAR = Object.fromEntries(LUGARES);
const FILTROS = {
  lugar: ['Região ou estado', LUGARES], ano: ['Ano', [...ANOS].reverse().map(a => [a, String(a)])],
  setor: ['Situação', [[0, 'Todas'], [1, 'Urbano'], [2, 'Rural']]], area: ['Área', [[0, 'Todas'], [1, 'Região metropolitana'], [2, 'Resto do estado']]],
  cor: ['Cor ou raça', [[0, 'Todas'], [1, 'Branca'], [2, 'Preta'], [3, 'Parda'], [4, 'Amarela'], [5, 'Indígena']]],
  sexo: ['Sexo da referência', [[0, 'Todos'], [1, 'Homem'], [2, 'Mulher']]], arranjo: ['Arranjo', [[0, 'Todos'], ...TIPOS.map((t, i) => [i + 1, t])]],
  corte: ['Corte de pobreza', D.ks.map((k, j) => [j, pct(k, 0) + (j === OFICIAL ? ' (oficial)' : '')])]
};
const PADRAO = { lugar: 0, ano: A1, setor: 0, area: 0, cor: 0, sexo: 0, arranjo: 0, corte: OFICIAL };
const CAR = ['lugar', 'setor', 'area', 'cor', 'arranjo', 'sexo'];   // na ordem das chaves do arquivo
const IND = { D1: ['Materiais', 'Parede ou telhado de material não durável'], D2: ['Espaço', 'Três ou mais pessoas por cômodo'], D3: ['Posse', 'Imóvel cedido ou em outra condição'], B1: ['Água', 'Sem água adequada'], B2: ['Esgoto', 'Sem banheiro próprio, rede ou fossa séptica'], B3: ['Energia', 'Sem eletricidade'], B4: ['Lixo', 'Sem coleta'], V1: ['Renda', 'Renda por pessoa abaixo da linha'], V2: ['Bens', 'Sem geladeira e sem máquina de lavar'], E1: ['Frequência', 'Alguém de 6 a 17 anos fora da escola'], E2: ['Atraso', 'Alguém de 6 a 17 anos com mais de dois anos de atraso'], E3: ['Escolaridade', 'Nenhum adulto com a escolaridade mínima'], P1: ['Emprego', 'Alguém de 15 a 65 anos sem trabalho, fora da força de trabalho ou sem remuneração'], P2: ['Proteção', 'Ninguém contribui nem recebe aposentadoria ou pensão'] };

/* ---------- Leitura dos arquivos ---------- */
const VETOR = { 1: Int8Array, 2: Int16Array, 4: Int32Array };
async function abrir(arquivo, linhas, colunas) {
  const r = await fetch(`${arquivo}?e=${D.edicao}`);
  if (!r.ok) throw new Error(arquivo);
  let bytes = await r.arrayBuffer();
  const v = new Uint8Array(bytes, 0, 2);
  // Alguns servidores já entregam o arquivo aberto
  if (v[0] === 0x1f && v[1] === 0x8b) bytes = await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
  const c = {}; let o = 0;
  for (const [nome, t] of colunas) { c[nome] = new VETOR[t](bytes.slice(o, o + linhas * t)); o += linhas * t; }
  if (o !== bytes.byteLength) throw new Error(`${arquivo}: tamanho inesperado`);
  return c;
}
let B, chaves;
try {
  B = await abrir('basico.gz', D.linhas, [...CAR, 'ano_i'].map(k => [k, 1]).concat([['n', 4], ['domicilios', 4], ['H', 2], ['A', 2]]));
} catch (e) { console.error(e); return falhar('Os dados do painel não carregaram. Recarregue a página.'); }

// Cada combinação vira um número. As linhas já vêm nessa ordem, então a busca é binária
const chave = (l, s, a, c, r, x, i) => (((((l * 3 + s) * 3 + a) * 6 + c) * 6 + r) * 3 + x) * 64 + i;
chaves = new Int32Array(D.linhas);
for (let i = 0; i < D.linhas; i++) chaves[i] = chave(B.lugar[i], B.setor[i], B.area[i], B.cor[i], B.arranjo[i], B.sexo[i], B.ano_i[i]);
function linha(f, i) {
  const alvo = chave(f.lugar, f.setor, f.area, f.cor, f.arranjo, f.sexo, i);
  let a = 0, b = D.linhas - 1;
  while (a <= b) { const m = (a + b) >> 1; if (chaves[m] === alvo) return m; if (chaves[m] < alvo) a = m + 1; else b = m - 1; }
  return -1;
}
const cortes = { [OFICIAL]: B }, detalhes = {}, inicioAno = {}, posAno = new Int32Array(D.linhas);
{ const conta = new Int32Array(ANOS.length); for (let i = 0; i < D.linhas; i++) posAno[i] = conta[B.ano_i[i]]++; }
const lerCorte = async j => cortes[j] ??= await abrir(`corte_${String(Math.round(100 * D.ks[j])).padStart(2, '0')}.gz`, D.linhas, [['H', 2], ['A', 2]]);
const lerAno = async i => detalhes[i] ??= await abrir(`ano_${ANOS[i]}.gz`, D.linhas_ano[i], D.colunas_ano.map(c => [c, c === 'renda' ? 4 : 2]));
function medir(l, j) {
  if (l < 0) return null;
  const H = cortes[j].H[l] / 1e4, a = cortes[j].A[l] / 1e4;
  return { H, A: a > 0 ? a : null, MPI: H * Math.abs(a), n: B.n[l], dom: B.domicilios[l] };
}

/* ---------- Dica ---------- */
const dica = $('dica');
function mostrarDica(x, y, titulo, linhas) {
  dica.replaceChildren(el('div', { className: 't', textContent: titulo }), ...linhas.map(([v, nome, c]) => {
    const l = el('div', { className: 'l' });
    if (c) { const t = el('i'); t.style.background = c; l.append(t); }
    l.append(el('b', { textContent: v }), document.createTextNode(nome));
    return l;
  }));
  dica.style.display = 'block';
  const r = dica.getBoundingClientRect();
  dica.style.left = Math.max(8, Math.min(innerWidth - r.width - 8, x + 14 + r.width > innerWidth ? x - r.width - 14 : x + 14)) + 'px';
  dica.style.top = Math.max(8, Math.min(innerHeight - r.height - 8, y - r.height - 12)) + 'px';
}
const esconderDica = () => { dica.style.display = 'none'; };
addEventListener('scroll', esconderDica, { passive: true });
const comDica = (e, titulo, linhas) => {
  const no = v => mostrarDica(v.clientX, v.clientY, titulo, linhas);
  e.addEventListener('pointermove', no); e.addEventListener('pointerdown', no);
  e.addEventListener('focus', () => { const r = e.getBoundingClientRect(); mostrarDica(r.left + r.width / 2, r.top, titulo, linhas); });
  e.addEventListener('pointerleave', esconderDica); e.addEventListener('blur', esconderDica);
};

/* ---------- Peças ---------- */
const legenda = (id, itens) => $(id).replaceChildren(...itens.map(([nome, c, classe = '']) => { const t = el('i', { className: classe }); t.style.background = c; return el('span', {}, t, nome); }));
const celula = (tag, c) => { const o = Array.isArray(c) ? c : [c]; const e = el(tag, { textContent: o[0] }); if (o[1]) e.style.cssText = o[1]; return e; };
const tabela = (id, cab, corpo, destaque = []) => $(id).replaceChildren(el('thead', {}, el('tr', {}, ...cab.map(c => celula('th', c)))), el('tbody', {}, ...corpo.map((l, i) => el('tr', { className: destaque.includes(i) ? 'dest' : '' }, ...l.map(c => celula('td', c))))));
const opcoes = (s, lista, valor) => { s.replaceChildren(...lista.map(([v, t]) => el('option', { value: v, textContent: t }))); if (valor != null) s.value = valor; };
function linhaBarra(nome, v, ref, max, titulo, linhas) {
  const p = el('div', { className: 'pista' });
  if (v != null) { const b = el('i', { className: 'b' }); b.style.width = Math.max(.6, 100 * v / max) + '%'; p.append(b); }
  if (ref != null) { const r = el('i', { className: 'r' }); r.style.left = 100 * ref / max + '%'; p.append(r); }
  const l = el('div', { className: 'li', tabIndex: 0 }, el('span', { textContent: nome }), p, el('b', { textContent: v == null ? 'poucas' : pct(v), className: v == null ? 'sem' : '' }));
  comDica(l, titulo, linhas);
  return l;
}

// Linhas por ano ou por período. xs: posições; pontilha onde o passo é maior que 1
function graficoLinhas(id, xs, rotulosX, series, op) {
  const caixa = $(id), L = caixa.clientWidth; if (!L) return;
  const A = op.altura, m = { t: 14, r: 50, b: 26, l: 42 }, x0 = xs[0], x1 = xs[xs.length - 1], fim = xs.length - 1;
  const x = v => m.l + (v - x0) / (x1 - x0) * (L - m.l - m.r), y = v => m.t + (op.max - v) / op.max * (A - m.t - m.b);
  const s = sv('svg', { viewBox: `0 0 ${L} ${A}`, height: A, role: 'img', tabindex: 0, 'aria-label': op.rotulo + ' Use as setas para percorrer.' });
  const texto = (px, py, t, at = {}) => { const e = sv('text', { x: px, y: py, ...at }); e.textContent = t; s.append(e); };
  const passo = passoGrade(op.max);
  for (let v = 0; v <= op.max + 1e-9; v += passo) { s.append(sv('line', { x1: m.l, x2: L - m.r, y1: y(v), y2: y(v), stroke: v ? 'var(--grade)' : 'var(--eixo)' })); texto(m.l - 7, y(v) + 4, pct(v, 0), { 'text-anchor': 'end' }); }
  const livre = op.espaco || 40; let ultimo = -99;
  // Por ano, marcas de 5 em 5 (ou 10 em 10) mesmo onde não houve pesquisa; por período, todas
  const cada = x(x0 + 5) - x(x0) > livre ? 5 : 10, marcas = op.porAno ? [x0, ...[...Array(20).keys()].map(i => Math.ceil((x0 + 1) / cada) * cada + i * cada).filter(v => v < x1), x1].map(v => [v, v]) : xs.map((v, i) => [v, rotulosX[i]]);
  marcas.forEach(([v, t], i) => { const px = x(v); if ((i === marcas.length - 1 || px < x(x1) - livre) && px - ultimo >= livre) { texto(px, A - 6, t, { 'text-anchor': 'middle' }); ultimo = px; } });
  series.forEach(r => {
    let antes = null;
    r.dados.forEach((v, i) => {
      if (v == null) return;
      if (antes != null) s.append(sv('line', { x1: x(xs[antes]), y1: y(r.dados[antes]), x2: x(xs[i]), y2: y(v), stroke: r.cor, 'stroke-width': r.fina ? 1.5 : 2, 'stroke-linecap': 'round', ...(xs[i] - xs[antes] > 1 ? { 'stroke-dasharray': '1 5' } : {}) }));
      else if (r.dados[i + 1] == null && !r.fina) s.append(sv('circle', { cx: x(xs[i]), cy: y(v), r: 2, fill: r.cor }));
      antes = i;
    });
  });
  const guia = sv('line', { y1: m.t, y2: A - m.b, stroke: 'var(--tinta2)', visibility: 'hidden' }); s.append(guia);
  const fortes = series.filter(r => !r.fina), bolas = fortes.map(r => { const c = sv('circle', { r: 4.5, fill: r.cor, stroke: 'var(--sup)', 'stroke-width': 2 }); s.append(c); return c; });
  const por = i => bolas.forEach((c, k) => { const v = fortes[k].dados[i]; c.setAttribute('visibility', v == null ? 'hidden' : 'visible'); if (v != null) { c.setAttribute('cx', x(xs[i])); c.setAttribute('cy', y(v)); } });
  por(fim);
  const fins = series.filter(r => r.noFim && r.dados[fim] != null).map(r => ({ r, y: y(r.dados[fim]) })).sort((a, b) => a.y - b.y);
  if (fins.length === 2 && fins[1].y - fins[0].y < 14) { const c = (fins[0].y + fins[1].y) / 2; fins[0].y = c - 7; fins[1].y = c + 7; }
  fins.forEach(f => texto(L - m.r + 9, f.y + 4, pct(f.r.dados[fim], 0), f.r.fina ? {} : { class: 'fim' }));
  let atual = null;
  const ir = (i, px, py) => { atual = i; guia.setAttribute('x1', x(xs[i])); guia.setAttribute('x2', x(xs[i])); guia.setAttribute('visibility', 'visible'); por(i); mostrarDica(px, py, rotulosX[i], op.dica(i)); };
  const sair = () => { atual = null; guia.setAttribute('visibility', 'hidden'); por(fim); esconderDica(); };
  const mover = e => { const px = e.clientX - s.getBoundingClientRect().left; let k = 0; xs.forEach((v, i) => { if (Math.abs(x(v) - px) < Math.abs(x(xs[k]) - px)) k = i; }); ir(k, e.clientX, e.clientY); };
  s.addEventListener('pointermove', mover); s.addEventListener('pointerdown', mover); s.addEventListener('pointerleave', sair); s.addEventListener('blur', sair);
  s.addEventListener('keydown', e => { const p = { ArrowLeft: -1, ArrowRight: 1 }[e.key]; if (p) { e.preventDefault(); const i = atual == null ? fim : Math.max(0, Math.min(fim, atual + p)), r = s.getBoundingClientRect(); ir(i, r.left + x(xs[i]), r.top + 60); } else if (e.key === 'Escape') sair(); });
  caixa.replaceChildren(s);
}

/* ---------- Estado e endereço ---------- */
const F = { ...PADRAO }, ABAS = ['explorar', 'modelos', 'niveis']; let aba = 'explorar', comparar = 'arranjo';
(() => {
  const q = new URLSearchParams(location.hash.slice(1));
  if (ABAS.includes(q.get('aba'))) aba = q.get('aba');
  for (const k in PADRAO) { const v = Number(q.get(k)); if (q.has(k) && FILTROS[k][1].some(o => o[0] === v)) F[k] = v; }
})();
function guardar() {
  const q = new URLSearchParams(); if (aba !== 'explorar') q.set('aba', aba);
  for (const k in PADRAO) if (F[k] !== PADRAO[k]) q.set(k, F[k]);
  history.replaceState(null, '', q.toString() ? '#' + q : location.pathname);
}
const nomeOpcao = (k, v) => FILTROS[k][1].find(o => o[0] === v)[1];
const descricao = f => [NOME_LUGAR[f.lugar], ...['setor', 'area', 'cor', 'arranjo', 'sexo'].filter(k => f[k]).map(k => k === 'sexo' ? 'referência ' + nomeOpcao(k, f[k]).toLowerCase() : nomeOpcao(k, f[k]).toLowerCase())].join(', ');

/* ========== Explorar ========== */
const seletores = {};
$('filtros').replaceChildren(...Object.keys(FILTROS).map(k => { const s = el('select', { id: 'f-' + k }); seletores[k] = s; opcoes(s, FILTROS[k][1], F[k]); s.addEventListener('change', () => { F[k] = Number(s.value); explorar(); }); const l = el('label', { textContent: FILTROS[k][0] }); l.htmlFor = s.id; return el('div', {}, l, s); }));
const GRUPOS = { arranjo: 'Arranjo', cor: 'Cor ou raça', lugar: 'Região', setor: 'Situação', area: 'Área', sexo: 'Sexo da referência' };
opcoes($('comparar'), Object.entries(GRUPOS), comparar);
$('comparar').addEventListener('change', () => { comparar = $('comparar').value; explorar(); });
$('limpar').addEventListener('click', () => { Object.assign(F, PADRAO); explorar(); });

const FAIXAS = [.15, .30, .45, .60], NOMES = ['até 15%', '15% a 30%', '30% a 45%', '45% a 60%', 'mais de 60%'];
legenda('l-mapa', [...NOMES.map((n, i) => [n, `var(--m${i + 1})`]), ['poucas entrevistas ou sem dado', 'var(--vazio)']]);

let pedido = 0;
async function explorar() {
  const meu = ++pedido;
  for (const k in seletores) { seletores[k].value = F[k]; seletores[k].classList.toggle('ativo', F[k] !== PADRAO[k]); }
  guardar();
  const j = F.corte, ai = ANOS.indexOf(F.ano); let det;
  try { [, det] = await Promise.all([lerCorte(j), lerAno(ai)]); } catch (e) { console.error(e); if (meu === pedido) falhar('Parte dos dados não carregou. Tente de novo.'); return; }
  if (meu !== pedido) return;   // a pessoa já mudou outro filtro
  $('espera').hidden = true;
  if (aba !== 'explorar') return;

  const BR = { ...PADRAO }, filtrado = CAR.some(k => F[k]), nome = descricao(F);
  document.querySelectorAll('.ano').forEach(e => { e.textContent = F.ano; });
  $('recorte').replaceChildren(el('strong', { textContent: nome }), `, ${F.ano}` + (j === OFICIAL ? '' : `, corte de ${pct(D.ks[j], 0)}`));
  const l = linha(F, ai), lb = linha(BR, ai), m = medir(l, j), b = medir(lb, j);
  const serie = f => ANOS.map((_, i) => medir(linha(f, i), j)), S = serie(F), SB = serie(BR), algum = S.some(Boolean);
  $('pouco').hidden = !!m; $('blocos').hidden = !algum;
  if (!m) $('pouco').textContent = !algum ? `Este recorte tem menos de ${D.minimo} entrevistas em todos os anos. Retire algum filtro.` :
    F.cor && !SB.some((_, i) => i === ai && linha({ ...BR, cor: F.cor }, i) >= 0) ? `A pesquisa de ${F.ano} não traz cor ou raça, ou há poucas entrevistas. A evolução mostra os anos disponíveis.` : `Este recorte tem menos de ${D.minimo} entrevistas em ${F.ano}. A evolução mostra os anos disponíveis.`;
  if (!algum) return;

  const d = c => l < 0 ? null : det[c][posAno[l]] / 1e4, db = c => det[c][posAno[lb]] / 1e4;
  const quadro = (rot, valor, sub) => el('div', { className: 'cartao' }, el('div', { className: 'rot', textContent: rot }), el('div', { className: 'valor', textContent: valor }), el('div', { className: 'rot', textContent: sub }));
  const noBrasil = t => filtrado ? `Brasil: ${t}` : `em ${F.ano}`;
  $('numeros').replaceChildren(
    quadro('Domicílios pobres (H)', pct(m?.H), noBrasil(pct(b.H))), quadro('Intensidade (A)', pct(m?.A), m && m.A == null ? 'poucos domicílios pobres' : noBrasil(pct(b.A))),
    quadro('Índice (MPI)', num(m?.MPI, 3), noBrasil(num(b.MPI, 3))), quadro('Renda média por pessoa', l < 0 ? '–' : 'R$ ' + inteiro(det.renda[posAno[l]]), filtrado ? 'Brasil: R$ ' + inteiro(det.renda[posAno[lb]]) : 'em reais de dez/2025'),
    quadro('Entrevistas', inteiro(m?.n), m ? `representam ${m.dom >= 1e6 ? num(m.dom / 1e6) + ' milhões de' : inteiro(Math.round(m.dom / 1e3)) + ' mil'} domicílios` : ''));

  legenda('l-evo', [[nome, 'var(--s1)', 'traco'], ...(filtrado ? [['Brasil', 'var(--fundo)', 'traco']] : [])]);
  graficoLinhas('g-evo', ANOS, ANOS.map(String), [...(filtrado ? [{ cor: 'var(--fundo)', fina: true, noFim: true, dados: SB.map(v => v?.H) }] : []), { cor: 'var(--s1)', noFim: true, dados: S.map(v => v?.H ?? null) }],
    { altura: 320, max: maximo(S.concat(filtrado ? SB : []).filter(Boolean).map(v => v.H)), rotulo: `Domicílios pobres por ano: ${nome}.`, porAno: true, dica: i => [[pct(S[i]?.H), S[i] ? `no recorte (${inteiro(S[i].n)} entrevistas)` : 'sem dado ou poucas entrevistas', 'var(--s1)'], ...(filtrado ? [[pct(SB[i].H), 'no Brasil', 'var(--fundo)']] : [])] });
  tabela('t-evo', ['Ano', 'Pobres (H)', 'Intensidade (A)', 'MPI', 'Entrevistas', ...(filtrado ? ['Pobres, Brasil'] : [])], ANOS.map((a, i) => [a, pct(S[i]?.H), pct(S[i]?.A), num(S[i]?.MPI, 3), inteiro(S[i]?.n), ...(filtrado ? [pct(SB[i].H)] : [])]).reverse());

  // Mapa: os outros filtros valem; a região ou o estado escolhido fica em destaque
  const uf = D.ufs.map((u, i) => { const v = medir(linha({ ...F, lugar: 11 + i }, ai), j); return { u, lugar: 11 + i, v, dentro: !F.lugar || F.lugar === 11 + i || F.lugar === D.regiao_uf[u] }; });
  const s = sv('svg', { viewBox: `-2 -2 ${MAPA.largura + 4} ${MAPA.altura + 4}`, role: 'group', 'aria-label': 'Mapa dos estados. Os valores estão na tabela.' });
  uf.forEach(e => {
    const p = sv('path', { d: MAPA.uf[e.u], 'fill-rule': 'evenodd', class: (e.dentro ? '' : 'fora') + (F.lugar === e.lugar ? ' escolhida' : '') });
    p.style.fill = e.v ? `var(--m${FAIXAS.filter(f => e.v.H >= f).length + 1})` : 'var(--vazio)';
    comDica(p, UFS[e.u], e.v ? [[pct(e.v.H), 'de domicílios pobres'], [inteiro(e.v.n), 'entrevistas']] : [['Poucas entrevistas', 'ou sem dado']]);
    p.addEventListener('click', () => { F.lugar = F.lugar === e.lugar ? 0 : e.lugar; esconderDica(); explorar(); });
    s.append(p);
  });
  $('g-mapa').replaceChildren(s);
  tabela('t-mapa', ['Estado', 'Pobres (H)', 'Entrevistas'], [...uf].sort((a, c) => (c.v?.H ?? -1) - (a.v?.H ?? -1)).map(e => [UFS[e.u], pct(e.v?.H), inteiro(e.v?.n)]));

  const lista = comparar === 'lugar' ? REGIOES.map((r, i) => [i + 1, r]) : FILTROS[comparar][1].filter(o => o[0]);
  const G = lista.map(([v, t]) => ({ t, v: medir(linha({ ...F, [comparar]: v }, ai), j), b: medir(linha({ ...BR, [comparar]: v }, ai), j) })), mg = teto(Math.max(...G.flatMap(g => [g.v?.H ?? 0, g.b?.H ?? 0])), .05);
  $('g-comp').replaceChildren(...G.map(g => linhaBarra(g.t, g.v?.H, filtrado ? g.b?.H : null, mg, g.t, g.v ? [[pct(g.v.H), 'no recorte'], ...(filtrado && g.b ? [[pct(g.b.H), 'no Brasil']] : []), [inteiro(g.v.n), 'entrevistas']] : [['Menos de ' + D.minimo, 'entrevistas ou sem dado']])));

  legenda('l-ind', [[nome, 'var(--s1)'], ...(filtrado ? [['Brasil', 'var(--fundo)']] : [])]);
  const I = Object.keys(IND).map(c => ({ c, v: d(c), b: db(c) })).sort((a, c) => (c.v ?? c.b) - (a.v ?? a.b)), mi = teto(Math.max(...I.flatMap(i => [i.v ?? 0, i.b])));
  $('g-ind').replaceChildren(...I.map(i => {
    const p = el('div', { className: 'pista' }, el('i', { className: 'g' })), ponto = (v, c) => { const e = el('i', { className: 'p' }); e.style.left = 100 * v / mi + '%'; e.style.background = c; return e; };
    if (filtrado) { if (i.v != null) { const t = el('i', { className: 'l' }); t.style.left = 100 * Math.min(i.v, i.b) / mi + '%'; t.style.width = 100 * Math.abs(i.v - i.b) / mi + '%'; p.append(t); } p.append(ponto(i.b, 'var(--fundo)')); }
    if (i.v != null) p.append(ponto(i.v, 'var(--s1)'));
    const e = el('div', { className: 'li', tabIndex: 0 }, el('span', { textContent: IND[i.c][0] }), p, el('b', { textContent: pct(i.v) }));
    comDica(e, IND[i.c][1], [[pct(i.v), 'no recorte'], ...(filtrado ? [[pct(i.b), 'no Brasil']] : []), [pct(D.pesos[i.c]), 'do peso do índice']]);
    return e;
  }));

  const C = D.ks.map((k, q) => ({ k, v: d('H' + (q + 1)), b: db('H' + (q + 1)) })), mc = teto(Math.max(...C.flatMap(c => [c.v ?? 0, c.b])));
  $('g-cortes').replaceChildren(...C.map((c, q) => linhaBarra(`${pct(c.k, 0)}${q === OFICIAL ? ', oficial' : ''}`, c.v, filtrado ? c.b : null, mc, `Corte de ${pct(c.k, 0)}`, [[pct(c.v), 'no recorte'], ...(filtrado ? [[pct(c.b), 'no Brasil']] : [])])));
}
$('copiar').addEventListener('click', async () => {
  const b = $('copiar'); guardar();
  try { await navigator.clipboard.writeText(location.href); b.textContent = 'Link copiado'; } catch (e) { b.textContent = 'Copie da barra de endereço'; }
  setTimeout(() => { b.textContent = 'Copiar link'; }, 2500);
});
$('baixar').addEventListener('click', () => {
  const v = (x, c) => x == null ? '' : x.toFixed(c), cab = ['ano', 'recorte', 'corte', 'H', 'A', 'MPI', 'entrevistas', 'domicilios', 'H_brasil'];
  const corpo = ANOS.map((a, i) => { const m = medir(linha(F, i), F.corte), b = medir(linha(PADRAO, i), F.corte); return [a, `"${descricao(F)}"`, D.ks[F.corte], v(m?.H, 4), v(m?.A, 4), v(m?.MPI, 4), m?.n ?? '', m?.dom ?? '', v(b.H, 4)].join(','); });
  const u = URL.createObjectURL(new Blob(['\ufeff' + [cab.join(','), ...corpo].join('\n') + '\n'], { type: 'text/csv;charset=utf-8' })), a = el('a', { href: u, download: 'mpi_pnad_' + descricao(F).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '_') + '.csv' });
  document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(u), 1000);
});

/* ========== Modelos ========== */
const Mo = D.modelos, OF = 'k' + Math.round(100 * D.k);
const ATR = {
  arranjo: ['Arranjo', { 11: 'Casal com filhos - H', 12: 'Casal com filhos - M', 21: 'Casal sem filhos - H', 22: 'Casal sem filhos - M', 31: 'Unipessoal - H', 32: 'Unipessoal - M', 41: 'Monoparental - H', 42: 'Monoparental - M', 51: 'Outros - H', 52: 'Outros - M' }, '42'],
  cor: ['Cor ou raça', { 1: 'Branca', 2: 'Preta', 3: 'Parda', 4: 'Amarela', 5: 'Indígena' }, '2'],
  regiao: ['Região', { 3: 'Sudeste', 1: 'Norte', 2: 'Nordeste', 4: 'Sul', 5: 'Centro-Oeste' }, '2'],
  setor: ['Situação', { 1: 'Urbano', 2: 'Rural' }, '2'], area: ['Área', { 2: 'Resto do estado', 1: 'Região metropolitana' }, '1'],
  faixa: ['Idade da referência', { '30-49': '30 a 49 anos', '15-29': '15 a 29 anos', '50-64': '50 a 64 anos', '65+': '65 anos ou mais' }, '65+'],
  agregado: ['Agregados', { N: 'Sem agregados', S: 'Com agregados' }, 'S']
};
const ordem = a => Mo.categorias[a], rot = (a, c) => ATR[a][1][c], atributos = Object.keys(ATR).map(a => [a, ATR[a][0]]), periodosOp = PER.map((p, i) => [i, p]).reverse();
// No meio da frase: 'casal com filhos - H', mas 'Sudeste'
const minusculo = (a, c) => a === 'regiao' ? rot(a, c) : rot(a, c)[0].toLowerCase() + rot(a, c).slice(1);
const est = (y, a, c, p) => { const v = Mo.estimativas[y][a][c][p]; return { p: v[0], de: v[1], ate: v[2], vezes: v[3], dif: v[4], ddif: v[5], adif: v[6] }; };
['m1', 'm2', 'm3', 'm5'].forEach(b => { opcoes($(b + '-atr'), atributos, 'arranjo'); if ($(b + '-per')) opcoes($(b + '-per'), periodosOp, PU); });

function quemEPobre(trocou) {
  const a = $('m1-atr').value, cats = ordem(a), ref = cats[0];
  if (trocou) opcoes($('m1-des'), cats.slice(1).map(c => [c, rot(a, c)]), ATR[a][2]);
  const d = $('m1-des').value, serie = c => PER.map((_, p) => est(OF, a, c, p).p), xs = PER.map((_, i) => i), outros = cats.filter(c => c !== d && c !== ref);
  legenda('l-m1', [[rot(a, d), 'var(--s2)', 'traco'], [rot(a, ref) + ', referência', 'var(--s1)', 'traco'], ...(outros.length ? [['Demais grupos', 'var(--eixo)', 'traco']] : [])]);
  graficoLinhas('g-m1', xs, PER, [...outros.map(c => ({ cor: 'var(--eixo)', fina: true, dados: serie(c) })), { cor: 'var(--s1)', noFim: true, dados: serie(ref) }, { cor: 'var(--s2)', noFim: true, dados: serie(d) }],
    { altura: 300, max: maximo(cats.flatMap(serie)), espaco: 78, rotulo: `Domicílios pobres estimados por ${ATR[a][0].toLowerCase()} e período.`, dica: p => { const v = est(OF, a, d, p), r = est(OF, a, ref, p); return [[pct(v.p), rot(a, d) + ` (margem: ${num(100 * v.de)} a ${num(100 * v.ate)})`, 'var(--s2)'], [pct(r.p), rot(a, ref), 'var(--s1)'], [sinal(100 * v.dif), 'pontos de diferença']]; } });
  const max = Math.max(...cats.flatMap(serie));
  tabela('t-m1', ['', ...PER], cats.map(c => [rot(a, c), ...PER.map((_, p) => { const v = est(OF, a, c, p); return [pct(v.p), cor(v.p, max)]; })]), [cats.indexOf(d)]);
}
function gravidade() {
  const a = $('m2-atr').value, p = +$('m2-per').value, cats = ordem(a), ys = Mo.desfechos.filter(y => y !== 'intensidade');
  $('s-m2').textContent = `Quantas vezes mais frequente é cada nível de privação, em relação a ${minusculo(a, cats[0])}, em ${PER[p]}. 1,0 quer dizer igual.`;
  tabela('t-m2', ['', ...ys.map(y => y === 'alguma' ? 'Alguma' : y === OF ? pct(D.k, 0) + ' (pobre)' : y.slice(1) + '% ou mais')], cats.slice(1).map(c => [rot(a, c), ...ys.map(y => { const v = est(y, a, c, p); return [num(v.vezes), cor(v.vezes - 1, 2)]; })]));
  const y50 = ys[ys.length - 1], b = Mo.estimativas[y50][a][cats[0]][p][0];
  $('n-m2').textContent = `Na última coluna há poucos casos: em ${minusculo(a, cats[0])}, só ${pct(b)} dos domicílios chegam a ${y50.slice(1)}% das privações. As razões altas ali são menos precisas.`;
}
// Diferenças em relação à referência, com margem, em barras ou pontos
function forest(id, itens, op) {
  const caixa = $(id), L = caixa.clientWidth; if (!L) return;
  const estreito = L < 560, esq = estreito ? 128 : 190, dir = estreito ? 52 : 130, h = 30, A = itens.length * h + 34, s = sv('svg', { viewBox: `0 0 ${L} ${A}`, height: A, role: 'img', 'aria-label': op.rotulo });
  const x = v => esq + (op.f(v) - op.f(op.min)) / (op.f(op.max) - op.f(op.min)) * (L - esq - dir);
  const texto = (px, py, t, at = {}) => { const e = sv('text', { x: px, y: py, ...at }); e.textContent = t; s.append(e); };
  op.marcas.forEach(v => { s.append(sv('line', { x1: x(v), x2: x(v), y1: 4, y2: A - 26, stroke: v === op.zero ? 'var(--eixo)' : 'var(--grade)', 'stroke-width': v === op.zero ? 2 : 1 })); texto(x(v), A - 8, op.marca(v), { 'text-anchor': 'middle' }); });
  itens.forEach((i, k) => {
    const y = k * h + 19, g = sv('g', { tabindex: 0 });
    g.append(sv('rect', { x: 0, y: y - 15, width: L, height: h, fill: 'transparent' }), sv('line', { x1: x(Math.max(op.min, i.de)), x2: x(Math.min(op.max, i.ate)), y1: y, y2: y, stroke: i.cor, 'stroke-width': 2 }), sv('circle', { cx: x(i.v), cy: y, r: 5, fill: i.cor }));
    s.append(g); texto(0, y + 4, i.nome); texto(L, y + 4, estreito ? i.curto : i.valor, { 'text-anchor': 'end', class: 'fim' }); comDica(g, i.nome, i.dica);
  });
  caixa.replaceChildren(s);
}
const corDif = i => i.de > i.z ? 'var(--mais)' : i.ate < i.z ? 'var(--menos)' : 'var(--fundo)';
function escalaPontos(v) { const m = Math.max(1, ...v.flatMap(i => [Math.abs(i.de), Math.abs(i.ate)])), p = m > 20 ? 10 : m > 8 ? 5 : m > 3 ? 2 : 1, t = Math.ceil(m / p) * p, neg = Math.min(0, ...v.map(i => i.de)), min = -Math.ceil(-neg / p) * p, max = Math.max(p, Math.ceil(Math.max(...v.map(i => i.ate)) / p) * p); const marcas = []; for (let q = min; q <= max + 1e-9; q += p) marcas.push(q); return { min, max, marcas, t }; }
function intensidade() {
  const a = $('m3-atr').value, p = +$('m3-per').value, cats = ordem(a);
  $('s-m3').textContent = `Diferença na intensidade (A) em relação a ${minusculo(a, cats[0])}, em pontos, em ${PER[p]}. Vermelho: mais privações. Azul: menos. Cinza: diferença dentro da margem de erro.`;
  const v = cats.slice(1).map(c => { const e = est('intensidade', a, c, p), i = { nome: rot(a, c), v: 100 * e.dif, de: 100 * e.ddif, ate: 100 * e.adif, z: 0 }; return { ...i, cor: corDif(i), valor: sinal(i.v), curto: sinal(i.v), dica: [[sinal(i.v), 'pontos'], [`${sinal(i.de)} a ${sinal(i.ate)}`, 'margem de 95%'], [pct(e.p), 'de intensidade estimada']] }; }), e = escalaPontos(v);
  forest('g-m3', v, { ...e, zero: 0, f: q => q, marca: q => sinal(q).replace(',0', ''), rotulo: 'Diferenças de intensidade: ' + v.map(i => `${i.nome} ${i.valor}`).join('; ') });
}
function pesquisadores() {
  const a = $('m5-atr').value, p = +$('m5-per').value, y = $('m5-des').value === 'oficial' ? OF : 'intensidade', mod = $('m5-mod').value, cats = ordem(a);
  $('s-m5').textContent = `Razão de chances em relação a ${minusculo(a, cats[0])}, em ${PER[p]}, em escala logarítmica.` + (mod === 'principal' ? ' À direita, a razão e o efeito médio em pontos.' : ' O modelo inclui a escolaridade da pessoa de referência, que já faz parte do índice.');
  const v = cats.slice(1).flatMap(c => { const r = Mo.coeficientes[y][mod][a + c]?.[p]; if (!r || r[0] == null) return []; const e = est(y, a, c, p), i = { nome: rot(a, c), v: r[0], de: r[1], ate: r[2], z: 1 }; return [{ ...i, cor: corDif(i), curto: num(r[0], 2), valor: num(r[0], 2) + (mod === 'principal' ? `   (${sinal(100 * e.dif)} p.)` : ''), dica: [[num(r[0], 2), 'razão de chances'], [`${num(r[1], 2)} a ${num(r[2], 2)}`, 'margem de 95%'], ...(mod === 'principal' ? [[sinal(100 * e.dif), 'pontos, efeito médio']] : [])] }]; });
  const escala = [.05, .1, .2, .5, 1, 2, 5, 10, 20], lo = Math.min(.8, ...v.map(i => i.de)), hi = Math.max(1.25, ...v.map(i => i.ate)), min = escala.filter(q => q <= lo).pop() ?? .05, max = escala.find(q => q >= hi) ?? 20;
  forest('g-m5', v, { min, max, zero: 1, marcas: escala.filter(q => q >= min && q <= max), f: Math.log, marca: q => String(q).replace('.', ','), rotulo: 'Razões de chances: ' + v.map(i => `${i.nome} ${num(i.v, 2)}`).join('; ') });
}

// Consulta por perfil: o arquivo só é lido quando a aba abre
let P, chaveP; const FP = { desfecho: 0, arranjo: 7, regiao: 2, setor: 0, area: 0, cor: 2, faixa: 0, agregado: 0 }, bases = { desfecho: 8, periodo: 8, arranjo: 10, regiao: 5, setor: 2, area: 2, cor: 5, faixa: 4, agregado: 2 };
FP.desfecho = Mo.desfechos.indexOf(OF);
const codigo = o => Mo.perfis_chaves.reduce((s, k) => s * bases[k] + o[k], 0);
$('f-perfil').replaceChildren(...[['desfecho', 'Resultado', Mo.desfechos.map((y, i) => [i, y === 'alguma' ? 'Ter alguma privação' : y === 'intensidade' ? 'Intensidade, entre os pobres' : y === OF ? `Ser pobre (${pct(D.k, 0)})` : `Ter ${y.slice(1)}% ou mais`])], ...['regiao', 'setor', 'area', 'cor', 'faixa', 'arranjo', 'agregado'].map(a => [a, ATR[a][0], ordem(a).map((c, i) => [i, rot(a, c)])])].map(([k, t, o]) => { const s = el('select', { id: 'p-' + k }), l = el('label', { textContent: t }); opcoes(s, o, FP[k]); l.htmlFor = s.id; s.addEventListener('change', () => { FP[k] = +s.value; perfil(); }); return el('div', {}, l, s); }));
async function perfil() {
  if (!P) {
    try { P = await abrir('perfis.gz', Mo.perfis_linhas, [...Mo.perfis_chaves.map(k => [k, 1]), ['pct', 2], ['pct_de', 2], ['pct_ate', 2], ['observado', 2], ['entrevistas', 4]]); } catch (e) { console.error(e); $('t-perfil').replaceChildren(el('tbody', {}, el('tr', {}, el('td', { textContent: 'As estimativas por perfil não carregaram.' })))); return; }
    chaveP = new Map(); for (let i = 0; i < Mo.perfis_linhas; i++) chaveP.set(codigo(Object.fromEntries(Mo.perfis_chaves.map(k => [k, P[k][i]]))), i);
  }
  tabela('t-perfil', ['Período', 'Estimado', 'Margem', 'Observado', 'Entrevistas'], PER.map((t, p) => { const i = chaveP.get(codigo({ ...FP, periodo: p + 1 })); return i == null ? [t, '–', '–', '–', `menos de ${D.minimo}`] : [t, [pct(P.pct[i] / 1e4), 'font-weight: 600'], `${num(P.pct_de[i] / 100)} a ${num(P.pct_ate[i] / 100)}`, pct(P.observado[i] / 1e4), inteiro(P.entrevistas[i])]; }));
}
$('m1-atr').addEventListener('change', () => quemEPobre(true)); $('m1-des').addEventListener('change', () => quemEPobre());
['atr', 'per'].forEach(k => { $('m2-' + k).addEventListener('change', gravidade); $('m3-' + k).addEventListener('change', intensidade); });
['atr', 'per', 'des', 'mod'].forEach(k => $('m5-' + k).addEventListener('change', pesquisadores));

/* ========== Níveis de pobreza ========== */
const Ni = D.niveis, G = Ni.grupos, FN = { lugar: 0, setor: 0, area: 0, arranjo: 0 }; let NN = 4;
const DIMS = ['Moradia', 'Serviços básicos', 'Padrão de vida', 'Educação', 'Emprego e proteção'];
$('f-niveis').replaceChildren((() => { const s = el('select', { id: 'n-qtd' }), l = el('label', { textContent: 'Número de níveis' }); opcoes(s, Ni.opcoes.map(n => [n, n === 4 ? '4 (padrão)' : n]), NN); l.htmlFor = s.id; s.addEventListener('change', () => { NN = +s.value; niveis(); }); return el('div', {}, l, s); })(),
  ...Object.keys(FN).map(k => { const s = el('select', { id: 'n-' + k }), l = el('label', { textContent: FILTROS[k][0] }); opcoes(s, FILTROS[k][1], 0); l.htmlFor = s.id; s.addEventListener('change', () => { FN[k] = +s.value; s.classList.toggle('ativo', !!FN[k]); niveis(); }); return el('div', {}, l, s); }));
opcoes($('n3-atr'), [['arranjo', 'Arranjo'], ['regiao', 'Região'], ['setor', 'Situação'], ['area', 'Área'], ['periodo', 'Período']], 'arranjo');
opcoes($('n3-per'), [[0, 'Todos'], ...PER.map((p, i) => [i + 1, p]).reverse()], 0);
['n3-atr', 'n3-per'].forEach(i => $(i).addEventListener('change', () => niveis()));
// Do claro (menos pobre) ao escuro (mais pobre)
const corNivel = i => `color-mix(in oklab, var(--m1) ${Math.round(100 * (1 - i / (NN - 1)))}%, var(--m5))`;
const noRecorte = i => (!FN.lugar || (FN.lugar < 11 ? G.regiao[i] === FN.lugar : G.lugar[i] === FN.lugar)) && ['setor', 'area', 'arranjo'].every(k => !FN[k] || G[k][i] === FN[k]);
function niveis() {
  const nv = G['n' + NN], pf = Ni.perfil[NN], ids = [...Array(NN).keys()], nome = descricao({ ...PADRAO, ...FN });
  tabela('t-n1', ['Nível', 'Domicílios', 'Pobres', ...DIMS], pf.map((l, i) => [`${i + 1}` + (i === 0 ? ', menos pobre' : i === NN - 1 ? ', mais pobre' : ''), pct(l[0], 0), [pct(l[1], 0), 'font-weight: 600'], ...l.slice(2, 7).map(v => [pct(v, 0), cor(v, .8)])]));

  const T = PER.map(() => ids.map(() => 0)); for (let i = 0; i < nv.length; i++) if (noRecorte(i)) T[G.periodo[i] - 1][nv[i] - 1] += G.domicilios[i];
  const Q = T.map(l => { const s = l.reduce((a, b) => a + b, 0); return s ? l.map(v => v / s) : null; });
  $('s-n2').textContent = `% dos domicílios em cada nível, por período: ${nome}.`;
  legenda('l-n2', ids.map(i => [`Nível ${i + 1}`, corNivel(i)]));
  const caixa = $('g-n2'), L = caixa.clientWidth;
  if (L) {
    const esq = 84, h = 40, s = sv('svg', { viewBox: `0 0 ${L} ${PER.length * h}`, height: PER.length * h, role: 'img', 'aria-label': 'Distribuição por nível e período. Os valores estão na tabela.' });
    Q.forEach((l, p) => {
      const y = p * h, t = sv('text', { x: 0, y: y + 24 }); t.textContent = PER[p]; s.append(t);
      if (!l) { const u = sv('text', { x: esq, y: y + 24 }); u.textContent = 'sem dado'; s.append(u); return; }
      let x = esq; l.forEach((v, i) => { const w = v * (L - esq); if (w > .5) { const r = sv('rect', { x, y: y + 6, width: Math.max(.5, w - 2), height: 28, rx: Math.min(4, w / 3), tabindex: 0 }); r.style.fill = corNivel(i); comDica(r, `Nível ${i + 1}, ${PER[p]}`, [[pct(v), 'dos domicílios do recorte'], [pct(pf[i][1], 0), 'de pobres neste nível']]); s.append(r); } x += w; });
    });
    caixa.replaceChildren(s);
  }
  tabela('t-n2', ['Período', ...ids.map(i => `Nível ${i + 1}`)], Q.map((l, p) => [PER[p], ...ids.map(i => pct(l?.[i]))]));

  const a = $('n3-atr').value, per = +$('n3-per').value, cats = { arranjo: TIPOS, regiao: REGIOES, setor: ['Urbano', 'Rural'], area: ['Região metropolitana', 'Resto do estado'], periodo: PER }[a];
  const C = ids.map(() => cats.map(() => 0)); for (let i = 0; i < nv.length; i++) if (noRecorte(i) && (!per || G.periodo[i] === per)) C[nv[i] - 1][G[a][i] - 1] += G.domicilios[i];
  tabela('t-n3', ['Nível', ...cats], C.map((l, i) => { const s = l.reduce((x, y) => x + y, 0); return [`Nível ${i + 1}`, ...l.map(v => s ? [pct(v / s, 0), cor(v / s, 1)] : '–')]; }));

  tabela('t-n4', ['Níveis', 'Explica', 'Silhueta', 'Silhueta negativa'], Ni.qualidade.map(q => [q.niveis, pct(q.explicado, 0), num(q.silhueta, 2), pct(q.negativa, 0)]), [Ni.qualidade.findIndex(q => q.niveis === NN)]);
  dendrograma();
}
function dendrograma() {
  const caixa = $('g-n5'), L = caixa.clientWidth; if (!L) return;
  const n = Ni.opcoes[Ni.opcoes.length - 1], J = Ni.juncoes, ultima = J[J.length - 1].altura, A = 270, m = { t: 14, r: 10, b: 28, l: 10 };
  const s = sv('svg', { viewBox: `0 0 ${L} ${A}`, height: A, role: 'img', 'aria-label': `Dendrograma dos ${n} níveis mais detalhados.` }), y = v => A - m.b - Math.sqrt(v / ultima) * (A - m.t - m.b), ln = (x1, y1, x2, y2) => s.append(sv('line', { x1, y1, x2, y2, stroke: 'var(--tinta2)', 'stroke-width': 1.5 }));
  let nos = [...Array(n).keys()].map(i => ({ x: m.l + (i + .5) * (L - m.l - m.r) / n, y: A - m.b }));
  nos.forEach((q, i) => { const t = sv('text', { x: q.x, y: A - 8, 'text-anchor': 'middle' }); t.textContent = i + 1; s.append(t); });
  J.forEach(j => {
    const [a, b] = j.juntos.map(i => nos[i - 1]), h = y(j.altura); ln(a.x, a.y, a.x, h); ln(b.x, b.y, b.x, h); ln(a.x, h, b.x, h);
    // A junção de n níveis para n-1 renumera os que ficam: o novo entra no lugar do primeiro
    const novo = { x: (a.x + b.x) / 2, y: h }; nos = nos.filter(q => q !== b).map(q => q === a ? novo : q);
  });
  caixa.replaceChildren(s);
}

/* ========== Abas ========== */
function desenhar() {
  ABAS.forEach(a => { $(a).hidden = a !== aba; $('aba-' + a).setAttribute('aria-selected', a === aba); $('aba-' + a).tabIndex = a === aba ? 0 : -1; });
  guardar(); esconderDica();
  if (aba !== 'explorar') $('espera').hidden = true;
  if (aba === 'explorar') explorar();
  else if (aba === 'modelos') { quemEPobre(!$('m1-des').options.length); gravidade(); intensidade(); perfil(); pesquisadores(); }
  else niveis();
}
ABAS.forEach((a, i) => {
  $('aba-' + a).addEventListener('click', () => { aba = a; desenhar(); });
  $('aba-' + a).addEventListener('keydown', e => { const p = { ArrowLeft: -1, ArrowRight: 1 }[e.key]; if (p) { e.preventDefault(); aba = ABAS[(i + p + ABAS.length) % ABAS.length]; desenhar(); $('aba-' + aba).focus(); } });
});
$('edicao').textContent = D.edicao.split('-').reverse().join('/'); $('ultimo').textContent = A1;
// Desenha já; o observador só acompanha mudanças de largura
let larg = innerWidth; desenhar();
new ResizeObserver(() => { if (innerWidth !== larg) { larg = innerWidth; desenhar(); } }).observe(document.body);
})();
