// Regeln und Löser für „Schub & Zug“ (g=0) und „Plus & Minus“ (g=1). Läuft im Browser, im Worker und in Node.
// Felder: # Wand, . Boden, a nur Figur 0, b nur Figur 1, g Schiene (nur Blöcke), ~ Loch, D Tür, p Platte, x Ziel Farbe 0, y Ziel Farbe 1
(function (wurzel) {
  'use strict';
  function Kern(lv) {
    const g = lv.g, W = lv.karte[0].length, H = lv.karte.length, N = W * H, ch = lv.karte.join('');
    const farbe = lv.bloecke.map(b => b[1]);
    const nach = []; // Nachbarn je Richtung: rechts, links, unten, oben
    for (let c = 0; c < N; c++) { const x = c % W, y = c / W | 0; nach.push([x < W - 1 ? c + 1 : -1, x ? c - 1 : -1, y < H - 1 ? c + W : -1, y ? c - W : -1]); }
    const platten = [], ziele = [], loch = {};
    let nl = 0;
    for (let c = 0; c < N; c++) { if (ch[c] === 'p') platten.push(c); if (ch[c] === 'x' || ch[c] === 'y') ziele.push([c, ch[c] === 'x' ? 0 : 1]); if (ch[c] === '~') loch[c] = 1 << nl++; }
    const start = () => ({ b: lv.bloecke.map(b => b[0]), f: 0, p: lv.start.slice() });
    const block = (s, c) => s.b.indexOf(c);
    function offen(s, p0, p1) {
      if (!platten.length) return false;
      for (const c of platten) if (c !== p0 && c !== p1 && s.b.indexOf(c) < 0) return false;
      return true;
    }
    function gehbar(r, c, s, auf) { // ohne Blöcke
      const t = ch[c];
      if (t === '.' || t === 'p' || t === 'x' || t === 'y') return true;
      if (t === 'a') return r === 0; if (t === 'b') return r === 1;
      if (t === '~') return (s.f & loch[c]) !== 0;
      return t === 'D' && auf;
    }
    const gleitbar = (c, auf) => ch[c] !== '#' && (ch[c] !== 'D' || auf);
    // Alle Felder, die Figur r erreicht. Rückgabe: Vorgängerfeld je Feld (-2 = nicht erreichbar)
    function flut(r, s, andere) {
      const auf = offen(s, r ? andere : -1, r ? -1 : andere), v = new Int16Array(N).fill(-2), q = [s.p[r]];
      v[s.p[r]] = -1;
      for (let i = 0; i < q.length; i++) for (const n of nach[q[i]]) if (n >= 0 && v[n] === -2 && gehbar(r, n, s, auf) && s.b.indexOf(n) < 0) { v[n] = q[i]; q.push(n); }
      return v;
    }
    const rast = c => ch[c] !== 'D';
    // Zug ausführen. z = {r, b, d, k} (Schub/Zug) oder {r, b, d, s} (Magnet). andere: Feld des Partners oder -1.
    function zug(s, z, andere) {
      const b = s.b.slice(), t = { b, f: s.f, p: s.p.slice() }, r = z.r, d = z.d, weg = [];
      let c = b[z.b], faellt = false;
      const auf = ich => offen(t, r ? andere : ich, r ? ich : andere);
      const frei = (n, ich) => n >= 0 && gleitbar(n, auf(ich)) && b.indexOf(n) < 0 && n !== andere;
      if (g === 0) {
        let ich = r === 0 ? nach[c][d ^ 1] : nach[c][d];
        if (ich < 0) return null;
        for (let i = 0; i < z.k; i++) {
          if (r === 0) {
            const n = nach[c][d];
            if (!frei(n, ich) || !gehbar(0, c, t, auf(ich))) return null;
            ich = c; c = n; b[z.b] = c;
            if (ch[c] === '~' && !(t.f & loch[c])) { t.f |= loch[c]; b[z.b] = -1; faellt = true; weg.push(c); if (i < z.k - 1) return null; break; }
          } else {
            const n = nach[ich][d];
            if (n < 0 || n === andere || b.indexOf(n) >= 0 || !gehbar(1, n, t, auf(ich)) || !gleitbar(ich, true)) return null;
            c = ich; ich = n; b[z.b] = c;
          }
          weg.push(c);
        }
        if (!rast(ich)) return null;
        t.p[r] = ich;
      } else {
        const ich = z.s; t.p[r] = ich;
        // freie Sicht?
        let q = ich; const zu = r === 0 ? d : d ^ 1; let sicht = false;
        for (;;) { q = nach[q][zu]; if (q < 0 || !gleitbar(q, auf(ich))) break; if (q === c) { sicht = true; break; } if (b.indexOf(q) >= 0) break; }
        if (!sicht) return null;
        for (;;) {
          const n = nach[c][d];
          if (!frei(n, ich) || n === ich) break;
          c = n; b[z.b] = c; weg.push(c);
          if (ch[c] === '~' && !(t.f & loch[c])) { t.f |= loch[c]; b[z.b] = -1; faellt = true; break; }
        }
        if (!weg.length) return null;
      }
      t.p[1 - r] = andere < 0 ? s.p[1 - r] : andere;
      return { s: t, weg, faellt };
    }
    function gewonnen(s) { for (const [c, f] of ziele) { const i = s.b.indexOf(c); if (i < 0 || farbe[i] !== f) return false; } return true; }
    const anfang = (r, c, d) => r === 0 ? nach[c][d ^ 1] : nach[c][d]; // Standfeld für Schub/Zug
    // Alle Landefelder, auf die Figur r Block b bringen kann (mit den echten Positionen)
    function moeglich(s, r, b) {
      const c = s.b[b], aus = [], v = flut(r, s, s.p[1 - r]), da = {};
      if (c < 0) return aus;
      for (let d = 0; d < 4; d++) {
        if (g === 0) {
          const a = anfang(r, c, d);
          if (a < 0 || v[a] === -2 || !rast(a)) continue;
          for (let k = 1; k < 12; k++) { const e = zug(s, { r, b, d, k }, s.p[1 - r]); if (!e) { if (!rastpause(s, r, b, d, k)) break; continue; } aus.push({ r, b, d, k, s: a, z: e.weg[e.weg.length - 1], f: e.faellt }); if (e.faellt) break; }
        } else {
          let q = c;
          for (;;) {
            q = nach[q][r === 0 ? d ^ 1 : d]; if (q < 0 || ch[q] === '#' || s.b.indexOf(q) >= 0) break;
            if (v[q] === -2 || !rast(q)) continue;
            const e = zug(s, { r, b, d, s: q }, s.p[1 - r]); if (!e) continue;
            const z = e.weg[e.weg.length - 1]; if (da[z]) continue; da[z] = 1;
            aus.push({ r, b, d, s: q, z, f: e.faellt });
          }
        }
      }
      return aus;
    }
    // Schub endet auf einer Türschwelle: weiter prüfen, ob ein längerer Zug geht
    function rastpause(s, r, b, d, k) { return platten.length > 0 && k < 11 && zug(s, { r, b, d, k: k + 1 }, s.p[1 - r]) !== null; }

    // --- Löser: 0-1-Breitensuche über Blockzüge; Laufen kostet nichts ---
    function* loeser(von, max) {
      const nurB = s => offen(s, -1, -1);
      function marken(r, s) { // Zusammenhangsgebiet je Feld, Platten einzeln
        const auf = nurB(s), m = new Int16Array(N).fill(-1);
        for (let c = 0; c < N; c++) {
          if (m[c] >= 0 || !gehbar(r, c, s, auf) || s.b.indexOf(c) >= 0) continue;
          const q = [c]; m[c] = c;
          for (let i = 0; i < q.length; i++) for (const n of nach[q[i]]) if (n >= 0 && m[n] < 0 && gehbar(r, n, s, auf) && s.b.indexOf(n) < 0) { m[n] = c; q.push(n); }
        }
        return m;
      }
      const istP = c => ch[c] === 'p';
      function schluessel(s, m0, m1) {
        const k = []; for (let i = 0; i < s.b.length; i++) k.push(s.b[i] < 0 ? 4000 + farbe[i] * 1000 : s.b[i] + farbe[i] * 1000);
        k.sort((x, y) => x - y);
        const a = s.p[0], b = s.p[1];
        return k.join() + '|' + s.f + '|' + (istP(a) ? 500 + a : m0[a]) + '|' + (istP(b) ? 500 + b : m1[b]);
      }
      const knoten = []; let vorn = [0], hinten = [], tiefe = 0, zahl = 0;
      const gesehen = new Map();
      const m0 = marken(0, von), m1 = marken(1, von);
      knoten.push({ s: von, v: -1, e: null, m: [m0, m1], t: 0, fertig: false });
      gesehen.set(schluessel(von, m0, m1), 0);
      if (gewonnen(von)) return { plan: [], zahl: 1 };
      function neu(v, s, e, kosten) {
        const mm = kosten ? [marken(0, s), marken(1, s)] : knoten[v].m, key = schluessel(s, mm[0], mm[1]), t = tiefe + kosten, alt = gesehen.get(key);
        if (alt !== undefined && knoten[alt].t <= t) return false;
        gesehen.set(key, knoten.length); knoten.push({ s, v, e, m: mm, t, fertig: false });
        (kosten ? hinten : vorn).push(knoten.length - 1);
        return kosten && gewonnen(s);
      }
      function plan(i) {
        const kette = []; for (; i > 0; i = knoten[i].v) kette.unshift(knoten[i]);
        const aus = [];
        for (const k of kette) {
          const vor = knoten[k.v].s, e = k.e;
          if (!e.zug) { aus.push({ r: e.r, t: 'geh', c: k.s.p[e.r] }); continue; }
          const o = 1 - e.zug.r;
          if (vor.p[o] !== k.s.p[o]) aus.push({ r: o, t: 'geh', c: k.s.p[o] });
          aus.push(Object.assign({ t: 'zug' }, e.zug));
        }
        return aus;
      }
      while (vorn.length || hinten.length) {
        if (!vorn.length) { vorn = hinten; hinten = []; tiefe++; }
        const i = vorn.pop(), kn = knoten[i], s = kn.s;
        if (kn.fertig || kn.t < tiefe && false) continue;
        kn.fertig = true;
        if (++zahl > max) return { plan: null, zahl, voll: true };
        if (zahl % 400 === 0) yield zahl;
        const fl = [flut(0, s, s.p[1]), flut(1, s, s.p[0])];
        for (let r = 0; r < 2; r++) {
          const o = 1 - r, F = fl[r], O = fl[o];
          if (platten.length) { // kostenloses Umstellen auf Platten und in andere Gebiete
            const da = new Set();
            for (let c = 0; c < N; c++) {
              if (F[c] === -2 || c === s.p[r] || !rast(c)) continue;
              const k = istP(c) ? 500 + c : kn.m[r][c]; if (da.has(k)) continue; da.add(k);
              const p = s.p.slice(); p[r] = c; neu(i, { b: s.b, f: s.f, p }, { r }, 0);
            }
          }
          const festO = istP(s.p[o]);
          const probe = z => {
            // Partner aus dem Weg (oder auf seiner Platte)
            if (festO) { const e = zug(s, z, s.p[o]); if (e && neu(i, e.s, { zug: z }, 1)) return true; }
            else {
              const e = zug(s, z, -1);
              if (e) {
                const mo = marken(o, e.s), da = new Set();
                for (let j = -1; j < N; j++) {
                  const c = j < 0 ? s.p[o] : j;
                  if (O[c] === -2 || !rast(c) || istP(c) || e.weg.indexOf(c) >= 0 || mo[c] < 0 || da.has(mo[c])) continue;
                  const pr = zug(s, z, c); if (!pr || pr.weg.length !== e.weg.length) continue; // Partner stünde im Weg
                  da.add(mo[c]);
                  const t = { b: e.s.b, f: e.s.f, p: e.s.p.slice() }; t.p[o] = c;
                  if (neu(i, t, { zug: z }, 1)) return true;
                }
                if (g === 1) for (let j = 1; j < e.weg.length; j++) { // Partner als Stopper
                  const c = e.weg[j]; if (O[c] === -2 || !rast(c) || istP(c)) continue;
                  const f = zug(s, z, c); if (f && neu(i, f.s, { zug: z }, 1)) return true;
                }
              }
            }
            return false;
          };
          for (let b = 0; b < s.b.length; b++) {
            const c = s.b[b]; if (c < 0) continue;
            for (let d = 0; d < 4; d++) {
              if (g === 0) {
                const a = anfang(r, c, d); if (a < 0 || F[a] === -2 || !rast(a)) continue;
                for (let k = 1; k < 10; k++) { const w = zug(s, { r, b, d, k }, festO ? s.p[o] : -1); if (!w) { if (platten.length && zug(s, { r, b, d, k: k + 1 }, festO ? s.p[o] : -1)) continue; break; } if (probe({ r, b, d, k, s: a })) return { plan: plan(knoten.length - 1), zahl }; if (w.faellt) break; }
              } else {
                let q = c;
                for (;;) {
                  q = nach[q][r === 0 ? d ^ 1 : d]; if (q < 0 || ch[q] === '#' || s.b.indexOf(q) >= 0) break;
                  if (F[q] === -2 || !rast(q)) continue;
                  if (probe({ r, b, d, s: q })) return { plan: plan(knoten.length - 1), zahl };
                }
              }
            }
          }
        }
      }
      return { plan: null, zahl, voll: false };
    }
    function loese(s, max) { const l = loeser(s, max || 200000); let r; do r = l.next(); while (!r.done); return r.value; }
    function pfad(r, s, ziel) { const v = flut(r, s, s.p[1 - r]); if (v[ziel] === -2 || !rast(ziel)) return null; const p = [ziel]; while (v[p[0]] !== -1) p.unshift(v[p[0]]); return p; }
    return { g, W, H, N, ch, farbe, ziele, platten, start, offen: s => offen(s, s.p[0], s.p[1]), flut, zug, moeglich, gewonnen, loeser, loese, pfad, rast, gehbar };
  }
  wurzel.Kern = Kern;
  if (typeof module !== 'undefined') module.exports = Kern;
})(typeof self !== 'undefined' ? self : globalThis);
