// Figuren für Waldwächter: weiche Körper aus Abstandsfeldern (Surface Nets), Gelenke und Bewegungen.
// Alle schauen nach +Z, Füße bei y = 0. Maße in Metern.
let T;
const geoCache = new Map(), matCache = new Map();

// ---------- Rauschen ----------
const hash = (x,y,z) => { const s = Math.sin(x*127.1 + y*311.7 + z*74.7) * 43758.5453; return s - Math.floor(s) };
function noise(x,y,z){
  const X=Math.floor(x), Y=Math.floor(y), Z=Math.floor(z); x-=X; y-=Y; z-=Z;
  const u=x*x*(3-2*x), v=y*y*(3-2*y), w=z*z*(3-2*z), L=(a,b,t)=>a+(b-a)*t;
  return L(L(L(hash(X,Y,Z),hash(X+1,Y,Z),u), L(hash(X,Y+1,Z),hash(X+1,Y+1,Z),u), v),
           L(L(hash(X,Y,Z+1),hash(X+1,Y,Z+1),u), L(hash(X,Y+1,Z+1),hash(X+1,Y+1,Z+1),u), v), w);
}

// ---------- Formen ----------
// Kapsel mit zwei Radien: C(von, bis, r1, r2, farbe)
const C = (a,b,r1,r2=r1,col) => ({t:0,a,b,r1,r2,col});
// Ellipsoid: E(mitte, radien, farbe)
const E = (c,r,col) => ({t:1,c,r,col});
const cut = p => (p.neg = true, p);

function dist(p, x,y,z){
  if(p.t===0){
    const ax=p.a[0], ay=p.a[1], az=p.a[2], bx=p.b[0]-ax, by=p.b[1]-ay, bz=p.b[2]-az;
    let t=((x-ax)*bx+(y-ay)*by+(z-az)*bz)/(bx*bx+by*by+bz*bz||1); t=t<0?0:t>1?1:t;
    const dx=x-ax-bx*t, dy=y-ay-by*t, dz=z-az-bz*t;
    return Math.sqrt(dx*dx+dy*dy+dz*dz)-(p.r1+(p.r2-p.r1)*t);
  }
  const qx=(x-p.c[0])/p.r[0], qy=(y-p.c[1])/p.r[1], qz=(z-p.c[2])/p.r[2];
  return (Math.sqrt(qx*qx+qy*qy+qz*qz)-1)*Math.min(p.r[0],p.r[1],p.r[2]);
}
const smin = (a,b,k) => { const h=Math.max(k-Math.abs(a-b),0)/k; return Math.min(a,b)-h*h*k*.25 };

