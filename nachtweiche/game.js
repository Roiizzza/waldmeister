(() => {
  'use strict';
  const E=NightRail, levels=NIGHT_LEVELS.map(E.compile), $=id=>document.getElementById(id);
  const c=[{n:'Gelb',s:'G',col:'#f7c96e'},{n:'Blau',s:'B',col:'#85d7ff'},{n:'Violett',s:'V',col:'#d6a5ff'},{n:'Grün',s:'N',col:'#9debbc'}];
  const dirs={N:'Nord',E:'Ost',S:'Süd',W:'West'}, arrows={N:'↑',E:'→',S:'↓',W:'←'};
  const KEY='nachtweiche:v1', C=42, pad=26, svgNS='http://www.w3.org/2000/svg';
  const board=$('board'),port=$('viewport'),modal=$('levels'),hud=$('hud-menu'),hudToggle=$('hud-toggle');
  const stopMsg={
    crossing:'Gleiskonflikt: Zwei Züge sind gleichzeitig am selben Feld.',
    headon:'Frontaler Gleiskonflikt: Zwei Züge fahren auf demselben Abschnitt gegeneinander.',
    wrong:'Falscher Bahnsteig. Der Zug muss zu seinem eigenen Buchstaben.',
    switch:'Falsche Weiche. Dieser Zug kommt von einem abgesperrten Ast.',
    buffer:'Sackgasse. Eine Weiche lenkt den Zug nicht zu seinem Ziel.',
    loop:'Die Züge erreichen ihre Ziele mit diesem Plan nicht.'
  };
  let saved={},index=0,level,plan,undo=[],run=null,frame=0,playing=false,timer=null,zoom=0,trainNodes=[],switchNodes=[],crashNode,routeLayer,departNodes=[],routePick=-1,ac,sound=false;
  try {saved=JSON.parse(localStorage.getItem(KEY)||'{}')||{};}catch{}
  const best=saved.best&&typeof saved.best==='object'?saved.best:{};
  const plans=saved.plans&&typeof saved.plans==='object'?saved.plans:{};
  sound=saved.sound===true;
  function save(){try{localStorage.setItem(KEY,JSON.stringify({best,plans,index,sound}));}catch{}}
  function ping(f,t=.10){
    if(!sound)return;
    try{ac??=new (window.AudioContext||window.webkitAudioContext)();if(ac.state==='suspended')ac.resume().catch(()=>{});
      const o=ac.createOscillator(),g=ac.createGain(),now=ac.currentTime;
      o.type='sine';o.frequency.value=f;g.gain.setValueAtTime(.052,now);g.gain.exponentialRampToValueAtTime(.0001,now+t);
      o.connect(g);g.connect(ac.destination);o.start(now);o.stop(now+t);
    }catch{}
  }
  function el(name,attrs={},text){
    const n=document.createElementNS(svgNS,name);
    for(const [k,v] of Object.entries(attrs))n.setAttribute(k,v);
    if(text!==undefined)n.textContent=text;
    return n;
  }
  function point(k){const [x,y]=E.xy(k);return [pad+x*C,pad+y*C];}
  function line(a,b,stroke,w,more={}){return el('line',{x1:a[0],x2:b[0],y1:a[1],y2:b[1],stroke,'stroke-width':w,'stroke-linecap':'round',...more});}
  function circle(x,y,r,fill,stroke,w=1){return el('circle',{cx:x,cy:y,r,fill,stroke,'stroke-width':w});}
  function rect(x,y,w,h,fill,stroke='#0000',r=1){return el('rect',{x,y,width:w,height:h,fill,stroke,rx:r});}
  function textAt(x,y,v,col,size=12){return el('text',{x,y,fill:col,'font-size':size,'text-anchor':'middle','dominant-baseline':'central','font-family':'system-ui,sans-serif','font-weight':'850','pointer-events':'none'},v);}
  function railEdge(a,b,g){
    const horizon=a[1]===b[1], dx=(b[0]-a[0])/C,dy=(b[1]-a[1])/C;
    g.append(line(a,b,'#101722',16),line(a,b,'#333b4f',13));
    for(let i=5;i<C;i+=7){
      const x=a[0]+dx*i,y=a[1]+dy*i;
      g.append(line([x-(horizon?0:6),y-(horizon?6:0)],[x+(horizon?0:6),y+(horizon?6:0)],'#807064',2));
    }
    for(const o of [-3.1,3.1]){
      g.append(line([a[0]+(horizon?0:o),a[1]+(horizon?o:0)],[b[0]+(horizon?0:o),b[1]+(horizon?o:0)],'#b9bed0',1.65));
    }
  }
  function decor(g,w,h){
    const cols=['#18232b','#202c32','#253044','#24293b'];
    for(let y=0;y<level.h;y++)for(let x=0;x<level.w;x++){
      const n=(x*4349+y*6151+x*y*733+index*127)%53,k=E.key(x,y);
      if(level.net.has(k)||n>21)continue;
      const [a,b]=point(k);
      if(n%7===0){
        g.append(rect(a-12,b-9,24,18,'#25283c','#39445c',3),rect(a-9,b-11,19,15,'#354159','#43516a',2));
        for(let i=0;i<3;i++)g.append(rect(a-6+5*i,b-7,2,2,i===n%3?'#dca370':'#54627b'));
      }else if(n%3===0){
        g.append(circle(a,b,9,'#162c33','#1d373b'),circle(a-3,b+1,5.3,'#234144','#233e42'),circle(a+3,b-3,4.2,'#29474a','#253f43'));
      }else{
        g.append(rect(a-11,b-6,21,12,cols[n%4],'#29354a',3));
        if(n%5===0)g.append(circle(a,b,1.3,'#8296a3','#0000'));
      }
    }
    g.append(textAt(w-29,h-12,'N ↑','#7888a3',8));
  }
  function switchGlow(node,sw,mode){
    const [x,y]=point(E.key(...sw.at));
    node.paths.replaceChildren();
    for(const s of sw.modes[mode]){
      const [a,b]=[...s].map(d=>E.D[d]);const p1=[x+a[0]*15,y+a[1]*15],p2=[x+b[0]*15,y+b[1]*15];
      node.paths.append(el('path',{d:'M'+p1.join(' ')+' Q'+x+' '+y+' '+p2.join(' '),fill:'none',stroke:'#ffcc76','stroke-width':4.8,'stroke-linecap':'round'}));
    }
    const label='Weiche '+(sw.i+1)+', '+sw.modes[mode].map(s=>[...s].map(d=>dirs[d]).join(' und ')).join(', ');
    node.target.setAttribute('aria-label',label);
  }
  function setupBoard(){
    const w=2*pad+(level.w-1)*C,h=2*pad+(level.h-1)*C;
    board.setAttribute('viewBox','0 0 '+w+' '+h);board.replaceChildren();trainNodes=[];switchNodes=[];departNodes=[];
    const defs=el('defs');
    const gr=el('radialGradient',{id:'ground',cx:'50%',cy:'46%',r:'69%'});gr.append(el('stop',{offset:'0%','stop-color':'#26334a'}),el('stop',{offset:'100%','stop-color':'#131c2b'}));
    const grid=el('pattern',{id:'survey',width:C,height:C,patternUnits:'userSpaceOnUse',x:pad,y:pad});grid.append(el('path',{d:'M 0 42 V 0 H 42',fill:'none',stroke:'#859ab0','stroke-opacity':'.11','stroke-width':1}));defs.append(gr,grid);
    board.append(defs,rect(0,0,w,h,'url(#ground)'),rect(0,0,w,h,'url(#survey)'));
    const decorations=el('g',{'aria-hidden':'true'});decor(decorations,w,h);board.append(decorations);
    const rails=el('g',{'aria-hidden':'true'});
    for(const [k,ports] of level.net)for(const d of ports)if(d==='E'||d==='S')railEdge(point(k),point(E.offset(k,d)),rails);
    board.append(rails);routeLayer=el('g',{'pointer-events':'none','aria-hidden':'true'});board.append(routeLayer);
    for(const [k,ports] of level.net){
      const [x,y]=point(k);
      if(ports.size===4&&!level.turn.has(k)){
        const bridge=level.bridges.has(k);
        board.append(rect(x-10,y-10,20,20,bridge?'#26495c':'#394154',bridge?'#77dbec':'#717994',bridge?5:3));
        for(const o of [-3.2,3.2])board.append(line([x-9,y+o],[x+9,y+o],bridge?'#a6edf3':'#d8dced',1.36),line([x+o,y-9],[x+o,y+9],bridge?'#6699a8':'#d8dced',1.36));
      }
      if(ports.size===1&&!level.starts.has(k)&&!level.ends.has(k)){
        board.append(rect(x-7,y-7,14,14,'#5e3b46','#bb6976',2),line([x-4,y],[x+4,y],'#ffb0ac',2));
      }
    }
    for(const [k,t] of level.stops){
      const [x,y]=point(k);
      board.append(rect(x+7,y-15,20,14,'#392b28','#f8b773',5),textAt(x+17,y-8,'+'+t,'#ffd9a6',10));
    }
    for(const t of level.trains){
      const col=c[t.id], [x,y]=point(t.start),[u,v]=point(t.goal);
      const depart=el('g',{class:'depart',role:'button',tabindex:'0','data-train':t.id});
      const ring=circle(x,y,15,col.col+'28',col.col,2);ring.setAttribute('class','depart-ring');
      const badge=rect(x-13,y-25,26,12,'#151c2d',col.col,4), number=textAt(x,y-19,'+0',col.col,8.5);
      const note=el('title',{},'Abfahrt von '+col.n+' einstellen');
      depart.append(note,ring,badge,number);
      const open=()=>{setHUD(true);trainCards[t.id].label.focus();};
      depart.addEventListener('click',open);
      depart.addEventListener('keydown',e=>{if(e.key===' '||e.key==='Enter'){e.preventDefault();open();}});
      departNodes.push({depart,number});
      board.append(depart,circle(u,v,14,col.col+'31',col.col,2),rect(u-8,v-8,16,16,'#111a2a',col.col,4),textAt(u,v,col.s,col.col,11));
    }
    for(const raw of level.switches){
      const i=switchNodes.length,sw={...raw,i},[x,y]=point(E.key(...sw.at));
      const b=el('g',{class:'lever',role:'button',tabindex:'0','data-switch':i}); 
      b.append(circle(x,y,16,'#182439d9','#aa8450',1.5));
      b.firstChild.setAttribute('class','lever-ring');
      const p=el('g',{'pointer-events':'none'});b.append(p);
      b.append(rect(x+8,y-22,15,13,'#392e39','#f6c26b',4),textAt(x+15.5,y-15.5,i+1,'#ffe1a3',9));
      b.addEventListener('click',()=>toggle(i));
      b.addEventListener('keydown',e=>{if(e.key===' '||e.key==='Enter'){e.preventDefault();toggle(i);}});
      board.append(b);switchNodes.push({target:b,paths:p,sw});
    }
    crashNode=el('g',{'pointer-events':'none'});
    for(const t of level.trains){
      const a=el('g',{'aria-hidden':'true','pointer-events':'none'}), body=el('g');
      const col=c[t.id];
      body.append(rect(-12,-7,26,14,'#0e1828',col.col,4),rect(-11,-5.7,23,11,col.col,'#0000',3),
        rect(4,-4.7,7,9.3,'#344260','#0000',2),circle(12,-3,1.5,'white','#0000'),circle(12,3,1.5,'white','#0000'),rect(-10,-3.3,4.4,6.6,'#110e2d55','#0000',2));
      a.append(body,textAt(-2,0,col.s,'#22243a',9));board.append(a);trainNodes.push({a,body});
    }
    board.append(crashNode);
  }
  function instantiate(i){
    cancel();
    index=i;level=levels[i];const initial=E.defaultPlan(level),p=plans[i];
    plan={modes:initial.modes.map((m,j)=>Number.isInteger(p?.modes?.[j])&&p.modes[j]>=0&&p.modes[j]<level.switches[j].modes.length?p.modes[j]:m),
      delays:initial.delays.map((d,j)=>level.trains[j].canDelay&&Number.isInteger(p?.delays?.[j])?Math.min(level.limits,Math.max(0,p.delays[j])):d)};
    undo=[];run=null;frame=0;zoom=0;routePick=-1;
    $('sector').textContent=level.area+' · '+String(i+1).padStart(2,'0')+' / '+levels.length;
    $('level-title').textContent=level.name;$('brief').textContent=level.brief;
    $('extras').open=false;showHint(false);$('win').hidden=true;$('next').hidden=true;$('review').hidden=true;
    setHUD(false);setupBoard();makeControls();setZoom(0);setStatus('ready',level.switches.length?'Klicke auf eine Weiche, um sie zu stellen. Abfahrten stellst du am Zug ein.':'Klicke auf einen Zug, um seine Abfahrt einzustellen.');
    refresh();drawFrame(0);save();
  }
  function fitBoard(){
    const {width:w,height:h}=board.viewBox.baseVal;
    if(!w||!h)return;
    const scale=Math.min((port.clientWidth-16)/w,(port.clientHeight-16)/h,level.w<10?1.55:1.75)*[1,1.45,2][zoom];
    board.style.width=Math.max(1,w*scale)+'px';board.style.height=Math.max(1,h*scale)+'px';
  }
  function setZoom(z){
    zoom=z;fitBoard();
    $('zoom').textContent=['Zoom +','Zoom +','Zoom zurück'][z];
    port.scrollLeft=(port.scrollWidth-port.clientWidth)/2;port.scrollTop=(port.scrollHeight-port.clientHeight)/2;
  }
  new ResizeObserver(fitBoard).observe(port);
  const trainCards=[];
  function button(label,id){const b=document.createElement('button');b.type='button';b.textContent=label;if(id)b.id=id;return b;}
  function makeControls(){
    trainCards.length=0;$('trains').replaceChildren();
    level.trains.forEach((t,i)=>{
      const card=document.createElement('div'), label=button(c[i].s),long=document.createElement('span');
      card.className='train';card.style.setProperty('--t',c[i].col);label.className='train-label';
      label.setAttribute('aria-label','Route von '+c[i].n+' anzeigen');label.title='Geplante Route anzeigen';label.onclick=()=>{routePick=routePick===i?-1:i;refresh();};long.className='long';long.textContent=' · '+c[i].n;label.append(long);
      const less=button('−'),more=button('+'),v=document.createElement('output');
      less.setAttribute('aria-label',c[i].n+' früher');more.setAttribute('aria-label',c[i].n+' später');v.setAttribute('aria-label','Starttakt '+c[i].n);
      less.onclick=()=>delay(i,-1);more.onclick=()=>delay(i,1);
      card.append(label,less,v,more);$('trains').append(card);trainCards.push({less,more,v,label});
    });
  }
  function refresh(){
    switchNodes.forEach(({target,sw},i)=>{
      target.setAttribute('aria-disabled',String(playing));
      switchGlow(switchNodes[i],sw,plan.modes[i]);
    });
    trainCards.forEach((o,i)=>{
      const d=plan.delays[i],can=level.trains[i].canDelay;
      departNodes[i].number.textContent='+'+d;
      departNodes[i].depart.setAttribute('aria-label','Abfahrt '+c[i].n+': '+d+' Takte warten');
      o.v.textContent=can?'+'+d:'0';o.label.setAttribute('aria-pressed',String(routePick===i));o.less.disabled=playing||!can||!d;o.more.disabled=playing||!can||d>=level.limits;
    });
    paintRoute();
    $('undo').disabled=playing||(!run&&!undo.length);
    $('step').disabled=playing;
    $('reset').disabled=playing;
    $('start').textContent=playing?'Ⅱ Pause':run&&frame>0&&frame<run.frames.length-1?'▶ Weiterfahren':'▶ Fahrt starten';
    $('sound').setAttribute('aria-pressed',String(sound));$('sound').textContent=sound?'Ton an':'Ton aus';
  }
  function paintRoute(){
    routeLayer.replaceChildren();
    if(routePick<0||playing){$('route-note').hidden=true;return;}
    const track=E.itinerary(level,level.trains[routePick],plan), col=c[routePick];
    for(let i=1;i<track.cells.length;i++)routeLayer.append(line(point(track.cells[i-1]),point(track.cells[i]),col.col,2.4,{'stroke-dasharray':'3 5','stroke-opacity':'.9'}));
    $('route-note').hidden=false;
    const outcome=track.result==='target'?'führt zum richtigen Ziel. Kreuzungszeiten sind noch offen.':track.result==='wrong'?'führt zum falschen Bahnsteig.':track.result==='switch'?'endet an einer falsch gestellten Weiche.':track.result==='loop'?'dreht eine Schleife.':'führt in eine Sackgasse.';
    $('route-note').textContent=col.n+': Route '+outcome;
  }
  function cancel(){if(timer!==null)clearTimeout(timer);timer=null;playing=false;}
  function setStatus(kind,text){$('status').className='status '+kind;$('status').textContent=text;}
  function clearRun(){
    cancel();run=null;frame=0;$('win').hidden=true;$('next').hidden=true;$('review').hidden=true;
    setStatus('ready','Planung. Drücke Start, wenn deine Weichen und Zeiten stimmen.'); drawFrame(0);
  }
  function change(fn){if(playing)return;undo.push({modes:plan.modes.slice(),delays:plan.delays.slice()});if(undo.length>80)undo.shift();fn();plans[index]=plan;save();clearRun();refresh();ping(510,.075);}
  function toggle(i){change(()=>plan.modes[i]=(plan.modes[i]+1)%level.switches[i].modes.length);}
  function delay(i,x){const next=plan.delays[i]+x;if(level.trains[i].canDelay&&next>=0&&next<=level.limits)change(()=>plan.delays[i]=next);}
  function emptyState(){return level.trains.map(t=>({...t,k:t.start,moving:false,done:false}));}
  function drawFrame(i){
    const f=run?.frames?.[i],state=f?.state||emptyState();
    $('tick').textContent=String(f?.tick||0).padStart(2,'0');$('scrub').value=String(i);
    state.forEach((t,j)=>{
      const node=trainNodes[j],[x,y]=point(t.k);
      node.a.style.transition=playing&&!matchMedia('(prefers-reduced-motion: reduce)').matches?'transform 170ms linear':'none';
      node.a.style.transform='translate('+x+'px,'+y+'px)';
      node.a.setAttribute('opacity',t.done?.36:1);
      node.body.setAttribute('transform','rotate('+({E:0,S:90,W:180,N:270}[t.dir]||0)+')');
    });
    crashNode.replaceChildren();
    if(f?.error)for(const k of f.error.spots){const [x,y]=point(k);
      crashNode.append(circle(x,y,17,'#ff746956','#ff9e92',2),line([x-6,y-6],[x+6,y+6],'#ffd5ca',3),line([x-6,y+6],[x+6,y-6],'#ffd5ca',3));
    }
  }
  function ensureRun(){if(run&&frame<run.frames.length-1)return;run=E.simulate(level,plan,true);frame=0;$('win').hidden=true;$('next').hidden=true;$('review').hidden=false;$('scrub').max=run.frames.length-1;drawFrame(0);}
  function end(){
    cancel();refresh();
    if(run.ok){
      const target=NIGHT_PAR[index], star=run.tick<=target?3:run.tick<=target+2?2:1, old=best[index];
      if(!old||run.tick<old.tick)best[index]={tick:run.tick,star};
      save();setStatus('good','Alle Züge sind sicher am Ziel.');$('stars').textContent='★'.repeat(star)+'☆'.repeat(3-star);
      $('win-text').textContent=run.tick+' Takte · Bestzeit '+best[index].tick+' · 3 Sterne bei '+target;
      $('next').textContent=index===levels.length-1?'Levelkarte':'Weiter ›';$('win').hidden=false;$('next').hidden=false;ping(780,.24);
    }else{
      const names=run.who.map(i=>c[i].n).join(' und ');
      setStatus('bad','Takt '+run.tick+' · '+(names?names+': ':'')+stopMsg[run.kind]);ping(155,.2);
    }
  }
  function advance(){
    if(!run)return;frame=Math.min(run.frames.length-1,frame+1);drawFrame(frame);
    if(frame===run.frames.length-1){end();return;}
    setStatus('running','Züge unterwegs · Takt '+run.frames[frame].tick+'.');
    if(playing)timer=setTimeout(advance,frame<3?340:265);
    refresh();
  }
  $('start').onclick=()=>{
    if(playing){cancel();setStatus('ready','Fahrt pausiert.');refresh();return;}
    setHUD(false);ensureRun();playing=true;refresh();ping(610,.12);advance();
  };
  $('step').onclick=()=>{if(!playing){ensureRun();advance();}};
  $('scrub').oninput=e=>{if(!run)return;cancel();$('win').hidden=true;$('next').hidden=true;frame=Number(e.target.value);drawFrame(frame);refresh();setStatus('ready','Ansicht: Takt '+run.frames[frame].tick+' der letzten Fahrt.');};
  $('undo').onclick=()=>{if(playing)return;if(run)clearRun();else if(undo.length){plan=undo.pop();plans[index]=plan;save();clearRun();}refresh();};
  function setHUD(open,focus=false){
    hud.hidden=!open;hudToggle.setAttribute('aria-expanded',String(open));
    if(focus)(open?$('close-hud'):hudToggle).focus();
  }
  hudToggle.onclick=()=>setHUD(hud.hidden);
  $('close-hud').onclick=()=>setHUD(false,true);
  document.addEventListener('pointerdown',e=>{if(!hud.hidden&&!hud.contains(e.target)&&!hudToggle.contains(e.target))setHUD(false);});
  function showHint(open){$('help').hidden=!open;$('hint').setAttribute('aria-expanded',String(open));if(open)$('help').textContent=level.hint;}
  $('reset').onclick=()=>change(()=>{plan=E.defaultPlan(level);showHint(false);});
  $('hint').onclick=()=>showHint($('help').hidden);
  $('sound').onclick=()=>{sound=!sound;save();refresh();ping(530);};
  $('zoom').onclick=()=>setZoom((zoom+1)%3);
  function openMap(){
    setHUD(false);
    if(playing){cancel();refresh();}
    const cleared=Object.keys(best).filter(k=>Number(k)>=0&&Number(k)<levels.length).length;
    $('progress').textContent=cleared+' / '+levels.length+' gelöst. Mit jedem Sieg öffnet sich das nächste Stellwerk.';
    const grid=$('level-grid');grid.replaceChildren();
    levels.forEach((l,i)=>{
      const b=button(String(i+1)),x=document.createElement('small');b.title=l.name;b.className=i===index?'current':'';
      b.disabled=i>0&&!best[i]&&!best[i-1];x.textContent=best[i]?'★'.repeat(best[i].star):b.disabled?'🔒':'Offen';b.append(x);
      b.onclick=()=>{modal.close();instantiate(i);};grid.append(b);
    });
    if(!modal.open)modal.showModal();
  }
  $('map').onclick=openMap;modal.addEventListener('close',()=>hudToggle.focus());$('close-map').onclick=()=>modal.close();
  $('next').onclick=()=>{if(index<levels.length-1){instantiate(index+1);window.scrollTo({top:0,behavior:'auto'});}else openMap();};
  addEventListener('keydown',e=>{
    if(modal.open||e.altKey||e.ctrlKey||e.metaKey)return;
    if(e.key==='Escape'&&!hud.hidden){e.preventDefault();setHUD(false,true);return;}
    if(e.key.toLowerCase()==='z'&&document.activeElement?.tagName!=='INPUT'){$('undo').click();return;}
    if(e.code==='Space'&&!['INPUT','BUTTON','A','SUMMARY'].includes(document.activeElement?.tagName)&&!document.activeElement?.closest?.('.lever,.depart')){e.preventDefault();$('start').click();}
  });
  const start=Number.isInteger(saved.index)&&saved.index>0&&saved.index<levels.length&&(best[saved.index]||best[saved.index-1])?saved.index:0;
  instantiate(start);
  if('serviceWorker' in navigator&&(location.protocol==='https:'||['localhost','127.0.0.1'].includes(location.hostname)))addEventListener('load',()=>navigator.serviceWorker.register('./sw.js').catch(()=>{}));
})();
