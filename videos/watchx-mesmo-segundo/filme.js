// "O mesmo segundo": 34 s, 1080x1920, 30 fps, 120 BPM (1 batida = 15 quadros, 1 compasso = 2 s).
// Contrato: window.seek(t) desenha o quadro do tempo t e nada mais. Sem relógio, sem estado, sem sorteio.
import { VS, FS, PILULA_VS, PILULA_FS } from './shaders.js';

const W = 1080, H = 1920, DUR = 34, AGORA_H = 30;
const VIOLETA = '#a98aff', MENTA = '#8ddcc4', BRANCO = '#f7f4fb';
const cv = document.getElementById('c');
const gl = cv.getContext('webgl2', { antialias: false, preserveDrawingBuffer: true });
gl.getExtension('EXT_color_buffer_float'); gl.getExtension('OES_texture_float_linear');
const txt = Object.assign(document.createElement('canvas'), { width: W, height: H }), x = txt.getContext('2d');

// ---------- curvas (forma fechada)
const cl = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), li = (a, b, t) => a + (b - a) * t;
const rg = (t, a, b) => cl((t - a) / (b - a)), outE = t => (t >= 1 ? 1 : 1 - 2 ** (-10 * t)), out3 = t => 1 - (1 - t) ** 3;
const io = t => t * t * t * (t * (t * 6 - 15) + 10), in3 = t => t * t * t;

// ---------- GL
const progs = {};
function prog(vs, fs, nome) {
  const p = gl.createProgram();
  for (const [t, s] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]]) {
    const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o);
    if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw new Error(nome + ': ' + gl.getShaderInfoLog(o));
    gl.attachShader(p, o);
  }
  gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(nome + ': ' + gl.getProgramInfoLog(p));
  return p;
}
const P = n => progs[n] ??= n === 'pilula' ? prog(PILULA_VS, PILULA_FS, n) : prog(VS, FS[n], n);
function tex(src, { linear = true, clamp = true, mip = false, premult = false } = {}) {
  const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t);
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, premult);
  if (src) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, src);
  if (mip) gl.generateMipmap(gl.TEXTURE_2D);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, mip ? gl.LINEAR_MIPMAP_LINEAR : linear ? gl.LINEAR : gl.NEAREST);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, linear ? gl.LINEAR : gl.NEAREST);
  for (const w of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, w, clamp ? gl.CLAMP_TO_EDGE : gl.REPEAT);
  return t;
}
function alvo(w, h) {
  const t = tex(null); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, w, h, 0, gl.RGBA, gl.HALF_FLOAT, null);
  const f = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, f);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0); return { t, f, w, h };
}
function passe(nome, dst, u = {}) {
  const p = P(nome); gl.useProgram(p); gl.bindFramebuffer(gl.FRAMEBUFFER, dst ? dst.f : null);
  gl.viewport(0, 0, dst ? dst.w : W, dst ? dst.h : H); uni(p, { uRes: dst ? [dst.w, dst.h] : [W, H], ...u }); gl.drawArrays(gl.TRIANGLES, 0, 3);
}
function uni(p, u) {
  let n = 0;
  for (const [k, v] of Object.entries(u)) {
    const l = gl.getUniformLocation(p, k); if (!l) continue;
    if (v instanceof WebGLTexture) { gl.activeTexture(gl.TEXTURE0 + n); gl.bindTexture(gl.TEXTURE_2D, v); gl.uniform1i(l, n++); }
    else if (typeof v === 'number') gl.uniform1f(l, v);
    else if (v.length === 2) gl.uniform2fv(l, v); else if (v.length === 3) gl.uniform3fv(l, v); else gl.uniformMatrix3fv(l, false, v);
  }
}

