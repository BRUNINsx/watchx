// Combate, habilidades, bots e efeitos. A interface fica em ui.js.
const $ = id => document.getElementById(id), clamp = (x, a, b) => Math.max(a, Math.min(b, x)), rand = (a, b) => a + Math.random() * (b - a), pick = a => a[Math.floor(Math.random() * a.length)];
const dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z), angDiff = (a, b) => { let d = (a - b) % TAU; if (d > Math.PI) d -= TAU; if (d < -Math.PI) d += TAU; return d; };

// ---------- progresso ----------
const KEY = 'mil-laminas-v1';
const S = { w: { punho: { c: 1, k: 0 } }, eq: 'punho', coins: 0, kills: 0, score: 0, spins: 0, luck: 0, dk: 0, auto: false, del: [], low: false, cam: true, snd: true, best: 0, mus: true, vib: true, left: false, bs: 1, dif: 1, tut: 0, ms: [], done: 0, look: { skin: 0, cloth: 0, trim: 0, pants: 0, hat: 0, scarf: 1 }, rec: { onda: 0, duelo: 0 }, ori: 'auto' };
const LOOK = {
  skin: ['#e7b98f', '#f3d0ae', '#c98d62', '#a8714a', '#8d5a3c', '#5e3c2a'], cloth: ['#f4ead6', '#c3272b', '#2f6f7a', '#3a4a7a', '#6a4a8a', '#3f6a3a', '#d98a2c', '#2a2630'],
  trim: ['#c3272b', '#f2b632', '#2f8fa8', '#f4ead6', '#7ab050', '#d070a0', '#2a2630'], pants: ['#2c3a4e', '#2a2630', '#5a3a2c', '#f0e6d0', '#5a2030', '#3a5a4a'],
};
const HATS = ['Samurai', 'Palha', 'Kabuto', 'Cavaleiro', 'Raposa', 'Ninja'];
const myLook = () => ({ skin: LOOK.skin[S.look.skin], cloth: LOOK.cloth[S.look.cloth], trim: LOOK.trim[S.look.trim], pants: LOOK.pants[S.look.pants], hat: S.look.hat, scarf: S.look.scarf });
// missões: descrição, metas possíveis e moedas por meta
const MISS = { kill: ['Derrote # inimigos', [3, 5, 10], [40, 60, 110]], fin: ['Finalize # com habilidade', [2, 4], [50, 90]], parry: ['Acerte # parries', [2, 5], [50, 110]], spin: ['Gire # vezes', [15, 40], [30, 70]], combo: ['Complete # combos de 4', [3, 8], [30, 70]], streak: ['Faça sequência de #', [3, 5], [60, 120]], dash: ['Desvie de # golpes com dash', [2, 5], [50, 110]] };
const missPay = m => MISS[m.k][2][MISS[m.k][1].indexOf(m.n)];
function fillMiss() { while (S.ms.length < 3) { const k = pick(Object.keys(MISS).filter(q => !S.ms.some(m => m.k === q))); S.ms.push({ k, n: pick(MISS[k][1]), v: 0 }); } }
function ev(k, val) { for (const m of S.ms) if (m.k === k && m.v < m.n) { m.v = val === undefined ? m.v + 1 : Math.max(m.v, Math.min(val, m.n)); if (m.v >= m.n) { note('Missão completa: resgate em Missões'); snd('get'); } save(); } tut(k); }
function loadSave(o) { // aceita só o formato esperado, porque o código de progresso pode ser colado pelo jogador
  if (!o || typeof o !== 'object') return false;
  for (const k of ['coins', 'kills', 'score', 'spins', 'luck', 'dk', 'best', 'done']) if (Number.isFinite(o[k])) S[k] = Math.max(0, o[k]);
  S.bs = [.85, 1, 1.18].includes(o.bs) ? o.bs : 1; S.dif = [0, 1, 2].includes(o.dif) ? o.dif : 1; S.tut = Number.isInteger(o.tut) ? clamp(o.tut, 0, 99) : S.kills > 2 ? 99 : 0;
  S.ms = Array.isArray(o.ms) ? o.ms.filter(m => m && MISS[m.k] && Number.isInteger(m.n) && MISS[m.k][1].includes(m.n) && Number.isFinite(m.v)).slice(0, 3).map(m => ({ k: m.k, n: m.n, v: Math.max(0, m.v) })) : [];
  for (const k of ['auto', 'low', 'cam', 'snd', 'mus', 'vib', 'left']) if (typeof o[k] === 'boolean') S[k] = o[k];
  if (Array.isArray(o.del)) S.del = o.del.filter(x => Number.isInteger(x) && x >= 0 && x < 5);
  const lk = o.look || {}, ix = (v, n) => Number.isInteger(v) && v >= 0 && v < n ? v : 0;
  S.look = { skin: ix(lk.skin, 6), cloth: ix(lk.cloth, 8), trim: ix(lk.trim, 7), pants: ix(lk.pants, 6), hat: ix(lk.hat, 6), scarf: lk.scarf === 0 ? 0 : 1 };
  S.rec = { onda: ix(o.rec && o.rec.onda, 1e6), duelo: ix(o.rec && o.rec.duelo, 1e6) }; S.ori = ['auto', 'land', 'port'].includes(o.ori) ? o.ori : 'auto';
  S.w = { punho: { c: 1, k: 0 } };
  for (const w of WPN) { const v = o.w && o.w[w.id]; if (v) S.w[w.id] = { c: Math.max(0, v.c | 0), k: Math.max(0, v.k | 0), f: !!v.f, s: !!v.s && v.k >= 100 }; }
  S.w.punho.c = 1; S.eq = BY_ID[o.eq] && S.w[o.eq] && S.w[o.eq].c > 0 ? o.eq : 'punho';
  return true;
}
try { loadSave(JSON.parse(localStorage.getItem(KEY))); } catch (e) {}
fillMiss();
let dirty = false, wiping = false;
const save = () => { dirty = true; };
const flush = () => { if (dirty && !wiping) { dirty = false; try { localStorage.setItem(KEY, JSON.stringify(S)); } catch (e) {} } };
setInterval(flush, 1500); addEventListener('pagehide', flush); document.addEventListener('visibilitychange', flush);
const luckNow = () => S.luck > Date.now() ? 2 : 1;

// ---------- cena ----------
const renderer = new THREE.WebGLRenderer({ canvas: $('c'), antialias: devicePixelRatio < 2, powerPreference: 'high-performance' });
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(60, 1, .5, 900), world = makeWorld(scene);
let quality = 1, tier = 2;
function setTier(t) { tier = S.low ? 0 : t; OUTM.visible = tier > 0; world.sun.castShadow = tier > 1; }
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFShadowMap;
function resize() { const w = innerWidth, h = innerHeight; renderer.setPixelRatio(Math.min(devicePixelRatio, S.low ? 1 : 1.6) * quality); renderer.setSize(w, h, false); camera.aspect = w / h; camera.updateProjectionMatrix(); }
addEventListener('resize', resize); resize(); setTier(2);
const buzz = p => { if (S.vib && window.App) window.App.vibrate([].concat(p).filter((q, i) => i % 2 === 0).reduce((q, w) => q + w, 0)); else if (S.vib && navigator.vibrate) try { navigator.vibrate(p); } catch (e) {} };

// ---------- som sintetizado ----------
let AC; const audio = () => { if (!AC) try { AC = new (window.AudioContext || window.webkitAudioContext)(); } catch (e) {} if (AC && AC.state === 'suspended') AC.resume().catch(() => {}); };
addEventListener('pointerdown', audio);
// música: tambor taiko e cordas em escala japonesa, compostas na hora
let mT = 0, mI = 0, mP = 5; const SCALE = [146.8, 164.8, 174.6, 220, 233.1, 293.7, 329.6, 349.2, 440, 466.2, 587.3];
setInterval(() => {
  if (!AC || AC.state !== 'running' || !S.mus || document.hidden) { mT = 0; return; }
  if (!mT || mT < AC.currentTime - 1) mT = AC.currentTime + .1;
  const nt = (type, f, f2, t, d, v) => { const o = AC.createOscillator(), g = AC.createGain(); o.type = type; o.frequency.setValueAtTime(f, t); o.frequency.exponentialRampToValueAtTime(f2, t + d); g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(.0006, t + d); o.connect(g); g.connect(AC.destination); o.start(t); o.stop(t + d); };
  while (mT < AC.currentTime + .5) {
    const war = !isSafe(P.z), b = mI % 16, st = war ? .16 : .24;
    if (war ? [0, 3, 6, 8, 11, 14].includes(b) : b === 0 || b === 10) nt('sine', b % 8 ? 105 : 82, 42, mT, .32, b % 8 ? .13 : .2);
    if (war && [4, 12].includes(b)) nt('triangle', 340, 180, mT, .06, .05);
    if (b % 2 === 0 && Math.random() < (war ? .55 : .5)) { mP = clamp(mP + pick([-2, -1, -1, 1, 1, 2]), 0, 10); nt('triangle', SCALE[mP], SCALE[mP] * .998, mT, 1.1, .045); nt('sine', SCALE[mP] * 2, SCALE[mP] * 2, mT, .4, .014); }
    if (b === 0) nt('sine', SCALE[mI % 32 ? 0 : 3] / 2, SCALE[mI % 32 ? 0 : 3] / 2, mT, st * 15, .05);
    mT += st; mI++;
  }
}, 180);
function snd(k, vol = 1) {
  if (!AC || !S.snd || AC.state !== 'running') return;
  const t = AC.currentTime, g = AC.createGain(); g.connect(AC.destination);
  const tone = (type, f1, f2, d, v, at = 0) => { const o = AC.createOscillator(), q = AC.createGain(); o.type = type; o.frequency.setValueAtTime(f1, t + at); o.frequency.exponentialRampToValueAtTime(f2, t + at + d); q.gain.setValueAtTime(v * vol, t + at); q.gain.exponentialRampToValueAtTime(.001, t + at + d); o.connect(q); q.connect(g); o.start(t + at); o.stop(t + at + d); };
  const noise = (f, d, v) => { const n = AC.createBufferSource(), b = AC.createBuffer(1, AC.sampleRate * d, AC.sampleRate), a = b.getChannelData(0); for (let i = 0; i < a.length; i++) a[i] = (Math.random() * 2 - 1) * (1 - i / a.length) ** 2; n.buffer = b; const l = AC.createBiquadFilter(); l.type = 'bandpass'; l.frequency.value = f; const q = AC.createGain(); q.gain.value = v * vol; n.connect(l); l.connect(q); q.connect(g); n.start(); };
  if (k === 'hit') { tone('square', 190, 60, .1, .1); noise(900, .1, .4); } if (k === 'big') { tone('sine', 130, 38, .35, .4); noise(400, .3, .6); }
  if (k === 'swing') noise(1900, .12, .13); if (k === 'block') { tone('triangle', 620, 420, .09, .16); noise(2600, .06, .2); }
  if (k === 'parry') { tone('triangle', 1250, 1900, .3, .22); tone('sine', 2500, 2400, .4, .1); } if (k === 'dash') noise(700, .2, .22);
  if (k === 'spin') tone('triangle', 520, 700, .06, .1); if (k === 'get') { tone('triangle', 660, 660, .1, .1); tone('triangle', 880, 880, .16, .1, .08); }
  if (k === 'rare') [523, 659, 784, 1047, 1319].forEach((f, i) => tone('triangle', f, f, .35, .15, i * .09)); if (k === 'ko') { tone('sawtooth', 320, 60, .4, .12); noise(500, .3, .4); }
}

