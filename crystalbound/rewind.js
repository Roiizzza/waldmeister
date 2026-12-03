(function (G) {
  'use strict';
  const world = ['px','py','face','keys','bombs','sword','steps','hearts','relics','maxUnlocked','won','bonusCleared','journal'];
  const room = ['steps','tiles','blocks','items','enemies','boss','open','seq','toggle','cleared','stars','bestSteps','relicCollected'];
  function pick(obj, keys) { return Object.fromEntries(keys.map(k => [k, obj[k]])); }
  function capture(w) { return JSON.stringify([w.cur,pick(w,world),pick(w.rooms[w.cur],room)]); }
  function restore(w, raw) {
    const [id,ws,rs] = JSON.parse(raw);
    if (w.cur !== id) return false;
    Object.assign(w,ws);
    // bestSteps may have been absent when the turn was captured.
    if (!Object.hasOwn(rs,'bestSteps')) delete w.rooms[id].bestSteps;
    Object.assign(w.rooms[id],rs);
    G.Logic.recomputeBeams(w.rooms[id]);
    return true;
  }
  G.CrystalRewind = { capture, restore };
})(typeof window !== 'undefined' ? window : globalThis);
