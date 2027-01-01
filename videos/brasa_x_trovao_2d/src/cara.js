/* rosto 3/4 olhando para a direita, espaço de ~1000x1300; serve para close e corpo inteiro */
import {form,ink,lock,curve,trace,lerp,clamp,INK,hash} from './tinta.js';
export const CH={brasa:{skin:'#c98455',sh:'#8f4f38',lip:'#8c3f34',ir:['#4a1606','#d9641c','#ffc45a'],brow:'#2a1014',hair:'#8a2a1c',hs:'#4a1318',hl:'#e0702c'},trovao:{skin:'#f6d4b8',sh:'#c99a94',lip:'#b96a68',ir:['#0b2350','#1f8fc0','#8ff2ff'],brow:'#18203f',hair:'#2b3a72',hs:'#161d42',hl:'#39d3e8'}};
function eye(x,cx,cy,w,C,e,far){const o=clamp(e.open,0,1.2),k=far?.66:1,W=w*k,u=62*o,l=30*Math.min(1,.25+o*.75),s=far?-1:1;
 const top=[[cx-W*.52,cy+(far?-6:8),1],[cx-W*.26,cy-u*.82],[cx+W*.14,cy-u*.92],[cx+W*.50,cy+(far?10:12),1]],bot=[[cx+W*.50,cy+12,1],[cx+W*.18,cy+l],[cx-W*.22,cy+l*.95],[cx-W*.52,cy+(far?-6:8),1]];
 if(o>.06){x.save();trace(x,curve(top).concat(curve(bot)));x.closePath();x.fillStyle='#fffaf4';x.fill();x.clip();const ix=cx+W*(.10+.16*e.lx),iy=cy-12,rx=37*(far?.78:1),ry=45;const g=x.createLinearGradient(0,iy-ry,0,iy+ry);g.addColorStop(0,C.ir[0]);g.addColorStop(.5,C.ir[1]);g.addColorStop(1,C.ir[2]);x.fillStyle=g;x.beginPath();x.ellipse(ix,iy,rx,ry,0,0,7);x.fill();x.lineWidth=6;x.strokeStyle=C.ir[0];x.stroke();x.fillStyle='#12080c';x.beginPath();x.ellipse(ix,iy+2,rx*.40,ry*.46,0,0,7);x.fill();x.strokeStyle=C.ir[2];x.globalAlpha=.6;x.lineWidth=3;for(let i=0;i<9;i++){const a=.25+i*.33;x.beginPath();x.moveTo(ix+Math.cos(a)*rx*.5,iy+Math.sin(a)*ry*.55);x.lineTo(ix+Math.cos(a)*rx*.86,iy+Math.sin(a)*ry*.86);x.stroke()}x.globalAlpha=1;
  x.fillStyle='rgba(60,30,60,.38)';trace(x,curve(top).concat([[cx+W*.5,cy-6],[cx,cy-u*.44],[cx-W*.5,cy]]));x.fill();x.fillStyle='#fff';x.beginPath();x.ellipse(ix-13,iy-19,9,12,.3,0,7);x.fill();x.beginPath();x.arc(ix+13,iy+19,4.5,0,7);x.fill();x.restore()}
 const T=curve(top);ink(x,T,far?17:21,{raw:1,a:.35,b:.45});if(!far){ink(x,[[cx-W*.34,cy-u*.66],[cx-W*.56,cy-u*.62-14],[cx-W*.72,cy-u*.35-20]],15,{a:1});ink(x,[[cx-W*.50,cy+6],[cx-W*.66,cy-8],[cx-W*.78,cy-26]],13,{a:1})}else ink(x,[[cx+W*.42,cy-4],[cx+W*.60,cy-16],[cx+W*.68,cy-30]],11,{a:1});
 ink(x,[[cx+W*.32,cy+l*.72],[cx,cy+l*1.06],[cx-W*.34,cy+l*.72]],6,{c:C.sh});ink(x,[[cx-W*.44,cy-u*.80-10],[cx,cy-u*1.12-16],[cx+W*.42,cy-u*.52-12]],6,{c:C.sh});
 const b=e.anger,by=cy-112-20*e.brow,P=far?[[cx-W*.66,by+34*b+10,1],[cx-W*.05,by-4],[cx+W*.66,by-6,1],[cx-W*.02,by+15],[cx-W*.60,by+36*b+34,1]]:[[cx+W*.60,by+40*b+2,1],[cx+W*.05,by-12],[cx-W*.66,by+6,1],[cx,by+16],[cx+W*.56,by+40*b+30,1]];form(x,P,{f:C.brow,w:0})}
