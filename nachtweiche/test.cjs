'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
require('./rail.js');require('./levels.js');
const E=NightRail, levels=NIGHT_LEVELS.map(E.compile), par={window:{}};
vm.runInNewContext(fs.readFileSync(__dirname+'/par.js','utf8'),par);
assert.equal(levels.length,12);
assert.equal(levels[11].w,23);assert.equal(levels[11].h,19);assert.equal(levels[11].trains.length,4);
for(const [i,l] of levels.entries()){
  const {best,winning}=E.solve(l), initial=E.defaultPlan(l);
  assert(best,'Kein Lösungsweg '+l.name);assert(!E.simulate(l,initial).ok,'Voreinstellung zu einfach '+l.name);
  assert.equal(best.tick,par.window.NIGHT_PAR[i],'Medaille '+l.name);
  const trace=E.simulate(l,best,true);assert(trace.ok);assert(trace.frames.at(-1).state.every(t=>t.done));
  for(const t of l.trains)assert.equal(E.itinerary(l,t,best).result,'target');
  console.log((i+1).toString().padStart(2,'0'),l.name,best.tick+' Takte',winning+' Pläne');
}
const l=levels[11], win=E.solve(l).best;assert(win.delays.filter(x=>x>0).length>=2);
const noTiming={...win,delays:[0,0,0,0]};assert.equal(E.simulate(l,noTiming).kind,'crossing');
const flat=E.compile({name:'Test',w:6,h:2,tracks:[[[0,0],[5,0]]],trains:[[[0,0],[5,0]],[[5,0],[0,0]]]});
assert.equal(E.simulate(flat,E.defaultPlan(flat)).kind,'headon');
const cross={name:'Brückentest',w:7,h:7,tracks:[[[0,3],[6,3]],[[3,0],[3,6]]],trains:[[[0,3],[6,3]],[[3,0],[3,6]]]};
const same=E.compile(cross);assert.equal(E.simulate(same,E.defaultPlan(same)).kind,'crossing');
const bridge=E.compile({...cross,bridges:[[3,3]]});assert(E.simulate(bridge,E.defaultPlan(bridge)).ok);
console.log('Kollisionen, Brücken und Endspiel geprüft.');
