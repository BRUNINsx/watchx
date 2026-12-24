// "Noite de filme": 66 s, 1920x1080, 30 fps, 120 BPM (1 batida = 0,5 s, 1 compasso = 2 s).
// Contrato: window.seek(t) desenha o quadro do tempo t e nada mais. Sem relógio, sem estado, sem sorteio.
import { W, H, cv, x, cl, li, rg, outE, out3, in3, io, mola, l3, prepara, garante, pinta, tex, texturasDe, abre } from './motor.js';
const DUR = 66, VIOLETA = '#a98aff', LAVANDA = '#c2b4ff', MENTA = '#8ddcc4', BRANCO = '#f7f4fb', VIO = [.42, .24, 1.05], MEN = [.22, .85, .62], ROSA = [1.0, .42, .55];
const S = 'FilmeSerif', P = 'Produto', R = {};

// ---------- texto
const fonte = (tam, f = S) => { x.font = `${f === P ? 800 : 400} ${tam}px ${f}`; };
function escreve(s, px, py, { tam = 100, cor = BRANCO, a = 1, b = 0, f = S, al = 'left', halo = .5, peso, esp } = {}) {
  if (a <= .003) return; x.save(); fonte(tam, f); if (peso) x.font = `${peso} ${tam}px ${f}`; if (esp) x.letterSpacing = esp; x.textAlign = al; x.globalAlpha = a; x.fillStyle = cor; if (b > .4) x.filter = `blur(${b.toFixed(1)}px)`;
  x.shadowColor = 'rgba(8,4,18,.75)'; x.shadowBlur = tam * .3; x.fillText(s, px, py); if (halo) { x.shadowColor = cor; x.shadowBlur = tam * .22 * halo; x.globalAlpha = a * .8; x.fillText(s, px, py); } x.restore();
}
// palavra por palavra: sobe 26 px, sai do desfoque e assenta em 0,3 s
function palavras(t, linhas, t0, { px = 130, y, tam = 104, passo = .125, fim = 1e9, cores = {}, f = S, al = 'left', alt = 1.1 }) {
  if (t < t0 || t > fim + .14) return; const sai = rg(t, fim, fim + .14); let i = 0;
  linhas.forEach((ln, k) => { fonte(tam, f); const lg = x.measureText(ln).width, sp = x.measureText(' ').width; let cx = al === 'centro' ? px - lg / 2 : px;
    for (const w of ln.split(' ')) { fonte(tam, f); const e = rg(t, t0 + i * passo, t0 + i * passo + .3), p = outE(e); if (e > 0) escreve(w, cx, y + k * tam * alt + 26 * (1 - p) - 18 * sai, { tam, f, cor: cores[w] ?? BRANCO, a: cl(e * 3) * (1 - sai), b: 9 * (1 - p) + 8 * sai, halo: f === P ? 0 : .5 }); fonte(tam, f); cx += x.measureText(w).width + sp; i++; } });
}
// título de produto: rótulo pequeno como os do site + frase curta em Manrope
function titulo(t, rot, linhas, { px = 130, y = 500, t0 = .12, fim = 1.84, cor = LAVANDA, tam = 100, cores } = {}) {
  const a = rg(t, t0, t0 + .2) * (1 - rg(t, fim, fim + .12)); escreve(rot.toUpperCase(), px, y - tam * 1.02, { tam: 25, f: P, cor, a, halo: 0, esp: '4px' }); palavras(t, linhas, t0, { px, y, tam, fim, f: P, cores, alt: 1.06 });
}
function seta(g) { g.scale(3, 3); g.translate(6, 6); g.shadowColor = 'rgba(0,0,0,.6)'; g.shadowBlur = 12; g.beginPath(); for (const [i, q] of [[0, 0], [0, 47], [11, 37], [19, 54], [28, 50], [20, 34], [35, 33]].entries()) i ? g.lineTo(...q) : g.moveTo(...q); g.closePath(); g.fillStyle = '#fff'; g.fill(); g.shadowColor = 'transparent'; g.lineWidth = 3; g.strokeStyle = '#17131f'; g.stroke(); }

// ---------- aparelhos (medidas em unidades do palco)
const LW = 3.3, LH = LW * 9 / 16, CW = .92, CH_ = CW * 844 / 390;
const rec = (n, [px, py, w, h], base, tam, o = {}) => ({ tex: n, uv: [px / base[0], py / base[1], w / base[0], h / base[1]], tam: [w * tam, h * tam], raio: (o.r ?? 18) * tam, borda: .10, ...o }); // recorte de um elemento da interface
const D = [1280, 720], M = [390, 844];
const placa = (tela, o = {}) => ({ itens: [{ tipo: 'brilho', tam: [LW * 1.7, LH * 1.9], cor: VIO, luz: .16, pos: [0, -.05, -.25], semRef: true }, { tam: [LW + .05, LH + .05], tipo: 'cor', cor: [.05, .045, .075], raio: .085, borda: .5, pos: [0, 0, -.03] }, { tam: [LW, LH], raio: .06, borda: .16, ...tela }, ...(o.mais ?? [])] });
const local = ([px, py, w, h], b = D, lw = LW) => [((px + w / 2) / b[0] - .5) * lw, (.5 - (py + h / 2) / b[1]) * lw * b[1] / b[0]]; // centro de um retângulo da tela, no espaço da placa
const solto = (n, r, z, o = {}) => { const [a, b] = local(r); return [{ tipo: 'brilho', tam: [r[2] / 1280 * LW * 1.5, r[3] / 1280 * LW * 2.4], cor: [0, 0, 0], a: 0, pos: [a, b, z * .5] }, rec(n, r, D, LW / 1280, { pos: [a, b, z], ...o })]; };
function notebook(tela, o = {}) {
  const teclas = R.teclas; return { itens: [{ tipo: o.filme ? 'luzfilme' : 'brilho', filme: o.filme, tam: [LW * 2.1, LH * 2.3], cor: o.filme ? [1.5, 1.4, 1.5] : VIO, luz: o.filme ? .8 : .14, pos: [0, 0, -.3], semRef: true },
    { tipo: 'cor', tam: [LW + .16, LH + .20], cor: [.03, .028, .045], raio: .10, borda: .55, pos: [0, -.01, -.03] }, { tipo: 'cor', tam: [LW + .10, LH + .14], cor: [.004, .004, .008], raio: .085, pos: [0, -.01, -.012] }, { tam: [LW, LH], raio: .035, ...tela },
    ...[0, 1, 2].map(k => ({ tipo: 'cor', tam: [LW + .22, 1.62], cor: [.045, .042, .062].map(v => v * (1 + k * .35)), raio: .12, borda: k === 2 ? .35 : .1, pos: [0, -LH / 2 - .17 + k * .02, .76], rot: [-1.50, 0, 0] })), { tipo: 'texto', tex: teclas, tam: [LW + .1, 1.52], pos: [0, -LH / 2 - .125, .755], rot: [-1.50, 0, 0], luz: o.filme ? 1.1 : .75, semRef: true }, ...(o.mais ?? [])] };
}
function celular(tela, o = {}) { const w = o.deitado ? CH_ : CW, h = o.deitado ? CW : CH_; return { itens: [{ tipo: o.filme ? 'luzfilme' : 'brilho', filme: o.filme, tam: [w * 2.8, h * 1.7], cor: o.filme ? [1.4, 1.3, 1.4] : VIO, luz: o.filme ? .55 : .16, pos: [0, 0, -.25], semRef: true },
    ...Array.from({ length: 7 }, (_, k) => ({ tipo: 'cor', tam: [w + .075, h + .075], cor: k === 0 || k === 6 ? [.20, .18, .27] : [.075, .07, .105], raio: .155, borda: k === 6 ? .8 : .05, pos: [0, 0, -.11 + k * .017] })), { tipo: 'cor', tam: [w + .045, h + .045], cor: [.003, .003, .006], raio: .14, pos: [0, 0, .001] }, { tam: [w, h], raio: .12, ...tela, pos: [0, 0, .004] }, ...(o.mais ?? [])] }; }