// ---------- efeitos ----------
const PN = 260, dummyO = new THREE.Object3D(), pCol = new THREE.Color();
const parts = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial(), PN); parts.frustumCulled = false; scene.add(parts);
const pd = Array.from({ length: PN }, () => ({ t: 0, x: 0, y: -99, z: 0, vx: 0, vy: 0, vz: 0, s: 0, l: 1, g: 0 })); let pi = 0;
for (let i = 0; i < PN; i++) { dummyO.position.y = -99; dummyO.updateMatrix(); parts.setMatrixAt(i, dummyO.matrix); parts.setColorAt(i, pCol); }
function burst(x, y, z, color, n = 10, sp = 14, size = .5, life = .5, g = 26) {
  if (S.low) n = Math.ceil(n / 2.5);
  for (let i = 0; i < n; i++) { const p = pd[pi], a = rand(0, TAU), e = rand(-.2, 1); p.t = p.l = rand(.6, 1) * life; p.x = x; p.y = y; p.z = z; p.vx = Math.cos(a) * sp * rand(.3, 1); p.vz = Math.sin(a) * sp * rand(.3, 1); p.vy = e * sp; p.s = size * rand(.5, 1.2); p.g = g; parts.setColorAt(pi, pCol.set(color)); pi = (pi + 1) % PN; }
  parts.instanceColor.needsUpdate = true;
}
const fx = [];
const basic = (color, o = .8) => new THREE.MeshBasicMaterial({ color, transparent: true, opacity: o, side: THREE.DoubleSide, depthWrite: false });
const G = { disc: new THREE.CircleGeometry(1, 28), ring: new THREE.RingGeometry(.86, 1, 32), ball: new THREE.IcosahedronGeometry(1, 1), beam: new THREE.CylinderGeometry(1, 1, 1, 10, 1, true), arc: new THREE.RingGeometry(.55, 1, 20, 1, -.95, 1.9), cres: new THREE.RingGeometry(.6, 1, 16, 1, -1.1, 2.2), rock: new THREE.DodecahedronGeometry(1, 0), log: new THREE.CylinderGeometry(1, 1, 4, 10), cone: new THREE.ConeGeometry(1, 2.4, 6) };
// brilho do corte: some na cauda e na borda de dentro
const arcTex = (() => { const c = document.createElement('canvas'), n = c.width = c.height = 128, x = c.getContext('2d'), d = x.createImageData(n, n); for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) { const u = i / n * 2 - 1, v = 1 - j / n * 2, r = Math.hypot(u, v), a = Math.atan2(v, u), k = clamp((r - .5) / .42, 0, 1) ** 1.6 * clamp((.97 - r) * 30, 0, 1) * clamp((a + 1) / 1.5, 0, 1), q = (j * n + i) * 4; d.data[q] = d.data[q + 1] = d.data[q + 2] = k * 255; d.data[q + 3] = 255; } x.putImageData(d, 0, 0); return new THREE.CanvasTexture(c); })();
G.star = (() => { const s = new THREE.Shape(); for (let i = 0; i < 16; i++) { const a = i / 16 * TAU, r = i % 2 ? .3 : i % 4 ? .7 : 1; s[i ? 'lineTo' : 'moveTo'](Math.cos(a) * r, Math.sin(a) * r); } return new THREE.ShapeGeometry(s); })();
function addObj(m, life, upd) { scene.add(m); upd(m, 0); fx.push({ m, t: 0, life, upd, keep: 1 }); return m; }
const ghost = (f, color, o) => { const g = f.rig.root.clone(), m = basic(color, o); g.visible = true; g.traverse(q => { if (q.isMesh) { if (q.userData.out) q.visible = false; else { q.material = m; q.castShadow = false; } } }); return g; };
function addFx(geo, color, life, upd, o) { const m = new THREE.Mesh(geo, basic(color, o)); scene.add(m); const f = { m, t: 0, life, upd, o: m.material.opacity }; upd(m, 0, f); fx.push(f); return m; }
const ringFx = (x, z, r, color, life = .4, y = .2) => addFx(G.ring, color, life, (m, k, f) => { m.rotation.x = -H; m.position.set(x, y, z); m.scale.setScalar(.2 + r * Math.sqrt(k)); m.material.opacity = .9 * (1 - k); });
const warnFx = (x, z, r, life, color = '#e02020') => { addFx(G.disc, color, life, (m, k) => { m.rotation.x = -H; m.position.set(x, .16, z); m.scale.setScalar(r * k + .01); }, .3); addFx(G.ring, color, life, m => { m.rotation.x = -H; m.position.set(x, .18, z); m.scale.setScalar(r); }, .9); };
const slashFx = (f, r, color, ang = 1.9, roll = 0) => { const yaw = f.yaw, x = f.x, y = f.y + 3, z = f.z; addFx(G.arc, color, .2, (m, k) => { m.rotation.set(0, 0, 0); m.rotation.order = 'YXZ'; m.rotation.y = yaw - H; m.rotation.x = -H + roll; m.position.set(x, y, z); m.scale.setScalar(r * (.8 + k * .3)); m.material.opacity = 1 - k * k; if (!m.material.alphaMap) m.material.alphaMap = arcTex; }); };
const pillarFx = (x, z, r, h, color, life = .45) => addFx(G.beam, color, life, (m, k) => { m.position.set(x, h / 2, z); m.scale.set(r * (1 - k * .6), h, r * (1 - k * .6)); m.material.opacity = .7 * (1 - k); });
let shake = 0, stopT = 0, slowT = 0, cheer = 0, kick = 0;

// ---------- lutadores ----------
let mode = 'menu', M = { go: 0, kills: 0, dmg: 0, parry: 0, streak: 0 };
let now = 0; const F = [], timers = [], projs = [], zones = [];
const after = (d, fn) => timers.push({ t: now + d, fn });
const NAMES = ['Hana', 'Kenji', 'Rurik', 'Aiko', 'Bento', 'Isolda', 'Takeo', 'Mira', 'Osric', 'Yumi', 'Dario', 'Sora', 'Elric', 'Nami', 'Gael', 'Ren', 'Tomé', 'Freya', 'Haru', 'Caio'];
const SKINS = ['#e7b98f', '#c98d62', '#8d5a3c', '#f3d0ae', '#6b4630'], CLOTH = ['#2f6f7a', '#6a4a8a', '#3f6a3a', '#a5612a', '#48506a', '#7a2f4a', '#8a7a3a'];
class Fighter {
  constructor(kind) {
    this.kind = kind; this.isP = kind === 'p'; this.dummy = kind === 'd';
    this.look = this.isP ? myLook() : this.dummy ? { skin: '#d9b878', cloth: '#c9a05a', trim: '#8a5a30', pants: '#a07a44', hat: 1 } : { skin: pick(SKINS), cloth: pick(CLOTH), trim: pick(['#e0b040', '#f4ead6', '#c3272b']), pants: pick(['#2a2a34', '#4a3b30', '#38424a']), hat: Math.floor(rand(0, 4)) };
    this.rig = makeRig(this.look); scene.add(this.rig.root, this.rig.shadow);
    this.barM = addShield(this.rig.root); F.push(this);
    this.x = this.z = this.y = 0; this.yaw = 0; this.name = this.isP ? 'Você' : this.dummy ? 'Boneco' : pick(NAMES); this.walk = 0; this.reset(); this.cd = {};
  }
  reset() {
    Object.assign(this, { hp: this.max || 100, bar: 40, vx: 0, vz: 0, vy: 0, y: 0, stun: 0, root: 0, down: 0, slow: 0, slowF: 1, dot: 0, dotT: 0, dotBy: null, inv: 0, prot: 0, block: false, blockT: -9, noParry: 0, combo: 0, comboT: 0, act: 0, atkT: 0, cast: null, counter: 0, dashT: 0, dashD: null, hitNo: null, cc: [], ccImm: 0, blind: 0, invis: 0, buffs: [], wall: 0, rebirth: 0, dead: false, lastHurt: -9, anim: null, moving: 0, hist: [], air: 0, leap: null, lastAct: -9, dashHits: null });
  }
  setLook(l) { this.look = l; scene.remove(this.rig.root, this.rig.shadow); this.rig.root.traverse(q => { if (q.isMesh && !q.parent.isMesh && !(q.parent && [this.rig.aR.wrist, this.rig.aL.wrist].includes(q.parent))) q.geometry.dispose(); }); this.rig = makeRig(l); scene.add(this.rig.root, this.rig.shadow); this.barM = addShield(this.rig.root); equipRig(this.rig, this.w, this.skin); }
  equip(w, skin) { this.w = w; this.skin = skin; equipRig(this.rig, w, skin); this.cd = { 0: Math.max(this.cd[0] || 0, now + 1), 1: Math.max(this.cd[1] || 0, now + 1), dash: this.cd.dash || 0 }; this.cdMax = { 0: 8, 1: 15, dash: 2 }; }
  get col() { return this.skin ? this.w.skin.c2 : this.w === FIST ? '#ffffff' : lum(this.w.c1) > .3 ? this.w.c1 : this.w.c2; }
  busy() { return this.dead || this.stun > now || this.down > now; }
  free() { return !this.busy() && !this.cast && this.act < now && this.counter < now && this.dashT < now; }
  buff(k) { let v = 0; for (const b of this.buffs) if (b.t > now && b[k]) v = Math.max(v, b[k]); return v; }
}
const lum = c => { const q = new THREE.Color(c); return q.r * .3 + q.g * .6 + q.b * .1; };
function addShield(root) { const m = new THREE.Mesh(new THREE.CylinderGeometry(2.3, 2.3, 4.4, 14, 1, true, -.95, 1.9), basic('#7fd0f0', .35)); m.position.y = 2.6; m.visible = false; m.userData.out = 1; root.add(m); return m; }
const canHit = (a, t) => t !== a && !t.dead && (t.dummy || (!isSafe(t.z) && !isSafe(a.z))) && !(a.dummy);
const foes = a => F.filter(t => canHit(a, t));
function nearest(a, max = 45, front = 0) { let b = null, bd = max; for (const t of foes(a)) { if (t.invis > now) continue; let d = dist(a, t); if (d > max) continue; if (front) d += Math.abs(angDiff(Math.atan2(t.x - a.x, t.z - a.z), a.yaw)) * front; if (d < bd) { bd = d; b = t; } } return b; }