// ---------- texto
function fonte(tam, f = 'FilmeSerif') { x.font = `${tam}px ${f}`; }
const S = 'FilmeSerif', M = 'FilmeMono';
// palavra por palavra: cada uma sobe 26 px, sai do desfoque e assenta em 0,3 s
function palavras(t, linhas, t0, { y, tam = 100, passo = 0.25, fim = 1e9, esq = null, cores = {}, sombra = false }) {
  if (t < t0 || t > fim + 0.12) return;
  const sai = rg(t, fim, fim + 0.12); let i = 0;
  linhas.forEach((ln, k) => {
    fonte(tam); const ws = ln.split(' '), larg = x.measureText(ln).width, esp = x.measureText(' ').width;
    let cx = esq ?? (W - larg) / 2;
    for (const w of ws) {
      const e = rg(t, t0 + i * passo, t0 + i * passo + 0.3), p = outE(e);
      if (e > 0) escreve(w, cx, y + k * tam * 1.12 - 26 * (1 - p) - 18 * sai, { tam, cor: cores[w] ?? BRANCO, a: cl(e * 3) * (1 - sai), b: 9 * (1 - p) + 8 * sai, sombra, halo: sombra ? .15 : .55 });
      cx += x.measureText(w).width + esp; i++;
    }
  });
}
function escreve(s, px, py, { tam = 100, cor = BRANCO, a = 1, b = 0, f = S, al = 'left', halo = 0.55, sombra = false } = {}) {
  if (a <= 0.003) return; x.save(); fonte(tam, f); x.textAlign = al; x.globalAlpha = a; x.fillStyle = cor;
  if (b > 0.4) x.filter = `blur(${b.toFixed(1)}px)`;
  x.shadowColor = 'rgba(10,4,20,.8)'; for (const k of sombra ? [0.62, 0.3, 0.12] : [0.28]) { x.shadowBlur = tam * k; x.fillText(s, px, py); }
  x.shadowColor = cor; x.shadowBlur = tam * 0.22 * halo; x.globalAlpha = a * 0.85; x.fillText(s, px, py); x.restore();
}
function cursor(px, py, tam, cor, a = 1) {
  x.save(); x.fillStyle = cor; x.globalAlpha = a; x.shadowColor = cor;
  for (const b of [60, 22, 0]) { x.shadowBlur = b; x.fillRect(px, py - tam * 0.80, tam * 0.075, tam * 1.02); } x.restore();
}
// linha digitada; devolve a posição do cursor
function digita(s, t, t0, dt, { y, tam, cor, esq, some = 1e9, pisca = true }) {
  fonte(tam); const n = cl(Math.floor((t - t0) / dt) + 1, 0, s.length), ini = esq ?? (W - x.measureText(s).width) / 2;
  const q = rg(t, some, some + 0.18); // cai na água
  x.save(); x.translate(0, y + tam * 0.25); x.scale(1, 1 - in3(q)); x.translate(0, -y - tam * 0.25);
  for (let i = 0; i < n; i++) {
    const p = outE(rg(t, t0 + i * dt, t0 + i * dt + 0.22));
    escreve(s[i], ini + x.measureText(s.slice(0, i)).width, y - 14 * (1 - p), { tam, a: cl(p * 3) * (1 - q), b: 5 * (1 - p) });
  }
  const c = ini + x.measureText(s.slice(0, n)).width + tam * 0.07;
  const lig = !pisca || n < s.length || (t % 1) < 0.62;
  if (lig && q < 0.98) cursor(c, y, tam, cor); x.restore(); return c;
}

// ---------- recursos (montados uma vez)
let T = {}, CENA, B = [], bufP;
const CID = ['São Paulo', 'Manaus', 'Recife', 'Porto Alegre', 'Belém', 'Salvador', 'Curitiba', 'Fortaleza', 'Goiânia', 'Natal', 'Cuiabá', 'Vitória',
  'Belo Horizonte', 'Florianópolis', 'São Luís', 'Maceió', 'Campinas', 'Santos', 'Palmas', 'Aracaju', 'Teresina', 'João Pessoa', 'Brasília', 'Macapá',
  'Niterói', 'Londrina', 'Uberlândia', 'Rio Branco', 'Boa Vista', 'Porto Velho', 'Campo Grande', 'Joinville', 'Olinda', 'Sorocaba', 'Caxias do Sul', 'Santarém',
  'Ribeirão Preto', 'Juiz de Fora', 'Blumenau', 'Feira de Santana', 'Petrolina', 'Ouro Preto', 'Ilhéus', 'Parnaíba', 'Mossoró', 'Dourados', 'Pelotas', 'Marabá'];