// ---------- Netz erzeugen ----------
function mesh(prims, o){
  const cell=o.cell||.02, k=o.k??.05, amp=o.amp||0, freq=o.freq||18, stretch=o.stretch||1;
  const lo=[1e9,1e9,1e9], hi=[-1e9,-1e9,-1e9];
  for(const p of prims){ if(p.neg) continue;
    for(let i=0;i<3;i++){
      const a = p.t===0 ? Math.min(p.a[i]-p.r1, p.b[i]-p.r2) : p.c[i]-p.r[i];
      const b = p.t===0 ? Math.max(p.a[i]+p.r1, p.b[i]+p.r2) : p.c[i]+p.r[i];
      lo[i]=Math.min(lo[i],a); hi[i]=Math.max(hi[i],b);
    } }
  const pad=cell*2+amp; for(let i=0;i<3;i++){ lo[i]-=pad; hi[i]+=pad }
  const n=[0,1,2].map(i=>Math.ceil((hi[i]-lo[i])/cell)+1), [nx,ny,nz]=n;
  const field=(x,y,z)=>{
    let d=1e9; for(const p of prims){ if(!p.neg) d=smin(d, dist(p,x,y,z), k) }
    for(const p of prims){ if(p.neg) d=Math.max(d, -dist(p,x,y,z)) }
    if(amp && d<amp*2 && d>-amp*2) d+=(noise(x*freq,y*freq,z*freq/stretch)-.5)*2*amp;
    return d;
  };
  const v=new Float32Array(nx*ny*nz), id=(i,j,l)=>i+nx*(j+ny*l);
  for(let l=0;l<nz;l++) for(let j=0;j<ny;j++) for(let i=0;i<nx;i++) v[id(i,j,l)]=field(lo[0]+i*cell, lo[1]+j*cell, lo[2]+l*cell);
  const vi=new Int32Array(nx*ny*nz).fill(-1), pos=[], nor=[], col=[], idx=[];
  const corners=[[0,0,0],[1,0,0],[0,1,0],[1,1,0],[0,0,1],[1,0,1],[0,1,1],[1,1,1]];
  const edges=[[0,1],[2,3],[4,5],[6,7],[0,2],[1,3],[4,6],[5,7],[0,4],[1,5],[2,6],[3,7]];
  const c=new T.Color(), e=cell*.6;
  for(let l=0;l<nz-1;l++) for(let j=0;j<ny-1;j++) for(let i=0;i<nx-1;i++){
    const s=corners.map(q=>v[id(i+q[0],j+q[1],l+q[2])]);
    let neg=0; for(const q of s) if(q<0) neg++; if(!neg||neg===8) continue;
    let px=0,py=0,pz=0,m=0;
    for(const [a,b] of edges){ if((s[a]<0)===(s[b]<0)) continue; const t=s[a]/(s[a]-s[b]);
      px+=corners[a][0]+(corners[b][0]-corners[a][0])*t; py+=corners[a][1]+(corners[b][1]-corners[a][1])*t; pz+=corners[a][2]+(corners[b][2]-corners[a][2])*t; m++ }
    const x=lo[0]+(i+px/m)*cell, y=lo[1]+(j+py/m)*cell, z=lo[2]+(l+pz/m)*cell;
    vi[id(i,j,l)]=pos.length/3; pos.push(x,y,z);
    let gx=field(x+e,y,z)-field(x-e,y,z), gy=field(x,y+e,z)-field(x,y-e,z), gz=field(x,y,z+e)-field(x,y,z-e);
    const gl=Math.hypot(gx,gy,gz)||1; gx/=gl; gy/=gl; gz/=gl; nor.push(gx,gy,gz);
    // Farbe: nächste Form bestimmt, dazu Maserung und dunklere Unterseite
    let best=1e9, fc=o.color;
    for(const p of prims){ if(p.neg) continue; const d=dist(p,x,y,z)-(p.col!==undefined?.008:0); if(d<best){ best=d; fc=p.col??o.color } }
    c.set(fc);
    if(o.paint) o.paint(c,x,y,z,gx,gy,gz);
    const mot=o.mottle??.35, sh=(1-mot/2+noise(x*31,y*31,z*31/stretch)*mot*.6+noise(x*9,y*9,z*9)*mot*.4)*(.78+.22*Math.min(1,gy+1));
    col.push(c.r*sh,c.g*sh,c.b*sh);
  }
  // Flächen: je Gitterkante mit Vorzeichenwechsel ein Viereck
  const axes=[[1,0,0],[0,1,0],[0,0,1]];
  for(let l=0;l<nz-1;l++) for(let j=0;j<ny-1;j++) for(let i=0;i<nx-1;i++){
    const p=[i,j,l], a=v[id(i,j,l)];
    for(let d=0;d<3;d++){
      const u=(d+1)%3, w=(d+2)%3; if(!p[u]||!p[w]) continue;
      const b=v[id(i+axes[d][0], j+axes[d][1], l+axes[d][2])]; if((a<0)===(b<0)) continue;
      const q=(du,dw)=>{ const r=[i,j,l]; r[u]-=du; r[w]-=dw; return vi[id(r[0],r[1],r[2])] };
      const q0=q(1,1), q1=q(0,1), q2=q(0,0), q3=q(1,0);
      if(q0<0||q1<0||q2<0||q3<0) continue;
      if(a<0) idx.push(q0,q1,q2, q0,q2,q3); else idx.push(q0,q2,q1, q0,q3,q2);
    }
  }
  // Fellbüschel: kleine Spitzen, die nach hinten liegen
  if(o.fur){
    const count=pos.length/3, f=o.fur;
    for(let s=0;s<f.n;s++){
      const i=Math.floor(hash(s,3,7)*count), P=[pos[i*3],pos[i*3+1],pos[i*3+2]], N=[nor[i*3],nor[i*3+1],nor[i*3+2]];
      if(f.where && !f.where(P,N)) continue;
      const len=f.len*(.6+hash(s,1,2)*.8), w=f.len*.16;
      const tip=[P[0]+N[0]*len*.55, P[1]+N[1]*len*.55-len*.12, P[2]+N[2]*len*.55-len*.75];
      const side=[N[1], -N[0], 0], sl=Math.hypot(side[0],side[1])||1, base=pos.length/3;
      for(const [vx,vy,vz,br] of [[P[0]+side[0]/sl*w, P[1]+side[1]/sl*w, P[2], 1],[P[0]-side[0]/sl*w, P[1]-side[1]/sl*w, P[2], 1],[tip[0],tip[1],tip[2], 1.7]]){
        pos.push(vx,vy,vz); nor.push(N[0],N[1],N[2]); col.push(col[i*3]*br, col[i*3+1]*br, col[i*3+2]*br) }
      idx.push(base,base+1,base+2, base,base+2,base+1);
    }
  }
  const g=new T.BufferGeometry();
  g.setAttribute('position', new T.Float32BufferAttribute(pos,3));
  g.setAttribute('normal', new T.Float32BufferAttribute(nor,3));
  g.setAttribute('color', new T.Float32BufferAttribute(col,3));
  g.setIndex(idx); return g;
}

// Material mit Randlicht, damit die Figuren auch in der Dämmerung lesbar bleiben
function skin(rough=.85, metal=0){
  const key=rough+':'+metal; if(matCache.has(key)) return matCache.get(key);
  const m=new T.MeshStandardMaterial({vertexColors:true, roughness:rough, metalness:metal});
  m.onBeforeCompile=s=>{ s.fragmentShader=s.fragmentShader.replace('#include <emissivemap_fragment>',
    `#include <emissivemap_fragment>
     float rim = pow(1.0 - abs(dot(normal, normalize(vViewPosition))), 3.0);
     totalEmissiveRadiance += vColor.rgb * 0.08 + (vColor.rgb + 0.03) * vec3(0.8, 1.0, 1.25) * rim * 0.9;`) };
  matCache.set(key,m); return m;
}
function glow(color, n=2.4){ const k='g'+color+n; if(!matCache.has(k)) matCache.set(k, new T.MeshStandardMaterial({color, emissive:color, emissiveIntensity:n, roughness:.4})); return matCache.get(k) }

// Ein Körperteil: Gelenk (Group) mit Netz. Geometrie wird je Art nur einmal berechnet.
function part(parent, key, at, prims, o={}){
  const g=new T.Group(); g.position.set(...at); parent.add(g);
  if(prims){ let geo=geoCache.get(key); if(!geo){ geo=mesh(prims(),o); geoCache.set(key,geo) } g.add(new T.Mesh(geo, skin(o.rough, o.metal))) }
  return g;
}
let ballGeo;
function orb(parent, color, r, x,y,z, n){ const m=new T.Mesh(ballGeo, glow(color,n)); m.scale.setScalar(r); m.position.set(x,y,z); parent.add(m); return m }
function eyes(parent, color, r, x,y,z){ orb(parent,color,r,-x,y,z); orb(parent,color,r,x,y,z) }

