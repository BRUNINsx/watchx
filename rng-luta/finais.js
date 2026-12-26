// Finalizações: arma | nome padrão | nome da variação | efeito padrão | efeito da variação (peças combináveis, em ordem)
const FIN = `
Punho|Soco manda ao céu|Sombra engole o alvo|sky|hole
Bastão de Madeira|Giro e rasteira final|Bambus brotam e erguem|spin|rocks
Tanto|Passa e guarda lâmina|Corte em brasas|cut|fire
Bokken|Golpe seco no capacete|Sombra repete o golpe|slam|clones
Maça de Madeira|Rebate para longe|Estrondo de bronze|far|statue
Frigideira|Panelada com eco|Vira estátua dourada|slam|statue
Pá|Enterra até a cintura|Lápide surge na névoa|sink|sink+flag
Tenaz de Ferreiro|Ergue e solta|Marca de forja brilha|slam|statue+fire
Remo|Remada lança longe|Onda pirata arrasta|far|wave
Vassoura|Varre para fora|Voa em redemoinho verde|spin|flock
Sombrinha Wagasa|Fecha e alvo cai|Raio atinge a sombrinha|spin|bolt
Machadinha|Arremesso e retorno|Alvo vira gelo|swords|freeze
Porrete|Esmaga e levanta poeira|Tambores tribais e tremor|slam+rocks|giant
Tijolos|Bate palmas com tijolos|Prisão de obsidiana|slam|rocks+freeze
Pavês de Madeira|Atropela com o escudo|Estandarte cravado ao lado|far|flag
Cesto de Couro|Cruzado giratório|Reflexo cromado estilhaça|spin|freeze
Espada de Ferro|Salto e corte vertical|Bandeiras azuis caem|cut|flag
Adaga Gêmea|X pelas costas|Serpente de veneno envolve|cut|dragon
Lança|Ergue e arremessa|Vento branco carrega|sky|spin
Machado de Lenhador|Corte de derrubar árvore|Chuva de folhas|cut|petals
Martelo|Prega no chão|Metal derretido salpica|sink|fire
Nunchaku|Sequência e pose|Dragão verde atravessa|spin|dragon
Tonfas|Pião ascendente|Selo imperial no chão|sky+spin|beam
Florete|Reverência após estocada|Pétalas explodem|cut|petals
Foice de Mão|Puxa e lança atrás|Lua negra cobre|far|moon
Clava com Pregos|Giro de rebatida|Ossos de cinza erguem|far|rocks
Chicote|Laça e arremessa|Cipós puxam para baixo|spin|tent
Escudo Redondo|Disco ricocheteia duas vezes|Explosão de sol|swords|beam
Cutelo|Dois cortes cruzados|Faíscas de ferrugem|cut|cut+fire
Bastão Triplo|Enrola e derruba|Pulso roxo lança|spin|sky
Katana|Embainha, corte explode|Cerejeira floresce e dispersa|cut|petals
Alabarda|Meia-lua que arremessa|Estandarte real desce|cut+far|flag
Mangual|Gira e atira longe|Bola de magma explode|spin+far|fire
Cimitarra|Três cortes dançados|Redemoinho de areia|cut|spin
Garras|Salta e rasga o ar|Alcateia espectral ataca|cut+sky|clones
Corrente|Gira o alvo e solta|Mãos espectrais puxam|spin|tent
Marreta|Afunda e racha|Cristais prendem e quebram|sink+rocks|freeze
Leques de Ferro|Tornado leva embora|Cauda de pavão abre|spin|petals
Montante|Julgamento de cima|Nevasca congela e quebra|slam|freeze
Tridente|Fisga e joga atrás|Bolhas sobem do abismo|sky|flock
Chakram|Volta e pega no ar|Poça tóxica engole|swords|sink
Manoplas de Cavaleiro|Gancho de nocaute|Luz paladina cai|sky|beam
Lâmina Flamejante|Pilar de fogo|Chama azul em espiral|fire|dragon
Machado Glacial|Congela e estilhaça|Aurora ergue a estátua|freeze|statue+beam
Manoplas Trovão|Soco elétrico duplo|Esfera de plasma rosa|bolt|planets
Foice Sombria|Aparece atrás e ceifa|Corvos carmesins levam|cut|flock
Arco-Lâmina|Lâminas cravam ao redor|Vaga-lumes dissolvem|swords|flock
Martelo Gravitacional|Esmaga em cratera visual|Buraco violeta puxa|slam+sink|hole
Lança de Vento|Espiral até as nuvens|Águia de nuvem agarra|sky+spin|flock
Kusarigama|Enlaça e corta|Fumaça escarlate e sumiço|spin+cut|hole
Lança de Justa|Investida atravessa a arena curta|Arco-íris de diamante|far|freeze+beam
Machado Rúnico|Runa explode no chão|Glifos prendem e apagam|beam|swords
Excalibra|Coluna de luz|Coroa partida cai|beam|slam
Dragão Duplo|Dragões sobem entrelaçados|Selo yin-yang gira|dragon|moon
Punhos de Magma|Soco vulcânico|Alvo vira vidro negro|sky+fire|statue
Lança Relâmpago|Raio crava o alvo|Tempestade negra desce|bolt|dark+bolt
Foice da Maré|Onda puxa para baixo|Cardume de coral envolve|wave|flock
Machado Berserker|Salto e urro|Gigante de vapor pisa|slam|giant
Leque Lunar|Crescentes cruzam o alvo|Lua de sangue eclipsa|cut+moon|moon+dark
Relógio-Espada|Tempo para, golpe soma|Vira areia dourada|freeze|petals
Presa do Fênix|Fênix carrega e explode|Penas brancas renascem|fire+sky|petals+beam
Quebra-Mundos|Coluna de rocha ergue|Núcleo verde detona|rocks|planets
Katana do Vazio|Tela corta ao meio|Vazio branco apaga|dark+cut|hole
Garras do Kitsune|Nove caudas golpeiam|Raposa azul devora a luz|cut+fire|flock
Âncora Colossal|Âncora cai do alto|Navio fantasma atropela|slam|wave
Naginata do Dragão|Dragão sobe com o alvo|Sopro escarlate envolve|dragon|fire
Lâmina do Arcanjo|Espadas de luz cercam|Asas negras fecham|swords|flock+hole
Cajado do Rei Macaco|Cajado gigante esmaga|Clones dourados malabarizam|slam|clones
Machado do Trovão|Raio ao receber machado|Céu vermelho responde|bolt|bolt+dark
Tridente do Oceano|Gêiser gigante|Kraken arrasta ao mar|sky+wave|tent
Espada Constelação|Estrelas desenham e explodem|Nebulosa engole|planets|hole
Lança Solar|Mini sol explode|Eclipse e coroa solar|planets+beam|moon+beam
Foices da Aurora|Duas luas cortam|Cortina boreal leva|cut+moon|beam+flock
Lâmina Amaldiçoada|Selo suga o alvo|Almas azuis carregam|sink+hole|flock
Devora-Galáxias|Planetas colidem|Quasar dispara ao céu|planets+hole|beam+dark
O Primeiro Punho|Universo trinca no soco|Tudo escurece, resta ouro|dark+sky|dark+statue+beam`;
FIN.trim().split('\n').forEach(l => { const c = l.split('|'), w = WPN.find(q => q.name === c[0]); w.fin = { name: c[1], fx: c[3].split('+') }; w.skin.fin = { name: c[2], fx: c[4].split('+') }; });

