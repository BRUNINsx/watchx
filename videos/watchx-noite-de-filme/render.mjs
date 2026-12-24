// node render.mjs [--sheet=0.5,1,2.2] [--range=12:14] [--workers=4] [--out=arquivo]
// Sem opções: filme inteiro. Cada worker faz um trecho; os trechos são unidos sem recomprimir e recebem a trilha.
import { createRequire } from 'module'; import http from 'http'; import fs from 'fs'; import path from 'path'; import { spawn, execFileSync } from 'child_process'; import { fileURLToPath } from 'url';
const require = createRequire(import.meta.url); let pw; try { pw = require('playwright'); } catch { pw = require(execFileSync('npm', ['root', '-g']).toString().trim() + '/playwright'); }
const dir = path.dirname(fileURLToPath(import.meta.url)), arg = Object.fromEntries(process.argv.slice(2).map(a => a.replace(/^--/, '').split('='))), FPS = 30, OUT = path.join(dir, 'out'); fs.mkdirSync(OUT, { recursive: true });
const tipos = { '.html': 'text/html', '.js': 'text/javascript', '.png': 'image/png', '.svg': 'image/svg+xml', '.webp': 'image/webp', '.jpg': 'image/jpeg', '.ttf': 'font/ttf', '.woff2': 'font/woff2' };
const srv = http.createServer((q, r) => { const f = path.join(dir, decodeURIComponent(new URL(q.url, 'http://x').pathname)); if (!f.startsWith(dir) || !fs.existsSync(f)) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': tipos[path.extname(f)] ?? 'application/octet-stream' }); fs.createReadStream(f).pipe(r); });
await new Promise(r => srv.listen(0, '127.0.0.1', r)); const url = `http://127.0.0.1:${srv.address().port}/index.html`;
async function pagina() { const b = await pw.chromium.launch(), p = await b.newPage(); p.on('pageerror', e => { console.error('ERRO', e.message); process.exitCode = 1; }); p.on('console', m => m.type() === 'error' && !/favicon/.test(m.text() + m.location().url) && console.error(m.text())); await p.goto(url); await p.evaluate(() => window.pronto); return { b, p }; }
const t0 = Date.now(), nw = +(arg.workers ?? 4);
if (arg.sheet) {
  const ts = arg.sheet.split(',').map(Number), fila = ts.map((t, i) => [t, i]); const d = path.join(OUT, 'sheet'); fs.rmSync(d, { recursive: true, force: true }); fs.mkdirSync(d);
  await Promise.all(Array.from({ length: Math.min(nw, ts.length) }, async () => { const { b, p } = await pagina(); let q; while ((q = fila.shift())) { const c = Date.now(); fs.writeFileSync(path.join(d, String(q[1]).padStart(3, '0') + '.jpg'), Buffer.from(await p.evaluate(t => window.quadro(t), q[0]), 'base64')); if (arg.v !== undefined) console.log(q[0], Date.now() - c, 'ms'); } await b.close(); }));
  const col = Math.min(+(arg.col ?? 8), ts.length); execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', path.join(d, '%03d.jpg'), '-vf', `scale=${arg.w ?? 300}:-1,tile=${col}x${Math.ceil(ts.length / col)}`, '-frames:v', '1', arg.out ?? path.join(OUT, 'sheet.jpg')]);
} else {
  const [a, z] = (arg.range ?? '0:66').split(':').map(Number), f0 = Math.round(a * FPS), f1 = Math.round(z * FPS), TR = +(arg.tr ?? 30), tr = []; for (let f = f0; f < f1; f += TR) tr.push([f, Math.min(f1, f + TR)]);
  const seg = i => path.join(OUT, `seg_${String(i).padStart(3, '0')}.mp4`), fila = tr.map((v, i) => [...v, i]);
  await Promise.all(Array.from({ length: nw }, async () => { const { b, p } = await pagina(); let q; while ((q = fila.shift())) { const c = Date.now();
    const ff = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'image2pipe', '-c:v', 'mjpeg', '-framerate', String(FPS), '-i', '-', '-vf', 'scale=in_range=pc:out_range=tv:out_color_matrix=bt709,format=yuv420p', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '23', '-maxrate', '14M', '-bufsize', '28M', '-threads', '2', '-g', '30', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', seg(q[2])], { stdio: ['pipe', 'inherit', 'inherit'] }); const fim = new Promise((r, j) => ff.on('close', k => (k ? j(new Error('ffmpeg ' + k)) : r())));
    for (let f = q[0]; f < q[1]; f++) if (!ff.stdin.write(Buffer.from(await p.evaluate(t => window.quadro(t), f / FPS), 'base64'))) await new Promise(r => ff.stdin.once('drain', r)); ff.stdin.end(); await fim; console.log(`trecho ${q[2] + 1}/${tr.length} ${((Date.now() - c) / 1000).toFixed(1)}s`); } await b.close(); }));
  fs.writeFileSync(path.join(OUT, 'lista.txt'), tr.map((_, i) => `file '${seg(i)}'`).join('\n'));
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', path.join(OUT, 'lista.txt'), '-ss', String(a), '-t', String(z - a), '-i', path.join(dir, 'assets/trilha.wav'), '-map', '0:v', '-map', '1:a', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '256k', '-t', String(z - a), '-movflags', '+faststart', arg.out ?? path.join(OUT, 'watchx-noite-de-filme.mp4')], { stdio: 'inherit' }); tr.forEach((_, i) => fs.unlinkSync(seg(i)));
}
console.log(((Date.now() - t0) / 1000).toFixed(1) + 's'); srv.close();
