// node gen.js g kapitel saat sekunden  -> gute Level als JSON-Zeilen
const Kern=require('/home/claude/waldmeister/schub-und-zug/kern.js');
let [g,kap,saat,sek]=process.argv.slice(2).map(Number);
let x=saat*7919+13;const R=()=>{x=(Math.imul(x,1664525)+1013904223)>>>0;let t=x^x>>>15;t=Math.imul(t,2246822519)>>>0;return((t^t>>>13)>>>0)/4294967296};
const I=n=>Math.floor(R()*n),P=a=>a[I(a.length)];
const extra=[['g','a','b'],g?['~','~','a','b','g']:['g','a','b','D','p'],g?['D','p','a','b','g']:['~','~','a','b','g'],['~','D','p','a','b','g']][kap];
const W0=[5,6,6,6][kap],H0=[6,7,7,7][kap];
function zufall(){const W=W0+I(2),H=H0+I(2);let k=[];for(let i=0;i<W*H;i++)k.push(R()<.27?'#':R()<.2?P(extra):'.');
 const nb=2+I(kap==3?3:2),nt=Math.max(1,nb-I(2));const L={W,H,k,b:[],s:[0,0]};
 const f2=kap==3;const frei=()=>{for(;;){const c=I(W*H);if('.ab'.includes(k[c])&&!L.b.some(b=>b[0]==c))return c}};
 for(let i=0;i<nb;i++)L.b.push([frei(),f2?i%2:0]);for(let i=0;i<nt;i++){let c;do c=I(W*H);while(!'.#'.includes(k[c]));k[c]=f2&&i%2?'y':'x'}
 L.s=[frei(),frei()];return L}
const bau=L=>{const z=[];for(let y=0;y<L.H;y++)z.push(L.k.slice(y*L.W,y*L.W+L.W).join(''));return{g,karte:z,bloecke:L.b.map(b=>b.slice()),start:L.s.slice()}};
function gueltig(L){if(new Set(L.b.map(b=>b[0])).size<L.b.length)return 0;for(const b of L.b)if('#~D'.includes(L.k[b[0]]))return 0;
 for(let r=0;r<2;r++){const c=L.k[L.s[r]];if('#~Dg'.includes(c)||c==(r?'a':'b')||L.b.some(b=>b[0]==L.s[r]))return 0}
 const n=[0,0],t=[0,0];L.b.forEach(b=>n[b[1]]++);let D=0,p=0;for(const c of L.k){if(c=='x')t[0]++;if(c=='y')t[1]++;if(c=='D')D++;if(c=='p')p++}
 if(!(t[0]+t[1])||t[0]>n[0]||t[1]>n[1]||p>2||(D>0)!=(p>0)||D>3)return 0;if(kap==3&&!t[1])return 0;return 1}
function wert(L){if(!gueltig(L))return null;const lv=bau(L),K=Kern(lv);const e=K.loese(K.start(),kap==3?9000:7000);if(!e.plan)return null;
 const z=e.plan.filter(p=>p.t=='zug');let w=0;for(let i=1;i<z.length;i++)if(z[i].r!=z[i-1].r)w++;const wer=[0,0];z.forEach(q=>wer[q.r]++);
 const stop=e.plan.filter(p=>p.t=='geh').length;const bl=new Set(z.map(q=>q.b)).size;
 let k2=1;const benutzt=lv.karte.join('');
 if(kap==1&&!benutzt.includes(g?'~':'D'))k2=.5;if(kap==2&&!benutzt.includes(g?'D':'~'))k2=.5;
 return{l:z.length,w,wer,stop,bl,zahl:e.zahl,p:(z.length+1.6*w+Math.min(...wer)*.8+bl*1.2+Math.min(stop,8)*.5+Math.log2(e.zahl)*.5)*k2,lv,L}}
const kopie=L=>({W:L.W,H:L.H,k:L.k.slice(),b:L.b.map(b=>b.slice()),s:L.s.slice()});
function mut(L){const M=kopie(L);for(let n=1+I(3);n--;){const q=R(),c=I(M.k.length);
 if(q<.5){if(!'xy'.includes(M.k[c]))M.k[c]=R()<.4?'#':R()<.55?'.':P(extra)}
 else if(q<.65)P(M.b)[0]=c;else if(q<.77)M.s[I(2)]=c;
 else if(q<.92){const t=M.k.map((v,i)=>i).filter(i=>'xy'.includes(M.k[i]));const a=P(t);if(!'xy'.includes(M.k[c])){M.k[c]=M.k[a];M.k[a]='.'}}
 else if(q<.96&&M.b.length<5)M.b.push([c,kap==3?I(2):0]);else if(M.b.length>2)M.b.splice(I(M.b.length),1)}
 return M}
function putz(e){ // Überflüssiges zumauern, Lösung bleibt gleich lang
 let L=e.L,b=e;for(let rund=0;rund<2;rund++)for(let c=0;c<L.k.length;c++){for(const n of['#','.']){if(L.k[c]==n||'xy'.includes(L.k[c])||(n=='.'&&L.k[c]=='#'))continue;const M=kopie(L);M.k[c]=n;const f=wert(M);if(f&&f.l==b.l&&f.w>=b.w&&(n=='.'||f.zahl>=b.zahl*.35)){L=M;b=f;break}}}
 for(let i=L.b.length-1;i>=0&&L.b.length>1;i--){const M=kopie(L);M.b.splice(i,1);const f=wert(M);if(f&&f.l==b.l&&f.w>=b.w){L=M;b=f}}
 return b}
let cid='',czahl=0;const t0=Date.now();
while(Date.now()-t0<sek*1000){let b=null;for(let i=0;i<400&&!b;i++)b=wert(zufall());if(!b)continue;let still=0,T=1.5;let best=b;cid=saat+'_'+(++czahl);let nextL=5;
 while(still<330&&Date.now()-t0<sek*1000){const f=wert(mut(b.L));T*=.997;if(f&&(f.p>=b.p||R()<Math.exp((f.p-b.p)/T))){b=f}if(b.p>best.p+.01){best=b;still=0}else still++;if(b.l>=nextL&&b.w>=b.l*.4){nextL=b.l+3;aus(putz(b))}
  }
 aus(putz(best))}
function aus(q){if(Math.min(...q.wer)<1||q.w<2)return;console.log(JSON.stringify({cid,g,kap,l:q.l,w:q.w,wer:q.wer,stop:q.stop,bl:q.bl,zahl:q.zahl,p:+q.p.toFixed(1),lv:q.lv}))}
