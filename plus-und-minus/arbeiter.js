// Löser im Hintergrund, damit das Spiel nicht stockt
importScripts('kern.js');
onmessage = e => { const { id, lv, s, max } = e.data; const r = Kern(lv).loese(s, max); postMessage({ id, plan: r.plan, voll: r.voll }); };
