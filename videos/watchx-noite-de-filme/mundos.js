// Cenas do filme, uma por programa GLSL. Tudo é função de uT (tempo local da cena, em segundos).
export const VS = `#version 300 es
void main(){ vec2 p = vec2((gl_VertexID<<1)&2, gl_VertexID&2); gl_Position = vec4(p*2.-1., 0., 1.); }`;

const COMUM = `#version 300 es
precision highp float; precision highp int;
out vec4 O;
uniform vec2 uRes; uniform float uT; uniform float uG; // uG = tempo global
#define PI 3.14159265
float h1(float n){ n = fract(n*.1031); n *= n+33.33; return fract(n*(n+n)); }
float h2(vec2 p){ vec3 q = fract(vec3(p.xyx)*.1031); q += dot(q, q.yzx+33.33); return fract((q.x+q.y)*q.z); }
vec2 h22(vec2 p){ vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)); q += dot(q, q.yzx+33.33); return fract((q.xx+q.yz)*q.zy); }
float no(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*f*(f*(f*6.-15.)+10.);
  return mix(mix(h2(i),h2(i+vec2(1,0)),f.x), mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x), f.y); }
const mat2 R = mat2(.8,.6,-.6,.8);
float fbm(vec2 p){ float a=.5,s=0.; for(int i=0;i<5;i++){ s+=a*no(p); p=R*p*2.03; a*=.5; } return s; }
float fbm3(vec2 p){ float a=.5,s=0.; for(int i=0;i<3;i++){ s+=a*no(p); p=R*p*2.03; a*=.5; } return s; }
vec2 uv(){ return (2.*gl_FragCoord.xy-uRes)/uRes.y; } // y em -1..1, x em -.56...56
mat3 cam(vec3 d, float r){ vec3 w=normalize(d), u=normalize(cross(w, vec3(sin(r),cos(r),0.))), v=cross(u,w); return mat3(u,v,w); }
float stars(vec3 d){ vec3 a=abs(d); vec2 p = a.x>a.y&&a.x>a.z ? d.yz/a.x : a.y>a.z ? d.xz/a.y : d.xy/a.z;
  p=p*70.+sign(d.x+d.y*2.)*9.; vec2 i=floor(p), f=fract(p)-.5, j=h22(i)-.5; float b=pow(h2(i+7.),18.);
  return b*3.*smoothstep(.16,.0,length(f-j*.6)); }
// avanço da câmera: entra rápido e assenta (closed-form, sem estado)
float av(){ return uT + .45*(1.-exp(-uT*8.)); }
`;

// Marcha genérica em campo de altura: cada mundo define hm(p) (geometria) e hn(p) (detalhe da normal)
const MARCHA = `
float marcha(vec3 ro, vec3 rd, float tmax, float k){
  float t=.02, lt=0.; for(int i=0;i<130;i++){ vec3 p=ro+rd*t; float d=p.y-hm(p.xz);
    if(d<.0008*t){ float a=lt,b=t; for(int j=0;j<6;j++){ float m=.5*(a+b); vec3 q=ro+rd*m; if(q.y<hm(q.xz)) b=m; else a=m; } return b; }
    lt=t; t+=max(d*k,.004*t); if(t>tmax) break; } return -1.; }
vec3 nor(vec2 p, float e){ return normalize(vec3(hn(p-vec2(e,0))-hn(p+vec2(e,0)), 2.*e, hn(p-vec2(0,e))-hn(p+vec2(0,e)))); }
float sombra(vec3 p, vec3 l){ float s=1.,t=.03; for(int i=0;i<22;i++){ vec3 q=p+l*t; float d=q.y-hm(q.xz); s=min(s,10.*d/t); if(s<.01) break; t+=clamp(d*.8,.03,.6);} return clamp(s,0.,1.); }
`;

const nuvens = `float nuv(vec2 p){ return smoothstep(.45,.85,fbm(p+fbm3(p*1.7)*.6)); }`;

