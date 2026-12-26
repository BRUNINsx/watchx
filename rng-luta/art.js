// Arte: tudo é geometria simples juntada em poucas malhas, para rodar bem em celular fraco.
const V3 = THREE.Vector3, TAU = Math.PI * 2;
const MAT = new THREE.MeshLambertMaterial({ vertexColors: true });
const DOUBLE = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide });

class Build { // acumula formas coloridas e devolve uma única malha
  constructor() { this.p = []; this.n = []; this.c = []; }
  add(g, color, x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0, sx = 1, sy = 1, sz = 1) {
    const h = g.index ? g.toNonIndexed() : g;
    h.applyMatrix4(new THREE.Matrix4().compose(new V3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(rx, ry, rz)), new V3(sx, sy, sz)));
    h.computeVertexNormals();
    const c = new THREE.Color(color), a = h.attributes.position.array, b = h.attributes.normal.array;
    for (let i = 0; i < a.length; i++) { this.p.push(a[i]); this.n.push(b[i]); }
    for (let i = 0; i < a.length / 3; i++) this.c.push(c.r, c.g, c.b);
    return this;
  }
  box(c, w, h, d, x, y, z, rx, ry, rz) { return this.add(new THREE.BoxGeometry(w, h, d), c, x, y, z, rx, ry, rz); }
  cyl(c, r1, r2, h, x, y, z, rx, ry, rz, seg = 8) { return this.add(new THREE.CylinderGeometry(r1, r2, h, seg), c, x, y, z, rx, ry, rz); }
  ball(c, r, x, y, z, sx = 1, sy = 1, sz = 1) { return this.add(new THREE.IcosahedronGeometry(r, 1), c, x, y, z, 0, 0, 0, sx, sy, sz); }
  ring(c, r, t, x, y, z, rx, ry, rz, arc = TAU) { return this.add(new THREE.TorusGeometry(r, t, 5, 14, arc), c, x, y, z, rx, ry, rz); }
  geo() {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.p, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(this.n, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(this.c, 3));
    return g;
  }
  mesh(m = MAT) { return new THREE.Mesh(this.geo(), m); }
}