const FL = [68 / 1280, 76 / 720, 760 / 1280, 427.5 / 720], FC = [0, 0, 1, 219.4 / 844]; // onde o vídeo fica na tela da sala
const salaL = (q, ctl) => ({ tex: 'salaL', filme: q, fr: FL, ...(ctl ? { p: 'salaL.p', w: 'salaL.b' } : {}) }), salaC = (q, ctl) => ({ tex: 'salaC', filme: q, fr: FC, ...(ctl ? { p: 'salaC.p', w: 'salaC.b' } : {}) });
const luz = (pos, tam, cor, a = 1) => ({ pos, frente: 9, itens: [{ tipo: 'brilho', tam: [tam, tam], cor, a, luz: 2.2 }, { tipo: 'brilho', tam: [tam * .28, tam * .28], cor: [1, .95, 1], a, luz: 5 }] });
const rastro = (f, t, t0, d, tam, cor) => { const k = rg(t, t0, t0 + d); if (k <= 0 || k >= 1) return []; return Array.from({ length: 14 }, (_, i) => luz(f(io(cl(k - i * .022))), tam * (1 - i / 16), cor, (1 - i / 14) * .5)); };

// ---------- quadros dos filmes (24 qps). s = Sintel a partir de 22 s; b = Big Buck Bunny; t = Tears of Steel
const qd = (l, seg, n) => l + (1 + cl(Math.floor(seg * 24), 0, n - 1)), sin = s => qd('s', s - 22, 480), coe = s => qd('b', s, 240), aco = s => qd('t', s, 120);

// ---------- passeio: uma câmera só atravessa seis telas
const EST = [
  { lado: 1, rot: 'Perfis', tit: ['Entre só com', 'um nome.'], sub: 'nome.' }, { lado: -1, rot: 'Início', tit: ['Tudo num', 'lugar só.'], sub: 'só.' }, { lado: 1, rot: 'Cinema', tit: ['Procure', 'por gênero.'], sub: 'gênero.' },
  { lado: -1, rot: 'Fontes', tit: ['Escolha', 'e dê o play.'], sub: 'play.' }, { lado: 1, rot: 'YouTube', tit: ['Ou cole', 'um link.'], sub: 'link.' }, { lado: -1, rot: 'Histórico', tit: ['Volte de', 'onde parou.'], sub: 'parou.' }];
const NAV = { inicio: [474.8, 648, 330.4, 60], cinema: [468, 648, 343.9, 60], youtube: [464.9, 648, 350.1, 60] };
const lugar = i => [i * 7.8, (i % 2 ? -.5 : .4) * (i ? 1 : 0), -(i % 3) * .6];
function estacao(i, l) {
  const e = mola(rg(l, .30, 1.5) * 1.2), z = .22 * e, pisca = t0 => 1 + .5 * Math.exp(-Math.max(0, l - t0) * 9) * (l > t0);
  if (i === 0) { const n = cl(Math.floor((l - .25) / .25) + 1, 0, 3); return placa({ tex: 'entrar' + n }, { mais: solto('entrar' + n, [430, 463.3, 420, 50], z, { r: 25, luz: pisca(1.5) }) }); }
  if (i === 1) { const v = io(rg(l, .7, 1.7)) * .52; return placa({ tex: 'inicio-longo', uv: [0, v * (1900 - 720) / 1900, 1, 720 / 1900] }, { mais: solto('inicio', NAV.inicio, z, { r: 30 }) }); }
  if (i === 2) return placa({ tex: 'cinema' }, { mais: [...solto('cinema', NAV.cinema, z, { r: 30 }), ...[[1032.2, 306.4, 85.5, 36]].flatMap(r => solto('cinema', r, z * 1.5, { r: 18, luz: pisca(.5) }))] });
  if (i === 3) { const n = l < 1 ? 'detalhes' : 'fontes'; return placa({ tex: n }, { mais: l < 1 ? solto(n, [68, 495, 660, 50], z, { r: 25, luz: pisca(.8) }) : solto(n, [259, 126, 762, 470], .30 * mola((l - 1) * 1.2), { r: 24 }) }); }
  if (i === 4) { const n = l < .75 ? 'youtube' : 'youtube2'; return placa({ tex: n }, { mais: [...solto(n, NAV.youtube, z, { r: 30 }), ...solto(n, [68, 188, 640, 54], z * 1.3, { r: 20, luz: pisca(.75) })] }); }
  return placa({ tex: 'continuar' }, { mais: [...solto('continuar', NAV.inicio, z, { r: 30 }), ...[68, 316, 564].flatMap((px, k) => solto('continuar', [px, 163.2, 236, 132.8], .30 * mola((l - .35 - k * .125) * 1.3) + .001, { r: 16 }))] });
}