// Controle (atordoar, prender, lançar): 3 s somados em 6 s dão 2 s de imunidade e um empurrão.
function control(t, sec, from) {
  if (t.ccImm > now) return false; if (t.boss) sec *= .5;
  t.cc = t.cc.filter(c => c.t > now - 6); t.cc.push({ t: now, s: sec });
  if (t.cc.reduce((a, c) => a + c.s, 0) > 3) { t.cc = []; t.ccImm = now + 2; t.stun = t.root = t.down = 0; t.cast = null; t.anim = null; ringFx(t.x, t.z, 9, '#fff6d8'); for (const o of F) if (o !== t && !o.dummy && !o.dead && dist(o, t) < 11) push(o, t.x, t.z, 34); float(t, 'Imune!', '#fff'); return false; }
  return true;
}
const push = (t, x, z, v) => { const a = Math.atan2(t.x - x, t.z - z); t.vx += Math.sin(a) * v; t.vz += Math.cos(a) * v; };
const stunF = (t, s, from) => { if (t.buff('def') < .7 && control(t, s, from)) { t.stun = Math.max(t.stun, now + s); t.cast = null; t.counter = 0; t.block = false; t.dashT = Math.min(t.dashT, now); return true; } return false; };

/* o: dmg, melee, proj, area, gb, st, root, up, kb, sl, dot, down, blind, heal, skill */
function hit(a, t, o) {
  if (!canHit(a, t)) return false; if (t.inv > now && t.isP && t.dodge !== t.cd.dash) { t.dodge = t.cd.dash; float(t, 'Desviou!', '#b8f0ff'); ev('dash'); } if (t.prot > now || t.inv > now) return false;
  const front = Math.abs(angDiff(Math.atan2(a.x - t.x, a.z - t.z), t.yaw)) < 1.35, src = o.src || a;
  if (t.counter > now && !o.gb && !o.area) {
    if (o.proj) { float(t, 'Anulado', '#ffd98a'); snd('block'); return true; }
    if (dist(a, t) <= 10) { t.counter = 0; t.cdMax[1] = 15; t.cd[1] = now + 15; t.yaw = Math.atan2(a.x - t.x, a.z - t.z); play(t, 'hook', .4, .1); float(t, 'Contra-golpe!', '#ffd98a'); snd('parry'); hit(t, a, { dmg: 15 + o.dmg * .5, raw: true, kb: 26, st: .7, skill: true, gb: true }); return true; }
  }
  if (t.block && !o.gb && (front || t.wall > now)) {
    if (now - t.blockT < .2 && !o.area && t.noParry < now) { t.parried = true; if (t.isP) { M.parry++; ev('parry'); buzz([15, 30, 25]); kick = 1; } addFx(G.star, '#fff3b0', .22, (m, k) => { m.position.set((a.x + t.x) / 2, 3.6, (a.z + t.z) / 2); m.lookAt(camera.position); m.scale.setScalar(2 + k * 5); m.material.opacity = 1 - k; }); float(t, 'Parry!', '#fff3b0'); snd('parry'); burst((a.x + t.x) / 2, 3.5, (a.z + t.z) / 2, '#fff3b0', 14, 18, .4); if (!o.proj) { stunF(a, 1); push(a, t.x, t.z, 12); } if (t.isP || a.isP) { stopT = .05; shake = .35; } return true; }
    t.bar -= o.dmg; t.lastHurt = now; snd('block', t.isP || a.isP ? 1 : .3); burst(t.x + Math.sin(t.yaw) * 1.6, 3.2, t.z + Math.cos(t.yaw) * 1.6, '#9fe0ff', 5, 9, .3, .3);
    if (t.bar <= 0) { t.bar = 0; t.block = false; t.barBroken = now + 1.5; stunF(t, 1.5); float(t, 'Defesa quebrada!', '#ff7a5c'); burst(t.x, 3, t.z, '#7fd0f0', 20, 18, .6); snd('big'); }
    return true;
  }
  if (t.wall > now && o.proj) { snd('block'); return true; }
  let d = o.raw ? o.dmg : o.dmg * RAR[a.w.rar].mult * (a.buff('atk') || 1) * (a.buff('rage') ? 1 + .3 * clamp(a.rageAcc / 40, 0, 1) : 1);
  if (o.low && t.hp < 40) d *= 1.3; if (a.pw && t.isP) d *= a.pw;
  d *= 1 - t.buff('def');
  if (t.buff('rage')) t.rageAcc += d;
  if (a.isP) M.dmg += d; t.hp -= d; t.lastHurt = now; a.lastAct = now; if (t.isP || a.isP) float(t, String(Math.round(d)), t.isP ? '#ff8a70' : o.skill ? '#ffd23c' : '#fff', o.skill);
  const vol = a.isP || t.isP ? 1 : .22; snd(d > 12 ? 'big' : 'hit', vol);
  burst(t.x, t.y + 3, t.z, a.col, d > 12 ? 14 : 6, 15, .45, .4);
  if (tier || a.isP || t.isP) { const rz = rand(0, 3); addFx(G.star, d > 12 ? '#ffe9a0' : '#ffffff', .13, (m, k) => { m.position.set(t.x, t.y + 3.2, t.z); m.lookAt(camera.position); m.translateZ(1.6); m.rotateZ(rz); m.scale.setScalar((d > 12 ? 3.4 : 1.9) * (.6 + k)); m.material.opacity = 1 - k * k; }); }
  if (t.isP) buzz(d > 12 ? 40 : 18); else if (a.isP) buzz(d > 12 ? 22 : 8);
  if (a.isP || t.isP) { stopT = Math.max(stopT, .05); shake = Math.max(shake, d > 12 ? .55 : .2); }
  if (o.heal) a.hp = Math.min(a.max || 100, a.hp + o.heal);
  if (o.kb) push(t, o.kb < 0 ? a.x : src.x, o.kb < 0 ? a.z : src.z, t.dummy ? 0 : o.kb);
  if (o.dot && !t.dummy) { t.dot = now + 3; t.dotT = now + .5; t.dotBy = a; t.dotCol = a.col; }
  if (o.sl) { t.slowF = o.sl > 1 ? .5 : .55; t.slow = now + (o.sl > 1 ? o.sl : 1.2); }
  if (o.blind && !t.dummy) t.blind = now + 1;
  if (t.hp <= 0) { kill(a, t, o); return true; }
  if (t.anim === null || t.stun > now) play(t, 'hurt', .25);
  if (o.up && t.buff('def') < .7 && control(t, .8, a)) { t.vy = 32; t.y = Math.max(t.y, .1); t.stun = Math.max(t.stun, now + .8); t.cast = null; t.block = false; t.counter = 0; }
  else if (o.down && t.buff('def') < .7 && control(t, .9, a)) { t.down = now + .9; t.stun = 0; t.cast = null; t.block = false; t.counter = 0; t.anim = null; after(.9, () => { if (!t.dead) t.prot = Math.max(t.prot, now + .4); }); }
  else if (o.st) stunF(t, o.st, a);
  if (o.root && t.ccImm < now && t.root < now && control(t, o.root, a)) { t.root = now + o.root; ringFx(t.x, t.z, 3, a.col, o.root, .3); }
  if (t.y > .5 && o.melee) { t.vy = Math.max(t.vy, 9); }
  return true;
}
function kill(a, t, o) {
  if (t.dummy) { t.hp = 100; float(t, 'Treino: 100', '#d9b878'); return; }
  if (t.rebirth > now) { t.rebirth = 0; t.hp = 25; t.prot = now + 1; t.dot = 0; pillarFx(t.x, t.z, 4, 24, '#ff9a3c', .8); ringFx(t.x, t.z, 12, '#ffcf5c'); snd('rare'); float(t, 'Renasceu!', '#ffcf5c'); return; }
  t.dead = true; t.cast = null; t.block = false; t.hp = 0; t.deadT = now; t.counter = 0; t.dot = 0; cheer = 1;
  const ang = Math.atan2(t.x - a.x, t.z - a.z); t.vx = Math.sin(ang) * 22; t.vz = Math.cos(ang) * 22; t.vy = 18; t.y = Math.max(.1, t.y); snd('ko', a.isP || t.isP ? 1 : .2); burst(t.x, 3, t.z, a.col, 22, 20, .6, .8);
  if (o.skill) finisher(a, t);
  onKill(a, t);
  onDown(t);
}
function respawn(t) {
  t.reset(); t.sink = t.fade = t.spin = t.stand = t.gone = 0; untint(t); t.prot = now + 3; t.rig.root.visible = true; t.rig.root.scale.setScalar(1);
  if (t.isP) { t.x = rand(-6, 6); t.z = 72; t.yaw = Math.PI; cam.yaw = Math.PI; }
  else { t.off = false; t.rig.root.scale.setScalar(t.size || 1); const a = rand(0, TAU), r = rand(20, 50); t.x = Math.sin(a) * r; t.z = Math.cos(a) * r - 5; t.name = pick(NAMES); t.cd = {}; botWeapon(t); }
}