export const FS = {
// ---------------------------------------------------------------- A/H: água preta com o texto refletido
agua: COMUM + `uniform sampler2D uTxt; uniform float uAmp;
void main(){ vec2 f=gl_FragCoord.xy/uRes; float hz=.50; vec3 c;
  if(f.y>hz){ float d=f.y-hz; c=mix(vec3(.060,.040,.125),vec3(.009,.006,.020),smoothstep(0.,.42,d)); c*=.85+.3*fbm(vec2(f.x*2.,f.y*5.-uG*.1)); }
  else { float d=hz-f.y, z=.05/(d+.004); vec2 q=vec2((f.x-.5)*z*26., z*30.);
    float a=no(q*vec2(.5,1.)+vec2(uG*.5,uG*1.5))-.5, b=no(q*vec2(1.6,2.6)+vec2(-uG*.8,uG*2.2))-.5;
    vec2 o=vec2(a*.045+b*.030, (a+b*.7)*.050)*smoothstep(0.,.05,d)*(.5+uAmp);
    vec2 s=vec2(f.x+o.x, 2.*hz-f.y+o.y); vec4 t=vec4(0.); for(int i=0;i<5;i++) t+=texture(uTxt, vec2(s.x, s.y+float(i-2)*(.0012+.02*d)));
    c=vec3(.009,.006,.018)*(1.+1.5*b)+ t.rgb*.2*exp(-d*7.)*(.72+b*1.2);
    c+=vec3(.05,.03,.10)*pow(max(0.,1.-d*14.),3.)*.35; }
  O=vec4(c,1.); }`,

// ---------------------------------------------------------------- B: globo de pontos com a geografia real
globo: COMUM + `uniform sampler2D uMapa; uniform vec3 uRo; uniform mat3 uCam; uniform float uFoc;
void main(){ vec2 p=uv(); vec3 rd=normalize(uCam*vec3(p,uFoc)); vec3 c=vec3(stars(rd))*vec3(.8,.8,1.);
  float b=dot(uRo,rd), q=dot(uRo,uRo)-1., D=b*b-q; float cl=length(uRo-rd*b);
  c+=vec3(.36,.24,.95)*pow(clamp(1.-(cl-1.)*3.2,0.,1.),6.)*step(1.,cl)*.9;
  if(D>0.&&b<0.){ vec3 n=uRo+rd*(-b-sqrt(D)); float la=asin(n.y), lo=atan(n.x,n.z);
    float N=300.; float fr=la/PI*N, r=floor(fr)+.5; float lat=r/N*PI; float M=floor(cos(lat)*N*2.); float gx=lo/(2.*PI)*M; float gi=floor(gx)+.5;
    vec2 cel=vec2((gx-gi), fr-r); float lon=gi/M*2.*PI; vec2 t=vec2(lon/(2.*PI)+.5, .5-lat/PI); vec3 m=textureLod(uMapa,t,0.).rgb;
    float px=fwidth(fr); float dt=smoothstep(.40+px,.40-px,length(cel)); float fz=max(0.,-dot(n,rd));
    vec3 terra=mix(vec3(.10,.085,.17),vec3(.52,.38,1.15),m.g)*(.75+.5*h2(vec2(gi,r)))*m.r;
    vec3 l=normalize(vec3(-.6,.7,.5)); float df=.35+.65*max(0.,dot(n,l));
    c=vec3(.010,.008,.022)*(.5+df)+terra*dt*df*(1.2+.5*m.g*sin(uG*3.+h2(vec2(r,gi))*6.));
    c+=vec3(.34,.22,.95)*pow(1.-fz,3.5)*.8; }
  O=vec4(c,1.); }`,

// ---------------------------------------------------------------- C: o espectrograma real da trilha vira relevo
espectro: COMUM + `uniform sampler2D uEsp, uDig; uniform vec3 uRo, uDir; uniform float uAlt, uNum, uAgora, uRoll;
const float ES=.5; // unidades por segundo de música
float am(vec2 p){ float f=abs(p.x)/1.1; if(f>1.) return 0.; return texture(uEsp, vec2(p.y/ES/34., 1.-f)).r; }
float suave(vec2 p){ return am(p)*.5+.25*(am(p+vec2(.004,0))+am(p-vec2(.004,0))); }
float hm(vec2 p){ float a=suave(p); return uAlt*a*a; }
float hn(vec2 p){ return hm(p); }` + MARCHA + `
vec3 cor(float v){ vec3 a=mix(vec3(.012,.008,.03),vec3(.22,.10,.55),smoothstep(.1,.5,v)); a=mix(a,vec3(.95,.38,.62),smoothstep(.5,.78,v)); return mix(a,vec3(1.5,1.25,.95),smoothstep(.76,.98,v)); }
float dig(float v, vec2 q){ // "-38.2" num quadro 0..1
  q=(q-vec2(.10,.2))/vec2(.8,.6); if(q.x<0.||q.x>1.||q.y<0.||q.y>1.) return 0.; float i=floor(q.x*5.); float db=(1.-v)*65.+25.;
  float g = i<.5?10.: i<1.5?floor(db/10.): i<2.5?mod(floor(db),10.): i<3.5?11.: mod(floor(db*10.),10.);
  return textureLod(uDig, vec2((g+fract(q.x*5.))/12., 1.-q.y),0.).r; }
void main(){ vec2 p=uv(); mat3 C=cam(uDir,uRoll); vec3 rd=normalize(C*vec3(p,1.25)); float t;
  vec3 c=mix(vec3(.02,.012,.045),vec3(.004,.003,.010),smoothstep(-.05,.5,rd.y));
  if(uAlt<.001) t=-uRo.y/rd.y; else t=marcha(uRo,rd,7.,.38);
  if(t>0.){ vec3 q=uRo+rd*t; float v=am(q.xz); c=cor(v)*step(abs(q.x),1.1);
    if(uAlt>=.001){ vec3 n=nor(q.xz,.003+.002*t); float l=.35+.9*max(0.,dot(n,normalize(vec3(-.5,.55,.4)))); c=mix(c,c*l+cor(v)*.25,smoothstep(0.,.08,uAlt));
      c+=vec3(.5,.35,1.)*pow(1.-max(0.,dot(n,-rd)),4.)*.25*v; }
    if(uNum>.01&&abs(q.x)<1.1){ vec2 g=vec2(q.x/1.1*256./4., q.z/ES*30.*.5); vec2 id=floor(g); float w=am((id+.5)/vec2(256./4./1.1, 30.*.5/ES)); vec2 cq=fract(g);
      float d=dig(w,vec2(1.-cq.x,cq.y)); vec3 nc=cor(w*.25+.02)*.6+d*(cor(clamp(w+.28,0.,1.))*1.25+.05); c=mix(c,nc,uNum); }
    float ln=abs(q.z-uAgora*ES); c+=vec3(.62,.44,1.)*(1.6*smoothstep(.006+.0015*t,.0,ln)+.35*exp(-ln*26.))*step(abs(q.x),1.13);
    c*=exp(-t*.22); }
  O=vec4(c,1.); }`,

// ---------------------------------------------------------------- D/G: letra de metal iridescente em relevo
metal: COMUM + `uniform sampler2D uSdf; uniform vec3 uRo, uDir; uniform float uMonta, uAsp, uRoll, uLuz; // uSdf.r = distância até a borda
const float H=.085;
vec2 desl(vec2 p){ float r=floor(p.y*95.); float k=h1(r+3.)*2.-1.; return p+vec2(k*uMonta*1.4, 0.); }
float sd(vec2 p){ p=desl(p); vec2 t=vec2(p.x*.5+.5, .5-p.y*.5*uAsp); if(t.x<0.||t.x>1.||t.y<0.||t.y>1.) return 0.; return texture(uSdf,t).r; }
float al(vec2 p){ float d=sd(p); return H*smoothstep(0.,.05,d)*.55+H*.45*smoothstep(.0,.42,d); }
float tira(vec2 p){ p=desl(p); float r=floor(p.y*95.); float x=p.x*13.+h1(r)*9.; float i=floor(x); return h2(vec2(i,r)); }
float al2(vec2 p){ float a=al(p); vec2 q=desl(p); float r=fract(q.y*95.); float x=fract(q.x*13.+h1(floor(q.y*95.))*9.);
  float b=smoothstep(0.,.2,r)*smoothstep(1.,.8,r)*smoothstep(0.,.03,x)*smoothstep(1.,.97,x); return a+step(.006,a)*(b*.0032+tira(p)*.0035); }
vec3 pal(float x){ vec3 a=vec3(.30,.16,.95), b=vec3(.16,.95,.72), c=vec3(1.,.42,.66), d=vec3(1.,.82,.42); x=fract(x)*4.;
  return x<1.?mix(a,b,x):x<2.?mix(b,d,x-1.):x<3.?mix(d,c,x-2.):mix(c,a,x-3.); }
void main(){ vec2 p=uv(); vec3 rd=normalize(cam(uDir,uRoll)*vec3(p,1.7)); float t=(H*1.1-uRo.z)/rd.z; vec3 c=vec3(0.);
  if(rd.z<0.){ float te=-uRo.z/rd.z, dt=(te-t)/44.; bool hit=false; vec3 q; for(int i=0;i<45;i++){ q=uRo+rd*t; if(q.z<al(q.xy)+1e-4){ hit=true; break; } t+=dt; }
    if(hit){ float a=t-dt,b=t; for(int j=0;j<5;j++){ float m=.5*(a+b); q=uRo+rd*m; if(q.z<al(q.xy)) b=m; else a=m; } t=b; } else t=te; q=uRo+rd*t;
    float h=al(q.xy); vec3 l=normalize(vec3(sin(uLuz)*.8,.65,.62));
    if(h>.004){ float e=.0016; vec3 n=normalize(vec3(al2(q.xy-vec2(e,0))-al2(q.xy+vec2(e,0)), al2(q.xy-vec2(0,e))-al2(q.xy+vec2(0,e)), 2.*e*1.1)); 
      float tr=tira(q.xy); float nv=max(0.,dot(n,-rd)); vec3 r=reflect(rd,n);
      vec3 ir=pal(.12+nv*.55+r.x*.42+r.y*.30+tr*.16+uLuz*.05); float env=smoothstep(-.2,.9,r.y)*.55+pow(max(0.,dot(r,l)),22.)*2.6+pow(max(0.,dot(r,normalize(vec3(-.8,-.1,.5)))),9.)*.8;
      ir=pow(ir,vec3(1.25)); c=ir*(.34+env*1.5)*(.65+.7*tr)+vec3(1.,.95,.9)*pow(max(0.,dot(r,l)),90.)*2.2; c*=smoothstep(0.,.03,h)*.7+.3; }
    else { vec2 g=q.xy*24.; g.x+=step(1.,mod(g.y,2.))*.5; vec2 f=fract(g)-.5; float o=smoothstep(.46,.36,max(abs(f.x),abs(f.y))); 
      float som=0.; for(int i=1;i<9;i++) som+=al(q.xy+l.xy*float(i)*.02); 
      c=vec3(.0085,.006,.019)*(.55+.45*o+.5*fbm(q.xy*6.))*exp(-som*4.5)*1.5; vec3 br=vec3(0.); for(int i=0;i<6;i++){ float a=float(i)*1.047; br+=al(q.xy+vec2(cos(a),sin(a))*.07); } c+=pal(q.x*.5+uLuz*.05+.1)*br.x*.12*exp(-som*1.); }
    c*=exp(-max(0.,length(q.xy)-1.)*1.2); }
  O=vec4(c,1.); }`,

// ---------------------------------------------------------------- E: os oito mundos
oceano: COMUM + nuvens + `
float onda(vec2 p, int n){ float f=1., w=1., s=0., sw=0., a=0.; float tm=uG*1.5; for(int i=0;i<n;i++){ vec2 d=vec2(sin(a),cos(a)); float x=dot(d,p)*f+tm; float o=exp(sin(x)-1.); float dx=-o*cos(x);
    p+=d*dx*w*.30; s+=o*w; sw+=w; w*=.80; f*=1.19; tm*=1.045; a+=1232.399; } return s/sw; }
float hm(vec2 p){ return onda(p*1.15,10)*.95-.95; } float hn(vec2 p){ return onda(p*1.15,26)*.95-.95; }` + MARCHA + `
const vec3 S=normalize(vec3(-.10,.085,1.));
vec3 ceu(vec3 d){ float y=max(d.y,0.); vec3 c=mix(vec3(1.25,.62,.26),vec3(.30,.27,.46),smoothstep(0.,.42,y)); float s=max(0.,dot(d,S));
  c+=vec3(1.6,.85,.35)*pow(s,14.)*.6+vec3(3.4,2.5,1.5)*pow(s,900.); if(d.y>.01){ vec2 q=d.xz/(d.y+.10)*.55+vec2(uG*.02,0.); float n=nuv(q); c=mix(c,mix(vec3(.42,.22,.24),vec3(1.7,.9,.5),pow(s,5.)),n*.75*smoothstep(.01,.12,d.y)); } return c; }
void main(){ vec2 p=uv(); vec3 ro=vec3(.4,.42+.05*sin(uT*2.),av()*1.9); vec3 rd=normalize(cam(vec3(-.05,-.10,1.),.03*sin(uT*1.4))*vec3(p,1.25)); vec3 c=ceu(rd);
  float t=marcha(ro,rd,60.,.62); if(t>0.){ vec3 q=ro+rd*t; vec3 n=nor(q.xz,.004+.0035*t); n=normalize(mix(n,vec3(0,1,0),clamp(t*.018,0.,.75))); float f=.03+.97*pow(1.-max(0.,dot(n,-rd)),5.); vec3 r=reflect(rd,n); r.y=abs(r.y);
    vec3 a=vec3(.01,.10,.12)+vec3(.05,.34,.30)*smoothstep(-.55,.05,q.y)*(.4+.6*pow(max(0.,dot(rd,S)),3.)); c=mix(a*.8,ceu(r),clamp(f,0.,1.))+vec3(2.6,1.7,.8)*pow(max(0.,dot(r,S)),240.);
    c=mix(c,ceu(vec3(rd.x,.01,rd.z)),1.-exp(-t*.035)); }
  O=vec4(c*.86,1.); }`,

cidade: COMUM + `
void main(){ vec2 p=uv(); float z0=av()*17.; vec3 ro=vec3(.35*sin(uT*1.1),2.5,z0); vec3 rd=normalize(cam(vec3(.02*sin(uT),.13,1.),.05*sin(uT*1.7))*vec3(p,.95));
  vec3 ceu=mix(vec3(.85,.26,.42),vec3(.05,.04,.16),smoothstep(-.02,.55,rd.y)); vec3 c=ceu; float s=0., best=-1.; vec3 col; 
  float tg=-ro.y/rd.y; if(rd.y<0.){ vec3 q=ro+rd*tg; if(abs(q.x)<3.4){ float m=0.; col=vec3(.020,.016,.032)+ceu*.10*fbm3(q.xz*vec2(3.,.4)); col+=vec3(.9,.75,.5)*smoothstep(.07,.03,abs(abs(q.x)-.09))*.25;
      for(int i=0;i<4;i++){ float x=-2.4+float(i)*1.6; float dir=i<2?-1.:1.; float sp=dir*(9.+3.*h1(float(i)))*uG; float k=(q.z-sp)/9.; float id=floor(k); float u=(fract(k)-.3-.4*h2(vec2(id,float(i))))*9.; 
        float l=smoothstep(.18,.0,abs(abs(q.x-x)-.30))*(smoothstep(0.,.25,u)*exp(-max(u,0.)*.55)+exp(-abs(u)*8.)); col+=(i<2?vec3(2.2,2.0,1.6):vec3(2.6,.16,.14))*l*1.2; }
      best=tg; } }
  vec2 cs=vec2(3.,3.4); vec2 gp=ro.xz/cs, id=floor(gp), st=sign(rd.xz), dl=abs(1./rd.xz)*cs, sd=(st*(id-gp)+st*.5+.5)*dl; float t=0.; vec2 nn=vec2(0.);
  for(int i=0;i<64;i++){ float te=min(sd.x,sd.y); float ax=id.x*cs.x+cs.x*.5; if(abs(ax)>3.4&&abs(ax)<34.){ float h=3.+15.*pow(h2(id+3.),1.8)+7.*step(.9,h2(id+9.)); vec2 ce=(id+.5)*cs, hf=cs*(.36+.1*h2(id+5.)); vec2 ta=(ce-st*hf-ro.xz)/rd.xz, tb=(ce+st*hf-ro.xz)/rd.xz; float a=max(ta.x,ta.y), b=min(tb.x,tb.y);
      if(a<b&&a>0.){ float y=ro.y+rd.y*a; if(y<h&&(best<0.||a<best)){ vec3 q=ro+rd*a; bool lx=ta.x>ta.y; float u=lx?q.z:q.x; vec2 w=vec2(u*2.6,y*2.1); vec2 wi=floor(w), wf=fract(w); float on=step(.50,h2(wi+id*17.+(lx?0.:50.))); float jn=smoothstep(.10,.18,wf.x)*smoothstep(.90,.82,wf.x)*smoothstep(.16,.24,wf.y)*smoothstep(.84,.76,wf.y);
          vec3 lz=mix(vec3(1.5,.95,.45),vec3(.55,.75,1.5),step(.78,h2(wi+id))); jn=mix(jn,.35,smoothstep(25.,75.,a)); col=vec3(.028,.022,.05)*(lx?1.5:1.)+lz*on*jn*(.35+.9*h2(wi+id*3.+1.)); 
          col+=step(.93,h2(id+21.))*step(h-.5,y)*vec3(1.4,.2,.9); best=a; break; } } }
    if(best>0.&&te>best) break; if(sd.x<sd.y){ sd.x+=dl.x; id.x+=st.x; } else { sd.y+=dl.y; id.y+=st.y; } }
  if(best>0.) c=mix(col,vec3(.50,.17,.34)*.8,1.-exp(-best*.016)); O=vec4(c,1.); }`,

deserto: COMUM + `
float du(vec2 p){ p.x+=.6*no(p*.35); float a=no(p*vec2(.30,.42)), b=no(R*p*.85+4.); float r=1.-abs(2.*a-1.); r=r*r*(3.-2.*r); return r*1.35+.30*(1.-abs(2.*b-1.))*r; }
float hm(vec2 p){ return du(p)*.8; } float hn(vec2 p){ vec2 q=p+.25*vec2(no(p*2.1),no(p*1.7+9.)); return hm(p)+.0035*sin(dot(q,vec2(.75,1.))*62.)*smoothstep(.0,.3,no(p*1.2))+.002*no(p*60.); }` + MARCHA + `
void main(){ vec2 p=uv(); float z=av()*1.0; vec3 ro=vec3(1.7+.2*uT,0.,z); ro.y=1.32+.1*uT; vec3 S=normalize(vec3(-.75,.26,.5)); vec3 rd=normalize(cam(vec3(-.12,-.17,1.),-.03+.03*uT)*vec3(p,1.3));
  float s=max(0.,dot(rd,S)); vec3 ceu=mix(vec3(1.15,.76,.40),vec3(.50,.47,.52),smoothstep(-.05,.65,rd.y)); ceu+=vec3(1.3,.75,.3)*pow(s,6.)*.5+vec3(3.,2.4,1.6)*pow(s,700.); vec3 c=ceu;
  float t=marcha(ro,rd,40.,.5); if(t>0.){ vec3 q=ro+rd*t; vec3 n=nor(q.xz,.0035+.0022*t); float sh=sombra(q+vec3(0,.012,0),S); float d=max(0.,dot(n,S))*sh; c=vec3(.86,.46,.17)*(d*1.95*vec3(1.1,.95,.75)+vec3(.20,.17,.25)*(.6+.4*n.y)); c+=vec3(1.,.7,.35)*pow(max(0.,dot(reflect(rd,n),S)),14.)*.25*sh;
    float g=1.-exp(-t*.075); c=mix(c,vec3(1.18,.76,.40),g); }
  float po=fbm(vec2(p.x*2.-uG*2.2,p.y*7.+uG*.3)); c+=vec3(.9,.55,.25)*pow(po,4.)*1.0*smoothstep(.35,-.5,p.y); O=vec4(c*.95,1.); }`,

aurora: COMUM + `
float cor2(vec2 p){ float w=fbm3(p*.55+vec2(uG*.10,0.)); float x=p.x+w*2.6-1.2+.5*sin(p.y*.7+uG*.25); float a=abs(fract(x*.36)-.5)*2.; return pow(1.-a,7.)*(.35+.65*no(p*vec2(3.2,1.)+uG*.5)); }
vec3 aur(vec3 d, int n){ vec3 c=vec3(0.); if(d.y<.02) return c; float j=h2(gl_FragCoord.xy)*.9; for(int i=0;i<n;i++){ float k=(float(i)+j)/float(n); float y=1.+k*1.9; vec2 q=d.xz*(y/(d.y+.06))*.8; float v=cor2(q+vec2(0.,uT*.3)); vec3 h=mix(vec3(.10,1.25,.72),vec3(.65,.18,1.25),smoothstep(.12,.85,k)); c+=v*h*exp(-k*2.6)*smoothstep(0.,.06,k); } return c*(9./float(n))*smoothstep(.02,.22,d.y); }
vec3 ceu(vec3 d, int n){ vec3 c=mix(vec3(.02,.10,.14),vec3(.004,.010,.032),smoothstep(0.,.55,d.y)); c+=stars(d)*.8; c+=aur(d,n); float m=.055+.07*fbm(vec2(atan(d.x,d.z)*7.,1.))+.03*no(vec2(atan(d.x,d.z)*40.,3.)); return mix(vec3(.006,.018,.028),c,smoothstep(m-.004,m+.004,d.y)); }
float fend(vec2 p){ p+=.35*vec2(fbm3(p*1.3),fbm3(p*1.3+7.)); vec2 i=floor(p), f=fract(p); float a=9.,b=9.; for(int y=-1;y<2;y++) for(int x=-1;x<2;x++){ vec2 g=vec2(x,y); float d=length(g+h22(i+g)-f); if(d<a){ b=a; a=d; } else b=min(b,d); } return b-a; }
void main(){ vec2 p=uv(); vec3 ro=vec3(0.,.55,av()*2.); vec3 rd=normalize(cam(vec3(.06,.10,1.),.04*sin(uT*1.2))*vec3(p,1.1)); vec3 c;
  if(rd.y>0.) c=ceu(rd,46); else { float t=-ro.y/rd.y; vec2 q=ro.xz+rd.xz*t; float e=fend(q*.9), e2=fend(q*2.7+5.); vec3 n=normalize(vec3((no(q*5.)-.5)*.10,1.,(no(q*5.+8.)-.5)*.10)); vec3 r=reflect(rd,n); r.y=abs(r.y); float f=.10+.90*pow(1.-max(0.,-rd.y),4.);
    vec3 g=vec3(.004,.10,.12)+vec3(.02,.28,.27)*fbm(q*.8)*.8; g+=vec3(.35,.95,.90)*(smoothstep(.055,.0,e)*.55+smoothstep(.05,.0,e2)*.20)*exp(-t*.13); c=mix(g*.75,ceu(r,18),clamp(f+.22,0.,1.)); c=mix(c,vec3(.02,.12,.15),1.-exp(-t*.03)); }
  O=vec4(c,1.); }`,

alpes: COMUM + `
float mo(vec2 p, int n){ float a=.5,s=0.,w=1.; p=p*.62+vec2(3.1,1.4); for(int i=0;i<n;i++){ float r=1.-abs(2.*no(p)-1.); r*=r*w; w=clamp(r*1.9,0.,1.); s+=r*a; p=R*p*2.05+1.7; a*=.47; } return s; }
float hm(vec2 p){ return pow(mo(p,6),1.35)*3.4; } float hn(vec2 p){ return pow(mo(p,9),1.35)*3.4; }` + MARCHA + `
void main(){ vec2 p=uv(); vec3 S=normalize(vec3(.80,.46,-.38)); vec3 ro=vec3(2.2+av()*.35,2.55+.05*uT,av()*1.1); vec3 rd=normalize(cam(vec3(.10,-.24,1.),.05-.05*uT)*vec3(p,1.35));
  float s=max(0.,dot(rd,S)); vec3 ceu=mix(vec3(1.12,.70,.52),vec3(.20,.33,.66),smoothstep(-.06,.42,rd.y))+vec3(1.,.55,.25)*pow(s,5.)*.5; vec3 c=ceu; float t=marcha(ro,rd,26.,.34); float T=t>0.?t:26.;
  if(t>0.){ vec3 q=ro+rd*t; vec3 n=nor(q.xz,.003+.0016*t); float sh=sombra(q+vec3(0,.015,0),S); float nv=smoothstep(.30,.52,n.y+.12*no(q.xz*9.))*smoothstep(.45,1.0,q.y); vec3 al=mix(vec3(.13,.11,.12)*(.6+.8*no(q.xz*22.)),vec3(.90,.93,1.),nv); float d=max(0.,dot(n,S))*sh; c=al*(d*vec3(2.5,1.70,1.15)+vec3(.16,.25,.48)*(.5+.5*n.y)); c=mix(c,vec3(.62,.60,.78),1.-exp(-t*.055)); }
  // mar de nuvens: camada de altura com ruído, integrada em passos
  float j=h2(gl_FragCoord.xy); float ac=0.; for(int i=0;i<34;i++){ float k=(float(i)+j)/34.; float d=T*k*k; vec3 q=ro+rd*d; float to=.92+.42*fbm3(q.xz*.55+uG*.08); ac+=smoothstep(to,to-.38,q.y)*(T/34.)*k*2.; if(ac>4.) break; } 
  vec3 nb=mix(vec3(.60,.62,.86),vec3(1.32,.90,.72),.35+.65*pow(s*.5+.5,2.)); c=mix(nb,c,exp(-ac*.95)); O=vec4(c*.92,1.); }`,

lava: COMUM + `
vec2 vo(vec2 p){ vec2 i=floor(p), f=fract(p); float a=9.,b=9.,id=0.; for(int y=-1;y<2;y++) for(int x=-1;x<2;x++){ vec2 g=vec2(x,y); vec2 o=h22(i+g); o=.5+.42*sin(uG*.5+6.28*o); float d=length(g+o-f); if(d<a){ b=a; a=d; id=h2(i+g); } else b=min(b,d); } return vec2(b-a,id); }
vec2 dom(vec2 p){ return p+.30*vec2(no(p*2.3),no(p*2.3+5.)); }
float hm(vec2 p){ vec2 v=vo(dom(p)*1.25); return smoothstep(.0,.24,v.x)*(.16+.20*v.y); } float hn(vec2 p){ return hm(p)+.045*fbm3(p*8.); }` + MARCHA + `
void main(){ vec2 p=uv(); vec3 ro=vec3(.0,1.15,av()*1.5); vec3 rd=normalize(cam(vec3(.05,-.22,1.),-.04*sin(uT*1.3))*vec3(p,1.15)); float fu=fbm(vec2(rd.x*2.2+uG*.05,rd.y*6.)+fbm3(rd.xy*4.)); vec3 ceu=mix(vec3(1.5,.32,.06),vec3(.10,.016,.014),smoothstep(-.02,.42,rd.y+.26*(fu-.4))); vec3 c=ceu;
  float t=marcha(ro,rd,24.,.55); if(t>0.){ vec3 q=ro+rd*t; vec2 v=vo(dom(q.xz)*1.25); vec3 n=nor(q.xz,.005+.002*t); float fl=no(q.xz*3.-uG*.6)*.7+.5; float h=smoothstep(.13,.0,v.x)*fl; c=vec3(.055,.030,.026)*(.5+n.y)+vec3(.9,.18,.04)*max(0.,dot(n,normalize(vec3(.1,.25,1.))))*.18; c+=vec3(2.6,.62,.07)*h+vec3(3.,1.9,.6)*h*h*h*1.1; c+=vec3(.9,.13,.02)*exp(-v.x*8.)*.35; c=mix(c,vec3(1.25,.28,.06),1.-exp(-t*.085)); }
  for(int i=0;i<3;i++){ float k=float(i); vec2 g=vec2(p.x*(7.+k*4.)+sin(p.y*6.+uG*2.+k)*.35, p.y*(7.+k*4.)-uG*(3.5+k)); vec2 id=floor(g); vec2 f=fract(g)-.5-(h22(id+k)-.5)*.7; c+=vec3(3.,1.1,.25)*step(.86,h2(id+k*7.))*smoothstep(.09,.0,length(f)); }
  O=vec4(c,1.); }`,

lua: COMUM + `uniform sampler2D uMapa;
float cr(vec2 p, float s, float q){ p*=s; vec2 i=floor(p), h=h22(i+s); float r=.16+.30*h.x*h.y; vec2 c=.5+(h-.5)*(1.-2.*r)*.98; float d=length(fract(p)-c)/r; float on=step(h2(i*1.7+s),q); float b=smoothstep(0.,1.,d); return on*r/s*(d<1.?(b*b*1.25-.85):.40*exp(-(d-1.)*5.)*smoothstep(2.2,1.,d)); }
float hm(vec2 p){ return .55*fbm3(p*.35)+cr(p,.45,.8)*.75+cr(R*p+3.,1.1,.75)*.8+cr(R*R*p+7.,2.6,.7)*.8; }
float hn(vec2 p){ return hm(p)+cr(p+2.,6.,.65)*.8+cr(R*p,14.,.6)*.8+cr(p+5.,31.,.5)*.7+.010*fbm(p*18.); }` + MARCHA + `
void main(){ vec2 p=uv(); vec3 S=normalize(vec3(-.80,.30,.10)); vec3 ro=vec3(1.4,.98,av()*.9); vec3 rd=normalize(cam(vec3(.06,-.02,1.),.03*uT)*vec3(p,1.3)); vec3 c=vec3(stars(rd));
  vec3 E=normalize(vec3(.20,.37,1.)); float b=dot(rd,E), rr=length(rd-E*b)/.155; if(b>0.&&rr<1.25){ if(rr<1.){ vec3 u=normalize(cross(vec3(0,1,0),E)), v=cross(E,u); vec3 l=(rd-E*b)/.155; vec3 n=vec3(dot(l,u),dot(l,v),sqrt(1.-rr*rr)); vec3 g=n; float a=.35; g.yz=mat2(cos(a),sin(a),-sin(a),cos(a))*g.yz; float lo=atan(g.x,g.z)-.95+uG*.02, la=asin(g.y); vec3 m=texture(uMapa,vec2(fract(lo/(2.*PI)+.5),.5-la/PI)).rgb; vec3 k=mix(vec3(.03,.13,.42),vec3(.16,.30,.10)+.12*no(vec2(lo,la)*14.),m.r); k=mix(k,vec3(.95),smoothstep(.50,.78,fbm(vec2(lo*4.,la*7.)+fbm3(vec2(la,lo)*5.)))*.9); k=mix(k,vec3(.95),smoothstep(1.1,1.25,abs(la)));
      float d=max(0.,dot(n,normalize(vec3(-.75,.35,.55)))); c=k*d*1.7+vec3(.2,.5,1.2)*pow(1.-n.z,3.)*d*1.3; } else c+=vec3(.2,.5,1.3)*exp(-(rr-1.)*22.)*.55*smoothstep(.6,-.6,dot(rd-E*b,normalize(vec3(1.,-.4,0.)))*8.); }
  float t=marcha(ro,rd,26.,.55); if(t>0.){ vec3 q=ro+rd*t; vec3 n=nor(q.xz,.0022+.0014*t); float sh=sombra(q+vec3(0,.010,0),S); float d=max(0.,dot(n,S))*sh; c=vec3(.60,.585,.56)*(.72+.5*fbm3(q.xz*5.))*(d*2.7+.012); }
  O=vec4(c,1.); }`,

buraco: COMUM + `
void main(){ vec2 p=uv(); float a=.30+uT*.10, D=9.6-av()*1.5; vec3 ro=vec3(sin(a)*D,1.05+.25*uT,-cos(a)*D); vec3 rd=normalize(cam(-ro+vec3(0.,.1,0.),.34-.05*uT)*vec3(p,1.28)); vec3 x=ro, v=rd; vec3 L=cross(x,v); float h2_=dot(L,L); vec3 c=vec3(0.); float tr=1.; bool in_=false;
  for(int i=0;i<150;i++){ float r2=dot(x,x), r=sqrt(r2); if(r<1.){ in_=true; break; } if(r>14.&&dot(x,v)>0.) break; float dt=clamp(.085*r,.03,.55); vec3 nx=x+v*dt; v+=-1.5*h2_*x/(r2*r2*r)*dt;
    if(x.y*nx.y<0.){ float k=x.y/(x.y-nx.y); vec3 q=mix(x,nx,k); float rr=length(q.xz); if(rr>2.3&&rr<7.4){ float an=atan(q.z,q.x); float w=an-uG*7./pow(rr,1.5)*1.3; float n=fbm(vec2(rr*3.4,0.)+vec2(cos(w),sin(w))*2.2)*.6+.55*no(vec2(rr*15.,3.+sin(w)*.6)); float dn=smoothstep(2.3,2.9,rr)*smoothstep(7.4,3.8,rr)*(.25+1.4*n*n)*.8; vec3 vel=normalize(vec3(-q.z,0.,q.x)); float dp=1./(1.-.52*dot(vel,-normalize(v))); dp=dp*dp*dp; vec3 k2=mix(vec3(1.8,1.35,.85),vec3(1.35,.36,.09),smoothstep(2.4,6.2,rr)); c+=tr*k2*dn*dp*.85; tr*=1.-clamp(dn*.75,0.,.9); } }
    x=nx; } if(!in_){ vec3 d=normalize(v); c+=tr*(stars(d)*1.3+vec3(.10,.05,.16)*pow(fbm(d.xy*2.4+3.),3.)*1.6); } O=vec4(c,1.); }`,

// ---------------------------------------------------------------- pós
blur: `#version 300 es
precision highp float; out vec4 O; uniform sampler2D uA; uniform vec2 uD; uniform float uCorte; uniform vec2 uOut;
void main(){ vec2 f=gl_FragCoord.xy/uOut; vec3 s=vec3(0.); float w=0.; for(int i=-7;i<8;i++){ float k=exp(-float(i*i)/20.); vec3 c=min(texture(uA,f+uD*float(i)).rgb,vec3(8.)); if(uCorte>0.){ float l=max(c.r,max(c.g,c.b)); c*=smoothstep(uCorte,uCorte+.6,l); } s+=c*k; w+=k; } O=vec4(s/w,1.); }`,

final: `#version 300 es
precision highp float; out vec4 O; uniform sampler2D uCena,uTxt,uB1,uB2,uB3; uniform vec2 uRes; uniform vec2 uDir; uniform float uZoom,uFlash,uG,uFade,uCA,uSeedy,uTxtBlur,uSat; uniform float uBloom;
float h2(vec2 p){ vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
void main(){ vec2 f=gl_FragCoord.xy/uRes, c=f-.5; float j=h2(gl_FragCoord.xy+uSeedy)-.5; vec3 s=vec3(0.); vec4 tx=vec4(0.); bool mv=uZoom>.002||length(uDir)>.0005; int n=mv?16:1; float ca=uCA*dot(c,c);
  for(int i=0;i<n;i++){ float k=mv?((float(i)+.5+j)/float(n)-.5):0.; vec2 q=.5+c*(1.+uZoom*k)+uDir*k; vec2 d=c*ca; s+=vec3(texture(uCena,q+d).r,texture(uCena,q).g,texture(uCena,q-d).b); vec2 qt=.5+c*(1.+uZoom*k*uTxtBlur)+uDir*k*uTxtBlur; vec2 dt=d*.35; vec4 a=texture(uTxt,qt); a.r=texture(uTxt,qt+dt).r; a.b=texture(uTxt,qt-dt).b; tx+=a; }
  s/=float(n); tx/=float(n); s+=(texture(uB1,f).rgb*.55+texture(uB2,f).rgb*.55+texture(uB3,f).rgb*.6)*uBloom;
  s=mix(vec3(dot(s,vec3(.3,.6,.1))),s,uSat); s=s*(1.+s*.12)/(1.+s*.62); s=pow(clamp(s,0.,1.),vec3(1./1.75)); s=mix(s,s*s*(3.-2.*s),.32); // tom
  s*=1.-.85*dot(c*vec2(1.,.8),c*vec2(1.,.8))*1.25; s=s*(1.-tx.a)+tx.rgb; s+=uFlash*vec3(.95,.80,1.)*(uFlash+.25); s*=uFade; 
  float g=h2(gl_FragCoord.xy*1.01+fract(uG*7.13)*913.); s+=(g-.5)*.050*(1.-.5*dot(s,vec3(.33))); O=vec4(s,1.); }`,
};

