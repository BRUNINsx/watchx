/* ferramentas de desenho 2D: curvas, tinta com pressão, sombra chapada */
export const clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)),lerp=(a,b,t)=>a+(b-a)*t,ss=(a,b,t)=>{const x=clamp((t-a)/(b-a));return x*x*(3-2*x)},out=(a,b,t)=>1-(1-clamp((t-a)/(b-a)))**3,inn=(a,b,t)=>clamp((t-a)/(b-a))**3;
export const hash=n=>{const x=Math.sin(n*127.1+311.7)*43758.5453;return x-Math.floor(x)};
export const INK='#1b1220';
/* pontos -> amostras; terceiro valor 1 = canto vivo */
export function curve(P,closed=false,n=10){const N=P.length,o=[],g=i=>closed?P[(i+N)%N]:P[clamp(i,0,N-1)];for(let i=0;i<(closed?N:N-1);i++){const b=g(i),c=g(i+1),a=b[2]?b:g(i-1),d=c[2]?c:g(i+2);for(let k=0;k<n;k++){const t=k/n,t2=t*t,t3=t2*t,f=j=>.5*(2*b[j]+(c[j]-a[j])*t+(2*a[j]-5*b[j]+4*c[j]-d[j])*t2+(-a[j]+3*b[j]-3*c[j]+d[j])*t3);o.push([f(0),f(1)])}}if(!closed)o.push(P[N-1].slice(0,2));return o}
export const trace=(x,Q)=>{x.beginPath();Q.forEach((p,i)=>i?x.lineTo(p[0],p[1]):x.moveTo(p[0],p[1]))};
/* linha de tinta que engrossa e afina */
export function ink(x,P,w=6,o={}){const Q=o.raw?P:curve(P),n=Q.length;if(n<2)return;const L=[],R=[],a=o.a??.0,b=o.b??.0;for(let i=0;i<n;i++){const p=Q[Math.max(0,i-1)],q=Q[Math.min(n-1,i+1)],dx=q[0]-p[0],dy=q[1]-p[1],l=Math.hypot(dx,dy)||1,t=i/(n-1),k=(a+(1-a)*Math.min(1,t/.3)**.7)*(b+(1-b)*Math.min(1,(1-t)/.4)**.8),h=w*.5*k;L.push([Q[i][0]-dy/l*h,Q[i][1]+dx/l*h]);R.push([Q[i][0]+dy/l*h,Q[i][1]-dx/l*h])}trace(x,L.concat(R.reverse()));x.closePath();x.fillStyle=o.c||INK;x.fill()}
/* contorno fechado com peso maior embaixo/à direita */
function outline(x,Q,w,c){const n=Q.length;x.fillStyle=c;x.beginPath();const A=[],B=[];for(let i=0;i<=n;i++){const p=Q[(i-1+n)%n],q=Q[(i+1)%n],m=Q[i%n],dx=q[0]-p[0],dy=q[1]-p[1],l=Math.hypot(dx,dy)||1,nx=dy/l,ny=-dx/l,h=w*.5*(.72+.42*Math.abs(nx*.5+ny*.85)+.16*Math.sin(i*.21));A.push([m[0]+nx*h,m[1]+ny*h]);B.push([m[0]-nx*h,m[1]-ny*h])}A.forEach((p,i)=>i?x.lineTo(...p):x.moveTo(...p));x.closePath();B.reverse().forEach((p,i)=>i?x.lineTo(...p):x.moveTo(...p));x.closePath();x.fill()}
/* forma: luz chapada + sombra deslocada (dx,dy) + desenho interno */
export function form(x,P,o={}){const Q=o.raw?P:curve(P,true,o.n||9),{f='#fff',s=null,d=[14,16],w=6,c=INK,inside=null}=o;x.save();trace(x,Q);x.closePath();x.fillStyle=s||f;x.fill();x.clip();if(s){x.save();x.translate(-d[0],-d[1]);trace(x,Q);x.closePath();x.fillStyle=f;x.fill();x.restore()}if(inside)inside(x);x.restore();if(w>0)outline(x,Q,w,c)}
/* membro: eixo + larguras [t,esq,dir] */
export function limb(pts,W){const Q=curve(pts,false,10),n=Q.length,L=[],R=[];for(let i=0;i<n;i++){const t=i/(n-1);let k=0;while(k<W.length-2&&t>W[k+1][0])k++;const u=ss(W[k][0],W[k+1][0],t),l=lerp(W[k][1],W[k+1][1],u),r=lerp(W[k][2],W[k+1][2],u),p=Q[Math.max(0,i-1)],q=Q[Math.min(n-1,i+1)],dx=q[0]-p[0],dy=q[1]-p[1],m=Math.hypot(dx,dy)||1;L.push([Q[i][0]+dy/m*l,Q[i][1]-dx/m*l]);R.push([Q[i][0]-dy/m*r,Q[i][1]+dx/m*r])}return L.concat(R.reverse())}
/* mecha de cabelo: raiz->ponta, com largura */
export function lock(x,P,w,o={}){const Q=curve(P,false,12),n=Q.length,L=[],R=[];for(let i=0;i<n;i++){const t=i/(n-1),p=Q[Math.max(0,i-1)],q=Q[Math.min(n-1,i+1)],dx=q[0]-p[0],dy=q[1]-p[1],m=Math.hypot(dx,dy)||1,h=w*.5*(t<.3?lerp(.75,1,t/.3):1-((t-.3)/.7)**1.6);L.push([Q[i][0]+dy/m*h,Q[i][1]-dx/m*h]);R.push([Q[i][0]-dy/m*h,Q[i][1]+dx/m*h])}form(x,L.concat(R.reverse()),{raw:1,d:[w*.12,w*.14],w:5,...o})}