const rnd = n => { const s = Math.sin(n * 127.1 + 11.7) * 43758.5453; return s - Math.floor(s); };

function sdf(desenha, w, h) { // distância exata até a borda (Felzenszwalb), só por dentro
  const c = new OffscreenCanvas(w, h), g = c.getContext('2d', { willReadFrequently: true }); g.fillStyle = '#fff'; desenha(g, w, h);
  const a = g.getImageData(0, 0, w, h).data, d = new Float64Array(w * h); for (let i = 0; i < w * h; i++) d[i] = a[i * 4 + 3] > 127 ? 1e9 : 0;
  const passa = (n, get, set) => { const f = new Float64Array(n), v = new Int32Array(n), z = new Float64Array(n + 1); for (let i = 0; i < n; i++) f[i] = get(i); let k = 0; v[0] = 0; z[0] = -1e20; z[1] = 1e20;
    for (let q = 1; q < n; q++) { let s; do { const r = v[k]; s = (f[q] + q * q - f[r] - r * r) / (2 * q - 2 * r); } while (s <= z[k] && --k > -1); k++; v[k] = q; z[k] = s; z[k + 1] = 1e20; }
    k = 0; for (let q = 0; q < n; q++) { while (z[k + 1] < q) k++; set(q, (q - v[k]) ** 2 + f[v[k]]); } };
  for (let i = 0; i < w; i++) passa(h, j => d[j * w + i], (j, v) => (d[j * w + i] = v)); for (let j = 0; j < h; j++) passa(w, i => d[j * w + i], (i, v) => (d[j * w + i] = v));
  const o = new Uint8Array(w * h * 4); for (let i = 0; i < w * h; i++) { const v = cl(Math.sqrt(d[i]) / (w * 0.055)) * 255; o.set([v, v, v, 255], i * 4); }
  // leve suavização tira o degrau da máscara binária
  const t = new OffscreenCanvas(w, h), q = t.getContext('2d'); q.putImageData(new ImageData(new Uint8ClampedArray(o), w, h), 0, 0); const r = new OffscreenCanvas(w, h), k = r.getContext('2d'); k.filter = 'blur(1.6px)'; k.drawImage(t, 0, 0); return { c: r, asp: w / h };
}
function atlas(seg) {
  const c = new OffscreenCanvas(2048, 1152), g = c.getContext('2d');
  CID.forEach((n, i) => { const X = (i % 4) * 512, Y = Math.floor(i / 4) * 96, e = i === 0 || i === 1, k = i === 0 ? VIOLETA : MENTA;
    g.fillStyle = e ? k : i % 5 ? '#1c1530' : '#e9e4f7'; g.beginPath(); g.roundRect(X + 5, Y + 7, 502, 82, 41); g.fill(); g.lineWidth = 3; g.strokeStyle = e ? '#fff' : 'rgba(169,138,255,.65)'; g.stroke();
    g.fillStyle = e || !(i % 5) ? '#130c24' : '#efeaff'; g.font = '40px FilmeSerif'; g.fillText(n, X + 34, Y + 61, 300); g.font = '34px FilmeMono'; g.textAlign = 'right'; g.fillText(seg, X + 482, Y + 60); g.textAlign = 'left'; });
  return tex(c, { mip: true, premult: true });
}
const imagem = async u => createImageBitmap(await (await fetch(u)).blob(), { colorSpaceConversion: 'none' });
window.pronto = (async () => {
  await Promise.all([document.fonts.load('40px FilmeSerif', 'São'), document.fonts.load('40px FilmeMono', '0;')]);
  T.txt = tex(null); T.mapa = tex(await imagem('assets/mapa.png'), { mip: true, clamp: false }); T.esp = tex(await imagem('assets/espectro.png'));
  const d = new OffscreenCanvas(768, 96), g = d.getContext('2d'); g.fillStyle = '#000'; g.fillRect(0, 0, 768, 96); g.fillStyle = '#fff'; g.font = '96px FilmeMono'; g.textAlign = 'center'; [...'0123456789-.'].forEach((c, i) => g.fillText(c, i * 64 + 32, 82)); T.dig = tex(d, { mip: true });
  const play = sdf((g, w, h) => { g.font = `${h * 0.92}px FilmeSerif`; g.textAlign = 'center'; g.fillText('Play.', w / 2, h * 0.70); }, 1600, 900);
  const logo = await new Promise(async r => { const i = new Image(); i.onload = () => r(i); i.src = 'assets/logo.svg'; });
  const marca = sdf((g, w, h) => { g.drawImage(logo, w * 0.27, h * 0.03, w * 0.46, w * 0.46); g.font = `${w * 0.262}px FilmeSerif`; g.textAlign = 'center'; g.fillText('WatchX', w / 2, h * 0.86); }, 1500, 1500);
  T.play = tex(play.c); T.playA = play.asp; T.marca = tex(marca.c); T.marcaA = marca.asp;
  T.atl = {}; bufP = gl.createBuffer(); T.vao = gl.createVertexArray(); T.vazio = gl.createVertexArray();
  gl.bindVertexArray(T.vao); gl.bindBuffer(gl.ARRAY_BUFFER, bufP); for (const i of [0, 1]) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, 4, gl.FLOAT, false, 32, i * 16); gl.vertexAttribDivisor(i, 1); } gl.bindVertexArray(T.vazio);
  CENA = {}; B = [[270, 480], [270, 480], [135, 240], [135, 240], [68, 120], [68, 120]].map(s => alvo(...s));
})();
const cena = e => (CENA[e] ??= alvo(Math.round(W * e), Math.round(H * e)));

