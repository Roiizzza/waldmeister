'use strict';
// Exhaustive move/action search using the shipping engine, not a second model.
const assert=require('node:assert/strict');
require('./logic.js');require('./chamber-remix.js');require('./rooms.js');
const L=global.Logic, W=global.WORLD, dirs=Object.keys(L.DIRS);
const playable=Object.keys(CHAMBER_REMIX).map(n=>W.rooms[Number(n)-1]);
function solve(def,banned=null,cap=180000){
  const init=L.createWorld([def],def.id,def.spawn.x,def.spawn.y);
  const initRoom=init.rooms[def.id];
  const initialTiles=initRoom.tiles;
  // Save just the state affected by one puzzle action, omitting derived beams and static metadata.
  const snapshot=(w,r)=>({x:w.px,y:w.py,keys:w.keys,bombs:w.bombs,seq:r.seq,toggle:r.toggle,
    blocks:r.blocks,items:r.items,tiles:r.tiles,open:r.open,complete:r.cleared});
  const m0=snapshot(init,initRoom),q=[{m:m0,at:-1,step:null}],visited=new Map();
  const key=m=>{
    let k=[m.x,m.y,m.keys,m.bombs,m.seq,m.toggle,+m.open,+m.complete].join(',');
    k+='|'+m.blocks.map(b=>b.y*L.W+b.x).sort((a,b)=>a-b).join(',')+'|'+m.items.map(i=>i.t+(i.y*L.W+i.x)).join(',');
    const changes=[];
    for(let y=0;y<L.H;y++)for(let x=0;x<L.W;x++)if(m.tiles[y][x]!==initialTiles[y][x])changes.push((y*L.W+x)+m.tiles[y][x]);
    return k+'|'+changes.join(',');
  };
  visited.set(key(m0),0);
  function expand(m,dir,act){
    const r={...initRoom,seq:m.seq,toggle:m.toggle,open:m.open,cleared:m.complete,
      blocks:m.blocks.map(b=>({...b})),items:m.items.slice(),tiles:m.tiles.map(row=>row.slice())};
    const w={...init,rooms:{[def.id]:r},px:m.x,py:m.y,face:dir,keys:m.keys,bombs:m.bombs,journal:[]};
    const res=act?L.action(w,false):L.move(w,dir);
    if(banned&&res.events.includes(banned))return null;
    if(!res.moved&&!res.events.some(t=>['door','bomb','mirror','switch','ding','buzz'].includes(t)))return null;
    return {m:snapshot(w,r),events:res.events};
  }
  for(let at=0;at<q.length&&at<cap;at++){
    const {m}=q[at];
    if(m.complete){
      const steps=[];for(let i=at;i>0;i=q[i].at)steps.push(q[i].step);
      return {steps:steps.reverse(),seen:visited.size};
    }
    for(const dir of dirs){
      const [x,y]=L.DIRS[dir], t=m.tiles[m.y+y]?.[m.x+x];
      if(t===undefined||'#F~om^v<>'.includes(t))continue;
      for(const act of (t==='X'||t==='t'||t==='/'||t==='\\'||'1234'.includes(t))?[true]:[false]){
        const v=expand(m,dir,act);if(!v)continue;
        const hash=key(v.m);if(visited.has(hash))continue;
        visited.set(hash,q.length);q.push({m:v.m,at,step:{dir,act,events:v.events}});
      }
    }
  }
  return {steps:null,seen:visited.size};
}
function verify(def,steps){
  const w=L.createWorld([def],def.id,def.spawn.x,def.spawn.y);
  const events=new Set();
  for(const s of steps){
    w.face=s.dir;
    const res=s.act?L.action(w,false):L.move(w,s.dir);
    res.events.forEach(e=>events.add(e));
  }
  assert(w.rooms[def.id].cleared);
  return events;
}
if(require.main===module){
  let fails=0;
  const args=process.argv.slice(2);
  for(const d of playable.filter(d=>!args.length||args.includes(''+d.num))){
    const {steps,seen}=solve(d);
    const missing=steps?d.need.filter(e=>!verify(d,steps).has(e)):d.need;
    console.log(d.num,d.name,steps?.length??'UNSOLVED',seen,missing.length?'MISSING '+missing.join(','):'OK');
    if(!steps||missing.length)fails++;
  }
  if(!args.length){
    assert.equal(playable.length,24);
    const interesting = [[86,'gem'],[86,'mirror'],[92,'bomb'],[92,'switch'],[97,'ding'],[97,'gem'],[98,'crumble']];
    for(const [n,banned] of interesting) {
      const probe=solve(W.rooms[n-1],banned);
      assert(probe.seen<180000,'Suchlimit bei '+n+'/'+banned);
      assert.equal(probe.steps,null,'Siegel übersprungen: '+n+'/'+banned);
    }
    const w=L.createWorld(W.rooms,W.start.room,W.start.x,W.start.y);
    L.selectLevel(w,'l86',true);w.maxUnlocked=89;w.relics=1;
    w.rooms.l5.relicCollected=true;w.rooms.l5.cleared=true;w.rooms.l5.stars=3;
    w.roomHints={l86:2,l24:1,l5:1};w.hintsUsed=4;
    const former=L.serializeWorld(w);
    delete former.curState.layoutRevision;delete former.layouts;
    former.px=2;former.py=4;former.curState.tiles=former.curState.tiles.map(row=>row.replaceAll('#','.'));
    const recovered=L.deserializeWorld(W.rooms,W.start.room,W.start.x,W.start.y,former);
    assert.equal(recovered.revisedRoom,'l86');
    assert.equal(recovered.px,W.rooms[85].spawn.x);assert.equal(recovered.py,W.rooms[85].spawn.y);
    assert.deepEqual(recovered.rooms.l86.tiles,L.parseRoom(W.rooms[85]).tiles);
    assert.equal(recovered.maxUnlocked,89);assert.equal(recovered.rooms.l5.stars,3);assert.equal(recovered.rooms.l5.relicCollected,true);assert.equal(recovered.relics,1);
    assert.deepEqual(recovered.roomHints,{l5:1});
    const newSave=L.serializeWorld(recovered);const moved=L.deserializeWorld(W.rooms,W.start.room,W.start.x,W.start.y,newSave);
    assert(!moved.revisedRoom);assert.deepEqual(L.serializeWorld(moved),newSave);
    console.log('Mehrfachsiegel, alte/aktuelle Spielstände und Fortschritt geprüft.');
  }
  assert.equal(fails,0,'Die überarbeiteten Räume sind nicht alle wie vorgesehen lösbar.');
}
module.exports={solve,verify,playable};