// ---------- armas: a mão fica na origem e a arma cresce para +z ----------
const H = Math.PI / 2;
const pole = (b, c, len, r = .11, from = -1.6) => b.cyl(c, r, r, len, 0, 0, from + len / 2, H);
const SHAPES = {
  none() {},
  staff(b, a, c) { pole(b, a, 7, .15, -3); b.cyl(c, .2, .2, .7, 0, 0, 3.7, H).cyl(c, .2, .2, .7, 0, 0, -2.7, H); },
  triple(b, a, c) { for (let i = 0; i < 3; i++) b.cyl(a, .14, .14, 1.9, 0, 0, -1.8 + i * 2.3, H).ball(c, .16, 0, 0, -.65 + i * 2.3); },
  knife(b, a, c) { b.box(c, .2, .22, .9, 0, 0, 0).box('#c9a24a', .3, .4, .1, 0, 0, .5).box(a, .07, .3, 1.5, 0, 0, 1.3).cyl(a, 0, .16, .5, 0, 0, 2.25, H, 0, 0, 4); },
  katana(b, a, c) { b.box(c, .2, .24, 1.5, 0, 0, -.1).cyl('#c9a24a', .36, .36, .1, 0, 0, .7, H); for (let i = 0; i < 5; i++) b.box(a, .08, .3 - i * .02, .86, 0, .02 * i * i, 1.15 + i * .8, -.05 * i); },
  sword(b, a, c) { b.box(c, .2, .2, 1, 0, 0, 0).box('#c9a24a', .22, 1.3, .2, 0, 0, .6).box(a, .1, .42, 3.2, 0, 0, 2.3).cyl(a, 0, .3, .6, 0, 0, 4.15, H, 0, 0, 4).ball('#c9a24a', .2, 0, 0, -.6); },
  great(b, a, c) { b.box(c, .24, .24, 1.7, 0, 0, -.2).box(c, .3, 1.9, .28, 0, 0, .8).box(a, .16, .72, 4.2, 0, 0, 3.1).box(c, .18, .16, 3.6, 0, 0, 2.8).cyl(a, 0, .5, .9, 0, 0, 5.6, H, 0, 0, 4).ball(c, .28, 0, 0, -1.15); },
  rapier(b, a, c) { b.box('#5a2a2a', .18, .18, .9, 0, 0, 0).ring(c, .38, .07, 0, 0, .45, 0).cyl(a, .02, .08, 4.2, 0, 0, 2.6, H); },
  scimitar(b, a, c) { b.box('#4a2f22', .2, .24, 1.1, 0, 0, 0).box(c, .2, .8, .14, 0, 0, .6); for (let i = 0; i < 6; i++) b.box(a, .09, .4 + i * .07, .72, 0, .06 * i * i * .6, 1 + i * .6, -.12 * i); },
  clock(b, a, c) { SHAPES.sword(b, a, c); b.cyl(a, .75, .75, .16, 0, 0, .9, 0, 0, H, 14).cyl('#fff6dc', .6, .6, .2, 0, 0, .9, 0, 0, H, 14).box('#222', .24, .07, .5, 0, 0, 1.05).box('#222', .24, .35, .07, 0, .15, .9); },
  axe(b, a, c) { pole(b, '#6d4a2a', 4.6, .13, -1.2); b.box(a, .2, .8, .9, 0, .45, 2.9).box(a, .13, .5, 1.6, 0, 1, 2.9).box(c, .15, .16, 1.8, 0, 1.3, 2.9).box(c, .26, .4, .5, 0, -.2, 2.9); },
  hammer(b, a, c) { pole(b, '#6d4a2a', 4.4, .14, -1.2); b.box(a, 1, 2, 1.1, 0, 0, 3.4).box(c, 1.1, .3, 1.2, 0, .8, 3.4).box(c, 1.1, .3, 1.2, 0, -.8, 3.4); },
  club(b, a, c) { b.cyl(a, .5, .16, 3.8, 0, 0, 1.4, H).ring(c, .44, .08, 0, 0, 2.6).ring(c, .5, .08, 0, 0, 3.1); },
  spiked(b, a, c) { SHAPES.club(b, a, c); for (let i = 0; i < 12; i++) { const t = i * 2.4; b.cyl(c, 0, .12, .4, Math.cos(t) * .55, Math.sin(t) * .55, 1.9 + (i % 4) * .4, 0, 0, t - H, 4); } },
  pan(b, a, c) { b.cyl(c, .13, .13, 1.8, 0, 0, .2, H).cyl(a, 1, .85, .3, 0, 0, 2, 0, 0, H, 14).cyl('#1c1c20', .82, .82, .06, -.16, 0, 2, 0, 0, H, 14); },
  shovel(b, a, c) { pole(b, c, 4.6, .12, -1.6); b.box(a, .12, 1.1, 1.4, 0, 0, 3.6).cyl(a, 0, .78, .7, 0, 0, 4.6, H, 0, 0, 4).box(c, .18, .8, .16, 0, 0, -1.6); },
  tongs(b, a, c) { b.box(a, .12, .14, 3, 0, .22, 1, -.12).box(a, .12, .14, 3, 0, -.22, 1, .12).ball(a, .2, 0, 0, 1.6).box(c, .2, .16, .8, 0, .5, 2.8, .4).box(c, .2, .16, .8, 0, -.5, 2.8, -.4); },
  paddle(b, a, c) { pole(b, a, 5, .13, -1.6); b.box(a, .14, 1, 2, 0, 0, 4.1).box(c, .17, 1.02, .3, 0, 0, 3.8); },
  broom(b, a, c) { pole(b, a, 5, .11, -1.6); b.cyl(c, .7, .2, 1.6, 0, 0, 4, H).ring('#c3272b', .28, .08, 0, 0, 3.4); },
  umbrella(b, a, c) { pole(b, '#5d3b1e', 4.4, .09, -1); b.cyl(a, .08, 1.5, 1.1, 0, 0, 3, H, 0, 0, 10).cyl(c, .5, .75, .28, 0, 0, 3.12, H, 0, 0, 10); },
  bricks(b, a, c) { b.box(a, .8, .8, 1.5, 0, 0, .5).box(c, .82, .1, 1.52, 0, .1, .5); },
  shield(b, a, c) { b.box(a, .25, 3.2, 2.2, .1, .2, .8).box(c, .28, 3.2, .35, .1, .2, .8).box(c, .28, .35, 2.2, .1, .5, .8).ball('#c9a24a', .32, .28, .5, .8); },
  round(b, a, c) { b.cyl(c, 1.4, 1.4, .2, .1, 0, .9, 0, 0, H, 16).cyl(a, 1.05, 1.05, .26, .1, 0, .9, 0, 0, H, 16).ball('#e8c860', .35, .22, 0, .9).ring(a, 1.4, .1, .1, 0, .9, 0, H); },
  gauntlet(b, a, c) { b.box(a, 1, 1, 1, 0, -.05, 0).box(c, 1.08, .2, 1.08, 0, .55, 0).box(c, .9, .3, .3, 0, -.3, .55); },
  claws(b, a, c) { b.box(c, .85, .5, .85, 0, .1, 0); for (let i = -1; i < 2; i++) b.cyl(a, 0, .1, 1.7, i * .28, -.1, 1.1, H, 0, 0, 4); },
  nunchaku(b, a, c) { b.cyl(a, .15, .15, 1.6, 0, 0, .3, H).cyl(c, .05, .05, .7, 0, -.15, 1.4, H + .4).cyl(a, .15, .15, 1.6, 0, -.7, 2.2, H + .6); },
  tonfa(b, a, c) { b.box(a, .24, .24, 3, 0, -.3, .5).cyl(c, .12, .12, .7, 0, 0, 0); },
  sickle(b, a, c) { b.cyl(c, .13, .13, 1.9, 0, 0, .2, H).ring(a, .9, .11, 0, .75, 1.35, 0, H, 0, Math.PI * 1.05); },
  scythe(b, a, c) { pole(b, c, 6.4, .13, -2.4); for (let i = 0; i < 6; i++) b.box(a, .1, .62, .75 - i * .1, 0, .3 + i * .52, 3.9 - i * i * .07, .1 * i); b.ball(a, .28, 0, 0, 3.9); },
  whip(b, a, c) { b.cyl(a, .15, .13, 1, 0, 0, 0, H); for (let i = 0; i < 8; i++) b.box(c, .12, .12, .7, Math.sin(i) * .2, -.1 * i, .8 + i * .55, .2); },
  flail(b, a, c) { b.cyl(c, .14, .14, 2.2, 0, 0, .4, H).cyl(a, .06, .06, 1, 0, -.2, 1.9, H + .4).ball(a, .62, 0, -.55, 2.8); for (let i = 0; i < 8; i++) { const t = i * TAU / 8; b.cyl(a, 0, .13, .4, 0, -.55 + Math.cos(t) * .7, 2.8 + Math.sin(t) * .7, t, 0, 0, 4); } },
  chain(b, a, c) { for (let i = 0; i < 8; i++) b.ring(i % 2 ? a : c, .22, .07, 0, -.05 * i, i * .42, i % 2 ? 0 : H, H); b.cyl(a, 0, .3, .8, 0, -.4, 3.6, H, 0, 0, 4); },
  anchor(b, a, c) { pole(b, a, 4, .18, -1); b.ring(c, .4, .1, 0, 0, -1.3, 0, H).box(c, .24, 1.8, .24, 0, 0, .2).ring(a, 1.2, .22, 0, 0, 2, H, 0, H, Math.PI).cyl(a, 0, .4, .8, 0, 1.2, 1.7, -H, 0, 0, 4).cyl(a, 0, .4, .8, 0, -1.2, 1.7, -H, 0, 0, 4); },
  fan(b, a, c) { for (let i = -3; i < 4; i++) b.box(i % 2 ? a : c, .08, .5, 2.4, 0, Math.sin(i * .25) * 1.3, Math.cos(i * .25) * 1.3 + .1, -i * .25); b.ball('#c9a24a', .16, 0, 0, 0); },
  spear(b, a, c) { pole(b, c, 7, .12, -2.6); b.cyl(a, 0, .34, 1.5, 0, 0, 5.1, H, 0, 0, 4).ring('#c3272b', .2, .09, 0, 0, 4.3); },
  lance(b, a, c) { b.cyl(a, .04, .5, 6, 0, 0, 3.4, H).cyl(c, .85, .5, .4, 0, 0, .4, H).cyl(c, .16, .16, 1.6, 0, 0, -.6, H); },
  halberd(b, a, c) { pole(b, c, 6.8, .13, -2.6); b.cyl(a, 0, .28, 1.4, 0, 0, 4.9, H, 0, 0, 4).box(a, .12, 1.1, 1.2, 0, .6, 3.6).box(a, .1, .5, .4, 0, -.4, 3.6); },
  trident(b, a, c) { pole(b, c, 6, .13, -2.4); b.box(a, .2, 1.6, .22, 0, 0, 3.6); for (let i = -1; i < 2; i++) b.cyl(a, 0, .16, 1.7, 0, i * .7, 4.5, H, 0, 0, 5); },
  chakram(b, a, c) { b.ring(a, 1.1, .16, 0, 0, 1.2, 0, H).ring(c, .8, .06, 0, 0, 1.2, 0, H); for (let i = 0; i < 8; i++) { const t = i * TAU / 8; b.cyl(a, 0, .16, .5, 0, Math.cos(t) * 1.35, 1.2 + Math.sin(t) * 1.35, t, 0, 0, 4); } },
  cleaver(b, a, c) { b.box(c, .2, .24, 1.1, 0, 0, 0).box(a, .1, 1.05, 2, 0, .3, 1.6).cyl('#222', .1, .1, .14, 0, .6, 2.35, 0, 0, H); },
  bow(b, a, c) { b.ring(a, 1.7, .13, 0, 0, -.9, 0, -H, -H, Math.PI).box(c, .2, .8, .24, 0, 0, .75).box('#fff', .04, 3.3, .04, 0, 0, -.9); },
};
const wGeo = {};
function weaponMesh(w, skin) {
  const k = w.id + (skin ? '*' : '');
  if (!wGeo[k]) { const b = new Build(), s = skin ? w.skin : w; (SHAPES[w.shape] || SHAPES.sword)(b, s.c1, s.c2); wGeo[k] = b.p.length ? b.geo() : null; }
  return wGeo[k] ? new THREE.Mesh(wGeo[k], DOUBLE) : null;
}
const TWO_HANDS = f => f === 'dupla' || f === 'punhos';