// Bein oder Arm mit Knie: Oberteil + Unterteil, Maße relativ zum Gelenk
function limb(parent, key, at, upper, lower, knee, o){
  const top=part(parent, key+'u', at, upper, o), low=part(top, key+'l', knee, lower, o); return {top,low};
}

// ---------- Arten ----------
function wolf(g){
  const fur=0x4a4038, belly=0x8d7f6c, dark=0x1d1916;
  const paint=(c,x,y,z,nx,ny)=>{ if(ny<-.35) c.lerp(new T.Color(belly), Math.min(1,(-ny-.35)*2)); if(ny>.75) c.lerp(new T.Color(dark), (ny-.75)*2.6) };
  const o={color:fur, paint, cell:.017, amp:.006, freq:45, stretch:3, fur:{n:900,len:.075}};
  const body=part(g,'wb',[0,.6,0], ()=>[E([0,0,.2],[.19,.23,.27]), C([0,.0,.1],[0,.03,-.3],.17,.12), E([0,0,-.36],[.15,.17,.19]), C([0,.06,.3],[0,.2,.5],.16,.11)], o);
  const head=part(body,'wh',[0,.2,.52], ()=>[E([0,.02,.04],[.125,.115,.13]), C([0,-.005,.1],[0,-.035,.3],.072,.038), E([0,-.02,.31],[.035,.03,.03],dark),
    C([-.07,.09,.0],[-.11,.24,-.03],.045,.006), C([.07,.09,.0],[.11,.24,-.03],.045,.006), cut(E([-.062,.035,.155],[.032,.026,.032])), cut(E([.062,.035,.155],[.032,.026,.032]))], {...o, cell:.01, k:.035, fur:{n:260,len:.05,where:p=>p[2]<.08}});
  eyes(head,0xff3a1a,.02,.058,.035,.142);
  const jaw=part(head,'wj',[0,-.065,.08], ()=>[C([0,0,0],[0,-.02,.19],.045,.022,0x2a1a18)], {...o, cell:.009, fur:null});
  for(const s of [-1,1]){ for(const [p,l,y] of [[head,.035,-.055],[jaw,.028,.012]]){ const t=new T.Mesh(new T.ConeGeometry(.008,l,5), glow(0xf2ead2,.35)); t.position.set(s*.028,y,p===jaw?.17:.26); if(p===head) t.rotation.x=Math.PI; p.add(t) } }
  const legs=[];
  for(const [i,x,z] of [[0,-.14,.28],[1,.14,.28],[2,-.13,-.36],[3,.13,-.36]]){
    const back=i>1;
    legs.push(limb(body,'wl'+i,[x,-.05,z],
      ()=>[C([0,.02,0],[0,-.26,back?-.1:-.02],back?.1:.085,.048)],
      ()=>[C([0,0,0],[0,-.22,back?.09:.03],.046,.03), E([0,-.255,back?.12:.06],[.05,.034,.075],dark), C([0,-.22,back?.09:.03],[0,-.25,back?.11:.05],.032,.032)],
      [0,-.26,back?-.1:-.02], {...o, cell:.012, k:.03, fur:{n:90,len:.045,where:p=>p[1]>-.15}}));
  }
  const tail=part(body,'wt',[0,.06,-.5], ()=>[C([0,0,0],[0,-.08,-.2],.05,.085), C([0,-.08,-.2],[0,-.22,-.42],.085,.015)], {...o, fur:{n:300,len:.09}});
  return {body,head,jaw,legs,tail};
}

function boar(g){
  const hide=0x4b3526, dark=0x1c130d, ivory=0xe8dcc0, snoutC=0x8a5c50;
  const o={color:hide, cell:.018, amp:.008, freq:40, stretch:3, fur:{n:700,len:.07}, mottle:.5};
  const body=part(g,'bb',[0,.55,0], ()=>[E([0,.04,.12],[.29,.33,.34]), E([0,-.01,-.26],[.24,.26,.27]), C([0,.22,.2],[0,.14,-.2],.13,.08,dark)], {...o, fur:{n:1100,len:.09,where:(p,n)=>n[1]>.2}});
  const head=part(body,'bh',[0,0,.45], ()=>[E([0,0,.02],[.19,.2,.18]), C([0,-.03,.08],[0,-.12,.34],.13,.075), C([0,-.12,.34],[0,-.13,.38],.082,.082,snoutC),
    cut(E([-.03,-.13,.44],[.017,.022,.03])), cut(E([.03,-.13,.44],[.017,.022,.03])),
    C([-.12,.15,-.02],[-.2,.29,-.06],.055,.008,dark), C([.12,.15,-.02],[.2,.29,-.06],.055,.008,dark),
    C([-.075,-.16,.27],[-.13,-.15,.34],.022,.016,ivory), C([-.13,-.15,.34],[-.15,-.06,.36],.016,.003,ivory),
    C([.075,-.16,.27],[.13,-.15,.34],.022,.016,ivory), C([.13,-.15,.34],[.15,-.06,.36],.016,.003,ivory)], {...o, cell:.011, k:.03, amp:.003, fur:{n:200,len:.05,where:p=>p[2]<.05}});
  eyes(head,0xff7a10,.019,.11,.04,.14);
  const legs=[];
  for(const [i,x,z] of [[0,-.18,.24],[1,.18,.24],[2,-.16,-.32],[3,.16,-.32]])
    legs.push(limb(body,'bl'+(i>1?'h':'v'),[x,-.16,z], ()=>[C([0,.04,0],[0,-.19,0],.1,.055)], ()=>[C([0,0,0],[0,-.17,.01],.052,.036), C([0,-.17,.01],[0,-.19,.02],.042,.047,dark)], [0,-.19,0], {...o, cell:.013, fur:null}));
  const tail=part(body,'bt',[0,.08,-.52], ()=>[C([0,0,0],[0,-.16,-.1],.028,.01), E([0,-.19,-.11],[.03,.05,.03],dark)], {...o, cell:.01, fur:null});
  return {body,head,legs,tail};
}