// ---------- globo: câmera em JS para o arco e os nomes caírem no lugar certo
const SP = [-23.5505, -46.6333], MAO = [-3.119, -60.0217], KM = 2689;
const esf = ([la, lo]) => { const a = la * Math.PI / 180, b = lo * Math.PI / 180; return [Math.cos(a) * Math.sin(b), Math.sin(a), Math.cos(a) * Math.cos(b)]; };
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const nz = a => { const l = Math.hypot(...a); return a.map(v => v / l); }, sub = (a, b) => a.map((v, i) => v - b[i]), esc = (a, k) => a.map(v => v * k);
function camGlobo(alvoLL, dist, roll, foco) {
  const n = esf(alvoLL), ro = esc(n, dist), w = esc(n, -1), up = [Math.sin(roll), Math.cos(roll), 0], u = nz(cross(w, up)), v = cross(u, w);
  return { ro, m: [...u, ...v, ...w], foco, proj: q => { const d = sub(q, ro), z = dot(d, w); return [W / 2 + (dot(d, u) / z) * foco * H / 2, H / 2 - (dot(d, v) / z) * foco * H / 2]; } };
}
const arco = k => { const a = esf(SP), b = esf(MAO), o = Math.acos(dot(a, b)); const s = Math.sin(o); return esc(a.map((v, i) => (v * Math.sin((1 - k) * o) + b[i] * Math.sin(k * o)) / s), 1 + 0.085 * Math.sin(Math.PI * k)); };

// ---------- ROTEIRO: [início, fim, função]. Todo corte cai em batida (múltiplo de 0,5 s).
const MUNDOS = [['oceano', 'romance'], ['cidade', 'ação'], ['deserto', 'aventura'], ['aurora', 'fantasia'], ['alpes', 'épico'], ['lava', 'desastre'], ['lua', 'ficção'], ['buraco', 'espaço']];
const fmt = s => `${Math.floor(s / 3600)}:${String(Math.floor(s / 60) % 60).padStart(2, '0')}:${String(Math.floor(s) % 60).padStart(2, '0')}`;

