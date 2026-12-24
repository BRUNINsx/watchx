import * as THREE from 'three';
export const clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)), lerp=(a,b,t)=>a+(b-a)*t;
export const sm=(a,b,t)=>{const x=clamp((t-a)/(b-a));return x*x*x*(x*(x*6-15)+10)}, ss=(a,b,t)=>{const x=clamp((t-a)/(b-a));return x*x*(3-2*x)};
export const hash=n=>{const x=Math.sin(n*127.1+311.7)*43758.5453;return x-Math.floor(x)};
export const vnoise=(t,s=0)=>{const i=Math.floor(t),f=t-i,u=f*f*f*(f*(f*6-15)+10);return lerp(hash(i+s*57.3),hash(i+1+s*57.3),u)*2-1};
export const fbm=(t,s=0)=>vnoise(t,s)*.6+vnoise(t*2.13,s+7)*.28+vnoise(t*4.31,s+13)*.12;
/* curva monótona por chaves [[t,v],...] (v número ou array) */
export function K(keys){const T=keys.map(k=>k[0]),A=Array.isArray(keys[0][1]),n=T.length,D=A?keys[0][1].length:1,V=keys.map(k=>A?k[1]:[k[1]]);
 const M=Array.from({length:D},(_,d)=>{const s=[],m=new Array(n).fill(0);for(let i=0;i<n-1;i++)s.push((V[i+1][d]-V[i][d])/(T[i+1]-T[i]));
  m[0]=s[0]*.9;m[n-1]=s[n-2]*.9;for(let i=1;i<n-1;i++)m[i]=s[i-1]*s[i]<=0?0:3*(T[i+1]-T[i-1])/((2*T[i+1]-T[i]-T[i-1])/s[i-1]+(T[i+1]+T[i]-2*T[i-1])/s[i]);return m});
 return t=>{let i=0;if(t<=T[0])return A?[...V[0]]:V[0][0];if(t>=T[n-1])return A?[...V[n-1]]:V[n-1][0];while(t>T[i+1])i++;const h=T[i+1]-T[i],x=(t-T[i])/h,x2=x*x,x3=x2*x;
  const o=[];for(let d=0;d<D;d++)o.push((2*x3-3*x2+1)*V[i][d]+(x3-2*x2+x)*h*M[d][i]+(-2*x3+3*x2)*V[i+1][d]+(x3-x2)*h*M[d][i+1]);return A?o:o[0]}}
export const V3=(x=0,y=0,z=0)=>new THREE.Vector3(x,y,z);

export const G={ // uniforms globais
 uTime:{value:0}, uRimCol:{value:new THREE.Color(0x88aaff)}, uRimDir:{value:V3(.6,.5,-.6)}, uRimPow:{value:.6}, uAmbToon:{value:1}, uWet:{value:0}, uBlA:{value:V3(.36,.006,.012)}, uBlB:{value:V3(.20,.0,.008)}, uBlE:{value:0}, uFill:{value:V3(0,0,0)}};
let _id=0; const srgb=x=>x<=.04045?x/12.92:Math.pow((x+.055)/1.055,2.4);

