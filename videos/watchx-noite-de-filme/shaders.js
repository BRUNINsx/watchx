// Shaders deste filme. Os oito mundos, o metal e o brilho vêm de mundos.js (feitos em "O mesmo segundo").
import { VS, FS as BASE } from './mundos.js';
export { VS };
const COMUM = BASE.metal.slice(0, BASE.metal.indexOf('uniform sampler2D uSdf'));

// Placa 3D: tela do site, corpo dos aparelhos, brilho. uTipo: 0 imagem, 1 cor lisa, 2 brilho, 3 texto, 4 brilho com a cor do filme
export const ITEM_VS = `#version 300 es
precision highp float; uniform mat4 uM, uVP; uniform vec2 uTam; uniform float uPiso; uniform bool uRef; out vec2 vL; out float vZ; out float vY;
void main(){ vec2 q=vec2(gl_VertexID&1,(gl_VertexID>>1)&1)*2.-1.; vL=q*(uTam*.5+.03); vec4 w=uM*vec4(vL,0.,1.); vY=w.y-uPiso; if(uRef) w.y=2.*uPiso-w.y; gl_Position=uVP*w; vZ=gl_Position.w; }`;
export const ITEM_FS = `#version 300 es
precision highp float; in vec2 vL; in float vZ; in float vY; out vec4 O;
uniform sampler2D uTex,uP,uW,uFilme,uLut; uniform vec2 uTam; uniform vec4 uUV,uFR; uniform vec3 uCor; uniform int uTipo; uniform bool uRef,uTemF,uMat;
uniform float uRaio,uA,uLuz,uFK,uFoco,uAbre,uBrilho,uFExp,uBorda;
float lut(float v){ return texture(uLut,vec2(v*(255./256.)+.5/256.,.5)).r; }
vec3 tela(vec3 c){ return vec3(lut(c.r),lut(c.g),lut(c.b)); }
void main(){ vec2 h=uTam*.5; float coc=uAbre*abs(1./vZ-1./uFoco); // desfoque pela distância
  if(uTipo==2||uTipo==4){ float r=length(vL/h); float g=pow(max(0.,1.-r),2.2); vec3 c=uTipo==4?tela(textureLod(uFilme,vec2(.5),7.).rgb)*uCor:uCor; O=vec4(c*g*uA*uLuz,0.); if(uRef) O*=.35; return; }
  vec2 d=abs(vL)-h+uRaio; float sd=length(max(d,0.))+min(max(d.x,d.y),0.)-uRaio; float px=fwidth(vL.x)+fwidth(vL.y); float aa=px*.6+coc*.5; float a=smoothstep(aa,-aa,sd);
  if(a<.002) discard; vec2 q=clamp(vec2(vL.x/uTam.x+.5,.5-vL.y/uTam.y),0.,1.); vec2 t=uUV.xy+q*uUV.zw; vec3 c; float lod=log2(1.+coc*420.)+(uRef?2.5:0.);
  if(uTipo==1) c=uCor; else if(uTipo==3){ vec4 k=texture(uTex,t); O=vec4(k.rgb*uLuz,k.a)*uA; return; }
  else { c=texture(uTex,t,lod).rgb;
    if(uTemF){ vec2 f=(t-uFR.xy)/uFR.zw; if(f.x>=0.&&f.x<=1.&&f.y>=0.&&f.y<=1.){ vec2 g=(f-.5)*vec2(max(1.,1./uFK),max(1.,uFK))+.5; vec3 F=(g.y<0.||g.y>1.||g.x<0.||g.x>1.)?vec3(0.):texture(uFilme,g,lod*.8).rgb;
      if(uMat){ vec3 p=texture(uP,t,lod).rgb, w=texture(uW,t,lod).rgb; c=p+F*clamp(w-p,0.,1.); } else c=F; } }
    c=tela(c)*uLuz; }
  float b=smoothstep(px*2.6,0.,abs(sd+px*1.2)); c+=uBorda*b*(.35+.65*smoothstep(-h.y,h.y,vL.y))*vec3(.62,.55,.85);
  c+=uBrilho*exp(-pow((vL.x/uTam.x+vL.y/uTam.y*.35-(uBrilho*2.-1.)*1.2)*5.,2.))*.05;
  a*=uA; if(uRef) a*=.30*exp(-max(vY,0.)*1.5); O=vec4(c*a,a); }`;