function goblin(g){
  const sk=0x5f8f34, dark=0x35561d, leather=0x5a3a1e, rag=0x6e2b1c;
  const o={color:sk, cell:.014, amp:.0035, freq:40, mottle:.45, k:.035};
  const hips=part(g,'gp',[0,.5,0], ()=>[E([0,0,0],[.13,.09,.1],leather), C([0,-.02,.07],[0,-.19,.1],.07,.035,rag), C([0,-.02,-.07],[0,-.18,-.1],.08,.04,rag)], o);
  const torso=part(hips,'gt',[0,.06,0], ()=>[C([0,0,0],[0,.2,.02],.1,.13), E([0,.07,.05],[.12,.11,.11]), C([-.15,.27,0],[.15,.27,0],.075), C([-.12,.29,.06],[.1,.02,.1],.022,.022,leather)], o);
  const head=part(torso,'gh',[0,.45,.05], ()=>[E([0,.03,0],[.14,.135,.135]), E([0,-.06,.05],[.095,.07,.085]),
    C([0,.015,.12],[0,-.045,.23],.038,.016), C([-.09,.075,.1],[.09,.075,.1],.028), C([0,.07,.115],[0,.08,.115],.03),
    C([-.11,.03,-.01],[-.34,.13,-.07],.052,.004), C([.11,.03,-.01],[.34,.13,-.07],.052,.004),
    cut(E([-.055,.03,.135],[.033,.026,.035])), cut(E([.055,.03,.135],[.033,.026,.035])), cut(C([-.06,-.075,.14],[.06,-.075,.14],.016)),
    C([0,.15,-.02],[0,.2,-.09],.06,.005,dark)], {...o, cell:.0085, k:.022});
  eyes(head,0xffd21a,.022,.053,.03,.115);
  for(const s of [-1,1]){ const t=new T.Mesh(new T.ConeGeometry(.01,.045,5), glow(0xf0e6c8,.35)); t.position.set(s*.035,-.068,.128); head.add(t) }
  const arms=[-1,1].map(s=>limb(torso,'ga'+s,[s*.19,.27,0],
    ()=>[C([0,0,0],[s*.05,-.19,0],.055,.035)],
    ()=>{ const h=[C([0,0,0],[s*.02,-.18,.05],.038,.03), E([s*.025,-.21,.06],[.045,.048,.04])]; for(let f=-1;f<=1;f++) h.push(C([s*.025+f*.024,-.23,.07],[s*.025+f*.032,-.29,.1],.012,.006,dark)); return h },
    [s*.05,-.19,0], {...o, cell:.0095, k:.02}));
  const club=part(arms[1].low,'gc',[.025,-.21,.07], ()=>[C([0,-.05,-.02],[0,.02,.2],.022,.04,leather), E([0,.04,.27],[.075,.075,.09],0x6d6a63)], {color:leather, cell:.012, amp:.01, freq:25});
  const legs=[-1,1].map(s=>limb(hips,'gl'+s,[s*.08,-.04,0],
    ()=>[C([0,0,0],[s*.02,-.21,.04],.07,.045)],
    ()=>[C([0,0,0],[0,-.2,-.03],.045,.03), E([0,-.23,.03],[.055,.032,.1],dark)],
    [s*.02,-.21,.04], o));
  return {hips,torso,head,arms,legs};
}