// ---------- ações ----------
function play(f, name, d, hitAt) { f.anim = { name, t: now, d, h: hitAt === undefined ? d * .35 : hitAt }; }
const reach = f => (f.boss ? 3 : 0) + ({ haste: 10.5, corrente: 10, pesada: 9, espada: 8.8, exotica: 8.5, dupla: 7.8, curta: 7.4, punhos: 7.2 })[f.w.fam];
function face(f, t) { if (t) f.yaw = Math.atan2(t.x - f.x, t.z - f.z); }
function cone(f, r, ang, o) { let n = 0; for (const t of foes(f)) { const d = dist(f, t); if (d < r + 1 && Math.abs(t.y - f.y) < 9 && (d < 2.5 || Math.abs(angDiff(Math.atan2(t.x - f.x, t.z - f.z), f.yaw)) < ang / 2 + .2)) if (hit(f, t, { ...o, melee: true })) n++; } return n; }
function circle(f, x, z, r, o) { let n = 0; for (const t of foes(f)) if (Math.hypot(t.x - x, t.z - z) < r + 1 && t.y < 14) if (hit(f, t, { ...o, area: true, src: { x, z } })) n++; return n; }
function attack(f) {
  if (!f.free() || f.block) return;
  if (now - f.comboT > 1.1) f.combo = 0;
  const i = f.combo, h = f.buff('haste') ? .72 : 1, mv = (f.skin ? COMBO2 : COMBO)[f.w.fam][i], t = f.lock();
  if (t && dist(f, t) < 16) { face(f, t); if (dist(f, t) > 4) { const v = Math.min(26, dist(f, t) * 3); f.vx += Math.sin(f.yaw) * v; f.vz += Math.cos(f.yaw) * v; } if (t.y > 2 && dist(f, t) < 9) { f.vy = Math.max(f.vy, 15); f.y = Math.max(f.y, .1); } }
  f.atkT = now; f.act = now + .34 * h; f.comboT = now + .34 * h; f.combo = i + 1; f.invis = 0; f.lastAct = now;
  play(f, mv, .36 * h, .12 * h); snd('swing', f.isP ? 1 : .15);
  const tok = f.anim;
  after(.12 * h, () => { if (f.busy() || f.anim !== tok) return; slashFx(f, reach(f), f.col, 1.9, mv === 'chop' || mv === 'upper' ? 1.3 : rand(-.35, .35)); const n = cone(f, reach(f), 2, i === 3 ? { dmg: 9, down: 1, kb: 20 } : { dmg: 5, st: .42, kb: 5 }); if (n && f.isP) { ev('hit'); if (i === 3) ev('combo'); } });
  if (i === 3) { f.combo = 0; f.act = now + 1; }
}
Fighter.prototype.lock = function () { return this.isP ? nearest(this, isSafe(this.z) ? 22 : 40, 7) : this.tgt && !this.tgt.dead ? this.tgt : nearest(this); };
function setBlock(f, on) {
  if (on) { if (f.block || f.busy() || f.cast || f.counter > now || f.barBroken > now) return; if (f.act > now && f.combo === 0) return; f.block = true; if (f.isP) ev('block'); f.blockT = now; f.parried = false; f.invis = 0; f.lastAct = now; }
  else if (f.block) { f.block = false; if (!f.parried) f.noParry = now + 1; }
}
function dash(f, dx, dz) {
  if (f.busy() || f.root > now || f.cast || (f.cd.dash || 0) > now || f.dashT > now || (f.act > now && f.combo === 0 && f.comboT > now)) return;
  const l = Math.hypot(dx, dz), a = l > .1 ? Math.atan2(dx, dz) : f.yaw + Math.PI;
  setBlock(f, false); f.cd.dash = now + 2; f.dashT = now + .2; f.inv = now + .15; f.dashD = { vx: Math.sin(a) * 68, vz: Math.cos(a) * 68 }; f.act = now; f.anim = null; f.lastAct = now;
  play(f, Math.abs(angDiff(a, f.yaw)) > 2 ? 'dashB' : 'dash', .25); snd('dash', f.isP ? 1 : .15); if (f.isP) { kick = .7; buzz(10); ev('usedash'); } if (tier && (f.isP || tier > 1)) for (let i = 0; i < 3; i++) after(i * .05, () => { const g = ghost(f, f.isP ? '#ff6a5a' : '#ffffff', .4); addObj(g, .25, (m, k) => g.traverse(q => q.isMesh && !q.userData.out && (q.material.opacity = .4 * (1 - k)))); }); burst(f.x, .6, f.z, '#e8d2a0', 6, 8, .5, .4, 4);
}
function skill(f, i) {
  if (!f.free() || (f.cd[i] || 0) > now) return;
  setBlock(f, false);
  const ab = f.w.ab[i], base = i ? 26 : 18, t = f.lock(); if (t) face(f, t);
  f.lastAct = now; f.invis = 0; f.cd[i] = now + (i ? 15 : 8); f.cdMax[i] = i ? 15 : 8;
  if (f.isP) { showSkill(ab.name); kick = .6; ev('skill'); } else if (t && t.isP) float(f, ab.name, '#ffe0a0');
  const dmgN = ab.steps.filter(s => !['buff', 'counter', 'rewind', 'rebirth'].includes(s.k)).length || 1, tok = f.cast = {};
  let at = ab.gb ? .5 : .16;
  if (ab.gb) { addFx(G.ring, '#ff2a1a', .5, (m, k) => { m.position.set(f.x, f.y + 3, f.z); m.rotation.y = f.yaw; m.scale.setScalar(5 * (1 - k) + .6); }); float(f, '!', '#ff3a20', true); play(f, 'charge', .5, 9); }
  for (const s of ab.steps) { after(at, () => { if (f.cast === tok && !f.dead) step(f, s, base / dmgN, tok); }); at += stepTime(s); }
  after(at + .12, () => { if (f.cast === tok) f.cast = null; });
}
const stepTime = s => s.k === 'strike' ? (s.dl || (s.slow ? .5 : 0)) + (s.n || 1) * .13 + .1 : s.k === 'dash' ? (s.n || 1) * .24 + .04 : s.k === 'leap' ? .6 : s.k === 'aoe' ? Math.min(1, s.dl || .15) + .15 : s.k === 'tp' ? (s.n || 1) * .24 : s.k === 'goto' || s.k === 'hook' ? .32 : ['buff', 'rewind', 'rebirth', 'counter'].includes(s.k) ? .06 : .25;
const opt = (s, dmg) => ({ dmg, skill: true, gb: s.gb, st: s.st, root: s.root, up: s.up, kb: s.kb, sl: s.sl, dot: s.dot, down: s.down, blind: s.blind, heal: s.heal, low: s.low });
const small = (o, i, n) => i < n - 1 ? { ...o, up: 0, kb: o.kb < 0 ? o.kb / 2 : 0, down: 0, root: 0, st: .2, heal: 0, blind: 0 } : { ...o, st: o.st || (o.up || o.down || o.root ? 0 : .3) }; // só o último golpe carrega o efeito completo
function step(f, s, dmg, tok) {
  const t = f.lock(), n = s.n || 1, c = f.col, ok = () => f.cast === tok && !f.dead, sx = Math.sin(f.yaw), cz = Math.cos(f.yaw), mv = COMBO[f.w.fam];
  if (s.big) dmg = s.big / RAR[f.w.rar].mult;
  const o = opt(s, dmg / n), fwd = d => ({ x: f.x + sx * d, z: f.z + cz * d });
  if (s.k === 'strike') {
    const dl = s.dl || (s.slow ? .5 : 0), r = s.r || reach(f) + 1.5, ang = (s.ang || 120) * Math.PI / 180;
    if (dl) { play(f, 'charge', dl, 9); const p = fwd(r / 2); warnFx(p.x, p.z, r / 2 + 1, dl); }
    for (let i = 0; i < n; i++) after(dl + i * .13, () => { if (!ok()) return; if (t && !dl) face(f, t); if (t && dist(f, t) > 4 && dist(f, t) < 18) { f.vx += sx * 14; f.vz += cz * 14; } play(f, s.up ? 'upper' : s.gb || dl ? 'chop' : r > 13 ? 'thr' : mv[i % 3], .24, .05); slashFx(f, r, c, 2, s.up || s.gb ? 1.3 : rand(-.6, .6)); if (r > 13) lineFx(f, r, c, .5); snd('swing', f.isP ? 1 : .2); if (s.gb || s.big) { const p = fwd(r * .6); ringFx(p.x, p.z, 7, c); burst(p.x, .5, p.z, '#c9a970', 12, 14, .7, .6); } cone(f, r, ang, small(o, i, n)); });
  } else if (s.k === 'dash') {
    const back = s.d < 0, sp = s.fast ? .12 : .2, D = Math.abs(s.d);
    for (let i = 0; i < n; i++) after(i * .24, () => { if (!ok()) return; const t2 = f.lock(); if (t2 && !back) face(f, t2); const a = f.yaw + (back ? Math.PI : 0); f.dashT = now + sp; f.dashD = { vx: Math.sin(a) * D / sp, vz: Math.cos(a) * D / sp }; if (back) f.inv = now + .2; else f.dashHits = { set: new Set(), o: small(o, i, n) }; play(f, back ? 'dashB' : s.spin ? 'whirl' : 'dash', sp + .1); snd('dash', f.isP ? 1 : .2); if (s.dot) for (let q = 0; q < 5; q++) after(q * sp / 5, () => { const x = f.x, z = f.z; addFx(G.cone, c, .9, (m, k) => { m.position.set(x, 1.2, z); m.scale.set(1.2 * (1 - k), 1.6 * (1 - k), 1.2 * (1 - k)); }, .7); }); });
  } else if (s.k === 'aoe') {
    const dl = s.dl || .15, r = s.r, x = fwd(s.fw || 0).x, z = fwd(s.fw || 0).z; play(f, dl > .5 ? 'charge' : n > 1 ? 'whirl' : 'chop', dl + n * .14, dl); warnFx(x, z, r, dl, dl > .4 ? '#e02020' : c);
    after(dl, () => { if (!ok()) return; if (n > 1) play(f, 'whirl', n * .14); for (let i = 0; i < n; i++) after(i * .14, () => { if (f.dead) return; ringFx(x, z, r, c); if (n > 1) slashFx({ x, y: f.y, z, yaw: i * 2.1 }, r, c, 2, 0); burst(x, .6, z, c, 10, r * 1.6, .6, .5); snd(i ? 'swing' : 'big', f.isP ? 1 : .25); if (r > 10 && f.isP) shake = .5; circle(f, x, z, r, small(o, i, n)); }); });
  } else if (s.k === 'at') {
    const p = t && dist(f, t) < 42 ? t : fwd(14), x = p.x, z = p.z, r = s.r, dl = s.dl || .4; play(f, 'cast', .4); warnFx(x, z, r, dl);
    for (let i = 0; i < n; i++) after(dl + i * .14, () => { if (f.dead) return; const q = n > 1 ? [x + rand(-.6, .6) * r, z + rand(-.6, .6) * r] : [x, z]; pillarFx(q[0], q[1], n > 1 ? 1 : r * .55, 26, c); ringFx(q[0], q[1], n > 1 ? 4 : r, c); burst(q[0], 1, q[1], c, 10, 14, .6); snd('big', f.isP ? .8 : .2); circle(f, x, z, r, small(o, i, n)); });
  } else if (s.k === 'proj' || s.k === 'wave') {
    play(f, s.k === 'wave' ? 'chop' : 'thr', .3, .05); snd('swing', f.isP ? 1 : .2); if (s.k === 'wave') { shake = f.isP ? .4 : shake; snd('big', f.isP ? .8 : .2); }
    for (let i = 0; i < n; i++) shoot(f, s, f.yaw + (n > 1 ? (i / (n - 1) - .5) * (s.spread || .6) : s.curve ? .35 : 0), { ...o, st: o.st || (o.root || o.up || o.down ? 0 : .3), area: s.k === 'wave' }, t, c);
  } else if (s.k === 'beam') {
    play(f, 'thr', .5, .05); lineFx(f, s.d, c, 1.6); shake = f.isP ? .7 : shake; snd('big', f.isP ? 1 : .3);
    for (const e of foes(f)) { const dx = e.x - f.x, dz = e.z - f.z, al = dx * sx + dz * cz, sd = Math.abs(dx * cz - dz * sx); if (al > 0 && al < s.d && sd < 3.4) hit(f, e, { ...o, proj: true, st: .4 }); }
  } else if (s.k === 'hook' || s.k === 'goto') {
    play(f, 'thr', .32, .05); lineFx(f, t && dist(f, t) < s.d ? dist(f, t) : s.d, c, .3, .3);
    if (t && dist(f, t) < s.d + 1) after(.1, () => { if (!ok() || !canHit(f, t)) return; const a = Math.atan2(t.x - f.x, t.z - f.z); if (s.k === 'goto') { const d = Math.max(0, dist(f, t) - 4); f.dashT = now + .16; f.dashD = { vx: Math.sin(a) * d / .16, vz: Math.cos(a) * d / .16 }; after(.16, () => { if (!ok()) return; ringFx(f.x, f.z, 8, c); circle(f, f.x, f.z, 7, { ...o, st: .5 }); }); } else { const hp = t.hp; hit(f, t, { ...o, proj: true, st: o.root ? 0 : .5 }); if (t.hp < hp && !t.dead && !t.dummy) { const d = Math.max(0, dist(f, t) - 4.5); t.dashT = now + .18; t.dashD = { vx: -Math.sin(a) * d / .18, vz: -Math.cos(a) * d / .18 }; t.dashHits = null; } } });
  } else if (s.k === 'tp') {
    for (let i = 0; i < n; i++) after(i * .24, () => { if (!ok()) return; const q = f.lock(); burst(f.x, 3, f.z, c, 14, 9, .6, .5, 0); if (q && dist(f, q) < 32) { const a = q.yaw + Math.PI + (n > 1 ? rand(-1.2, 1.2) : 0), x = q.x + Math.sin(a) * 4, z = q.z + Math.cos(a) * 4; if (inWorld(x, z) && (q.dummy || !isSafe(z))) { f.x = x; f.z = z; } face(f, q); } else { const p = fwd(10); if (inWorld(p.x, p.z)) { f.x = p.x; f.z = p.z; } } burst(f.x, 3, f.z, c, 14, 9, .6, .5, 0); play(f, 'slR', .24, .08); after(.1, () => { if (ok()) { slashFx(f, 9, c); cone(f, 9, 2.6, small(o, i, n)); } }); });
  } else if (s.k === 'zone') {
    const p = s.at && t && dist(f, t) < 40 ? t : f, dl = s.dl || .3, x = p.x, z = p.z; play(f, 'cast', .4); warnFx(x, z, s.r, dl);
    after(dl, () => { if (f.dead) return; const Z = { f, x, z, r: s.r, end: now + 3, next: now, o: { ...opt(s, dmg / 6), st: 0 }, pull: s.pull }; zones.push(Z); addFx(G.disc, c, 3, (m, k) => { m.rotation.x = -H; m.rotation.z = k * 9; m.position.set(x, .2, z); m.scale.setScalar(s.r); m.material.opacity = .45 * Math.min(1, (1 - k) * 5); }); if (s.pull) addFx(G.ball, s.gb ? '#0c0814' : c, 3, (m, k) => { m.position.set(x, 4, z); m.scale.setScalar((s.gb ? 3 : 1.4) * Math.min(1, (1 - k) * 6)); }, s.gb ? 1 : .6); });
  } else if (s.k === 'leap') {
    const d = t ? clamp(dist(f, t) - 1, 0, 28) : 14; f.leap = { t: now, d: .55, x0: f.x, z0: f.z, x1: f.x + sx * d, z1: f.z + cz * d, h: s.hi ? 18 : 10 }; warnFx(f.leap.x1, f.leap.z1, s.r, .55); play(f, 'leap', .6, .5); snd('dash', f.isP ? 1 : .2);
    after(.55, () => { f.leap = null; if (!ok()) return; f.y = 0; ringFx(f.x, f.z, s.r, c); burst(f.x, .5, f.z, '#d9bd88', 16, 16, .7); snd('big', f.isP ? 1 : .3); if (f.isP) shake = .5; circle(f, f.x, f.z, s.r, { ...o, st: o.root ? 0 : .5 }); });
  } else if (s.k === 'buff') {
    const d = s.t || s.wall || 2; if (s.invis) f.invis = now + s.invis; if (s.wall) f.wall = now + s.wall; if (s.rage) f.rageAcc = 0;
    f.buffs = f.buffs.filter(b => b.t > now); f.buffs.push({ t: now + d, atk: s.atk, def: s.def, haste: s.haste, rage: s.rage }); ringFx(f.x, f.z, 6, c); addFx(G.beam, c, d, (m, k) => { m.position.set(f.x, f.y + .8, f.z); m.scale.set(1.9, 1.4, 1.9); m.material.opacity = f.invis > now || f.dead ? 0 : .28 * (1 - k); }); play(f, 'cast', .25);
  } else if (s.k === 'counter') { f.cast = null; f.counter = now + 3; f.cdMax[1] = 12; f.cd[1] = now + 15; const T = f.counter; after(3, () => { if (f.counter === T) { f.counter = 0; f.cdMax[1] = 12; f.cd[1] = now + 12; } }); }
  else if (s.k === 'rewind') { const h = f.hist[0]; burst(f.x, 3, f.z, c, 14, 9, .6); if (h && inWorld(h.x, h.z) && isSafe(h.z) === isSafe(f.z)) { f.x = h.x; f.z = h.z; } burst(f.x, 3, f.z, c, 14, 9, .6); face(f, t); }
  else if (s.k === 'rebirth') { f.rebirth = now + 5; play(f, 'cast', .4); addFx(G.ring, c, 5, (m, k) => { m.rotation.x = -H; m.position.set(f.x, .3, f.z); m.scale.setScalar(3 + Math.sin(k * 40) * .3); m.material.opacity = f.rebirth > now ? .9 : 0; }); }
}
function lineFx(f, d, c, w, life = .3) { const x = f.x + Math.sin(f.yaw) * d / 2, z = f.z + Math.cos(f.yaw) * d / 2, yaw = f.yaw, y = f.y + 3; addFx(G.beam, c, life, (m, k) => { m.position.set(x, y, z); m.rotation.order = 'YXZ'; m.rotation.set(H, yaw, 0); m.scale.set(w * (1 - k), d, w * (1 - k)); m.material.opacity = .9 * (1 - k); }); }
function shoot(f, s, yaw, o, t, c) {
  let m; const wave = s.k === 'wave', z = s.z || (wave ? 4 : 1);
  if (s.w) { m = weaponMesh(f.w, f.skin) || new THREE.Mesh(G.ball, basic(c)); }
  else if (s.clone) { m = ghost(f, c, .55); }
  else m = new THREE.Mesh(s.log ? G.log : s.rock ? G.rock : s.cres ? G.cres : s.tor || wave ? G.cone : G.ball, s.log || s.rock ? new THREE.MeshLambertMaterial({ color: s.log ? '#8a5a30' : '#8f8779' }) : basic(c, .85));
  if (!s.clone) m.scale.setScalar(s.w ? (s.z || 1) : wave ? 1.6 : z);
  scene.add(m); const sp = s.sp || (wave ? 48 : 62);
  projs.push({ f, s, o, m, yaw, sp, x: f.x + Math.sin(yaw) * 2.5, z: f.z + Math.cos(yaw) * 2.5, left: s.d || (s.ret ? 26 : 46), r: wave ? (s.z || 4) : 1.6 + z * .8, t: s.home ? t : null, set: new Set(), bn: s.bn || 0, c, ret: 0, wave, born: now });
}
function stepProjs(dt) {
  for (let i = projs.length; i--;) {
    const p = projs[i], s = p.s;
    if (p.t && !p.t.dead) p.yaw += clamp(angDiff(Math.atan2(p.t.x - p.x, p.t.z - p.z), p.yaw), -4.5 * dt, 4.5 * dt);
    if (p.ret) p.yaw = Math.atan2(p.f.x - p.x, p.f.z - p.z); else if (s.curve) p.yaw -= 1.1 * dt;
    p.x += Math.sin(p.yaw) * p.sp * dt; p.z += Math.cos(p.yaw) * p.sp * dt; p.left -= p.sp * dt;
    const m = p.m; m.position.set(p.x, p.wave ? 1.4 : s.clone ? 0 : 3, p.z); m.rotation.order = 'YXZ'; m.rotation.y = p.yaw;
    if (s.w) m.rotation.x += 18 * dt; else if (s.cres) { m.rotation.x = -H; m.rotation.z = -H; } else if (s.log) { m.rotation.z = H; m.position.y = 1; } else if (s.rock) m.rotation.x += 6 * dt; else if (s.tor) { m.rotation.x = Math.PI; m.scale.y = 3; m.position.y = 3; m.rotation.y += now * 20; }
    if (Math.random() < (S.low ? .2 : .6)) burst(p.x + rand(-1, 1) * (p.wave ? p.r * .7 : .4), p.wave ? .8 : 3, p.z, p.c, 1, p.wave ? 9 : 3, p.wave ? 1 : .5, .4, p.wave ? 20 : 4);
    let end = !inWorld(p.x, p.z) || p.f.dead;
    for (const t of foes(p.f)) if (!p.set.has(t) && Math.hypot(t.x - p.x, t.z - p.z) < p.r + 1 && t.y < 9) {
      p.set.add(t); if (!hit(p.f, t, { ...p.o, proj: !p.wave, src: { x: p.x - Math.sin(p.yaw), z: p.z - Math.cos(p.yaw) } })) { p.set.delete(t); continue; }
      if (p.bn > 0) { p.bn--; p.o = { ...p.o, dmg: p.o.dmg * .5 }; p.left = 26; let b = null, bd = 28; for (const q of foes(p.f)) if (!p.set.has(q) && dist(q, t) < bd) { bd = dist(q, t); b = q; } if (b) p.t = b, p.yaw = Math.atan2(b.x - p.x, b.z - p.z); else end = true; } else if (!p.wave && !s.ret && !s.pierce && !s.tor) end = true;
    }
    if (s.ret && !p.ret && (p.left < 0 || end) && !p.f.dead) { p.ret = 1; p.left = 90; end = false; p.o = { ...p.o, dmg: p.o.dmg * .5 }; p.set.clear(); }
    if (p.ret && Math.hypot(p.f.x - p.x, p.f.z - p.z) < 3) end = true;
    if (end || p.left < 0) { scene.remove(m); projs.splice(i, 1); }
  }
  for (let i = zones.length; i--;) { const Z = zones[i]; if (Z.end < now || Z.f.dead) { zones.splice(i, 1); continue; } for (const t of foes(Z.f)) { const d = Math.hypot(t.x - Z.x, t.z - Z.z); if (Z.pull && !t.dummy && d < Z.r && d > 1.5 && t.dashT < now && t.prot < now) { t.x += (Z.x - t.x) / d * 11 * dt; t.z += (Z.z - t.z) / d * 11 * dt; } } if (now >= Z.next) { Z.next = now + .5; circle(Z.f, Z.x, Z.z, Z.r, Z.o); } }
}