const MUNDOS = [['cidade', 'Ação'], ['alpes', 'Aventura'], ['oceano', 'Romance'], ['lava', 'Suspense'], ['aurora', 'Fantasia'], ['deserto', 'Drama'], ['lua', 'Ficção'], ['buraco', 'Mistério']];
const TELAS = ['inicio', 'cinema', 'detalhes', 'fontes', 'youtube', 'continuar', 'criada3', 'salaL', 'transmitir', 'config', 'salvos', 'salas', 'sala2', 'complementos', 'entrar3', 'youtube2'];
const TELAC = ['c-chat3', 'c-voto3', 'c-call3', 'salaC', 'c-chat1', 'c-voto1'];

// ---------- ROTEIRO: [início, fim, função]. Todo corte cai em batida.
const predio = (g, t, fil, on, noite = 1) => ({ s: 'predio', e: 1, u: { uF1: fil[0], uF2: fil[1], uF3: fil[2], uOn: on, uAv: t, uNoite: noite }, bloom: .9, corte: .5 });
const ROTEIRO = [
  [0, 6, t => { // três janelas, três filmes
    const li_ = a => cl(rg(t, a, a + .07) * .5 + rg(t, a + .10, a + .16) * .6 - (t > a + .16 && t < a + .20 ? .4 : 0));
    palavras(t, ['Sexta, 21h.'], .25, { y: 470, tam: 150, passo: .25, fim: 1.84 }); palavras(t, ['Três amigos.'], 2, { y: 470, tam: 150, passo: .25, fim: 3.84 }); palavras(t, ['Três filmes', 'diferentes.'], 4, { y: 440, tam: 150, passo: .25, fim: 5.7, cores: { 'diferentes.': LAVANDA } });
    return { ...predio(t, out3(t / 6) * .9, [sin(26.2 + t * .27), coe(.2 + t), aco(.4 + t * .7)], [1, li_(1), li_(2)]), zoom: .9 * in3(rg(t, 5.65, 6)), fade: 1 - in3(rg(t, 5.75, 6)) };
  }],
  [6, 8, t => { // preto, pergunta, silêncio
    palavras(t, ['E se fosse', 'um play só?'], .12, { px: W / 2, al: 'centro', y: 500, tam: 168, passo: .22, fim: 1.66, cores: { 'só?': VIOLETA } }); const a = rg(t, 0, .3) * (1 - rg(t, 1.6, 1.74));
    return { palco: () => ({ cam: { pos: [0, 0, 5], alvo: [0, 0, 0] }, grupos: [luz([0, -1.15, 0], .5 + .06 * Math.sin(t * 6.28), VIO, a)] }), forca: .5 * a, bloom: 1.1 };
  }],
  [8, 10, t => { // primeiro impacto: a marca
    const i = t < 1 ? 0 : t < 1.5 ? 1 : 2, l = t - [0, 1, 1.5][i], e = outE(rg(l, 0, .8)), m = in3(rg(t, 1.72, 2)); const c = [[[0, 0, 1.62 - .30 * e], [0, 0, -1], 0], [[-.92 + .16 * l, -.12, .34], [.42, .30, -.85], -.12], [[0, 0, 1.38 - .10 * e - .9 * m], [0, 0, -1], 0]][i];
    return { s: 'metal', e: .85, u: { uSdf: R.marca, uAsp: R.marcaA, uRo: c[0], uDir: c[1], uRoll: c[2], uMonta: i ? 0 : Math.exp(-l * 9) - Math.exp(-9), uLuz: t * 1.9 - 1.2 }, zoom: (i ? .25 : .8) * Math.exp(-l * 12) + .8 * m, flash: i ? .08 * Math.exp(-l * 16) : .85 * Math.exp(-l * 15) + 0, bloom: 1.1, ca: .02 };
  }],
  [10, 22, t => { // seis telas reais, uma câmera
    const i = Math.min(5, Math.floor(t / 2)), l = t - i * 2, E = EST[i]; titulo(l, E.rot, E.tit, { px: E.lado > 0 ? 96 : 1330, tam: 86, fim: 1.74, t0: i ? .16 : .10, cores: { [E.sub]: LAVANDA } }); const mex = Math.min(l, 2 - l) < .36;
    const pal = tt => { const k = cl(Math.floor((tt + .30) / 2), 0, 5), m = io(rg(tt, k * 2 - .30, k * 2 + .26)), q = k ? k - 1 + m : 0, ce = v => { const a = lugar(v), s = EST[v].lado; return [a[0] - s * .74, a[1], a[2]]; }, A = ce(Math.max(0, k - 1)), Bc = ce(k), c = l3(A, Bc, k ? m : 1), der = (tt - k * 2) * .10, arq = Math.sin(Math.PI * (k ? m : 1)) * (k ? 1 : 0), ent = tt < .6 ? 2.2 * (1 - outE(tt / .6)) : 0, sai = 1.3 * in3(rg(tt, 11.7, 12));
      return { cam: { pos: [c[0] + der * EST[k].lado * .8, c[1] + .10 + .35 * arq, c[2] + 3.02 - der * .8 + 1.0 * arq + ent - sai], alvo: [c[0], c[1], c[2]], giro: .10 * Math.sin(Math.PI * 2 * (k ? m : 0)) * (k % 2 ? 1 : -1), nitido: 3.02 }, abre: .055,
        grupos: EST.map((e, j) => [e, j]).filter(([, j]) => Math.abs(j - q) < 1.3).map(([e, j]) => ({ pos: lugar(j), rot: [-.03 + .02 * Math.sin(tt * 1.3), -e.lado * (.27 - .06 * cl(tt - j * 2, 0, 2) / 2), 0], ...estacao(j, tt - j * 2) })) }; };
    return { palco: pal, n: mex ? 10 : i === 1 && l > .65 && l < 1.72 ? 8 : 1, bloom: .5, corte: 1.2, flash: t < .4 ? .3 * Math.exp(-t * 14) : 0, zoom: .5 * Math.exp(-t * 9) };
  }],
  [22, 24, t => { // respiro
    palavras(t, ['Mas filme bom', 'se vê junto.'], .06, { px: W / 2, al: 'centro', y: 510, tam: 168, passo: .20, fim: 1.72, cores: { 'junto.': VIOLETA } });
    const ps = [[-1, .1], [0, -.15], [1, .1]]; return { palco: tt => { const k = io(rg(tt, 1.0, 1.8)); return { cam: { pos: [0, 0, 5], alvo: [0, 0, 0] }, grupos: ps.map(([a, b], i) => luz([a * li(3.3, .0, k), -1.35 + b * (1 - k), 0], .42 + .1 * k, [VIO, MEN, ROSA][i], rg(tt, .1, .5) * (1 - rg(tt, 1.86, 2)))) }; }, n: t > .9 ? 6 : 1, forca: .55, bloom: 1.1 };
  }],
  [24, 26, t => { // criar a sala
    const n = t < .5 ? 'sala0' : t < 1 ? 'sala1' : 'sala2', cartao = [68, 436.4, 565, 231.7]; titulo(t, 'Salas', ['Abra uma', 'sala.'], { px: 1400, tam: 88, cores: { 'sala.': LAVANDA }, fim: 1.8 });
    const [cx, cy] = local(cartao), [bx, by] = local([86, 600, 529, 50]), zc = .16, q = tt => io(rg(tt, .75, 1.42)); const pal = tt => ({ cam: { pos: [cx + 1.32 + .1 * tt, cy + .28, 2.75 - .12 * tt - 1.0 * in3(rg(tt, 1.72, 2))], alvo: [cx + 1.12, cy + .16, 0], giro: -.03, nitido: 2.6 }, abre: .07, grupos: [{ pos: [0, 0, 0], rot: [-.06, .24, 0], ...placa({ tex: n, luz: .7 }, { mais: [...solto(n, cartao, zc, { r: 24, luz: .52 }), ...(tt > 1.5 ? [{ tipo: 'brilho', tam: [2.4 * outE((tt - 1.5) * 2), .5 * outE((tt - 1.5) * 2)], cor: VIO, luz: 1.6 * Math.exp(-(tt - 1.5) * 6), pos: [bx, by, zc + .01] }] : []), { tipo: 'texto', tex: R.seta, tam: [.13, .20], a: rg(tt, .6, .8), pos: [li(bx + 1.3, bx + .42, q(tt)), li(by - .5, by - .10, q(tt)), zc + .04], e: 1 - .15 * Math.exp(-Math.abs(tt - 1.53) * 16) }] }) }] });
    return { palco: pal, n: t < .3 || t > 1.7 ? 8 : 1, bloom: .45, corte: 1.2, zoom: .35 * Math.exp(-t * 10), flash: .22 * Math.exp(-t * 16) };
  }],
  [26, 28, t => { // o convite vira luz e acende os celulares
    titulo(t, 'Convite', ['Mande o link.'], { px: 130, y: 236, cores: { 'link.': LAVANDA } }); const n = t < .5 ? 'criada1' : t < 1.5 ? 'criada2' : 'criada3', c1 = [.98, -.12, .55], c2 = [2.05, -.12, .30], de = [-.62, .28, .5];
    const arco = (f, a) => k => [li(de[0], f[0], k), li(de[1], f[1] + .3, k) + a * Math.sin(Math.PI * k), li(de[2], f[2] + .3, k)], ac = (tt, a) => rg(tt, a, a + .12), tel = (tt, a) => ({ tex: 'c-chat0', luz: .02 + .98 * ac(tt, a) + 1.2 * Math.exp(-Math.max(0, tt - a) * 9) * (tt > a) });
    const pal = tt => ({ cam: { pos: [.35 + .12 * tt, .30, 4.25 - .16 * tt], alvo: [.36, -.12, 0], nitido: 4.2 }, abre: .03, piso: -1.28, grupos: [{ pos: [-1.35, -.10, 0], rot: [-.03, .22, 0], ...placa({ tex: n }, { mais: [...solto(n, [644, 136.5, 568, 40], .16 * mola(tt * 1.4), { r: 20, luz: 1 + .8 * Math.exp(-Math.max(0, tt - .5) * 8) * (tt > .5) }), ...(tt > .5 ? solto('criada2', [474.8, 10, 330.4, 50], .36 * mola((tt - .5) * 1.4) + .001, { r: 25 }) : [])] }) },
      ...[[c1, 1.0], [c2, 1.5]].map(([p, a], i) => ({ pos: p, rot: [0, -.20 - .06 * i, 0], ...celular(tel(tt, a)) })), ...rastro(arco(c1, .8), tt, .62, .40, .42, VIO), ...rastro(arco(c2, 1.1), tt, 1.08, .44, .42, MEN)] });
    return { palco: pal, n: t < .25 ? 8 : t > .6 && t < 1.55 ? 4 : 1, bloom: .6, corte: 1.2, dir: [.22 * Math.exp(-t * 11), 0] };
  }],
  [28, 30, t => { // conversa
    titulo(t, 'Chat', ['Conversem.'], { px: 130, y: 540, cores: { 'Conversem.': LAVANDA } }); const n = 'c-chat' + cl(Math.floor(t / .5) + 1, 1, 3), RB = [390, 1300]; const bal = [[[18, 511.5, 94.5, 41], 0], [[189.8, 562.5, 182.3, 39], 1], [[18, 631, 134.5, 41], 0], [[18, 701.5, 122.8, 41], 0]];
    const pal = tt => ({ cam: { pos: [.25 + .10 * tt, .02, 3.55 - .10 * tt], alvo: [.12, 0, 0], nitido: 3.1 }, abre: .05, grupos: [{ pos: [1.98, 0, -.25], rot: [0, -.30, .03], ...celular({ tex: n }) }, ...bal.map(([r, d], i) => { const l = tt - i * .5, e = mola(l * 1.5), k = .0074, w = r[2] * k; return { frente: 2, pos: [d ? 1.36 - w / 2 : -.42 + w / 2, .78 - i * .50 + .12 * (1 - cl(e)), .35], rot: [0, -.10, 0], e: Math.max(.001, e), a: rg(l, 0, .08), itens: [{ tipo: 'brilho', tam: [w * 1.4, .8], cor: d ? VIO : [.12, .10, .2], luz: .35 }, rec('recados', r, RB, k, { r: 18, borda: .22 })] }; })] });
    return { palco: pal, n: t % .5 < .2 ? 4 : 1, bloom: .5, corte: 1.2, dir: [-.22 * Math.exp(-t * 11), 0] };
  }],
  [30, 32, t => { // votação
    titulo(t, 'Votação', ['A turma', 'escolhe.'], { px: 1290, cores: { 'escolhe.': LAVANDA } }); const v = cl(Math.floor(t / .5), 0, 3), n = 'c-voto' + v, r = [18, 428, 354, 267.4], k = .0056, l = t - v * .5;
    const pal = tt => ({ cam: { pos: [-.15 - .10 * tt, .02, 3.5 - .10 * tt], alvo: [.05, 0, 0], nitido: 2.95 }, abre: .05, grupos: [{ pos: [-1.95, 0, -.35], rot: [0, .32, -.03], ...celular({ tex: n, luz: .8 }) }, { frente: 3, pos: [-.28, -.02 + .015 * Math.sin(tt * 3), .45], rot: [-.02, .13 - .04 * tt, 0], e: li(.8, 1, cl(mola(tt * 1.4), 0, 1.1)) * (1 + .025 * Math.exp(-(tt % .5) * 12) * (tt > .5)), a: rg(tt, 0, .1), itens: [{ tipo: 'brilho', tam: [3.6, 2.6], cor: VIO, luz: .22 + .25 * Math.exp(-(tt % .5) * 7) * (tt > .5) }, rec(n, r, M, k, { r: 24, borda: .3 })] }] });
    return { palco: pal, n: t < .3 ? 6 : 1, bloom: .5, corte: 1.2, dir: [.22 * Math.exp(-t * 11), 0], flash: t > .5 ? .035 * Math.exp(-l * 12) : 0 };
  }],
  [32, 34, t => { // call: cada voz é uma cor
    titulo(t, 'Call de voz', ['E todo mundo', 'se ouve.'], { px: 130, cores: { 'ouve.': MENTA }, cor: MENTA }); const v = cl(Math.floor(t / .5), 0, 3), n = 'c-call' + v, y0 = v === 3 ? 438 : 428, h = v === 3 ? 64 : 54, ord = [2, 0, 1], cor = [VIO, MEN, ROSA]; const k = .0050;
    const pal = tt => ({ cam: { pos: [.35 - .10 * tt, .02, 3.6 - .10 * tt], alvo: [.10, 0, 0], nitido: 3.1 }, abre: .05, grupos: [{ pos: [2.25, 0, -.45], rot: [0, -.34, .03], ...celular({ tex: n, luz: .8 }) }, { frente: 3, pos: [.98, .80, .30], rot: [0, -.10, 0], itens: [{ tipo: 'brilho', tam: [2.9, .9], cor: MEN, luz: v === 3 ? .3 : .08 }, rec(n, [18, 296, 354, h], M, k, { r: 22, borda: .3 })] },
      ...[0, 1, 2].map(i => { const on = tt - (ord[i] + 1) * .5, a = on > 0 ? 1 : 0, voz = a * (.55 + .45 * Math.sin(tt * (17 + i * 4) + i) * Math.sin(tt * 7 + i * 2)); return { frente: 2, pos: [.98, .30 - i * .42, .30 + .10 * a * cl(mola(on * 1.5))], rot: [0, -.10, 0], itens: [...(a ? [{ tipo: 'brilho', tam: [1.0 + .35 * voz, 1.0 + .35 * voz], cor: cor[i], luz: .55 * voz + .5 * Math.exp(-on * 6), pos: [-.70, 0, -.02] }] : []), rec(n, [18, y0 + i * 81.5, 354, 71.5], M, k, { r: 20, borda: .15 + .5 * a * Math.exp(-on * 4) + .15 * a })] }; })] });
    return { palco: pal, n: t < .3 ? 6 : 1, bloom: .6, corte: 1.2, dir: [-.22 * Math.exp(-t * 11), 0] };
  }],
  [34, 36, t => { // 3, 2, 1, silêncio
    const i = Math.floor(t / .5), l = t % .5; if (t < 1.5) escreve(String(3 - i), W / 2, 700, { tam: 560, f: P, al: 'center', a: 1 - .35 * rg(l, .3, .5), b: 14 * (1 - outE(rg(l, 0, .15))), cor: [LAVANDA, MENTA, BRANCO][i], halo: .5 });
    const ap = t < 1.5 ? .10 + .55 * Math.exp(-l * 5) : 0; return { palco: tt => ({ ...trio(tt - 2, { a: 'criada3', b: 'c-call3' }), grupos: trio(tt - 2, { a: 'criada3', b: 'c-call3' }).grupos.map(g => ({ ...g, luz: ap })) }), forca: ap * .8, zoom: .12 * Math.exp(-l * 9), bloom: .7, fade: t < 1.5 ? 1 : 0, flash: .12 * Math.exp(-l * 14) * (t < 1.5) };
  }],
  [36, 40, t => { // segundo impacto: o mesmo quadro em três telas
    const q = sin(28.55 + t * .76); palavras(t, ['A mesma cena.'], .5, { px: W / 2, al: 'centro', y: 176, tam: 116, passo: .2, fim: 1.8 }); palavras(t, ['No mesmo segundo.'], 2, { px: W / 2, al: 'centro', y: 176, tam: 116, passo: .2, fim: 3.7, cores: { 'segundo.': VIOLETA } });
    const m = in3(rg(t, 3.62, 4)); return { palco: tt => { const p = trio(tt, { q, ctl: tt < 1.5 }); const k = in3(rg(tt, 3.62, 4)); const f = [0, .18, .1]; p.cam = { ...p.cam, pos: l3(p.cam.pos, [f[0], f[1], 1.5], k), alvo: l3(p.cam.alvo, f, k) }; return p; }, n: t < .3 || t > 3.55 ? 10 : 1, bloom: .75, corte: 1.2, zoom: .7 * Math.exp(-t * 9) + .3 * m, flash: .9 * Math.exp(-t * 13), c1: [.16, .07, .20], ca: .008 };
  }],
  [40, 44, t => { // o sofá vira cinema
    palavras(t, ['O sofá vira cinema.'], 1.0, { px: W / 2, al: 'centro', y: 150, tam: 104, passo: .2, fim: 3.7, cores: { 'cinema.': LAVANDA } });
    return { s: 'cinema', e: .9, u: { uF1: sin(32.95 + t * .60), uAv: out3(rg(t, 0, 4.4)) }, bloom: 1.0, corte: .6, zoom: .55 * Math.exp(-t * 10) + .4 * in3(rg(t, 3.7, 4)), flash: .25 * Math.exp(-t * 14) };
  }],
  [44, 46, t => { // legendas
    titulo(t, 'Áudio e legendas', ['Ajuste a', 'legenda.'], { px: 1390, tam: 88, cores: { 'legenda.': LAVANDA } }); const r = [350, 498, 470, 46];
    return { palco: tt => ({ cam: { pos: [.65 - .1 * tt, .10, 3.0 - .1 * tt], alvo: [.72, -.06, 0], nitido: 3 }, abre: .05, grupos: [{ pos: [0, 0, 0], rot: [-.03, .20, 0], ...placa({ tex: 'legendas.p', p: 'legendas.p', w: 'legendas.b', filme: coe(4.2 + t), fr: [0, 0, 1, 1] }, { mais: [...solto('legendas.p', [331, 146, 618, 428], .22 * mola((tt + .1) * 1.3), { r: 24 }), ...(tt > .5 ? solto('legendas.p', r, .22 + .20 * mola((tt - .5) * 1.4), { r: 20, luz: 1 + .7 * Math.exp(-(tt - .5) * 7) }) : [])] }) }] }), n: t < .25 ? 8 : 1, bloom: .5, corte: 1.2, dir: [.22 * Math.exp(-t * 11), 0] };
  }],
  [46, 48, t => { // transmitir
    titulo(t, 'Transmitir', ['Mande para', 'a TV.'], { px: 96, tam: 86, cores: { 'TV.': LAVANDA } }); const r = [350, 256, 580, 70], cli = Math.max(0, t - 1.0);
    return { palco: tt => ({ cam: { pos: [-.67 + .1 * tt, .10, 3.0 - .1 * tt - .9 * in3(rg(tt, 1.75, 2))], alvo: [-.74, .04, 0], nitido: 3 }, abre: .05, grupos: [{ pos: [0, 0, 0], rot: [-.03, -.20, 0], ...placa({ tex: 'transmitir', luz: .75 }, { mais: [...solto('transmitir', [331, 155, 618, 410], .22 * mola((tt + .1) * 1.3), { r: 24 }), ...(tt > .5 ? solto('transmitir', r, .22 + .22 * mola((tt - .5) * 1.4), { r: 20, luz: 1 + (t > 1 ? 1.3 * Math.exp(-cli * 6) : 0) }) : [])] }) }, ...rastro(k => [li(0, 3.4, k), li(.35, 1.3, k) + .3 * Math.sin(Math.PI * k), li(.6, 1.4, k)], tt, 1.2, .7, .5, VIO)] }), n: t < .25 || t > 1.15 ? 8 : 1, bloom: .55, corte: 1.2, dir: [-.22 * Math.exp(-t * 11), 0] };
  }],
  [48, 50, t => { // TV da sala e celular deitado
    titulo(t, 'Android e web', ['Ou leve', 'no bolso.'], { px: 130, y: 800, t0: .5, cores: { 'bolso.': LAVANDA } }); const q = sin(36.3 + t * .9);
    return { palco: tt => { const e = mola((tt - .45) * 1.1); return { cam: { pos: [.25 - .15 * tt, .12, 5.0 - .18 * tt], alvo: [.22, -.02, 0], nitido: li(5.2, 3.6, io(rg(tt, .5, .95))) }, abre: .07, piso: -1.42, grupos: [{ pos: [0, .30, -.6], rot: [0, .05, 0], itens: [{ tipo: 'luzfilme', filme: q, tam: [8.2, 4.6], cor: [1.3, 1.2, 1.2], luz: .8, pos: [0, 0, -.4], semRef: true }, { tipo: 'cor', tam: [5.12, 2.24], cor: [.012, .011, .018], raio: .04, borda: .5, pos: [0, 0, -.03] }, { tex: 'cheio.p', filme: q, fr: [0, 0, 1, 1], tam: [5.0, 2.12], raio: .015, luz: 1.1, uv: [0, 0, 1, 1], fa: 5 / 2.12 }, { tipo: 'cor', tam: [6.4, .34], cor: [.035, .030, .048], raio: .03, borda: .35, pos: [0, -1.52, .1] }] }, { frente: 3, pos: [1.35, li(-2.4, -.52, e), 1.7], rot: [-.05, -.20 + .05 * tt, -.05], ...celular({ tex: 'deitado.p', p: 'deitado.p', w: 'deitado.b', filme: q, fr: [0, 0, 1, 1], fa: 844 / 390 }, { deitado: true, filme: q }) }] }; }, n: t < .2 || (t > .4 && t < .9) ? 8 : 1, bloom: .8, corte: .8, zoom: .5 * Math.exp(-t * 10), flash: .25 * Math.exp(-t * 14), forca: .5 };
  }],
  [50, 54, (t, g) => { // um gênero por batida
    const i = Math.min(7, Math.floor(t / .5)), l = t - i * .5, [s, gen] = MUNDOS[i], e = outE(rg(l, 0, .22)); fonte(230, P); const w = x.measureText(gen).width; escreve(gen, W / 2 - 40 * (1 - e) * (i % 2 ? 1 : -1), 625, { tam: 230, f: P, al: 'center', a: cl(l * 14), b: 16 * (1 - e), halo: 0 });
    MUNDOS.forEach(([, n], k) => { x.save(); x.font = `700 30px ${P}`; const px = 170 + k * 200, on = k === i; x.globalAlpha = .95; x.fillStyle = on ? LAVANDA : 'rgba(23,19,31,.78)'; x.beginPath(); x.roundRect(px, 950, 184, 62, 31); x.fill(); x.lineWidth = 2; x.strokeStyle = on ? LAVANDA : 'rgba(194,180,255,.28)'; x.stroke(); x.fillStyle = on ? '#17131f' : '#efeaff'; x.textAlign = 'center'; x.fillText(n, px + 92, 991); x.restore(); });
    return { s, e: .62, lt: .25 + l, u: { uMapa: R.mapa }, zoom: .8 * Math.exp(-l * 13) + .4 * in3(rg(l, .38, .5)), flash: .14 * Math.exp(-l * 18), bloom: s === 'lua' ? .5 : .85, ca: .01, txtBlur: 0 };
  }],
  [54, 56, t => { // mural com todas as telas
    const pal = tt => { const k = out3(rg(tt, 0, 1.9)), d = li(1.4, 9.5, k), f = in3(rg(tt, 1.55, 2)); const gr = []; for (let c = -6; c <= 6; c++) for (let l = -3; l <= 3; l++) { const n = Math.abs((c + 6) * 7 + (l + 3) * 5), cel = (c + 6) % 4 === 3, a = c * .27, raio = 9, py = l * 1.58 + (c % 2 ? .3 : -.3) + (tt - 1) * .5 * (c % 2 ? 1 : -1); gr.push({ pos: [Math.sin(a) * raio, py, -Math.cos(a) * raio + raio], rot: [0, -a, 0], itens: [{ tex: 'mini:' + (cel ? TELAC[n % TELAC.length] : TELAS[n % TELAS.length]), uv: cel ? [0, .06, 1, .54] : [0, 0, 1, 1], tam: cel ? [1.28, 1.50] : [2.36, 1.33], luz: 1.15, raio: .07, borda: .3 }] }); }
      return { cam: { pos: [.4 * (1 - k), -.1, d - 9 * f], alvo: [0, 0, -3], giro: li(.16, 0, k), nitido: 60 }, grupos: gr }; };
    return { palco: pal, n: 6, bloom: .5, corte: 1.2, zoom: .5 * Math.exp(-t * 10) + 1.0 * in3(rg(t, 1.6, 2)), flash: .3 * Math.exp(-t * 14) + .8 * in3(rg(t, 1.8, 2)), ca: .01 };
  }],
  [56, 60, t => { // a marca
    const i = t < 1 ? 0 : t < 2 ? 1 : 2, l = t - [0, 1, 2][i], e = outE(rg(l, 0, .8)); const c = [[[0, 0, 1.62 - .30 * e], [0, 0, -1], 0], [[.70 - .26 * l, -.13, .34], [-.30, .36, -.85], .10], [[0, -.10, 1.50 - .14 * e - .02 * l], [0, 0, -1], 0]][i];
    palavras(t, ['O play é junto.'], 2.5, { px: W / 2, al: 'centro', y: 900, tam: 124, passo: .25, fim: 3.74, cores: { 'junto.': VIOLETA } });
    return { s: 'metal', e: .85, u: { uSdf: R.marca, uAsp: R.marcaA, uRo: c[0], uDir: c[1], uRoll: c[2], uMonta: i ? 0 : Math.exp(-l * 7), uLuz: t * 1.5 - 1.2 }, zoom: (i ? .25 : .8) * Math.exp(-l * 11), flash: i ? .07 * Math.exp(-l * 16) : 1.0 * Math.exp(-l * 12), fade: 1 - in3(rg(t, 3.72, 4)), bloom: 1.1, ca: .02 };
  }],
  [60, 66, t => { // a mesma fachada, a mesma cena nas três janelas
    const q = sin(36.1 + t * .62), a = rg(t, 0, .45); palavras(t, ['Um filme só.'], .5, { y: 470, tam: 150, passo: .25, fim: 1.9, cores: { 'só.': LAVANDA } });
    const b = outE(rg(t, 2.25, 2.75)), al = rg(t, 2.25, 2.5); if (al > 0) { x.save(); x.globalAlpha = al; x.drawImage(R.logo, 128, 300 + 20 * (1 - b), 132, 132); x.restore(); fonte(120, P); escreve('Watch', 290, 404 + 20 * (1 - b), { tam: 120, f: P, a: al, halo: 0 }); fonte(120, P); const w = x.measureText('Watch').width; escreve('X', 290 + w, 404 + 20 * (1 - b), { tam: 120, f: P, a: al, cor: LAVANDA, halo: 0 }); }
    palavras(t, ['bruninsx.github.io/watchx'], 2.75, { y: 520, tam: 50, f: P, cores: { 'bruninsx.github.io/watchx': BRANCO } }); escreve('Web e Android', 130, 584, { tam: 34, f: P, peso: 600, cor: LAVANDA, a: rg(t, 3.1, 3.4), halo: 0 });
    escreve('Cenas: Sintel, Big Buck Bunny e Tears of Steel. © Blender Foundation, CC BY 3.0', 130, 1010, { tam: 24, f: P, peso: 500, cor: '#cfc8e2', a: .85 * rg(t, 3.25, 3.6), halo: 0 });
    return { ...predio(t, .9 - .42 * io(rg(t, 0, 6)), [q, q, q], [1, 1, 1]), fade: a * (1 - rg(t, 5.55, 5.95)) };
  }],
];
// notebook e dois celulares, o mesmo quadro nos três
function trio(t, { q, a, b, ctl }) {
  const g = li(-.34, .16, io(rg(t, -.4, 4.2))), d = li(4.75, 4.35, rg(t, 0, 4)); return { cam: { pos: [Math.sin(g) * d, .20 - .03 * t, Math.cos(g) * d], alvo: [0, .10, .1], nitido: d - .4 }, abre: .025, piso: -1.16, grupos: [{ pos: [0, .18, 0], rot: [-.02, 0, 0], ...notebook(q ? { tex: 'cheio.p', filme: q, fr: [0, 0, 1, 1], ...(ctl ? { p: 'cheio.p', w: 'cheio.b' } : {}) } : { tex: a }, { filme: q }) }, { pos: [-2.42, -.12, .55], rot: [0, .30, 0], ...celular(q ? salaC(q, ctl) : { tex: b }, { filme: q }) }, { pos: [2.42, -.12, .55], rot: [0, -.30, 0], ...celular(q ? salaC(q, ctl) : { tex: b }, { filme: q }) }] };
}