/* o: {open,anger,brow,lx,mouth(0..1),grit,glow:[cor,força],blood,wind} */
export function head(x,who,o={},t=0){const C=CH[who],br=who==='brasa',e=Object.assign({open:.8,anger:.7,brow:0,lx:.3,mouth:0,grit:0,neck:1,wind:1,lw:7},o),lw=e.lw,sw=(i,a=1)=>Math.sin(t*6.5+i*1.1)*a*e.wind;
 // cabelo de trás
 if(br){for(let i=0;i<9;i++){const y=560+i*16,s=sw(i*.55,26);lock(x,[[330,560+i*6],[170-i*3,500+i*26+s*.3],[-20-i*9,545+i*40+s*.8],[-205-(i%3)*55,600+i*58+s*1.5],[-330-(i%4)*50,690+i*66+s*2.2]],78-i*2,{f:i%3===1?'#a63a1f':C.hair,s:C.hs,w:lw*.8})}}
 else for(let i=0;i<8;i++){const s=sw(i*.5,16);lock(x,[[330+i*12,600],[215+i*20,800],[195+i*26-s*.4,1010+(i%3)*16],[150+i*34-s*1.3,1150+(i%2)*44]],104,{f:C.hair,s:C.hs,w:lw*.8,inside:null})}
 if(e.neck){form(x,[[372,1010,1],[388,1180],[352,1330,1],[640,1330,1],[596,1240],[606,1150,1]],{f:C.skin,s:C.sh,d:[70,-30],w:lw});ink(x,[[430,1190],[470,1270],[505,1330]],lw*.8,{c:C.sh})}
 // rosto
 form(x,[[318,600,1],[300,760],[318,930],[352,1052],[470,1168],[578,1232],[640,1222],[706,1130],[762,1010],[786,925],[768,856],[788,778],[770,640],[700,520],[540,470],[400,500]],{f:C.skin,s:C.sh,d:[-4,6],w:lw,inside(x){
  x.fillStyle=C.sh;trace(x,curve([[290,500,1],[420,560],[366,700],[372,860],[430,1010],[560,1140],[600,1260,1],[250,1260,1]],true));x.fill(); // lado na sombra
  trace(x,curve([[652,870,1],[690,930],[724,985,1],[676,1008],[650,960]],true));x.fill();trace(x,curve([[596,1136],[650,1142],[684,1128],[650,1164]],true));x.fill();
  if(!br){trace(x,curve([[330,560,1],[520,700],[640,730],[790,690,1],[790,450,1],[330,450,1]],true));x.globalAlpha=.55;x.fill();x.globalAlpha=1}
  x.fillStyle=br?'rgba(190,60,40,.28)':'rgba(230,90,90,.28)';x.beginPath();x.ellipse(498,975,62,26,-.1,0,7);x.fill();x.beginPath();x.ellipse(742,962,30,20,0,0,7);x.fill();
  if(br){x.fillStyle='#3a1a1c';trace(x,curve([[290,440,1],[560,430,1],[500,560],[420,640],[396,760],[352,800,1],[290,820,1]],true));x.fill();x.strokeStyle='rgba(150,80,60,.5)';x.lineWidth=4;for(let i=0;i<46;i++){const a=hash(i),b=hash(i+50),px=305+a*130,py=520+b*260;x.beginPath();x.moveTo(px,py);x.lineTo(px-14,py+12);x.stroke()}}
  if(e.glow){const[g0,k]=e.glow,g=x.createLinearGradient(0,1260,0,800);g.addColorStop(0,g0);g.addColorStop(1,'rgba(0,0,0,0)');x.globalCompositeOperation='overlay';x.globalAlpha=k;x.fillStyle=g;x.fillRect(200,400,700,900);x.globalAlpha=1;x.globalCompositeOperation='source-over'}}});
 // orelha
 form(x,[[330,800,1],[290,776],[262,830],[284,920],[326,944,1]],{f:C.skin,s:C.sh,d:[12,10],w:lw*.9});ink(x,[[314,820],[286,838],[300,896]],lw*.7,{c:C.sh});
 eye(x,498,868,178,C,e,false);eye(x,706,862,170,C,e,true);
 // nariz e boca
 ink(x,[[676,830],[684,900],[728,984],[716,1002]],lw*.95,{a:.1,b:.5,c:'#5a2a2a'});ink(x,[[676,1006],[694,1000],[708,1008]],lw,{c:'#5a2a2a'});
 if(e.mouth>.05||e.grit){const h=e.grit?36:70*e.mouth;form(x,[[572,1082,1],[640,1068],[706,1074,1],[694,1082+h*.7],[640,1084+h],[590,1082+h*.7]],{f:'#4a0f1a',w:lw*.9,inside(x){x.fillStyle='#fff8f0';if(e.grit){x.fillRect(560,1060,160,70);x.strokeStyle='#8a5a58';x.lineWidth=4;x.beginPath();x.moveTo(570,1082+h*.45);x.lineTo(710,1080+h*.4);for(let i=0;i<8;i++){x.moveTo(588+i*17,1066);x.lineTo(588+i*17,1128)}x.stroke()}else{x.fillRect(560,1060,160,18+h*.12);x.fillStyle='#c8505a';x.beginPath();x.ellipse(640,1090+h,46,h*.4,0,0,7);x.fill()}}})}
 else{ink(x,[[578,1092],[626,1082],[656,1086],[700,1078]],lw*1.05,{c:'#4a1a22',a:.2});ink(x,[[618,1116],[650,1120],[676,1112]],lw*.8,{c:C.lip})}
 if(e.anger>.6){ink(x,[[606,790],[612,820],[606,842]],lw*.7,{c:C.sh});ink(x,[[632,792],[632,818],[640,838]],lw*.7,{c:C.sh})}
 if(!br){x.fillStyle='#39d3e8';x.beginPath();[[452,950],[484,950],[468,982],[492,982],[446,1034],[460,996],[440,996]].forEach((p,i)=>i?x.lineTo(...p):x.moveTo(...p));x.fill()}
 // cabelo da frente
 if(br){const L=[[[620,520],[560,400],[400,360],[250,440],[170,560]],[[560,500],[470,410],[340,400],[240,470],[180,590]],[[690,540],[640,400],[480,310],[300,360],[190,500]]];L.reverse().forEach((p,i)=>lock(x,p,i?150:130,{f:C.hair,s:C.hs,w:lw,inside(x){ink(x,p.map(q=>[q[0]-6,q[1]-34]),16,{c:C.hl})}}));
  [[[690,548],[742,560],[790,640],[806,720]],[[640,530],[690,580],[716,670],[704,742]],[[584,520],[610,590],[606,660],[574,716]]].forEach((p,i)=>lock(x,p.map((q,k)=>[q[0]-sw(i,4)*k,q[1]]),66-i*6,{f:i===1?C.hl:'#b8431f',s:C.hs,w:lw*.9}));
  form(x,[[222,500],[262,470],[286,560],[262,630],[216,610]],{f:'#d9b26a',s:'#8a6236',w:lw*.9})}
 else{const F=[[[420,470],[330,560],[262,740],[252,930],[286,1070]],[[470,450],[380,560],[330,720],[330,900],[372,1010]],[[700,480],[792,570],[830,720],[826,880],[796,960]],[[540,440],[470,540],[424,660],[420,770]],[[600,440],[560,540],[510,650],[488,780]],[[650,445],[640,560],[610,680],[580,800]],[[690,460],[716,570],[712,690],[676,790]],[[720,480],[778,580],[786,690],[758,780]]];
  form(x,[[300,640,1],[290,500],[380,380],[560,350],[720,410],[800,540],[812,660,1],[700,560],[560,545],[420,570]],{f:C.hair,s:C.hs,d:[20,24],w:lw});F.forEach((p,i)=>lock(x,p.map((q,k)=>[q[0]-sw(i,3)*k,q[1]]),i<3?104:92,{f:C.hair,s:C.hs,w:lw*.85,inside(x){const q=p[p.length-1];x.fillStyle=C.hl;x.beginPath();x.moveTo(q[0]-90,q[1]-96);x.lineTo(q[0]-30,q[1]-60);x.lineTo(q[0]+10,q[1]-104);x.lineTo(q[0]+90,q[1]-70);x.lineTo(q[0]+90,q[1]+90);x.lineTo(q[0]-90,q[1]+90);x.fill()}}));
  const z=[];for(let i=0;i<=14;i++)z.push([372+i*27,478-Math.sin(i/14*3.1)*40+(i%2?20:-14)]);ink(x,z.map(p=>[...p,1]),16,{c:'#8fa8ea'})}
 if(e.blood){x.fillStyle='#a30d18';for(const[a,b,l]of[[440,700,170],[742,1000,110],[696,1100,120]]){trace(x,curve([[a-8,b,1],[a-7,b+l*.6],[a-12,b+l],[a,b+l+16],[a+12,b+l],[a+6,b+l*.6],[a+8,b,1]],true));x.fill()}}}
