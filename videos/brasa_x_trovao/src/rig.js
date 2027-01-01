import * as THREE from 'three';import {V3,clamp} from './engine.js';const D2=Math.PI/180;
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
