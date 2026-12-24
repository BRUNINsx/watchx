// node src/runtest.js folha saida.jpg [az] | num | video saida.mp4 az seg
const {chromium}=require('playwright');const {serve}=require('./serve.js');const fs=require('fs'),cp=require('child_process');
(async()=>{const [,,m,out,az='-90',sec='1.5']=process.argv;const {port,close}=await serve();const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});const p=await b.newPage();p.on('console',x=>{const t=x.text();if(!/GPU stall|will no longer/.test(t))console.log(t.slice(0,600))});p.on('pageerror',e=>console.log('ERR',e.message));
await p.goto(`http://localhost:${port}/src/runtest.html?w=${m==='video'?480:300}`);await p.waitForFunction('window.ready',null,{timeout:60000});const gr=async t=>Buffer.from((await p.evaluate(`draw(${t},${az})`)).split(',')[1],'base64');
if(m==='num')fs.writeFileSync(out,JSON.stringify(await p.evaluate('num()')));
else if(m==='folha'){const n=16,T=2.24/4.6;const ff=cp.spawn('ffmpeg',['-v','error','-y','-f','image2pipe','-c:v','mjpeg','-i','-','-vf','tile=8x2:padding=2','-frames:v','1','-update','1',out]);for(let i=0;i<n;i++)ff.stdin.write(await gr(i/n*T));ff.stdin.end();await new Promise(r=>ff.on('close',r))}
else{const ff=cp.spawn('ffmpeg',['-v','error','-y','-f','image2pipe','-c:v','mjpeg','-r','60','-i','-','-c:v','libx264','-crf','20','-pix_fmt','yuv420p',out]);for(let i=0;i<sec*60;i++)ff.stdin.write(await gr(i/60));ff.stdin.end();await new Promise(r=>ff.on('close',r))}
await b.close();close()})();
