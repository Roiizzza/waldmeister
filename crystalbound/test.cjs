'use strict';
const assert=require('node:assert/strict');
require('./logic.js');require('./chamber-remix.js');require('./rooms.js');require('./rewind.js');
require('./daily.js');require('./echo-engine.js');require('./echo-levels.js');
const L=global.Logic, W=global.WORLD, R=global.CrystalRewind, E=global.EchoEngine;
assert.equal(W.rooms.length,100);
assert.equal(W.rooms.filter(r=>r.isBoss).length,10);
assert.equal(new Set(W.rooms.map(r=>r.id)).size,100);
for(const def of W.rooms){
  const r=L.parseRoom(def);assert(L.inB(r.entry.x,r.entry.y),def.id);
  assert.equal(r.tiles.length,L.H);
}
const w=L.createWorld(W.rooms,W.start.room,W.start.x,W.start.y);
assert(L.selectLevel(w,'l5',true).moved);
const r=w.rooms[w.cur], relic=r.items.find(i=>i.t==='R');
assert(relic);
const left=relic.x>1;
w.px=relic.x+(left?-1:1);w.py=relic.y;r.tiles[w.py][w.px]='.';w.relics=0;
const pre=R.capture(w);
L.move(w,left?'right':'left');
assert.equal(w.relics,1);assert(r.relicCollected);assert(!r.items.some(i=>i.t==='R'));
assert(R.restore(w,pre));assert.equal(w.relics,0);assert(!r.relicCollected);assert(r.items.some(i=>i.t==='R'));
L.move(w,left?'right':'left');assert.equal(w.relics,1);
const saved=L.serializeWorld(w);const restored=L.deserializeWorld(W.rooms,W.start.room,W.start.x,W.start.y,saved);
assert.deepEqual(L.serializeWorld(restored),saved);
L.selectLevel(w,'l10',true);
const boss=w.rooms[w.cur].boss;const oldHp=boss.hp;const preBoss=R.capture(w);
w.hearts=1;w.rooms[w.cur].boss.hp=1;w.rooms[w.cur].boss.shield=false;
assert(R.restore(w,preBoss));assert.equal(w.hearts,3);assert.equal(w.rooms[w.cur].boss.hp,oldHp);assert(w.rooms[w.cur].boss.shield);
assert(!R.restore(w,pre));
const lengths=[];
for(const def of global.ECHO_LEVELS){
  const l=E.load(def.rows);let state=E.initial(l);
  const sol=E.solve(l,state);
  assert(sol?.includes('echo'),def.name);
  assert.equal(E.solve(l,state,false),null,def.name+' benötigt ein Echo');
  for(const cmd of sol){state=E.move(l,state,cmd);assert(state);}
  assert(E.won(l,state));lengths.push(sol.length);
}
assert.equal(lengths.length,10);
const listed=require('node:fs').readFileSync('./crystalbound/sw.js','utf8').match(/'\.\/[^']+'/g).map(s=>s.slice(3,-1));
for(const file of listed)assert(require('node:fs').existsSync('./crystalbound/'+file),file);
console.log('100 Kampagnenräume strukturell geprüft; Relikt-, Boss-Undo und Save-Roundtrip bestanden; 10 Echokammern gelöst:',lengths.join(', '));