// ---------- recursos fixos
function sdf(desenha, w, h) { // distância exata até a borda (Felzenszwalb), para o relevo do metal
  const c = new OffscreenCanvas(w, h), g = c.getContext('2d', { willReadFrequently: true }); g.fillStyle = '#fff'; desenha(g, w, h); const a = g.getImageData(0, 0, w, h).data, d = new Float64Array(w * h); for (let i = 0; i < w * h; i++) d[i] = a[i * 4 + 3] > 127 ? 1e9 : 0;
  const passa = (n, get, set) => { const f = new Float64Array(n), v = new Int32Array(n), z = new Float64Array(n + 1); for (let i = 0; i < n; i++) f[i] = get(i); let k = 0; v[0] = 0; z[0] = -1e20; z[1] = 1e20; for (let q = 1; q < n; q++) { let s; do { const r = v[k]; s = (f[q] + q * q - f[r] - r * r) / (2 * q - 2 * r); } while (s <= z[k] && --k > -1); k++; v[k] = q; z[k] = s; z[k + 1] = 1e20; } k = 0; for (let q = 0; q < n; q++) { while (z[k + 1] < q) k++; set(q, (q - v[k]) ** 2 + f[v[k]]); } };
  for (let i = 0; i < w; i++) passa(h, j => d[j * w + i], (j, v) => (d[j * w + i] = v)); for (let j = 0; j < h; j++) passa(w, i => d[j * w + i], (i, v) => (d[j * w + i] = v));
  const o = new Uint8ClampedArray(w * h * 4); for (let i = 0; i < w * h; i++) { const v = cl(Math.sqrt(d[i]) / (w * .045)) * 255; o.set([v, v, v, 255], i * 4); } const t = new OffscreenCanvas(w, h); t.getContext('2d').putImageData(new ImageData(o, w, h), 0, 0); const r = new OffscreenCanvas(w, h), k = r.getContext('2d'); k.filter = 'blur(1.5px)'; k.drawImage(t, 0, 0); return r;
}
window.pronto = (async () => {
  await Promise.all([document.fonts.load('40px FilmeSerif', 'São'), document.fonts.load('800 40px Produto', 'São'), document.fonts.load('600 40px Produto', 'São')]); prepara();
  R.logo = await new Promise(r => { const i = new Image(); i.onload = () => r(i); i.src = 'assets/logo.svg'; }); R.mapa = tex(await abre('assets/mapa.png'), { mip: true });
  R.marca = tex(sdf((g, w, h) => { g.drawImage(R.logo, w * .03, h * .13, h * .72, h * .72); g.font = '800 300px Produto'; const m = g.measureText('WatchX').width; g.font = `800 ${300 * w * .66 / m}px Produto`; g.fillText('WatchX', w * .30, h * .68); }, 2000, 620)); R.marcaA = 2000 / 620;
  { const c = new OffscreenCanvas(144, 222); seta(c.getContext('2d')); R.seta = tex(c, { mip: true, premult: true }); }
  const c = new OffscreenCanvas(1400, 820), g = c.getContext('2d'); g.fillStyle = 'rgba(6,5,12,.9)'; for (let l = 0; l < 6; l++) for (let k = 0; k < 14; k++) { if (l === 5 && k > 3 && k < 9) { if (k === 4) { g.beginPath(); g.roundRect(60 + 4 * 92, 40 + 5 * 70, 5 * 92 - 10, 60, 10); g.fill(); } continue; } g.beginPath(); g.roundRect(60 + k * 92, 40 + l * 70, 82, 60, 10); g.fill(); } g.fillStyle = 'rgba(120,110,160,.16)'; g.beginPath(); g.roundRect(430, 500, 540, 290, 22); g.fill(); R.teclas = tex(c, { mip: true, premult: true });
})();