const NOISE=`float h31(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
float n3(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fb3(vec3 p){return n3(p)*.55+n3(p*2.1+3.)*.28+n3(p*4.3+7.)*.17;}`;
export {NOISE};
/* material toon: 3 tons + rim + id/normal/profundidade p/ contorno. frag/pars: injeções de cada material */
export function toon(o={}){
 const m=new THREE.MeshToonMaterial({color:o.color??0xffffff,vertexColors:!!o.vc,map:o.map||null,side:o.side??THREE.FrontSide,emissive:o.emissive??0,emissiveMap:o.emissiveMap||null,emissiveIntensity:o.ei??1});
 const id=o.id??(100+(_id++)%90); const U=m.userData.u={uId:{value:id},uSoft:{value:o.soft??.25},uRimK:{value:o.rim??1},uSpec:{value:o.spec??0},uLift:{value:o.lift??0},...(o.u||{})};
 m.onBeforeCompile=s=>{Object.assign(s.uniforms,U,G);
  s.vertexShader='attribute float pid; varying float vPid; varying vec3 vRest; varying vec3 vWp;'+(o.vpars||'')+'\n'+s.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\n vPid=pid; vRest=position;'+(o.vert||'')).replace('#include <project_vertex>','#include <project_vertex>\n vWp=(modelMatrix*vec4(transformed,1.)).xyz;');
  s.fragmentShader='layout(location = 1) out highp vec4 gInfo;\nuniform float uId,uSoft,uRimK,uSpec,uTime,uRimPow,uWet,uLift; uniform vec3 uRimCol,uRimDir,uBlA,uBlB,uFill; uniform float uBlE; varying float vPid; varying vec3 vRest; varying vec3 vWp;\n'+(o.pars||'')+'\n'+s.fragmentShader
   .replace('#include <gradientmap_pars_fragment>',NOISE+`
vec3 getGradientIrradiance(vec3 n,vec3 l){float d=dot(n,l);float s=smoothstep(-.03,.05,d)*.60+smoothstep(.40,.52,d)*.40;return vec3(mix(s,clamp(d*.75+.25,0.,1.)*step(-.33,d),uSoft));}`)
   .replace('#include <color_fragment>','#include <color_fragment>\n float idAdd=0.; float specK=uSpec; vec3 emi=vec3(0.);'+(o.frag||''))
   .replace('#include <normal_fragment_maps>','#include <normal_fragment_maps>\n'+(o.nfrag||''))
   .replace('#include <opaque_fragment>',`
 vec3 Vv=normalize(vViewPosition); float fr=1.-clamp(dot(normal,Vv),0.,1.); vec3 rd=normalize((viewMatrix*vec4(uRimDir,0.)).xyz);
 float rm=smoothstep(.55,.72,fr)*smoothstep(-.05,.45,dot(normal,rd)); outgoingLight+=uRimCol*rm*uRimPow*uRimK*(.35+diffuseColor.rgb);
 if(specK>0.){vec3 hv=normalize(rd*.6+Vv+vec3(.1,.6,.2)); float sp=pow(max(dot(normal,hv),0.),60.); outgoingLight+=uRimCol*smoothstep(.35,.6,sp)*specK*.6*uRimPow;}
 outgoingLight+=emi; if(uId<99.5)outgoingLight+=diffuseColor.rgb*uFill*(.45+.55*clamp(dot(normal,vec3(.25,.35,.9)),0.,1.)); ${o.last||''}
 #include <opaque_fragment>
 gInfo=vec4(normal.xy,vViewPosition.z,uId+${o.id===undefined?'0.':o.seam?'(floor(vPid)+.5*smoothstep(.47,.53,fract(vPid)))':'vPid'}+idAdd);`);};
 m.customProgramCacheKey=()=>JSON.stringify([o.key||'',o.frag||'',o.nfrag||'',o.vert||'',o.last||'',o.id!==undefined,o.seam||0]);
 return m}