const ROTEIRO = [
  [0, 4, (t, g) => { // A
    const z = in3(rg(t, 3.55, 4)); fonte(116); const cx = (W + x.measureText('Tô. Só que longe.').width) / 2 + 12.5, cy = 866; x.save();
    if (z > 0) { const k = 1 + z * 150; x.translate(li(cx, W / 2, Math.min(1, z * 6)), li(cy, H / 2, Math.min(1, z * 6))); x.scale(k, k); x.translate(-cx, -cy); } // mergulha dentro do cursor
    if (t < 2) digita('Você tá aí?', t, -0.02, 0.105, { y: 900, tam: 128, cor: VIOLETA, some: 1.78 });
    else digita('Tô. Só que longe.', t, 2.0, 0.075, { y: 900, tam: 116, cor: MENTA, pisca: false }); x.restore();
    return { s: 'agua', e: .5, u: { uTxt: T.txt, uAmp: .55 + .4 * Math.exp(-(t % 2) * 2) }, zoom: .5 * z, bloom: 1.1, flash: 0 };
  }],
  [4, 8, (t, g) => { // B
    const e = io(rg(t, 0, 3.4)), m = in3(rg(t, 3.45, 4)); const ll = [li(8, -13.2, out3(rg(t, 0, 1.6))), li(-92, -53.3, out3(rg(t, 0, 1.9)))];
    const cg = camGlobo(ll, li(4.6, 2.32, out3(rg(t, 0, 2.2))) - .16 * e - m * .95, li(.28, -.05, e), 1.9), k = io(rg(t, 0.75, 2.1));
    const p0 = cg.proj(esf(SP)), p1 = cg.proj(esf(MAO)); x.save(); x.lineCap = 'round';
    if (k > 0) for (const [lw, a, b] of [[16, .18, 30], [7, .9, 16]]) { for (let i = 0; i < 60 * k; i++) { const q = cg.proj(arco(i / 60)), r = cg.proj(arco(Math.min(k, (i + 1) / 60))); x.strokeStyle = mistura(i / 60); x.globalAlpha = a * (1 - m); x.shadowBlur = b; x.shadowColor = x.strokeStyle; x.lineWidth = lw; x.beginPath(); x.moveTo(...q); x.lineTo(...r); x.stroke(); } }
    x.restore();
    const po = (q, cor, a, nome, dx, al) => { if (a <= 0) return; const pu = (g % .5) / .5; x.save(); x.globalAlpha = a * (1 - m); x.fillStyle = cor; x.shadowColor = cor; x.shadowBlur = 40; x.beginPath(); x.arc(...q, 15, 0, 7); x.fill(); x.globalAlpha *= 1 - pu; x.lineWidth = 4; x.strokeStyle = cor; x.beginPath(); x.arc(...q, 15 + 60 * outE(pu), 0, 7); x.stroke(); x.restore(); escreve(nome, q[0] + dx, q[1] + 15, { tam: 46, a: a * (1 - m), al }); };
    po(p0, VIOLETA, cl(rg(t, .4, .6)), 'São Paulo', 42, 'left'); po(p1, MENTA, cl(rg(t, 1.9, 2.05)), 'Manaus', -42, 'right');
    const n = Math.round(KM * k).toLocaleString('pt-BR'), ap = rg(t, .5, .75); escreve(`${n} km`, W / 2, 470 - 20 * (1 - outE(ap)), { tam: 168, a: ap * (1 - m), b: 8 * (1 - outE(ap)), al: 'center' });
    palavras(t, ['entre vocês dois.'], 2.0, { y: 590, tam: 76, passo: .2, fim: 3.55 });
    return { s: 'globo', e: 1, u: { uMapa: T.mapa, uRo: cg.ro, uCam: cg.m, uFoc: 1.9 }, zoom: .55 * Math.exp(-t * 7) + 1.1 * m, bloom: 1.0, flash: .35 * Math.exp(-t * 14) };
  }],
  [8, 12, (t, g) => { // C: números -> espectrograma -> relevo
    const a = io(rg(t, .35, 1.75)), b = io(rg(t, 1.65, 2.75)), f = rg(t, 2.6, 4); const y = li(.10 * 34 ** a, .50, b) - .10 * f, zz = g * .5 + li(.0, .30, a) + li(0, -1.55, b) + .55 * f;
    const tomba = b * 1.29; const xx = li(li(.33, 0, a), li(0, .20, b) - .35 * f, b);
    palavras(t, ['A mesma cena.'], .5, { y: 560, tam: 108, passo: .25, fim: 1.8 });
    palavras(t, ['O mesmo', 'segundo.'], 2.0, { y: 470, tam: 160, passo: .5, fim: 3.7, cores: { 'segundo.': VIOLETA } });
    if (t > 2.0 && t < 3.76) escreve('som deste filme, lido em código', W / 2, 1400, { tam: 32, f: M, al: 'center', a: .7 * rg(t, 2.6, 2.9), halo: 0 });
    return { s: 'espectro', e: .75, u: { uEsp: T.esp, uDig: T.dig, uRo: [xx, y, zz], uDir: [-.10 * b, -Math.cos(tomba), Math.sin(tomba) + 1e-3], uRoll: li(0, .10 * Math.sin(t * 1.2), b), uAlt: .52 * out3(b), uNum: 1 - rg(a, .28, .62), uAgora: g },
      zoom: .9 * Math.exp(-t * 9) + .35 * Math.sin(Math.PI * a) ** 2 + (t > 3.76 ? .0 : 0), dir: [0, .10 * Math.sin(Math.PI * b) ** 2], bloom: 1.05, fade: t > 3.76 ? 0.0 : 1, ca: .012 };
  }],
  [12, 14, (t, g) => { // D: Play. (4 ângulos, um por batida)
    const i = Math.min(3, Math.floor(t / .5)), l = t - i * .5, e = outE(rg(l, 0, .5));
    const c = [[[0, 0, 3.75 - .5 * e], [0, 0, -1], 0], [[-.95 + .16 * e, -.40, .62], [.62, .42, -.80], -.16], [[.62 - .2 * l, -.62, .55], [-.25, .72, -.72], .14], [[0, -.02, 4.35 - .6 * e], [0, .01, -1], 0]][i];
    return { s: 'metal', e: .8, u: { uSdf: T.play, uAsp: T.playA, uRo: c[0], uDir: c[1], uRoll: c[2], uMonta: i ? 0 : Math.exp(-l * 10) - Math.exp(-5), uLuz: t * 2.6 - 1.2 }, zoom: (i ? .30 : .8) * Math.exp(-l * 13), dir: i % 2 ? [.12 * Math.exp(-l * 14), 0] : [0, 0], flash: i ? .10 * Math.exp(-l * 16) : .9 * Math.exp(-l * 17), bloom: 1.15, ca: .02 };
  }],
  [14, 22, (t, g) => { // E: um mundo por segundo
    const i = Math.min(7, Math.floor(t)), l = t - i, [s, gen] = MUNDOS[i], en = Math.exp(-l * 11), sa = in3(rg(l, .80, 1));
    palavras(t, ['Qualquer', 'filme.'], 0, { y: 520, tam: 170, passo: .5, fim: 3.7, esq: 90, sombra: true });
    palavras(t, ['Ao mesmo', 'tempo.'], 4, { y: 520, tam: 170, passo: .5, fim: 7.7, esq: 90, sombra: true });
    hud(g, gen, l);
    return { s, e: .72, u: { uMapa: T.mapa }, zoom: .85 * en + .5 * sa, dir: [0, 0], flash: .16 * Math.exp(-l * 18), bloom: s === 'lua' ? .5 : .85, ca: .010, txtBlur: 0 };
  }],
  [22, 26, (t, g) => { // F: cidades voando e se juntando
    const j = io(rg(t, 2.2, 3.9)); palavras(t, ['Cada um', 'no seu canto.'], .25, { y: 800, tam: 132, passo: .25, fim: 1.85 }); palavras(t, ['Todo mundo', 'na mesma sala.'], 2.0, { y: 800, tam: 132, passo: .25, fim: 3.55, cores: { sala: VIOLETA } });
    return { s: 'tunel', e: .8, t, j, zoom: .4 * Math.exp(-t * 8) + .035 + .5 * in3(rg(t, 3.4, 4)), bloom: .8, flash: .5 * Math.exp(-t * 12) + .9 * in3(rg(t, 3.7, 4)), ca: .012 };
  }],
  [26, 30, (t, g) => { // G: a marca
    const i = t < 1 ? 0 : t < 1.5 ? 1 : t < 2 ? 2 : 3, l = t - [0, 1, 1.5, 2][i], e = outE(rg(l, 0, .7));
    const c = [[[0, .02, 4.15 - .6 * e], [0, 0, -1], 0], [[-.55 + .15 * l, .10, .80], [.45, .32, -.85], -.12], [[.35 - .2 * l, -.95, .58], [-.22, .45, -.80], .10], [[0, -.17, 4.2 - .4 * e - .03 * l], [0, 0, -1], 0]][i];
    palavras(t, ['O play é junto.'], 2.5, { y: 1420, tam: 112, passo: .25, fim: 3.80, cores: { 'junto.': VIOLETA } });
    return { s: 'metal', e: .8, u: { uSdf: T.marca, uAsp: T.marcaA, uRo: c[0], uDir: c[1], uRoll: c[2], uMonta: i ? 0 : Math.exp(-l * 7), uLuz: t * 1.7 - 1.4 }, zoom: (i ? .30 : .9) * Math.exp(-l * 11), flash: i ? .08 * Math.exp(-l * 16) : 1.0 * Math.exp(-l * 13), fade: 1 - in3(rg(t, 3.8, 4)), bloom: 1.1, ca: .02 };
  }],
  [30, 34, (t, g) => { // H: volta para a água, agora com os dois cursores
    fonte(128); const w = x.measureText('Tá aí?').width + 110 + x.measureText('Tô.').width, e = (W - w) / 2 - 10, meio = e + x.measureText('Tá aí?').width + 110;
    const a = digita('Tá aí?', t, .25, .1, { y: 900, tam: 128, cor: VIOLETA, esq: e, pisca: t < 3 }); if (t > 1.75) digita('Tô.', t, 2.0, .12, { y: 900, tam: 128, cor: MENTA, esq: meio, pisca: t < 3 });
    escreve('WatchX', W / 2, 1330, { tam: 54, al: 'center', a: .9 * rg(t, 2.7, 3), halo: .3 });
    return { s: 'agua', e: .5, u: { uTxt: T.txt, uAmp: .5 + .4 * Math.exp(-(t % 2) * 2) }, bloom: 1.1, fade: rg(t, 0, .25) };
  }],
];
function mistura(k) { const a = [169, 138, 255], b = [141, 220, 196]; return `rgb(${a.map((v, i) => Math.round(li(v, b[i], k))).join()})`; }

