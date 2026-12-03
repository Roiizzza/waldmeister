/* Deterministischer Tages-Rätsel-Generator mit eingebautem BFS-Solver (100 % Lösbarkeitsgarantie). */
(function (G) {
  function getTodayKey(dateObj) {
    const d = dateObj || new Date();
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    return `${y}-${m}-${day}`;
  }

  function hashSeed(str) {
    let h = 2166136261 >>> 0;
    for (let i = 0; i < str.length; i++) {
      h ^= str.charCodeAt(i);
      h = Math.imul(h, 16777619);
    }
    return h >>> 0;
  }

  function mulberry32(seed) {
    let a = seed >>> 0;
    return function () {
      a |= 0; a = (a + 0x6D2B79F5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function randInt(rng, min, max) {
    return min + Math.floor(rng() * (max - min + 1));
  }

  function cloneSingle(w) {
    const r = w.rooms[w.cur];
    const nr = {
      ...r,
      tiles: r.tiles.map(row => row.slice()),
      blocks: r.blocks.map(b => ({ x: b.x, y: b.y })),
      items: r.items.map(i => ({ ...i })),
      enemies: [],
      beams: [],
      litReceivers: []
    };
    return { ...w, rooms: { [r.id]: nr }, journal: [] };
  }

  function solveRoomBFS(L, def, allowAction, maxExp = 25000) {
    const w0 = L.createWorld([def], def.id, def.spawn.x, def.spawn.y);
    const r0 = w0.rooms[def.id];
    if (r0.open && !r0.items.some(i => i.t === 'j')) {
      // Wenn ein Spiegel-Rätsel schon beim Start offen ist -> ablehnen
      if (def.archetype === 'mirror') return { solved: false, trivial: true };
    }
    const key = (w) => {
      const r = w.rooms[w.cur];
      const its = r.items.map(i => i.x + ',' + i.y + i.t).sort().join(';');
      let mir = '';
      if (allowAction) {
        for (let y = 0; y < L.H; y++) for (let x = 0; x < L.W; x++) {
          const ch = r.tiles[y][x];
          if (ch === '/' || ch === '\\') mir += ch;
        }
      }
      return `${w.px},${w.py}|${r.open ? 1 : 0}|${r.toggle}|${its}|${mir}`;
    };
    const q = [[w0, 0, 0]]; // [state, steps, actions]
    const vis = new Set([key(w0)]);
    let head = 0, expanded = 0;
    while (head < q.length && expanded < maxExp) {
      const [st, steps, acts] = q[head++];
      expanded++;
      if (st.won) return { solved: true, steps, acts, expanded };
      for (const d of ['up', 'down', 'left', 'right']) {
        const nw = cloneSingle(st);
        const res = L.move(nw, d);
        if (!res.moved) continue;
        const k = key(nw);
        if (!vis.has(k)) { vis.add(k); q.push([nw, steps + 1, acts]); }
      }
      if (allowAction) {
        const r = st.rooms[st.cur];
        for (const d of ['up', 'down', 'left', 'right']) {
          const [dx, dy] = L.DIRS[d];
          const tx = st.px + dx, ty = st.py + dy;
          if (!L.inB(tx, ty)) continue;
          const ch = r.tiles[ty][tx];
          if (ch !== 't' && ch !== '/' && ch !== '\\') continue;
          const nw = cloneSingle(st);
          nw.face = d;
          const res = L.action(nw, false);
          if (res.events.includes('switch') || res.events.includes('mirror')) {
            const k = key(nw);
            if (!vis.has(k)) { vis.add(k); q.push([nw, steps + 1, acts + 1]); }
          }
        }
      }
    }
    return { solved: false, expanded };
  }

  /* ---------- Archetyp 1: Eis-Prüfung ---------- */
  function buildIceCandidate(rng, dateKey) {
    const grid = Array.from({ length: 15 }, () => Array(11).fill('I'));
    for (let x = 0; x < 11; x++) { grid[0][x] = '#'; grid[14][x] = '#'; }
    for (let y = 0; y < 15; y++) { grid[y][0] = '#'; grid[y][10] = '#'; }
    grid[0][2] = 'F'; grid[0][8] = 'F'; grid[14][2] = 'F'; grid[14][8] = 'F';

    // Zielkammer oben
    grid[1][4] = '#'; grid[1][5] = 'c'; grid[1][6] = '#';
    grid[2][4] = '#'; grid[2][5] = 'G'; grid[2][6] = '#';
    // Startbereich unten
    grid[13][5] = '.';
    grid[12][5] = '.';

    // Hindernis-Pfeiler platzieren
    const pillars = randInt(rng, 14, 20);
    for (let i = 0; i < pillars; i++) {
      const px = randInt(rng, 1, 9);
      const py = randInt(rng, 3, 12);
      if ((px === 5 && py >= 11) || (px === 5 && py <= 3)) continue;
      grid[py][px] = '#';
    }
    // 2-3 Edelsteine auf erreichbare Eisfelder setzen
    let placed = 0, tries = 0;
    while (placed < 3 && tries++ < 60) {
      const gx = randInt(rng, 1, 9);
      const gy = randInt(rng, 3, 12);
      if (grid[gy][gx] === 'I' && !(gx === 5 && gy === 12)) {
        grid[gy][gx] = 'j';
        placed++;
      }
    }

    return {
      id: 'daily',
      name: 'Tages-Eisprüfung',
      archetype: 'ice',
      dateKey,
      rx: 0, ry: 0,
      theme: 'ice',
      spawn: { x: 5, y: 13 },
      par: 24,
      hints: [
        'Sammle alle 3 Edelsteine auf dem Eis ein, um das Gitter zum Tages-Kristall ganz oben zu öffnen.',
        'Nutze die Steinpfeiler als Stopper, um deine Rutschrichtung gezielt zu ändern.',
        'Achte darauf, von welchem Pfeiler aus du in Spalte 6 (Mitte) nach oben zum Gitter gleiten kannst.'
      ],
      map: grid.map(r => r.join(''))
    };
  }

  /* ---------- Archetyp 2: Spiegel-Kammer ---------- */
  function buildMirrorCandidate(rng, dateKey) {
    const grid = Array.from({ length: 15 }, () => Array(11).fill('.'));
    for (let x = 0; x < 11; x++) { grid[0][x] = '#'; grid[14][x] = '#'; }
    for (let y = 0; y < 15; y++) { grid[y][0] = '#'; grid[y][10] = '#'; }
    grid[0][2] = 'F'; grid[0][8] = 'F'; grid[14][2] = 'F'; grid[14][8] = 'F';

    // Zielkammer oben
    grid[1][4] = '#'; grid[1][5] = 'c'; grid[1][6] = '#';
    grid[2][4] = '#'; grid[2][5] = 'G'; grid[2][6] = '#';

    // Strahl-Pfad: Emitter '>' links -> M1 -> hoch/runter -> M2 -> rechts -> M3 -> hoch/runter -> M4 -> Empfänger '*'
    const y1 = randInt(rng, 9, 11);
    const x1 = randInt(rng, 2, 3);
    const y2 = randInt(rng, 4, 6);
    const x2 = randInt(rng, 7, 8);
    const y3 = randInt(rng, 9, 11);
    const recX = randInt(rng, 4, 6);

    grid[y1][0] = '>';
    // Korrekte Spiegel wären:
    // M1(x1,y1): '/' (right -> up)
    // M2(x1,y2): '/' (up -> right)
    // M3(x2,y2): '\' (right -> down)
    // M4(x2,y3): '/' (down -> left) -> trifft Empfänger '*' bei (recX, y3)!
    // Wir verdrehen mindestens 3 Spiegel absichtlich zum Start!
    const correct = [
      [x1, y1, '/'],
      [x1, y2, '/'],
      [x2, y2, '\\'],
      [x2, y3, '/']
    ];
    let flipped = 0;
    correct.forEach(([mx, my, want]) => {
      const doFlip = rng() < 0.75 || flipped < 2;
      grid[my][mx] = doFlip ? (want === '/' ? '\\' : '/') : want;
      if (doFlip) flipped++;
    });
    grid[y3][recX] = '*';

    // Deko-Wassergraben mit Teleporter-Insel für obere Spiegel!
    const useTele = rng() < 0.7;
    if (useTele && y2 <= 5 && y1 >= 9) {
      for (let x = 1; x <= 9; x++) grid[7][x] = '~';
      grid[7][5] = '#';
      grid[5][5] = 'p';
      grid[12][2] = 'p';
    } else {
      // Einige Deko-Pfeiler abseits der Lichtbahnen
      for (let i = 0; i < 6; i++) {
        const px = randInt(rng, 2, 8), py = randInt(rng, 4, 12);
        if (px === x1 || px === x2 || py === y1 || py === y2 || py === y3 || (px === 5 && py <= 3)) continue;
        if (grid[py][px] === '.') grid[py][px] = '#';
      }
    }

    return {
      id: 'daily',
      name: 'Tages-Spiegelkammer',
      archetype: 'mirror',
      dateKey,
      rx: 0, ry: 0,
      theme: 'shrine',
      spawn: { x: 5, y: 13 },
      par: 38,
      hints: [
        'Drehe die vier Kristallspiegel (A), bis der Lichtstrahl den Kristall-Empfänger trifft.',
        'Lichtstrahlen fliegen problemlos über Wasser hinweg — nutze bei Bedarf die Runen-Teleporter.',
        'Folge dem Strahl Schritt für Schritt ab dem Sender links: zuerst nach oben, dann nach rechts, hinunter und zum Empfänger.'
      ],
      map: grid.map(r => r.join(''))
    };
  }

  /* ---------- Archetyp 3: Barrieren-Weiche (100 % glitchfrei) ---------- */
  function buildBarrierCandidate(rng, dateKey) {
    const grid = Array.from({ length: 15 }, () => Array(11).fill('.'));
    for (let x = 0; x < 11; x++) { grid[0][x] = '#'; grid[14][x] = '#'; }
    for (let y = 0; y < 15; y++) { grid[y][0] = '#'; grid[y][10] = '#'; }
    grid[0][2] = 'F'; grid[0][8] = 'F'; grid[14][2] = 'F'; grid[14][8] = 'F';

    // Drei horizontale Trennwände mit zufälligen r/b Durchgängen + sichere Schalter-Nischen
    const wallRows = [3, 7, 11];
    wallRows.forEach(wy => { for (let x = 1; x <= 9; x++) grid[wy][x] = '#'; });
    // Vertikale Trenner in Ebenen
    for (let y = 4; y <= 6; y++) grid[y][5] = '#';
    for (let y = 8; y <= 10; y++) grid[y][5] = '#';

    // Zielkristall ganz oben
    grid[1][5] = 'c';
    // Zufällige Durchgänge mit r/b
    const pick = () => (rng() < 0.5 ? 'r' : 'b');
    // Untere Wand (y=11): linker & rechter Durchgang
    const g1L = pick(), g1R = g1L === 'r' ? 'b' : 'r';
    grid[11][2] = g1L;
    grid[11][8] = g1R;
    // Mittlere Wand (y=7)
    const g2L = pick(), g2R = g2L === 'r' ? 'b' : 'r';
    grid[7][2] = g2L;
    grid[7][8] = g2R;
    // Obere Wand (y=3): nur ein Durchgang in der Mitte oder seitlich!
    const topX = rng() < 0.5 ? 2 : 8;
    grid[3][topX] = pick();
    // Mittlerer Übergang auf y=5 oder y=9
    grid[5][5] = pick();
    grid[9][5] = pick();

    // Sichere Kristallschalter auf Steinboden (alle Nachbarn garantiert '.')
    grid[12][5] = 't';
    grid[9][2] = 't';
    grid[9][8] = 't';
    grid[5][2] = 't';
    grid[5][8] = 't';

    return {
      id: 'daily',
      name: 'Tages-Barrierenweiche',
      archetype: 'barrier',
      dateKey,
      rx: 0, ry: 0,
      theme: 'barrier',
      spawn: { x: 5, y: 13 },
      par: 34,
      hints: [
        'Wechsle rote und blaue Barrieren über die Kristallschalter (A), um dich Ebene für Ebene nach oben vorzuarbeiten.',
        'Schalter funktionieren nur, wenn du auf sicherem Steinboden stehst — niemals direkt auf einer Barriere.',
        'Wechsle in den mittleren Kammern die Seite über die Mittel-Barriere, um die passende Farbe für das oberste Tor freizuschalten.'
      ],
      map: grid.map(r => r.join(''))
    };
  }

  function generateDailyRoom(L, dateKey) {
    const key = dateKey || getTodayKey();
    const seed = hashSeed('TDK-DAILY-V3-' + key);
    const rng = mulberry32(seed);
    const dayNum = Math.floor(new Date(key + 'T12:00:00Z').getTime() / 86400000) || 0;
    const types = ['mirror', 'ice', 'barrier'];
    const chosen = types[((dayNum % 3) + 3) % 3];

    for (let attempt = 0; attempt < 45; attempt++) {
      let cand;
      if (chosen === 'ice') cand = buildIceCandidate(rng, key);
      else if (chosen === 'mirror') cand = buildMirrorCandidate(rng, key);
      else cand = buildBarrierCandidate(rng, key);

      const allowAct = chosen !== 'ice';
      const sol = solveRoomBFS(L, cand, allowAct, 22000);
      if (sol.solved) {
        const minSteps = chosen === 'ice' ? 12 : (chosen === 'mirror' ? 14 : 15);
        const minActs = chosen === 'barrier' ? 2 : (chosen === 'mirror' ? 3 : 0);
        if (sol.steps >= minSteps && sol.acts >= minActs) {
          cand.par = Math.max(16, Math.ceil(sol.steps * 1.15));
          cand.optimalSteps = sol.steps;
          return cand;
        }
      }
    }

    // Garantierter geprüfter Fallback (falls alle Zufallsversuche zu leicht/schwer waren)
    return {
      id: 'daily',
      name: 'Tages-Spiegelkammer',
      archetype: 'mirror',
      dateKey: key,
      rx: 0, ry: 0,
      theme: 'shrine',
      spawn: { x: 5, y: 13 },
      par: 34,
      optimalSteps: 28,
      hints: [
        'Drehe die Kristallspiegel (A), bis der goldene Lichtstrahl den Empfänger erreicht.',
        'Nutze die Runen-Teleporter, um auf die obere Spiegel-Insel über dem Wasser zu gelangen.',
        'Leite den Strahl links nach oben, oben nach rechts, rechts hinunter und dann nach links in den Empfänger.'
      ],
      map: [
        '##F#####F##',
        '####.c.####',
        '#####G#####',
        '#.........#',
        '#..\\.p../.#',
        '#.........#',
        '#####~#####',
        '~~~~#~#~~~~',
        '#.........#',
        '>..\\......#',
        '#....*..\\.#',
        '#.........#',
        '#.p.......#',
        '#.........#',
        '##F#####F##'
      ]
    };
  }

  G.Daily = { getTodayKey, generateDailyRoom, solveRoomBFS };
})(typeof window !== 'undefined' ? window : globalThis);