function skeleton(g){
  const bone=0xcfc3a2, old=0x8c7a58, rust=0x6e3f22, iron=0x55585c, wood=0x4a3018;
  const o={color:bone, cell:.011, amp:.003, freq:50, k:.018, mottle:.55, paint:(c,x,y,z)=>{ if(noise(x*14,y*14,z*14)>.62) c.lerp(new T.Color(old),.7) }};
  const hips=part(g,'sp',[0,.92,0], ()=>[C([-.11,.02,0],[0,-.05,.02],.045,.035), C([.11,.02,0],[0,-.05,.02],.045,.035), C([0,-.03,-.02],[0,.14,-.04],.03)], o);
  const torso=part(hips,'st',[0,.12,-.03], ()=>{
    const l=[]; for(let i=0;i<8;i++) l.push(E([0,i*.052,-.0],[.033,.022,.033]));
    for(let r=0;r<5;r++){ const y=.15+r*.052, w=.13+Math.sin((r+1)/6*Math.PI)*.035;
      for(const s of [-1,1]){ let prev=[0,y+.02,-.02]; for(let i=1;i<=6;i++){ const a=i/6*Math.PI*.9, p=[s*Math.sin(a)*w, y-i*.008, -.02+(1-Math.cos(a))*.075]; l.push(C(prev,p,.013)); prev=p } } }
    l.push(C([0,.17,.12],[0,.36,.11],.022), C([-.2,.4,0],[.2,.4,0],.024), E([-.2,.39,0],[.045,.04,.04]), E([.2,.39,0],[.045,.04,.04]));
    return l }, {...o, cell:.01, k:.008});
  const head=part(torso,'sh',[0,.53,.01], ()=>[E([0,.04,-.01],[.105,.11,.12]), E([0,-.025,.045],[.078,.055,.07]), C([0,-.09,-.02],[0,-.03,-.02],.028),
    cut(E([-.042,.02,.11],[.031,.03,.045])), cut(E([.042,.02,.11],[.031,.03,.045])), cut(E([0,-.022,.12],[.015,.022,.03]))], {...o, cell:.008, k:.012});
  eyes(head,0x35ffb0,.015,.042,.02,.072);
  const jaw=part(head,'sj',[0,-.07,.01], ()=>[C([-.065,.01,0],[-.04,-.02,.08],.014), C([.065,.01,0],[.04,-.02,.08],.014), C([-.04,-.02,.08],[.04,-.02,.08],.017)], {...o, cell:.007, k:.01});
  const arms=[-1,1].map(s=>limb(torso,'sa'+s,[s*.22,.39,0],
    ()=>[C([0,0,0],[s*.03,-.27,0],.024,.02), E([0,0,0],[.038,.038,.038]), E([s*.03,-.27,0],[.032,.028,.032])],
    ()=>{ const l=[C([-.012,0,0],[s*.01-.012,-.24,.03],.013), C([.014,0,0],[s*.01+.012,-.24,.03],.012), E([s*.01,-.27,.035],[.035,.04,.022])]; for(let f=-1;f<=1;f++) l.push(C([s*.01+f*.018,-.29,.04],[s*.01+f*.024,-.34,.065],.008,.006)); return l },
    [s*.03,-.27,0], {...o, cell:.008, k:.012}));
  part(arms[1].low,'ssw',[.012,-.29,.05], ()=>[C([0,0,-.07],[0,0,.06],.018,.018,wood), C([-.07,0,.07],[.07,0,.07],.017,.017,rust), E([0,0,.36],[.035,.009,.3],iron)], {color:iron, cell:.007, k:.006, metal:.6, rough:.45, mottle:.6, paint:(c,x,y,z)=>{ if(noise(x*25,y*25,z*25)>.6) c.lerp(new T.Color(rust),.8) }});
  part(arms[0].low,'ssd',[-.07,-.14,.05], ()=>[E([0,0,0],[.04,.22,.2],wood), E([-.038,0,0],[.035,.065,.065],iron), cut(E([0,.2,.1],[.1,.07,.06]))], {color:wood, cell:.012, k:.01, amp:.006, freq:30, mottle:.7});
  const legs=[-1,1].map(s=>limb(hips,'sl'+s,[s*.1,-.02,0],
    ()=>[C([0,0,0],[0,-.42,.02],.03,.024), E([0,0,0],[.043,.043,.043]), E([0,-.42,.02],[.042,.036,.042])],
    ()=>[C([0,0,0],[0,-.43,-.02],.024,.018), E([0,-.46,.03],[.04,.022,.085])], [0,-.42,.02], {...o, cell:.01}));
  return {hips,torso,head,jaw,arms,legs};
}

function spider(g){
  const chitin=0x241a17, mark=0xa81f10, hairC=0x3d2c22;
  const o={color:chitin, cell:.015, amp:.004, freq:45, k:.03, rough:.55, mottle:.5};
  const body=part(g,'pb',[0,.33,0], ()=>[E([0,0,.08],[.15,.11,.18]), C([0,0,-.02],[0,.04,-.12],.05)], {...o, fur:{n:300,len:.05}});
  part(body,'pa',[0,.07,-.34], ()=>[E([0,0,0],[.23,.2,.28])], {...o, fur:{n:900,len:.055}, paint:(c,x,y,z,nx,ny)=>{ if(ny>.5 && (Math.abs(x)<.028 || Math.abs(Math.abs(x)-.09-Math.sin(z*30)*.02)<.022)) c.set(mark) }});
  const head=part(body,'ph',[0,-.01,.25], ()=>[E([0,0,0],[.1,.085,.09])], {...o, cell:.01});
  for(const [x,y,z,r] of [[.03,.035,.078,.022],[.068,.03,.062,.013],[.022,.068,.062,.011],[.055,.062,.052,.009]]) eyes(head,0xff2010,r,x,y,z);
  const fangs=[-1,1].map(s=>part(head,'pf'+s,[s*.035,-.04,.07], ()=>[C([0,0,0],[s*.012,-.07,.035],.028,.017), C([s*.012,-.07,.035],[-s*.012,-.13,.01],.016,.002,mark)], {...o, cell:.007, k:.012}));
  const legs=[];
  for(const s of [-1,1]) for(let i=0;i<4;i++){
    const yaw=[.62,.18,-.28,-.75][i], root=new T.Group(); root.position.set(s*.11,-.01,.17-i*.085); root.rotation.y=-s*yaw; body.add(root);
    const l=limb(root,'pl'+s,[0,0,0], ()=>[C([0,0,0],[s*.26,.24,0],.035,.026)], ()=>[C([0,0,0],[s*.2,-.1,0],.028,.02,hairC), C([s*.2,-.1,0],[s*.3,-.555,0],.019,.004)], [s*.26,.24,0], {...o, cell:.01, k:.015, fur:{n:90,len:.035}});
    l.s=s; l.i=i; legs.push(l);
  }
  return {body,head,fangs,legs};
}

