// Arte: tudo é geometria simples juntada em poucas malhas, para rodar bem em celular fraco.
const V3 = THREE.Vector3, TAU = Math.PI * 2;
const MAT = new THREE.MeshLambertMaterial({ vertexColors: true });
const ramp = new THREE.DataTexture(new Uint8Array([120, 190, 255]), 3, 1, THREE.LuminanceFormat); ramp.minFilter = ramp.magFilter = THREE.NearestFilter; ramp.needsUpdate = true;
const TOON = new THREE.MeshToonMaterial({ vertexColors: true, gradientMap: ramp }), DOUBLE = new THREE.MeshToonMaterial({ vertexColors: true, gradientMap: ramp, side: THREE.DoubleSide });
// contorno: a mesma malha virada do avesso e um pouco inflada
const OUTM = new THREE.ShaderMaterial({ side: THREE.BackSide, vertexShader: 'attribute vec3 on;void main(){gl_Position=projectionMatrix*modelViewMatrix*vec4(position+on*.075,1.);}', fragmentShader: 'void main(){gl_FragColor=vec4(.13,.08,.08,1.);}' });
function inked(geo, mat) { const m = new THREE.Mesh(geo, mat), o = new THREE.Mesh(geo, OUTM); o.userData.out = 1; m.castShadow = true; m.add(o); return m; }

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
  geo(ink) {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.p, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(this.n, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(this.c, 3));
    if (ink) { // normais suavizadas por ponto, para o contorno não abrir nas quinas
      const M = {}, k = i => `${this.p[i].toFixed(2)},${this.p[i + 1].toFixed(2)},${this.p[i + 2].toFixed(2)}`, on = [];
      for (let i = 0; i < this.p.length; i += 3) { const a = M[k(i)] = M[k(i)] || [0, 0, 0]; for (let j = 0; j < 3; j++) a[j] += this.n[i + j]; }
      for (let i = 0; i < this.p.length; i += 3) { const a = M[k(i)], l = Math.hypot(...a) || 1; on.push(a[0] / l, a[1] / l, a[2] / l); }
      g.setAttribute('on', new THREE.Float32BufferAttribute(on, 3));
    }
    return g;
  }
  inked() { return inked(this.geo(true), TOON); }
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
  if (!wGeo[k]) { const b = new Build(), s = skin ? w.skin : w; (SHAPES[w.shape] || SHAPES.sword)(b, s.c1, s.c2); wGeo[k] = b.p.length ? b.geo(true) : null; }
  return wGeo[k] ? inked(wGeo[k], DOUBLE) : null;
}
const TWO_HANDS = f => f === 'dupla' || f === 'punhos';

