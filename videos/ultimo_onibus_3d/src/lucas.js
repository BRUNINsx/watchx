import * as THREE from 'three';import {toon,mesh,loadModel,V3,K,sm,ss,clamp,lerp,hash,vnoise,fbm,G} from './engine.js';
const D2=Math.PI/180;
/* ============ rosto desenhado (canvas projetado na malha) ============ */
export class Face{constructor(){this.c=document.createElement('canvas');this.c.width=this.c.height=1024;this.x=this.c.getContext('2d');this.t=new THREE.CanvasTexture(this.c);this.t.colorSpace=THREE.SRGBColorSpace;this.t.anisotropy=4;this.t.generateMipmaps=true;this.t.minFilter=THREE.LinearMipmapLinearFilter;this.last=''}
 draw(e){e=Object.assign({lx:0,ly:0,open:1,pupil:1,brow:0,tilt:0,mouth:0,mw:1,frown:0,grit:0,shade:0,sweat:0,tear:0,blood:0,squint:0},e);const key=JSON.stringify(e,(k,v)=>typeof v==='number'?+v.toFixed(3):v);if(key===this.last)return;this.last=key;
  const x=this.x;x.clearRect(0,0,1024,1024);x.lineCap=x.lineJoin='round';const INK='#15131a';
  if(e.shade>0){const g=x.createLinearGradient(0,250,0,640);g.addColorStop(0,`rgba(52,44,84,${.62*e.shade})`);g.addColorStop(.55,`rgba(70,54,92,${.40*e.shade})`);g.addColorStop(1,'rgba(80,60,90,0)');x.fillStyle=g;x.fillRect(60,150,904,520)}
  for(const s of[-1,1]){const cx=512+s*196,cy=520,hw=112,o=clamp(e.open,0,1.6),up=112*Math.min(o,1)+40*Math.max(0,o-1),lo=66*Math.min(1,.35+o*.65)+34*Math.max(0,o-1)-26*e.squint;x.save();x.translate(cx,cy);x.scale(s*.90,.80); // +x = lado externo
   if(e.shade>0||e.open>1.15){x.strokeStyle=`rgba(84,50,70,${.5*Math.max(e.shade,.4)})`;x.lineWidth=7;x.beginPath();x.moveTo(-70,lo+26);x.quadraticCurveTo(0,lo+52,78,lo+18);x.stroke()}
   const eye=()=>{x.beginPath();x.moveTo(-hw,14);x.bezierCurveTo(-hw*.72,-up*1.18,hw*.42,-up*1.42,hw,-8);x.bezierCurveTo(hw*.86,lo*.98,-hw*.45,lo*1.32,-hw,14);x.closePath()};
   if(o>.07){x.save();eye();x.clip();x.fillStyle='#fbf8f6';x.fillRect(-160,-220,320,400);
    const ir=(66)*(.62+.38*e.pupil),ix=s*e.lx*44-4,iy=-12+e.ly*36;const g=x.createRadialGradient(ix,iy+ir*.35,ir*.1,ix,iy,ir*1.15);g.addColorStop(0,'#a8693f');g.addColorStop(.55,'#6d3f28');g.addColorStop(1,'#2a1714');x.fillStyle=g;x.beginPath();x.ellipse(ix,iy,ir,ir*1.14,0,0,7);x.fill();x.lineWidth=8;x.strokeStyle='#1c1012';x.stroke();
    x.fillStyle='#0b080c';const pr=ir*(.30+.20*e.pupil);x.beginPath();x.ellipse(ix,iy,pr,pr*1.12,0,0,7);x.fill();
    x.fillStyle='#fff';x.beginPath();x.ellipse(ix+s*-ir*.34,iy-ir*.44,ir*.27,ir*.31,0,0,7);x.fill();x.globalAlpha=.75;x.beginPath();x.ellipse(ix+s*ir*.36,iy+ir*.48,ir*.13,ir*.13,0,0,7);x.fill();x.globalAlpha=1;
    const sh=x.createLinearGradient(0,-up,0,-up+80);sh.addColorStop(0,'rgba(60,45,80,.55)');sh.addColorStop(1,'rgba(60,45,80,0)');x.fillStyle=sh;x.fillRect(-160,-220,320,400);x.restore();
    x.strokeStyle='rgba(60,34,38,.85)';x.lineWidth=8;x.beginPath();x.moveTo(hw*.92,4);x.bezierCurveTo(hw*.80,lo*.98,-hw*.30,lo*1.28,-hw*.78,lo*.62);x.stroke()}
   // pálpebra superior: traço grosso afinando
   x.fillStyle=INK;x.beginPath();x.moveTo(-hw-4,18);x.bezierCurveTo(-hw*.74,-up*1.22-6,hw*.42,-up*1.48-10,hw+26,-22);x.lineTo(hw+8,2);x.bezierCurveTo(hw*.44,-up*1.30+16,-hw*.62,-up*1.02+14,-hw-4,18);x.closePath();x.fill();
   x.lineWidth=9;x.strokeStyle=INK;x.beginPath();x.moveTo(hw-2,-16);x.lineTo(hw+30,-34);x.stroke();
   if(o>.5){x.strokeStyle='rgba(120,74,58,.65)';x.lineWidth=6;x.beginPath();x.moveTo(-hw*.6,-up*1.12-20);x.quadraticCurveTo(hw*.1,-up*1.42-22,hw*.86,-up*.62-26);x.stroke()}
   // sobrancelha
   const by=-196-44*e.brow-30*Math.max(0,o-1),t=e.tilt*44;x.fillStyle=INK;x.beginPath();x.moveTo(-104,by+10-t);x.quadraticCurveTo(-6,by-46-t*.2,112,by+14+t*.7);x.quadraticCurveTo(0,by-16-t*.1,-100,by+36-t);x.closePath();x.fill();x.restore()}
  // nariz
  x.strokeStyle='rgba(140,84,62,.9)';x.lineWidth=8;x.beginPath();x.moveTo(500,642);x.quadraticCurveTo(516,656,534,640);x.stroke();
  // boca
  const my=790,w=62*e.mw,op=e.mouth;x.save();x.translate(512,my);
  if(op<.05&&!e.grit){x.strokeStyle='#5a2c2a';x.lineWidth=10;x.beginPath();x.moveTo(-w,6+e.frown*16);x.quadraticCurveTo(0,-2-e.frown*18,w,6+e.frown*16);x.stroke()}
  else{const h=24+118*op,W=w*(1+.25*op);const M=()=>{x.beginPath();x.moveTo(-W,-4+e.frown*18);x.bezierCurveTo(-W*.6,-26,W*.6,-26,W,-4+e.frown*18);x.bezierCurveTo(W*1.08,h*.7,W*.55,h,0,h);x.bezierCurveTo(-W*.55,h,-W*1.08,h*.7,-W,-4+e.frown*18);x.closePath()};
   M();x.fillStyle='#4a1420';x.fill();x.save();M();x.clip();x.fillStyle='#c4525c';x.beginPath();x.ellipse(0,h*1.02,W*.66,h*.42,0,0,7);x.fill();x.fillStyle='#f6f1ea';x.beginPath();x.moveTo(-W*1.2,-40);x.lineTo(W*1.2,-40);x.lineTo(W,-2+h*.10);x.quadraticCurveTo(0,8+h*.20,-W,-2+h*.10);x.closePath();x.fill();
   if(e.grit){x.fillStyle='#f6f1ea';x.fillRect(-W*1.2,-40,W*2.4,h+60);x.strokeStyle='rgba(60,30,40,.8)';x.lineWidth=5;x.beginPath();x.moveTo(-W*1.2,h*.42);x.lineTo(W*1.2,h*.42);for(let i=-4;i<=4;i++){x.moveTo(i*W*.24,-30);x.lineTo(i*W*.24,h+20)}x.stroke()}
   x.restore();M();x.strokeStyle=INK;x.lineWidth=10;x.stroke()}
  x.restore();
  if(e.sweat>0)for(const[sx,sy,k]of[[196,360,1],[842,470,.8],[742,300,.7],[262,640,.6]]){const a=clamp(e.sweat*1.6-(1-k)*.8),y=sy+130*((e.sweat*k)%1);if(a<=0)continue;x.fillStyle=`rgba(206,232,255,${.85*a})`;x.strokeStyle=`rgba(40,60,90,${.7*a})`;x.lineWidth=4;x.beginPath();x.moveTo(sx,y-30);x.bezierCurveTo(sx+20,y+2,sx+16,y+24,sx,y+24);x.bezierCurveTo(sx-16,y+24,sx-20,y+2,sx,y-30);x.fill();x.stroke();x.fillStyle=`rgba(255,255,255,${.95*a})`;x.beginPath();x.arc(sx-6,y+6,5,0,7);x.fill()}
  if(e.blood>0){x.globalAlpha=e.blood;for(let i=0;i<30;i++){const a=hash(i*3+1),b=hash(i*3+2),r=3+16*hash(i*3+3)**3;x.fillStyle=i%4?'#7d0a10':'#a51019';x.beginPath();x.ellipse(620+a*230,560+b*250,r,r*(1+b*.6),a*3,0,7);x.fill()}
   x.strokeStyle='#8a0b12';for(const[a,b,l,w]of[[660,610,150,13],[728,650,110,10],[792,590,170,12]]){x.lineWidth=w;x.beginPath();x.moveTo(a,b);x.quadraticCurveTo(a+8,b+l*.5,a-4,b+l*e.blood);x.stroke()}x.globalAlpha=1}
  this.t.needsUpdate=true}}
