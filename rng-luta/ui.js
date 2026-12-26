// Interface: HUD, botões de toque, giro e painéis.
let hudNow = true;
const PATHS = { espada: 'M20 3l-1 5L9 18l-3-3L16 5zM4 13l7 7M7 17l-4 4', escudo: 'M12 3l8 3v6c0 5-3.500 8-8 9-4.500-1-8-4-8-9V6z', dash: 'M4 6l6 6-6 6M12 6l6 6-6 6', giro: 'M12 2l2.600 6.600L21 9l-5 4.400L17.500 20 12 16.500 6.500 20 8 13.400 3 9l6.400-.4z', livro: 'M12 6c-2-2-5-2-9-2v14c4 0 7 0 9 2 2-2 5-2 9-2V4c-4 0-7 0-9 2zM12 6v14', loja: 'M4 9l1-5h14l1 5M4 9c0 3 4 3 4 0 0 3 4 3 4 0 0 3 4 3 4 0 0 3 4 3 4 0M5 12v8h14v-8M10 20v-5h4v5', missao: 'M6 3h12v18l-6-4-6 4zM9 9l2 2 4-4', pessoa: 'M12 12a4 4 0 100-8 4 4 0 000 8zM4 21c0-5 3-7 8-7s8 2 8 7', ajuste: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 4v6M9 14v6', pausa: 'M8 5v14M16 5v14', volta: 'M15 5l-7 7 7 7', cheia: 'M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5', arena: 'M4 21V8M20 21V8M2 8h20M3 4c6 2 12 2 18 0M4 12h16', duelo: 'M4 4l12 12M20 4L8 16M14 18l4-4M6 14l4 4M17 17l3 3M7 17l-3 3', onda: 'M12 3a7 7 0 017 7c0 3-1 4-2 5v3H7v-3c-1-1-2-2-2-5a7 7 0 017-7zM9 10v1M15 10v1M10 18v3M14 18v3', treino: 'M12 3a9 9 0 100 18 9 9 0 000-18zM12 7a5 5 0 100 10 5 5 0 000-10zM12 11v2', vibra: 'M8 4h8v16H8zM4 9v6M20 9v6', kills: 'M12 3v18M5 8l7-5 7 5' };
const ic = k => `<svg class="ic" viewBox="0 0 24 24" aria-hidden="true"><path d="${PATHS[k]}"/></svg>`;
$('menu').innerHTML = ic('espada'); $('pausar').innerHTML = ic('pausa'); $('ba').innerHTML = ic('espada'); $('bk').innerHTML = ic('escudo'); $('bd').innerHTML = ic('dash') + '<em></em>';
const esc = s => String(s).replace(/[&<>"']/g, c => '&#' + c.charCodeAt(0) + ';'), nf = new Intl.NumberFormat('pt-BR');
const pct = p => { const d = p >= 1 ? 2 : p >= .01 ? 4 : p >= .0001 ? 6 : 9; return p.toLocaleString('pt-BR', { maximumFractionDigits: d }) + '%'; };
const oneIn = p => '1 em ' + nf.format(p > 5 ? Math.round(1000 / p) / 10 : Math.round(100 / p));

// textos flutuantes e plaquinhas
const v = new V3(), pool = [], live = [];
const toScreen = (x, y, z) => { v.set(x, y, z).project(camera); return v.z < 1 ? [(v.x + 1) / 2 * innerWidth, (1 - v.y) / 2 * innerHeight] : null; };
function float(f, txt, color, big) { if (live.length > 24) return; if (!f.isP && dist(f, P) > 45) return; const e = pool.pop() || $('float').appendChild(document.createElement('b')); e.textContent = txt; e.style.color = color; e.className = big ? 'big' : ''; live.push({ e, x: f.x + rand(-1.4, 1.4), y: f.y + 6, z: f.z, t: 0 }); }
const tags = F.filter(f => !f.isP).map(f => { const e = document.createElement('div'); e.innerHTML = '<span></span><i><u></u></i>'; $('float').append(e); return { f, e, n: e.firstChild, b: e.querySelector('u'), name: '' }; });
function banner(t, s, c) { const e = $('banner'); e.innerHTML = `<b>${esc(t)}</b><span>${esc(s)}</span>`; e.style.setProperty('--c', c); e.classList.remove('on'); void e.offsetWidth; e.classList.add('on'); }
const big = t => { const e = $('big'); e.textContent = t; e.classList.remove('on'); void e.offsetWidth; e.classList.add('on'); };
const showSkill = n => { const e = $('skillname'); e.textContent = n; e.classList.remove('on'); void e.offsetWidth; e.classList.add('on'); };
function note(t) { const e = document.createElement('div'); e.className = 'nt'; e.textContent = t; $('feed').prepend(e); setTimeout(() => e.remove(), 4200); while ($('feed').children.length > 3) $('feed').lastChild.remove(); }
// tutorial: cada passo some quando o jogador faz a ação
const TUT = [['move', 'Arraste o dedo no lado esquerdo para andar', 'joy'], ['hit', 'Vire para os bonecos atrás de você e segure a espada', 'ba'], ['usedash', 'Toque na seta dupla para dar um dash', 'bd'], ['block', 'Segure o escudo para defender. No instante do golpe, vira parry', 'bk'], ['skill', 'Use uma habilidade', 'b1'], ['spin', 'Toque em Girar para ganhar sua primeira arma', 'spin'], ['equip', 'Toque na espada do topo e equipe a arma nova', 'menu'], ['arena', 'Agora atravesse o portal vermelho e lute!', '']];
const TUTPC = { move: 'Ande com WASD', hit: 'Vire para os bonecos atrás de você e clique para atacar', usedash: 'Aperte Q para dar um dash', block: 'Segure F para defender. No instante do golpe, vira parry', skill: 'Use uma habilidade com 1 ou 2' };
function tut(k) { if (S.tut < TUT.length && (TUT[S.tut][0] === k || (k === 'arena' && S.tut > 0))) { S.tut = k === 'arena' ? 99 : S.tut + 1; save(); hudNow = true; if (S.tut < 99) snd('spin'); } }
function feed(a, t) { const e = document.createElement('div'); e.textContent = a.isP ? `Você derrotou ${t.name}  +10 moedas` : `${a.name} derrotou você`; $('feed').prepend(e); setTimeout(() => e.remove(), 3500); while ($('feed').children.length > 3) $('feed').lastChild.remove(); }

const spinBars = () => { const sp = clamp((performance.now() - spinT) / 2000, 0, 1); for (const id of ['spin', 'spin2']) { const e = $(id); if (e) { e.style.setProperty('--p', sp * 100 + '%'); e.classList.toggle('ready', sp >= 1); } } if (S.auto && sp >= 1 && !document.hidden && (!scr || panel === 'giro')) spin(); };
let hudT = 0;
function hud(dt) {
  for (let i = live.length; i--;) { const q = live[i]; q.t += dt; const s = toScreen(q.x, q.y + q.t * 4, q.z); if (q.t > .8 || !s) { q.e.style.opacity = 0; pool.push(q.e); live.splice(i, 1); } else { q.e.style.opacity = Math.min(1, (0.8 - q.t) * 4); q.e.style.transform = `translate(${s[0]}px,${s[1]}px) translate(-50%,-50%)`; } }
  if (document.body.classList.contains('out')) { spinBars(); return; }
  const lk = P.lock();
  for (const t of tags) { const f = t.f, s = !f.dead && !f.boss && f.invis < now && dist(f, P) < (f === lk ? 60 : 34) ? toScreen(f.x, f.y + 6.6 * (f.size || 1), f.z) : null; if (!s) { t.e.style.display = 'none'; continue; } t.e.style.display = ''; t.e.style.transform = `translate(${s[0]}px,${s[1]}px) translate(-50%,-100%)`; const nm = f.name + (f === lk ? ' · ' + (f.dummy ? 'treino' : f.w.name) : ''); if (nm !== t.name) { t.name = nm; t.n.textContent = nm; t.n.style.setProperty('--r', f.dummy ? '#0000' : RAR[f.w.rar].color); } t.b.style.width = f.hp / (f.max || 100) * 100 + '%'; }
  $('hp').style.width = $('hpl').style.width = clamp(P.hp, 0, 100) + '%'; $('bar').style.width = P.bar / 40 * 100 + '%'; $('blind').style.opacity = P.blind > now ? 1 : 0;
  for (const [id, k] of [['b1', 0], ['b2', 1], ['bd', 'dash']]) { const l = Math.max(0, (P.cd[k] || 0) - now), e = $(id); e.style.setProperty('--cd', P.counter > now && k === 1 ? 0 : clamp(l / P.cdMax[k], 0, 1) * 360 + 'deg'); const q = e.querySelector('em'); e.classList.toggle('cool', l > .05); q.textContent = l > .05 && k !== 'dash' ? Math.ceil(l) : ''; }
  $('bk').classList.toggle('held', P.block); $('dead').style.display = P.dead && (mode === 'livre' || mode === 'treino') ? '' : 'none'; if (P.dead) $('dead').textContent = 'Voltando em ' + Math.max(1, Math.ceil(5 - (now - P.deadT)));
  spinBars();
  if ((hudT -= dt) < 0 || hudNow) { hudT = .25; hudNow = false; $('coins').textContent = nf.format(S.coins); $('kills').textContent = nf.format(S.score); $('hpn').textContent = Math.max(0, Math.ceil(P.hp)); $('wn').textContent = P.skin ? P.w.skin.name : P.w.name; const ak = P.w.id + (P.skin ? '*' : ''); if ($('ava').dataset.k !== ak) { $('ava').dataset.k = ak; $('ava').src = thumb(P.w, P.skin); $('ava').style.setProperty('--r', RAR[P.w.rar].color); for (const q of ['b1', 'b2']) $(q).style.setProperty('--r', P.w === FIST ? '#fbf1decc' : RAR[P.w.rar].color); }
    $('minfo').textContent = mode === 'duelo' ? `Você ${M.me} × ${M.foe} ${M.name}` : mode === 'onda' ? `Onda ${M.wave} · ${M.left} de pé` : ''; const bo = F.find(f => f.boss && !f.dead); $('boss').hidden = !bo; if (bo) { $('boss').firstChild.textContent = bo.name; $('boss').querySelector('i').style.width = bo.hp / bo.max * 100 + '%'; }
    if ($('b1').dataset.w !== P.w.id) { $('b1').dataset.w = P.w.id; [0, 1].forEach(i => { $('b' + (i + 1)).querySelector('small').textContent = P.w.ab[i].name; }); }
    const left = t => { const s = Math.ceil((t - Date.now()) / 1000); return Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0'); }; $('boost').textContent = [S.luck > Date.now() && '2× sorte ' + left(S.luck), S.dk > Date.now() && '2× kills ' + left(S.dk)].filter(Boolean).join('  ·  ');
    const T = TUT[S.tut]; $('hint').style.display = T && !P.dead && (mode === 'livre' || mode === 'treino') ? '' : 'none'; if (T && $('hint').dataset.s !== String(S.tut)) { $('hint').dataset.s = S.tut; $('hintt').textContent = (document.body.classList.contains('pc') && TUTPC[T[0]]) || T[1]; $('hintn').textContent = `${S.tut + 1} de ${TUT.length}`; }
    document.querySelectorAll('.glow').forEach(e => e.id !== (T && T[2]) && e.classList.remove('glow')); if (T && T[2]) $(T[2]).classList.add('glow'); }
}

// ---------- giro ----------
let spinT = -9e9, spinId = 0; const hist = [];
function spin() {
  if (performance.now() - spinT < 2000) return; spinT = performance.now(); S.spins++;
  const w = roll(luckNow()), r = RAR[w.rar], rec = S.w[w.id], had = rec && rec.c > 0, auto = S.del.includes(w.rar) && !(rec && rec.f) && w.rar < 5;
  if (!auto) { S.w[w.id] = rec || { c: 0, k: 0 }; S.w[w.id].c++; } if (w.rar > S.best) S.best = w.rar; ev('spin'); save();
  const id = ++spinId, e = $('reel'); let i = 0;
  e.classList.add('on'); e.classList.remove('won', 'rare');
  const show = (q, done) => { e.style.setProperty('--c', RAR[q.rar].color); $('rn').textContent = q.name; $('rr').textContent = done ? RAR[q.rar].name + (auto ? ' · excluída' : had ? ` · ×${S.w[q.id].c}` : ' · nova!') : RAR[q.rar].name; $('ri').src = thumb(q); const p = $('pull'); if (p) { p.style.setProperty('--c', RAR[q.rar].color); p.querySelector('img').src = thumb(q); p.querySelector('h2').textContent = q.name; p.querySelector('p').textContent = $('rr').textContent; p.classList.toggle('rare', !!done && q.rar >= 3); } };
  const go = () => { if (id !== spinId) return; if (i++ < 6) { show(pick(POOL[Math.min(4, Math.floor(Math.random() * 5))])); snd('spin', .5); setTimeout(go, 55 + i * 16); } else { show(w, true); hist.unshift(w); hist.length = Math.min(hist.length, 12); if ($('hist')) { $('hist').innerHTML = hist.map(q => card(q)).join(''); fillPics(); } e.classList.add('won'); snd(w.rar >= 3 ? 'rare' : 'get', w.rar >= 3 ? 1 : .5); if (w.rar >= 3) { e.classList.add('rare'); buzz(w.rar >= 4 ? [40, 40, 40, 40, 120] : 40); } if (w.rar >= 4) { banner(r.name + '!', w.name + ' · ' + oneIn(r.p), r.color); FINFX.dark(P, P, r.color); for (let q = 0; q < 6; q++) after(q * .12, () => { pillarFx(P.x + Math.cos(q) * 6, P.z + Math.sin(q) * 6, 1, 40, r.color, .9); burst(P.x, 5, P.z, r.color, 10, 18, .6, 1); }); } if (panel === 'arsenal') openPanel('arsenal'); setTimeout(() => { if (id === spinId) e.classList.remove('on'); }, 1500); } };
  go();
}

// ---------- miniaturas das armas ----------
const thumbs = {}; let tR, tS, tC;
const fistMesh = skin => new Build().box('#e7b98f', 1.4, 1.3, 1.3, 0, 0, 0).box('#e7b98f', .5, .5, .9, .75, .1, .2).box(skin ? '#5b2a86' : '#c3272b', 1.5, 1.35, .4, 0, 0, -.8).mesh();
function thumb(w, skin) {
  const k = w.id + (skin ? '*' : ''); if (thumbs[k]) return thumbs[k];
  if (!tR) { tR = new THREE.WebGLRenderer({ alpha: true, antialias: true, preserveDrawingBuffer: true }); tR.setSize(200, 200, false); tS = new THREE.Scene(); tS.add(new THREE.HemisphereLight('#fff', '#a09080', .9)); const l = new THREE.DirectionalLight('#fff', .7); l.position.set(5, 6, 3); tS.add(l); tC = new THREE.PerspectiveCamera(30, 1, .1, 100); }
  const m = weaponMesh(w, skin) || fistMesh(skin);
  const g = new THREE.Group(); g.add(m); m.geometry.computeBoundingSphere(); const b = m.geometry.boundingSphere; m.position.copy(b.center).negate(); g.rotation.set(-.75, .15, 0); tS.add(g);
  tC.position.set(b.radius * 3.5, b.radius * .9, b.radius * .5); tC.lookAt(0, 0, 0); tR.render(tS, tC); tS.remove(g); return thumbs[k] = tR.domElement.toDataURL();
}
// arma girando em 3D na ficha do arsenal; usa o mesmo desenhista das miniaturas
let pvK = '', pvG = null;
function preview(ms) {
  const box = $('pv'); if (!box || !tR) return; const r = S.w[sel], k = sel + (r && r.s ? '*' : '');
  if (tR.domElement.parentNode !== box) { box.innerHTML = box.dataset.t; box.append(tR.domElement); pvK = ''; }
  if (k !== pvK) { pvK = k; const w = BY_ID[sel], m = weaponMesh(w, r && r.s) || fistMesh(r && r.s); pvG = null; { m.geometry.computeBoundingSphere(); const b = m.geometry.boundingSphere; m.position.copy(b.center).negate(); pvG = new THREE.Group(); pvG.add(m); pvG.R = b.radius; } }
  tS.add(pvG); pvG.rotation.set(-.75, 0, 0); pvG.rotation.order = 'YXZ'; pvG.rotation.y = ms / 1400; tC.position.set(pvG.R * 3.9, pvG.R * .9, 0); tC.lookAt(0, 0, 0); tR.render(tS, tC); tS.remove(pvG);
}

// ---------- painéis ----------
let panel = null, sel = null, filt = -1, scr = null;
const TABS = [['giro', 'Girar', 'giro'], ['arsenal', 'Arsenal', 'espada'], ['indice', 'Índice', 'livro'], ['missoes', 'Missões', 'missao'], ['loja', 'Loja', 'loja'], ['ajustes', 'Ajustes', 'ajuste']];
const canFull = !window.App && !!(document.documentElement.requestFullscreen || document.documentElement.webkitRequestFullscreen);
const ready = () => S.ms.filter(m => m.v >= m.n).length, badge = () => ready() ? `<span class="badge">${ready()}</span>` : '';
function sync() { paused = !!(panel || scr); document.body.classList.toggle('out', paused); for (const k in keys) keys[k] = 0; joy.x = joy.y = 0; hold.atk = hold.block = false; hudNow = true; }
function screen_(k) { // title, modes, pause, result ou nada (na luta)
  scr = k; for (const id of ['title', 'modes', 'pause', 'result']) $(id).hidden = id !== k; if (k && SCR[k]) $(k).innerHTML = SCR[k](); sync();
}
const closePanel = () => { if (!panel) return; panel = null; $('panel').hidden = true; if (scr && scr !== 'result') screen_(scr); else sync(); };
function openPanel(p, arg) {
  const keep = panel === p ? $('pbody').scrollTop : 0; panel = p; $('panel').hidden = false; $('panel').classList.toggle('see', p === 'visual'); if (scr === 'title') $('title').hidden = p === 'visual'; sync();
  const name = p === 'visual' ? 'Visual' : TABS.find(t => t[0] === p)[1]; $('phead').innerHTML = `<button class="sq" data-x aria-label="Voltar">${ic('volta')}</button><h2>${name}</h2><span class="coin">${nf.format(S.coins)}</span>`;
  $('ptabs').hidden = p === 'visual'; $('ptabs').innerHTML = TABS.map(t => `<button data-p="${t[0]}" ${t[0] === p ? 'aria-current="true"' : ''}>${ic(t[2])}${t[1]}${t[0] === 'missoes' ? badge() : ''}</button>`).join('');
  $('pbody').innerHTML = PANELS[p](arg); $('pbody').scrollTop = keep; if (!tR && p === 'arsenal') thumb(FIST); fillPics();
}
const DIFS = [[0, 'Fácil'], [1, 'Normal'], [2, 'Difícil']];
const SCR = {
  title: () => `<div><div class="bar"><span class="coin">${nf.format(S.coins)}</span><button class="sq" data-g="full" aria-label="Tela cheia" ${canFull ? '' : 'hidden'}>${ic('cheia')}</button></div><h1>Mil Lâminas</h1><p class="sub">Com ${esc(P.skin ? P.w.skin.name : P.w.name)} · ${nf.format(S.kills)} kills</p></div>
    <div id="mainm"><button class="btn pri big" id="play" data-g="modes">Jogar</button><div class="tiles">${[['giro', 'Girar', 'giro'], ['arsenal', 'Arsenal', 'espada'], ['visual', 'Visual', 'pessoa'], ['missoes', 'Missões', 'missao'], ['loja', 'Loja', 'loja'], ['ajustes', 'Ajustes', 'ajuste']].map(t => `<button class="btn tile" data-o="${t[0]}">${ic(t[2])}${t[1]}${t[0] === 'missoes' ? badge() : ''}</button>`).join('')}</div></div>`,
  modes: () => `<h2>Escolha o modo</h2><div class="modes">${Object.entries(MODES).map(([k, m]) => `<button class="mode" data-mode="${k}"><div class="art" style="--m:${{ livre: '#c3272b', duelo: '#1f5a66', onda: '#5a2a7a', treino: '#b07a1c' }[k]}">${ic({ livre: 'arena' }[k] || k)}</div><div><b>${m[0]}</b>${m[1]}${k === 'onda' && S.rec.onda ? `<em>Recorde: onda ${S.rec.onda}</em>` : k === 'duelo' && S.rec.duelo ? `<em>${S.rec.duelo} ${S.rec.duelo > 1 ? 'vitórias' : 'vitória'}</em>` : ''}</div></button>`).join('')}</div>
    <p class="lab">Dificuldade dos bots</p><div class="seg">${DIFS.map(d => `<button data-dif="${d[0]}" aria-pressed="${S.dif === d[0]}">${d[1]}</button>`).join('')}</div><button class="btn" data-g="title">Voltar</button>`,
  pause: () => `<h2>Pausado</h2><div class="stack two"><button class="btn pri big" data-g="resume">Continuar</button><button class="btn" data-o="arsenal">${ic('espada')}Arsenal</button><button class="btn" data-o="missoes">${ic('missao')}Missões${badge()}</button><button class="btn" data-o="ajustes">${ic('ajuste')}Ajustes</button>${mode === 'treino' || mode === 'livre' ? '' : `<button class="btn" data-g="again">Recomeçar</button>`}<button class="btn" data-g="quit">Sair para o menu</button></div>`,
};
function showResult(win, bonus, rec) {
  const t = Math.round(now - M.t0), sur = mode === 'onda';
  screen_('result'); $('result').innerHTML = `<div class="res"><h2>${sur ? 'Onda ' + M.wave : win ? 'Vitória!' : 'Derrota'}</h2><p>${sur ? (rec ? 'Novo recorde: ' : 'Ondas vencidas: ') + (M.wave - 1) : `Você ${M.me} × ${M.foe} ${esc(M.name)}`}</p><div class="nums"><div><b>${M.kills}</b>kills</div><div><b>${Math.round(M.dmg)}</b>dano</div><div><b>${M.parry}</b>parries</div><div><b>${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}</b>tempo</div></div><p><span class="coin">+${S.coins - M.coins} moedas</span></p>${bonus ? `<p>Inclui bônus de ${bonus}</p>` : ''}<div class="acts" style="justify-content:center"><button class="btn pri" data-g="again">Jogar de novo</button><button class="btn" data-g="quit">Menu</button></div></div>`; snd(win || rec ? 'rare' : 'get');
}
const go = { modes: () => screen_('modes'), title: () => screen_('title'), resume: () => screen_(null), again: () => { startMode(mode); screen_(null); }, quit: () => { startMode('menu'); screen_('title'); }, full: () => goFull() };
$('game').addEventListener('click', e => {
  const b = e.target.closest('.scr button'); if (!b) return; const d = b.dataset; snd('spin', .6);
  if (d.g) go[d.g](); if (d.o) openPanel(d.o); if (d.mode) { startMode(d.mode); screen_(null); } if (d.dif) { S.dif = +d.dif; save(); screen_('modes'); }
});
// botão voltar do Android e tecla Esc
function goBack() {
  if (!$('ask').hidden) { $('ask').hidden = true; return; } if (panel) return closePanel(); if (scr === 'modes') return screen_('title'); if (scr === 'pause') return screen_(null); if (scr === 'result') return go.quit(); if (!scr) return screen_('pause');
  if (window.App) ask('Sair do jogo?', () => { flush(); window.App.exit(); });
}
const pic = (w, skin) => { const k = w.id + (skin ? '*' : ''); return thumbs[k] ? `src="${thumbs[k]}"` : `src="data:image/gif;base64,R0lGODlhAQABAAAAACwAAAAAAQABAAA=" data-th="${k}"`; };
function fillPics() { const l = [...document.querySelectorAll('#pbody [data-th]')].slice(0, 4); l.forEach(e => { const k = e.dataset.th; e.src = thumb(BY_ID[k.replace('*', '')], k.endsWith('*')); e.removeAttribute('data-th'); }); if (l.length) { preview(performance.now()); requestAnimationFrame(fillPics); } }
const card = (w, r) => `<button class="card" data-w="${w.id}" style="--c:${RAR[w.rar].color}" ${S.eq === w.id ? 'data-eq' : ''} ${sel === w.id && panel === 'arsenal' ? 'data-sel' : ''}><img alt="" ${pic(w, r && r.s)}><b>${esc(w.name)}</b><span>${RAR[w.rar].name}${r && r.f ? ', favorita' : ''}</span>${r && r.c > 1 ? `<em>×${r.c}</em>` : ''}</button>`;
const PANELS = {
  giro() {
    const L = luckNow(), w = hist[0] || P.w;
    return `<div class="split"><div class="pull" id="pull" style="--c:${RAR[w.rar].color}"><div class="rays"></div><div class="art"><img alt="" src="${thumb(w)}"></div><h2>${esc(w.name)}</h2><p>${hist[0] ? RAR[w.rar].name : 'Sua arma atual'}</p><div class="acts"><button class="btn pri" id="spin2" data-a="spin">Girar</button><button class="btn" id="auto2" data-a="auto" aria-pressed="${S.auto}">Auto</button></div></div>
      <div><h3 style="margin-top:0">Últimos giros</h3><div class="grid" id="hist">${hist.map(q => card(q)).join('') || '<p style="grid-column:1/-1">Suas armas aparecem aqui.</p>'}</div><h3>Chances${L > 1 ? ' com 2× sorte' : ''}</h3><table>${RAR.map((r, i) => `<tr><td style="--c:${r.color}">${r.name}</td><td>${pct(odds(L)[i])}</td></tr>`).join('')}</table></div></div>`;
  },
  visual() {
    const row = (k, n) => `<b>${n}</b><div class="dots">${LOOK[k].map((c, i) => `<button class="dot" style="--k:${c}" data-l="${k}" data-v="${i}" aria-label="${n} ${i + 1}" aria-pressed="${S.look[k] === i}"></button>`).join('')}</div>`;
    return `<b>Cabeça</b><div class="chips" style="margin-top:6px">${HATS.map((h, i) => `<button class="chip" data-l="hat" data-v="${i}" aria-pressed="${S.look.hat === i}">${h}</button>`).join('')}</div>${row('cloth', 'Roupa')}${row('trim', 'Detalhes')}${row('pants', 'Calça')}${row('skin', 'Pele')}<b>Cachecol</b><div class="chips" style="margin-top:6px">${['Sem', 'Com'].map((h, i) => `<button class="chip" data-l="scarf" data-v="${i}" aria-pressed="${S.look.scarf === i}">${h}</button>`).join('')}</div>`;
  },
  arsenal() {
    const own = WPN.filter(w => S.w[w.id] && S.w[w.id].c > 0).sort((a, b) => b.rar - a.rar || a.i - b.i), l = own.filter(w => filt < 0 || w.rar === filt);
    if (!sel || !S.w[sel] || S.w[sel].c < 1) sel = S.eq; const w = BY_ID[sel], r = S.w[sel], R = RAR[w.rar];
    const tag = w === FIST ? 'Arma inicial' : R.name + ' · ' + oneIn(R.p / POOL[w.rar].length);
    return `<div class="split"><section class="detail" style="--c:${R.color}"><div class="pv" id="pv" data-t="<span>${tag}</span>"><span>${tag}</span></div><div class="inf"><h2>${esc(r.s ? w.skin.name : w.name)}</h2><p>Dano ${R.mult.toLocaleString('pt-BR', { minimumFractionDigits: 3 })}× · ${r.k} kills com ela</p>
      ${w.ab.map((a, i) => `<div class="ab"><i>${i + 1}</i><span><b>${esc(a.name)}</b><br>${esc(a.desc[0].toUpperCase() + a.desc.slice(1))}</span></div>`).join('')}<div class="ab"><i>F</i><span><b>Finalização</b><br>${esc(r.s ? w.skin.fin.name : w.fin.name)}</span></div>
      <p><b>Variação ${esc(w.skin.name)}</b> ${r.k >= 100 ? 'liberada' : `${r.k} de 100 kills`}</p><div class="meter"><i style="width:${Math.min(100, r.k)}%"></i></div>
      <div class="acts"><button class="btn pri" data-a="equip" ${S.eq === sel ? 'disabled' : ''}>${S.eq === sel ? 'Equipada' : 'Equipar'}</button>${r.k >= 100 ? `<button class="btn" data-a="skin">${r.s ? 'Visual padrão' : 'Usar variação'}</button>` : ''}${w === FIST ? '' : `<button class="btn" data-a="fav">${r.f ? 'Desfavoritar' : 'Favoritar'}</button><button class="btn" data-a="del" ${r.f || S.eq === sel ? 'disabled' : ''}>Excluir</button>`}</div></div></section>
      <div><div class="chips row">${[-1, ...new Set(own.map(w => w.rar))].map(i => `<button class="chip" data-f="${i}" aria-pressed="${filt === i}">${i < 0 ? 'Todas ' + own.length : RAR[i].name}</button>`).join('')}</div>
      <div class="grid">${l.map(w => card(w, S.w[w.id])).join('')}</div>
      <h3>Limpeza automática</h3><p>Exclui ao girar as raridades marcadas. Favoritas e Mítico ou melhor ficam protegidas.</p><div class="chips">${RAR.slice(0, 5).map(r => `<button class="chip" data-d="${r.i}" aria-pressed="${S.del.includes(r.i)}">${r.name}</button>`).join('')}</div>
      <div class="acts"><button class="btn" data-a="mass" ${S.del.length ? '' : 'disabled'}>Excluir agora as marcadas</button></div></div></div>`;
  },
  indice() {
    const L = luckNow(), p = odds(L), got = POOL.flat().filter(w => S.w[w.id]).length;
    return `<h2>${got} de 75 armas encontradas</h2><p>${nf.format(S.spins)} giros feitos. ${L > 1 ? 'Chances já com 2× sorte ativa.' : 'Chances do giro grátis, somando 100%.'}</p>` + RAR.slice().reverse().map(r => `<h3 class="rh" style="--c:${r.color}">${r.name}<span>${pct(p[r.i])} · cada arma ${pct(p[r.i] / POOL[r.i].length)}</span></h3><div class="grid mini">${POOL[r.i].map(w => S.w[w.id] ? card(w) : `<div class="card no" style="--c:${r.color}"><img alt="" ${pic(w)}><b>${esc(w.name)}</b></div>`).join('')}</div>`).join('');
  },
  loja() {
    const it = (k, t, d, c, on) => `<div class="item">${ic(k === 'luck' ? 'giro' : 'duelo')}<div><b>${t}</b><p>${d}${on > Date.now() ? ' Ativo agora; comprar soma mais 15 min.' : ''}</p></div><button class="btn pri" data-b="${k}" ${S.coins < c ? 'disabled' : ''}>${c} moedas</button></div>`;
    return `<p>Cada kill na arena dá 10 moedas. Nada aqui custa dinheiro de verdade.</p>${it('luck', '2× sorte por 15 min', 'Dobra a chance de Épico para cima. O excesso sai do Comum.', 500, S.luck)}${it('dk', '2× kills por 15 min', 'Dobra o placar. Não muda moedas nem variações.', 400, S.dk)}
      <h3>Chances ${luckNow() > 1 ? 'com 2× sorte' : 'agora e com 2× sorte'}</h3><table><tr><th>Raridade</th><th>Normal</th><th>2× sorte</th></tr>${RAR.map((r, i) => `<tr><td style="--c:${r.color}">${r.name}</td><td>${pct(odds(1)[i])}</td><td>${pct(odds(2)[i])}</td></tr>`).join('')}</table>`;
  },
  missoes() {
    return `<p>${nf.format(S.done)} completas. Ao resgatar, aparece uma nova.</p>` + S.ms.map((m, i) => { const ok = m.v >= m.n; return `<div class="item">${ic({ kill: 'duelo', fin: 'espada', parry: 'escudo', spin: 'giro', combo: 'espada', streak: 'onda', dash: 'dash' }[m.k])}<div><b>${MISS[m.k][0].replace('#', m.n)}</b><div class="meter"><i style="width:${m.v / m.n * 100}%"></i></div><p>${m.v} de ${m.n}</p></div><button class="btn pri" data-m="${i}" ${ok ? '' : 'disabled'}>${ok ? 'Resgatar ' : ''}${missPay(m)} moedas</button></div>`; }).join('')
      + `<h3>Sua carreira</h3><div class="nums"><div><b>${nf.format(S.kills)}</b>kills</div><div><b>${nf.format(S.spins)}</b>giros</div><div><b>${WPN.filter(w => w !== FIST && S.w[w.id]).length}</b>armas achadas</div><div><b>${WPN.filter(w => S.w[w.id] && S.w[w.id].k >= 100).length}</b>variações</div><div><b>${S.rec.onda}</b>recorde de ondas</div><div><b>${S.rec.duelo}</b>duelos vencidos</div></div>`;
  },
  ajustes(msg) {
    const t = (k, n, d) => `<div class="item"><div><b>${n}</b><p>${d}</p></div><button class="sw" data-t="${k}" aria-pressed="${S[k]}" aria-label="${n}"></button></div>`;
    const pk = (k, n, l) => `<div class="item col"><b>${n}</b><div class="chips">${l.map(([v, x]) => `<button class="chip" data-k="${k}" data-v="${v}" aria-pressed="${S[k] === v}">${x}</button>`).join('')}</div></div>`;
    return `${window.App ? pk('ori', 'Posição da tela', [['auto', 'Automática'], ['land', 'Deitada'], ['port', 'Em pé']]) : ''}${pk('dif', 'Bots', DIFS)}${pk('bs', 'Tamanho dos botões', [[.85, 'Pequeno'], [1, 'Médio'], [1.18, 'Grande']])}${t('left', 'Modo canhoto', 'Troca os botões e o direcional de lado.')}${t('vib', 'Vibração', 'Treme nos golpes, se o aparelho permitir.')}${t('mus', 'Música', 'Tambores e cordas.')}${t('snd', 'Som', 'Efeitos de golpe e giro.')}${t('cam', 'Câmera assistida', 'Vira sozinha para o inimigo mais próximo.')}${t('low', 'Efeitos baixos', 'Menos partículas e resolução menor. Ajuda em celular fraco.')}
      <h3>Como lutar</h3><p><b>Atacar</b> segure para o combo de 4. O último golpe derruba.</p><p><b>Defesa</b> segure para bloquear a frente. Toque no instante do golpe para dar parry.</p><p><b>Dash</b> desvia na direção do movimento e cancela os 3 primeiros golpes.</p><p><b>Anel vermelho</b> avisa quebra-defesa: não bloqueie, desvie.</p><p><b>No PC</b> WASD, clique ataca, F defende, Q dash, 1 e 2 habilidades, G gira.</p>
      <h3>Guardar progresso</h3><p>O jogo salva neste aparelho. O navegador e o aplicativo guardam separado: copie o código de um e cole no outro.</p><textarea id="code" rows="3" aria-label="Código de progresso" spellcheck="false">${btoa(JSON.stringify(S))}</textarea><div class="acts"><button class="btn" data-a="copy">Copiar código</button><button class="btn" data-a="import">Usar código colado</button></div><p role="status">${esc(msg || '')}</p>`;
  },
};
function ask(t, yes) { $('asktext').textContent = t; $('ask').hidden = false; $('yes').onclick = () => { $('ask').hidden = true; yes(); }; $('no').onclick = () => { $('ask').hidden = true; }; }
$('pbody').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return; const d = b.dataset, r = S.w[sel];
  if (d.l) { S.look[d.l] = +d.v; save(); P.setLook(myLook()); openPanel('visual'); return; }
  if (d.a === 'spin') return spin(); if (d.a === 'auto') { $('auto').click(); b.setAttribute('aria-pressed', S.auto); return; }
  if (d.w) { if (!S.w[d.w] || S.w[d.w].c < 1) return; sel = d.w; openPanel('arsenal'); $('pbody').scrollTop = 0; }
  if (d.f) { filt = +d.f; openPanel('arsenal'); }
  if (d.d) { const i = +d.d; S.del = S.del.includes(i) ? S.del.filter(x => x !== i) : [...S.del, i]; save(); openPanel('arsenal'); }
  if (d.t) { S[d.t] = !S[d.t]; save(); if (d.t === 'low') { quality = 1; setTier(2); } resize(); layout(); openPanel('ajustes'); }
  if (d.k) { S[d.k] = d.k === 'ori' ? d.v : +d.v; save(); layout(); orient(); openPanel('ajustes'); }
  if (d.m) { const m = S.ms[+d.m]; if (m && m.v >= m.n) { S.coins += missPay(m); S.done++; S.ms.splice(+d.m, 1); fillMiss(); save(); snd('get'); hudNow = true; openPanel('missoes'); } }
  if (d.b) { const c = d.b === 'luck' ? 500 : 400; if (S.coins >= c) { S.coins -= c; S[d.b] = Math.max(Date.now(), S[d.b]) + 9e5; save(); snd('get'); openPanel('loja'); } }
  if (d.a === 'equip') { if (!P.free() || (!isSafe(P.z) && now - P.lastHurt < 2)) { b.textContent = 'Espere sair do golpe'; return; } equip(sel); tut('equip'); hudNow = true; openPanel('arsenal'); }
  if (d.a === 'fav') { r.f = !r.f; save(); openPanel('arsenal'); }
  if (d.a === 'skin') { r.s = !r.s; if (S.eq === sel) equip(sel); save(); openPanel('arsenal'); }
  if (d.a === 'del') ask(`Excluir ${BY_ID[sel].name}${r.c > 1 ? ' (todas as ' + r.c + ')' : ''}? Kills e variação ficam guardadas.`, () => { r.c = 0; sel = null; save(); openPanel('arsenal'); });
  if (d.a === 'mass') { const l = WPN.filter(w => w !== FIST && S.del.includes(w.rar) && S.w[w.id] && S.w[w.id].c && !S.w[w.id].f && S.eq !== w.id); ask(l.length ? `Excluir ${l.length} armas das raridades marcadas?` : 'Nenhuma arma para excluir.', () => { l.forEach(w => S.w[w.id].c = 0); save(); openPanel('arsenal'); }); }
  if (d.a === 'copy') { const t = $('code'); t.select(); Promise.resolve().then(() => navigator.clipboard.writeText(t.value)).then(() => b.textContent = 'Copiado', () => b.textContent = 'Selecionado: copie pelo menu'); }
  if (d.a === 'import') { let o; try { o = JSON.parse(atob($('code').value.trim())); } catch (x) {} if (!o || !o.w) return openPanel('ajustes', 'Esse código não é válido.'); ask('Trocar o progresso atual pelo do código?', () => { loadSave(o); equip(S.eq); save(); hudNow = true; openPanel('ajustes', 'Progresso carregado.'); }); }
});
const FS = document.documentElement;
async function goFull() { try { if (document.fullscreenElement) await document.exitFullscreen(); else await (FS.requestFullscreen ? FS.requestFullscreen({ navigationUI: 'hide' }) : FS.webkitRequestFullscreen()); } catch (e) { banner('Tela cheia não é permitida aqui', 'Tente abrir em outro navegador', '#711520'); } }
$('ptabs').addEventListener('click', e => { const b = e.target.closest('button'); if (b) openPanel(b.dataset.p); });
$('phead').addEventListener('click', e => { if (e.target.closest('[data-x]')) closePanel(); });
function layout() { document.body.classList.toggle('lh', S.left); $('pad').style.setProperty('--s', S.bs * (innerHeight < 400 ? .92 : 1)); }
layout(); addEventListener('resize', layout);
const orient = () => window.App && window.App.orient(S.ori); orient();
$('pausar').onclick = () => screen_('pause'); $('skip').onclick = () => { S.tut = 99; save(); hudNow = true; };
$('menu').onclick = () => openPanel('arsenal'); $('spin').onclick = spin;
$('auto').onclick = () => { S.auto = !S.auto; $('auto').setAttribute('aria-pressed', S.auto); save(); }; $('auto').setAttribute('aria-pressed', S.auto);

// ---------- toque ----------
const turn = (dx, dy) => { cam.yaw -= dx * .0065; cam.pitch = clamp(cam.pitch + dy * .004, .08, 1.1); cam.touch = now; }; // arrastar a partir de um botão também vira a câmera
const press = (id, dn, up) => { const e = $(id); e.addEventListener('pointerdown', x => { x.preventDefault(); x.stopPropagation(); audio(); try { e.setPointerCapture(x.pointerId); } catch (q) {} e.classList.add('dn'); lx = x.clientX; ly = x.clientY; dn(); }); let lx, ly; e.addEventListener('pointermove', x => { if (!e.classList.contains('dn') || x.pointerType === 'mouse') return; const dx = x.clientX - lx, dy = x.clientY - ly; if (Math.abs(dx) + Math.abs(dy) < 2) return; turn(dx, dy); lx = x.clientX; ly = x.clientY; }); for (const k of ['pointerup', 'pointercancel', 'lostpointercapture']) e.addEventListener(k, () => { e.classList.remove('dn'); up && up(); }); };
press('ba', () => { hold.atk = true; attack(P); }, () => hold.atk = false); press('bk', () => { hold.block = true; setBlock(P, true); }, () => hold.block = false);
press('bd', doDash); press('b1', () => skill(P, 0)); press('b2', () => skill(P, 1));
let jid = null, cid = null, jx, jy, cx, cy;
$('c').addEventListener('pointerdown', e => {
  if (e.pointerType === 'mouse') { if (e.button === 0) { hold.atk = true; attack(P); } else { cid = e.pointerId; cx = e.clientX; cy = e.clientY; } return; }
  if ((e.clientX < innerWidth * .5) !== S.left && jid === null) { jid = e.pointerId; jx = e.clientX; jy = e.clientY; $('joy').style.cssText = `left:${jx}px;right:auto;top:${jy}px;opacity:1`; } else if (cid === null) { cid = e.pointerId; cx = e.clientX; cy = e.clientY; }
});
addEventListener('pointermove', e => {
  if (e.pointerId === jid) { let x = e.clientX - jx, y = e.clientY - jy, l = Math.hypot(x, y), m = 46; if (l > m) { x *= m / l; y *= m / l; } joy.x = l > 7 ? x / m : 0; joy.y = l > 7 ? y / m : 0; $('knob').style.transform = `translate(${x}px,${y}px)`; }
  else if (e.pointerId === cid) { turn(e.clientX - cx, e.clientY - cy); cx = e.clientX; cy = e.clientY; }
});
const upP = e => { if (e.pointerId === jid) { jid = null; joy.x = joy.y = 0; $('joy').style.cssText = ''; $('knob').style.transform = ''; } if (e.pointerId === cid) cid = null; if (e.pointerType === 'mouse') hold.atk = false; };
addEventListener('pointerup', upP); addEventListener('pointercancel', upP); addEventListener('contextmenu', e => { if (e.target.tagName !== 'TEXTAREA') e.preventDefault(); });
if (matchMedia('(hover:hover) and (pointer:fine)').matches) document.body.classList.add('pc');

try { const h = window.claude && window.claude.hot; if (h && h.snapshot) h.snapshot(() => { flush(); return {}; }); } catch (e) {}
addEventListener('visibilitychange', () => { if (document.hidden && !scr && !panel) screen_('pause'); if (document.hidden && AC) AC.suspend(); });
startMode('menu'); screen_('title'); $('load').remove(); requestAnimationFrame(frame);
