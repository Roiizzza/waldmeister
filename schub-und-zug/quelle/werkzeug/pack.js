const fs=require('fs'),R='/home/claude/waldmeister/';const Kern=require(R+'schub-und-zug/kern.js');
const mess=lv=>{const k=Kern(lv),e=k.loese(k.start(),300000);if(!e.plan)return null;const z=e.plan.filter(p=>p.t=='zug');let w=0;for(let i=1;i<z.length;i++)if(z[i].r!=z[i-1].r)w++;return{l:z.length,w,zahl:e.zahl,plan:e.plan}};
function putz(lv){let a=mess(lv);for(let c=0;c<lv.karte.length*lv.karte[0].length;c++){const W=lv.karte[0].length,y=c/W|0,x=c%W,t=lv.karte[y][x];if('#xy'.includes(t)||lv.bloecke.some(b=>b[0]==c)||lv.start.includes(c))continue;
  const k=lv.karte.slice();k[y]=k[y].slice(0,x)+'#'+k[y].slice(x+1);const n={...lv,karte:k};const kk=k.join('');if(kk.includes('D')!=kk.includes('p'))continue;const m=mess(n);if(m&&m.l==a.l&&m.w>=a.w&&m.zahl==a.zahl)lv=n}
 // Rand abschneiden
 let {karte:k}=lv,W=k[0].length,y0=0,y1=k.length,x0=0,x1=W;const leer=r=>/^#*$/.test(r);while(leer(k[y0]))y0++;while(leer(k[y1-1]))y1--;const sp=x=>k.every(r=>r[x]=='#');while(sp(x0))x0++;while(sp(x1-1))x1--;
 const u=c=>((c/W|0)-y0)*(x1-x0)+c%W-x0;return{g:lv.g,karte:k.slice(y0,y1).map(r=>r.slice(x0,x1)),bloecke:lv.bloecke.map(b=>[u(b[0]),b[1]]),start:lv.start.map(u)}}
const wunsch=[[5,7,10,13,17],[6,9,12,16,20],[7,10,14,18,22],[9,13,17,21,26]];
for(const [g,d] of [[0,'schub-und-zug'],[1,'plus-und-minus']]){const aus=[];
 for(let k=0;k<4;k++){let c=[];try{c=fs.readFileSync(`/home/claude/js/lv/${g}_${k}.txt`,'utf8').trim().split('\n').map(JSON.parse)}catch(e){}
  const t0=c.length;const da=new Set();c=c.map(x=>{const m0=mess(x.lv);if(!m0||m0.w<2)return null;const lv=putz(x.lv),t=lv.karte.join(''),id=t+lv.bloecke+lv.start;if(da.has(id))return null;da.add(id);
   if((k==1&&!t.includes(g?'~':'D'))||(k==2&&!t.includes(g?'D':'~'))||(k==3&&!t.includes('y')))return null;const m=mess(lv);return{cid:x.cid,lv,l:m.l,w:m.w,zahl:m.zahl}}).filter(x=>x&&x.zahl>=(k||x.l>7?40:12));
  const w=[];for(const locker of [0,1])for(const z of wunsch[k]){if(w.length>=5)break;let b=null,bs=1e9;for(const x of c){if(w.includes(x)||(!locker&&x.cid&&w.some(q=>q.cid==x.cid))||w.some(q=>q.lv.karte.filter((r,i)=>r==x.lv.karte[i]).length>3))continue;const s=Math.abs(x.l-z)-Math.min(2.5,Math.log10(x.zahl))*1.5-x.w/x.l*2;if(s<bs){bs=s;b=x}}if(b)w.push(b)}
  const f=w.map(x=>{return{...x.lv,par:x.l,_:x}}).sort((a,b)=>a.par*2+Math.log2(a._.zahl)-b.par*2-Math.log2(b._.zahl));
  console.log(d,'Kapitel',k+1,'aus',c.length,':',f.map(x=>`${x.par}/${x._.w}/${x._.zahl}`).join('  '));
  f.forEach(x=>{delete x._;aus.push(x)});}
 fs.writeFileSync(R+d+'/level.js','// Rätsel, erzeugt und auf kürzeste Lösung geprüft (par = wenigste Züge)\nwindow.LEVELS = [\n'+aus.map(x=>'  '+JSON.stringify(x)).join(',\n')+'\n];\n');}