/* ============ cabelo em mechas com mola ============ */
const HC=[0,1.556,-.022],HR=[.112,.115,.116];
export function makeHair(mat,seed=1){const cl=[];const R=i=>hash(i*7.3+seed*91);let n=0;const wr=a=>Math.abs(((a+540)%360)-180);
 // cada mecha: pontos [azimute, elevação, raio] da raiz à ponta (0° = frente, + = esquerda dele); w largura; k onde começa a afinar; lay camada; fr = franja
 const lock=(P,w,o={})=>cl.push(Object.assign({P,w,k:.42,lay:0,fr:0,flat:.34},o));
 // 1 · nuca: mechas curtas coladas ao pescoço
 for(let i=0;i<13;i++){const a=102+i*13+(R(n++)-.5)*6,s=a<180?-1:1;lock([[a,20,1.02],[a,-14,1.07],[a+s*3,-38,1.03],[a+s*(5+R(n)*5),-52-R(n++)*9,1.06+.05*R(n++)]],.052,{k:.5,lay:2})}
 // 2 · corpo: mechas largas que cobrem laterais e trás (a orelha fica à mostra)
 for(let i=0;i<17;i++){const a=70+i*13.8+(R(n++)-.5)*6,d=wr(a),t=d<112?lerp(4,-4,R(n++)):-14-R(n++)*12;lock([[a,74,1.10],[a+2,44,1.17],[a+(R(n++)-.5)*8,16,1.18],[a+(R(n++)-.5)*16,t,1.12+.06*R(n++)]],.080,{k:.55})}
 // 3 · topo: calota de mechas largas saindo do redemoinho
 for(let i=0;i<13;i++){const a=i*27.7+(R(n++)-.5)*8,f=wr(a)<62;lock([[a-60,101,1.15],[a-26,78,1.18],[a-10,62,1.195],[a,44,1.20],[a+(R(n++)-.5)*14,(f?26:18)-R(n++)*8,1.16]],.092,{k:.6})}
 // 4 · pontas viradas para fora: três alturas, como na ficha
 for(const s of[-1,1]){const j=()=>(R(n++)-.5)*7;
  lock([[s*58+j(),62,1.12],[s*74,34,1.21],[s*82,14,1.27],[s*86,4,1.41],[s*88,4,1.60]],.084,{k:.28});           // lateral, acima da orelha
  lock([[s*96+j(),58,1.12],[s*106,30,1.21],[s*112,8,1.27],[s*116,-3,1.39],[s*117,-4,1.55]],.084,{k:.28});
  lock([[s*122+j(),52,1.12],[s*132,22,1.22],[s*138,0,1.26],[s*142,-10,1.36],[s*143,-10,1.48]],.068,{k:.36});
  lock([[s*30+j(),70,1.12],[s*58,56,1.21],[s*74,43,1.29],[s*82,35,1.41],[s*87,33,1.55+s*.04]],.084,{k:.22});         // alto da cabeça
  lock([[s*92+j(),70,1.12],[s*116,52,1.20],[s*128,39,1.28],[s*135,31,1.39],[s*139,29,1.52]],.080,{k:.22});
  lock([[s*150+j(),60,1.12],[s*160,32,1.21],[s*165,12,1.27],[s*168,4,1.38],[s*170,5,1.49]],.066,{k:.34});
  lock([[s*50,40,1.10],[s*66,16,1.16],[s*74,0,1.17],[s*79,-9,1.23],[s*83,-12,1.33]],.046,{k:.36});            // atrás da costeleta
  lock([[s*108,10,1.06],[s*114,-18,1.10],[s*118,-38,1.13],[s*121,-50,1.22]],.046,{k:.4,lay:2});                  // ponta atrás da orelha
  lock([[s*46,52,1.08],[s*60,22,1.12],[s*62,-8,1.09],[s*61,-26,1.055],[s*57,-37,1.05]],.046,{k:.46,fr:1,lay:1})} // costeleta na frente da orelha
 // 5 · fios rebeldes no redemoinho
 const X=(p,w,o)=>lock(p.map(q=>[...q,1]),w,Object.assign({up:1,lay:1},o));
 X([[.34,.98,-.30],[.34,1.16,-.36],[.29,1.31,-.38],[.15,1.41,-.36],[-.06,1.45,-.32]],.056,{k:.20});
 X([[.30,1.00,-.34],[.40,1.15,-.42],[.55,1.22,-.48],[.70,1.20,-.54],[.84,1.10,-.58]],.050,{k:.22});
 X([[-.05,1.06,.12],[-.16,1.17,.28],[-.27,1.22,.42],[-.38,1.26,.55],[-.47,1.33,.66]],.066,{k:.18});
 // 6 · franja: mecha grande no meio, vãos na testa, pontas em gancho
 const F=(a0,a1,a2,a3,e,w,r=0,k=.44)=>lock([[a0,72,1.12],[a1,44,1.21+r],[lerp(a1,a2,.75),20,1.20+r],[a2,lerp(20,e,.62),1.15+r],[a3,e,1.10+r]],w,{k,fr:1,lay:1});
 F(-30,-50,-56,-53,-19,.062,0,.32);F(-22,-38,-42,-37,-11,.058,.012,.32);
 F(18,6,-3,-12,-19,.094,.03,.30);F(8,-10,-20,-25,-8,.058,.018,.32);F(24,17,12,4,-10,.060,.04,.30);
 F(28,32,33,26,-8,.060,.012,.32);F(34,46,50,44,-17,.064,0,.32);F(40,56,61,56,-23,.056,-.005,.32);
 // 7 · camada de cima da franja
 F(-10,-30,-40,-46,9,.082,.045,.5);F(30,34,44,52,8,.084,.045,.5);F(6,10,16,24,11,.082,.055,.5);F(-4,-8,-18,-30,13,.080,.055,.5);
 const S=20,Q=10,V=cl.length*(S+1)*Q,pos=new Float32Array(V*3),nor=new Float32Array(V*3),pid=new Float32Array(V),tt=new Float32Array(V),idx=[];const C=V3(...HC),dir=(a,e,r,x)=>x?V3(HC[0]+a*HR[0],HC[1]+e*HR[1],HC[2]+r*HR[2]):V3(HC[0]+Math.sin(a*D2)*Math.cos(e*D2)*HR[0]*r,HC[1]+Math.sin(e*D2)*HR[1]*r,HC[2]+Math.cos(a*D2)*Math.cos(e*D2)*HR[2]*r);let o=0;
 cl.forEach((c,ci)=>{const cv=new THREE.CatmullRomCurve3(c.P.map(p=>dir(...p)),false,'centripetal'),P=t=>cv.getPointAt(clamp(t));
  c.root=P(0);c.tip=P(1);c.off=V3();c.vel=V3();c.f=(c.fr?3.0:2.3)+R(900+ci)*1.3;c.m=clamp(c.root.distanceTo(c.tip)/.12,.3,1.3)*(c.up?1.25:1);
  for(let i=0;i<=S;i++){const t=i/S,a=P(t),T=P(t+.02).sub(P(t-.02)).normalize(),O=a.clone().sub(C),N=O.clone().addScaledVector(T,-O.dot(T)).normalize(),B=T.clone().cross(N);O.normalize();
   const w=c.w*.5*(t<c.k?lerp(.70,1,Math.sin(t/c.k*Math.PI/2)):Math.max(.010,1-Math.pow((t-c.k)/(1-c.k),1.45))),h=Math.min(w*c.flat*1.25,.0125);
   for(let j=0;j<Q;j++){const q=j/Q*Math.PI*2,cu=Math.cos(q),su=Math.sin(q),v=a.clone().addScaledVector(B,cu*w).addScaledVector(N,su*h-(cu*cu)*w*.16),nn=B.clone().multiplyScalar(cu*h).addScaledVector(N,su*w).normalize().lerp(O,.55).normalize();const k=o+i*Q+j;pos.set([v.x,v.y,v.z],k*3);nor.set([nn.x,nn.y,nn.z],k*3);pid[k]=0;tt[k]=t}
   if(i<S)for(let j=0;j<Q;j++){const a1=o+i*Q+j,b1=o+i*Q+(j+1)%Q;idx.push(a1,a1+Q,b1,b1,a1+Q,b1+Q)}}
  c.o=o;c.n=(S+1)*Q;o+=c.n});
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.BufferAttribute(pos,3));g.setAttribute('normal',new THREE.BufferAttribute(nor,3));g.setAttribute('pid',new THREE.BufferAttribute(pid,1));g.setAttribute('ht',new THREE.BufferAttribute(tt,1));g.setIndex(idx);
 const m=new THREE.Mesh(g,mat);m.castShadow=m.receiveShadow=true;m.frustumCulled=false;const base=pos.slice();
 return {m,cl,apply(){for(const c of cl){const a=c.off;for(let k=c.o;k<c.o+c.n;k++){const t=tt[k],f=t*t*.75+t*.25;pos[k*3]=base[k*3]+a.x*f;pos[k*3+1]=base[k*3+1]+a.y*f;pos[k*3+2]=base[k*3+2]+a.z*f}}g.attributes.position.needsUpdate=true}}}
