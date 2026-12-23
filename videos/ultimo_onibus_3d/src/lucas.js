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
export function makeHair(mat,seed=1){const cl=[];const R=i=>hash(i*7.3+seed*91);let n=0;
 // az0,el0 (raiz) -> az1,el1 (ponta); r = raio do corpo da mecha; fl = quanto a ponta vira para fora; w largura; cv = curva lateral
 const add=(az0,el0,az1,el1,r,fl,w,cv=0)=>cl.push({az0,el0,az1,el1,r,fl,w,cv,fr:Math.abs(az1)<60&&el1<10});
 const low=a=>{a=Math.abs(((a+540)%360)-180);return a<62?-2:a<88?-26:a<115?-22:a<140?-44:-52}; // linha do cabelo por azimute
 for(let i=0;i<26;i++){const a=i*360/26+R(n++)*6;if(Math.abs(((a+540)%360)-180)<52)continue;add(a,58,a+(R(n++)-.5)*18,low(a)-R(n++)*8,1.07,.05+R(n++)*.07,.058,(R(n++)-.5)*8)}
 for(let i=0;i<22;i++){const a=8+i*360/22+R(n++)*8;if(Math.abs(((a+540)%360)-180)<50)continue;add(a,74,a+(R(n++)-.5)*26,low(a)*.45+6-R(n++)*10,1.15,.10+R(n++)*.10,.064,(R(n++)-.5)*14)}
 for(let i=0;i<17;i++){const a=i*360/17+R(n++)*12;const f=Math.abs(((a+540)%360)-180)<60;add(a,87,a+(R(n++)-.5)*36,(f?34:24)-R(n++)*14,1.215,.05+R(n++)*.11,.070,(R(n++)-.5)*22)}
 for(const[a,e,r,w]of[[30,58,1.24,.034],[-48,54,1.24,.036],[100,52,1.25,.038],[-120,56,1.25,.036],[178,50,1.25,.040],[-12,66,1.25,.026]])add(a-20,88,a+26,e,r,.17,w,16);
 // costeletas e pontas laterais viradas
 for(const s of[-1,1]){add(s*78,50,s*70,-36,1.03,.02,.030,s*-6);add(s*84,54,s*82,-20,1.12,.16,.046,s*8);add(s*98,54,s*100,-6,1.20,.22,.050,s*10);add(s*118,52,s*122,-16,1.19,.22,.052,s*10);add(s*64,56,s*66,-14,1.11,.07,.040,s*4)}
 // franja: duas camadas até a sobrancelha
 for(const[a,b,e,w]of[[-56,-55,-13,.046],[-42,-38,-6,.046],[-28,-23,1,.044],[-14,-14,-7,.046],[0,3,-1,.044],[14,12,-8,.044],[28,31,0,.046],[42,40,-7,.046],[56,56,-14,.046]])add(a*.55,70,b,e,1.08,.035,w,(a>0?6:-6));
 for(const[a,b,e,w]of[[-48,-47,2,.052],[-32,-31,7,.052],[-18,-6,5,.050],[8,20,8,.052],[26,37,4,.052],[50,50,4,.050]])add(a*.4,82,b,e,1.145,.045,w,(b>0?10:-8));
 const S=14,Q=8,V=cl.length*(S+1)*Q,pos=new Float32Array(V*3),nor=new Float32Array(V*3),pid=new Float32Array(V),tt=new Float32Array(V),idx=[];const dir=(a,e,r)=>V3(HC[0]+Math.sin(a*D2)*Math.cos(e*D2)*HR[0]*r,HC[1]+Math.sin(e*D2)*HR[1]*r,HC[2]+Math.cos(a*D2)*Math.cos(e*D2)*HR[2]*r),C=V3(...HC);let o=0;
 cl.forEach((c,ci)=>{const P=t=>{const az=lerp(c.az0,c.az1,sm(0,.8,t))+c.cv*t*t,el=lerp(c.el0,c.el1,t),r=lerp(.93,c.r,ss(-.05,.30,t))+c.fl*Math.pow(clamp((t-.45)/.55),1.7);return dir(az,el,r)};
  const p0=P(0),p2=P(1);c.root=p0.clone();c.tip=p2.clone();c.off=V3();c.vel=V3();c.f=2.6+R(900+ci)*1.8;c.m=clamp(c.root.distanceTo(c.tip)/.12,.3,1.3);
  for(let i=0;i<=S;i++){const t=i/S,a=P(t),T=P(Math.min(1,t+.02)).sub(P(Math.max(0,t-.02))).normalize(),N=a.clone().sub(C);N.addScaledVector(T,-N.dot(T)).normalize();const B=T.clone().cross(N);
   const w=c.w*.5*(t<.3?lerp(.75,1,Math.sin(t/.3*Math.PI/2)):Math.max(.012,1-Math.pow((t-.3)/.7,1.9))),h=w*.42;
   for(let j=0;j<Q;j++){const q=j/Q*Math.PI*2,cu=Math.cos(q),su=Math.sin(q),v=a.clone().addScaledVector(B,cu*w).addScaledVector(N,su*h),nn=B.clone().multiplyScalar(cu*h).addScaledVector(N,su*w).normalize();const k=(o+i*Q+j);pos.set([v.x,v.y,v.z],k*3);nor.set([nn.x,nn.y,nn.z],k*3);pid[k]=(ci%5)*.25;tt[k]=t}
   if(i<S)for(let j=0;j<Q;j++){const a1=o+i*Q+j,b1=o+i*Q+(j+1)%Q;idx.push(a1,b1,a1+Q,b1,b1+Q,a1+Q)}}
  c.o=o;c.n=(S+1)*Q;o+=c.n});
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.BufferAttribute(pos,3));g.setAttribute('normal',new THREE.BufferAttribute(nor,3));g.setAttribute('pid',new THREE.BufferAttribute(pid,1));g.setAttribute('ht',new THREE.BufferAttribute(tt,1));g.setIndex(idx);
 const m=new THREE.Mesh(g,mat);m.castShadow=m.receiveShadow=true;m.frustumCulled=false;const base=pos.slice();
 return {m,cl,apply(){for(const c of cl){const a=c.off;for(let k=c.o;k<c.o+c.n;k++){const t=tt[k],f=t*t*.75+t*.25;pos[k*3]=base[k*3]+a.x*f;pos[k*3+1]=base[k*3+1]+a.y*f;pos[k*3+2]=base[k*3+2]+a.z*f}}g.attributes.position.needsUpdate=true}}}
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
  if(p.mat.kind==='hair')return toon({id,vc:1,soft:.1,rim:.3});
  if(p.mat.kind==='shoe')return toon({id,vc:1,seam:1,key:'shoe',soft:.2,spec:.2,rim:.6,frag:'diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.016,.016,.02),smoothstep(.47,.53,fract(vPid)));'});if(p.name==='strap')return toon({id,vc:1,rim:.3,key:'strap',u:o.su={uPull:{value:V3()},uGap:{value:0},uGp:{value:V3(-.05,1.235,.10)}},vpars:'uniform vec3 uPull,uGp;',pars:'uniform float uGap;uniform vec3 uGp;',vert:'{float gd=distance(position,uGp);transformed+=uPull*exp(-gd*gd/.016);}',frag:'if(uGap>0.&&distance(vRest,uGp)<uGap)discard;'});if(p.mat.kind==='bag')return toon({id,vc:1,seam:p.mat.seam,rim:.35,soft:.15,spec:.35});
  return toon({id,vc:1,seam:p.mat.seam,soft:.18,u:{uStain:{value:0}},key:'cloth',pars:'uniform float uStain;',frag:`float wv=n3(vRest*vec3(420.,420.,420.));diffuseColor.rgb*=.95+.08*wv; if(uStain>0.){float st=smoothstep(.62-.25*uStain,.70-.25*uStain,fb3(vRest*14.))*smoothstep(1.0,1.2,vRest.y+.1*vRest.x);float dw=distance(vRest,vec3(.441,.900,.008));st=(1.-smoothstep(.02+.07*uStain,.028+.07*uStain,dw+.05*(fb3(vRest*26.)-.5)+.02*(n3(vRest*vec3(90.,12.,90.))-.5)));diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.10,.002,.006),st);specK=st*.8;}`})});
 const hm=toon({color:0x15151c,id:18,soft:.08,rim:.10,side:THREE.DoubleSide,key:'hair',vpars:'attribute float ht;varying float vHt;',vert:'vHt=ht;',pars:'varying float vHt;',frag:'',last:`{float b=smoothstep(.30,.36,vHt)*(1.-smoothstep(.44,.56,vHt)); vec3 L=normalize((viewMatrix*vec4(.2,1.,.45,0.)).xyz); outgoingLight+=vec3(.055,.06,.09)*b*smoothstep(.25,.55,dot(normal,L))*(.25+min(vec3(1.),reflectedLight.directDiffuse*9.));}`});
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
 hairReset(){for(const c of this.hair.cl){c.off.set(0,0,0);c.vel.set(0,0,0);c.pw=null}}
 hairStep(dt,wind){const h=this.hair.m;h.updateWorldMatrix(true,false);const inv=_m.copy(h.matrixWorld).invert(),sc=h.getWorldScale(V3()).x;for(const c of this.hair.cl){const w=c.tip.clone().applyMatrix4(h.matrixWorld);if(!c.pw){c.pw=w.clone();c.pv=V3()}const v=w.clone().sub(c.pw).divideScalar(dt),a=v.clone().sub(c.pv).divideScalar(dt);c.pw.copy(w);c.pv.copy(v);
   const al=a.multiplyScalar(-1);if(al.length()>60)al.setLength(60);al.addScaledVector(v,-.7);if(wind)al.add(wind);al.transformDirection?0:0;const L=al.length();const loc=L>1e-6?al.clone().transformDirection(inv).multiplyScalar(L/sc):al;const w0=2*Math.PI*c.f;loc.addScaledVector(c.off,-w0*w0).addScaledVector(c.vel,-2*.20*w0);c.vel.addScaledVector(loc,dt);c.off.addScaledVector(c.vel,dt);const m=.019*c.m*(c.fr?.5:1);if(c.off.length()>m)c.off.setLength(m)}}
}