// ---------- bots ----------
function botWeapon(b) { const x = Math.random(), r = x < .12 ? 5 : x < .3 ? 4 : x < .5 ? 3 : x < .7 ? 2 : x < .87 ? 1 : 0; const w = r === 0 && Math.random() < .4 ? FIST : pick(POOL[r]); b.equip(w, Math.random() < .15); b.skill = rand(.25, .75) + [-.22, 0, .25][S.dif]; b.pw = [.7, 1, 1.15][S.dif]; b.tgt = null; b.think = now + rand(.5, 2); b.str = 1; }
function brain(b, dt) {
  if (now < M.go) { b.mx = b.mz = 0; return; }
  if (b.busy()) { b.mx = b.mz = 0; return; }
  if (now > b.think) {
    b.think = now + rand(.16, .42) * (1.5 - b.skill);
    if (!b.tgt || b.tgt.dead || b.tgt.invis > now || isSafe(b.tgt.z) || Math.random() < .03) {
      const onP = F.filter(o => o !== b && o.tgt === P && !o.dead).length; let best = null, bd = 1e9;
      for (const t of foes(b)) if (!t.dummy && t.invis < now && t.prot < now) { const d = dist(b, t) * rand(.7, 1.3) + (t.isP && mode !== 'onda' && onP >= [1, 2, 3][S.dif] ? 500 : 0); if (d < bd) { bd = d; best = t; } } b.tgt = best;
    }
    const t = b.tgt; b.side = Math.random() < .25 ? pick([-1, 0, 1]) : b.side || 0;
    if (t) {
      const d = dist(b, t), R = reach(b);
      if (b.block) { if (Math.random() < .45) setBlock(b, false); }
      else if (t.atkT > now - .3 && d < 11 && Math.random() < b.skill * .45) { setBlock(b, true); }
      else if (t.cast && d < 14 && Math.random() < b.skill * .4) dash(b, Math.sin(b.yaw + pick([-H, H])), Math.cos(b.yaw + pick([-H, H])));
      else if (d < 26 && Math.random() < .16) skill(b, d < 9 ? pick([0, 1]) : 0);
      else if (d < R && Math.random() < .5 + b.skill * .4) attack(b);
      else if (d > 18 && Math.random() < .08) dash(b, t.x - b.x, t.z - b.z);
      if (b.combo > 0 && d < R + 2) b.think = Math.min(b.think, now + .2);
    }
  }
  const t = b.tgt; let mx = 0, mz = 0;
  if (t && b.blind < now) { const d = dist(b, t), a = Math.atan2(t.x - b.x, t.z - b.z), R = reach(b) * .7; if (b.act < now) b.yaw += clamp(angDiff(a, b.yaw), -9 * dt, 9 * dt); if (d > R) { mx = Math.sin(a); mz = Math.cos(a); } mx += Math.sin(a + H) * (b.side || 0) * .7; mz += Math.cos(a + H) * (b.side || 0) * .7; }
  else { b.wa = b.wa === undefined || Math.random() < .01 ? rand(0, TAU) : b.wa; if (Math.hypot(b.x, b.z) > 45) b.wa = Math.atan2(-b.x, -b.z); mx = Math.sin(b.wa) * .5; mz = Math.cos(b.wa) * .5; b.yaw += clamp(angDiff(b.wa, b.yaw), -4 * dt, 4 * dt); }
  b.mx = mx; b.mz = mz;
}

