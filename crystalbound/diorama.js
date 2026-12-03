/* Painted perspective renderer. All game state remains in Logic. */
(() => {
  'use strict';
  const W=530,H=526, COL=['','#5dc9ff','#ff697c','#7af2a0','#ffe081'];
  const palettes={
    stone:['#62766c','#425450','#25352f','#8dddac','#10282d'],
    ice:['#819cae','#486a87','#293b58','#79dbff','#092d50'],
    water:['#78918a','#3e6566','#233e45','#62ffe9','#073540'],
    color:['#87848f','#535366','#303247','#ffd68a','#26213d'],
    ruin:['#8c8672','#5a6252','#303b37','#bde59b','#1c3231'],
    barrier:['#797b9b','#514e71','#272e51','#acbdff','#1b2850'],
    wind:['#82978d','#526e65','#2c4445','#a5f4dd','#123738'],
    lava:['#8c7469','#5c4350','#39262e','#ffad71','#652840'],
    shrine:['#809eaf','#4d7193','#223a55','#7dfaff','#083454'],
    portal:['#8a85ae','#564c87','#302950','#cbadff','#231744'],
    vault:['#96846d','#624f4a','#392c32','#ffd896','#282133'],
    citadel:['#7c9baa','#466884','#273953','#6bfaff','#093852']
  };
  const walls='#FX';
  const rgb=h=>[parseInt(h.slice(1,3),16),parseInt(h.slice(3,5),16),parseInt(h.slice(5,7),16)];
  const mix=(a,b,t)=>{const x=rgb(a),y=rgb(b);return '#'+x.map((v,i)=>Math.round(v+(y[i]-v)*t).toString(16).padStart(2,'0')).join('')};
  const shade=(a,t)=>mix(a,t<0?'#030712':'#ffffff',Math.abs(t));
  const n=(x,y,k=0)=>{const a=Math.sin(x*92.171+y*47.291+k*31.49)*17342.303;return a-Math.floor(a)};
  const P=(x,y,z=0)=>[265+(x-5.5)*(36.4+.49*y),95+19.2*y+.405*y*y+(x-5.5)*2.65-z*(.92+.014*y)];
  function pick(px,py) {
    let y=(py-95)/25;
    for(let i=0;i<5;i++){
      const delta=(px-265)/(36.4+.49*y);
      y-=(95+19.2*y+.405*y*y+2.65*delta-py)/(19.2+.81*y);
    }
    const x=5.5+(px-265)/(36.4+.49*y);
    return [Math.floor(x),Math.floor(y)];
  }
  function poly(c, ps, fill, line, width=1) {
    c.beginPath();c.moveTo(...ps[0]);for(let i=1;i<ps.length;i++)c.lineTo(...ps[i]);c.closePath();
    if(fill){c.fillStyle=fill;c.fill();}
    if(line){c.strokeStyle=line;c.lineWidth=width;c.stroke();}
  }
  function line(c,ps,stroke,w=1){c.beginPath();c.moveTo(...ps[0]);for(let i=1;i<ps.length;i++)c.lineTo(...ps[i]);c.lineWidth=w;c.lineJoin='round';c.lineCap='round';c.strokeStyle=stroke;c.stroke();}
  function ellipse(c,x,y,rx,ry,fill,stroke,w=1) {
    c.beginPath();c.ellipse(x,y,Math.max(.1,rx),Math.max(.1,ry),0,0,Math.PI*2);
    if(fill){c.fillStyle=fill;c.fill();}if(stroke){c.lineWidth=w;c.strokeStyle=stroke;c.stroke();}
  }
  function glow(c,x,y,r,t,a=.32,oval=1){
    const g=c.createRadialGradient(0,0,1,0,0,r);
    g.addColorStop(0,t+Math.round(a*255).toString(16).padStart(2,'0'));g.addColorStop(1,t+'00');
    c.save();c.translate(x,y);c.scale(1,oval);ellipse(c,0,0,r,r,g);c.restore();
  }
  const quad=(x,y,sz=1,z=0)=>[P(x,y,z),P(x+sz,y,z),P(x+sz,y+sz,z),P(x,y+sz,z)];
  let texVersion=0;
  const stoneTex=new Image(), vista=new Image();
  for(const image of [stoneTex,vista])image.addEventListener('load',()=>texVersion++);
  stoneTex.src='ashlar.webp';vista.src='temple-view.webp';
  function texture(c,pts,x,y,alpha){
    if(!stoneTex.naturalWidth)return;
    const [a,b,,e]=pts;
    const s=stoneTex.naturalWidth/4,t=stoneTex.naturalHeight/4;
    const ix=(x*3+y*5+16)%4, iy=(x*5+y*3+17)%4;
    c.save();poly(c,pts);c.clip();c.globalAlpha=alpha;
    c.transform(b[0]-a[0],b[1]-a[1],e[0]-a[0],e[1]-a[1],a[0],a[1]);
    c.drawImage(stoneTex,ix*s+s*.09,iy*t+t*.09,s*.82,t*.82,0,0,1.025,1.02);
    c.restore();
  }
  function slab(c,x,y,s,z,col,{seam=true,trim=null,base=0}={}) {
    const [a,b,d,e]=quad(x,y,s,z),[,bf,df,ef]=quad(x,y,s,base);
    poly(c,[b,d,df,bf],shade(col,-.30),seam?'#121e277f':null,.65);
    poly(c,[e,d,df,ef],shade(col,-.47),seam?'#101b25b0':null,.75);
    if(z-base>12)line(c,[[e[0]+1,e[1]+(ef[1]-e[1])*.57],[d[0]-1,d[1]+(df[1]-d[1])*.57]],shade(col,-.34),.6);
    const top=c.createLinearGradient(a[0],a[1]-1,d[0],d[1]+1);top.addColorStop(0,shade(col,.18));top.addColorStop(1,shade(col,-.06));
    poly(c,[a,b,d,e],top,seam?'#16272b88':null,.72);
    line(c,[e,a,b],trim||shade(col,.37),.9);
  }
  function rune(c,x,y,s,t,z=0) {
    const pts=[P(x-s,y,z),P(x,y-s,z),P(x+s,y,z),P(x,y+s,z)];
    poly(c,pts,t+'19',t,1.25);
    line(c,[P(x-.10,y,z),P(x,y-.10,z),P(x+.10,y,z),P(x,y+.10,z),P(x-.10,y,z)],t,.85);
  }
  function crystal(c,x,y,s=1,t='#72f0ff',rot=0){
    c.save();c.translate(x,y);c.rotate(rot);c.scale(s,s);
    const a=[0,-29],b=[-10,-12],d=[-7,1],e=[2,5],f=[10,-5],g=[10,-16],i=[1,-8];
    glow(c,0,-12,28,t,.39);
    poly(c,[a,b,d,e,f,g],shade(t,-.12),'#d5fff9',.85);
    poly(c,[a,b,d,i],shade(t,.55));poly(c,[a,i,g],shade(t,.26));poly(c,[i,e,f,g],shade(t,-.37));poly(c,[b,d,e,i],shade(t,-.07));
    line(c,[b,i,g],shade(t,.68),.85);line(c,[a,i,e],shade(t,.63),.75);
    c.restore();
  }
  function pool(c,t,x,y,z) {
    const [a,b,d,e]=quad(x+.015,y+.015,.97,z);
    const f=c.createLinearGradient(a[0],a[1],d[0],d[1]);f.addColorStop(0,shade(t,.16));f.addColorStop(1,t);
    poly(c,[a,b,d,e],f,'#071922ad',.55);
    line(c,[e,a,b],'#96ddd83b',.85);
  }
  function frost(c,x,y,col){
    const a=P(x+.06,y+.06,1),b=P(x+.94,y+.06,1),d=P(x+.94,y+.94,1),e=P(x+.06,y+.94,1);
    poly(c,[a,b,d,e],col,'#9bfbff',1.25);
    const k=P(x+.61,y+.4,1);
    poly(c,[a,k,e],'#beefff63');poly(c,[k,b,d],'#68d2ff7a');poly(c,[k,d,e],'#326296a9');
    line(c,[P(x+.20,y+.80,2),k,P(x+.9,y+.28,2)],'#edffffa8',.8);
    line(c,[P(x+.64,y+.85,2),P(x+.79,y+.56,2)],'#f1fffb78',.6);
  }
  function floor(c,x,y,s,t,p,r){
    if(t==='~'||t==='o'){
      slab(c,x+.01,y+.01,.98,-14,t==='~'?p[4]:'#070e1c',{base:-20});
      if(t==='~')pool(c,p[4],x,y,-12);
      return;
    }
    const v=n(x,y,s), col=mix(p[1],p[0],.28+v*.54);
    const A=P(x+.025,y+.025),B=P(x+.977,y+.025),D=P(x+.977,y+.977),E=P(x+.025,y+.977);
    const f=c.createLinearGradient(A[0],A[1],D[0],D[1]);f.addColorStop(0,shade(col,.16));f.addColorStop(1,shade(col,-.13));
    poly(c,[A,B,D,E],f,'#14202cc9',.85);
    if(t!=='I'&&t!=='=')texture(c,[A,B,D,E],x,y,.61);
    line(c,[E,A,B],shade(col,.32),.58);
    if(t==='I'){frost(c,x,y,'#387ca8');return;}
    if(t==='='){for(let i=0;i<4;i++){const k=.12+i*.19;poly(c,[P(x+.05,y+k,2),P(x+.95,y+k,2),P(x+.95,y+k+.14,2),P(x+.05,y+k+.14,2)],i%2?'#a57d56':'#8c694d','#392f2a',.58);}return;}
    for(let i=0;i<6;i++){
      const xx=x+.05+n(x,y,s+i*2)*.90, yy=y+.05+n(x,y,s+i*2+1)*.90;
      const a=P(xx,yy),b=P(Math.min(xx+.11,x+.97),yy+.036);line(c,[a,b],i%2===0?'#fdffff2a':'#07131d30',i%3===0?1.1:.6);
    }
    const north=r.tiles[y-1]?.[x];
    if(north && walls.includes(north))poly(c,[P(x+.02,y+.02),P(x+.98,y+.02),P(x+.98,y+.29),P(x+.02,y+.41)],'#05142954');
    if(t==='x' || v>.68&&!walls.includes(t)){
      const k=n(x,y,41)*.30-.10;
      line(c,[P(x+.03,y+.29+k),P(x+.31,y+.43+k),P(x+.49,y+.35+k),P(x+.68,y+.60+k),P(x+.93,y+.55+k)],t==='x'?'#1d1223':'#243337a2',t==='x'?1.5:.6);
      if(t==='x')line(c,[P(x+.49,y+.35+k),P(x+.39,y+.75+k),P(x+.52,y+.94+k)],'#1d1223',1.3);
    }
  }
  function cornice(c,r,p,ice) {
    const left=P(-.54,.6),right=P(11.43,.6),south=P(11.51,15.34,-5),sw=P(-.51,15.34,-5);
    poly(c,[[left[0]-2,left[1]+20],[right[0]+4,right[1]+20],[south[0]+10,south[1]+19],[sw[0]-11,sw[1]+19]],'#020811b7');
    poly(c,[left,right,south,sw],p[2],'#8ba69f80',1.2);
    for(let y=.4;y<15;y+=.97){
      for(const x of [-.49,10.96]){
        const s=.51,z=2+n(x,y,7)*5;
        slab(c,x,y,s,z,shade(p[1],.06),{base:-12});
        for(let i=0;i<2;i++)line(c,[P(x+.10,y+.15+i*.13,z),P(x+.42,y+.2+i*.13,z)],'#dceff43e',.6);
      }
    }
    for(let x=0;x<11;x++){
      slab(c,x+.035,14.91,.92,0,shade(p[1],-.1),{base:-19,trim:'#cfbc8590'});
      if(ice&&x%3===1){
        const a=P(x+.24,15.65,-4),b=P(x+.31,15.77,-25),d=P(x+.48,15.67,-4);
        poly(c,[a,b,d],'#85d5f688','#bffaff85',.75);
      }
    }
  }
  function frame(c,r,p,ice){
    const sky=c.createLinearGradient(0,0,W,H);sky.addColorStop(0,p[4]);sky.addColorStop(.58,'#142b3c');sky.addColorStop(1,'#09131f');
    c.fillStyle=sky;c.fillRect(0,0,W,H);
    if(vista.naturalWidth){
      const ow=vista.naturalHeight*W/H, start=Math.max(0,vista.naturalWidth-ow)*.72;
      c.save();c.globalAlpha=.42;c.drawImage(vista,start,0,ow,vista.naturalHeight,0,0,W,H);c.restore();
      const depth=c.createLinearGradient(0,0,0,H);
      depth.addColorStop(0,'#06152304');depth.addColorStop(.52,p[4]+'c9');depth.addColorStop(1,'#081622e8');
      c.fillStyle=depth;c.fillRect(0,0,W,H);
    }
    glow(c,290,98,230,p[3],.22,.68);
    for(let i=0;i<8;i++){
      const x=25+i*70;
      c.save();c.globalAlpha=vista.naturalWidth?.60:1;
      poly(c,[[x-65,450],[x-75,180],[x-33,59+n(i,2)*41],[x-8,43+n(i,1)*18],[x+17,88],[x+43,155],[x+54,420]],shade(p[2],-.23+n(1,i)*.32),null);c.restore();
      line(c,[[x-33,64+n(i,2)*41],[x-28,162],[x-9,270]],'#bee0ef20',1);
      if((ice||r.theme==='water')&&i%3===1){
        const a=[[x-20,28],[x-6,29],[x,80],[x+8,137],[x-2,190],[x-15,124],[x-20,66]];
        poly(c,a,p[3]+'46');
        line(c,[[x-16,38],[x-12,96],[x-2,153]],'#dcffff75',2);
        line(c,[[x-7,49],[x-4,106],[x+2,166]],'#7de9ff69',1.5);
      }
    }
    for(let i=0;i<75;i++){
      const x=12+n(i,5,3)*506,y=76+n(i,9,3)*420;
      ellipse(c,x,y,.7+n(i,3,7)*1.5,.4+i%3*.2,i%5===0?p[3]+'68':'#9bcade2f');
    }
    // Distant arched masonry embedded in the canyon.
    for(const x of [92,265,430]){
      c.save();c.globalAlpha=vista.naturalWidth?.73:1;c.translate(x,82);c.scale(x===265?1.05:.68,1);
      c.fillStyle=shade(p[2],-.20);c.beginPath();c.moveTo(-44,28);c.lineTo(-44,-22);c.quadraticCurveTo(-40,-63,0,-70);c.quadraticCurveTo(40,-63,44,-22);c.lineTo(44,28);c.closePath();c.fill();
      c.beginPath();c.moveTo(-27,20);c.lineTo(-27,-22);c.quadraticCurveTo(-26,-52,0,-58);c.quadraticCurveTo(26,-52,27,-22);c.lineTo(27,20);c.strokeStyle='#c9a77177';c.lineWidth=4;c.stroke();
      for(let j=0;j<7;j++){const a=Math.PI+j*Math.PI/6;line(c,[[Math.cos(a)*32,-22+Math.sin(a)*41],[Math.cos(a)*43,-22+Math.sin(a)*47]],'#aecbc24f',1);}
      glow(c,0,-12,49,p[3],.23);
      c.restore();
    }
  }
  function staticRoom(c,r,L,s,pref){
    const p=palettes[r.theme]||palettes.stone,ice=['ice','shrine','citadel'].includes(r.theme);
    frame(c,r,p,ice);
    cornice(c,r,p,ice);
    if(ice||r.theme==='water'||r.theme==='portal'){
      for(const [x,y,k] of [[-.26,2,1.4],[11.3,1.6,.96],[-.34,10.5,.7],[11.25,8.2,.9]]){
        const [px,py]=P(x,y,4);
        crystal(c,px,py,k,p[3],-.26);crystal(c,px+9,py+4,k*.65,p[3],.38);
      }
    }
    for(let y=0;y<L.H;y++)for(let x=0;x<L.W;x++) floor(c,x,y,s,r.tiles[y][x],p,r);
    for(let x=0;x<L.W;x++)if(r.tiles[0][x]!=='~')slab(c,x+.02,.02,.95,13,shade(p[1],-.06),{base:2,trim:'#d8bd838c'});
    for(const side of [-.22,10.78])for(const yy of [.22,14.12]){
      slab(c,side,yy,.46,15,shade(p[0],-.15),{base:-4,trim:'#d7bb80'});
    }
    // Reflected warm light on the walkable slabs around braziers.
    for(let y=0;y<L.H;y++)for(let x=0;x<L.W;x++)if(r.tiles[y][x]==='F'){
      const at=P(x+.5,y+.5);glow(c,at[0],at[1],63,'#ffaa4d',.25,.62);
    }
    const vig=c.createRadialGradient(265,286,155,265,286,345);vig.addColorStop(0,'#00000000');vig.addColorStop(1,'#070d187d');c.fillStyle=vig;c.fillRect(0,0,W,H);
  }
  function wall(c,x,y,t,p,r,ice){
    const tall=y===0?26:y===14?8:x===0||x===10?16:16+n(x,y,4)*10;
    const sc=shade(p[0],-.21+n(x,y,4)*.13);
    slab(c,x+.022,y+.032,.945,tall,sc,{base:0,trim:ice?'#c3e9f2ad':'#c3b9a2a3'});
    const near=y+.977;
    texture(c,quad(x+.031,y+.039,.925,tall+.1),x,y,.63);
    texture(c,[P(x+.03,near,tall-.7),P(x+.96,near,tall-.7),P(x+.96,near,.5),P(x+.03,near,.5)],x,y+4,.22);
    if(tall>12){
      const zz=tall*.44;
      line(c,[P(x+.024,y+.978,zz),P(x+.968,y+.978,zz)],'#13232d80',1);
      line(c,[P(x+.26,y+.978,zz),P(x+.26,y+.978,0)],'#102033a5',.7);
      line(c,[P(x+.70,y+.978,tall),P(x+.70,y+.978,zz)],'#172f3991',.8);
    }
    for(let j=0;j<4;j++){
      const x0=x+.091+n(x,y,j+7)*.78,y0=y+.13+n(x,y,j+11)*.72;
      line(c,[P(x0,y0,tall),P(x0+.08,y0+.05,tall)],j%2?'#dceff34c':'#101d234b',.72);
    }
    if(t==='X'){
      const a=[P(x+.17,y+.39,tall),P(x+.36,y+.49,tall),P(x+.50,y+.36,tall),P(x+.67,y+.64,tall),P(x+.89,y+.58,tall)];
      line(c,a,'#f3a761',2.2);line(c,[a[2],P(x+.44,y+.76,tall),P(x+.56,y+.90,tall)],'#ffd18b',1.15);
    }
    if(ice&&n(x,y,6)>.38){
      poly(c,[P(x+.03,y+.04,tall+.8),P(x+.95,y+.05,tall+.8),P(x+.85,y+.35,tall+.8),P(x+.63,y+.27,tall+.8),P(x+.4,y+.42,tall+.8),P(x+.09,y+.31,tall+.8)],'#d3eaf1b6');
      if(y!==14&&n(x,y,6)>.72)for(let k=0;k<2;k++){
        const d=.12+k*.25;
        poly(c,[P(x+d,y+.973,tall),P(x+d+.025,y+.98,tall-7),P(x+d+.075,y+.973,tall)],'#b1e6f9aa','#d9f7fe94',.48);
      }
    }
    return tall;
  }
  function flame(c,x,y,z,now,reduced){
    const [a,b]=P(x,y,z+6);const f=reduced?.7:.7+.20*Math.sin(now/87+x*5)+.1*Math.sin(now/117+y*8);
    slab(c,x-.16,y-.16,.32,z+4,'#615348',{base:z,trim:'#efd18c'});
    ellipse(c,a,b,6.6,2.4,'#faac4d','#ffdc7f',1);
    glow(c,a,b-5,24,'#ffb33f',.41*f);
    const g=c.createLinearGradient(a,b-20,a,b+1);g.addColorStop(0,'#fff0bd');g.addColorStop(.43,'#ffc450');g.addColorStop(1,'#f6682c');
    c.fillStyle=g;c.beginPath();c.moveTo(a-4.9,b+.3);c.bezierCurveTo(a-8,b-8,a+1,b-14,a+.4,b-20*f);c.bezierCurveTo(a+3,b-10,a+9,b-11,a+5,b+.3);c.fill();
    c.fillStyle='#fffae3';c.beginPath();c.moveTo(a-2.8,b);c.quadraticCurveTo(a-2,b-6,a+1.6,b-10*f);c.quadraticCurveTo(a+4,b-2,a+2.5,b);c.fill();
  }
  function gate(c,x,y,t,r,p){
    const open=t==='G'&&r.open, y0=y+.46;
    const lx=x+.13,rx=x+.87;
    const a=P(lx,y0,1),b=P(lx,y0,33),d=P(rx,y0,33),e=P(rx,y0,1),m=P(x+.50,y0,45);
    poly(c,[a,b,m,d,e],open?'#78f3b92b':'#082232',null);
    if(!open){
      for(let i=0;i<5;i++){
        const xx=x+.27+i*.115, h=32+(2-Math.abs(i-2))*2;
        line(c,[P(xx,y0,2),P(xx,y0,h)],i%2?'#bc9865':'#e2cc9c',1.45);
      }
      line(c,[P(x+.18,y0,13),P(x+.82,y0,13)],'#d5ac70',2);
    }else{
      const k=P(x+.5,y0,2);glow(c,k[0],k[1],20,'#9effca',.33,.46);
    }
    line(c,[a,b,m,d,e],shade(p[1],-.46),8.4);
    line(c,[a,b,m,d,e],shade(p[0],.16),6);
    line(c,[a,b,m,d,e],open?'#a7fce3':'#ecc88a',1.8);
    const eye=P(x+.50,y0,40);
    poly(c,[[eye[0],eye[1]-4],[eye[0]+3.5,eye[1]],[eye[0],eye[1]+4],[eye[0]-3.5,eye[1]]],open?'#b4ffe1':'#fbda9a','#3d372a',.7);
  }
  function mark(c,x,y,t,r,p,L,now,pref){
    const a=P(x+.5,y+.5,1);
    const ring=(col,rad=12)=>ellipse(c,a[0],a[1],rad,rad*.50,col+'26',col,1.4);
    if(t==='P'){
      const has=L.blockAt(r,x,y),col=has?'#a5ffc4':'#ffd489';
      slab(c,x+.14,y+.14,.72,3,has?'#526f57':'#9b7c55',{trim:col});rune(c,x+.5,y+.5,.25,col,4);
    }else if(L.ARROW_DIR[t]){
      const [dx,dy]=L.DIRS[L.ARROW_DIR[t]], x0=x+.5,y0=y+.5;
      const tip=P(x0+dx*.29,y0+dy*.29,2), from=P(x0-dx*.29,y0-dy*.29,2);
      ring('#bbefda');line(c,[from,tip],'#e8ffef',2);
      line(c,[P(x0+dx*.04-dy*.19,y0+dy*.04+dx*.19,2),tip,P(x0+dx*.04+dy*.19,y0+dy*.04-dx*.19,2)],'#e8ffef',1.7);
    }else if('pqu'.includes(t)){
      const i='pqu'.indexOf(t),col=['#7ddffb','#c4a4ff','#ffd26e'][i],k=pref.reducedMotion?0:Math.sin(now/420+i);
      ring(col,12+k*.8);glow(c,a[0],a[1],20,col,.27,.54);rune(c,x+.5,y+.5,.18,col,2);
      if(pref.colorblind){c.fillStyle='#ffffff';c.textAlign='center';c.font='700 10px sans-serif';c.fillText(String(i+1),a[0],a[1]+3);}
    }else if('rb'.includes(t)){
      const col=t==='r'?COL[2]:COL[1],is=(t==='r')===(r.toggle===0);
      if(is){slab(c,x+.13,y+.13,.74,12,shade(col,-.37),{trim:col});rune(c,x+.5,y+.5,.22,col,13);}
      else{ring(col);rune(c,x+.5,y+.5,.21,col,2);}
      if(pref.colorblind){c.fillStyle='#fff';c.textAlign='center';c.font='700 10px sans-serif';c.fillText(t==='r'?'▲':'●',a[0],a[1]+2-(is?12:0));}
    }else if(t==='t'||'1234'.includes(t)){
      const col=t==='t'?(r.toggle?COL[2]:COL[1]):COL[Number(t)];
      slab(c,x+.21,y+.19,.58,8,shade(col,-.49),{trim:col});rune(c,x+.5,y+.5,.19,col,9);
      if(pref.colorblind||t!=='t'){c.fillStyle='#ffffff';c.textAlign='center';c.font='700 10px sans-serif';c.fillText(t==='t'?'◇':t,a[0],a[1]-5);}
    }else if(t==='m'){
      slab(c,x+.25,y+.24,.51,12,'#8d8a76',{trim:'#e2c89b'});const [sx,sy]=P(x+.5,y+.47,13);
      c.fillStyle='#e7e0b1';c.textAlign='center';c.font='700 12px Georgia';c.fillText('≡',sx,sy+4);
    }else if(t==='/'||t==='\\'||L.EMIT_DIR[t]||t==='*'){
      const lit=r.litReceivers.includes(x+','+y),col=t==='*'&&!lit?'#aebccc':'#ffdd8f';
      slab(c,x+.19,y+.18,.62,5,'#615b55',{trim:'#c7ac75'});
      const [sx,sy]=P(x+.5,y+.5,10);
      if(t==='/'||t==='\\'){
        const d=t==='/'?1:-1;c.save();c.translate(sx,sy-7);c.rotate(d*.61);
        ellipse(c,0,0,5.5,13,'#c38b54','#ffdd8b',1.4);
        const g=c.createLinearGradient(-5,-10,5,10);g.addColorStop(0,'#e1fff1');g.addColorStop(.46,'#91d5f0');g.addColorStop(.54,'#548cbd');g.addColorStop(1,'#a8defa');
        ellipse(c,0,0,4.2,11.4,g,'#f6fff4',.7);c.restore();
        line(c,[P(x+.5-d*.16,y+.65,6),P(x+.5+d*.16,y+.35,6)],'#eaffef',.85);
      }else{
        ellipse(c,sx,sy-4,7,7,shade(col,-.35),col,1.5);if(t!=='*'||lit)glow(c,sx,sy-4,17,'#ffce6b',.35);
        if(L.EMIT_DIR[t]){c.fillStyle='#131b2b';c.textAlign='center';c.font='700 11px sans-serif';c.fillText({'^':'↑','v':'↓','<':'‹','>':'›'}[t],sx,sy+.1);}
        else{ellipse(c,sx,sy-4,2.5,2.5,lit?'#fffbd7':'#41546a');}
      }
    }else if(t==='~'){
      if(pref.reducedMotion)return;
      const s=.53+Math.sin(now/440+x*.7+y)*.14;
      const b=P(x+.32,y+s,-11),d=P(x+.77,y+s,-11);
      line(c,[b,[b[0]+(d[0]-b[0])*.48,b[1]-1.7],d],p[3]+'6a',1);
    }
  }
  function block(c,x,y,col,plate=false){
    const t=plate?'#adffc9':'#e8c994',s=.75,h=18.5;
    const [px,py]=P(x+.58,y+.74,-1);ellipse(c,px,py,16,6.4,'#080e1691');
    slab(c,x+.12,y+.12,s,h,col,{base:1.2,trim:t});
    const v=y+.873;
    line(c,[P(x+.13,v,h-3),P(x+.86,v,h-3)],t+'6a',1);
    poly(c,[P(x+.23,v,9.3),P(x+.495,v,15.4),P(x+.76,v,9.3),P(x+.495,v,3.8)],shade(col,-.36),t,1);
    poly(c,[P(x+.37,v,9.3),P(x+.495,v,12.4),P(x+.62,v,9.3),P(x+.495,v,6.2)],plate?'#62caaa':shade(col,.28),t+'b0',.7);
    rune(c,x+.495,y+.495,.23,t,h+.2);
  }
  function item(c,i,now,pref,p){
    const x=i.x+.5,y=i.y+.5,bob=pref.reducedMotion?0:Math.sin(now/285+i.x)*2.0,[sx,sy]=P(x,y,8+bob);
    const g=P(x,y+.09,0);ellipse(c,g[0],g[1],9.5,3.4,'#0b14268c');
    if(i.t==='c'||i.t==='j'){
      if(i.t==='c'){slab(c,x-.34,y-.34,.68,5,'#736d5f',{trim:'#f3d09a'});rune(c,x,y,.24,'#ebd4ad',5.8);}
      crystal(c,sx,sy-1,i.t==='c'?.91:.55,p[3],i.t==='j'?.20:0);return;
    }
    if(i.t==='R'){
      glow(c,sx,sy-4,18,'#ffcf70',.44);poly(c,[[sx-5,sy+5],[sx+5,sy+5],[sx+3,sy],[sx+7,sy-7],[sx-7,sy-7],[sx-3,sy]],'#d5a354','#ffe1a0',1.25);ellipse(c,sx,sy-7,6,2.4,'#f9d48b');return;
    }
    if(i.t==='k'){
      glow(c,sx,sy,19,'#ffcf70',.3);ellipse(c,sx-4,sy-3,4.9,4.9,'#846038','#ffdd8d',2.4);line(c,[[sx-1,sy],[sx+8,sy+8],[sx+11,sy+5]],'#ffd477',2.5);
    }else if(i.t==='M'){
      ellipse(c,sx,sy,6.9,7,'#25303e','#d1ab71',1.2);ellipse(c,sx-2,sy-2,2,2,'#a1b9cc9d');line(c,[[sx+2,sy-6],[sx+7,sy-10]],'#ffce72',1.55);ellipse(c,sx+8,sy-11,1.6,1.6,'#ffe79d');
    }else if(i.t==='w'){
      poly(c,[[sx-5,sy+6],[sx+8,sy-13],[sx+10,sy-6],[sx-1,sy+8]],'#d5f3fd','#ffffff',.85);line(c,[[sx-7,sy+1],[sx+1,sy+8]],'#ffd27a',2.2);line(c,[[sx-3,sy+6],[sx-7,sy+12]],'#ad7156',2.35);
    }
  }
  function hero(c,x,y,face,now,walk,hurt,reduce,slash){
    const [a,b]=P(x+.5,y+.60);const d=(face==='left'?-1:face==='right'?1:0), rear=face==='up';
    const step=reduce?0:walk*Math.sin(now/60),z=Math.abs(step)*2.5;
    ellipse(c,a,b+1,13.2,5.6,'#080d18a8');
    c.save();c.translate(a,b-z);if(hurt)c.globalAlpha=.46;
    let v=c.createLinearGradient(-13,-20,11,0);v.addColorStop(0,'#ef835c');v.addColorStop(.42,'#992f37');v.addColorStop(1,'#451e2d');
    poly(c,[[-7,-18],[5,-19],[10,-5],[6,-3],[-1,-5],[-10,-2],[-8,-10]],v,'#4e202c',.9);
    line(c,[[-5+step*1.6,-7],[-5+step*3.1,-.8]],'#312430',4);line(c,[[4-step*1.6,-7],[5-step*3.1,-1.3]],'#29222e',4);
    line(c,[[-8,-7],[-4,-6],[2,-7],[8,-6]],'#d2a15f',1.05);
    if(rear||d!==0){
      poly(c,[[-9-d*1.2,-17],[-3-d*1.2,-18],[1-d*2,-10],[-3-d*2,-6],[-9-d*2,-9]],'#806446','#3b3030',1.15);
      line(c,[[-8-d,-14],[-4-d,-10],[-1-d,-11]],'#dcc38b',1);
    }
    const hood=c.createLinearGradient(-10,-32,7,-17);hood.addColorStop(0,'#fa8579');hood.addColorStop(.54,'#b73a4e');hood.addColorStop(1,'#552337');
    c.fillStyle=hood;c.strokeStyle='#551f31';c.lineWidth=1.1;c.beginPath();c.moveTo(-9,-16);c.bezierCurveTo(-13,-25,-6,-32,3,-32);c.bezierCurveTo(10,-32,14,-23,10,-16);c.quadraticCurveTo(2,-13,-9,-16);c.fill();c.stroke();
    if(!rear){
      const e=d*3;ellipse(c,e,-20,5.9,5.5,'#f7c691','#6a3641',1.05);line(c,[[e-4,-23],[e,-24],[e+4,-23]],'#ffe0a6',1);ellipse(c,e-1.6+d,-20,1,1.15,'#2d1927');ellipse(c,e+1.9+d,-20,1,1.15,'#2d1927');
    }else{line(c,[[-5,-29],[1,-28],[5,-30]],'#ffb09c',.9);}
    line(c,[[8,-15],[11,-11],[13,-13]],'#f0b77a',2.9);
    if(slash){const k=d||1;line(c,[[k*10,-24],[k*22,-18],[k*26,-10],[k*15,-5]],'#7af2ff86',5);line(c,[[k*10,-24],[k*22,-18],[k*26,-10]],'#ffffff',1.8);}
    c.restore();
  }
  function foe(c,e,now,reduce){
    const [x,y]=P(e.x+.5,e.y+.58);const up=reduce?0:Math.abs(Math.sin(now/172+e.y))*2.4;
    ellipse(c,x,y,11.4,4.6,'#091426a3');
    poly(c,[[x-9,y-up-4],[x-12,y-up-11],[x-5,y-up-18],[x+4,y-up-18],[x+11,y-up-11],[x+9,y-up-3]],'#854753','#e8907c',1.2);
    poly(c,[[x-4,y-up-12],[x+2,y-up-16],[x+8,y-up-10],[x+3,y-up-7]],'#a76c64');
    ellipse(c,x-4,y-up-9,1.9,1.3,'#ffcf9c');ellipse(c,x+3,y-up-9,1.9,1.3,'#ffcf9c');
  }
  function boss(c,b,p,now,reduce,chapter){
    if(!b.active||b.defeated)return;
    const [x,y]=P(b.x+.5,b.y+.72), a=reduce?0:Math.sin(now/220)*1.8;
    const col=b.color||p[3];
    ellipse(c,x,y,31,9,'#06101ca9');
    c.save();c.translate(x,y-a);
    const f=(pts,z='#41586e')=>poly(c,pts,z,'#122836',1.2);
    f([[-20,-30],[-13,-31],[-6,-14],[-8,1],[-24,1],[-26,-7]],'#486980');
    f([[8,-28],[17,-27],[26,-7],[21,1],[9,0],[6,-12]],'#506f83');
    f([[-25,-49],[-12,-59],[8,-59],[24,-46],[16,-23],[-3,-17],[-20,-27]],'#59758b');
    f([[-26,-47],[-14,-37],[-20,-26],[-31,-21],[-40,-25],[-41,-35]],'#3a5369');
    f([[20,-48],[34,-44],[42,-31],[35,-24],[25,-28],[18,-38]],'#476679');
    f([[-16,-48],[-4,-55],[13,-45],[11,-30],[-2,-23],[-15,-31]],'#7694a5');
    if(chapter===3||chapter===7||chapter===10) {
      poly(c,[[-21,-42],[-21,-60],[-8,-75],[12,-73],[22,-59],[22,-45]],col+'55',col+'bd',1.25);
    }else if(chapter===4||chapter===9){
      f([[-29,-49],[-26,-65],[-14,-57],[-10,-47]],'#777591');
      f([[11,-48],[17,-58],[29,-66],[29,-49]],'#6b6d91');
    }else if(chapter===2||chapter===8){
      f([[-38,-30],[-48,-41],[-36,-52],[-28,-36]],shade(col,-.49));
      f([[32,-30],[45,-53],[49,-40],[37,-30]],shade(col,-.44));
    }
    f([[-13,-55],[-10,-65],[0,-73],[13,-65],[13,-55],[4,-48],[-7,-48]],'#354e68');
    f([[-10,-64],[0,-71],[12,-64],[6,-60],[-6,-60]],'#8eaac0');
    crystal(c,-26,-38,.65,col,-.42);crystal(c,26,-37,.73,col,.39);crystal(c,-11,-56,.56,col,-.32);crystal(c,10,-56,.54,col,.23);
    crystal(c,-1,-30,.55,col,0);
    glow(c,0,-57,16,col,.48);line(c,[[-7,-58],[-2,-56]],'#c5ffff',2.3);line(c,[[3,-56],[8,-58]],'#c5ffff',2.3);
    if(b.shield){ellipse(c,0,-28,43,33,col+'16',col+'85',1.25);line(c,[[-33,-48],[-23,-56],[-10,-59]],col+'ba',1.6);}
    c.restore();
  }
  function beams(c,r,p){
    if(!r.beams?.length)return;
    for(const s of r.beams){
      const a=P(s.x1+.5,s.y1+.5,14),b=P(s.x2+.5,s.y2+.5,14);
      line(c,[a,b],'#ffb02846',10.2);line(c,[a,b],'#ffd367a8',5.5);line(c,[a,b],'#fff4c4',2.1);
    }
  }
  const cache=document.createElement('canvas'), cc=cache.getContext('2d');
  const ledges=[];let sig='';
  function bakeWalls(r,p,ice,ratio){
    for(let y=0;y<r.tiles.length;y++){
      const row=r.tiles[y];let layer=ledges[y];
      if(!layer){const canvas=document.createElement('canvas');layer=ledges[y]={canvas,ctx:canvas.getContext('2d')};}
      const top=Math.max(0,Math.floor(P(0,y)[1]-47)), bot=Math.min(H,Math.ceil(P(11,y+1)[1]+2));
      if(bot<=top||!row.some(t=>walls.includes(t))){layer.active=false;continue;}
      layer.active=true;layer.top=top;layer.height=bot-top;
      const {canvas,ctx}=layer;canvas.width=Math.ceil(W*ratio);canvas.height=Math.ceil(layer.height*ratio);
      ctx.setTransform(canvas.width/W,0,0,canvas.height/layer.height,0,-top*canvas.height/layer.height);
      layer.lights=[];
      row.forEach((t,x)=>{
        if(walls.includes(t)){
          const z=wall(ctx,x,y,t,p,r,ice);
          if(t==='F')layer.lights.push([x+.5,y+.5,z]);
        }
      });
    }
  }
  function draw(c,r,w,L,o){
    const {now,pref,pv,blocks,ratio}=o;
    const p=palettes[r.theme]||palettes.stone,ice=['ice','shrine','citadel'].includes(r.theme);
    const key=[r.id,r.theme,ratio,texVersion,r.tiles.map(row=>row.join('')).join('')].join('|');
    if(sig!==key){
      sig=key;cache.width=Math.round(W*ratio);cache.height=Math.round(H*ratio);
      cc.setTransform(cache.width/W,0,0,cache.height/H,0,0);
      staticRoom(cc,r,L,19+(r.num||1),pref);
      bakeWalls(r,p,ice,ratio);
    }
    c.drawImage(cache,0,0,W,H);
    const entities=[];
    for(let y=0;y<L.H;y++)for(let x=0;x<L.W;x++){
      const t=r.tiles[y][x];
      if(t==='D'||t==='G'){
        entities.push({depth:y+.50,draw:()=>gate(c,x,y,t,r,p)});
      }else if(t==='m'||t==='t'||t==='/'||t==='\\'||L.EMIT_DIR[t]||t==='*'||t==='r'||t==='b'||'1234'.includes(t)){
        entities.push({depth:y+.52,draw:()=>mark(c,x,y,t,r,p,L,now,pref)});
      }else if(t==='P'||t==='~'||'pqu'.includes(t)||L.ARROW_DIR[t]){
        mark(c,x,y,t,r,p,L,now,pref);
      }
    }
    ledges.forEach((a,y)=>{
      if(!a.active)return;
      entities.push({depth:y+.88,draw:()=>{
        c.drawImage(a.canvas,0,a.top,W,a.height);
        for(const [x,y,z] of a.lights)flame(c,x,y,z,now,pref.reducedMotion);
      }});
    });
    if(r.boss?.attackPhase==='warn'||r.boss?.attackPhase==='strike'){
      for(const z of r.boss.attackZones){
        const a=P(z.x+.5,z.y+.5,2),v=r.boss.attackPhase==='strike';
        poly(c,quad(z.x+.03,z.y+.03,.94,1),v?'#ff8b777d':'#ed535457',v?'#ffe9b8':'#ffb299',1.6);
        ellipse(c,a[0],a[1],11.5,6.3,null,'#ffc3a0c9',1.1);
      }
    }
    beams(c,r,p);
    r.items.forEach(i=>entities.push({depth:i.y+.52,draw:()=>item(c,i,now,pref,p)}));
    r.blocks.forEach((b,i)=>{const q=blocks[i]||b;entities.push({depth:q.y+.75,draw:()=>block(c,q.x,q.y,shade(p[0],.11),r.tiles[b.y][b.x]==='P')});});
    r.enemies.forEach(e=>{if(e.alive)entities.push({depth:e.y+.61,draw:()=>foe(c,e,now,pref.reducedMotion)});});
    if(r.boss)entities.push({depth:r.boss.y+.72,draw:()=>boss(c,r.boss,p,now,pref.reducedMotion,r.chapter)});
    const aim=L.findInteractable(w);
    if(aim && Number.isFinite(aim.x) && Number.isFinite(aim.y)){
      const [x,y]=P(aim.x+.5,aim.y+.5,3);ellipse(c,x,y,12,5,null,'#d7ffe9d0',1.05);
    }
    if(o.tap && now-o.tap.t<240){
      const a=1-(now-o.tap.t)/240,[x,y]=P(o.tap.x+.5,o.tap.y+.5,2);
      const alpha=Math.round(a*190).toString(16).padStart(2,'0');
      ellipse(c,x,y,10+10*(1-a),5+5*(1-a),null,'#9af0ff'+alpha,1.6);
    }
    entities.push({depth:pv.y+.64,draw:()=>hero(c,pv.x,pv.y,w.face,now,Math.min(1,Math.hypot(w.px-pv.x,w.py-pv.y)*3.2),o.hurt,pref.reducedMotion,o.slash)});
    entities.sort((a,b)=>a.depth-b.depth);for(const q of entities)q.draw();
    if(!pref.reducedMotion){
      for(let i=0;i<22;i++){
        const x=(n(i,1)*W+now*(.004+i%4*.001))%W,y=(H+n(i,2)*H-now*(.007+i%3*.003)%H)%H;
        ellipse(c,x,y,.55+i%3*.29,.49+i%3*.24,i%4===0?p[3]+'b0':'#ddefff62');
      }
    }
    for(const q of o.shockwaves||[]){
      const k=(now-q.t0)/q.dur;
      if(k<0||k>=1)continue;
      const a=P(q.x/32,q.y/32,1),rad=q.r0+(q.r1-q.r0)*k;
      const str=q.color+Math.round(150*(1-k)).toString(16).padStart(2,'0');
      ellipse(c,a[0],a[1],rad,rad*.48,null,str,1.3);
    }
    for(const q of o.particles){
      const a=q.life/q.maxLife,[x,y]=P(q.x/32,q.y/32,9);
      if(a<=0)continue;c.globalAlpha=a;ellipse(c,x,y,q.size*.54,q.size*.54,q.color);c.globalAlpha=1;
    }
    for(const q of o.floaters){
      if(now>q.end)continue;
      if(Number.isFinite(q.x)&&Number.isFinite(q.y)&&Number.isFinite(q.t0)){
        const k=(now-q.t0)/(q.dur||820);if(k>1)continue;
        const a=P(q.x/32,q.y/32,14+k*11);c.globalAlpha=1-Math.max(0,k)*.8;
        c.fillStyle=q.color||'#fff1ab';c.font='700 12px system-ui';c.textAlign='center';c.fillText(q.text,a[0],a[1]);c.globalAlpha=1;
      }
    }
  }
  window.CrystalDiorama={width:W,height:H,project:P,pick,draw};
})();
