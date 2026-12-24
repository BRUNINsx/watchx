// Motor: WebGL2, texto em Canvas 2D e um "palco" 3D de placas com foco e desfoque de movimento real.
import { VS, FS, ITEM_VS, ITEM_FS } from './shaders.js';
export const W = 1920, H = 1080;
export const cv = document.getElementById('c');
export const gl = cv.getContext('webgl2', { antialias: false, preserveDrawingBuffer: true, alpha: false });
gl.getExtension('EXT_color_buffer_float'); gl.getExtension('OES_texture_float_linear'); const ANI = gl.getExtension('EXT_texture_filter_anisotropic');
export const txt = Object.assign(document.createElement('canvas'), { width: W, height: H }), x = txt.getContext('2d');

// ---------- curvas
export const cl = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), li = (a, b, t) => a + (b - a) * t, rg = (t, a, b) => cl((t - a) / (b - a));
export const outE = t => (t >= 1 ? 1 : 1 - 2 ** (-10 * t)), out3 = t => 1 - (1 - t) ** 3, in3 = t => t * t * t, io = t => t * t * t * (t * (t * 6 - 15) + 10);
export const mola = t => (t <= 0 ? 0 : 1 - Math.exp(-7 * t) * Math.cos(11 * t)); // passa um pouco do ponto e volta
export const l3 = (a, b, t) => a.map((v, i) => li(v, b[i], t));

// ---------- GL
const progs = {};
function prog(vs, fs, nome) {
  const p = gl.createProgram();
  for (const [t, s] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]]) { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw new Error(nome + ': ' + gl.getShaderInfoLog(o)); gl.attachShader(p, o); }
  gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(nome + ': ' + gl.getProgramInfoLog(p)); p.u = {}; return p;
}
const P = n => progs[n] ??= n === 'item' ? prog(ITEM_VS, ITEM_FS, n) : prog(VS, FS[n], n);
export function tex(src, { mip = false, premult = false } = {}) {
  const t = gl.createTexture(); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, t); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, premult);
  if (src) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, src); if (mip) { gl.generateMipmap(gl.TEXTURE_2D); if (ANI) gl.texParameterf(gl.TEXTURE_2D, ANI.TEXTURE_MAX_ANISOTROPY_EXT, 8); }
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, mip ? gl.LINEAR_MIPMAP_LINEAR : gl.LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  for (const w of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, w, gl.CLAMP_TO_EDGE); return t;
}
function alvo(w, h) { const t = tex(null); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, w, h, 0, gl.RGBA, gl.HALF_FLOAT, null); const f = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, f); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0); return { t, f, w, h }; }
function uni(p, u) {
  let n = 0;
  for (const [k, v] of Object.entries(u)) {
    const l = p.u[k] ??= gl.getUniformLocation(p, k) ?? 0; if (!l) continue;
    if (v instanceof WebGLTexture) { gl.activeTexture(gl.TEXTURE0 + n); gl.bindTexture(gl.TEXTURE_2D, v); gl.uniform1i(l, n++); }
    else if (typeof v === 'boolean' || k === 'uTipo') gl.uniform1i(l, v); else if (typeof v === 'number') gl.uniform1f(l, v);
    else if (v.length === 2) gl.uniform2fv(l, v); else if (v.length === 3) gl.uniform3fv(l, v); else if (v.length === 4) gl.uniform4fv(l, v); else if (v.length === 9) gl.uniformMatrix3fv(l, false, v); else gl.uniformMatrix4fv(l, false, v);
  }
}
function passe(nome, dst, u = {}) { const p = P(nome); gl.useProgram(p); gl.bindFramebuffer(gl.FRAMEBUFFER, dst ? dst.f : null); gl.viewport(0, 0, dst ? dst.w : W, dst ? dst.h : H); uni(p, { uRes: dst ? [dst.w, dst.h] : [W, H], ...u }); gl.drawArrays(gl.TRIANGLES, 0, 3); }

