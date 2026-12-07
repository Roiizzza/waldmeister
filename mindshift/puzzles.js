(function(root){
const chapters=["Zahlenfolgen","Mathematische Logik","Visuelle Muster","Gedächtnis","Schaltkreise","Geheimcodes","Deduktion","Labyrinthe","Wahrscheinlichkeiten","Kombinationsrätsel"];
const icons=["∑","×","◇","⌁","⊞","⌗","◈","↗","⚄","✦"];
const titles=[
["Sprünge","Wechsel","Verdopplung","Quadrate","Dreiecke","Fibonacci","Potenzen","Doppelspur","Differenzen","Musterarchitekt"],
["Summenrätsel","Produkt","Rechenkette","Gleichung","Quadratkern","Bruchteil","Zahlenpaar","Restcode","Doppelfunktion","Zahlenreaktor"],
["Rotation","Spiegelachse","Füllmuster","Formwechsel","Rasterregel","Doppeldrehung","Symbolcode","Matrix","Mehrfachmuster","Matrixbruch"],
["Drei Impulse","Vier Impulse","Fünf Impulse","Sechs Impulse","Siebenerkette","Achterkette","Neunerfolge","Zehnerfolge","Elf Impulse","Echosturm"],
["Ein Schalter","Zwei Schalter","Drei Schalter","Vier Schalter","Fünf Schalter","Neues Raster","Sechs Schalter","Sieben Schalter","Acht Schalter","Reaktorkern"],
["Alphabet","Verschiebung","Rückwärts","Wortwert","Spiegelschrift","Zahlenschlüssel","Doppelcode","Positionscode","Schlüsselwort","Chiffrenmeister"],
["Vergleich","Rangfolge","Ausschluss","Sitzordnung","Kettenlogik","Ranglisten","Aussagen","Wahrheitsprobe","Zwei Hinweise","Wahrheitslabyrinth"],
["Startpfad","Zwei Kurven","Schleife","Tunnel","Umweg","Knotenpfad","Labyrinth","Verzweigung","Labyrinthnetz","Hyperpfad"],
["Münze","Würfel","Menge","Gegenereignis","Zwei Würfe","Ohne Zurücklegen","Kombination","Drei Versuche","Bedingung","Risiko-Protokoll"],
["Doppelschritt","Zahlencode","Symbolwert","Rechenstruktur","Codekette","Sortiercode","Schaltercode","Mehrregel","Schlüsselmatrix","MindShift Omega"]];
const rng=(seed)=>()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296};
const pick=(r,n)=>Math.floor(r()*n), shuffle=(a,r)=>{a=[...a];for(let i=a.length-1;i>0;i--){let j=pick(r,i+1);[a[i],a[j]]=[a[j],a[i]]}return a};
const input=(instruction,prompt,answer,hint,explanation)=>({type:"input",instruction,prompt,answer:String(answer),hint,explanation,inputMode:"numeric",maxLength:16});
const choice=(instruction,prompt,options,answer,hint,explanation,r)=>{const a=shuffle(options,r);return {type:"choice",instruction,prompt,options:a,answer:a.indexOf(answer),hint,explanation}};
function make(id,variant=0){
const c=Math.floor((id-1)/10),n=(id-1)%10+1,r=rng(id*10231+variant*7919+71),a=2+pick(r,5),b=3+pick(r,5),k=n+2;
let p;
if(c===0){
let seq=[a],rule,step;
if(n===1){rule="Addiere "+b;step=(x,i)=>x+b}
else if(n===2){rule="Abwechselnd +"+a+" und +"+b;step=(x,i)=>x+(i%2?a:b)}
else if(n===3){rule="Verdopple";step=x=>x*2}
else if(n===4){rule="Quadratzahlen mit Versatz "+a;step=(x,i)=>(i+1)**2+a;seq=[1+a]}
else if(n===5){rule="Addiere aufsteigende Zahlen";step=(x,i)=>x+i+b}
else if(n===6){seq=[a,b];rule="Addiere die zwei Vorgänger";step=(x,i)=>x+seq[i-2]}
else if(n===7){rule="Multipliziere abwechselnd mit 2 und 3";step=(x,i)=>x*(i%2?2:3)}
else if(n===8){rule="Zwei verschachtelte Folgen: +"+a+" / +"+b;seq=[a,b*5];step=(x,i)=>seq[i-2]+(i%2?b:a)}
else if(n===9){rule="Die Differenzen verdoppeln sich";step=(x,i)=>x+a*2**(i-1)}
else {rule="Abwechselnd +"+a+" und ×"+b;step=(x,i)=>i%2?x+a:x*b}
while(seq.length<7)seq.push(step(seq.at(-1),seq.length));let ans=seq.pop();
p=input("Welche Zahl setzt die Folge fort?",[seq.join(" · ")+" · ?"],ans,rule,"Die Regel ergibt "+ans+".");
}else if(c===1){
let q,ans,rule;
switch(n){case 1:q=a+" + ? = "+(a+b);ans=b;rule="Ziehe die bekannte Zahl ab.";break;case 2:q=a+" × ? = "+a*b;ans=b;rule="Teile das Produkt.";break;case 3:q="("+a+" + "+b+") × 3";ans=(a+b)*3;rule="Erst die Klammer.";break;case 4:q="3x + "+b+" = "+(3*a+b);ans=a;rule="Subtrahiere und teile durch 3.";break;case 5:q="x² + "+b+" = "+(a*a+b);ans=a;rule="Ziehe die positive Quadratwurzel.";break;case 6:q="3/4 von "+a*4;ans=a*3;rule="Teile durch 4, multipliziere mit 3.";break;case 7:q="x + y = "+(a+b)+", y = "+b+"; x?";ans=a;rule="Setze y ein.";break;case 8:q="Rest von "+(a*b+1)+" ÷ "+a;ans=1;rule="Suche das größte Vielfache.";break;case 9:q="f(x)=x²+"+b+"x; f("+a+")";ans=a*a+b*a;rule="Setze x in beide Terme ein.";break;default:q="2x + 3y = "+(2*a+3*b)+", x − y = "+(a-b)+"; x·y?";ans=a*b;rule="Setze x=y+"+(a-b)+" ein."}
p=input("Berechne die gesuchte Zahl.",[q],ans,rule,"Die Lösung ist "+ans+".");
}else if(c===2){
const symbols=["↑","→","↓","←","↗","↘","↙","↖"], mod=n<4?4:8, offset=pick(r,mod),d=1+(n%3),row=Array.from({length:Math.min(3+n,7)},(_,i)=>symbols[(offset+d*i+(n>=7?i*i:0))%mod]),ans=symbols[(offset+d*row.length+(n>=7?row.length**2:0))%mod];
p=choice("Welches Zeichen vervollständigt das Muster?",[...row,"?"],symbols.slice(0,mod),ans,n>=7?"Beachte auch den wachsenden Drehschritt.":"Jedes Zeichen wird um dasselbe Muster weitergedreht.","Das nächste Zeichen ist "+ans+".",r);
}else if(c===3){
const count=n<5?4:n<9?6:8,sequence=Array.from({length:n+2},()=>pick(r,count));
p={type:"memory",instruction:"Merke die Impulsfolge und wiederhole sie exakt.",labels:Array.from({length:count},(_,i)=>String(i+1)),sequence,hint:"Gruppiere die Signale in kleine Blöcke.",explanation:"Die Impulsfolge stimmt."};
}else if(c===4){
const size=n<6?3:n<10?4:5,answer=Array(size*size).fill(1),start=[...answer],indices=shuffle(answer.map((_,i)=>i),r).slice(0,n);
for(const i of indices){let y=Math.floor(i/size),x=i%size;for(const [dy,dx] of [[0,0],[1,0],[-1,0],[0,1],[0,-1]])if(y+dy>=0&&y+dy<size&&x+dx>=0&&x+dx<size)start[(y+dy)*size+x+dx]^=1}
p={type:"toggle",size,start,answer,solution:indices,instruction:"Schalte alle Felder ein. Ein Druck kippt das Feld und seine direkten Nachbarn.",hint:"Das Rätsel ist aus "+n+" Schaltimpulsen entstanden.",explanation:"Alle Knoten sind synchron."};
}else if(c===5){
let w=shuffle(["MIND","LOGIC","NEON","SHIFT","BRAIN","CODE","FOCUS","NEXUS","PUZZLE"],r)[0],vals=[...w].map(x=>x.charCodeAt(0)-64),ans,ins;
if(n<=3){ans=vals.reduce((s,x)=>s+x,0)+n;ins="A=1 bis Z=26. Buchstabensumme plus "+n+"."}
else if(n<=6){ans=vals.reduce((s,x)=>s+x,0)*n;ins="A=1 bis Z=26. Multipliziere die Buchstabensumme mit "+n+"."}
else {ans=vals.reduce((s,x,i)=>s+x*(i+1),0)+n;ins="A=1 bis Z=26. Multipliziere jeden Buchstabenwert mit seiner Position, addiere alle und dann "+n+"."}
p=input(ins,[w],ans,"Berechne die Werte einzeln und addiere erst am Ende.","Der Code lautet "+ans+".");
}else if(c===6){
const count=Math.min(3+Math.floor(n/2),8),names=shuffle("ABCDEFGH".split("").slice(0,count),r),ans=names[n%count],clues=names.slice(0,-1).map((x,i)=>x+" steht vor "+names[i+1]);
p=choice("Wer steht auf Platz "+(n%count+1)+"?",shuffle(clues,r),names,ans,"Verknüpfe die Paarvergleiche zu einer vollständigen Kette.","Die Reihenfolge lautet "+names.join(" → ")+".",r);
}else if(c===7){
const size=3+2*Math.ceil(n/2),grid=Array.from({length:size},()=>Array(size).fill("■")),dirs=[[0,2,"RR"],[2,0,"DD"],[0,-2,"LL"],[-2,0,"UU"]];let path="";
function carve(y,x,route){grid[y][x]="·";if(y===size-1&&x===size-1)path=route;for(const [dy,dx,d] of shuffle(dirs,r)){const ny=y+dy,nx=x+dx;if(ny>=0&&nx>=0&&ny<size&&nx<size&&grid[ny][nx]==="■"){grid[y+dy/2][x+dx/2]="·";carve(ny,nx,route+d)}}}
carve(0,0,"");grid[0][0]="S";grid[size-1][size-1]="Z";
p={type:"maze",grid,answer:path,instruction:"Finde den Weg von S nach Z. Wische über das Feld oder nutze die Pfeile; schwarze Felder sind Wände.",hint:"Folge den freien Feldern. Ein falscher Schritt zählt nicht.",explanation:"Der Zielpunkt ist erreicht."};
}else if(c===8){
let red=a+n,blue=b+n,total=red+blue,num,den,question;
if(n<=3){num=red;den=total;question="Ein Zug: Rot."}else if(n<=6){num=red*(red-1);den=total*(total-1);question="Zwei Züge ohne Zurücklegen: beide Rot."}else{num=red*red*red;den=total**3;question="Drei Züge mit Zurücklegen: alle Rot."}
p={type:"input",instruction:question+" Gib den ungekürzten Bruch ein.",prompt:[red+" rote, "+blue+" blaue Kugeln"],answer:num+"/"+den,inputMode:"text",maxLength:16,hint:"Multipliziere die Einzelwahrscheinlichkeiten.",explanation:"Die Wahrscheinlichkeit ist "+num+"/"+den+"."};
}else{
const ans=(a*k+b)*(n+1),clues=["A = "+a,"B = "+b,"K = "+k,"X = A × K + B","Code = X × "+(n+1)];
p=input("Entschlüssle den mehrstufigen Zahlencode.",clues,ans,"Berechne erst X und dann den Code.","Der Code ist "+ans+".");
}
return {...p,id,chapter:c+1,chapterTitle:chapters[c],icon:icons[c],title:titles[c][n-1],difficulty:n,boss:n===10,variant};
}
const puzzles=Array.from({length:100},(_,i)=>make(i+1));
function isCorrect(p,v){if(p.type==="toggle"||p.type==="memory")return JSON.stringify(v)===JSON.stringify(p.answer??p.sequence);return String(v).trim().toLowerCase()===String(p.answer).trim().toLowerCase()}
const api={puzzles,chapters,make,isCorrect};root.MindShiftData=api;if(typeof module!=="undefined")module.exports=api;
})(typeof globalThis!=="undefined"?globalThis:this);