function hud(g, gen, l) { // o mesmo ponto da barra, nos dois lugares
  const y = 1360, p = .46 + (g - 14) * .012, x0 = 90, x1 = W - 190, px = li(x0, x1, p), tc = fmt(3734 + (g - 14)); x.save();
  x.font = '40px FilmeMono'; const a = 'filme.gênero = ', w = x.measureText(a + `"${gen}";`).width; x.fillStyle = 'rgba(8,5,16,.62)'; x.fillRect(x0 - 22, y - 128, w + 44, 74);
  x.fillStyle = BRANCO; x.fillText(a, x0, y - 78); x.fillStyle = '#ffb27a'; const n = cl(Math.ceil(l / .03), 0, gen.length + 2); x.fillText(`"${gen}"`.slice(0, n), x0 + x.measureText(a).width, y - 78); if (n > gen.length + 1) { x.fillStyle = BRANCO; x.fillText(';', x0 + x.measureText(a + `"${gen}"`).width, y - 78); }
  x.shadowColor = 'rgba(0,0,0,.6)'; x.shadowBlur = 14; x.fillStyle = 'rgba(255,255,255,.35)'; x.fillRect(x0, y, x1 - x0, 7); x.fillStyle = BRANCO; x.fillRect(x0, y, px - x0, 7);
  for (const [cor, dy] of [[VIOLETA, -1], [MENTA, 1]]) { x.fillStyle = cor; x.shadowColor = cor; x.shadowBlur = 26; x.fillRect(px - 4, dy < 0 ? y - 32 : y + 4, 9, 34); }
  x.shadowBlur = 0; x.font = '34px FilmeMono'; [['São Paulo', VIOLETA], ['Manaus   ', MENTA]].forEach(([n, cor], i) => { const q = y + 74 + i * 58, w2 = x.measureText(`${n} ${tc}`).width; x.fillStyle = 'rgba(8,5,16,.62)'; x.fillRect(x0 - 22, q - 38, w2 + 44, 58); x.fillStyle = cor; x.fillText(`${n} ${tc}`, x0, q); }); x.restore();
}