// ---------- texturas por nome, carregadas quando a cena pede e soltas quando somem
// 'inicio' = foto do site; 's123' = quadro do filme Sintel; 'b…' = Big Buck Bunny; 't…' = Tears of Steel; 'mini:inicio' = foto pequena para o mural
const cache = new Map(); let relogio = 0;
const abre = async u => { const r = await fetch(u); if (!r.ok) throw new Error('falta ' + u); return createImageBitmap(await r.blob(), { colorSpaceConversion: 'none' }); };
async function carrega(n) {
  if (cache.has(n)) { cache.get(n).uso = relogio; return; }
  let im; if (/^[sbt]\d+$/.test(n)) im = await abre(`assets/filme/${n[0]}${n.slice(1).padStart(4, '0')}.jpg`);
  else if (n.startsWith('mini:')) { const g = await abre(`assets/site/${n.slice(5)}.webp`), w = 640, h = Math.round(w * g.height / g.width); im = new OffscreenCanvas(w, h); const q = im.getContext('2d'); q.imageSmoothingQuality = 'high'; q.drawImage(g, 0, 0, w, h); }
  else im = await abre(`assets/site/${n}.webp`);
  cache.set(n, { t: tex(im, { mip: true }), w: im.width, h: im.height, uso: relogio }); im.close?.();
}
export async function garante(nomes) { relogio++; const l = [...new Set(nomes)]; await Promise.all(l.map(carrega)); for (const [k, v] of cache) if (relogio - v.uso > (/^[sbt]\d/.test(k) ? 2 : 45)) { gl.deleteTexture(v.t); cache.delete(k); } }
const T = n => (n instanceof WebGLTexture ? n : cache.get(n)?.t ?? (() => { throw new Error('textura não carregada: ' + n); })());

// ---------- matrizes (coluna primeiro)
const mul = (a, b) => { const o = new Float32Array(16); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) o[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3]; return o; };
export function mat(pos = [0, 0, 0], [rx, ry, rz] = [0, 0, 0], e = 1) { const [a, b, c, d, f, g] = [Math.cos(rx), Math.sin(rx), Math.cos(ry), Math.sin(ry), Math.cos(rz), Math.sin(rz)];
  return new Float32Array([(c * f) * e, (a * g + b * d * f) * e, (b * g - a * d * f) * e, 0, (-c * g) * e, (a * f - b * d * g) * e, (b * f + a * d * g) * e, 0, d * e, -b * c * e, a * c * e, 0, ...pos, 1]); }
const nz = a => { const l = Math.hypot(...a) || 1; return a.map(v => v / l); }, cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
function camera({ pos, alvo: al, giro = 0, foco = 1.7 }) { const w = nz(al.map((v, i) => v - pos[i])), u = nz(cross(w, [Math.sin(giro), Math.cos(giro), 0])), v = cross(u, w), n = .05, f = 80;
  const V = new Float32Array([u[0], v[0], -w[0], 0, u[1], v[1], -w[1], 0, u[2], v[2], -w[2], 0, -dot(u, pos), -dot(v, pos), dot(w, pos), 1]), Pj = new Float32Array([foco * H / W, 0, 0, 0, 0, foco, 0, 0, 0, 0, (n + f) / (n - f), -1, 0, 0, 2 * n * f / (n - f), 0]); return mul(Pj, V); }

