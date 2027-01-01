import {V3} from './engine.js';import {seq,run,POSE} from './lutadoras.js';import {B,T,shots,go,look,A,bolt} from './stage.js';
const b=seq({x:.55,z:0},[[0,{}],[1,{}]]),t=seq({x:-.55,two:1,gx:-.16,gy:.98,gz:.22,az:20,el:30,off:.42},[[0,{}],[1,{}]]);
const V=[[[0,1.1,4],[0,.9,0],32],[[.55,1.5,1.1],[.55,1.5,0],30],[[-.55,1.5,1.1],[-.55,1.5,0],30],[[3,1.2,-3],[0,.9,0],32],[[3,1.1,1.5],[0,.95,0],32],[[0,.5,3.4],[0,1,0],34]];
V.forEach((v,i)=>shots.push({t0:i,t1:i+1,pose:x=>i===5?{b:{...run(x*2),x:.5},t:{...run(x*2+.2),x:-.5}}:{b:b(x-i),t:t(x-i)},draw(x){look(v[0],v[1],v[2]);B.face.draw({});T.face.draw({})}}));go();