// Flughaut zwischen Arm und Fingern als eigene Fläche
function membrane(s, pts, key){
  let geo=geoCache.get(key);
  if(!geo){
    const v=[]; for(let i=1;i<pts.length-1;i++) v.push(...pts[0],...pts[i],...pts[i+1]);
    geo=new T.BufferGeometry(); geo.setAttribute('position', new T.Float32BufferAttribute(v,3));
    geo.setAttribute('color', new T.Float32BufferAttribute(v.map((_,i)=>[.09,.03,.08][i%3]),3)); geo.computeVertexNormals(); geoCache.set(key,geo);
  }
  let m=matCache.get('mem'); if(!m){ m=skin(.7).clone(); m.side=T.DoubleSide; m.onBeforeCompile=skin(.7).onBeforeCompile; matCache.set('mem',m) }
  return new T.Mesh(geo,m);
}
function bat(g){
  const fur=0x3a2430, ear=0x6a3a48;
  const o={color:fur, cell:.0095, k:.025, amp:.004, freq:60, fur:{n:400,len:.04}};
  const body=part(g,'fb',[0,0,0], ()=>[E([0,0,0],[.085,.09,.13]), E([0,.045,.13],[.07,.068,.068]), C([0,.03,.18],[0,.02,.21],.03,.018,ear),
    C([-.04,.09,.12],[-.11,.22,.09],.036,.004,ear), C([.04,.09,.12],[.11,.22,.09],.036,.004,ear), C([-.03,-.08,-.08],[-.04,-.15,-.1],.014), C([.03,-.08,-.08],[.04,-.15,-.1],.014)], o);
  eyes(body,0x50ffe8,.014,.032,.065,.185);
  for(const s of [-1,1]){ const t=new T.Mesh(new T.ConeGeometry(.007,.035,5), glow(0xf0e6d0,.4)); t.position.set(s*.015,-.002,.195); t.rotation.x=Math.PI; body.add(t) }
  const wings=[-1,1].map(s=>{
    const W=(x,y,z)=>[s*x,y,z], inner=part(body,'fw'+s,[s*.06,.02,0], ()=>[C([0,0,.02],W(.22,.03,.07),.018,.012)], {...o, fur:null});
    inner.add(membrane(s,[W(0,0,.02),W(.22,.03,.07),W(.24,-.01,-.11),W(.14,.0,-.08),W(.08,-.01,-.15),W(0,-.02,-.09)],'fm'+s));
    const outer=part(inner,'fo'+s,W(.22,.03,.07), ()=>[C([0,0,0],W(.3,0,.01),.012,.004), C([0,0,0],W(.22,-.01,-.15),.008,.003), C([0,0,0],W(.1,-.01,-.21),.008,.003), C([0,0,0],W(.02,.04,.03),.008,.002)], {...o, k:.008, fur:null});
    outer.add(membrane(s,[W(0,0,0),W(.3,0,.01),W(.2,-.005,-.07),W(.22,-.01,-.15),W(.13,-.005,-.12),W(.1,-.01,-.21),W(.02,-.04,-.18)],'fn'+s));
    return {inner,outer,s};
  });
  return {body,wings};
}

function witch(g){
  const robe=0x2a1640, trim=0x14081f, sk=0x8d9a6a, hair=0x9a958c, wood=0x3d2914;
  const o={color:robe, cell:.016, k:.04, amp:.006, freq:22, mottle:.4};
  const body=part(g,'xb',[0,.55,0], ()=>{ const l=[C([0,.45,0],[0,.02,0],.11,.19), C([0,.05,0],[0,-.22,-.03],.19,.27)];
    for(let i=0;i<9;i++){ const a=i/9*6.283; l.push(C([Math.sin(a)*.18,-.2,Math.cos(a)*.18-.03],[Math.sin(a)*.26,-.46-(i%3)*.07,Math.cos(a)*.26-.08],.085,.006,trim)) }
    l.push(C([-.17,.44,0],[.17,.44,0],.085)); return l }, o);
  const head=part(body,'xh',[0,.62,.03], ()=>[E([0,0,0],[.11,.125,.115],sk), C([0,.0,.1],[0,-.07,.21],.03,.012,sk), E([0,-.1,.06],[.045,.045,.05],sk), E([.022,-.04,.175],[.011,.011,.011],0x4a5530),
    cut(E([-.043,.025,.105],[.027,.02,.03])), cut(E([.043,.025,.105],[.027,.02,.03])), cut(C([-.04,-.065,.11],[.04,-.065,.11],.011)),
    C([-.09,.05,-.04],[-.16,-.25,-.05],.045,.008,hair), C([.09,.05,-.04],[.16,-.25,-.05],.045,.008,hair), C([0,.04,-.09],[0,-.28,-.14],.07,.01,hair)], {...o, color:sk, cell:.0085, k:.02, amp:.002});
  eyes(head,0x9dff20,.018,.042,.025,.088);
  part(head,'xt',[0,.1,-.01], ()=>[E([0,0,0],[.24,.02,.24],trim), C([0,0,0],[0,.2,-.02],.12,.06,robe), C([0,.2,-.02],[.04,.34,-.09],.06,.02,robe), C([.04,.34,-.09],[.11,.36,-.19],.022,.004,robe), C([-.09,.035,.09],[.09,.035,.09],.02,.02,0x8a6a20)], {...o, cell:.011, k:.015, amp:.003});
  const arms=[-1,1].map(s=>limb(body,'xa'+s,[s*.2,.44,0],
    ()=>[C([0,0,0],[s*.09,-.2,.03],.07,.06)],
    ()=>[C([0,0,0],[s*.02,-.14,.12],.062,.08,robe), C([s*.02,-.14,.12],[s*.025,-.18,.17],.022,.018,sk), C([s*.025,-.18,.17],[s*.0,-.21,.23],.009,.004,sk), C([s*.025,-.18,.17],[s*.045,-.2,.23],.009,.004,sk)],
    [s*.09,-.2,.03], {...o, cell:.009, k:.015}));
  const staff=part(arms[1].low,'xs',[.025,-.18,.18], ()=>[C([0,-.55,0],[.01,.1,0],.018,.022,wood), C([.01,.1,0],[-.02,.42,.01],.022,.016,wood), C([-.02,.42,.01],[.05,.5,.01],.016,.008,wood), C([-.02,.42,.01],[-.08,.5,.01],.014,.006,wood)], {color:wood, cell:.009, amp:.006, freq:35, k:.012});
  const gem=orb(staff,0x7dff30,.045,-.015,.51,.01,3);
  return {body,head,arms,gem};
}