/* cor quase neutra em qualquer luz + brilho em zigue-zague desenhado, como na ficha */
const HAIR_PARS=`varying float vHt; float tri(float x){return abs(fract(x)-.5)*4.-1.;}
 float zig(vec2 p,float c,float w,float n,float a){float x=p.x-c; x=mod(x+180.,360.)-180.; x/=w; float m=1.-smoothstep(.78,1.,abs(x)); float d=abs(p.y-a*tri(x*n+.25)); return m*(1.-smoothstep(.75,1.15,d/(2.5*(1.-.6*x*x))));}`;
const HAIR_LAST=`{float Y=dot(outgoingLight,vec3(.30,.55,.15)); outgoingLight=mix(outgoingLight,Y*vec3(1.0,.965,1.10),.72);
 vec3 hq=(vRest-vec3(0.,1.556,-.022))/vec3(.112,.115,.116); float r0=length(hq); vec2 p=vec2(degrees(atan(hq.x,hq.z)),degrees(asin(clamp(hq.y/r0,-1.,1.)))-41.);
 float z=0.; for(int i=0;i<4;i++){float c=45.+90.*float(i); z=max(z,zig(p,c,17.,1.05,6.5)); z=max(z,zig(p+vec2(0.,1.5),c+27.,4.5,.5,4.)); z=max(z,zig(p+vec2(0.,-1.),c-28.,5.,.5,4.5));}
 vec3 L=normalize((viewMatrix*vec4(.1,1.,.5,0.)).xyz); outgoingLight+=vec3(.060,.060,.075)*z*(.35+min(1.,Y*22.))*smoothstep(-.1,.3,dot(normal,L));}`;