// ---------- personagem ----------
function makeRig(look) {
  const { skin, cloth, trim, pants, hat } = look, root = new THREE.Group(), hips = new THREE.Group();
  root.add(hips); hips.position.y = 2;
  const torso = new THREE.Group(); hips.add(torso);
  const t = new Build().box(cloth, 2, 2, 1.05, 0, 1, 0).box(trim, 2.08, .34, 1.12, 0, .2, 0).box(trim, .3, 1.7, .06, -.28, 1.15, .54, 0, 0, .42).box(trim, .3, 1.7, .06, .28, 1.15, .545, 0, 0, -.42)
    .box(cloth, .75, .3, 1.25, -1.2, 1.9, 0, 0, 0, .25).box(cloth, .75, .3, 1.25, 1.2, 1.9, 0, 0, 0, -.25);
  torso.add(t.mesh());
  const head = new THREE.Group(); head.position.y = 2; torso.add(head);
  const h = new Build().box(skin, 1.2, 1.15, 1.15, 0, .62, 0).box('#1d1a22', .16, .26, .06, -.26, .66, .58).box('#1d1a22', .16, .26, .06, .26, .66, .58).box('#1d1a22', .34, .08, .06, -.26, .92, .58, 0, 0, -.2).box('#1d1a22', .34, .08, .06, .26, .92, .58, 0, 0, .2);
  if (hat === 0) h.box('#2a1f1c', 1.3, .5, 1.28, 0, 1.2, -.05).box('#2a1f1c', 1.3, .8, .3, 0, .8, -.55).box('#2a1f1c', .4, .6, .4, 0, 1.6, -.35).box(trim, 1.26, .2, 1.24, 0, 1, 0);
  if (hat === 1) h.cyl('#d9b878', .1, 1.35, .75, 0, 1.45, 0, 0, 0, 0, 12).cyl(trim, .72, .78, .1, 0, 1.24, 0, 0, 0, 0, 12);
  if (hat === 2) h.box(cloth, 1.36, .55, 1.36, 0, 1.2, 0).box(cloth, 1.7, .2, 1.6, 0, .95, -.15).box('#e0b040', .14, .9, .1, -.4, 1.75, .66, 0, 0, .5).box('#e0b040', .14, .9, .1, .4, 1.75, .66, 0, 0, -.5);
  if (hat === 3) h.box('#b8c0c8', 1.34, .8, 1.32, 0, 1.05, 0).box('#b8c0c8', 1.34, .5, .2, 0, .25, .55).box('#8a9098', .16, .9, .1, 0, .85, .68).box(trim, .2, .7, 1.1, 0, 1.7, -.1);
  head.add(h.mesh());
  const arm = s => { const g = new THREE.Group(); g.rotation.order = 'YXZ'; g.position.set(s * 1.42, 1.75, 0); g.add(new Build().box(cloth, .82, 1.1, .9, 0, -.4, 0).box(skin, .7, 1, .72, 0, -1.4, 0).box(trim, .76, .24, .8, 0, -1.05, 0).mesh()); const w = new THREE.Group(); w.position.set(0, -1.75, 0); g.add(w); g.wrist = w; torso.add(g); return g; };
  const leg = s => { const g = new THREE.Group(); g.position.set(s * .5, 0, 0); g.add(new Build().box(pants, .92, 1.5, .98, 0, -.7, 0).box('#2a2226', .86, .5, 1.12, 0, -1.75, .05).mesh()); hips.add(g); return g; };
  const r = { root, hips, torso, head, aR: arm(-1), aL: arm(1), lR: leg(-1), lL: leg(1), cur: {} };
  r.shadow = new THREE.Mesh(new THREE.CircleGeometry(1.5, 16), new THREE.MeshBasicMaterial({ color: '#2a1a10', transparent: true, opacity: .28, depthWrite: false }));
  r.shadow.rotation.x = -H;
  r.meshes = []; root.traverse(o => o.isMesh && r.meshes.push(o));
  return r;
}
function equipRig(r, w, skin) {
  [r.aR, r.aL].forEach(a => a.wrist.clear());
  const m = weaponMesh(w, skin); if (m) r.aR.wrist.add(m);
  if (m && TWO_HANDS(w.fam)) r.aL.wrist.add(weaponMesh(w, skin));
}
// Poses: rx/ry dos braços, giro do pulso, tronco e pernas. Só dizemos o que muda.
const P0 = { rx: -.25, ry: 0, rz: -.12, w: 0, lx: -.25, ly: 0, lz: .12, lw: 0, ty: 0, tx: 0, hx: 0, a: 0, b: 0, y: 0, roll: 0, pitch: 0 };
const IDLE = {
  punhos: { rx: -1.3, ry: .3, lx: -1.5, ly: -.3, ty: -.25, a: .2, b: -.2 }, curta: { rx: -.8, w: .5, lx: -.6, ty: -.3, a: .2, b: -.25 },
  espada: { rx: -.75, ry: .3, w: -.1, lx: -.75, ly: -.6, ty: -.2, a: .2, b: -.25 }, pesada: { rx: -.55, w: -.7, lx: -.3, ty: -.2, a: .15, b: -.25 },
  haste: { rx: -.6, ry: .2, w: .3, lx: -.95, ly: -.5, ty: -.45, a: .25, b: -.3 }, dupla: { rx: -.8, ry: -.2, w: .4, lx: -.8, ly: .2, lw: .4, a: .2, b: -.2 },
  corrente: { rx: -1, w: .6, lx: -.5, ty: -.3, a: .2, b: -.2 }, exotica: { rx: -.9, w: .5, lx: -.4, ty: -.25, a: .2, b: -.2 },
};
const MOVES = { // [preparação, impacto]
  jabR: [{ rx: -.6, ry: -.2, ty: -.7 }, { rx: -1.65, ry: .15, ty: .7, w: 1.5, lx: -1.2 }], jabL: [{ lx: -.6, ty: .7 }, { lx: -1.65, ly: -.15, ty: -.7, lw: 1.5, rx: -1.2 }],
  hook: [{ rx: -1.4, ry: -1.3, ty: -.9, w: 1.5 }, { rx: -1.5, ry: .9, ty: .9, w: 1.5 }], upper: [{ rx: .5, ty: -.6, y: -.6, a: -.5, b: .4 }, { rx: -2.7, ty: .5, y: .5, w: 1.2 }],
  slR: [{ rx: -1.5, ry: -1.5, w: 1.3, ty: -.8 }, { rx: -1.3, ry: 1.3, w: 1.5, ty: .8 }], slL: [{ rx: -1.3, ry: 1.4, w: 1.4, ty: .8 }, { rx: -1.5, ry: -1.3, w: 1.5, ty: -.7 }],
  chop: [{ rx: -3, w: -.3, lx: -2.7, ly: -.4, tx: -.25 }, { rx: -.8, w: 1.2, lx: -.9, ly: -.5, tx: .45, a: -.5, b: .4 }],
  thr: [{ rx: -.7, ry: -.3, w: .9, ty: -.9 }, { rx: -1.5, ry: .1, w: 1.5, ty: .6, a: -.6, b: .5 }], dbl: [{ rx: -1.6, ry: -1.4, w: 1.4, lx: -1.6, ly: 1.4, lw: 1.4 }, { rx: -1.4, ry: .7, w: 1.5, lx: -1.4, ly: -.7, lw: 1.5, tx: .3 }],
};
const COMBO = { punhos: ['jabR', 'jabL', 'hook', 'upper'], curta: ['slR', 'slL', 'thr', 'chop'], espada: ['slR', 'slL', 'chop', 'slR'], pesada: ['chop', 'slR', 'slL', 'chop'], haste: ['thr', 'slR', 'slL', 'chop'], dupla: ['jabR', 'jabL', 'dbl', 'chop'], corrente: ['slR', 'slL', 'slR', 'chop'], exotica: ['slR', 'thr', 'slL', 'chop'] };