function troll(g){
  const hide=0x5b6150, moss=0x3c6b22, stone=0x77726a, dark=0x23271c, ivory=0xddd2b4, horn=0x4a3a22;
  const paint=(c,x,y,z,nx,ny)=>{ const m=noise(x*5,y*5,z*5); if(ny>.35 && m>.46) c.lerp(new T.Color(moss), Math.min(1,(m-.46)*6)) };
  const o={color:hide, paint, cell:.036, amp:.022, freq:11, mottle:.6, k:.11};
  const hips=part(g,'tp',[0,.95,0], ()=>[E([0,0,0],[.36,.24,.28]), C([0,-.02,.22],[0,-.4,.26],.17,.07,horn), C([0,-.02,-.22],[0,-.38,-.26],.18,.08,horn)], o);
  const torso=part(hips,'tt',[0,.1,0], ()=>{ const l=[C([0,0,0],[0,.55,.04],.36,.52), E([0,.2,.16],[.36,.34,.3]), E([0,.78,-.12],[.55,.34,.38]), C([-.55,.7,0],[.55,.7,0],.26)];
    for(let i=0;i<7;i++){ const x=(i-3)*.14; l.push(C([x,.95-Math.abs(i-3)*.04,-.28],[x*1.25,1.14-Math.abs(i-3)*.07,-.46],.09,.015,stone)) }
    return l }, {...o, paint, fur:{n:700,len:.14,where:(p,n)=>n[1]>.55&&p[2]<.1}});
  const core=orb(torso,0x35f0ff,.16,0,.45,.53,2.6); core.scale.set(.15,.2,.1);
  const head=part(torso,'th',[0,.86,.34], ()=>[E([0,.02,0],[.23,.22,.22]), E([0,-.11,.08],[.24,.14,.18]), C([-.17,.1,.17],[.17,.1,.17],.065), C([0,.05,.2],[0,-.05,.28],.06,.075),
    C([-.2,.02,-.02],[-.42,.1,-.08],.08,.015), C([.2,.02,-.02],[.42,.1,-.08],.08,.015),
    C([-.13,.18,0],[-.34,.36,-.02],.075,.04,horn), C([-.34,.36,-.02],[-.3,.56,.08],.04,.005,horn), C([.13,.18,0],[.34,.36,-.02],.075,.04,horn), C([.34,.36,-.02],[.3,.56,.08],.04,.005,horn),
    C([-.13,-.14,.22],[-.17,.03,.28],.04,.006,ivory), C([.13,-.14,.22],[.17,.03,.28],.04,.006,ivory),
    cut(E([-.09,.035,.21],[.055,.04,.06])), cut(E([.09,.035,.21],[.055,.04,.06])), cut(C([-.13,-.115,.27],[.13,-.115,.27],.028))], {...o, cell:.018, k:.04, amp:.008});
  eyes(head,0xff8a00,.035,.09,.035,.175);
  const arms=[-1,1].map(s=>limb(torso,'ta'+s,[s*.68,.7,0],
    ()=>[C([0,0,0],[s*.16,-.56,0],.22,.15)],
    ()=>{ const l=[C([0,0,0],[s*.04,-.5,.1],.15,.19), E([s*.05,-.62,.12],[.2,.2,.2])]; for(let f=-1;f<=1;f++) l.push(C([s*.05+f*.09,-.68,.22],[s*.05+f*.1,-.8,.2],.062,.045)); return l },
    [s*.16,-.56,0], {...o, cell:.03, k:.07}));
  const legs=[-1,1].map(s=>limb(hips,'tl'+s,[s*.23,-.08,0],
    ()=>[C([0,0,0],[s*.06,-.42,.08],.23,.15)],
    ()=>[C([0,0,0],[0,-.38,-.05],.15,.12), E([0,-.41,.05],[.19,.11,.27],dark)], [s*.06,-.42,.08], o));
  return {hips,torso,head,arms,legs,core};
}