// Cada peça recebe quem venceu, quem caiu, a cor e o ponto da queda. São só visuais: não prendem ninguém nem dão invulnerabilidade.
const tintBody = (t, color, o = 1) => { const m = new THREE.MeshLambertMaterial({ color, transparent: o < 1, opacity: o }); t.rig.root.traverse(q => { if (q.isMesh && !q.userData.out) { q.userData.m0 = q.userData.m0 || q.material; q.material = m; } }); };
const untint = t => t.rig.root.traverse(q => { if (q.userData.m0) { q.material = q.userData.m0; q.userData.m0 = null; } });
const still = t => { t.vx = t.vz = t.vy = 0; t.y = Math.min(t.y, .1); };
const zig = (x, z, c, life = .35) => { let px = x + rand(-5, 5), y = 34; while (y > 0) { const ny = Math.max(0, y - rand(4, 8)), nx = ny ? x + rand(-3, 3) : x, a = Math.atan2(nx - px, y - ny), L = Math.hypot(nx - px, y - ny), mx = (px + nx) / 2, my = (y + ny) / 2; addFx(G.beam, c, life, (m, k) => { m.position.set(mx, my, z); m.rotation.z = a; m.scale.set(.45 * (1 - k), L, .45 * (1 - k)); m.material.opacity = 1 - k; }); px = nx; y = ny; } };
const FINFX = {
  sky(a, t, c, x, z) { t.vx = t.vz = 0; t.vy = 64; pillarFx(x, z, 3, 44, c, .8); ringFx(x, z, 12, c, .5); },
  far(a, t, c) { const g = Math.atan2(t.x - a.x, t.z - a.z); t.vx = Math.sin(g) * 95; t.vz = Math.cos(g) * 95; t.vy = 24; t.spin = 12; lineFx({ x: t.x, y: 0, z: t.z, yaw: g }, 26, c, 1.2, .5); },
  spin(a, t, c, x, z) { t.spin = 18; t.vx *= .15; t.vz *= .15; t.vy = 44; for (let i = 0; i < 7; i++) after(i * .07, () => ringFx(x, z, 3 + i * .9, c, .6, .5 + i * 2)); },
  cut(a, t, c, x, z) { still(t); for (let i = 0; i < 5; i++) after(i * .09, () => { slashFx({ x, y: rand(-1, 1.5), z, yaw: rand(0, TAU) }, 9, i % 2 ? '#ffffff' : c, 2, rand(-1.2, 1.2)); snd('swing', a.isP ? .8 : .1); }); after(.5, () => { burst(x, 3, z, c, 26, 22, .6, .6); if (a.isP) shake = .7; }); },
  sink(a, t, c, x, z) { still(t); t.sink = 1; addFx(G.disc, c, 1.6, (m, k) => { m.rotation.x = -H; m.position.set(x, .2, z); m.scale.setScalar(5 * Math.sin(k * Math.PI)); }, .85); },
  slam(a, t, c, x, z) { still(t); const m = weaponMesh(a.w, a.skin) || new THREE.Mesh(G.rock, new THREE.MeshLambertMaterial({ color: c })); m.scale.setScalar(3.2); const g = Math.atan2(a.x - x, a.z - z); addObj(m, 1.3, (q, k) => { const f = Math.min(1, k * 4.5); q.position.set(x, 30 * (1 - f * f) + 14 - f * 1, z); q.rotation.set(H, g, 0, 'YXZ'); q.scale.setScalar(k > .8 ? 3.2 * (1 - k) * 5 : 3.2); }); after(.29, () => { ringFx(x, z, 15, c, .6); burst(x, .6, z, '#d9bd88', 26, 24, .9, .8); snd('big', a.isP ? 1 : .2); if (a.isP) shake = 1; }); },
  statue(a, t, c, x, z) { still(t); t.stand = 1; tintBody(t, c); ringFx(x, z, 7, c, .6); after(1.7, () => { if (t.dead) { t.rig.root.visible = false; t.gone = 1; burst(x, 3, z, c, 34, 16, .7, .9); } }); },
  freeze(a, t, c, x, z) { still(t); t.stand = 1; tintBody(t, c, .85); addFx(G.rock, c, .9, (m, k) => { m.position.set(x, 2.8, z); m.scale.set(2.6, 3.6, 2.6); m.rotation.y = 1; }, .45); after(.9, () => { if (t.dead) { t.gone = 1; burst(x, 3, z, c, 40, 24, .9, .8); burst(x, 3, z, '#ffffff', 14, 20, .5, .7); snd('parry', a.isP ? 1 : .1); if (a.isP) shake = .6; } }); },
  fire(a, t, c, x, z) { for (let i = 0; i < 12; i++) after(i * .07, () => { const q = i * 1.9, r = 2.6; addFx(G.cone, i % 3 ? c : '#ffe08a', .6, (m, k) => { m.position.set(x + Math.cos(q + k * 3) * r * (1 - k), 1 + k * 11, z + Math.sin(q + k * 3) * r * (1 - k)); m.scale.setScalar(1.7 * (1 - k)); }); }); pillarFx(x, z, 2.6, 26, c, .9); t.fade = 1; },
  petals(a, t, c, x, z) { t.fade = 1; still(t); for (let i = 0; i < 8; i++) after(i * .1, () => { const q = i * .8; burst(x + Math.cos(q) * 3, 1 + i * .9, z + Math.sin(q) * 3, i % 3 ? c : '#ffffff', 9, 8, .5, 1.4, 2); }); slashFx({ x, y: 0, z, yaw: a.yaw }, 11, c, 2, 0); },
  beam(a, t, c, x, z) { still(t); t.vy = 14; for (let i = 0; i < 3; i++) after(i * .16, () => pillarFx(x, z, 4.5 - i, 60, i === 1 ? '#ffffff' : c, .7)); ringFx(x, z, 13, c, .7); t.fade = 1; },
  bolt(a, t, c, x, z) { still(t); for (let i = 0; i < 5; i++) after(i * .13, () => { zig(x + (i ? rand(-3, 3) : 0), z + (i ? rand(-3, 3) : 0), i % 2 ? '#ffffff' : c); ringFx(x, z, 5 + i, c, .3); snd('big', a.isP ? .7 : .1); if (a.isP) shake = .6; }); after(.3, () => t.dead && tintBody(t, '#2a2226')); },
  hole(a, t, c, x, z) { still(t); t.fade = 1; t.spin = 20; addFx(G.ball, '#0c0814', 1.2, (m, k) => { m.position.set(x, 3.4, z); m.scale.setScalar(4.4 * Math.sin(k * Math.PI)); }, 1); for (let i = 0; i < 3; i++) addFx(G.ring, c, 1.2, (m, k) => { m.position.set(x, 3.4, z); m.rotation.set(1.2 + i * .5, k * 9, i); m.scale.setScalar((8 - i) * (1 - k)); }, .9); },
  moon(a, t, c, x, z) { const g = cam.yaw; still(t); addFx(G.disc, c, 1.4, (m, k) => { m.position.set(x + Math.sin(g) * 7, 9 + k * 3, z + Math.cos(g) * 7); m.rotation.y = g + Math.PI; m.scale.setScalar(8 * Math.min(1, k * 5)); m.material.opacity = .9 * Math.min(1, (1 - k) * 4); }); for (const i of [-1, 1]) addFx(G.cres, '#ffffff', .7, (m, k) => { m.position.set(x + Math.cos(g) * i * 12 * (1 - k * 2), 3.4, z - Math.sin(g) * i * 12 * (1 - k * 2)); m.rotation.set(-H, 0, k * 14); m.scale.setScalar(4); }); },
  planets(a, t, c, x, z) { still(t); t.vy = 12; for (let i = 0; i < 6; i++) addFx(G.ball, ['#e0a860', c, '#7ac0e0', '#ffffff', c, '#d86a5a'][i], 1, (m, k) => { const q = i * TAU / 6 + k * 8, r = 9 * (1 - k * k); m.position.set(x + Math.cos(q) * r, 4 + Math.sin(q * 2) * r * .2, z + Math.sin(q) * r); m.scale.setScalar(.7 + i * .16); }, 1); after(1, () => { t.gone = 1; addFx(G.ball, '#ffffff', .4, (m, k) => { m.position.set(x, 4, z); m.scale.setScalar(2 + k * 9); m.material.opacity = 1 - k; }); burst(x, 4, z, c, 40, 30, .8, .8); snd('big', a.isP ? 1 : .2); if (a.isP) shake = 1; }); },
  swords(a, t, c, x, z) { still(t); t.stand = 1; for (let i = 0; i < 7; i++) { const m = weaponMesh(a.w, a.skin); if (!m) break; const q = i * TAU / 7; addObj(m, 1.3, (w, k) => { const f = k < .35 ? 0 : Math.min(1, (k - .35) * 6), r = 11 - f * 8.5; w.position.set(x + Math.cos(q) * r, 9 - f * 6, z + Math.sin(q) * r); w.lookAt(x, 2.5, z); w.scale.setScalar(Math.min(1, k * 6) * Math.min(1, (1 - k) * 5)); }); } after(.66, () => { ringFx(x, z, 9, c); burst(x, 3, z, c, 24, 18, .6); t.stand = 0; snd('big', a.isP ? 1 : .2); }); },
  flock(a, t, c, x, z) { still(t); t.vy = 30; t.fade = 1; for (let i = 0; i < 16; i++) addFx(G.cone, i % 4 ? c : '#ffffff', 1.5, (m, k) => { const q = i * .8 + k * 9, r = 2 + Math.sin(i) * 1.2 + k * 3; m.position.set(x + Math.cos(q) * r, 1 + k * 24 + (i % 5) * .9, z + Math.sin(q) * r); m.rotation.set(H, -q, Math.sin(k * 60 + i) * .8, 'YXZ'); m.scale.set(.9, .7, .22); }, .95); },
  dragon(a, t, c, x, z) { t.vx = t.vz = 0; t.vy = 46; for (let i = 0; i < 20; i++) addFx(i ? G.rock : G.cone, i % 5 === 4 ? '#ffffff' : c, 1.5, (m, k) => { const u = k * 1.35 - i * .022, q = u * 11, r = 5 * (1 - u * .5); m.visible = u > 0; m.position.set(x + Math.cos(q) * r, u * 30, z + Math.sin(q) * r); m.rotation.set(0, -q, i ? q : -1); m.scale.setScalar(i ? 1.35 - i * .05 : 2); }, 1); },
  wave(a, t, c, x, z) { const g = Math.atan2(x - a.x, z - a.z), s = Math.sin(g), o = Math.cos(g); t.vx = s * 60; t.vz = o * 60; t.vy = 10; for (let i = -4; i < 5; i++) addFx(G.cone, i % 2 ? c : '#e8f8ff', 1.1, (m, k) => { const d = -6 + k * 34; m.position.set(x + s * d + o * i * 1.9, 1.6 * Math.sin(k * Math.PI) + 1, z + o * d - s * i * 1.9); m.rotation.set(.6, g, 0, 'YXZ'); m.scale.set(1.9, 2.6 * Math.sin(k * Math.PI), 1.9); }, .85); },
  tent(a, t, c, x, z) { still(t); t.sink = 1; for (let i = 0; i < 6; i++) for (let j = 0; j < 6; j++) addFx(G.ball, c, 1.4, (m, k) => { const q = i * TAU / 6, u = Math.sin(k * Math.PI), h = j * 1.3 * u, r = 5 - j * j * .16 * u; m.position.set(x + Math.cos(q + j * .1) * r, h, z + Math.sin(q + j * .1) * r); m.scale.setScalar((1 - j * .13) * u); }, 1); },
  rocks(a, t, c, x, z) { t.vx = t.vz = 0; t.vy = 34; for (let i = 0; i < 10; i++) addFx(G.cone, i % 3 ? c : '#ffffff', 1.4, (m, k) => { const q = i * 2.4, r = 1 + i * .5, u = Math.min(1, k * 9) * Math.min(1, (1 - k) * 5); m.position.set(x + Math.cos(q) * r, u * 2.2 - 1, z + Math.sin(q) * r); m.rotation.set(Math.sin(q) * .35, 0, -Math.cos(q) * .35); m.scale.set(.9, 2.4 * u + .01, .9); }, 1); if (a.isP) shake = .8; },
  giant(a, t, c, x, z) { still(t); t.sink = 1; const g = ghost(a, c, .5); addObj(g, 1.2, (m, k) => { m.scale.setScalar(4 * Math.min(1, k * 6)); m.position.set(a.x, (1 - Math.min(1, k * 4)) * 14, a.z); if (k > .75) g.traverse(q => q.material && !q.userData.out && (q.material.opacity = (1 - k) * 2)); }); after(.3, () => { ringFx(x, z, 18, c, .7); burst(x, .5, z, '#d9bd88', 30, 26, 1, .8); snd('big', a.isP ? 1 : .2); if (a.isP) shake = 1.2; }); },
  clones(a, t, c, x, z) { still(t); t.stand = 1; for (let i = 0; i < 4; i++) { const g = ghost(a, c, .55), q = i * TAU / 4 + .5; addObj(g, 1, (m, k) => { const r = k < .4 ? 8 : 8 - Math.min(1, (k - .4) * 5) * 14; m.position.set(x + Math.cos(q) * r, 0, z + Math.sin(q) * r); m.rotation.y = Math.atan2(-Math.cos(q), -Math.sin(q)); m.scale.setScalar(Math.min(1, k * 8) * Math.min(1, (1 - k) * 5)); }); after(.5 + i * .06, () => slashFx({ x, y: i * .4 - 1, z, yaw: q }, 8, c, 2, rand(-1, 1))); } after(.75, () => { t.stand = 0; t.vy = 26; burst(x, 3, z, c, 24, 20, .6); }); },
  flag(a, t, c, x, z) { const g = Math.atan2(a.x - x, a.z - z); const b = new Build().cyl('#5d3b2a', .18, .18, 13, 0, 6.5, 0).box(c, 4, 6.5, .12, 2.1, 9, 0).box('#fbf1de', 1.8, 1.8, .16, 2.1, 9.6, 0).mesh(); addObj(b, 2, (m, k) => { const f = Math.min(1, k * 7); m.position.set(x + Math.cos(g) * 3.2, 22 * (1 - f), z - Math.sin(g) * 3.2); m.rotation.y = g + Math.sin(k * 14) * .06; m.scale.setScalar(Math.min(1, (1 - k) * 6)); }); after(.29, () => { ringFx(x, z, 10, c, .5); if (a.isP) shake = .6; }); },
  dark(a, t, c) { if (a.isP || t.isP || dist(t, P) < 25) { const e = $('dark'); e.style.setProperty('--c', c); e.classList.remove('on'); void e.offsetWidth; e.classList.add('on'); } },
};
function finisher(a, t) {
  const f = a.skin ? a.w.skin.fin : a.w.fin, x = t.x, z = t.z;
  if (a.isP) { shake = .8; slowT = .32; showSkill(f.name); ev('fin'); }
  if (S.low && !a.isP) { ringFx(x, z, 9, a.col); return; }
  f.fx.forEach(k => FINFX[k](a, t, a.col, x, z));
}