/* material "fotográfico" p/ cenário: PBR + relevo procedural (hgt em metros), sem contorno (id>=200) */
export function real(o={}){const m=new THREE.MeshStandardMaterial({color:o.color??0x888888,roughness:o.rough??.8,metalness:o.metal??0,side:o.side??THREE.FrontSide,emissive:o.emissive??0,emissiveIntensity:o.ei??1,vertexColors:!!o.vc,envMapIntensity:o.env??1});
 const id=o.id??(200+(_id++)%40),U=m.userData.u={uId:{value:id},...(o.u||{})};
 m.onBeforeCompile=s=>{Object.assign(s.uniforms,U,G);
  s.vertexShader='attribute float pid; varying float vPid; varying vec3 vRest; varying vec3 vWp;\n'+s.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\n vPid=pid; vRest=position;').replace('#include <project_vertex>','#include <project_vertex>\n vWp=(modelMatrix*vec4(transformed,1.)).xyz;');
  s.fragmentShader='layout(location = 1) out highp vec4 gInfo;\nuniform float uId,uTime,uRimPow; uniform vec3 uRimCol,uRimDir,uBlA,uBlB; varying float vPid; varying vec3 vRest; varying vec3 vWp;\n'+NOISE+(o.pars||'')+'\n'+s.fragmentShader
   .replace('#include <color_fragment>',`#include <color_fragment>
 float rgh=1.,hgt=0.,mtl=0.,spc=1.;vec3 emi=vec3(0.);float zd=length(vViewPosition);vec3 gN=normalize(cross(dFdx(vWp),dFdy(vWp)));vec2 wu=abs(gN.y)>.6?vWp.xz:abs(gN.x)>.5?vWp.zy:vWp.xy;
 `+(o.frag||''))
   .replace('#include <roughnessmap_fragment>','float roughnessFactor=clamp(roughness*rgh,.04,1.);').replace('#include <metalnessmap_fragment>','float metalnessFactor=clamp(metalness+mtl,0.,1.);')
   .replace('#include <normal_fragment_maps>',`#include <normal_fragment_maps>
 {vec3 Sx=dFdx(-vViewPosition),Sy=dFdy(-vViewPosition);vec3 R1=cross(Sy,normal),R2=cross(normal,Sx);float dt=dot(Sx,R1);vec3 gr=sign(dt)*(dFdx(hgt)*R1+dFdy(hgt)*R2);vec3 nn=normalize(abs(dt)*normal-gr*smoothstep(14.,2.,zd));if(dot(nn,normalize(vViewPosition))>0.)normal=nn;}
 `+(o.nfrag||''))
   .replace('#include <opaque_fragment>',`vec3 Vv=normalize(vViewPosition);outgoingLight=clamp(outgoingLight,0.,6.)+emi;`+(o.last||'')+`
 #include <opaque_fragment>
 gInfo=vec4(normalize(vNormal).xy*faceDirection,vViewPosition.z,uId);`)};
 m.customProgramCacheKey=()=>'real'+JSON.stringify([o.key||'',o.frag||'',o.nfrag||'',o.last||'',o.pars||'']);return m}

/* malha genérica com atributo pid */
export function mesh(geo,mat,p,r,s){if(!geo.attributes.pid)geo.setAttribute('pid',new THREE.BufferAttribute(new Float32Array(geo.attributes.position.count),1));const m=new THREE.Mesh(geo,mat);m.castShadow=m.receiveShadow=true;if(p)m.position.set(...p);if(r)m.rotation.set(...r);if(s)typeof s==='number'?m.scale.setScalar(s):m.scale.set(...s);return m}

const _mc={};export async function loadModel(name,matFor){const [man,buf]=await Promise.all([fetch(`/assets/${name}.json`).then(r=>r.json()),fetch(`/assets/${name}.bin`).then(r=>r.arrayBuffer())]);
 const bones=man.bones.map(b=>{const x=new THREE.Bone();x.name=b.name;return x}),W=man.bones.map(b=>V3(...b.pos));
 man.bones.forEach((b,i)=>{if(b.parent>=0){bones[b.parent].add(bones[i]);bones[i].position.copy(W[i]).sub(W[b.parent])}else bones[i].position.copy(W[i])});
 const g=new THREE.Group();g.add(bones[0]);bones[0].updateMatrixWorld(true);const sk=new THREE.Skeleton(bones),B={},rest={};bones.forEach((b,i)=>{B[b.name]=b;rest[b.name]=W[i]});
 const parts={};for(const p of man.parts){const geo=new THREE.BufferGeometry(),n=p.pos[1]/3;
  geo.setAttribute('position',new THREE.BufferAttribute(new Float32Array(buf,p.pos[0],p.pos[1]),3));geo.setAttribute('normal',new THREE.BufferAttribute(new Int8Array(buf,p.nor[0],p.nor[1]),3,true));
  const c=new Uint8Array(buf,p.col[0],p.col[1]),cf=new Float32Array(n*3);for(let i=0;i<cf.length;i++)cf[i]=srgb(c[i]/255);geo.setAttribute('color',new THREE.BufferAttribute(cf,3));
  geo.setAttribute('pid',new THREE.BufferAttribute(new Float32Array(buf,p.pid[0],p.pid[1]),1));geo.setAttribute('skinIndex',new THREE.BufferAttribute(new Uint8Array(buf,p.si[0],p.si[1]),4));geo.setAttribute('skinWeight',new THREE.BufferAttribute(new Uint8Array(buf,p.sw[0],p.sw[1]),4,true));
  geo.setIndex(new THREE.BufferAttribute(new Uint32Array(buf,p.idx[0],p.idx[1]),1));
  const m=new THREE.SkinnedMesh(geo,matFor(p));m.name=p.name;m.frustumCulled=false;m.castShadow=m.receiveShadow=true;g.add(m);m.bind(sk,new THREE.Matrix4());parts[p.name]=m}
 return {group:g,bones:B,rest,parts,skel:sk}}

