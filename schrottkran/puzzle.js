export const colors = ['#ff784f', '#4ad7cb', '#ffcc51', '#b69bff'];
export const materials = ['Koralle', 'Türkis', 'Gold', 'Violett'];
// Each stack lists its beams from the top down. Each digit releases one rim.
export const jobs = [
  {name:'Der rote Roller', place:'Einfahrt', capacity:4, stacks:[["000","2"],["11","22"],["1"]]},
  {name:'Das Lastenrad', place:'Gleis 4', capacity:4, stacks:[["10","22"],["01","0"],["1","2"]]},
  {name:'Der Gabelstapler', place:'Verladehof', capacity:4, stacks:[["3","10","11"],["3","2","3"],["02","2","0"]]},
  {name:'Der Küsten-Buggy', place:'Ostlager', capacity:4, stacks:[["30","0","3","03"],["1","1","31","3"],["1","21","2","12"],["20","00","2","32"]]},
  {name:'Der Abschlepper', place:'Halle 9', capacity:4, stacks:[["1","2","3","21"],["3","1","3","3"],["03","22","21","20"],["00","10","0","31"]]}
];
export function newRound(index) {
  return {index, rows:jobs[index].stacks.map(()=>0), bin:[], moves:0, clears:0, extra:false, status:'play'};
}
export function addRim(bin, color) {
  bin.push(color);
  if(bin.filter(value=>value===color).length===3){
    for(let i=bin.length-1;i>=0;i--) if(bin[i]===color) bin.splice(i,1);
    return true;
  }
  return false;
}
export function lift(state, column) {
  if(state.status!=='play') return null;
  const job=jobs[state.index], beam=job.stacks[column]?.[state.rows[column]];
  if(!beam) return null;
  const next={...state,rows:[...state.rows],bin:[...state.bin],moves:state.moves+1};
  next.rows[column]++;
  // The beam releases its whole load. A matched trio leaves immediately.
  for(const digit of beam) if(addRim(next.bin,Number(digit))) next.clears++;
  if(next.bin.length>=job.capacity+(next.extra?2:0)) next.status='full';
  else if(next.rows.every((n,i)=>n===job.stacks[i].length)) next.status='won';
  return next;
}