// ---------- personagem: braços com cotovelo, pernas com joelho ----------
function makeRig(look) {
  const { skin, cloth, trim, pants, hat } = look, root = new THREE.Group(), hips = new THREE.Group(), dark = '#1d1a22';
  root.add(hips); hips.position.y = 2;
  hips.add(new Build().box(pants, 1.9, .5, 1.04, 0, -.02, 0).box(cloth, .9, 1.05, .14, 0, -.5, .56, -.06).box(trim, .92, .14, .16, 0, -.95, .585, -.06).box(cloth, .9, .95, .14, 0, -.45, -.56, .06).inked());
  const torso = new THREE.Group(); hips.add(torso);
  const t = new Build().box(cloth, 2, 1.95, 1.05, 0, 1.02, 0).box(trim, 2.1, .4, 1.14, 0, .28, 0).box('#f4ead6', .55, .8, .06, 0, 1.55, .52).box(trim, .24, 1.75, .07, -.27, 1.2, .55, 0, 0, .4).box(trim, .24, 1.75, .07, .27, 1.2, .555, 0, 0, -.4)
    .box(trim, .5, .4, .3, .2, .28, -.66).box(trim, .2, .8, .1, .05, -.1, -.68, .1, 0, .15).box(trim, .2, .7, .1, .38, -.08, -.68, .1, 0, -.15);
  if (hat === 2 || hat === 3) t.box(hat === 3 ? '#b8c0c8' : '#7a2c2c', 1.7, 1.05, .16, 0, 1.3, .58).box('#e0b040', 1.72, .12, .2, 0, 1.0, .58).box('#e0b040', 1.72, .12, .2, 0, 1.5, .58);
  else t.box('#5d3b2a', .22, .24, 2.6, -1.12, .2, -.3, -.35).cyl('#e0b040', .2, .2, .12, -1.12, .55, .72, H - .35);
  torso.add(t.inked());
  const head = new THREE.Group(); head.position.y = 2; torso.add(head);
  const h = new Build().box(skin, 1.24, 1.15, 1.16, 0, .64, 0).box(skin, .2, .18, .1, 0, .5, .6);
  for (const i of [-1, 1]) h.box('#ffffff', .32, .3, .05, i * .29, .68, .58).box(dark, .16, .26, .06, i * .25, .67, .59).box(dark, .38, .1, .08, i * .29, .93, .59, 0, 0, i * .22).box(skin, .1, .3, .3, i * .66, .6, 0);
  h.box('#8a4a3a', .32, .07, .05, 0, .28, .59);
  const hair = '#2a1f1c';
  if (hat === 0) { h.box(hair, 1.34, .42, 1.3, 0, 1.26, -.04).box(hair, 1.34, .9, .32, 0, .82, -.56).box(trim, 1.3, .2, 1.24, 0, 1.03, .01).box(trim, .12, .7, .06, .5, .72, -.76, .25, 0, .3).box(trim, .12, .6, .06, .3, .72, -.76, .25, 0, -.1).box(hair, .42, .7, .42, 0, 1.72, -.3, -.3).box(trim, .46, .14, .46, 0, 1.52, -.28, -.3); for (let i = -2; i < 3; i++) h.cyl(hair, 0, .2, .5, i * .26, 1.08, .6, Math.PI - .5, 0, i * .12, 4); }
  if (hat === 1) h.cyl('#d9b878', .08, 1.5, .8, 0, 1.45, 0, 0, 0, 0, 14).cyl('#b8924e', 1.5, 1.5, .08, 0, 1.06, 0, 0, 0, 0, 14).cyl(trim, .76, .84, .12, 0, 1.4, 0, 0, 0, 0, 14).box(trim, .07, .9, .07, -.62, .5, .3).box(trim, .07, .9, .07, .62, .5, .3);
  if (hat === 2) { h.box(cloth, 1.4, .55, 1.38, 0, 1.24, 0).cyl(cloth, .5, .75, .35, 0, 1.62, 0, 0, Math.PI / 4, 0, 4); for (let i = 0; i < 3; i++) h.box(i % 2 ? trim : cloth, 1.66 + i * .14, .2, .8, 0, .98 - i * .2, -.42 - i * .06); h.box('#e0b040', .13, 1, .1, -.42, 1.95, .68, 0, 0, .5).box('#e0b040', .13, 1, .1, .42, 1.95, .68, 0, 0, -.5).ball('#e0b040', .2, 0, 1.5, .72).box('#8a2a2a', 1.1, .4, .12, 0, .3, .62); }
  if (hat === 3) { h.box('#b8c0c8', 1.38, .75, 1.34, 0, 1.16, 0).box('#9aa2aa', 1.4, .5, .22, 0, .28, .56).box('#8a9098', .16, 1, .12, 0, .85, .7).box('#b8c0c8', .14, .9, 1.2, -.68, .6, 0).box('#b8c0c8', .14, .9, 1.2, .68, .6, 0); for (let i = 0; i < 5; i++) h.box(trim, .22, .5, .34, 0, 1.75 - i * i * .06, .4 - i * .32, -.2 * i); }
  if (hat === 4) { h.box(hair, 1.34, .5, 1.3, 0, 1.26, -.04).box(hair, 1.34, .9, .32, 0, .82, -.56).box('#fbf6ea', 1.3, 1.1, .16, 0, .62, .64).cyl('#fbf6ea', 0, .3, .7, -.45, 1.5, .55, 0, 0, .2, 4).cyl('#fbf6ea', 0, .3, .7, .45, 1.5, .55, 0, 0, -.2, 4).cyl('#fbf6ea', .08, .32, .5, 0, .45, .85, H, 0, 0, 5).ball(dark, .1, 0, .46, 1.1); for (const i of [-1, 1]) h.box(trim, .36, .1, .06, i * .3, .8, .74, 0, 0, i * .35).box(trim, .3, .07, .06, i * .42, .42, .74, 0, 0, -i * .3).box(trim, .12, .3, .06, i * .45, 1.42, .68); }
  if (hat === 5) { h.box(cloth, 1.38, .62, 1.34, 0, 1.12, 0).box(cloth, 1.38, .62, 1.34, 0, .26, 0).box(cloth, 1.38, .5, .5, 0, .7, -.44).box('#c8d0d6', .9, .3, .1, 0, 1.06, .7).box(trim, 1.42, .16, 1.38, 0, 1.06, 0).box(trim, .16, .9, .08, .2, .6, -.76, .3, 0, .25).box(trim, .16, .8, .08, -.1, .6, -.76, .3, 0, -.1); }
  head.add(h.inked());
  const arm = s => {
    const g = new THREE.Group(), e = new THREE.Group(), w = new THREE.Group(), pad = hat === 2 || hat === 3;
    g.rotation.order = 'YXZ'; g.position.set(s * 1.4, 1.75, 0);
    const u = new Build().box(cloth, .84, 1.15, .92, 0, -.38, 0); if (pad) for (let i = 0; i < 3; i++) u.box(i % 2 ? trim : hat === 3 ? '#b8c0c8' : '#7a2c2c', 1.1 - i * .05, .28, 1.14, s * .08, .2 - i * .27, 0, 0, 0, -s * .18); else u.box(trim, .88, .14, .96, 0, -.85, 0);
    g.add(u.inked()); e.position.y = -.92; g.add(e);
    e.add(new Build().box(skin, .64, .7, .68, 0, -.3, 0).box(trim, .74, .5, .78, 0, -.38, 0).box(skin, .7, .46, .74, 0, -.82, 0).inked());
    w.position.y = -.84; e.add(w); g.wrist = w; g.elbow = e; torso.add(g); return g;
  };
  const leg = s => {
    const g = new THREE.Group(), k = new THREE.Group(); g.position.set(s * .5, 0, 0); g.add(new Build().box(pants, .94, 1.1, 1, 0, -.48, 0).inked());
    k.position.y = -.95; g.add(k); k.add(new Build().box(pants, .84, .7, .88, 0, -.22, 0).box(trim, .88, .12, .92, 0, -.5, 0).box('#3a2c28', .86, .52, .9, 0, -.76, 0).box('#3a2c28', .86, .26, .5, 0, -.9, .5).inked()); g.knee = k; hips.add(g); return g;
  };
  const r = { root, hips, torso, head, aR: arm(-1), aL: arm(1), lR: leg(-1), lL: leg(1), cur: {} };
  if (look.scarf) { r.scarf = [-1, 1].map(i => { const g = new THREE.Group(), g2 = new THREE.Group(); g.position.set(i * .3, 1.95, -.55); g.add(new Build().box(trim, .42, 1.15, .1, 0, -.5, 0).inked(), g2); g2.position.y = -1.05; g2.add(new Build().box(trim, .4, 1.1, .1, 0, -.5, 0).box('#f2b632', .4, .14, .12, 0, -.95, 0).inked()); g.tip = g2; torso.add(g); return g; }); torso.add(new Build().box(trim, 1.5, .42, 1.3, 0, 2, 0).inked()); }
  r.shadow = new THREE.Mesh(new THREE.CircleGeometry(1.5, 16), new THREE.MeshBasicMaterial({ color: '#2a1a10', transparent: true, opacity: .3, depthWrite: false }));
  r.shadow.rotation.x = -H;
  return r;
}
function equipRig(r, w, skin) {
  [r.aR, r.aL].forEach(a => a.wrist.clear());
  const m = weaponMesh(w, skin); if (m) r.aR.wrist.add(m);
  if (m && TWO_HANDS(w.fam)) r.aL.wrist.add(weaponMesh(w, skin));
}
// Poses: rx/ry dos braços, giro do pulso, tronco e pernas. Só dizemos o que muda.
const P0 = { rx: -.25, ry: 0, rz: -.12, w: 0, lx: -.25, ly: 0, lz: .12, lw: 0, ty: 0, tx: 0, hx: 0, a: 0, b: 0, y: 0, roll: 0, pitch: 0, er: .4, el: .4, ka: .12, kb: .12 };
const IDLE = {
  punhos: { rx: -.65, ry: .25, er: 1.7, lx: -.95, ly: -.25, el: 1.5, ty: -.3, a: .25, b: -.3, ka: .35, kb: .3 }, curta: { rx: -.35, w: .3, er: 1, lx: -.5, el: 1.2, ty: -.35, a: .25, b: -.3, ka: .3, kb: .25 },
  espada: { rx: -.45, ry: .4, w: -.2, er: .8, lx: -.6, ly: -.75, el: .7, ty: -.2, a: .25, b: -.3, ka: .25, kb: .2 }, pesada: { rx: -.25, w: -.8, er: 1, lx: -.2, el: .5, ty: -.25, a: .2, b: -.3, ka: .25, kb: .2 },
  haste: { rx: -.35, ry: .2, w: .2, er: .7, lx: -.75, ly: -.55, el: .6, ty: -.5, a: .3, b: -.35, ka: .3, kb: .25 }, dupla: { rx: -.4, ry: -.25, w: .2, er: 1.1, lx: -.4, ly: .25, lw: .2, el: 1.1, a: .25, b: -.25, ka: .3, kb: .25 },
  corrente: { rx: -.7, w: .4, er: 1, lx: -.4, el: .9, ty: -.35, a: .25, b: -.25, ka: .25, kb: .2 }, exotica: { rx: -.5, w: .3, er: .9, lx: -.3, el: .7, ty: -.3, a: .25, b: -.25, ka: .25, kb: .2 },
};
// postura e ordem de golpes próprias de quem usa a variação da arma
const IDLE2 = { punhos: { rx: -.2, er: 1.9, lx: -1.5, el: .3, ty: .35 }, curta: { rx: -1.4, ry: .5, w: -.5, ty: .3 }, espada: { rx: -2.5, ry: .3, w: .9, er: .5, lx: -1.2, ty: .25 }, pesada: { rx: -2.3, w: -.9, er: 1.2, lx: -.6 }, haste: { rx: -2.6, ry: .2, w: .2, er: .3, lx: -1, ty: .3 }, dupla: { rx: -1.5, ry: -.7, lx: -.2, ly: .6, ty: .3 }, corrente: { rx: -2.4, w: .3, er: .4, lx: -1 }, exotica: { rx: -1.5, ry: .5, er: .5, lx: -.1, ty: .4 } };
const COMBO2 = { punhos: ['hook', 'jabL', 'jabR', 'dbl'], curta: ['thr', 'slL', 'slR', 'upper'], espada: ['slL', 'upper', 'slR', 'chop'], pesada: ['slL', 'slR', 'thr', 'chop'], haste: ['slL', 'thr', 'thr', 'slR'], dupla: ['dbl', 'jabR', 'jabL', 'dbl'], corrente: ['chop', 'slR', 'slL', 'upper'], exotica: ['thr', 'slL', 'slR', 'chop'] };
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
  const b = new Build(), glow = new Build(), rnd = (() => { let s = 7; return () => (s = (s * 16807) % 2147483647) / 2147483647; })();
  const dome = new THREE.Mesh(new THREE.SphereGeometry(420, 24, 12), new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, fog: false,
    vertexShader: 'varying float h;void main(){h=normalize(position).y;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: 'varying float h;void main(){vec3 a=vec3(1.,.83,.6),b=vec3(.96,.55,.42),c=vec3(.27,.5,.64);gl_FragColor=vec4(h<.14?mix(a,b,clamp(h/.14,0.,1.)):mix(b,c,clamp((h-.14)/.4,0.,1.)),1.);}' }));
  scene.add(dome); scene.fog = new THREE.Fog('#f6b98a', 90, 330);
  const sun = new THREE.Mesh(new THREE.CircleGeometry(30, 32), new THREE.MeshBasicMaterial({ color: '#fff1cf', fog: false })); sun.position.set(70, 62, -385); sun.lookAt(0, 0, 0); scene.add(sun);
  // chão
  b.cyl('#7f9a4a', 190, 170, 8, 0, -4.3, 0, 0, 0, 0, 40).cyl('#d9bd88', ARENA + 2, ARENA + 2, .6, 0, -.28, 0, 0, 0, 0, 48);
  // areia da arena pintada em textura: ondas de jardim zen, brasão e marcas de luta
  const cv = document.createElement('canvas'), q = cv.getContext('2d'); cv.width = cv.height = 1024; q.fillStyle = '#dcbf8c'; q.fillRect(0, 0, 1024, 1024);
  for (let i = 0; i < 9000; i++) { q.fillStyle = rnd() < .5 ? '#c9a97033' : '#f3deb233'; q.fillRect(rnd() * 1024, rnd() * 1024, 2 + rnd() * 4, 2 + rnd() * 3); }
  q.translate(512, 512); q.lineWidth = 2.5; for (let r = 150; r < 505; r += 11) { q.strokeStyle = r % 2 ? '#b8935a66' : '#fff0c855'; q.beginPath(); for (let a = 0; a <= 180; a++) { const t = a / 180 * TAU, R = r + Math.sin(t * 12) * 5; q[a ? 'lineTo' : 'moveTo'](Math.cos(t) * R, Math.sin(t) * R); } q.stroke(); }
  q.strokeStyle = '#c3272b'; q.lineWidth = 11; q.beginPath(); q.arc(0, 0, 108, 0, TAU); q.stroke(); q.lineWidth = 3; q.beginPath(); q.arc(0, 0, 122, 0, TAU); q.stroke(); q.fillStyle = '#c3272bcc';
  for (let i = 0; i < 5; i++) { q.save(); q.rotate(i * TAU / 5); q.beginPath(); q.moveTo(0, -12); q.bezierCurveTo(-46, -40, -34, -92, -8, -88); q.lineTo(0, -76); q.lineTo(8, -88); q.bezierCurveTo(34, -92, 46, -40, 0, -12); q.fill(); q.restore(); }
  for (let i = 0; i < 26; i++) { q.save(); q.rotate(rnd() * TAU); q.translate(150 + rnd() * 330, 0); q.rotate(rnd() * 3); q.strokeStyle = '#a27c4888'; q.lineWidth = 3 + rnd() * 3; q.beginPath(); q.arc(0, 0, 20 + rnd() * 24, 0, 1.6); q.stroke(); q.restore(); }
  const tx = new THREE.CanvasTexture(cv); tx.anisotropy = 4; const sand = new THREE.Mesh(new THREE.CircleGeometry(ARENA + 2, 56), new THREE.MeshLambertMaterial({ map: tx })); sand.rotation.x = -H; sand.position.y = .05; sand.receiveShadow = true; scene.add(sand);
  b.box('#a89a88', 44, .6, 48, 0, -.22, 78);
  for (let x = -5; x < 5; x++) for (let z = 0; z < 11; z++) b.box(['#b8aa96', '#a4957f', '#c2b5a2'][Math.floor(rnd() * 3)], 4.1, .1, 4.1, x * 4.35 + 2.2, .06, 57 + z * 4.35);
  // muro da arena com lanternas
  for (let i = 0; i < 60; i++) { const a = i / 60 * TAU, x = Math.sin(a) * (ARENA + 3), z = Math.cos(a) * (ARENA + 3); if (z > 54) continue; b.box('#efe2c8', 6.8, 4, 1.4, x, 2, z, 0, a).box('#3d4654', 7, .6, 2.6, x, 4.2, z, 0, a); if (i % 5 === 0) b.box('#6b5a4a', 1, 6.5, 1, x * .985, 3.2, z * .985).cyl('#3d4654', .2, 1.7, 1, x * .985, 8.2, z * .985, 0, H / 2, 0, 4), glow.box('#ffdf8e', 1.5, 1.5, 1.5, x * .985, 7, z * .985); }
  const torii = (x, z, s, ry = 0) => { const c = Math.cos(ry), q = Math.sin(ry); for (const i of [-1, 1]) b.cyl('#c3272b', .7 * s, .8 * s, 13 * s, x + c * i * 7 * s, 6.5 * s, z - q * i * 7 * s); b.box('#c3272b', 19 * s, 1.1 * s, 1.2 * s, x, 10.3 * s, z, 0, ry).box('#c3272b', 20 * s, 1.2 * s, 1.6 * s, x, 13 * s, z, 0, ry).box('#2a2226', 22 * s, .8 * s, 2.2 * s, x, 14 * s, z, 0, ry); };
  torii(0, 62, 1.15); torii(0, 101, .9);
  // castelo misto: torres de pedra com telhados japoneses
  const roof = (c, w, y, x, z, h = 4) => b.cyl(c, w * .42, w * .86, h, x, y, z, 0, H / 2, 0, 4).cyl(c, w * .8, w * .92, .7, x, y - h / 2, z, 0, H / 2, 0, 4);
  const cast = (x, z, s) => { b.cyl('#8f8779', 20 * s, 25 * s, 16 * s, x, 8 * s, z, 0, H / 2, 0, 4); let y = 16 * s, w = 24 * s; for (let i = 0; i < 4; i++) { b.box('#f4ead6', w, 9 * s, w, x, y + 4.5 * s, z); for (let k = -1; k < 2; k++) glow.box(k || i % 2 ? '#ffd27a' : '#5a4038', 2 * s, 3 * s, .4, x + k * w * .28, y + 5 * s, z + w / 2 + .1); roof('#35566a', w, y + 10.5 * s, x, z, 4 * s); y += 11 * s; w *= .78; } b.cyl('#e0b040', .1, .7 * s, 5 * s, x, y + 3 * s, z); for (const i of [-1, 1]) { b.cyl('#a59c8c', 6 * s, 7 * s, 34 * s, x + i * 30 * s, 17 * s, z + 8 * s, 0, 0, 0, 10).cyl('#9a3230', .3, 8 * s, 11 * s, x + i * 30 * s, 39 * s, z + 8 * s, 0, 0, 0, 10); } b.box('#a59c8c', 60 * s, 15 * s, 5 * s, x, 7.5 * s, z + 12 * s); for (let i = -8; i < 9; i++) b.box('#a59c8c', 2 * s, 3 * s, 5 * s, x + i * 3.6 * s, 16 * s, z + 12 * s); };
  cast(-18, -128, 1.15);
  const house = (x, z, ry, c) => { const g = (w, h, d, y, col, oz = 0) => b.box(col, w, h, d, x + Math.sin(ry) * oz, y, z + Math.cos(ry) * oz, 0, ry); g(15, 1.4, 12, .7, '#8f8779'); g(13, 7, 10, 4.8, '#f2e6cc'); g(13.3, .6, 10.3, 5, '#5d3b2a'); g(4, 5, .5, 3.9, '#5d3b2a', 5.1); glow.box('#ffd88a', 3.2, 4.4, .6, x + Math.sin(ry) * 5.15, 3.7, z + Math.cos(ry) * 5.15, 0, ry); for (const o of [-4.6, 4.6]) glow.box('#ffcf78', 1.9, 1.9, .5, x + Math.sin(ry) * 5 + Math.cos(ry) * o, 5.4, z + Math.cos(ry) * 5 - Math.sin(ry) * o, 0, ry); b.cyl(c, 5, 12, 5, x, 10.6, z, 0, ry + H / 2, 0, 4).cyl(c, 12.2, 12.6, .6, x, 8.1, z, 0, ry + H / 2, 0, 4); };
  for (let i = 0; i < 13; i++) { const a = .62 + i / 13 * (TAU - .9); if (Math.abs(a - Math.PI) < .45) continue; const r = 86 + rnd() * 10; house(Math.sin(a) * r, Math.cos(a) * r, a + Math.PI, ['#35566a', '#8a3a30', '#4a5a48'][i % 3]); }
  house(0, 122, Math.PI, '#8a3a30'); house(-30, 90, Math.PI / 2, '#35566a'); house(31, 92, -Math.PI / 2, '#4a5a48');
  const tree = (x, z, s, pink) => { b.cyl('#5d3f30', .6 * s, 1 * s, 8 * s, x, 4 * s, z, .06, 0, .08, 6); for (let i = 0; i < 5; i++) b.ball(pink ? ['#f7b8c8', '#f39ab4', '#fbd0da'][i % 3] : ['#5f8a3c', '#78a048', '#4d7836'][i % 3], (2.6 + rnd() * 1.5) * s, x + (rnd() - .5) * 6 * s, (8 + rnd() * 3) * s, z + (rnd() - .5) * 6 * s, 1, .75, 1); };
  for (let i = 0; i < 40; i++) { const a = .5 + rnd() * (TAU - 1), r = i < 14 ? 69 + rnd() * 6 : 105 + rnd() * 60, x = Math.sin(a) * r, z = Math.cos(a) * r; if ((z < -80 && Math.abs(x + 18) < 48) || (r < 80 && Math.abs(Math.cos(a)) < .5)) continue; tree(x, z, .9 + rnd() * .7, i % 3 !== 1); }
  for (const i of [-1, 1]) { tree(i * 25, 70, 1.1, true); b.box('#8a5a30', .5, 9, .5, i * 9, 4.5, 60).box(i < 0 ? '#c3272b' : '#2f5f7a', 3, 6, .15, i * 10.8, 5.6, 60); }
  for (let i = 0; i < 16; i++) { const a = Math.PI * .5 + i / 15 * Math.PI, r = 230 + rnd() * 40; b.cyl(['#a56a5c', '#b87a64', '#8f6064'][i % 3], 0, 50 + rnd() * 25, 50 + rnd() * 50, Math.sin(a) * r, 18, Math.cos(a) * r, 0, rnd() * 3, 0, 6); }
  // arquibancadas nos dois lados
  const seats = [];
  for (const sd of [-1, 1]) for (let j = 0; j < 3; j++) for (let i = 0; i < 13; i++) { const a = sd * (1.08 + i / 12 * .98), r = 68 + j * 3.4; b.box(['#a5743f', '#8f6234', '#b58550'][(i + j) % 3], 7 + j * .4, 2 + j * 2, 3.3, Math.sin(a) * r, 3 + j, Math.cos(a) * r, 0, a); for (let k = -1; k < 2; k++) if (rnd() < .82) seats.push([Math.sin(a + k * .032) * r, 4 + j * 2, Math.cos(a + k * .032) * r, a + Math.PI, rnd() * TAU]); }
  const colr = ['#c3272b', '#f2b632', '#4a90a0', '#f4ead6', '#7a5aa0', '#5f9a50', '#e07a5a'], CN = seats.length;
  const cb = new THREE.InstancedMesh(new Build().box('#ffffff', 1.3, 1.7, .9, 0, .85, 0).box('#e8e0d8', .4, 1.1, .5, -.8, 1.2, .1, -.4).box('#e8e0d8', .4, 1.1, .5, .8, 1.2, .1, -.4).geo(), MAT, CN), ch = new THREE.InstancedMesh(new Build().box('#e7b98f', .95, .9, .9, 0, 2.2, 0).box('#2a1f1c', 1.02, .4, .98, 0, 2.6, -.03).geo(), MAT.clone(), CN), O = new THREE.Object3D();
  seats.forEach((s, i) => cb.setColorAt(i, new THREE.Color(colr[Math.floor(rnd() * 7)]))); cb.frustumCulled = ch.frustumCulled = false; scene.add(cb, ch);
  const crowd = (t, cheer) => { for (let i = 0; i < CN; i++) { const s = seats[i]; O.position.set(s[0], s[1] + Math.abs(Math.sin(t * (3 + cheer * 5) + s[4])) * (.12 + cheer * 1.3), s[2]); O.rotation.y = s[3] + Math.sin(t + s[4]) * .2; O.updateMatrix(); cb.setMatrixAt(i, O.matrix); ch.setMatrixAt(i, O.matrix); } cb.instanceMatrix.needsUpdate = ch.instanceMatrix.needsUpdate = true; }; crowd(0, 0);
  // caminho do lobby: lanternas de pedra, tambores taiko, suporte de armas, lago com ponte
  for (const i of [-1, 1]) { for (const z of [66, 76, 86, 96]) { b.box('#9a9184', 1.8, .5, 1.8, i * 21, .3, z).box('#a8a092', .7, 2.6, .7, i * 21, 1.7, z).box('#9a9184', 1.7, .3, 1.7, i * 21, 3.1, z).cyl('#8f8779', .25, 1.7, .9, i * 21, 4.9, z, 0, H / 2, 0, 4); glow.box('#ffdf8e', 1, 1.1, 1, i * 21, 3.8, z); }
    b.cyl('#9a3230', 2.3, 2.3, 3, i * 15, 3.6, 59.5, H, 0, 0, 14).cyl('#f4ead6', 2, 2, 3.2, i * 15, 3.6, 59.5, H, 0, 0, 14).box('#5d3b2a', .4, 3.6, 3, i * 15 - 1.6, 1.6, 59.5, 0, 0, -.3).box('#5d3b2a', .4, 3.6, 3, i * 15 + 1.6, 1.6, 59.5, 0, 0, .3);
    b.box('#6d4a2a', .3, 3, .3, i * 19, 1.5, 79).box('#6d4a2a', .3, 3, .3, i * 19, 1.5, 83.5).box('#6d4a2a', .3, .25, 5, i * 19, 2.6, 81); for (let k = 0; k < 4; k++) b.box('#d8dde2', .12, 3.4, .3, i * 18.7, 2.2, 79.6 + k, 0, 0, i * .16).box('#7a2c2c', .2, 1, .34, i * 18.45, .6, 79.6 + k, 0, 0, i * .16); }
  b.cyl('#8f8779', 13, 13.6, .6, 38, .05, 74, 0, 0, 0, 18).cyl('#3f8f9a', 12, 12, .2, 38, .4, 74, 0, 0, 0, 18); for (let i = -3; i < 4; i++) b.box('#c3272b', 3, .3, 3.4, 38 + i * 3.1, 2.9 - i * i * .24, 74, 0, 0, -i * .13).box('#c3272b', .3, 1.6, .3, 38 + i * 3.1, 3.7 - i * i * .24, 72.5).box('#c3272b', .3, 1.6, .3, 38 + i * 3.1, 3.7 - i * i * .24, 75.5);
  for (let i = 0; i < 9; i++) b.cyl('#6fa050', 1, 1, .1, 38 + Math.cos(i * 2.1) * 9, .55, 74 + Math.sin(i * 2.1) * 9, 0, 0, 0, 7); for (let i = 0; i < 4; i++) b.ball('#f7a8c0', .5, 38 + Math.cos(i * 2.1) * 9, .8, 74 + Math.sin(i * 2.1) * 9, 1, .7, 1);
  // capim, flores e pedras fora das áreas de luta
  for (let i = 0; i < 420; i++) { const a = rnd() * TAU, r = 66 + rnd() * 60, x = Math.sin(a) * r, z = Math.cos(a) * r; if (Math.abs(x) < 23 && z > 0) continue; const k = rnd(); k < .75 ? b.cyl(['#93ad54', '#6f8a40', '#a8bb62'][i % 3], 0, .45, 1.3 + rnd(), x, .4, z, rnd() * .4, 0, rnd() * .4, 3) : k < .9 ? b.ball(['#fbf1de', '#f2b632', '#e06a5a'][i % 3], .28, x, .5, z) : b.ball('#a59c8c', .6 + rnd(), x, 0, z, 1.2, .7, 1); }
  const wm = b.mesh(); wm.receiveShadow = true; scene.add(wm, glow.mesh(new THREE.MeshBasicMaterial({ vertexColors: true })));
  // bandeiras ao vento
  const fp = [], fc = [], fw = []; const flag = (x, z, ry, w, h, y, c) => { const C = new THREE.Color(c), n = 6; for (let i = 0; i < n; i++) { const p = (u, v2) => [x + Math.cos(ry) * u * w, y - v2 * h, z - Math.sin(ry) * u * w, u], A = p(i / n, 0), B2 = p((i + 1) / n, 0), D = p((i + 1) / n, 1), E = p(i / n, 1); [A, B2, D, A, D, E].forEach(k => { fp.push(k[0], k[1], k[2]); fw.push(k[3]); const s = i === 2 || i === 3 ? 1.12 : 1; fc.push(C.r * s, C.g * s, C.b * s); }); } };
  const poles = new Build(); for (let i = 0; i < 14; i++) { const a = .62 + i / 13 * (TAU - 1.24), x = Math.sin(a) * 65, z = Math.cos(a) * 65; poles.cyl('#5d3b2a', .16, .2, 15, x, 7.5, z, 0, 0, 0, 5); flag(x, z, a, 3, 7.5, 14.6, ['#c3272b', '#f4ead6', '#2f5f7a', '#f2b632'][i % 4]); } scene.add(poles.mesh());
  const fg = new THREE.BufferGeometry(); fg.setAttribute('position', new THREE.Float32BufferAttribute(fp, 3)); fg.setAttribute('col', new THREE.Float32BufferAttribute(fc, 3)); fg.setAttribute('sw', new THREE.Float32BufferAttribute(fw, 1));
  const wind = { value: 0 }, flags = new THREE.Mesh(fg, new THREE.ShaderMaterial({ side: THREE.DoubleSide, uniforms: { t: wind }, vertexShader: 'attribute vec3 col;attribute float sw;uniform float t;varying vec3 c;void main(){float s=sin(t*4.+sw*5.+position.x*.3+position.y*.4)*sw;c=col*(.88+.14*s);vec3 p=position+normalize(vec3(position.x,0.,position.z))*s*.9;gl_Position=projectionMatrix*modelViewMatrix*vec4(p,1.);}', fragmentShader: 'varying vec3 c;void main(){gl_FragColor=vec4(c,1.);}' })); flags.frustumCulled = false; scene.add(flags);
  // nuvens e pássaros
  const cl = new Build(); for (let i = 0; i < 11; i++) { const a = rnd() * TAU, r = 290, y = 85 + rnd() * 60; for (let k = 0; k < 4; k++) cl.ball(k % 2 ? '#ffe3c8' : '#fff2e0', 11 + rnd() * 9, Math.sin(a + k * .055) * r, y + rnd() * 5, Math.cos(a + k * .055) * r, 1.6, .5, 1.2); } const clouds = cl.mesh(new THREE.MeshBasicMaterial({ vertexColors: true, fog: false, transparent: true, opacity: .8 })); scene.add(clouds);
  const birds = new THREE.Group(); for (let i = 0; i < 7; i++) { const g = new THREE.Group(); for (const s of [-1, 1]) { const w = new THREE.Group(); w.add(new Build().box('#3a2c34', 2.2, .1, .8, s * 1.1, 0, 0).mesh()); g.add(w); } g.position.set(95 + (i % 3) * 7, 48 + i * 2, i * 7); birds.add(g); } scene.add(birds);
  scene.add(new THREE.HemisphereLight('#ffe9d0', '#8a7a68', .62)); const L = new THREE.DirectionalLight('#ffe0b0', .46); L.position.set(40, 80, 50); scene.add(L, L.target); L.castShadow = true; L.shadow.mapSize.set(1024, 1024); const sc = L.shadow.camera; sc.left = sc.bottom = -38; sc.right = sc.top = 38; sc.near = 20; sc.far = 190; L.shadow.bias = -.002; L.shadow.normalBias = .06;
  // pétalas ao vento
  const pg = new THREE.BufferGeometry(), pp = []; for (let i = 0; i < 160; i++) pp.push((rnd() - .5) * 130, rnd() * 30, (rnd() - .5) * 170); pg.setAttribute('position', new THREE.Float32BufferAttribute(pp, 3));
  const petals = new THREE.Points(pg, new THREE.PointsMaterial({ color: '#ffc4d2', size: .2 })); petals.frustumCulled = false; scene.add(petals);
  let ct = 0;
  const live = (t, dt, cheer, low, p) => {
    wind.value = t; clouds.rotation.y = t * .004; birds.rotation.y = -t * .12; birds.children.forEach((g, i) => { g.children[0].rotation.z = Math.sin(t * 7 + i) * .6; g.children[1].rotation.z = -Math.sin(t * 7 + i) * .6; });
    if (!low && (ct -= dt) < 0) { ct = .045; crowd(t, cheer); }
    L.position.set(p.x + 40, 80, p.z + 50); L.target.position.set(p.x, 0, p.z);
  };
  return { petals, live, sun: L };
}
let gateShut = false; // duelo e sobrevivência fecham o portal
const inWorld = (x, z) => Math.hypot(x, z) < ARENA || (!gateShut && Math.abs(x) < 20 && z > 40 && z < 98);
const isSafe = z => z > 62;