function tunel(dst, r, g) {
  const N = 420, z0 = r.t * 5.2 + 1.6 * r.t * r.t * .3, d = []; const seg = fmt(3734 + (g - 14));
  for (let i = 0; i < N; i++) { const a = rnd(i) * 6.2832 + .25 * r.t * (i % 2 ? 1 : -1) * .5, ra = li(.95, 3.1, rnd(i + 900) ** .7); let z = ((rnd(i + 300) * 22 - z0) % 22 + 22) % 22 + .15; const k = cl(r.j * 1.35 - rnd(i + 50) * .35); const q = io(k);
    d.push([Math.cos(a) * ra * (1 - .93 * q), Math.sin(a) * ra * 1.35 * (1 - .93 * q), li(z, 1.7 + rnd(i + 77) * .5, q), li(1.5, .46, q), i % 48, (rnd(i + 41) - .5) * 1.1 * (1 - q), i % 48 < 2 ? 1.5 : i % 5 ? 1.25 : .9, 0]); }
  d.sort((a, b) => b[2] - a[2]); gl.bindFramebuffer(gl.FRAMEBUFFER, dst.f); gl.viewport(0, 0, dst.w, dst.h); gl.clearColor(.012, .008, .026, 1); gl.clear(gl.COLOR_BUFFER_BIT);
  gl.bindVertexArray(T.vao); gl.bindBuffer(gl.ARRAY_BUFFER, bufP); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(d.flat()), gl.DYNAMIC_DRAW); const p = P('pilula'); gl.useProgram(p);
  uni(p, { uAtl: (T.atl[seg] ??= atlas(seg)), uAsp: W / H, uRoll: .12 * r.t }); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, N); gl.disable(gl.BLEND); gl.bindVertexArray(T.vazio);
}