/* ============ sangue na mão (espaço de repouso da mão) ============ */
const BLOOD_PARS=`uniform float uCut,uFlow; uniform mat3 uHR; uniform vec3 uHO; uniform float uTS,uDir;`;
const BLOOD_FRAG=`
 if(uCut>0.){vec3 h=(vRest-uHO)*uHR; h.x*=uTS; float pal=smoothstep(-.004,.004,h.z);
  float cx=clamp((h.x+.030)/.060,0.,1.); float cy=-.068+.009*sin(cx*3.0)+cx*.012; float dcut=abs(h.y-cy); float inx=smoothstep(-.036,-.030,h.x)*(1.-smoothstep(.028,.034,h.x));
  float gash=(1.-smoothstep(.0014,.0030,dcut+.0016*(1.-sin(cx*3.14))))*inx*pal*step(.001,uCut);
  float pool=1.-smoothstep(uFlow*.018-.002,uFlow*.018+.001,dcut+.006*(n3(vRest*260.)-.5)+(1.-inx)*.02); pool*=pal;
  float run=0.; for(int i=0;i<8;i++){float fi=float(i),r1=fract(sin(fi*12.99+1.)*43758.5),r2=fract(sin(fi*78.2+2.)*43758.5); float rx=-.030+.0082*fi+.004*(r2-.5); float len=uFlow*(.022+.085*r1*r1+.02*r2); for(int sg=0;sg<2;sg++){float L0=len;if(sg==1)len*=.62;float aa=(h.y-cy)*uDir*(sg==0?1.:-1.); float mx=h.x-rx-.0022*sin(aa*95.+fi*2.7)-.0012*sin(aa*240.+fi); float w=(.0010+.0021*r2)*(1.+.55*smoothstep(len-.010,len,aa))*(1.-.30*smoothstep(0.,len*.6,aa)*(1.-smoothstep(len-.012,len,aa))); float dd=length(vec2(mx,max(aa-len,0.)+max(-aa,0.)))-w; run=max(run,1.-smoothstep(-.0003,.0003,dd));len=L0;}}
  float b=max(pool,run*smoothstep(.1,.3,uFlow)); vec3 bc=mix(vec3(.36,.006,.012),vec3(.20,.0,.008),n3(vRest*90.)); diffuseColor.rgb=mix(diffuseColor.rgb,bc,b); diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.035,.0,.002),gash); specK=max(specK,b*.45); idAdd+=b*.0;}
`;
export async function makeLucas(o={}){const face=new Face();const hands=[];const M=await loadModel('lucas',p=>{const id=10;
  if(p.mat.kind==='face')return toon({id,vc:1,soft:.45,key:'face',rim:.9,u:{uFace:{value:face.t},uEye:{value:o.eye??.10}},pars:'uniform sampler2D uFace;uniform float uEye;',frag:`vec2 fu=vec2((vRest.x+.11)/.22,(vRest.y-1.40)/.22); vec4 fc=texture2D(uFace,fu); float fm=step(.02,vRest.z)*step(0.,fu.y)*step(fu.y,1.); diffuseColor.rgb=mix(diffuseColor.rgb,fc.rgb,fc.a*fm); emi+=fc.rgb*smoothstep(.45,.9,min(fc.r,min(fc.g,fc.b)))*fc.a*fm*uEye;`});
  if(p.mat.kind==='skin'){const u={uCut:{value:0},uFlow:{value:0},uHR:{value:new THREE.Matrix3().set(...p.mat.handR)},uHO:{value:V3(...p.mat.handO)},uTS:{value:p.mat.side},uDir:{value:1}};const m=toon({id,vc:1,seam:1,soft:.4,key:'hand',u,pars:BLOOD_PARS,frag:BLOOD_FRAG});hands.push([p.name,u]);return m}
  if(p.mat.kind==='hair')return toon({id:18,color:0xa8a2a0,vc:1,soft:.1,rim:.1,key:'cap',frag:'idAdd=-vPid;'});
  if(p.mat.kind==='shoe')return toon({id,vc:1,seam:1,key:'shoe',soft:.2,spec:.2,rim:.6,frag:'diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.016,.016,.02),smoothstep(.47,.53,fract(vPid)));'});if(p.name==='strap')return toon({id,vc:1,rim:.3,key:'strap',u:o.su={uPull:{value:V3()},uGap:{value:0},uGp:{value:V3(-.05,1.235,.10)}},vpars:'uniform vec3 uPull,uGp;',pars:'uniform float uGap;uniform vec3 uGp;',vert:'{float gd=distance(position,uGp);transformed+=uPull*exp(-gd*gd/.016);}',frag:'if(uGap>0.&&distance(vRest,uGp)<uGap)discard;'});if(p.mat.kind==='bag')return toon({id,vc:1,seam:p.mat.seam,rim:.35,soft:.15,spec:.35});
  return toon({id,vc:1,seam:p.mat.seam,soft:.18,u:{uStain:{value:0}},key:'cloth',pars:'uniform float uStain;',frag:`float wv=n3(vRest*vec3(420.,420.,420.));diffuseColor.rgb*=.95+.08*wv; if(uStain>0.){float st=smoothstep(.62-.25*uStain,.70-.25*uStain,fb3(vRest*14.))*smoothstep(1.0,1.2,vRest.y+.1*vRest.x);float dw=distance(vRest,vec3(.441,.900,.008));st=(1.-smoothstep(.02+.07*uStain,.028+.07*uStain,dw+.05*(fb3(vRest*26.)-.5)+.02*(n3(vRest*vec3(90.,12.,90.))-.5)));diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.10,.002,.006),st);specK=st*.8;}`})});
 const hm=toon({color:0x1d1b22,id:18,soft:.10,rim:.10,side:THREE.DoubleSide,key:'hair2',vpars:'attribute float ht;varying float vHt;',vert:'vHt=ht;',pars:HAIR_PARS,frag:'',last:HAIR_LAST});
 const hair=makeHair(hm,o.seed||3),hg=new THREE.Group();hg.position.set(0,-M.rest.head.y,-M.rest.head.z);hg.add(hair.m);M.bones.head.add(hg);M.bones.head.scale.setScalar(1.13);
 M.su=o.su;M.face=face;M.hair=hair;M.hands=Object.fromEntries(hands);M.group.traverse(x=>{if(x.isMesh)x.userData.who='lucas'});face.draw({});return new Rig(M)}