// ---------- Bewegungen ----------
// a = {t: Zeit, p: Schrittphase, m: 0..1 Bewegung, atk: 0..1 Angriff, wind: 0..1 Ausholen}
const sin=Math.sin, max=Math.max;
const ANIM = {
  wolf(r,a){ const p=a.p*7;
    r.legs.forEach((l,i)=>{ const q=p+[0,Math.PI,Math.PI*1.15,.15*Math.PI][i]; l.top.rotation.x=sin(q)*.6*a.m; l.low.rotation.x=max(0,-Math.cos(q))*(i>1?-.7:.9)*a.m });
    r.body.position.y=.6+Math.abs(sin(p))*.035*a.m+sin(a.t*2.4)*.006; r.body.position.z=a.atk*.28; r.body.rotation.x=-a.atk*.25;
    r.head.rotation.x=.12*a.m+sin(a.t*1.7)*.05-a.atk*.2; r.head.rotation.y=sin(a.t*.9)*.12*(1-a.m);
    r.jaw.rotation.x=.12+max(0,sin(a.t*3))*.06+a.atk*.6; r.tail.rotation.y=sin(a.t*5)*.25; r.tail.rotation.x=.2*a.m },
  boar(r,a){ const p=a.p*9;
    r.legs.forEach((l,i)=>{ const q=p+(i===0||i===3?0:Math.PI); l.top.rotation.x=sin(q)*.55*a.m; l.low.rotation.x=max(0,-Math.cos(q))*.8*a.m });
    const scrape=a.wind>0?max(0,sin(a.t*14)):0; r.legs[1].top.rotation.x+=-scrape*.8; r.legs[1].low.rotation.x+=scrape*1.2;
    r.body.position.y=.55+Math.abs(sin(p))*.04*a.m; r.body.rotation.x=a.wind*.1;
    r.head.rotation.x=a.wind*.45+(a.m>.9?.3:0)-a.atk*.5+sin(a.t*2)*.04; r.tail.rotation.z=sin(a.t*11)*.4 },
  goblin(r,a){ const p=a.p*9, s=sin(p)*a.m;
    r.legs.forEach((l,i)=>{ const q=i?s:-s; l.top.rotation.x=q*.8; l.low.rotation.x=max(0,i?-Math.cos(p):Math.cos(p))*1.0*a.m });
    r.hips.position.y=.5+Math.abs(sin(p))*.03*a.m+sin(a.t*3)*.006; r.torso.rotation.x=.18+a.atk*.3-a.wind*.25; r.torso.rotation.y=s*.15;
    r.head.rotation.y=sin(a.t*1.3)*.2*(1-a.m); r.head.rotation.x=-.12+sin(a.t*2.1)*.04;
    r.arms[0].top.rotation.x=s*.6-.1; r.arms[0].low.rotation.x=-.4;
    r.arms[1].top.rotation.x=-s*.6-a.wind*2.6-a.atk*1.4; r.arms[1].low.rotation.x=-.5-a.wind*.8 },
  skeleton(r,a){ const p=a.p*6.5, s=sin(p)*a.m;
    r.legs.forEach((l,i)=>{ l.top.rotation.x=(i?s:-s)*.55; l.low.rotation.x=max(0,i?-Math.cos(p):Math.cos(p))*.9*a.m });
    r.hips.position.y=.92+Math.abs(Math.cos(p))*.03*a.m; r.torso.rotation.y=s*.12+sin(a.t*1.1)*.04; r.torso.rotation.x=.06+a.atk*.3; r.torso.rotation.z=sin(p*.5)*.04;
    r.head.rotation.z=sin(a.t*1.6)*.09; r.head.rotation.y=sin(a.t*.8)*.15; r.jaw.rotation.x=max(0,sin(a.t*9))*.22+a.atk*.3;
    r.arms[0].top.rotation.x=-.35+s*.25; r.arms[0].low.rotation.x=-1.0;
    r.arms[1].top.rotation.x=-s*.4-.3-a.wind*2.3+a.atk*-.4; r.arms[1].low.rotation.x=-.9+a.atk*.7 },
  spider(r,a){ const p=a.p*11;
    r.legs.forEach(l=>{ const q=p+((l.i+(l.s>0?1:0))%2)*Math.PI+l.i*.2, lift=max(0,sin(q))*a.m;
      l.top.rotation.y=Math.cos(q)*.28*a.m*l.s; l.top.rotation.z=l.s*(lift*.35+sin(a.t*2+l.i)*.02); l.low.rotation.z=-l.s*lift*.25 });
    for(const l of r.legs) if(l.i===0){ l.top.rotation.z+=l.s*a.atk*.8 }
    r.body.position.y=.33+sin(a.t*3)*.01+a.atk*.12; r.body.rotation.x=-a.atk*.35;
    r.fangs.forEach((f,i)=>f.rotation.z=(i?1:-1)*(sin(a.t*4)*.08+a.atk*.5)) },
  bat(r,a){ const f=sin(a.t*14);
    r.wings.forEach(w=>{ w.inner.rotation.z=w.s*(f*.75+.1); w.outer.rotation.z=w.s*sin(a.t*14-1.1)*.7 });
    r.body.position.y=-f*.035; r.body.rotation.x=.15+a.atk*.5 },
  witch(r,a){ r.body.position.y=.55+sin(a.t*2.2)*.07; r.body.rotation.x=.12*a.m; r.body.rotation.z=sin(a.t*1.4)*.06;
    r.head.rotation.y=sin(a.t*1.1)*.18; r.head.rotation.z=sin(a.t*.7)*.08;
    r.arms[0].top.rotation.x=-.3-a.wind*1.6+sin(a.t*2)*.08; r.arms[0].low.rotation.x=-a.wind*.5;
    r.arms[1].top.rotation.x=-.15-a.wind*1.1; r.gem.scale.setScalar(.045*(1+a.wind*1.4+sin(a.t*6)*.1)) },
  troll(r,a){ const p=a.p*4.2, s=sin(p)*a.m;
    r.legs.forEach((l,i)=>{ l.top.rotation.x=(i?s:-s)*.5; l.low.rotation.x=max(0,i?-Math.cos(p):Math.cos(p))*.6*a.m });
    r.hips.position.y=.95+Math.abs(sin(p))*.06*a.m; r.hips.rotation.z=s*.06;
    r.torso.rotation.x=.16+sin(a.t*1.5)*.025+a.atk*.3-a.wind*.3; r.torso.rotation.y=-s*.14; r.head.rotation.y=sin(a.t*.7)*.2; r.head.rotation.x=-.1;
    r.arms[0].top.rotation.x=s*.4-a.wind*.5; r.arms[1].top.rotation.x=-s*.4-a.wind*2.7+a.atk*-.6;
    r.arms.forEach(x=>x.low.rotation.x=-.25-a.wind*.4); r.core.scale.set(.15,.2,.1).multiplyScalar(1+sin(a.t*5)*.12) },
};

const BUILD = { wolf, boar, goblin, skeleton, spider, bat, witch, troll };
export function init(THREE){ T=THREE; ballGeo=new T.IcosahedronGeometry(1,2) }
export function build(kind){ const g=new T.Group(), rig=BUILD[kind](g); return {g, rig} }
export function animate(kind, rig, a){ ANIM[kind](rig, a) }