/* ============ pipeline ============ */
const FS=`varying vec2 vUv;void main(){vUv=position.xy*.5+.5;gl_Position=vec4(position.xy,0.,1.);}`;
export class Pipe{constructor(w,h){this.w=w;this.h=h;const r=this.r=new THREE.WebGLRenderer({antialias:false,preserveDrawingBuffer:true});r.setPixelRatio(1);r.setSize(w,h);r.shadowMap.enabled=true;r.shadowMap.type=THREE.PCFSoftShadowMap;r.autoClear=false;r.toneMapping=THREE.NoToneMapping;document.body.appendChild(r.domElement);
  const HF=THREE.HalfFloatType,N=THREE.NearestFilter,L=THREE.LinearFilter;
  this.rt=new THREE.WebGLRenderTarget(w,h,{count:2,type:HF,minFilter:N,magFilter:N});
  this.c1=new THREE.WebGLRenderTarget(w,h,{type:HF,minFilter:L,magFilter:L,depthBuffer:false});this.c2=this.c1.clone();
  this.b1=new THREE.WebGLRenderTarget(w>>2,h>>2,{type:HF,depthBuffer:false});this.b2=this.b1.clone();this.b3=new THREE.WebGLRenderTarget(w>>4,h>>4,{type:HF,depthBuffer:false});this.b4=this.b3.clone();
  this.refl=new THREE.WebGLRenderTarget(w>>1,h>>1,{count:2,type:HF});
  this.q=new THREE.Mesh(new THREE.PlaneGeometry(2,2));this.q.frustumCulled=false;this.qs=new THREE.Scene();this.qs.add(this.q);this.qc=new THREE.Camera();
  const PX=()=>new THREE.Vector2(1/w,1/h),sh=(f,u)=>new THREE.ShaderMaterial({vertexShader:FS,fragmentShader:f,uniforms:u,depthTest:false,depthWrite:false});
  this.edge=sh(`varying vec2 vUv;uniform sampler2D tC,tI;uniform vec2 px;uniform float W;uniform vec3 ink,fogC;uniform float fogD,uEnv,uAO,uHT;uniform sampler2D tA;
   void main(){vec4 c=texture2D(tC,vUv),i0=texture2D(tI,vUv);float d0=i0.z,mn=d0;float hit=0.,cre=0.;float env=step(99.5,i0.w);
    for(int k=0;k<16;k++){float a=float(k)*2.39996,rr=sqrt((float(k)+.7)/16.);vec2 o=vec2(cos(a),sin(a))*rr*W;vec4 s=texture2D(tI,vUv+o*px);vec4 s2=texture2D(tI,vUv-o*px);
     float idd=step(.2,abs(s.w-i0.w));float dd=abs(s.z+s2.z-2.*d0)/max(.2,min(d0,min(s.z,s2.z)));float dpt=smoothstep(.022,.05,dd);
     vec3 n0=vec3(i0.xy,sqrt(max(0.,1.-dot(i0.xy,i0.xy)))),n1=vec3(s.xy,sqrt(max(0.,1.-dot(s.xy,s.xy))));float nn=smoothstep(.55,.95,1.-dot(n0,n1));
     float both=min(env,step(99.5,s.w));float w=mix(1.,step(rr,.62),both)*mix(1.,uEnv,step(199.5,min(s.w,i0.w)));
     hit+=max(idd,dpt)*w;cre+=nn*w*(1.-idd);mn=min(mn,s.z);}
    float e=smoothstep(.0,.30,hit/16.);e=max(e,.75*smoothstep(.10,.45,cre/16.));float f=1.-exp(-mn*fogD);e*=1.-.85*smoothstep(5.,26.,mn);
    if(uAO>0.){float a=0.,ws=0.;for(int i=-1;i<=2;i++)for(int j=-1;j<=2;j++){vec2 u=vUv+(vec2(i,j)-.5)*2.*px;vec2 r=texture2D(tA,u).rg;float q=exp(-abs(r.g-d0)*12./max(.3,d0))+1e-4;a+=r.r*q;ws+=q;}a/=ws;float l=max(c.r,max(c.g,c.b));c.rgb*=mix(1.,a,uAO*mix(1.,.55,1.-env)*(1.-smoothstep(.9,1.8,l)));}
    if(uHT>0.&&env<.5&&d0>.02){float l=dot(c.rgb,vec3(.3,.59,.11));vec2 g=mat2(.7071,-.7071,.7071,.7071)*(vUv/px)/(9.5*(1./px.y)/1920.);float dt=length(fract(g)-.5);float sh=1.-smoothstep(.02,.16,l);c.rgb*=1.-uHT*smoothstep(sh*.50+.06,sh*.50-.06,dt)*sh;}
    vec3 L=mix(ink,fogC,f);gl_FragColor=vec4(mix(c.rgb,L,e),1.);}`,{tC:{value:this.rt.textures[0]},tI:{value:this.rt.textures[1]},px:{value:PX()},W:{value:6.2*h/1920},ink:{value:new THREE.Color(0x050508)},fogC:{value:new THREE.Color(0)},fogD:{value:0},uEnv:{value:.12},uAO:{value:0},uHT:{value:0},tA:{value:null}});
  this.aoT=new THREE.WebGLRenderTarget(w>>1,h>>1,{type:HF,minFilter:N,magFilter:N,depthBuffer:false});this.edge.uniforms.tA.value=this.aoT.texture;this.dof={f:2,k:0};
  this.ao=sh(`varying vec2 vUv;uniform sampler2D tI;uniform vec2 tn;uniform float R;vec3 ps(vec2 u,float z){return vec3((u*2.-1.)*tn*z,-z);}
   void main(){vec4 i0=texture2D(tI,vUv);float z=i0.z;if(z<.02||z>30.){gl_FragColor=vec4(1.,z,0.,1.);return;}vec3 p=ps(vUv,z),n=vec3(i0.xy,sqrt(max(0.,1.-dot(i0.xy,i0.xy))));vec2 g=floor(gl_FragCoord.xy);float a0=fract(52.9829189*fract(dot(g,vec2(.06711056,.00583715))))*6.2832;float oc=0.;float rr=R*min(1.,z*.8+.1);
    for(int i=0;i<12;i++){float fi=float(i)+.5;float r=sqrt(fi/12.);float a=a0+fi*2.39996;float el=1.-2.*fract(fi*.618+a0*.159);vec3 d=normalize(vec3(cos(a)*sqrt(1.-el*el),sin(a)*sqrt(1.-el*el),el));d*=sign(dot(d,n)+1e-4);vec3 q=p+n*.012*z*.4+d*rr*mix(.12,1.,r*r);vec2 u=q.xy/(-q.z*tn)*.5+.5;float zs=texture2D(tI,u).z;float df=-q.z-zs;oc+=step(.004*z,df)*step(.02,zs)*smoothstep(0.,1.,rr*1.6/max(1e-3,abs(z-zs)));}
    float a=1.-oc/12.;gl_FragColor=vec4(clamp(pow(a,1.7)*1.15,0.,1.),z,0.,1.);}`,{tI:{value:this.rt.textures[1]},tn:{value:new THREE.Vector2()},R:{value:.42}});
  this.dofM=sh(`varying vec2 vUv;uniform sampler2D t,tI;uniform vec2 px;uniform float f,k;float cc(float z){z=z<.02?60.:z;return clamp(abs(1./z-1./f)*k,0.,1.);}
   void main(){vec3 c0=texture2D(t,vUv).rgb;float z0=texture2D(tI,vUv).z;z0=z0<.02?60.:z0;float c1=cc(z0);vec3 c=c0;float w=1.;float M=15.*(1./px.y)/1920.;float a0=fract(52.9829189*fract(dot(floor(gl_FragCoord.xy),vec2(.06711056,.00583715))))*6.2832;
    for(int i=0;i<18;i++){float r=sqrt((float(i)+.5)/18.),a=float(i)*2.39996+a0;vec2 u=vUv+vec2(cos(a),sin(a))*r*M*px;float z=texture2D(tI,u).z;z=z<.02?60.:z;float cs=cc(z);float use=z<z0-.05?cs:min(cs,c1);float g=smoothstep(r-.12,r+.02,use);vec3 s=min(texture2D(t,u).rgb,vec3(6.));c+=s*g;w+=g;}gl_FragColor=vec4(c/w,1.);}`,{t:{value:null},tI:{value:this.rt.textures[1]},px:{value:PX()},f:{value:2},k:{value:0}});
  this.down=sh(`varying vec2 vUv;uniform sampler2D t;uniform vec2 px;uniform float th;void main(){vec3 c=vec3(0.);for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++)c+=min(texture2D(t,vUv+vec2(i,j)*px*1.4).rgb,vec3(12.));c/=9.;float l=max(c.r,max(c.g,c.b));gl_FragColor=vec4(c*smoothstep(th,th+.7,l),1.);}`,{t:{value:null},px:{value:PX()},th:{value:.8}});
  this.blur=sh(`varying vec2 vUv;uniform sampler2D t;uniform vec2 d;void main(){vec3 c=vec3(0.);float w=0.;for(int i=-6;i<=6;i++){float g=exp(-float(i*i)/14.);c+=texture2D(t,vUv+d*float(i)).rgb*g;w+=g;}gl_FragColor=vec4(c/w,1.);}`,{t:{value:null},d:{value:new THREE.Vector2()}});
  this.fin=sh(`varying vec2 vUv;uniform sampler2D t,b,bb;uniform vec2 px,zc;uniform float time,bloom,grain,vig,chroma,expo,sat,zoom,flash,black,rgbSplit;uniform vec3 lift,tint,flashC;
   float h(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
   vec3 S(vec2 u){vec3 c=texture2D(t,u).rgb;vec3 a=texture2D(t,u+px*vec2(1,0)).rgb,b2=texture2D(t,u-px*vec2(1,0)).rgb,d=texture2D(t,u+px*vec2(0,1)).rgb,e=texture2D(t,u-px*vec2(0,1)).rgb;
     vec3 k=vec3(.3,.59,.11);float l=dot(c,k),la=dot(a,k),lb=dot(b2,k),ld=dot(d,k),le=dot(e,k);float mx=max(max(la,lb),max(ld,le)),mi=min(min(la,lb),min(ld,le));float r=(max(mx,l)-min(mi,l))/(max(mx,l)+.02);float w=smoothstep(.12,.5,r)*.5;return mix(c,(a+b2+d+e)*.25,w);}
   void main(){vec2 u=vUv;vec2 dc=u-zc;vec3 c;
    if(zoom>.001){c=vec3(0.);for(int i=0;i<10;i++)c+=texture2D(t,u-dc*zoom*(float(i)+h(vUv*900.+time))/10.).rgb;c/=10.;}
    else c=S(u);
    vec2 q=(u-.5);float r2=dot(q,q);vec2 ca=q*(chroma*.0035*(r2*3.+.15))+vec2(rgbSplit,0.);c.r=mix(c.r,texture2D(t,u+ca).r,step(1e-5,abs(ca.x)+abs(ca.y)));c.b=mix(c.b,texture2D(t,u-ca).b,step(1e-5,abs(ca.x)+abs(ca.y)));
    c+=texture2D(b,u).rgb*bloom+texture2D(bb,u).rgb*bloom*.9;c*=expo;
    c=c*(1.+c*.12)/(1.+c*.62)*1.18;  // ombro suave
    float l=dot(c,vec3(.25,.65,.1));c=mix(vec3(l),c,sat);c=c*tint+lift*(1.-smoothstep(0.,.35,l));
    vec2 vq=q*vec2(1.05,.92);c*=mix(1.,smoothstep(.62,.18,length(vq)),vig);c=mix(c,flashC,flash);c*=1.-black;
    c=pow(clamp(c,0.,1.),vec3(1./2.2));float g=h(gl_FragCoord.xy+fract(time*61.7)*917.)-.5;c+=g*grain*(1.-.6*l)*(1.-black);gl_FragColor=vec4(c,1.);}`,
   {t:{value:this.c2.texture},b:{value:this.b1.texture},bb:{value:this.b3.texture},px:{value:PX()},zc:{value:new THREE.Vector2(.5,.5)},time:{value:0},bloom:{value:.55},grain:{value:.055},vig:{value:.75},chroma:{value:1},expo:{value:1.15},sat:{value:1.05},zoom:{value:0},flash:{value:0},black:{value:0},rgbSplit:{value:0},lift:{value:new THREE.Color(.004,.007,.014)},tint:{value:new THREE.Color(1,1,1)},flashC:{value:new THREE.Color(1,1,1)}});
  this.F=this.fin.uniforms;this.vc=new THREE.PerspectiveCamera();this.tm=new THREE.Matrix4();this.mm=new THREE.Matrix4();this.mir=new THREE.WebGLRenderTarget(w,h,{minFilter:L,magFilter:L,depthBuffer:false})}
 /* mapa de reflexo da própria cena (uma vez por cenário) */
 envOf(scene,p,hide=[]){const g=this.pm||(this.pm=new THREE.PMREMGenerator(this.r));hide.forEach(o=>o.visible=false);const f=scene.fog;scene.fog=null;const t=g.fromScene(scene,.02,.05,40,{size:128,position:V3(...p)}).texture;scene.fog=f;hide.forEach(o=>o.visible=true);scene.environment=t;return t}
 pass(m,t){this.q.material=m;this.r.setRenderTarget(t);this.r.render(this.qs,this.qc)}
 reflect(scene,cam,hide){const v=this.vc;cam.updateMatrixWorld();v.fov=cam.fov;v.aspect=cam.aspect;v.near=cam.near;v.far=cam.far;const p=V3().setFromMatrixPosition(cam.matrixWorld),q=new THREE.Quaternion().setFromRotationMatrix(cam.matrixWorld),f=V3(0,0,-1).applyQuaternion(q),u=V3(0,1,0).applyQuaternion(q);p.y*=-1;f.y*=-1;u.y*=-1;v.position.copy(p);v.up.copy(u).multiplyScalar(-1);v.lookAt(p.clone().add(f));v.updateMatrixWorld();v.updateProjectionMatrix();
  // recorte abaixo do chão
  const pl=new THREE.Plane(V3(0,1,0),.0).applyMatrix4(v.matrixWorldInverse),cp=new THREE.Vector4(pl.normal.x,pl.normal.y,pl.normal.z,pl.constant),pm=v.projectionMatrix,e=pm.elements,Q=new THREE.Vector4((Math.sign(cp.x)+e[8])/e[0],(Math.sign(cp.y)+e[9])/e[5],-1,(1+e[10])/e[14]);
  this.tm.set(.5,0,0,.5,0,.5,0,.5,0,0,.5,.5,0,0,0,1).multiply(v.projectionMatrix).multiply(v.matrixWorldInverse);
  cp.multiplyScalar(2/cp.dot(Q));e[2]=cp.x;e[6]=cp.y;e[10]=cp.z+1-.003;e[14]=cp.w;
  hide.forEach(o=>o.visible=false);this.r.setRenderTarget(this.refl);this.r.setClearColor(this.bg||0,1);this.r.clear();this.r.render(scene,v);hide.forEach(o=>o.visible=true)}
 /* espelho plano: câmera virtual -> resultado completo (com contorno) em this.mir; textura projetada por this.mm */
 mirror(scene,cam,p0,n,t,hide){const v=this.vc;cam.updateMatrixWorld();v.fov=cam.fov;v.aspect=cam.aspect;v.near=cam.near;v.far=cam.far;const p=V3().setFromMatrixPosition(cam.matrixWorld),q=new THREE.Quaternion().setFromRotationMatrix(cam.matrixWorld),f=V3(0,0,-1).applyQuaternion(q),u=V3(0,1,0).applyQuaternion(q);p.addScaledVector(n,-2*p.clone().sub(p0).dot(n));f.addScaledVector(n,-2*f.dot(n));u.addScaledVector(n,-2*u.dot(n));v.position.copy(p);v.up.copy(u);v.lookAt(p.clone().add(f));v.updateMatrixWorld();v.updateProjectionMatrix();this.mm.set(.5,0,0,.5,0,.5,0,.5,0,0,.5,.5,0,0,0,1).multiply(v.projectionMatrix).multiply(v.matrixWorldInverse);hide.forEach(o=>o.visible=false);this.render(scene,v,null,t,this.mir);hide.forEach(o=>o.visible=true)}
 render(scene,cam,fx,t,out=null){const r=this.r;G.uTime.value=t;r.setRenderTarget(this.rt);r.setClearColor(this.bg||0,1);r.clear();
  // o alvo 1 é limpo com a mesma cor: profundidade 0 => trata como infinito no contorno
  r.render(scene,cam);const E=this.edge.uniforms;const fg=scene.fog;if(fg){E.fogC.value.copy(fg.color);E.fogD.value=fg.density}else E.fogD.value=0;if(E.uAO.value>0){const h=Math.tan(cam.fov*Math.PI/360);this.ao.uniforms.tn.value.set(h*cam.aspect,h);this.pass(this.ao,this.aoT)}this.pass(this.edge,this.c1);
  this.pass(this.copy||(this.copy=new THREE.ShaderMaterial({vertexShader:FS,fragmentShader:'varying vec2 vUv;uniform sampler2D t;void main(){gl_FragColor=texture2D(t,vUv);}',uniforms:{t:{value:this.c1.texture}},depthTest:false,depthWrite:false})),this.c2);
  if(fx){r.setRenderTarget(this.c2);r.render(fx,cam)}
  if(this.dof.k>0){const d=this.dofM.uniforms;d.t.value=this.c2.texture;d.f.value=this.dof.f;d.k.value=this.dof.k;this.pass(this.dofM,this.c1);this.pass(this.copy,this.c2)}
  const D=this.down.uniforms;D.t.value=this.c2.texture;D.px.value.set(1/this.w,1/this.h);D.th.value=.75;this.pass(this.down,this.b1);const B=this.blur.uniforms;
  B.t.value=this.b1.texture;B.d.value.set(4/this.w,0);this.pass(this.blur,this.b2);B.t.value=this.b2.texture;B.d.value.set(0,4/this.h);this.pass(this.blur,this.b1);
  D.t.value=this.b1.texture;D.px.value.set(4/this.w,4/this.h);D.th.value=-1;this.pass(this.down,this.b3);B.t.value=this.b3.texture;B.d.value.set(16/this.w,0);this.pass(this.blur,this.b4);B.t.value=this.b4.texture;B.d.value.set(0,16/this.h);this.pass(this.blur,this.b3);
  this.F.time.value=t;this.pass(this.fin,out)}}