/* ============ rig ============ */
const _q=new THREE.Quaternion(),_q2=new THREE.Quaternion(),_v=V3(),_m=new THREE.Matrix4();
export class Rig{constructor(M){Object.assign(this,M);this.lenA=[M.rest.armL.distanceTo(M.rest.foreL),M.rest.foreL.distanceTo(M.rest.Lhand)];this.lenL=[M.rest.thighL.distanceTo(M.rest.shinL),M.rest.shinL.distanceTo(M.rest.footL)];this.reset()}
 reset(){for(const k in this.bones){this.bones[k].quaternion.identity()}const b=this.bones,r=this.rest;b.root.position.set(0,0,0);b.hips.position.copy(r.hips)}
 rot(n,x,y=0,z=0){this.bones[n].rotation.set(x*D2,y*D2,z*D2,'YXZ');return this}
 add(n,x,y=0,z=0){_q.setFromEuler(new THREE.Euler(x*D2,y*D2,z*D2,'YXZ'));this.bones[n].quaternion.multiply(_q);return this}
 upd(){this.bones.root.parent.updateMatrixWorld(true)}
 wp(n){return this.bones[n].getWorldPosition(V3())}
 /* aponta o osso n (eixo de repouso a->b) para a direção mundo d, com vetor de polo p */
 aim(n,child,d,pole,rpole){const b=this.bones[n],P=b.parent;const a=this.rest[child].clone().sub(this.rest[n]).normalize();const basis=(u,v)=>{const x=u.clone().normalize(),z=x.clone().cross(v).normalize(),y=z.clone().cross(x);return _m.clone().makeBasis(x,y,z)};
  const R0=basis(a,rpole),R1=basis(d,pole);const qw=new THREE.Quaternion().setFromRotationMatrix(R1.multiply(R0.transpose()));P.updateWorldMatrix(true,false);const pq=P.getWorldQuaternion(new THREE.Quaternion());b.quaternion.copy(pq.invert().multiply(qw));b.updateMatrixWorld(true)}
 ik(a,b,c,L,T,pole,rp){const A=this.wp(a),d=T.clone().sub(A);let l=clamp(d.length(),Math.abs(L[0]-L[1])+.002,(L[0]+L[1])*.9995);const n=d.clone().normalize();const ca=clamp((L[0]**2+l*l-L[1]**2)/(2*L[0]*l),-1,1),sa=Math.sqrt(1-ca*ca);const pp=pole.clone().addScaledVector(n,-pole.dot(n)).normalize();const E=A.clone().addScaledVector(n,L[0]*ca).addScaledVector(pp,L[0]*sa),W=A.clone().addScaledVector(n,l);
  this.aim(a,b,E.clone().sub(A),pp,rp);this.aim(b,c,W.clone().sub(E),pp,rp);return W}
 leg(S,T,pole){const w=this.group.scale.x;return this.ik('thigh'+S,'shin'+S,'foot'+S,[this.lenL[0]*w,this.lenL[1]*w],T,pole,V3(0,0,1))}
 arm(S,T,pole){const w=this.group.scale.x;return this.ik('arm'+S,'fore'+S,S+'hand',[this.lenA[0]*w,this.lenA[1]*w],T,pole,V3(0,0,-1))}
 /* orienta a mão: dir = para onde os dedos apontam, palm = normal da palma (mundo) */
 hand(S,dir,palm){const HR=new THREE.Matrix3().copy(this.hands['hand'+S].uHR.value);const e=HR.elements; // colunas x,y,z
  const y0=V3(e[3],e[4],e[5]).negate(),z0=V3(e[6],e[7],e[8]);const bs=(d,p)=>{const x=d.clone().normalize(),y=p.clone().addScaledVector(x,-p.dot(x)).normalize(),z=x.clone().cross(y);return new THREE.Matrix4().makeBasis(x,y,z)};
  const b=this.bones[S+'hand'];const qw=new THREE.Quaternion().setFromRotationMatrix(bs(dir,palm).multiply(bs(y0,z0).transpose()));b.parent.updateWorldMatrix(true,false);b.quaternion.copy(b.parent.getWorldQuaternion(new THREE.Quaternion()).invert().multiply(qw));b.updateMatrixWorld(true)}
 /* fecha dedos: c = [polegar, ind, med, anel, mín] 0..1 ; sp = abertura */
 fingers(S,c,sp=0){if(typeof c==='number')c=[c,c,c,c,c];const u=this.hands['hand'+S],e=u.uHR.value.elements,X=V3(e[0],e[1],e[2]),Z=V3(e[6],e[7],e[8]),ts=u.uTS.value;['index','middle','ring','pinky'].forEach((f,i)=>{const k=c[i+1];[62,82,58].forEach((mx,j)=>{const b=this.bones[S+f+(j+1)];b.quaternion.setFromAxisAngle(X,-mx*k*D2);if(j===0)b.quaternion.premultiply(_q.setFromAxisAngle(Z,ts*sp*[10,2,-7,-15][i]*D2))})});
  const t=c[0],Y=V3(e[3],e[4],e[5]),vh=(x,y,z)=>X.clone().multiplyScalar(x*ts).addScaledVector(Y,y).addScaledVector(Z,z).normalize();const d0=vh(.72,-.66,.22),d1=vh(.10,-.62,.78),bx=d1.clone().cross(vh(-1,-.25,.10)).normalize();
  this.bones[S+'thumb1'].quaternion.identity().slerp(_q.setFromUnitVectors(d0,d1),t);this.bones[S+'thumb2'].quaternion.setFromAxisAngle(bx,t*34*D2);this.bones[S+'thumb3'].quaternion.setFromAxisAngle(bx,t*52*D2)}
 /* cabelo: um passo de mola no espaço da cabeça */
 hairReset(){for(const c of this.hair.cl){c.raw=V3();c.off.set(0,0,0);c.vel.set(0,0,0);c.pw=null}}
 hairStep(dt,wind){const h=this.hair.m;h.updateWorldMatrix(true,false);const inv=_m.copy(h.matrixWorld).invert(),sc=h.getWorldScale(V3()).x;for(const c of this.hair.cl){const w=c.tip.clone().applyMatrix4(h.matrixWorld);if(!c.pw){c.pw=w.clone();c.pv=V3()}const v=w.clone().sub(c.pw).divideScalar(dt),a=v.clone().sub(c.pv).divideScalar(dt);c.pw.copy(w);c.pv.copy(v);
   const al=a.multiplyScalar(-1);if(al.length()>60)al.setLength(60);al.addScaledVector(v,-(.7+.22*v.length()));if(wind)al.add(wind);al.transformDirection?0:0;const L=al.length();const loc=L>1e-6?al.clone().transformDirection(inv).multiplyScalar(L/sc):al;const w0=2*Math.PI*c.f;loc.addScaledVector(c.raw,-w0*w0).addScaledVector(c.vel,-2*.20*w0);c.vel.addScaledVector(loc,dt);c.raw.addScaledVector(c.vel,dt);const m=.030*c.m*(c.fr?.5:1),q=c.raw.length();if(q>4*m)c.raw.setLength(4*m);c.off.copy(c.raw).multiplyScalar(q>1e-6?m*Math.tanh(q/m)/q:1)}}
}
