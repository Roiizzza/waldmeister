(() => {
  'use strict';
  const E=EchoEngine, defs=ECHO_LEVELS, $=id=>document.getElementById(id);
  const KEY='crystalbound_echo_v1';
  const board=$('board'), victory=$('victory');
  const colors={a:'#6cf0d0',b:'#ffc880',c:'#daaaff'};
  const dirMap={ArrowUp:'up',ArrowDown:'down',ArrowLeft:'left',ArrowRight:'right',KeyW:'up',KeyS:'down',KeyA:'left',KeyD:'right',KeyE:'echo',Space:'echo'};
  const dirText={up:'nach oben',down:'nach unten',left:'nach links',right:'nach rechts'};
  let progress={}, id=0, map, state, history, gesture, suggestion=null, solved=false;
  try {const saved=JSON.parse(localStorage.getItem(KEY)||'{}');progress=(saved.best&&typeof saved.best==='object')?saved.best:{};id=Number.isInteger(saved.id)&&saved.id>=0&&saved.id<defs.length?saved.id:0;}catch{}
  function saved(){try{localStorage.setItem(KEY,JSON.stringify({id,best:progress}));}catch{}}
  function options(){
    $('rooms').replaceChildren(...defs.map((_,i)=>new Option((i+1)+' / '+defs.length+(progress[i]?' ✓':''),i)));
    $('rooms').value=String(id);
  }
  function load(i){
    id=i;map=E.load(defs[i].rows);state=E.initial(map);history=[];suggestion=null;solved=false;
    $('name').textContent=defs[i].name;board.style.setProperty('--w',map.w);board.style.setProperty('--h',map.h);
    $('note').textContent='Hole alle Splitter und erreiche das Goldtor.';options();saved();draw();
  }
  function draw(){
    const frag=document.createDocumentFragment(), at=map.tiles[state.p];
    for(let i=0;i<map.tiles.length;i++){
      const c=map.tiles[i], node=document.createElement('span');node.dataset.tile=i;node.className='tile';node.style.setProperty('--tx',i%4);node.style.setProperty('--ty',Math.floor(i/map.w)%4);const rune=c.toLowerCase();
      if(c==='#')node.classList.add('wall');
      if(c==='P'){node.classList.add('portal');node.textContent='◎';}
      if(c==='X'){node.classList.add('exit');node.textContent='♜';}
      if(colors[rune]){node.style.setProperty('--rune',colors[rune]);const lower=rune===c;node.classList.add(lower?'rune':'gate');if(!lower&&E.active(map,state,rune))node.classList.add('open');node.textContent=rune.toUpperCase();}
      if('↑↓←→'.includes(c))node.textContent=c;
      const gem=map.gems.indexOf(i);if(gem>=0&&!(state.gems&(1<<gem))){node.classList.add('gem');node.textContent='◆';}
      if(state.boxes.includes(i))node.classList.add('box');
      if(state.echo===i)node.classList.add('echo');
      if(state.p===i)node.classList.add('player');
      if(suggestion===i)node.classList.add('suggest');
      frag.append(node);
    }
    board.replaceChildren(frag);
    $('moves').textContent=history.length+' Züge';$('gems').textContent='◆ '+map.gems.filter((_,i)=>state.gems&(1<<i)).length+'/'+map.gems.length;
    $('echo-hud').textContent=state.echo>=0?'Echo: Platte '+map.tiles[state.echo].toUpperCase():'Echo: bereit';
    $('echo').disabled=solved||state.echo>=0||!colors[at];$('undo').disabled=!history.length;
  }
  function turn(cmd){
    if(solved)return;
    const next=E.move(map,state,cmd);if(!next){if(cmd==='echo')$('note').textContent=state.echo<0?'Setze das Echo direkt auf eine Buchstabenplatte.':'Das Echo ist bereits gesetzt.';return;}
    history.push(state);state=next;suggestion=null;
    if(cmd==='echo')$('note').textContent='Dein Echo hält Platte '+map.tiles[state.echo].toUpperCase()+'. Du bist wieder am Start.';
    else if(state.p===map.exit&&!E.won(map,state))$('note').textContent='Es fehlen noch Splitter.';
    else if(state.gems!==history.at(-1).gems)$('note').textContent='Splitter geborgen.';
    else if(colors[map.tiles[state.p]])$('note').textContent='Platte '+map.tiles[state.p].toUpperCase()+': Hier kannst du dein Echo setzen.';
    if(E.won(map,state)){
      solved=true;const best=progress[id];progress[id]=Math.min(best||Infinity,history.length);saved();options();
      $('victory-title').textContent=defs[id].name+' gemeistert';
      $('result').textContent=history.length+' Züge · Bestleistung: '+progress[id]+'. '+Object.keys(progress).length+'/'+defs.length+' Kammern geschafft.';
      $('next').hidden=id===defs.length-1;victory.showModal();
    }
    draw();
  }
  function undo(){
    if(!history.length)return;state=history.pop();suggestion=null;solved=false;
    $('note').textContent='Letzter Zug zurückgenommen.';draw();
  }
  $('rooms').onchange=e=>load(Number(e.target.value));
  $('echo').onclick=()=>turn('echo');$('undo').onclick=undo;$('reset').onclick=()=>load(id);
  $('hint').onclick=()=>{
    if(solved)return;const seq=E.solve(map,state);
    if(!seq?.length){$('note').textContent='Von hier ist kein Weg mehr frei. Nutze Rückgängig oder starte die Kammer neu.';return;}
    const cmd=seq[0];suggestion=cmd==='echo'?state.p:E.move(map,state,cmd).p;
    $('note').textContent=cmd==='echo'?'Nächster Schritt: Setze das Echo hier.':'Nächster Schritt: Gehe '+dirText[cmd]+'.';draw();
  };
  document.querySelectorAll('[data-dir]').forEach(x=>x.onclick=()=>turn(x.dataset.dir));
  victory.addEventListener('close',()=>{if(victory.returnValue==='next'&&id+1<defs.length)load(id+1);victory.returnValue='';});
  window.addEventListener('keydown',e=>{
    if(victory.open||e.altKey||e.ctrlKey||e.metaKey||['SELECT','BUTTON','A'].includes(document.activeElement.tagName)&&e.code==='Space'||document.activeElement.tagName==='SELECT')return;
    if(dirMap[e.code]){e.preventDefault();turn(dirMap[e.code]);}
    if(e.code==='KeyZ'){e.preventDefault();undo();}
    if(e.code==='KeyR'){e.preventDefault();load(id);}
  });
  board.addEventListener('pointerdown',e=>{gesture={id:e.pointerId,x:e.clientX,y:e.clientY,tile:Number(e.target.dataset.tile)};board.setPointerCapture(e.pointerId);});
  board.addEventListener('pointercancel',()=>gesture=null);
  board.addEventListener('pointerup',e=>{
    if(!gesture||gesture.id!==e.pointerId)return;const g=gesture;gesture=null;
    const x=e.clientX-g.x,y=e.clientY-g.y;
    if(Math.max(Math.abs(x),Math.abs(y))>12){turn(Math.abs(x)>Math.abs(y)?x>0?'right':'left':y>0?'down':'up');return;}
    const dx=g.tile%map.w-state.p%map.w,dy=(g.tile/map.w|0)-(state.p/map.w|0);
    if(Math.abs(dx)+Math.abs(dy)===1)turn(dx>0?'right':dx<0?'left':dy>0?'down':'up');
  });
  load(id);
})();
