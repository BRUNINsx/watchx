// Fotografa o site publicado em estados sucessivos, com três pessoas de demonstração na mesma sala.
// Uso: (npm i aedes ws) node broker.mjs & node capturar.cjs sala|solo|celular
// O broker local só substitui o servidor público de mensagens, bloqueado em alguns ambientes; site, sala, chat e call são os reais.
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const U = 'https://bruninsx.github.io/watchx/', DIR = path.join(__dirname, 'assets/site'), RET = {};
const init = () => { sessionStorage.setItem('wx.intro', '1'); const W = WebSocket; window.WebSocket = class extends W { constructor(u, p) { super(String(u).includes('broker.emqx.io') ? 'ws://127.0.0.1:8899' : u, p); } }; };
const D = { viewport: { width: 1280, height: 720 }, deviceScaleFactor: 2 }, F = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 3, isMobile: true, hasTouch: true };
(async () => {
  const b = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required', '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] });
  const novo = async (nome, o, entra = true) => { const c = await b.newContext({ locale: 'pt-BR', permissions: ['microphone', 'clipboard-read', 'clipboard-write'], ...o }); await c.addInitScript(init); const p = await c.newPage(); p.setDefaultTimeout(9000); await p.goto(U); await p.waitForTimeout(1200); if (entra) { await p.fill('input', nome); await p.click('text=Entrar no WatchX'); await p.waitForTimeout(1000); } return p; };
  const foto = async (p, n, sel = {}, op = {}) => { await p.screenshot({ path: `${DIR}/${n}.png`, ...op }); RET[n] = await p.evaluate(s => Object.fromEntries(Object.entries(s).map(([k, q]) => [k, [...document.querySelectorAll(q)].map(e => { const r = e.getBoundingClientRect(); return [r.x, r.y, r.width, r.height].map(v => +v.toFixed(1)); })])), sel); console.log(n); };
  const sem = (p, css) => p.evaluate(c => { let s = document.getElementById('zz') || document.head.appendChild(Object.assign(document.createElement('style'), { id: 'zz' })); s.textContent = c; }, css);
  const aba = (p, t) => p.click(`nav button[aria-label="${t}"]`), diz = async (p, t) => { await p.fill('input[placeholder="Mensagem…"]', t); await p.press('input[placeholder="Mensagem…"]', 'Enter'); await p.waitForTimeout(700); };
  const modo = process.argv[2];
  if (modo === 'sala') {
    const [lia, teo, bia] = await Promise.all([novo('Lia', D), novo('Theo', F), novo('Bia', { viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true })]);
    await aba(lia, 'Salas'); await lia.waitForTimeout(900); await foto(lia, 'sala0'); const cx = 'input[maxlength="80"]'; await lia.fill(cx, 'Sexta do'); await foto(lia, 'sala1'); await lia.fill(cx, 'Sexta do filme'); await foto(lia, 'sala2', { criar: '.card.cream .btn', cartao: '.card' });
    await lia.click('text=Criar sala'); await lia.waitForTimeout(4500); await foto(lia, 'criada1', { convidar: '.row .btn', copiar: '.tabs button' });
    await lia.click('text=Copiar convite'); await lia.waitForTimeout(350); await foto(lia, 'criada2', { aviso: '.toast' }); const link = await lia.evaluate(() => navigator.clipboard.readText());
    const ent = async p => { await p.evaluate(l => { location.hash = '#join=' + l.split('#join=')[1]; }, link); await p.waitForTimeout(3600); }; await ent(teo); await foto(teo, 'c-chat0', { msg: '.msg' }); await ent(bia); await lia.waitForTimeout(600); await foto(lia, 'criada3', { msg: '.msg' });
    let n = 1; for (const [p, t] of [[lia, 'Oi, turma!'], [teo, 'Cheguei! Pipoca pronta'], [bia, 'Qual filme hoje?'], [lia, 'Abri a votação']]) { await diz(p, t); await teo.waitForTimeout(300); await foto(teo, 'c-chat' + n, { msg: '.msg .body', quem: '.msg .who' }); n++; }
    await lia.click('text=Votação'); await lia.waitForTimeout(300); await lia.fill('input[placeholder="O que vamos assistir?"]', 'O que vamos assistir?'); await lia.fill('input[placeholder="Opção 1"]', 'Sintel'); await lia.fill('input[placeholder="Opção 2"]', 'Big Buck Bunny'); await lia.click('text=/^Opção$/'); await lia.fill('input[placeholder="Opção 3"]', 'Tears of Steel'); await lia.click('text=Abrir votação'); await lia.waitForTimeout(900);
    await teo.click('text=Votação'); await teo.waitForTimeout(700); await foto(teo, 'c-voto0', { v: '.vote', cartao: '.card' }); n = 1;
    for (const [p, v] of [[teo, 'Sintel'], [bia, 'Tears of Steel'], [lia, 'Sintel']]) { if (p === bia) { await p.click('text=Votação'); await p.waitForTimeout(300); } await p.click(`button.vote:has-text("${v}")`); await teo.waitForTimeout(1100); await foto(teo, 'c-voto' + n, { v: '.vote', cartao: '.card' }); n++; }
    await teo.click('.tabs button:nth-child(4)'); await teo.waitForTimeout(600); await foto(teo, 'c-call0', { bar: '.callbar', item: '.list .item' }); n = 1;
    for (const p of [lia, bia, teo]) { await p.click('text=Entrar na call'); await p.waitForTimeout(1500); if (p === teo) await p.waitForTimeout(2500); await foto(teo, 'c-call' + n, { bar: '.callbar', item: '.list .item' }); n++; }
  } else if (modo === 'chat') { // tela comprida só para recortar as mensagens inteiras
    const alto = { ...F, viewport: { width: 390, height: 1300 } }, [lia, teo, bia] = await Promise.all([novo('Lia', { viewport: D.viewport }), novo('Theo', alto), novo('Bia', { ...F, deviceScaleFactor: 1 })]);
    await aba(lia, 'Salas'); await lia.click('text=Criar sala'); await lia.waitForTimeout(3500); await lia.click('text=Copiar convite'); await lia.waitForTimeout(300); const link = await lia.evaluate(() => navigator.clipboard.readText());
    for (const p of [teo, bia]) { await p.evaluate(l => { location.hash = '#join=' + l.split('#join=')[1]; }, link); await p.waitForTimeout(3500); }
    for (const [p, t] of [[lia, 'Oi, turma!'], [teo, 'Cheguei! Pipoca pronta'], [bia, 'Qual filme hoje?'], [lia, 'Abri a votação'], [bia, 'Essa cena!'], [teo, 'Que lindo'], [lia, 'Mais um?']]) await diz(p, t);
    await teo.waitForTimeout(600); await sem(teo, '.composer,.nav-wrap{visibility:hidden!important}'); await foto(teo, 'recados', { msg: '.msg .body', quem: '.msg .who' });
  } else if (modo === 'player') { // player em tela cheia com o vídeo preto (.p) e branco (.b), e a lista de onde parou
    const p = await novo('Lia', D), toca = async (n, s) => { await p.locator('text=' + n).first().click(); await p.waitForTimeout(1200); await p.click('text=/^Assistir$/'); await p.waitForTimeout(800); await p.click('text=Tocar agora'); await p.waitForTimeout(4500); await p.evaluate(v => { const e = document.querySelector('video'); e.muted = true; e.currentTime = v; }, s); await p.waitForTimeout(3000); };
    await toca('Sintel', 28); await p.mouse.move(500, 300); await p.mouse.move(520, 310); await p.waitForTimeout(250);
    await sem(p, 'video{filter:brightness(0)!important}'); await foto(p, 'cheio.p'); await sem(p, 'video{filter:brightness(0) invert(1)!important}'); await foto(p, 'cheio.b'); await p.reload(); await p.waitForTimeout(3500);
    await toca('Tears of Steel', 330); await p.reload(); await p.waitForTimeout(2500); await toca('Big Buck Bunny', 200); await p.reload(); await p.waitForTimeout(6000);
    for (let i = 0; i < 6; i++) { const falta = await p.evaluate(() => [...document.querySelectorAll('.poster img')].slice(0, 3).some(i => !i.className.includes('ok'))); if (!falta) break; console.log('de novo'); await p.reload(); await p.waitForTimeout(5000); }
    await p.mouse.move(640, 400); await p.mouse.wheel(0, 560); await p.waitForTimeout(1200); await foto(p, 'continuar', { c: '.wide .art', nav: 'nav.nav' });
  } else if (modo === 'solo') {
    const p = await novo('Lia', D, false); n = 0; for (const t of ['', 'L', 'Li', 'Lia']) { await p.fill('input', t); await p.waitForTimeout(150); await foto(p, 'entrar' + n, { btn: '.btn' }); n++; }
    await p.click('text=Entrar no WatchX'); await p.waitForTimeout(5000); await foto(p, 'inicio', { nav: 'nav.nav', capa: '.hero' });
    const rola = async (nome) => { let h = 0; for (let i = 0; i < 6; i++) { await p.mouse.wheel(0, 500); await p.waitForTimeout(550); } await p.evaluate(() => scrollTo(0, 0)); await p.waitForTimeout(900); await sem(p, '.nav-wrap{display:none!important}'); await foto(p, nome, {}, { clip: { x: 0, y: 0, width: 1280, height: 1900 }, fullPage: true }); await sem(p, ''); };
    await rola('inicio-longo'); await aba(p, 'Cinema'); await p.waitForTimeout(6500); await foto(p, 'cinema', { nav: 'nav.nav', chips: '.chip' }); await rola('cinema-longo');
    await aba(p, 'YouTube'); await p.waitForTimeout(3000); await foto(p, 'youtube', { nav: 'nav.nav' }); await p.fill('input', 'youtu.be/eRsGyueVLvQ'); await p.waitForTimeout(1800); await foto(p, 'youtube2');
  }
  fs.writeFileSync(path.join(DIR, `ret-${modo}.json`), JSON.stringify(RET)); await b.close();
})().catch(e => { console.error('ERRO', e.message.slice(0, 500)); process.exit(1); });
