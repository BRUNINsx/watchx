/* base comum das histórias: câmera, elenco, utilidades de pose e motor de quadros determinístico */
import * as THREE from 'three';import {Pipe,mesh,V3,K,sm,ss,clamp,lerp,hash,vnoise,fbm,G} from './engine.js';import {makeLucas} from './lucas.js';import {makeMonster} from './creature.js';
const q=new URLSearchParams(location.search);export const W=+(q.get('w')||1080),H=+(q.get('h')||1920),P=new Pipe(W,H),D2=Math.PI/180,FPS=60;
export const cam=new THREE.PerspectiveCamera(40,W/H,.03,80),L=await makeLucas(),C=await makeMonster(),F=P.F;
const DEF={bloom:.5,grain:.06,vig:.78,chroma:1,expo:1.15,sat:.96,zoom:0,flash:0,black:0,rgbSplit:0};
export const fx0=()=>{for(const k in DEF)F[k].value=DEF[k];F.tint.value.setRGB(1,1,1);F.lift.value.setRGB(.004,.007,.012);F.flashC.value.setRGB(1,1,1);F.zc.value.set(.5,.5);P.dof.k=0;const E=P.edge.uniforms;E.uEnv.value=.10;E.uAO.value=.92;E.uHT.value=.30};
export const look=(p,t,roll=0,fov=40)=>{cam.fov=fov;cam.near=.03;cam.position.set(...p);cam.up.set(0,1,0);cam.lookAt(...t);cam.rotateZ(roll*D2);cam.updateProjectionMatrix();cam.updateMatrixWorld()};
export const hand=(t,a=1,f=1,s=0)=>{cam.rotateX(fbm(t*.9*f,s+1)*.9*a*D2);cam.rotateY(fbm(t*.8*f,s+2)*1.0*a*D2);cam.rotateZ(fbm(t*.7*f,s+3)*.7*a*D2);cam.position.x+=fbm(t*.7*f,s+4)*.012*a;cam.position.y+=fbm(t*.8*f,s+5)*.012*a;cam.updateMatrixWorld()};
export const shake=(t,t0,a,dec=6,f=17)=>{if(t<t0)return;const e=a*Math.exp(-(t-t0)*dec)*ss(0,.03,t-t0);cam.rotateX(vnoise(t*f,81)*e*D2);cam.rotateY(vnoise(t*f,82)*e*D2);cam.rotateZ(vnoise(t*f,83)*e*1.3*D2);cam.updateMatrixWorld()};
export const flick=(t,s=0)=>{const n=vnoise(t*13,s)*.5+vnoise(t*29,s+3)*.5;return n>.28?.25:n<-.42?.05:1};
export const wq=(R,b,Q)=>{const B=R.bones[b];B.parent.updateWorldMatrix(true,false);B.quaternion.copy(B.parent.getWorldQuaternion(new THREE.Quaternion()).invert().multiply(Q));B.updateMatrixWorld(true)};
export const E3=(x,y=0,z=0)=>new THREE.Quaternion().setFromEuler(new THREE.Euler(x*D2,y*D2,z*D2,'YXZ'));
export const bag=v=>{L.parts.bag.visible=L.parts.strap.visible=v};
export const blood=(cut,flow,dir=1)=>{const u=L.hands.handL;u.uDir.value=dir;u.uCut.value=cut;u.uFlow.value=flow};
/* em pé, pés plantados: o={x,z,yaw,y,w(peso -1..1),br,crouch,hips,sp,ch,neck,head,fL:[lado,frente,giro],fR} */
export function stand(R,o){const yaw=o.yaw||0,f=V3(Math.sin(yaw),0,Math.cos(yaw)),s=V3(Math.cos(yaw),0,-Math.sin(yaw)),O=V3(o.x||0,o.y||0,o.z||0),w=o.w||0,k=R.rest.hips.y/ .87;R.reset();R.group.position.copy(O);R.group.rotation.set(0,yaw,0);R.bones.hips.position.set(.030*w,R.rest.hips.y-.018-(o.crouch||0)-.006*Math.abs(w),o.hz||0);
 const h=o.hips||[0,0,0];R.rot('hips',h[0],h[1],h[2]+2.2*w).rot('spine',...(o.sp||[1,0,0])).rot('chest',(o.ch||[1,0,0])[0]-(o.br||0)*1.6,(o.ch||[1,0,0])[1],(o.ch||[1,0,0])[2]-1.8*w).rot('neck',...(o.neck||[0,0,0])).rot('head',...(o.head||[0,0,0]));R.upd();
 const an=R.rest.footL.y;for(const S of['L','R']){const d=S==='L'?1:-1,q=o['f'+S]||[.095,.02*d,8];const lift=q[3]||0,pit=q[4]||0;const T=O.clone().addScaledVector(s,d*q[0]).addScaledVector(f,q[1]).add(V3(0,an+lift,0));R.leg(S,T,f.clone().addScaledVector(s,d*.22));wq(R,'foot'+S,new THREE.Quaternion().setFromAxisAngle(V3(0,1,0),yaw+d*q[2]*D2).multiply(E3(pit)))}}