export const FS = { ...BASE,
// fundo do palco: escuro, duas manchas de luz como as do site e poeira que dá a paralaxe
fundo: COMUM + `uniform vec3 uC1,uC2,uPos; uniform float uForca;
void main(){ vec2 p=uv(); vec3 c=vec3(.010,.009,.016); vec2 a=p-vec2(-1.1-uPos.x*.05,.75), b=p-vec2(1.35-uPos.x*.05,-.15); c+=uC1*exp(-dot(a,a)*.9)*uForca+uC2*exp(-dot(b,b)*1.1)*uForca*.7;
  c*=.75+.5*fbm3(p*1.1+vec2(uG*.05,-uPos.x*.1)); for(int l=0;l<3;l++){ float z=1.6+float(l)*1.3; vec2 q=(p+vec2(uPos.x,uPos.y)/z*.9)*(1.6+float(l))+vec2(float(l)*7.,uG*.05); vec2 i=floor(q), f=fract(q)-.5, j=h22(i+float(l)*31.)-.5; float r=h2(i+3.); c+=smoothstep(.030+.02*r,.0,length(f-j*.8))*step(.62,r)*vec3(.55,.45,.95)*.32/z*uForca; }
  O=vec4(c,1.); }`,

// fachada à noite: três janelas acesas por três televisões
predio: COMUM + `uniform sampler2D uF1,uF2,uF3; uniform vec3 uOn; uniform float uAv,uNoite; vec3 uOlho;
const vec2 C=vec2(1.62,1.16); const vec2 J=vec2(.50,.33);
vec4 filme(int k, vec2 q, float l){ q=clamp(q,0.,1.); return k==0?textureLod(uF1,q,l):k==1?textureLod(uF2,q,l):textureLod(uF3,q,l); }
int qual(vec2 i){ return i==vec2(1.,1.)?0:i==vec2(2.,0.)?1:i==vec2(1.,-1.)?2:-1; } vec2 onde(int k){ return k==0?vec2(1.,1.):k==1?vec2(2.,0.):vec2(1.,-1.); }
vec3 lum(int k){ vec3 c=pow(filme(k,vec2(.5),8.).rgb,vec3(1.7)); return (c+vec3(.02,.02,.035))*(k==0?uOn.x:k==1?uOn.y:uOn.z); }
float cap(vec2 p, vec2 a, vec2 b, float r){ vec2 q=p-a,s=b-a; return length(q-s*clamp(dot(q,s)/dot(s,s),0.,1.))-r; }
vec3 quarto(int k, vec3 ro, vec3 rd, vec2 ce){ // sala vista pela janela: parede do fundo com a TV, sofá e uma pessoa
  vec3 L=lum(k); vec2 vi=(ce-uOlho.xy)/(-uOlho.z); float t=(.85-ro.z)/rd.z; vec3 q=ro+rd*t; vec2 u=q.xy-ce; vec3 c; vec2 tv=u-vi*.62-vec2(.02,.045);
  c=L*(.42*exp(-length(tv)*1.6)+.10)*vec3(1.,.95,.95); c*=.85+.15*step(.5,fract(u.x*3.)); 
  vec2 T=vec2(.40,.205); vec2 a=abs(tv)-T; float dq=max(a.x,a.y); if(dq<.016) c=vec3(.004); if(dq<0.) c=pow(filme(k,tv/T*vec2(.5,-.5)+.5,1.2).rgb,vec3(1.8))*1.7*(k==0?uOn.x:k==1?uOn.y:uOn.z);
  t=(.40-ro.z)/rd.z; q=ro+rd*t; u=q.xy-ce-vi*.30; float s=k==1?-1.:1.; vec2 h=u-vec2(.05*s+.16,-.115+.004*sin(uG*1.3+float(k)*2.));
  float d=min(length(h/vec2(.86,1.))-.058,cap(u,vec2(.05*s+.06,-.27),vec2(.05*s+.26,-.27),.075)); d=min(d,max(abs(u.x-.12)-.42,abs(u.y+.36)-.11)); d=min(d,length((h-vec2(.0,.028))/vec2(1.,.8))-(k==1?.066:.056));
  c=mix(L*smoothstep(.022,.0,abs(d))*.55*step(0.,-d)+vec3(.0025,.002,.005),c,smoothstep(-.002,.004,d)); return c; }
void main(){ vec2 p=uv()*vec2(-1.,1.); vec3 ro=vec3(.62+.28*uAv,-.10+.08*uAv,-3.75+.80*uAv); uOlho=ro; vec3 rd=normalize(cam(vec3(.13-.05*uAv,.03-.02*uAv,1.),-.02)*vec3(p,1.62)); float t=-ro.z/rd.z; vec3 q=ro+rd*t; vec2 i=floor(q.xy/C+.5), ce=i*C, u=q.xy-ce; int k=qual(i); float r=h2(i+17.);
  // parede: tijolo pintado, juntas e sujeira
  vec2 b=q.xy*vec2(9.,26.); b.x+=step(1.,mod(b.y,2.))*.5; vec2 bf=fract(b); float jt=smoothstep(0.,.07,bf.x)*smoothstep(1.,.93,bf.x)*smoothstep(0.,.16,bf.y)*smoothstep(1.,.84,bf.y); float su=fbm(q.xy*2.2)*.6+.5; vec3 al=mix(vec3(.20,.18,.24),vec3(.33,.29,.36),h2(floor(b)))*(.55+.45*jt)*su; 
  float faixa=smoothstep(.02,.0,abs(abs(u.y)-C.y*.5)-.022); al=mix(al,vec3(.36,.33,.42)*su,faixa);
  vec3 luz=vec3(.055,.060,.13)*(.6+.4*no(q.xy*.7+uG*.02))*uNoite+vec3(.05,.022,.045)*smoothstep(.2,-2.6,q.y)*uNoite; float ex=0.;
  for(int j=0;j<3;j++){ vec2 w=abs(q.xy-onde(j)*C)-J; float dw=length(max(w,0.)); vec2 e=q.xy-onde(j)*C; luz+=lum(j)*(exp(-dw*4.2)*.75+exp(-dw*1.2)*.14)*(1.+.5*smoothstep(.1,-.6,e.y)); }
  vec3 c=al*luz*2.1; vec2 w=abs(u)-J; float dj=max(w.x,w.y);
  // aparelho de ar e cano, para a parede ter escala
  if(k<0&&r>.55){ vec2 a=u-vec2(.30,-.47); float d=max(abs(a.x)-.15,abs(a.y)-.085); if(d<0.){ float v=length(a+vec2(.045,0.)); c=vec3(.30,.30,.36)*luz*(1.2-.7*smoothstep(.07,.066,v)*(.6+.4*sin(atan(a.y,a.x+.045)*6.)))*1.6; } }
  float cn=abs(q.x-C.x*.5-.02); c=mix(c,vec3(.24,.22,.30)*luz*(1.4-cn*18.),smoothstep(.034,.030,cn)); 
  if(dj<.055){ c=vec3(.40,.37,.45)*(luz*1.5+(k>=0?lum(k)*.5:vec3(0.)))*(.7+.3*smoothstep(.055,.0,dj)); }
  if(dj<0.){ vec3 fr=normalize(vec3(rd.xy,-rd.z)); vec3 ref=vec3(.018,.020,.045)*(1.+u.y*1.5)+vec3(.05,.04,.09)*pow(fbm(u*3.+i*5.),3.)*2.;
    if(k>=0) c=quarto(k,q,rd,ce)+ref*.3; else { float co=.5+.5*sin(u.x*70.+sin(u.x*23.)*2.); c=ref*uNoite+vec3(.010,.009,.018)*co; if(r<.16) c+=vec3(.20,.115,.05)*(.45+.55*co)*(.55+.45*smoothstep(-.3,.3,u.y))*uNoite*.8; }
    float cx=min(abs(u.x+J.x*.34),1.); c=mix(c,vec3(.22,.20,.26)*(luz*1.6+(k>=0?lum(k)*.35:vec3(0.))),smoothstep(.014,.010,cx)*(k>=0?0.:1.)); c*=.55+.45*smoothstep(0.,-.03,dj); }
  vec2 pe=u-vec2(0.,-J.y-.075); if(abs(pe.x)<J.x+.09&&abs(pe.y)<.026) c=vec3(.45,.42,.50)*(luz*1.8+(k>=0?lum(k)*.9:vec3(0.)));
  // chuva fina na frente
  for(int l=0;l<2;l++){ vec2 g=p*vec2(26.+float(l)*16.,2.1+float(l)); g.x+=p.y*1.4; g.y+=uG*(6.5+float(l)*2.)+h1(floor(g.x))*9.; float s=h2(floor(g)+float(l)*9.); c+=step(.80,s)*smoothstep(.12,.0,abs(fract(g.x)-.5))*smoothstep(0.,.5,fract(g.y))*smoothstep(1.,.6,fract(g.y))*(luz*.16+.004)*uNoite; }
  c*=exp(-max(0.,t-4.5)*.10); O=vec4(c,1.); }`,

// sala de cinema: a cena do aparelho cresce e ilumina tudo
cinema: COMUM + `uniform sampler2D uF1; uniform float uAv;
vec3 f(vec2 q,float l){ return pow(textureLod(uF1,q,l).rgb,vec3(1.9)); }
float vulto(vec2 h, int n){ if(n<6){ float w=.86, x=h.x+mod(float(n),2.)*.43, y0=-.62+float(n)*.03; float fx=(fract(x/w)-.5)*w; vec2 a=abs(vec2(fx,h.y-(y0-.5)))-vec2(.345,.52)+.12; float d=length(max(a,0.))+min(max(a.x,a.y),0.)-.12; return min(d,h.y-(y0-.40)); }
  float d=9.; for(int m=-1;m<2;m++){ float fm=float(m); vec2 k=h-vec2(fm*.62,.26+.03*fm*fm-.02*fm+.005*sin(uG*1.1+fm*2.)); k.x+=k.y*.10*fm; float q=length(k/vec2(.80,1.))-.135;
    if(m==-1) q=min(q,length((k-vec2(.015,.135))/vec2(1.15,.8))-.052); if(m==0) q=min(q,max(length((k-vec2(0.,-.03))/vec2(1.,1.15))-.150,-(k.y+.10))); if(m==1) q=min(q,length((k-vec2(-.01,.045))/vec2(1.05,.75))-.118);
    q=min(q,max(abs(k.x)-.052,abs(k.y+.17)-.08)); q=min(q,length((k-vec2(0.,-.40))/vec2(1.25,1.))-.205); vec2 o=abs(k-vec2(0.,-.62))-vec2(.27,.34)+.10; q=min(q,length(max(o,0.))+min(max(o.x,o.y),0.)-.10); d=min(d,q); } return d; }
void main(){ vec2 p=uv()*vec2(-1.,1.); vec3 ro=vec3(.55-.5*uAv,.62+.05*uAv,-.4+1.15*uAv); vec3 rd=normalize(cam(vec3(-.055+.05*uAv,.105,1.),0.)*vec3(p,1.42)); const float ZT=9.; const vec2 T=vec2(4.45,1.89), CT=vec2(0.,1.95); vec3 c=vec3(0.); vec3 M=f(vec2(.5),8.)+.01;
  float tz=(ZT-ro.z)/rd.z; vec3 q=ro+rd*tz; float tx=((rd.x>0.?5.9:-5.9)-ro.x)/rd.x, ty=((rd.y>0.?4.7:-1.3)-ro.y)/rd.y; 
  if(tz<min(tx,ty)){ vec2 u=(q.xy-CT)/T; if(max(abs(u.x),abs(u.y))<1.) c=f(vec2(u.x*.5+.5,.5-u.y*.5),0.)*1.15; else { float d=length(max(abs(q.xy-CT)-T,0.)); c=f(clamp(vec2(u.x*.5+.5,.5-u.y*.5),0.02,.98),5.)*.30*exp(-d*2.2)*(d<.05?.1:1.); } }
  else if(tx<ty){ vec3 h=ro+rd*tx; float d=ZT-h.z; float rb=.55+.45*pow(abs(sin(h.z*3.4)),.6); vec3 e=f(vec2(rd.x>0.?.9:.1,clamp(.5-(h.y-1.95)/3.8*.6,.05,.95)),6.); c=e*vec3(1.,.72,.80)*rb*.55/(1.+d*d*.13)*smoothstep(-1.6,.6,h.y); }
  else { vec3 h=ro+rd*ty; float d=ZT-h.z; vec3 e=f(vec2(clamp(h.x/9.+.5,.05,.95),rd.y>0.?.1:.9),6.); c=e*.30/(1.+d*d*.16)*(rd.y>0.?(.6+.4*step(.08,abs(fract(h.x*.7)-.5)))*.7:1.); }
  c+=M*.045*exp(-length(p-vec2(0.,.35))*.9); // névoa
  for(int n=0;n<7;n++){ float z=7.4-float(n)*1.02; if(n==6) z=1.75; if(z<ro.z+.4) break; float t=(z-ro.z)/rd.z; vec3 h=ro+rd*t; float e=.012; float d=vulto(h.xy,n), g=(vulto(h.xy+vec2(0.,e),n)-d)/e, gx=(vulto(h.xy+vec2(e,0.),n)-d)/e;
    float px=fwidth(h.y)*1.2; float bo=smoothstep(.030,.0,-d)*pow(clamp(g,0.,1.),1.5); vec3 s=f(vec2(clamp(h.x/9.+.5-gx*.1,.02,.98),.7),5.)*bo*(n==6?.45:.30)+M*.004; c=mix(s,c,smoothstep(-px,px,d)); }
  O=vec4(c,1.); }`,
};
