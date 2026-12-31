// Spielt alle Rätsel beider Spiele über die echte Sitzungslogik durch, auch online (Gastgeber + Gast)
const fs=require('fs'),vm=require('vm'),R='/home/claude/waldmeister/';const Kern=require(R+'schub-und-zug/kern.js');
function sitzung(d,netz){const w={document:{},console,Date,Number,JSON,Math,Array,Object,String,Set,Map,Int16Array};w.window=w;w.self=w;
 w.FZ={send:s=>netz&&netz.aus&&netz.aus.push(s),hol(){if(!netz||!netz.ein.length)return'';const s='['+netz.ein.splice(0).join(',')+']';return s},schluss(){}};
 w.Worker=function(){this.postMessage=m=>{const r=Kern(m.lv).loese(m.s,m.max);this.onmessage({data:{id:m.id,plan:r.plan,voll:r.voll}})}};
 vm.createContext(w);for(const f of ['spielname.js','level.js','kern.js','spiel.js'])vm.runInContext(fs.readFileSync(R+(f=='spiel.js'||f=='kern.js'?'schub-und-zug':d)+'/'+f,'utf8'),w);return w.SP}
const k_=(S,n)=>{const k=Kern(JSON.parse(S.level(n)));return k.loese(JSON.parse(S.pruef()).S,4e5).plan?.slice(0,3)};let fehler=0;const ok=(b,t)=>{if(!b){fehler++;console.log('FEHLER',t)}};
for(const d of ['schub-und-zug','plus-und-minus']){
 const S=sitzung(d);S.modus('solo',0);const N=S.anzahl();
 for(let n=0;n<N;n++){const lv=JSON.parse(S.level(n)),k=Kern(lv);S.befehl(JSON.stringify({t:'level',n}));const plan=k.loese(k.start(),400000).plan;
  for(const z of plan)S.befehl(JSON.stringify(z.t=='geh'?z:{...z}));const e=JSON.parse(S.hol()),p=JSON.parse(S.pruef());
  ok(p.fertig&&p.zuege==lv.par&&e.some(x=>x.t=='sieg'),`${d} ${n+1} ${p.zuege}/${lv.par}`);
  for(let i=0;i<lv.par;i++)S.befehl('{"t":"undo"}');const q=JSON.parse(S.pruef());ok(q.zuege==0&&JSON.stringify(q.S.b)==JSON.stringify(k.start().b),'undo '+n);S.hol()}
 // KI-Zug abwechselnd löst alles
 let kg=0;for(let n=0;n<Math.min(N,8);n++){S.befehl(JSON.stringify({t:'level',n}));for(let i=0;i<120&&!JSON.parse(S.pruef()).fertig;i++)S.kiZug(i&1);if(JSON.parse(S.pruef()).fertig)kg++;else console.log('KI hängt',n+1,S.pruef(),JSON.stringify(k_(S,n)))}S.hol();
 // Online: Rolle 0 Gastgeber, Rolle 1 Gast, zufällig spielen und Zustände vergleichen
 const a=[],b=[];const H=sitzung(d,{aus:b,ein:a}),G=sitzung(d,{aus:a,ein:b});H.modus('host',0);G.modus('gast',1);let siege=0;
 for(let n=0;n<N;n++){H.befehl(JSON.stringify({t:'level',n}));H.hol();G.hol();const lv=JSON.parse(H.level(n)),k=Kern(lv);
  for(let i=0;i<30;i++){const X=Math.random()<.5?[H,0]:[G,1],bl=Math.floor(Math.random()*lv.bloecke.length),m=JSON.parse(X[0].moeglich(X[1],bl));if(m.length)X[0].befehl(JSON.stringify({...m[Math.floor(Math.random()*m.length)],t:'zug'}));else X[0].befehl(JSON.stringify({t:'geh',r:X[1],c:Math.floor(Math.random()*k.N)}));if(Math.random()<.1)G.befehl('{"t":"undo"}');if(Math.random()<.05)b.splice(0,1);G.hol();H.hol();G.hol();}
  H.befehl('{"t":"neu"}');H.hol();G.hol();for(const z of k.loese(k.start(),400000).plan){(z.r?G:H).befehl(JSON.stringify(z));H.hol();G.hol()}
  const x=JSON.parse(H.pruef()),y=JSON.parse(G.pruef());if(x.fertig&&y.fertig)siege++;ok(JSON.stringify(x.S)==JSON.stringify(y.S)&&x.ver==y.ver&&y.ich==1,'online '+n)}
 console.log(d,N,'Rätsel, KI löst',kg,'/',Math.min(N,8),', online gelöst',siege)}
console.log('Fehler',fehler);
