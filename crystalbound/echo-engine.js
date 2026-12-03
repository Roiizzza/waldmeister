(function (G) {
  'use strict';
  const dirs={ up:[0,-1], left:[-1,0], down:[0,1], right:[1,0] };
  const arrows={'↑':'up','←':'left','↓':'down','→':'right'};
  const plate = c => /^[abc]$/.test(c);
  const gate = c => /^[ABC]$/.test(c);
  function load(rows) {
    const h=rows.length,w=[...rows[0]].length,tiles=rows.flatMap(row=>[...row]);
    if (rows.some(row=>[...row].length!==w) || !tiles.includes('@') || !tiles.includes('X')) throw Error('Ungültiger Raum');
    const start=tiles.indexOf('@'), exit=tiles.indexOf('X'), boxes=[], gems=[];
    for (let p=0;p<tiles.length;p++) {
      if (tiles[p]==='O') boxes.push(p);
      if (tiles[p]==='*') gems.push(p);
      if ('@O*'.includes(tiles[p])) tiles[p]='.';
    }
    const portals=tiles.flatMap((c,i)=>c==='P'?[i]:[]);
    if (portals.length && portals.length !== 2) throw Error('Portale benötigen ein Paar');
    return {h,w,tiles,start,exit,boxes,gems,portals};
  }
  function initial(l) {return {p:l.start, echo:-1, boxes:l.boxes.slice(), gems:0};}
  function active(l,s,c) { const t=c.toLowerCase();return l.tiles[s.echo]===t||s.boxes.some(p=>l.tiles[p]===t); }
  function next(l,p,d) {const x=p%l.w+d[0],y=Math.floor(p/l.w)+d[1];return x<0||x>=l.w||y<0||y>=l.h?-1:y*l.w+x;}
  function open(l,s,p) {const c=l.tiles[p];return Boolean(c && c!=='#' && (!gate(c)||active(l,s,c)));}
  function move(l,s,cmd) {
    if(cmd==='echo') {
      return s.echo<0&&plate(l.tiles[s.p])?{...s,p:l.start,echo:s.p}:null;
    }
    if (!dirs[cmd] || arrows[l.tiles[s.p]] && arrows[l.tiles[s.p]]!==cmd) return null;
    const dest=next(l,s.p,dirs[cmd]);
    if(!open(l,s,dest))return null;
    let p=dest, boxes=s.boxes;
    if(boxes.includes(p)) {
      const after=next(l,p,dirs[cmd]);
      if(!open(l,s,after)||boxes.includes(after)||l.tiles[after]==='P'||l.tiles[after]==='X')return null;
      boxes=boxes.map(x=>x===p?after:x).sort((a,b)=>a-b);
    }
    if(l.tiles[p]==='P')p=l.portals.find(x=>x!==p);
    const gem=l.gems.indexOf(p);
    return {p,echo:s.echo,boxes,gems:gem>=0?s.gems|(1<<gem):s.gems};
  }
  function won(l,s){return s.p===l.exit && s.gems===(1<<l.gems.length)-1;}
  function solve(l,s=initial(l),allowEcho=true){
    const ops=[...Object.keys(dirs),...(allowEcho?['echo']:[])], key=s=>[s.p,s.echo,s.gems,...s.boxes].join(',');
    const root=key(s), seen=new Map([[root,null]]), queue=[[s,root]];
    for(let i=0;i<queue.length && i<180000;i++){
      const [m,from]=queue[i];
      if(won(l,m)){
        const res=[];let k=from;
        while(seen.get(k)){const [old,op]=seen.get(k);res.push(op);k=old;}
        return res.reverse();
      }
      for(const op of ops){const n=move(l,m,op);if(!n)continue;const k=key(n);if(seen.has(k))continue;seen.set(k,[from,op]);queue.push([n,k]);}
    }
    return null;
  }
  G.EchoEngine={load,initial,move,won,active,solve};
})(typeof window !== 'undefined' ? window : globalThis);