// ---------- um quadro
window.DURACAO = DUR;
window.seek = async t => {
  await window.pronto; t = cl(t, 0, DUR - 1e-4); x.setTransform(1, 0, 0, 1, 0, 0); x.clearRect(0, 0, W, H); x.filter = 'none';
  const [a, , f] = ROTEIRO.find(r => t < r[1] - 1e-6); const r = f(t - a, t), l = r.s in FS && MUNDOS.some(m => m[0] === r.s) ? (t - a) % 1 : t - a;
  gl.bindVertexArray(T.vazio); const c = cena(r.e); // cria o alvo ANTES de vincular o texto: criar textura muda o vínculo e as flags
  gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, T.txt); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, txt); gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
  if (r.s === 'tunel') tunel(c, r, t); else passe(r.s, c, { ...r.u, uT: l, uG: t });
  let src = c.t; [[0, .75, 1.4 / 270], [2, 0, 1.5 / 135], [4, 0, 1.8 / 68]].forEach(([i, corte, d]) => { passe('blur', B[i], { uA: src, uD: [d, 0], uCorte: corte, uOut: [B[i].w, B[i].h] }); passe('blur', B[i + 1], { uA: B[i].t, uD: [0, d * W / H], uCorte: 0, uOut: [B[i].w, B[i].h] }); src = B[i + 1].t; });
  passe('final', null, { uCena: c.t, uTxt: T.txt, uB1: B[1].t, uB2: B[3].t, uB3: B[5].t, uDir: r.dir ?? [0, 0], uZoom: r.zoom ?? 0, uFlash: r.flash ?? 0, uFade: r.fade ?? 1, uCA: r.ca ?? .008, uBloom: r.bloom ?? 1, uTxtBlur: r.txtBlur ?? .35, uSat: r.sat ?? 1, uG: t, uSeedy: Math.round(t * 30) % 64 });
  const er = gl.getError(); if (er) throw new Error('GL ' + er + ' em t=' + t);
};
window.quadro = async t => { await window.seek(t); const b = await new Promise(r => cv.toBlob(r, 'image/jpeg', .97)); const u = new Uint8Array(await b.arrayBuffer()); let s = ''; for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode(...u.subarray(i, i + 32768)); return btoa(s); };

if (!navigator.webdriver) { // prévia no navegador: arraste para os lados para mudar o tempo
  let t = 0; const desenha = () => window.seek(t); addEventListener('pointermove', e => { if (e.buttons) { t = cl(e.clientX / innerWidth) * DUR; desenha(); } }); desenha();
}