/* giro no lugar com passos: u 0..1 ; pés trocam de posição um de cada vez */
export function turn(R,o){const u=o.u,yw=lerp(o.y0,o.y1,sm(.02,.98,u)),ft=(S,y)=>{const d=S==='L'?1:-1;return[o.x+Math.cos(y)*d*.10,o.z-Math.sin(y)*d*.10,y+d*.14]};const wn=o.first==='R'?{R:[.05,.50],L:[.48,.95]}:{L:[.05,.50],R:[.48,.95]};for(const S of['L','R']){const k=sm(wn[S][0],wn[S][1],u),a=ft(S,o.y0),b=ft(S,o.y1),x0=o['p'+S];const A=x0||a;o['F'+S]=[lerp(A[0],b[0],k),lerp(A[1],b[1],k),lerp(A[2],b[2],k),.055*Math.sin(Math.PI*k),14*Math.sin(Math.PI*k)]}stand(R,{...o,yaw:yw})}
/* mistura de poses: s=snap(R) guarda; blend(R,s,w) volta para s com peso w */
export const snap=R=>({q:Object.values(R.bones).map(b=>b.quaternion.clone()),h:R.bones.hips.position.clone(),p:R.group.position.clone(),r:R.group.quaternion.clone()});
export const blend=(R,s,w)=>{if(w<=0)return;Object.values(R.bones).forEach((b,i)=>b.quaternion.slerp(s.q[i],w));R.bones.hips.position.lerp(s.h,w);R.group.position.lerp(s.p,w);R.group.quaternion.slerp(s.r,w);R.upd()};
/* motor */
export const shots=[];let cur=null,lastF=-1;
function enter(s){if(cur&&cur!==s&&cur.exit)cur.exit();if(!s.ok){s.init();s.ok=1}fx0();for(const n in L.parts){const m=L.parts[n];m.visible=true}for(const n of['head','handL','handR','shoeL','shoeR','hoodie'])L.parts[n].material.color.setRGB(1,1,1);L.parts.hoodie.material.color.setRGB(.56,.52,.56);for(const n of['strap','bag']){const m=L.parts[n].material;m.color.setRGB(.42,.40,.44);m.userData.u.uRimK.value=.10;m.userData.u.uSpec.value=.08}G.uFill.value.set(0,0,0);L.hair.m.visible=true;L.hair.m.material.color.set(0x15151c);for(const n in C.parts)C.parts[n].material.color.setScalar(n==='mask'?.95:.42);C.group.visible=false;L.group.visible=true;L.group.scale.setScalar(1);C.glow(.05);blood(0,0);G.uBlE.value=0;s.enter&&s.enter();if(cur!==s)L.hairReset();cur=s}
const shotAt=t=>shots.find(s=>t>=s.t0-1e-6&&t<s.t1-1e-6);
function stepFrame(f,draw){const t=f/FPS,s=shotAt(t);if(!s){if(draw){fx0();F.black.value=1;P.fin.uniforms.time.value=t;P.pass(P.fin,null)}lastF=f;return}
 if(s!==cur)enter(s);fx0();G.uTime.value=t;const r=s.frame(t);if(L.group.visible&&L.group.parent===r.s)L.hairStep(1/FPS,s.wind?s.wind(t):null);lastF=f;
 if(draw){L.hair.apply();if(r.mir)P.withMirror(r.mir,t);if(r.wet){P.bg=0;P.reflect(r.s,cam,r.wet)}if(r.pre)r.pre();P.render(r.s,cam,r.fx,t)}}
/* espelho/metal: renderiza a cena refletida (sem correção de cor) em P.mir */
P.withMirror=(m,t)=>{const sv={};for(const k of['vig','grain','chroma','expo','bloom','sat','zoom','rgbSplit','flash','black'])sv[k]=F[k].value;const ti=F.tint.value.clone(),li=F.lift.value.clone(),dk=P.dof.k;F.vig.value=0;F.grain.value=0;F.chroma.value=0;F.expo.value=1;F.bloom.value=.2;F.sat.value=1;F.zoom.value=0;F.rgbSplit.value=0;F.flash.value=0;F.black.value=0;F.tint.value.setRGB(1,1,1);F.lift.value.setRGB(0,0,0);P.dof.k=0;m.before&&m.before();P.mirror(m.s,cam,m.p,m.n,t,m.hide||[]);m.after&&m.after();for(const k in sv)F[k].value=sv[k];F.tint.value.copy(ti);F.lift.value.copy(li);P.dof.k=dk};
window.drawF=f=>{const s=shotAt(f/FPS);if(s&&!(cur===s&&lastF===f-1)){cur=null;for(let k=Math.max(Math.ceil(s.t0*FPS-1e-6),f-70);k<f;k++)stepFrame(k,false)}stepFrame(f,true)};
window.still=(t,q=.92)=>{drawF(Math.round(t*FPS));return P.r.domElement.toDataURL('image/jpeg',q)};
export function go(){shots.sort((a,b)=>a.t0-b.t0);window.dbg={L,C,cam,P,THREE,shots};window.shotList=shots.map(s=>[s.n,s.t0,s.t1]);window.ready=1}