// ---------- cenário ----------
const ARENA = 60;
function makeWorld(scene) {
  const b = new Build(), rnd = (() => { let s = 7; return () => (s = (s * 16807) % 2147483647) / 2147483647; })();
  const dome = new THREE.Mesh(new THREE.SphereGeometry(420, 24, 12), new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, fog: false,
    vertexShader: 'varying float h;void main(){h=normalize(position).y;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: 'varying float h;void main(){vec3 a=vec3(1.,.83,.6),b=vec3(.96,.55,.42),c=vec3(.27,.5,.64);gl_FragColor=vec4(h<.14?mix(a,b,clamp(h/.14,0.,1.)):mix(b,c,clamp((h-.14)/.4,0.,1.)),1.);}' }));
  scene.add(dome); scene.fog = new THREE.Fog('#f6b98a', 90, 330);
  const sun = new THREE.Mesh(new THREE.CircleGeometry(30, 32), new THREE.MeshBasicMaterial({ color: '#fff1cf', fog: false })); sun.position.set(70, 62, -385); sun.lookAt(0, 0, 0); scene.add(sun);
  // chão
  b.cyl('#7f9a4a', 190, 170, 8, 0, -4.3, 0, 0, 0, 0, 40).cyl('#d9bd88', ARENA + 2, ARENA + 2, .6, 0, -.28, 0, 0, 0, 0, 48).cyl('#c9a970', ARENA - 12, ARENA - 12, .1, 0, .02, 0, 0, 0, 0, 48).cyl('#d9bd88', ARENA - 13, ARENA - 13, .1, 0, .04, 0, 0, 0, 0, 48);
  b.cyl('#c3272b', 12, 12, .1, 0, .05, 0, 0, 0, 0, 32).cyl('#e8d2a0', 10.8, 10.8, .1, 0, .07, 0, 0, 0, 0, 32);
  b.box('#a89a88', 44, .6, 48, 0, -.22, 78);
  for (let x = -5; x < 5; x++) for (let z = 0; z < 11; z++) b.box(['#b8aa96', '#a4957f', '#c2b5a2'][Math.floor(rnd() * 3)], 4.1, .1, 4.1, x * 4.35 + 2.2, .06, 57 + z * 4.35);
  // muro da arena com lanternas
  for (let i = 0; i < 60; i++) { const a = i / 60 * TAU, x = Math.sin(a) * (ARENA + 3), z = Math.cos(a) * (ARENA + 3); if (z > 54) continue; b.box('#efe2c8', 6.8, 4, 1.4, x, 2, z, 0, a).box('#3d4654', 7, .6, 2.6, x, 4.2, z, 0, a); if (i % 5 === 0) b.box('#6b5a4a', 1, 6.5, 1, x * .985, 3.2, z * .985).box('#ffd98a', 1.5, 1.5, 1.5, x * .985, 7, z * .985).cyl('#3d4654', .2, 1.7, 1, x * .985, 8.2, z * .985, 0, H / 2, 0, 4); }
  const torii = (x, z, s, ry = 0) => { const c = Math.cos(ry), q = Math.sin(ry); for (const i of [-1, 1]) b.cyl('#c3272b', .7 * s, .8 * s, 13 * s, x + c * i * 7 * s, 6.5 * s, z - q * i * 7 * s); b.box('#c3272b', 19 * s, 1.1 * s, 1.2 * s, x, 10.3 * s, z, 0, ry).box('#c3272b', 20 * s, 1.2 * s, 1.6 * s, x, 13 * s, z, 0, ry).box('#2a2226', 22 * s, .8 * s, 2.2 * s, x, 14 * s, z, 0, ry); };
  torii(0, 62, 1.15); torii(0, 101, .9);
  // castelo misto: torres de pedra com telhados japoneses
  const roof = (c, w, y, x, z, h = 4) => b.cyl(c, w * .42, w * .86, h, x, y, z, 0, H / 2, 0, 4).cyl(c, w * .8, w * .92, .7, x, y - h / 2, z, 0, H / 2, 0, 4);
  const cast = (x, z, s) => { b.cyl('#8f8779', 20 * s, 25 * s, 16 * s, x, 8 * s, z, 0, H / 2, 0, 4); let y = 16 * s, w = 24 * s; for (let i = 0; i < 4; i++) { b.box('#f4ead6', w, 9 * s, w, x, y + 4.5 * s, z); for (let k = -1; k < 2; k++) b.box('#4a3b38', 2 * s, 3 * s, .4, x + k * w * .28, y + 5 * s, z + w / 2 + .1); roof('#35566a', w, y + 10.5 * s, x, z, 4 * s); y += 11 * s; w *= .78; } b.cyl('#e0b040', .1, .7 * s, 5 * s, x, y + 3 * s, z); for (const i of [-1, 1]) { b.cyl('#a59c8c', 6 * s, 7 * s, 34 * s, x + i * 30 * s, 17 * s, z + 8 * s, 0, 0, 0, 10).cyl('#9a3230', .3, 8 * s, 11 * s, x + i * 30 * s, 39 * s, z + 8 * s, 0, 0, 0, 10); } b.box('#a59c8c', 60 * s, 15 * s, 5 * s, x, 7.5 * s, z + 12 * s); for (let i = -8; i < 9; i++) b.box('#a59c8c', 2 * s, 3 * s, 5 * s, x + i * 3.6 * s, 16 * s, z + 12 * s); };
  cast(-18, -128, 1.15);
  const house = (x, z, ry, c) => { const g = (w, h, d, y, col, oz = 0) => b.box(col, w, h, d, x + Math.sin(ry) * oz, y, z + Math.cos(ry) * oz, 0, ry); g(15, 1.4, 12, .7, '#8f8779'); g(13, 7, 10, 4.8, '#f2e6cc'); g(13.3, .6, 10.3, 5, '#5d3b2a'); g(4, 5, .5, 3.9, '#5d3b2a', 5.1); g(3.2, 4.4, .6, 3.7, '#f7d38c', 5.15); b.cyl(c, 5, 12, 5, x, 10.6, z, 0, ry + H / 2, 0, 4).cyl(c, 12.2, 12.6, .6, x, 8.1, z, 0, ry + H / 2, 0, 4); };
  for (let i = 0; i < 13; i++) { const a = .62 + i / 13 * (TAU - .9); if (Math.abs(a - Math.PI) < .45) continue; const r = 86 + rnd() * 10; house(Math.sin(a) * r, Math.cos(a) * r, a + Math.PI, ['#35566a', '#8a3a30', '#4a5a48'][i % 3]); }
  house(0, 122, Math.PI, '#8a3a30'); house(-30, 90, Math.PI / 2, '#35566a'); house(31, 92, -Math.PI / 2, '#4a5a48');
  const tree = (x, z, s, pink) => { b.cyl('#5d3f30', .6 * s, 1 * s, 8 * s, x, 4 * s, z, .06, 0, .08, 6); for (let i = 0; i < 5; i++) b.ball(pink ? ['#f7b8c8', '#f39ab4', '#fbd0da'][i % 3] : ['#5f8a3c', '#78a048', '#4d7836'][i % 3], (2.6 + rnd() * 1.5) * s, x + (rnd() - .5) * 6 * s, (8 + rnd() * 3) * s, z + (rnd() - .5) * 6 * s, 1, .75, 1); };
  for (let i = 0; i < 40; i++) { const a = .5 + rnd() * (TAU - 1), r = i < 14 ? 69 + rnd() * 6 : 105 + rnd() * 60, x = Math.sin(a) * r, z = Math.cos(a) * r; if (z < -80 && Math.abs(x + 18) < 48) continue; tree(x, z, .9 + rnd() * .7, i % 3 !== 1); }
  for (const i of [-1, 1]) { tree(i * 25, 70, 1.1, true); b.box('#8a5a30', .5, 9, .5, i * 9, 4.5, 60).box(i < 0 ? '#c3272b' : '#2f5f7a', 3, 6, .15, i * 10.8, 5.6, 60); }
  for (let i = 0; i < 16; i++) { const a = Math.PI * .5 + i / 15 * Math.PI, r = 230 + rnd() * 40; b.cyl(['#a56a5c', '#b87a64', '#8f6064'][i % 3], 0, 50 + rnd() * 25, 50 + rnd() * 50, Math.sin(a) * r, 18, Math.cos(a) * r, 0, rnd() * 3, 0, 6); }
  scene.add(b.mesh());
  scene.add(new THREE.HemisphereLight('#ffe9d0', '#8a7a68', .62)); const L = new THREE.DirectionalLight('#ffe0b0', .46); L.position.set(40, 80, 50); scene.add(L);
  // pétalas ao vento
  const pg = new THREE.BufferGeometry(), pp = []; for (let i = 0; i < 160; i++) pp.push((rnd() - .5) * 130, rnd() * 30, (rnd() - .5) * 170); pg.setAttribute('position', new THREE.Float32BufferAttribute(pp, 3));
  const petals = new THREE.Points(pg, new THREE.PointsMaterial({ color: '#ffc4d2', size: .32 })); petals.frustumCulled = false; scene.add(petals);
  return { petals };
}
const inWorld = (x, z) => Math.hypot(x, z) < ARENA || (Math.abs(x) < 20 && z > 40 && z < 98);
const isSafe = z => z > 62;