// ---------- física, estados e animação ----------
function update(f, dt) {
  const r = f.rig; f.moving = 0;
  if (f.dot > now && now > f.dotT && !f.dead) { f.dotT = now + .5; const a = f.dotBy; f.hp -= 1; f.lastHurt = now; burst(f.x, 3, f.z, f.dotCol, 3, 6, .4, .5, -4); if (f.hp <= 0) kill(a, f, { skill: true }); }
  if (!f.dead) {
    if (now - f.lastHurt > 2.5 && !f.block) f.bar = Math.min(40, f.bar + 14 * dt);
    if (isSafe(f.z) && !f.dummy) f.hp = Math.min(100, f.hp + 40 * dt); else if (now - f.lastHurt > 6 && !f.boss) f.hp = Math.min(100, f.hp + (f.dummy ? 100 : 5) * dt);
    if (f.wall > now) { f.block = true; f.bar = Math.max(f.bar, 25); f.wasWall = 1; } else if (f.wasWall) { f.wasWall = 0; f.block = false; }
    const can = !f.busy() && f.root < now && f.dashT < now && !f.leap;
    if (can && (f.mx || f.mz)) {
      let l = Math.hypot(f.mx, f.mz), k = Math.min(1, l), v = 17 * k * (f.block ? .42 : 1) * (f.counter > now ? .35 : 1) * (f.slow > now ? f.slowF : 1) * (f.act > now ? .35 : 1) * (f.cast ? .3 : 1) * (f.buff('haste') ? 1.2 : 1);
      const nx = f.mx / l * v * dt, nz = f.mz / l * v * dt; f.moving = v / 17; move(f, nx, nz); f.walk += v * dt * .62;
      if (f.isP && f.act < now && !f.block && !f.cast && f.counter < now) f.yaw += clamp(angDiff(Math.atan2(f.mx, f.mz), f.yaw), -14 * dt, 14 * dt);
    }
  }
  if (f.dashT > now && f.dashD) {
    move(f, f.dashD.vx * dt, f.dashD.vz * dt);
    if (f.dashHits) for (const t of foes(f)) if (!f.dashHits.set.has(t) && dist(f, t) < 5) { f.dashHits.set.add(t); slashFx(f, 7, f.col); hit(f, t, { ...f.dashHits.o, melee: true }); }
  } else f.dashHits = null;
  if (f.leap) { const L = f.leap, k = clamp((now - L.t) / L.d, 0, 1), x = L.x0 + (L.x1 - L.x0) * k, z = L.z0 + (L.z1 - L.z0) * k; if (inWorld(x, z)) { f.x = x; f.z = z; } f.y = Math.sin(k * Math.PI) * L.h; f.vy = 0; if (k >= 1) f.leap = null; }
  else if (f.y > 0 || f.vy > 0) { f.vy -= 72 * dt; f.y += f.vy * dt; if (f.y <= 0) { f.y = 0; f.vy = 0; } }
  if (f.dummy) f.vx = f.vz = 0;
  move(f, f.vx * dt, f.vz * dt); const dr = Math.exp(-6.5 * dt); f.vx *= dr; f.vz *= dr;
  if (!f.dummy && !f.isP && f.z > 56 && !f.dead) f.z = 56;
  if ((f.ht = (f.ht || 0) - dt) < 0) { f.ht = .1; f.hist.push({ x: f.x, z: f.z }); if (f.hist.length > 20) f.hist.shift(); }
  if (f.block && f.isP) { const t = f.lock(); if (t && dist(f, t) < 26) f.yaw += clamp(angDiff(Math.atan2(t.x - f.x, t.z - f.z), f.yaw), -10 * dt, 10 * dt); }
  pose(f, dt);
}
function move(f, dx, dz) { if (inWorld(f.x + dx, f.z + dz)) { f.x += dx; f.z += dz; } else if (inWorld(f.x + dx, f.z)) f.x += dx; else if (inWorld(f.x, f.z + dz)) f.z += dz; }
const SPECIAL = {
  hurt: { tx: -.35, rx: -.9, lx: -.9, hx: -.3, ty: .3 }, charge: { rx: -2.9, ry: -.4, w: -.2, lx: -2.6, ly: -.4, tx: -.2, a: .4, b: -.4, y: -.3 }, cast: { rx: -2.7, lx: -2.7, w: .2, hx: -.2 },
  dash: { tx: .55, rx: .6, lx: .6, a: -.9, b: .7, hx: -.3 }, dashB: { tx: -.3, rx: -.9, lx: -.9, a: .5, b: -.4 }, leap: { rx: -3, w: -.2, lx: -2.7, a: -1, b: -.7, tx: .2 },
};
function pose(f, dt) {
  const r = f.rig, c = r.cur, T = { ...P0, ...(f.dummy ? { rx: -.1, rz: -1.3, lx: -.1, lz: 1.3 } : f.skin ? { ...IDLE[f.w.fam], ...IDLE2[f.w.fam] } : IDLE[f.w.fam]) }; let sp = 16;
  const m = f.moving, w = Math.sin(f.walk);
  if (m > .05) { T.a = w * .95 * m; T.b = -w * .95 * m; T.tx += .14 * m; T.y = Math.abs(Math.cos(f.walk)) * .22 * m; T.rx += -w * .3 * m; T.lx += w * .4 * m; T.ka = .2 + Math.max(0, -Math.cos(f.walk)) * 1.25 * m; T.kb = .2 + Math.max(0, Math.cos(f.walk)) * 1.25 * m; T.ty += w * .12 * m; } else { T.y = Math.sin(now * 2.6 + f.x) * .05 - .04; T.hx = Math.sin(now * 1.3) * .04; }
  const A = f.anim; let whirl = 0;
  if (A) { const k = now - A.t; if (k > A.d) f.anim = null; else if (MOVES[A.name]) { Object.assign(T, MOVES[A.name][k < A.h ? 0 : 1]); T.er = k < A.h ? 1.2 : .08; T.el = /jabL|dbl/.test(A.name) ? T.er : .9; T.ka = .5; T.kb = .35; sp = k < A.h ? 34 : 42; } else if (A.name === 'whirl') { Object.assign(T, { rx: -1.5, ry: -.9, w: 1.5, lx: -1.4, ly: .8, lw: 1.5, er: .05, el: .05 }); whirl = k * 26; } else if (SPECIAL[A.name]) { Object.assign(T, SPECIAL[A.name]); sp = 26; } }
  if (f.block) { Object.assign(T, { rx: -1, ry: .75, w: .1, er: 1.1, lx: -1, ly: -.75, el: 1.1, ka: .5, kb: .5, tx: .12, y: -.2, a: .35, b: -.35 }); sp = 32; }
  if (f.counter > now) { Object.assign(T, { rx: -1.3, ry: .5, er: 1.2, el: .9, ka: .6, kb: .5, lx: -.7, ly: -.6, ty: .7, a: .5, b: -.5, y: -.35 }); }
  if (f.stun > now && f.y < .5 && !(A && A.name === 'hurt')) { T.tx = .4; T.hx = .5; T.rx = T.lx = -.15; T.roll = Math.sin(now * 9) * .12; }
  if (f.y > 1 && f.stun > now) { T.pitch = -1.1; T.rx = T.lx = -2.2; T.a = -.5; T.b = .3; }
  if (f.down > now) { T.pitch = f.down - now > .3 ? -1.5 : -.6; T.y = f.down - now > .3 ? -1.35 : -.7; T.rx = T.lx = -.6; T.rz = -.7; T.lz = .7; sp = 14; }
  if (f.dead && f.stand) { T.tx = -.25; T.hx = -.4; T.rx = T.lx = -.9; T.er = T.el = 1; sp = 30; } else if (f.dead) { T.pitch = -1.5; T.y = f.y > .6 ? 0 : -1.35; T.rz = -1; T.lz = 1; T.rx = T.lx = -.3; sp = 9; }
  const q = 1 - Math.exp(-sp * dt); for (const k in T) c[k] = c[k] === undefined ? T[k] : c[k] + (T[k] - c[k]) * q;
  r.aR.rotation.set(c.rx, c.ry, c.rz); r.aL.rotation.set(c.lx, c.ly, c.lz); r.aR.elbow.rotation.x = -c.er; r.aL.elbow.rotation.x = -c.el; r.lR.knee.rotation.x = c.ka; r.lL.knee.rotation.x = c.kb; r.aR.wrist.rotation.x = c.w + c.er; r.aL.wrist.rotation.x = c.lw + c.el;
  if (r.scarf) { const u = f.dashT > now ? 1.5 : f.moving * 1.05 + .15; f.sc = (f.sc || 0) + (u - (f.sc || 0)) * Math.min(1, dt * 8); r.scarf.forEach((g, i) => { g.rotation.set(f.sc + Math.sin(now * 7 + i) * .14 * (.4 + f.sc) + c.tx, 0, (i ? .16 : -.16) + Math.sin(now * 4 + i * 2) * .06); g.tip.rotation.x = Math.sin(now * 8 + i + 1) * .3 * (.3 + f.sc) - .1; }); }
  if (m > .7 && f.y < .1 && Math.sign(w) !== f.stepS) { f.stepS = Math.sign(w); if (tier) burst(f.x, .4, f.z, '#e8d2a0', 2, 4, .4, .35, 3); }
  r.torso.rotation.set(c.tx, c.ty, 0); r.head.rotation.set(c.hx - c.tx * .5, -c.ty * .8, 0); r.lR.rotation.x = c.a; r.lL.rotation.x = c.b;
  r.hips.position.y = 2 + c.y; r.hips.rotation.set(c.pitch, whirl + (f.dead && f.spin ? now * f.spin : 0), c.roll);
  let sy = 0; if (f.dead) { const k = now - f.deadT; if (f.sink) sy = -Math.min(3.4, k * 5); if (f.gone && f.off) return; if (f.fade) r.root.scale.setScalar(Math.max(.01, 1 - k * 1.2)); r.root.visible = k < 2.6 && !f.gone; }
  r.root.position.set(f.x, f.y + sy, f.z); r.root.rotation.y = f.yaw;
  r.shadow.position.set(f.x, .13, f.z); r.shadow.visible = tier < 2 && r.root.visible && !(f.invis > now); r.shadow.scale.setScalar(Math.max(.4, 1 - f.y * .03));
  if (!f.dead) r.root.visible = f.invis > now ? (f.isP ? Math.sin(now * 40) > -.2 : false) : f.prot > now ? Math.sin(now * 30) > -.6 : true;
  f.barM.visible = f.block; if (f.block) { f.barM.material.color.set(f.wall > now ? f.w.c1 : now - f.blockT < .2 ? '#fff3b0' : '#7fd0f0'); f.barM.material.opacity = .15 + .4 * f.bar / 40; }
  if (f.skin && f.w.skin && !f.dead && f.invis < now && Math.random() < (S.low ? .06 : .22)) burst(f.x + rand(-1.4, 1.4), f.y + rand(.5, 4), f.z + rand(-1.4, 1.4), f.w.skin.c2, 1, 2, .32, .8, -5);
}