// ---------------------------------------------------------------- F: túnel de etiquetas (instanciado)
export const PILULA_VS = `#version 300 es
precision highp float; layout(location=0) in vec4 aPos; layout(location=1) in vec4 aInf; // x,y,z,escala | índice, giro, brilho, tom
uniform float uAsp; uniform float uRoll; out vec2 vUv; flat out vec4 vInf; out float vZ;
void main(){ vec2 q=vec2(gl_VertexID&1,(gl_VertexID>>1)&1); vec2 c=(q-.5)*vec2(1.,.1875)*aPos.w; float s=sin(aInf.y),k=cos(aInf.y); vec3 p=vec3(aPos.xy+vec2(c.x*k,c.y+c.x*s*.25),aPos.z+c.x*s); float a=uRoll; p.xy=mat2(cos(a),sin(a),-sin(a),cos(a))*p.xy; vZ=p.z; vUv=q; vInf=aInf; gl_Position=vec4(p.x*1.15/uAsp,p.y*1.15,(p.z-1.)*.9,p.z); }`;
export const PILULA_FS = `#version 300 es
precision highp float; in vec2 vUv; flat in vec4 vInf; in float vZ; out vec4 O; uniform sampler2D uAtl;
void main(){ float i=vInf.x; vec2 u=vec2((mod(i,4.)+vUv.x)/4.,(floor(i/4.)+1.-vUv.y)/12.); vec4 t=texture(uAtl,u); if(t.a<.02) discard; vec3 c=t.rgb*vInf.z; float f=exp(-max(vZ-1.2,0.)*.16)*smoothstep(.12,.5,vZ); O=vec4(c*f,t.a*smoothstep(.12,.5,vZ)); }`;
