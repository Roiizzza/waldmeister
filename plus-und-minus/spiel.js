// Spielsitzung: Zustand, Rückgängig, Online-Abgleich, Hilfe. Godot zeigt nur an, was hier entschieden wird.
(function () {
  'use strict';
  const L = window.LEVELS;
  let K = null, n = 0, S = null, alt = [], zuege = 0, ver = 0, fertig = false, modus = '', ich = 0, lauf = false;
  let aus = [], arbeiter = null, auftrag = 0, wartet = {}, hilfeVer = -1, gesagt = -1, hilfePlan, denkt = false, letztes = 0;
  const kopie = s => ({ b: s.b.slice(), f: s.f, p: s.p.slice() });
  const NAMEN = window.SPIEL.namen;

  function melde(e, netz) { // Ereignis an die Anzeige, beim Gastgeber auch an den Freund
    aus.push(e);
    if (modus === 'host' && netz !== false) FZ.send(JSON.stringify(Object.assign({ v: ver, z: stand() }, e)));
  }
  function stand() { return { n, S, zuege, ver, fertig, r: ich, lauf, tief: alt.length }; }
  function sicht() { return { S, auf: K.offen(S), zuege, fertig, tief: alt.length }; }
  function lade(nr) { n = nr; K = Kern(L[n]); S = K.start(); alt = []; zuege = 0; fertig = false; lauf = true; ver++; hilfeVer = -1; denkt = false; }
  function starte(nr) { lade(nr); melde({ t: 'level', n, a: sicht() }); }

  // Folgt jemand dem gemerkten Plan, bleibt der Rest gültig
  function planWeiter(pass) {
    if (hilfeVer !== ver - 1 || !hilfePlan || !hilfePlan.plan || !hilfePlan.plan.length || !pass(hilfePlan.plan[0])) return;
    hilfePlan = { plan: hilfePlan.plan.slice(1) }; hilfeVer = ver;
  }
  function gehe(r, c, still) {
    if (S.p[r] === c) return true;
    const p = K.pfad(r, S, c);
    if (!p) { if (!still) aus.push({ t: 'nein', c }); return false; }
    S = kopie(S); S.p[r] = c; ver++;
    planWeiter(p => p.t === 'geh' && p.r === r && p.c === c);
    melde({ t: 'geh', r, pfad: p, a: sicht() });
    return true;
  }
  function ziehe(z) {
    if (fertig || !z || z.b < 0 || z.b >= S.b.length || S.b[z.b] < 0) return false;
    const stehe = K.g === 0 ? K.moeglich(S, z.r, z.b).find(m => m.d === z.d && m.k === z.k) : K.moeglich(S, z.r, z.b).find(m => m.d === z.d && m.s === z.s) || (K.pfad(z.r, S, z.s) ? z : null);
    if (!stehe) return false;
    const an = K.pfad(z.r, S, stehe.s); if (!an) return false;
    const e = K.zug(S, z, S.p[1 - z.r]); if (!e) return false;
    alt.push(kopie(S)); if (alt.length > 400) alt.shift();
    const von = S.b[z.b];
    S = e.s; zuege++; ver++;
    planWeiter(p => p.t === 'zug' && p.r === z.r && p.b === z.b && p.d === z.d && (K.g ? p.s === z.s : p.k === z.k));
    fertig = K.gewonnen(S);
    melde({ t: 'zug', r: z.r, b: z.b, d: z.d, an, von, weg: e.weg, f: e.faellt, ende: S.p[z.r], a: sicht() });
    if (fertig) melde({ t: 'sieg', n, zuege, par: L[n].par });
    return true;
  }
  function befehl(b, r) { // r: Rolle dessen, der ihn gibt; -1 = darf beide
    if (!lauf && b.t !== 'level') return;
    const darf = b.r === 0 || b.r === 1 ? (r < 0 || b.r === r) : true;
    if (!darf) return;
    if (b.t === 'geh' && !fertig && Number.isInteger(b.c) && b.c >= 0 && b.c < K.N) gehe(b.r, b.c, r >= 0 && r !== ich);
    else if (b.t === 'zug') ziehe({ r: b.r, b: b.b | 0, d: b.d & 3, k: b.k | 0, s: b.s | 0 });
    else if (b.t === 'undo') { if (alt.length) { S = alt.pop(); zuege = Math.max(0, zuege - 1); fertig = false; ver++; melde({ t: 'zurueck', a: sicht() }); } }
    else if (b.t === 'neu') starte(n);
    else if (b.t === 'level') { if (L[b.n]) starte(b.n); }
    else if (b.t === 'weiter') { if (fertig && L[n + 1]) starte(n + 1); }
  }

  function loese(s, lv, max, fn) {
    if (!arbeiter) {
      arbeiter = new Worker('arbeiter.js');
      arbeiter.onmessage = e => { const f = wartet[e.data.id]; delete wartet[e.data.id]; if (f) f(e.data); };
    }
    wartet[++auftrag] = fn; arbeiter.postMessage({ id: auftrag, lv, s, max });
  }
  function satz(z, r) {
    const wer = NAMEN[z.r], du = r >= 0 && z.r === r;
    if (z.t === 'geh') {
      const platte = K.ch[z.c] === 'p';
      return (du ? 'Stell dich ' : wer + ' stellt sich ') + (platte ? 'auf diese Platte.' : K.g ? 'hierher, als Stopper oder aus dem Weg.' : 'hierher, dann ist der Weg frei.');
    }
    const was = K.g ? (z.r === 0 ? ['Stoß', 'stößt', ' ab'] : ['Zieh', 'zieht', ' an']) : (z.r === 0 ? ['Schieb', 'schiebt', ''] : ['Zieh', 'zieht', '']);
    const ding = K.g ? 'diesen Block' : 'diese Kiste';
    return (du ? was[0] + ' ' + ding : wer + ' ' + was[1] + ' ' + ding) + was[2] + '.';
  }
  function mitPlan(fn) {
    if (denkt || fertig || !lauf) return;
    if (hilfeVer === ver) return fn(hilfePlan);
    denkt = true; const v = ver; aus.push({ t: 'denkt', an: true });
    loese(S, L[n], 250000, e => {
      denkt = false; aus.push({ t: 'denkt', an: false });
      if (v !== ver) return;
      hilfeVer = ver; hilfePlan = e; fn(e);
    });
  }
  // Erster Tipp sagt nur, ob es noch lösbar ist. Der zweite zeigt den nächsten Schritt.
  function hilfe(r) {
    mitPlan(e => {
      const nochmal = gesagt === ver; gesagt = ver;
      if (!e.plan) return aus.push({ t: 'text', s: e.voll ? 'Das ist gerade zu verzwickt für mich. Nimm ein paar Züge zurück.' : 'Von hier geht es nicht mehr auf. Nimm Züge zurück und frag mich wieder.' });
      const m = e.plan.filter(z => z.t === 'zug').length;
      if (!nochmal) return aus.push({ t: 'text', s: `Noch lösbar, ${m === 1 ? 'ein Zug fehlt' : 'mindestens ' + m + ' Züge'}. Tipp nochmal für den nächsten Schritt.` });
      const z = e.plan[0], c = z.t === 'geh' ? z.c : S.b[z.b];
      const ziel = z.t === 'zug' ? (K.zug(S, z, S.p[1 - z.r]) || { weg: [c] }).weg.slice(-1)[0] : -1;
      aus.push({ t: 'zeig', s: satz(z, r), c, ziel, r: z.r });
    });
  }
  // Allein: Die KI macht mit der Figur r weiter, bis die andere gebraucht wird
  function kiZug(r) {
    if (modus !== 'solo') return;
    mitPlan(e => {
      if (!e.plan) return aus.push({ t: 'text', s: e.voll ? 'Das ist mir gerade zu verzwickt. Nimm ein paar Züge zurück.' : 'Von hier geht es nicht mehr auf. Nimm Züge zurück.' });
      if (!e.plan.length || e.plan[0].r !== r) return aus.push({ t: 'text', s: `${NAMEN[r]} wartet: Erst ist ${NAMEN[1 - r]} dran.` });
      let i = 0;
      for (const p = e.plan; i < p.length && p[i].r === r; i++) if (p[i].t === 'geh' ? !gehe(r, p[i].c, true) : !ziehe(p[i])) break;
      if (!i) aus.push({ t: 'text', s: `${NAMEN[r]} weiß gerade nicht weiter.` });
    });
  }

  function post(m) {
    if (m.t === '_auf') { aus.push({ t: 'verbunden' }); if (modus === 'host') sendeStand(); return; }
    if (m.t === '_abbruch') { modus = ''; lauf = false; aus.push({ t: 'abbruch' }); return; }
    if (m.t === '_weg') return;
    if (modus === 'host') {
      if (m.t === 'ping') return;
      if (m.t === 'wink') return void aus.push({ t: 'wink', c: m.c | 0, r: 1 - ich });
      if (m.t === 'bef' && m.b && typeof m.b === 'object' && !['level'].includes(m.b.t)) befehl(m.b, 1 - ich);
      return;
    }
    if (modus !== 'gast') return;
    if (m.t === 'wink') return void aus.push({ t: 'wink', c: m.c | 0, r: 1 - ich });
    const z = m.z; if (!z || !L[z.n] || !z.S || !Array.isArray(z.S.b)) return;
    if (!z.lauf) { if (lauf) { lauf = false; } aus.push({ t: 'warte' }); return; }
    const neueRolle = 1 - (z.r & 1), passt = lauf && z.n === n && z.ver === ver + 1 && neueRolle === ich, gleich = lauf && z.n === n && z.ver === ver && neueRolle === ich;
    if (gleich) { if (m.t === 'sieg') aus.push(m); return; }
    ich = neueRolle;
    if (z.n !== n || !K) K = Kern(L[z.n]);
    n = z.n; S = z.S; zuege = z.zuege; ver = z.ver; fertig = z.fertig; alt = { length: z.tief }; lauf = true;
    if (passt && m.t !== '_stand') { delete m.z; aus.push(m); }
    else { aus.push({ t: 'level', n, a: sicht() }); if (fertig) aus.push({ t: 'sieg', n, zuege, par: L[n].par }); }
  }
  function sendeStand() { if (modus === 'host') FZ.send(JSON.stringify({ t: '_stand', z: stand() })); }

  window.SP = {
    anzahl: () => L.length,
    info: () => JSON.stringify({ g: window.SPIEL.g, id: window.SPIEL.id, name: window.SPIEL.name, par: L.map(l => l.par) }),
    level: i => JSON.stringify(L[i]),
    modus(m, r) { modus = m; ich = r; lauf = false; aus = []; },
    ich: () => ich,
    raus() { if (modus === 'host' || modus === 'gast') FZ.schluss(); modus = ''; lauf = false; aus = []; },
    menue() { lauf = false; ver++; sendeStand(); },
    befehl(s) {
      const b = JSON.parse(s);
      if (modus === 'gast') FZ.send(JSON.stringify({ t: 'bef', b })); else befehl(b, modus === 'solo' ? -1 : ich);
    },
    moeglich: (r, b) => JSON.stringify(lauf && !fertig ? K.moeglich(S, r, b) : []),
    hilfe, kiZug,
    wink(c) { FZ.send(JSON.stringify({ t: 'wink', c })); },
    // Musterlösung eines Schaulevels als Ereignisliste
    demo(i) {
      const lv = window.SPIEL.demo[i], k = Kern(lv); let s = k.start(); const r = k.loese(s, 20000), e = [];
      const a = () => ({ S: s, auf: k.offen(s), zuege: 0, fertig: false, tief: 0 });
      e.push({ t: 'level', a: a() });
      for (const z of r.plan || []) {
        if (z.t === 'geh') { const p = k.pfad(z.r, s, z.c); s = kopie(s); s.p[z.r] = z.c; e.push({ t: 'geh', r: z.r, pfad: p, a: a(), s: K_satz(k, z) }); }
        else { const an = k.pfad(z.r, s, z.s), q = k.zug(s, z, s.p[1 - z.r]), von = s.b[z.b]; s = q.s; e.push({ t: 'zug', r: z.r, b: z.b, d: z.d, an, von, weg: q.weg, f: q.faellt, ende: s.p[z.r], a: a(), s: K_satz(k, z, q) }); }
      }
      return JSON.stringify({ lv, e });
    },
    hol() {
      const roh = window.FZ ? FZ.hol() : '';
      if (roh) { let l = []; try { l = JSON.parse(roh); } catch (e) {} for (const m of l) if (m && typeof m === 'object') post(m); }
      const jetzt = Date.now();
      if (jetzt - letztes > 1000) { letztes = jetzt; if (modus === 'host') sendeStand(); else if (modus === 'gast') FZ.send('{"t":"ping"}'); }
      if (!aus.length) return ''; const s = JSON.stringify(aus); aus = []; return s;
    },
    pruef: () => JSON.stringify({ n, S, zuege, ver, fertig, modus, ich, lauf }),
    plan: fn => mitPlan(fn) // für Tests
  };
  function K_satz(k, z, q) {
    const w = NAMEN[z.r];
    if (z.t === 'geh') return k.ch[z.c] === 'p' ? w + ' hält auf der Platte die Tür offen.' : k.g ? w + ' stellt sich als Stopper in den Weg.' : w + ' macht Platz.';
    if (q.faellt) return 'Ein Block im Loch wird zum Boden.';
    if (k.g) return z.r ? 'Minus zieht den Block zu sich heran.' : 'Plus stößt ab. Der Block rutscht, bis etwas im Weg steht.';
    return z.r ? 'Zug kann nur ziehen und geht dabei rückwärts.' : 'Schub kann nur schieben, von hinten.';
  }
})();