// ---------- jogador ----------
// ---------- modos de jogo ----------
const MODES = { livre: ['Arena livre', '7 bots, sem fim. Entre e saia pelo portal.'], duelo: ['Duelo', 'Um contra um. Vence quem fizer 3 pontos.'], onda: ['Sobrevivência', 'Ondas cada vez maiores, com chefe a cada 5.'], treino: ['Treino', 'Só você e os bonecos, sem pressa.'] };
const bots = () => F.filter(f => f.kind === 'b');
const bench = b => { b.off = b.dead = true; b.deadT = -99; b.rig.root.visible = b.rig.shadow.visible = false; b.boss = false; b.max = 100; b.size = 1; };
function place(b, x, z) { respawn(b); b.x = x; b.z = z; b.prot = now + 1; b.yaw = Math.atan2(P.x - x, P.z - z); }
function startMode(k) {
  timers.length = 0; projs.forEach(p => scene.remove(p.m)); projs.length = 0; zones.length = 0; fx.forEach(f => { scene.remove(f.m); if (!f.keep) f.m.material.dispose(); }); fx.length = 0;
  bots().forEach(bench); mode = k; gateShut = k === 'duelo' || k === 'onda'; P.cd = {}; P.leap = null; P.cast = null; respawn(P); P.prot = 0; P.streak = 0; stopT = slowT = 0; cam.pitch = .36; cam.px = cam.py = cam.pz = undefined;
  M = { go: 0, t0: now, kills: 0, dmg: 0, parry: 0, streak: 0, coins: S.coins, me: 0, foe: 0, wave: 0 };
  if (k === 'menu') { P.x = 0; P.z = 71; P.yaw = 0; bots().slice(0, 4).forEach(b => { respawn(b); b.prot = 0; }); }
  if (k === 'livre') bots().forEach(b => { respawn(b); b.prot = 0; });
  if (k === 'treino') { P.z = 79; P.yaw = cam.yaw = 0; }
  if (k === 'duelo') duelRound();
  if (k === 'onda') { P.x = 0; P.z = 0; nextWave(); }
}
function count(sec) { M.go = now + sec; for (let i = 0; i < sec; i++) after(i, () => { big(String(sec - i)); snd('spin'); }); after(sec, () => { big('Lute!'); snd('big'); }); }
function duelRound() { const b = bots()[0]; respawn(P); P.prot = 0; P.x = 0; P.z = 14; P.yaw = cam.yaw = Math.PI; place(b, 0, -14); b.prot = 0; b.skill = Math.min(1, b.skill + .12); if (M.foeW) b.equip(M.foeW, M.foeS); else { M.foeW = b.w; M.foeS = b.skin; M.name = b.name; } b.name = M.name; count(3); }
function nextWave() {
  M.wave++; const n = M.wave % 5 === 0 ? 1 + Math.min(3, Math.floor(M.wave / 5)) : Math.min(7, 1 + Math.ceil(M.wave * .7)), l = bots().slice(0, n);
  P.hp = Math.min(100, P.hp + 35); M.left = n; banner('Onda ' + M.wave, M.wave % 5 ? n + (n > 1 ? ' inimigos' : ' inimigo') : 'Um chefe entrou na arena', M.wave % 5 ? '#c3272b' : '#5a2a7a');
  l.forEach((b, i) => { const a = i / n * TAU + rand(0, 1); b.boss = M.wave % 5 === 0 && i === 0; b.max = b.boss ? 220 + M.wave * 12 : 55 + Math.min(45, M.wave * 5); b.size = b.boss ? 1.6 : 1; place(b, Math.sin(a) * 38, Math.cos(a) * 38); if (b.boss) { b.name = pick(['Ogro de Ferro', 'General Caído', 'Guardião do Portal', 'Mestre das Mil Lâminas']); b.equip(pick([...POOL[4], ...POOL[5], ...POOL[6]]), true); } b.skill = clamp(.2 + M.wave * .035 + [-.15, 0, .15][S.dif], .1, .95); b.pw = (b.boss ? 1.1 : .62 + Math.min(.4, M.wave * .03)) * [.75, 1, 1.15][S.dif]; b.tgt = P; });
}
function onDown(t) {
  if (mode === 'duelo') { t.isP ? M.foe++ : M.me++; const end = Math.max(M.me, M.foe) >= 3; after(2.6, () => { if (end) endMode(M.me > M.foe); else { t.off = false; duelRound(); } }); return; }
  if (mode === 'onda') { if (t.isP) { after(2.4, () => endMode(false)); return; } M.left--; after(2.7, () => { if (t.dead) bench(t); }); if (M.left < 1) after(3, () => { if (!P.dead) nextWave(); }); return; }
  after(5, () => respawn(t));
}
function endMode(win) {
  let bonus = 0, rec = false;
  if (mode === 'duelo') { if (win) { bonus = [20, 40, 70][S.dif]; S.rec.duelo++; } }
  if (mode === 'onda') { const w = M.wave - 1; bonus = w * 6; rec = w > S.rec.onda; S.rec.onda = Math.max(S.rec.onda, w); }
  S.coins += bonus; save(); showResult(win, bonus, rec);
}

