/* Deterministic simultaneous train simulator, shared by game and solver. */
(function(G){
  'use strict';
  const D={N:[0,-1],E:[1,0],S:[0,1],W:[-1,0]}, O={N:'S',E:'W',S:'N',W:'E'};
  const key=(x,y)=>x+','+y;
  const xy=k=>k.split(',').map(Number);
  function offset(k,d){const [x,y]=xy(k), [a,b]=D[d];return key(x+a,y+b);}
  function dir(a,b){const [x,y]=xy(a),[u,v]=xy(b);return Object.keys(D).find(d=>D[d][0]===u-x&&D[d][1]===v-y);}
  function compile(d){
    const net=new Map(),add=(k,p)=>{if(!net.has(k))net.set(k,new Set());net.get(k).add(p);};
    for(const line of d.tracks)for(let i=1;i<line.length;i++){
      const a=line[i-1],b=line[i],dd=dir(key(0,0),key(Math.sign(b[0]-a[0]),Math.sign(b[1]-a[1])));
      if(!dd)throw Error(d.name+': schiefe/triviale Strecke');
      let k=key(...a),end=key(...b);
      while(k!==end){const n=offset(k,dd);add(k,dd);add(n,O[dd]);k=n;}
    }
    const turn=new Map(),switches=d.switches||[], limits=d.limits??6;
    switches.forEach((s,i)=>{
      const k=key(...s.at), ports=net.get(k);
      if(!ports||turn.has(k)||s.modes.length<2)throw Error(d.name+': Weiche '+k);
      for(const mode of s.modes)for(const p of mode)if(p.length!==2||p[0]===p[1]||[...p].some(x=>!ports.has(x)))throw Error(d.name+': Mode '+p+' bei '+k);
      turn.set(k,{...s,i});
    });
    for(const [k,p] of net)if(p.size===3&&!turn.has(k))throw Error(d.name+': undefinierte Weiche bei '+k);
    const stops=new Map((d.waits||[]).map(([x,y,count])=>[key(x,y),count]));
    const bridges=new Set((d.bridges||[]).map(x=>key(...x)));
    for(const k of bridges)if(net.get(k)?.size!==4||turn.has(k))throw Error(d.name+': Brückenfeld '+k);
    const starts=new Set(),ends=new Map();
    const trains=d.trains.map((s,i)=>{
      const start=key(...s[0]),goal=key(...s[1]),ports=net.get(start);
      if(starts.has(start)||ends.has(goal)||ports?.size!==1||net.get(goal)?.size!==1)throw Error(d.name+': Start/Ziel '+start+' '+goal);
      starts.add(start);ends.set(goal,i);
      return {id:i,start,goal,dir:[...ports][0],canDelay:d.timing!==false&&(d.fixed||[]).indexOf(i)===-1};
    });
    for(const k of net.keys()){const [x,y]=xy(k);if(x<0||y<0||x>=d.w||y>=d.h)throw Error(d.name+': Gleis außerhalb '+k);}
    return {...d,net,switches,turn,stops,bridges,trains,starts,ends,limits};
  }
  function defaultPlan(l){return {modes:l.switches.map(s=>s.initial||0),delays:l.trains.map(()=>0)};}
  function axis(d){return d==='E'||d==='W'?'H':'V';}
  function path(l,t,at,plan){
    if(t.in===null)return t.dir;
    const sw=l.turn.get(at), ports=l.net.get(at);
    if(sw){
      const mode=sw.modes[plan.modes[sw.i]]||sw.modes[0];
      const p=mode.find(pair=>pair.includes(t.in));
      return p&&p[p[0]===t.in?1:0];
    }
    if(!ports||ports.size<2)return null;
    if(ports.size===4)return ports.has(O[t.in])?O[t.in]:null;
    return [...ports].find(x=>x!==t.in);
  }
  function simulate(l,plan,trace=false){
    let state=l.trains.map(t=>({...t,k:t.start,in:null,dwell:0,done:false,moving:false}));
    const frames=trace?[{tick:0,state}]:null;
    const fail=(kind,tick,spots,who,next=state)=>{
      if(trace)frames.push({tick,state:next,error:{kind,spots,who}});
      return {ok:false,kind,tick,spots,who,frames};
    };
    for(let tick=1;tick<=Math.min(170,l.net.size*2+l.limits+8);tick++){
      const next=state.map(t=>({...t}));
      let problem=null;
      for(const t of next){
        if(t.done)continue;
        if(!t.moving&&tick<=(t.canDelay?(plan.delays[t.id]||0):0))continue;
        t.moving=true;
        if(t.dwell>0){t.dwell--;continue;}
        const d=path(l,t,t.k,plan);
        if(!d){problem??={kind:l.turn.has(t.k)?'switch':'buffer',spot:t.k,who:[t.id]};continue;}
        const n=offset(t.k,d);
        if(!l.net.get(n)?.has(O[d])){problem??={kind:'buffer',spot:t.k,who:[t.id]};continue;}
        t.k=n;t.in=O[d];t.dir=d;t.dwell=l.stops.get(n)||0;
      }
      for(let a=0;a<next.length;a++)for(let b=a+1;b<next.length;b++){
        const s=state[a],t=state[b],u=next[a],v=next[b];
        if(s.done||t.done)continue;
        if(u.k===v.k&&!(l.bridges.has(u.k)&&axis(u.dir)!==axis(v.dir)))return fail('crossing',tick,[u.k],[a,b],next);
        if(u.k===t.k&&v.k===s.k&&s.k!==t.k)return fail('headon',tick,[u.k,v.k],[a,b],next);
      }
      if(problem)return fail(problem.kind,tick,[problem.spot],problem.who,next);
      for(const t of next)if(!t.done&&l.ends.has(t.k)){
        if(l.ends.get(t.k)!==t.id)return fail('wrong',tick,[t.k],[t.id],next);
        t.done=true;
      }
      state=next;
      if(trace)frames.push({tick,state});
      if(state.every(t=>t.done))return {ok:true,tick,delay:plan.delays.reduce((a,b)=>a+b,0),frames};
    }
    return fail('loop',frames?.length||170,[],state.filter(t=>!t.done).map(t=>t.id));
  }
  function itinerary(l,t,plan){
    let now={...t,k:t.start,in:null};const cells=[now.k],visited=new Set();
    while(cells.length<=l.net.size*2){
      const fingerprint=now.k+':'+now.in;
      if(visited.has(fingerprint))return {cells,result:'loop'};
      visited.add(fingerprint);
      const d=path(l,now,now.k,plan);
      if(!d)return {cells,result:l.turn.has(now.k)?'switch':'buffer'};
      const n=offset(now.k,d);
      if(!l.net.get(n)?.has(O[d]))return {cells,result:'buffer'};
      now.k=n;now.in=O[d];cells.push(n);
      if(l.ends.has(n))return {cells,result:l.ends.get(n)===t.id?'target':'wrong'};
    }
    return {cells,result:'loop'};
  }
  function solve(l){
    let best=null,winning=0;
    const p=defaultPlan(l);
    function eachTime(i,hasZero,delay){
      if(i===l.trains.length){
        // A common delay never improves a solution when all signals can be scheduled.
        if(!hasZero)return;
        const r=simulate(l,p);
        if(r.ok){winning++;if(!best||r.tick<best.tick||r.tick===best.tick&&delay<best.delay)best={tick:r.tick,delay,modes:p.modes.slice(),delays:p.delays.slice()};}
        return;
      }
      const max=l.trains[i].canDelay?l.limits:0;
      for(let t=0;t<=max;t++){p.delays[i]=t;eachTime(i+1,hasZero||t===0,delay+t);}
    }
    function eachMode(i){
      if(i===l.switches.length){eachTime(0,false,0);return;}
      for(let m=0;m<l.switches[i].modes.length;m++){p.modes[i]=m;eachMode(i+1);}
    }
    eachMode(0);
    return {best,winning};
  }
  G.NightRail={D,O,key,xy,offset,compile,defaultPlan,simulate,itinerary,solve};
})(typeof window==='undefined'?globalThis:window);
