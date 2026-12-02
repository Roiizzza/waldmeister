import {colors,jobs,addRim} from './puzzle.js';
export const W=440,H=548;
const ink='#15282e', cream='#fff0cc', steel='#587780';
const ease=t=>1-(1-t)**3, clamp=t=>Math.max(0,Math.min(1,t));
function rect(g,x,y,w,h,fill){g.fillStyle=fill;g.fillRect(x,y,w,h)}
function poly(g,p,fill,edge,width=2){g.beginPath();for(let i=0;i<p.length;i+=2){if(i)g.lineTo(p[i],p[i+1]);else g.moveTo(p[i],p[i+1])}g.closePath();g.fillStyle=fill;g.fill();if(edge){g.lineWidth=width;g.strokeStyle=edge;g.stroke()}}
function line(g,x,y,X,Y,c,w=2){g.strokeStyle=c;g.lineWidth=w;g.beginPath();g.moveTo(x,y);g.lineTo(X,Y);g.stroke()}
function circ(g,x,y,r,c){g.fillStyle=c;g.beginPath();g.arc(x,y,r,0,Math.PI*2);g.fill()}
function label(g,s,x,y,n,c,align='left'){g.textAlign=align;g.fillStyle=c;g.font='800 '+n+'px system-ui,sans-serif';g.fillText(s,x,y)}
function stripes(g,x,y,w,h){g.save();g.beginPath();g.rect(x,y,w,h);g.clip();rect(g,x,y,w,h,'#eeb644');for(let i=-16;i<w;i+=20)poly(g,[x+i,y+h,x+i+8,y,x+i+17,y,x+i+9,y+h],ink);g.restore()}
function yard(g){
 const sky=g.createLinearGradient(0,0,0,H);sky.addColorStop(0,'#487d89');sky.addColorStop(.38,'#f1bc8e');sky.addColorStop(1,'#a66641');rect(g,0,0,W,H,sky);
 circ(g,353,91,36,'#ffe2a6');circ(g,353,91,28,'#ffecbc');
 for(let i=0;i<8;i++){const x=i*68-18,h=110+(i*19)%53;rect(g,x,h,66,100,'#84908a');poly(g,[x,h,x+24,h-12,x+24,h,x+51,h-12,x+51,h],'#788983')}
 for(let a=0;a<3;a++){let x=34+a*140,y=64+a%2*34;line(g,x,y,x,197,'#637d7d',5);line(g,x-26,y+23,x+85,y-10,'#637d7d',4);line(g,x,y-8,x+81,y-10,'#637d7d');line(g,x,y-8,x-25,y+23,'#637d7d');line(g,x+69,y-7,x+69,y+20,'#637d7d',1)}
 for(let i=0;i<33;i++){let x=i*16-15,y=193-(i*17%29),w=16+i*13%31;poly(g,[x,y+17,x+5,y,x+w,y-4,x+w+12,y+17],'#536970');line(g,x+6,y+2,x+w,y-2,'#9b9b88')}
 rect(g,0,205,W,215,'#637775');for(let i=0;i<19;i++){line(g,i*26,189,i*26,239,'#364c50',2);line(g,i*26,199,i*26+25,227,'#92a09a',1);line(g,i*26,227,i*26+25,199,'#92a09a',1)}
 for(let i=0;i<8;i++){let x=i*76-32,y=269+(i*11%38);poly(g,[x,y+46,x+14,y+10,x+62,y,x+77,y+4,x+69,y+45],'#374f52','#536967');for(let n=0;n<4;n++)line(g,x+15+n*13,y+15,x+12+n*13,y+37,'#667976',2)}
 rect(g,0,380,W,52,'#304448');for(let n=0;n<50;n++)line(g,(n*117)%440,383+(n*37)%47,(n*117)%440+8,383+(n*37)%47,'#465858');
 const shade=g.createLinearGradient(0,105,0,377);shade.addColorStop(0,'#172a3100');shade.addColorStop(1,'#10252b99');rect(g,0,105,W,272,shade);
 for(const x of [6,426]){rect(g,x,17,8,388,'#3b5054');line(g,x,20,x,404,'#9caaa0');for(let y=70;y<400;y+=48)circ(g,x+4,y,2,ink)}
 rect(g,0,13,W,16,'#273b41');stripes(g,0,14,W,4);line(g,0,28,W,28,'#c7c1a2',2);
}
export function vehicle(g,id,x,y,scale=1){
 g.save();g.translate(x,y);g.scale(scale,scale);g.lineJoin='round';g.lineCap='round';
 const tire=(x,y,r)=>{circ(g,x,y,r,ink);circ(g,x,y,r*.53,'#adbdac');circ(g,x,y,r*.25,'#435a5d')};
 if(id===0){tire(-33,0,13);tire(35,0,13);poly(g,[-48,-8,-43,-20,-26,-25,-11,-20,-13,-6,9,-6,23,-23,18,-41,25,-43,37,-12,28,-7,14,0,-13,0,-23,-11],'#ee6049',ink,3);line(g,-32,-26,-13,-26,ink,6);line(g,21,-40,14,-48,ink,4);line(g,14,-48,4,-48,ink,4);circ(g,24,-40,5,'#ffde8c');line(g,-41,-17,-30,-20,'#ffbd91',3)}
 else if(id===1){tire(-39,0,14);tire(39,0,14);for(const [a,b,c,d] of [[-39,0,-19,-25],[-19,-25,-5,0],[-5,0,-39,0],[-5,0,27,-26],[27,-26,39,0],[-19,-25,18,-25]])line(g,a,b,c,d,'#62dfc6',4);rect(g,0,-42,27,17,'#e2ab62');line(g,-25,-28,-14,-28,ink,5);line(g,23,-32,34,-32,ink,4)}
 else {const col=['','','#f0b444','#54c8bc','#e78354'][id];tire(-32,0,13);tire(29,0,13);poly(g,[-49,-10,-49,-26,-18,-29,-10,-47,13,-47,25,-27,43,-23,48,-10,36,-10,29,-16,20,-11,-20,-11,-31,-17,-40,-10],col,ink,3);poly(g,[-13,-28,-7,-43,9,-43,16,-28],'#385c64',ink,2);rect(g,-44,-24,18,4,cream);if(id===2){line(g,41,-56,41,-1,ink,5);line(g,42,-3,58,-3,ink,4)}if(id===4){line(g,-44,-28,-23,-59,col,6);line(g,-23,-59,-58,-36,ink,3);line(g,-58,-36,-58,-27,ink,2)}}
 g.restore();
}
export function rim(g,x,y,r,k,angle=0){
 g.save();g.translate(x,y);g.rotate(angle);circ(g,0,1,r+1.5,ink);circ(g,0,0,r,colors[k]);circ(g,0,0,r*.72,'#34484c');const n=[3,4,5,6][k];
 for(let i=0;i<n;i++){g.rotate(Math.PI*2/n);poly(g,[-1.8,-1,1.8,-1,2.4,-r*.68,-2.4,-r*.68],colors[k])}circ(g,0,0,2.3,cream);g.restore()
}
export function position(index,c,r){
 const stacks=jobs[index].stacks, step=394/stacks.length;
 return {x:23+step*(c+.5),y:344-48*(stacks[c].length-1-r),w:step-8};
}
function beam(g,p,active,id,tint){
 const {x,y,w}=p,left=x-w/2;rect(g,left,y,w,11,'#1c3238');rect(g,left+3,y+1,w-6,5,active?'#e7b257':'#788789');rect(g,left+6,y+7,w-12,2,'#475354');
 for(const end of [-1,1])circ(g,x+end*(w/2-9),y+5,1.6,ink);
 if(active){g.strokeStyle=tint?'#fff5b0':'#b7d6ce';g.lineWidth=tint?2.3:1.2;g.beginPath();g.roundRect(left-1,y-29,w+2,43,5);g.stroke()}
}
function cargo(g,s,x,y,bright){g.save();g.globalAlpha=bright?1:.71;for(let i=0;i<s.length;i++)rim(g,x+(i-(s.length-1)/2)*23,y-13,10,Number(s[i]));g.restore()}
function crane(g,x,y){
 for(const dx of [-5,5])line(g,x+dx,35,x+dx,y-9,'#24373b',2.4);
 rect(g,x-24,20,48,18,ink);rect(g,x-21,20,42,12,'#e9aa4f');stripes(g,x-18,23,36,5);for(const d of [-17,17])circ(g,x+d,37,4,'#748b8b');
 poly(g,[x-9,y-12,x+9,y-12,x+19,y-2,x+18,y+5,x-18,y+5,x-19,y-2],'#e9a845',ink,2.5);
 rect(g,x-16,y+2,32,5,'#627c80');circ(g,x,y-5,3,cream)
}
function bin(g,bin,cap){
 rect(g,0,425,W,123,'#132b31');rect(g,0,425,W,4,'#879c93');stripes(g,0,431,W,5);
 label(g,'SORTIERWANNE',24,462,14,'#adc7c1');label(g,bin.length+' / '+cap,W-24,462,18,bin.length>=cap-1?'#ffc568':cream,'right');
 const count=Math.max(cap,bin.length),width=Math.min(56,354/count),start=(W-count*width)/2;
 for(let i=0;i<count;i++){const x=start+width*(i+.5);rect(g,x-width*.43,476,width*.86,43,'#233c42');line(g,x-width*.43,520,x+width*.43,520,'#637c7c',2);if(i<bin.length)rim(g,x,496,16,bin[i])}
}
export const animationTime=960;
export function draw(g,state,anim,now=0){
 g.save();yard(g);const job=jobs[state.index], running=anim&&now-anim.start<animationTime;
 const t=running?clamp((now-anim.start)/animationTime):1;
 const before=running?anim.before:state;
 const progress=state.rows.reduce((a,b)=>a+b,0)/job.stacks.flat().length;
 vehicle(g,state.index,220,402,1.05+progress*.21);
 // Steel offcuts slide away with the upper load and reveal the find.
 for(let c=0;c<job.stacks.length;c++){
  const column=job.stacks[c],fraction=1-state.rows[c]/column.length;if(!fraction)continue;
  const x=position(state.index,c,0).x,dx=(x-220)*.44,w=97/job.stacks.length+18;
  g.save();g.globalAlpha=.96;g.translate(220+dx,402);g.scale(1,fraction);
  poly(g,[-w,-3,-w+4,-34,-w/2,-38,0,-29,w-4,-35,w,0],'#52615c',ink,2);
  line(g,-w+7,-30,w-8,-20,'#899083',2);line(g,-w+3,-8,w-5,-3,'#9b7958',2);g.restore();
 }
 for(let c=0;c<job.stacks.length;c++){
  const column=job.stacks[c];for(let r=column.length-1;r>=state.rows[c];r--){const p=position(state.index,c,r),top=r===state.rows[c];cargo(g,column[r],p.x,p.y,top);beam(g,p,top,c,state.index===0&&state.moves===0&&c===0)}
 }
 let x=running?anim.from:state.lastX??position(state.index,0,0).x,y=65;
 let displayBin=[...before.bin];
 if(running){const p=position(state.index,anim.column,before.rows[anim.column]),s=job.stacks[anim.column][before.rows[anim.column]];
 x=anim.from+(p.x-anim.from)*ease(clamp(t/.21));y=65+(p.y-76)*ease(clamp((t-.18)/.21))-(p.y-99)*ease(clamp((t-.4)/.39));
 if(t<.78){const h=t<.4?p.y:y+11;beam(g,{...p,y:h},false);if(t<.4)cargo(g,s,p.x,p.y,true)}
 if(t>=.4){for(let i=0;i<s.length;i++){
 const a=clamp((t-.4-i*.035)/.45),start=p.x+(i-(s.length-1)/2)*23,tx=154+44*(displayBin.length%4);
 if(a<1)rim(g,start+(tx-start)*a+(p.x<220?1:-1)*Math.sin(a*Math.PI)*24,p.y-13+(493-p.y+13)*a*a-Math.sin(a*Math.PI)*10,10+4*a,Number(s[i]),a*5);
 else addRim(displayBin,Number(s[i]))
 }}
 }
 crane(g,x,y);bin(g,displayBin,job.capacity+(state.extra?2:0));
 if(running&&state.clears>before.clears&&t>.84){label(g,'TRIO!',W/2,450-12*(t-.84),22,'#fff09a','center')}
 g.restore();
}