// ---------- jogador ----------
const P = new Fighter('p'); P.x = 0; P.z = 74; P.yaw = Math.PI;
const equip = id => { S.eq = id; P.equip(BY_ID[id], !!S.w[id].s); save(); };
equip(S.eq); P.prot = 0;
for (let i = 0; i < 3; i++) { const d = new Fighter('d'); d.x = -13 + i * 13; d.z = 91; d.yaw = Math.PI; d.equip(FIST); }
for (let i = 0; i < 7; i++) { const b = new Fighter('b'); respawn(b); b.prot = 0; }
function onKill(a, t) {
  if (t.isP) { t.streak = 0; buzz([60, 40, 90]); feed(a, t); banner('Derrotado por ' + a.name, a.w.name, a.col); return; }
  if (!a.isP) return;
  const w = S.w[a.w.id]; w.k++; S.kills++; M.kills++; S.score += S.dk > Date.now() ? 2 : 1; S.coins += 10; a.streak = (a.streak || 0) + 1; M.streak = Math.max(M.streak, a.streak); feed(a, t);
  if (w.k === 100) banner('Variação liberada!', a.w.skin.name, a.w.skin.c2);
  ev('kill'); ev('streak', a.streak); if ([3, 5, 10, 15, 20].includes(a.streak)) banner('Sequência de ' + a.streak, ['Boa!', 'Imparável', 'Lenda da arena', 'Sem rival', 'Mil lâminas'][[3, 5, 10, 15, 20].indexOf(a.streak)], '#c3272b');
  save(); hudNow = true;
}

// ---------- entrada ----------
const frozen = () => mode !== 'menu' && paused; // painel aberto pausa a luta
const keys = {}, joy = { x: 0, y: 0 }, cam = { yaw: Math.PI, pitch: .36, touch: -9 }, hold = { atk: false, block: false };
let paused = false;
const moveVec = () => { let x = joy.x, y = joy.y; if (keys.KeyW || keys.ArrowUp) y -= 1; if (keys.KeyS || keys.ArrowDown) y += 1; if (keys.KeyA || keys.ArrowLeft) x -= 1; if (keys.KeyD || keys.ArrowRight) x += 1; const s = Math.sin(cam.yaw), c = Math.cos(cam.yaw); return [-y * s - x * c, -y * c + x * s]; };
const doDash = () => { const [x, z] = moveVec(); dash(P, x, z); };
addEventListener('keydown', e => { if (/INPUT|TEXTAREA/.test(e.target.tagName)) return; if (e.code === 'Escape') { goBack(); return; } if (paused) return; if (/Arrow|Space/.test(e.code)) e.preventDefault(); if (e.repeat) return; keys[e.code] = 1; if (e.code === 'KeyF') hold.block = true; if (e.code === 'KeyQ') doDash(); if (e.code === 'Digit1') skill(P, 0); if (e.code === 'Digit2') skill(P, 1); if (e.code === 'KeyG' || e.code === 'Space') spin(); });
addEventListener('keyup', e => { keys[e.code] = 0; if (e.code === 'KeyF') hold.block = false; });
addEventListener('blur', () => { for (const k in keys) keys[k] = 0; hold.block = hold.atk = false; });

// ---------- laço principal ----------
let last = performance.now(), slowF = 0, frames = 0;
function tick(dt) {
  now += dt;
  for (let i = 0; i < timers.length; i++) if (timers[i].t <= now) { const q = timers.splice(i, 1)[0]; i--; q.fn(); }
  if (!paused && now >= M.go) { [P.mx, P.mz] = moveVec(); if (hold.atk) attack(P); if (hold.block && !P.block) setBlock(P, true); if (!hold.block && P.block && P.wall < now) setBlock(P, false); } else { P.mx = P.mz = 0; }
  for (const f of F) { if (f.off) continue; if (f.kind === 'b') brain(f, dt); update(f, dt); }
  for (let i = 0; i < F.length; i++) for (let j = i + 1; j < F.length; j++) { const a = F[i], b = F[j], d = dist(a, b); if (d < 2.4 && d > .01 && !a.dead && !b.dead && Math.abs(a.y - b.y) < 3) { const k = (2.4 - d) / d / 2, x = (a.x - b.x) * k, z = (a.z - b.z) * k; if (!a.dummy) move(a, x, z); if (!b.dummy) move(b, -x, -z); } }
  stepProjs(dt);
  for (let i = fx.length; i--;) { const f = fx[i]; f.t += dt; const k = f.t / f.life; if (k >= 1) { scene.remove(f.m); if (!f.keep) f.m.material.dispose(); fx.splice(i, 1); } else f.upd(f.m, k, f); }
}
function frame(ms) {
  requestAnimationFrame(frame);
  const real = Math.min(.05, (ms - last) / 1000); last = ms; if (document.hidden) return;
  stopT -= real; slowT -= real; cheer = Math.max(0, cheer - real * .5); kick = Math.max(0, kick - real * 3.5); if (!frozen()) tick(real * (stopT > 0 ? .08 : slowT > 0 ? .35 : 1)); world.live(ms / 1000, real, cheer, tier < 1, P); if (P.moving > .3) tut('move'); if (!isSafe(P.z)) tut('arena');
  for (let i = 0; i < PN; i++) { const p = pd[i]; if (p.t <= 0) continue; p.t -= real; p.vy -= p.g * real; p.x += p.vx * real; p.y = Math.max(.15, p.y + p.vy * real); p.z += p.vz * real; dummyO.position.set(p.x, p.t > 0 ? p.y : -99, p.z); dummyO.rotation.set(p.t * 9, p.t * 7, 0); dummyO.scale.setScalar(Math.max(.01, p.s * p.t / p.l)); dummyO.updateMatrix(); parts.setMatrixAt(i, dummyO.matrix); } parts.instanceMatrix.needsUpdate = true;
  const pa = world.petals.geometry.attributes.position; world.petals.visible = !S.low; if (!S.low) { for (let i = 0; i < pa.count; i++) { let y = pa.getY(i) - real * 2.4; if (y < 0) y = 30; pa.setY(i, y); pa.setX(i, pa.getX(i) + Math.sin(ms / 900 + i) * real * 2); } pa.needsUpdate = true; world.petals.position.set(P.x, 0, P.z); }
  // câmera
  if (mode === 'menu') { menuCam(real, ms); renderer.render(scene, camera); hud(real); preview(ms); perf(real); return; }
  const lk = P.lock(); if (S.cam && lk && !lk.dummy && !P.dead && now - cam.touch > 1.4 && dist(P, lk) < 32 && dist(P, lk) > 3) cam.yaw += clamp(angDiff(Math.atan2(lk.x - P.x, lk.z - P.z), cam.yaw), -1.5 * real, 1.5 * real);
  const D = innerWidth < innerHeight ? 21 : 17, ch = Math.cos(cam.pitch) * D; shake = Math.max(0, shake - real * 2.4);
  const tx = P.x + rand(-1, 1) * shake, ty = 4.6 + Math.min(P.dead ? 0 : P.y, 20) * .6 + rand(-1, 1) * shake, k = 1 - Math.exp(-12 * real);
  cam.px = cam.px === undefined ? tx : cam.px + (tx - cam.px) * k; cam.pz = cam.pz === undefined ? P.z : cam.pz + (P.z - cam.pz) * k; cam.py = cam.py === undefined ? ty : cam.py + (ty - cam.py) * k;
  if (Math.hypot(cam.px - P.x, cam.pz - P.z) > 30) { cam.px = P.x; cam.pz = P.z; }
  camera.position.set(cam.px - Math.sin(cam.yaw) * ch, cam.py + Math.sin(cam.pitch) * D, cam.pz - Math.cos(cam.yaw) * ch); camera.lookAt(cam.px, cam.py, cam.pz); const fv = (innerWidth < innerHeight ? 72 : 56) + (M.go > now ? 6 : 0) + kick * 6 - (slowT > 0 ? 7 : 0); if (Math.abs(camera.fov - fv) > .05) { camera.fov += (fv - camera.fov) * Math.min(1, real * 14); camera.updateProjectionMatrix(); }
  renderer.render(scene, camera); hud(real); preview(ms); perf(real);
}
// no menu a câmera fica de frente para o personagem, com o portal e o castelo ao fundo
function menuCam(real, ms) {
  const wide = innerWidth > innerHeight, cu = panel === 'visual', k = 1 - Math.exp(-5 * real), T = cu ? (wide ? [2.6, 4.2, 9.5, 3.2, 3.2] : [0, 3.6, 15.5, 0, -.9]) : wide ? [3.2, 3.9, 11, 4.4, 4.1] : [0, 3.6, 16, 0, 2.6];
  cam.m = cam.m || T.slice(); T.forEach((v, i) => cam.m[i] += (v - cam.m[i]) * k); const c = cam.m, s = Math.sin(ms / 4000) * .5;
  camera.position.set(P.x + c[0] + s, c[1] + Math.sin(ms / 3100) * .12, P.z + c[2]); camera.lookAt(P.x + c[3], c[4], P.z); const fv = wide ? 46 : 58; if (camera.fov !== fv) { camera.fov = fv; camera.updateProjectionMatrix(); }
}
function perf(real) {
  // se o aparelho não acompanhar, baixa a resolução sozinho
  if (real > .026) slowF++; if (++frames > 90) { if (slowF > 50) { if (tier > 0) setTier(tier - 1); else if (quality > .55) { quality -= .15; resize(); } } frames = slowF = 0; }
}