window.DURACAO = DUR;
window.seek = async t => {
  await window.pronto; t = cl(t, 0, DUR - 1e-4); x.setTransform(1, 0, 0, 1, 0, 0); x.clearRect(0, 0, W, H); x.filter = 'none'; const [a, , f] = ROTEIRO.find(r => t < r[1] - 1e-6), l = t - a, r = f(l, t);
  await garante(r.palco ? [...texturasDe(r.palco(l)), ...((r.n ?? 1) > 1 ? [...texturasDe(r.palco(l - .011)), ...texturasDe(r.palco(l + .011))] : [])] : Object.values(r.u ?? {}).filter(v => typeof v === 'string')); pinta(r, l, t);
};
window.quadro = async t => { await window.seek(t); const b = await new Promise(r => cv.toBlob(r, 'image/jpeg', .96)), u = new Uint8Array(await b.arrayBuffer()); let s = ''; for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode(...u.subarray(i, i + 32768)); return btoa(s); };
if (!navigator.webdriver) { let t = 0, oc = false; const d = async () => { if (oc) return; oc = true; const q = t; await window.seek(q); oc = false; if (q !== t) d(); }; addEventListener('pointermove', e => { if (e.buttons) { t = cl(e.clientX / innerWidth) * DUR; d(); } }); d(); } // prévia: arraste para os lados