// ---------- o palco: grupos de placas. Cada grupo é desenhado do mais longe para o mais perto; dentro dele vale a ordem escrita.
let vazio, sub, acc, fundo, lut, CENA = {}, B = [], texto;
export function prepara() {
  vazio = gl.createVertexArray(); gl.bindVertexArray(vazio); texto = tex(null); B = [[480, 270], [480, 270], [240, 135], [240, 135], [120, 68], [120, 68]].map(s => alvo(...s)); sub = alvo(W, H); acc = alvo(W, H); fundo = alvo(W, H);
  // tabela inversa da curva de tom do passe final: a cor da foto do site sai igual à do site
  const tom = s => { s = s * (1 + s * .12) / (1 + s * .62); s = Math.min(1, s) ** (1 / 1.75); return s + (s * s * (3 - 2 * s) - s) * .32; }, d = new Float32Array(256 * 4);
  for (let i = 0; i < 256; i++) { let a = 0, b = 1.72; for (let k = 0; k < 30; k++) { const m = (a + b) / 2; if (tom(m) < i / 255) a = m; else b = m; } d.set([a, a, a, 1], i * 4); }
  lut = tex(null); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, 256, 1, 0, gl.RGBA, gl.FLOAT, d);
}
export const texturasDe = pal => pal.grupos.flatMap(g => g.itens.flatMap(i => [i.tex, i.p, i.w, i.filme]).filter(n => typeof n === 'string'));
function desenha(pal, dst) {
  const { cam, piso = -1e3, abre: ab = 0 } = pal, VP = camera(cam), fz = cam.nitido ?? Math.hypot(...cam.alvo.map((v, i) => v - cam.pos[i])), p = P('item'); gl.bindFramebuffer(gl.FRAMEBUFFER, dst.f); gl.viewport(0, 0, dst.w, dst.h); gl.useProgram(p); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
  const gs = pal.grupos.map(g => ({ g, m: mat(g.pos, g.rot, g.e ?? 1), d: Math.hypot(...(g.pos ?? [0, 0, 0]).map((v, i) => v - cam.pos[i])) - (g.frente ?? 0) })).sort((a, b) => b.d - a.d);
  for (const ref of piso > -999 ? [true, false] : [false]) for (const { g, m } of gs) for (const i of g.itens) {
    const a = (i.a ?? 1) * (g.a ?? 1); if (a <= .003 || (ref && i.semRef)) continue; const F = i.filme ? cache.get(i.filme) : null, ti = { cor: 1, brilho: 2, texto: 3, luzfilme: 4 }[i.tipo] ?? 0, r = i.fr ?? [0, 0, 1, 1];
    uni(p, { uLut: lut, uTex: i.tex ? T(i.tex) : lut, uP: i.p ? T(i.p) : lut, uW: i.w ? T(i.w) : lut, uFilme: F ? F.t : lut, uVP: VP, uM: i.pos || i.rot ? mul(m, mat(i.pos, i.rot, i.e ?? 1)) : m, uTam: i.tam, uUV: i.uv ?? [0, 0, 1, 1], uFR: r, uCor: i.cor ?? [1, 1, 1], uTipo: ti, uRef: ref, uTemF: !!F && ti === 0, uMat: !!i.p,
      uFK: F ? (F.w / F.h) / (i.fa ?? 16 / 9) : 1, uRaio: i.raio ?? .05, uA: a, uLuz: (i.luz ?? 1) * (g.luz ?? 1), uFoco: fz, uAbre: ab, uBrilho: i.brilho ?? 0, uFExp: 1, uBorda: i.borda ?? 0, uPiso: piso });
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }
  gl.disable(gl.BLEND);
}
// média de N instantes dentro do obturador = desfoque de movimento de verdade
function palco(r, t, g, dst) {
  passe('fundo', fundo, { uT: t, uG: g, uPos: r.palco(t).cam.pos, uC1: r.c1 ?? [.10, .055, .24], uC2: r.c2 ?? [.11, .05, .06], uForca: r.forca ?? 1 }); const N = r.n ?? 1, ob = .6 / 30;
  for (let k = 0; k < N; k++) {
    const d = N === 1 ? dst : sub; gl.bindFramebuffer(gl.READ_FRAMEBUFFER, fundo.f); gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, d.f); gl.blitFramebuffer(0, 0, W, H, 0, 0, W, H, gl.COLOR_BUFFER_BIT, gl.NEAREST);
    desenha(r.palco(t + (N === 1 ? 0 : ((k + .5) / N - .5) * ob)), d); if (N === 1) return;
    gl.enable(gl.BLEND); gl.blendColor(0, 0, 0, 1 / N); gl.blendFunc(gl.CONSTANT_ALPHA, k ? gl.ONE : gl.ZERO); passe('copia', dst, { uA: sub.t }); gl.disable(gl.BLEND);
  }
}
FS.copia = `#version 300 es
precision highp float; out vec4 O; uniform sampler2D uA; void main(){ O=vec4(texelFetch(uA,ivec2(gl_FragCoord.xy),0).rgb,1.); }`;

export function pinta(r, l, t) { // r = cena resolvida, l = tempo local, t = tempo global
  gl.bindVertexArray(vazio); const e = r.palco ? 1 : r.e ?? .75, c = CENA[e] ??= alvo(Math.round(W * e), Math.round(H * e));
  gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, texto); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, txt); gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
  if (r.palco) palco(r, l, t, c); else if (r.s === 'nada') { gl.bindFramebuffer(gl.FRAMEBUFFER, c.f); gl.clearColor(0, 0, 0, 1); gl.clear(gl.COLOR_BUFFER_BIT); } else passe(r.s, c, { ...Object.fromEntries(Object.entries(r.u ?? {}).map(([k, v]) => [k, typeof v === 'string' ? T(v) : v])), uT: r.lt ?? l, uG: t });
  let src = c.t; [[0, r.corte ?? .75, 1.4 / 480], [2, 0, 1.5 / 240], [4, 0, 1.8 / 120]].forEach(([i, corte, d]) => { passe('blur', B[i], { uA: src, uD: [d, 0], uCorte: corte, uOut: [B[i].w, B[i].h] }); passe('blur', B[i + 1], { uA: B[i].t, uD: [0, d * W / H], uCorte: 0, uOut: [B[i].w, B[i].h] }); src = B[i + 1].t; });
  passe('final', null, { uCena: c.t, uTxt: texto, uB1: B[1].t, uB2: B[3].t, uB3: B[5].t, uDir: r.dir ?? [0, 0], uZoom: r.zoom ?? 0, uFlash: r.flash ?? 0, uFade: r.fade ?? 1, uCA: r.ca ?? .006, uBloom: r.bloom ?? 1, uTxtBlur: r.txtBlur ?? .3, uSat: r.sat ?? 1, uG: t, uSeedy: Math.round(t * 30) % 64 });
  const er = gl.getError(); if (er) throw new Error('GL ' + er + ' em t=' + t);
}
export { abre };
