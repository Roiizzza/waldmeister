/* Reine Spiellogik v3 (ohne DOM), damit alle Rätsel, Boss-Phasen und Tages-Rätsel per Node verifiziert werden können. */
(function (G) {
  const W = 11, H = 15;
  const DIRS = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] };
  const DIR_LIST = ['up', 'right', 'down', 'left'];
  const EMIT_DIR = { '^': 'up', v: 'down', '<': 'left', '>': 'right' };
  const SOLID = '#F~Dmt1234o^v<>/\\*';   // nie begehbar (F=Wandfackel, ^v<>=Lichtsender, /\=Spiegel, *=Empfänger)
  const NOBLOCK = 'xopqS';               // Blöcke dürfen nicht auf brüchigem Boden, Abgrund, Teleportern oder Portal landen

  function parseRoom(def) {
    const tiles = [], blocks = [], items = [], enemies = [];
    if (def.map.length !== H) throw new Error(def.id + ' hat ' + def.map.length + ' Zeilen');
    def.map.forEach((row, y) => {
      if (row.length !== W) throw new Error(def.id + ' Zeile ' + y + ' hat Länge ' + row.length);
      tiles.push([]);
      [...row].forEach((ch, x) => {
        let t = ch;
        if (ch === 'B') { blocks.push({ x, y }); t = '.'; }
        else if (ch === 'k' || ch === 'w' || ch === 'c' || ch === 'j' || ch === 'R') {
          items.push({ x, y, t: ch }); t = '.';
        }
        else if (ch === 'e') { enemies.push({ x, y, sx: x, sy: y, ax: 'x', d: 1, alive: true }); t = '.'; }
        else if (ch === 'E') { enemies.push({ x, y, sx: x, sy: y, ax: 'y', d: 1, alive: true }); t = '.'; }
        tiles[y].push(t);
      });
    });

    const boss = def.boss ? createBossState(def.boss) : null;
    const room = {
      id: def.id,
      name: def.name,
      rx: def.rx,
      ry: def.ry,
      theme: def.theme || 'stone',
      bonus: !!def.bonus,
      def,
      tiles,
      blocks,
      items,
      enemies,
      boss,
      beams: [],
      litReceivers: [],
      open: false,
      cleared: false,
      visited: false,
      steps: 0,
      timeMs: 0,
      stars: 0,
      seq: 0,
      toggle: 0,
      order: def.order || null,
      text: def.text || '',
      hints: def.hints || [],
      par: def.par || null,
      entry: def.spawn ? { x: def.spawn.x, y: def.spawn.y } : null
    };
    recomputeBeams(room);
    return room;
  }

  function createBossState(cfg) {
    return {
      active: true,
      defeated: false,
      hp: 3,
      maxHp: 3,
      phase: 1,
      x: cfg.x || 5,
      y: cfg.y || 4,
      shield: true,
      stunTimer: 0,
      beamHold: 0,
      attackTimer: 2.2,
      attackPhase: 'idle', // 'idle' | 'warn' | 'strike'
      attackZones: [],
      patternIdx: 0
    };
  }

  function createWorld(defs, startId, sx, sy) {
    const rooms = {};
    defs.forEach(d => { rooms[d.id] = parseRoom(d); });
    const w = {
      rooms,
      cur: startId,
      px: sx,
      py: sy,
      face: 'up',
      keys: 0,
      sword: false,
      hearts: 3,
      relics: 0,
      won: false,
      bonusCleared: false,
      journal: [],
      steps: 0,
      elapsedMs: 0,
      hintsUsed: 0,
      roomHints: {}
    };
    rooms[startId].entry = { x: sx, y: sy };
    rooms[startId].visited = true;
    return w;
  }

  const inB = (x, y) => x >= 0 && y >= 0 && x < W && y < H;
  const isEdge = (x, y) => x === 0 || y === 0 || x === W - 1 || y === H - 1;
  const blockAt = (r, x, y) => r.blocks.find(b => b.x === x && b.y === y);
  const itemAt = (r, x, y) => r.items.find(i => i.x === x && i.y === y);
  const enemyAt = (r, x, y) => r.enemies.find(e => e.alive && e.x === x && e.y === y);

  function isBarrierSolid(r, t) {
    if (t === 'r') return r.toggle === 0;
    if (t === 'b') return r.toggle === 1;
    return false;
  }

  function bossOccupies(r, x, y) {
    return r.boss && r.boss.active && !r.boss.defeated && r.boss.x === x && r.boss.y === y;
  }

  function walkable(r, x, y) {
    if (!inB(x, y)) return false;
    const t = r.tiles[y][x];
    if (SOLID.includes(t)) return false;
    if (t === 'G' && !r.open) return false;
    if (isBarrierSolid(r, t)) return false;
    if (blockAt(r, x, y)) return false;
    if (bossOccupies(r, x, y)) return false;
    return true;
  }

  function blockFree(r, x, y) {
    if (!walkable(r, x, y)) return false;
    if (isEdge(x, y)) return false;
    const t = r.tiles[y][x];
    if (NOBLOCK.includes(t) || t === 't') return false;
    if (itemAt(r, x, y) || enemyAt(r, x, y)) return false;
    return true;
  }

  /* ---------- Lichtstrahl-Raycaster ---------- */
  function reflectDir(mirror, dir) {
    // '/' : up<->right, down<->left
    // '\' : up<->left, down<->right
    if (mirror === '/') {
      if (dir === 'up') return 'right';
      if (dir === 'right') return 'up';
      if (dir === 'down') return 'left';
      if (dir === 'left') return 'down';
    } else {
      if (dir === 'up') return 'left';
      if (dir === 'left') return 'up';
      if (dir === 'down') return 'right';
      if (dir === 'right') return 'down';
    }
    return dir;
  }

  function recomputeBeams(r) {
    const segments = [];
    const lit = new Set();
    let bossHit = false;

    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const startDir = EMIT_DIR[r.tiles[y][x]];
        if (!startDir) continue;
        let cx = x, cy = y, dir = startDir;
        let guard = 0;
        const visitedRay = new Set();

        while (guard++ < 120) {
          const rk = cx + ',' + cy + ',' + dir;
          if (visitedRay.has(rk)) break;
          visitedRay.add(rk);

          const [dx, dy] = DIRS[dir];
          const nx = cx + dx, ny = cy + dy;
          if (!inB(nx, ny)) break;

          segments.push({ x1: cx, y1: cy, x2: nx, y2: ny });

          if (bossOccupies(r, nx, ny)) {
            bossHit = true;
            break;
          }
          if (blockAt(r, nx, ny)) break;

          const t = r.tiles[ny][nx];
          if (t === '/' || t === '\\') {
            dir = reflectDir(t, dir);
            cx = nx; cy = ny;
            continue;
          }
          if (t === '*') {
            lit.add(nx + ',' + ny);
            break;
          }
          if (t === '#' || t === 'F' || t === 'D' || t === 'm' || t === 't' || '1234^v<>'.includes(t)) break;
          if (t === 'G' && !r.open) break;
          if (isBarrierSolid(r, t)) break;

          cx = nx; cy = ny;
        }
      }
    }

    r.beams = segments;
    r.litReceivers = [...lit];
    r.bossBeamHit = bossHit;
    return { segments, lit, bossHit };
  }

  function countTotalStars(w) {
    return Object.values(w.rooms).reduce((acc, r) => acc + (r.bonus ? 0 : (r.stars || 0)), 0);
  }

  function isBonusUnlocked(w) {
    return !!(w.won || w.relics >= 3 || countTotalStars(w) >= 18);
  }

  function calcStars(r, hintsInRoom) {
    if (!r.cleared) return 0;
    const h = hintsInRoom || 0;
    const par = r.par || 50;
    if (h === 0 && r.steps <= par) return 3;
    if (h <= 1 || r.steps <= Math.ceil(par * 1.35)) return 2;
    return 1;
  }

  function markRoomCleared(w, r) {
    r.cleared = true;
    const h = (w.roomHints && w.roomHints[r.id]) || 0;
    const s = calcStars(r, h);
    if (s > (r.stars || 0)) r.stars = s;
  }

  function checkRoomLocks(w, r, res) {
    recomputeBeams(r);
    if (r.boss && !r.boss.defeated) return; // Boss-Raum öffnet Tor erst nach Boss-Sieg
    if (r.open) return;

    let plates = 0, platesOk = true;
    let receivers = 0, receiversOk = true;
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const t = r.tiles[y][x];
        if (t === 'P') { plates++; if (!blockAt(r, x, y)) platesOk = false; }
        if (t === '*') { receivers++; if (!r.litReceivers.includes(x + ',' + y)) receiversOk = false; }
      }
    }
    const hasCondition = plates > 0 || receivers > 0;
    if (hasCondition && platesOk && receiversOk) {
      r.open = true;
      markRoomCleared(w, r);
      recomputeBeams(r);
      if (res) res.events.push('gate');
    }
  }

  function removeBlock(r, b) {
    const idx = r.blocks.indexOf(b);
    if (idx > -1) r.blocks.splice(idx, 1);
  }

  function pushBlock(r, b, dx, dy, res) {
    const bx = b.x + dx, by = b.y + dy;
    if (!inB(bx, by)) return false;
    if (r.tiles[by][bx] === '~') {
      removeBlock(r, b);
      r.tiles[by][bx] = '=';
      res.events.push('splash');
      res.splashPos = { x: bx, y: by };
      return true;
    }
    if (!blockFree(r, bx, by)) return false;
    b.x = bx; b.y = by;
    let slid = false;
    while (r.tiles[b.y][b.x] === 'I') {
      const ax = b.x + dx, ay = b.y + dy;
      if (!inB(ax, ay)) break;
      if (r.tiles[ay][ax] === '~') {
        removeBlock(r, b);
        r.tiles[ay][ax] = '=';
        res.events.push('splash');
        res.splashPos = { x: ax, y: ay };
        return true;
      }
      if (!blockFree(r, ax, ay)) break;
      b.x = ax; b.y = ay;
      slid = true;
    }
    res.events.push(slid ? 'slide' : 'push');
    res.pushedPos = { x: b.x, y: b.y };
    return true;
  }

  function findTeleporterPartner(r, ch, x, y) {
    for (let ty = 0; ty < H; ty++) {
      for (let tx = 0; tx < W; tx++) {
        if (r.tiles[ty][tx] === ch && (tx !== x || ty !== y)) return { x: tx, y: ty };
      }
    }
    return null;
  }

  function collect(w, res) {
    const r = w.rooms[w.cur];
    const it = itemAt(r, w.px, w.py);
    if (!it) return;
    r.items.splice(r.items.indexOf(it), 1);
    res.collected = { x: it.x, y: it.y, t: it.t };
    if (it.t === 'k') {
      w.keys++;
      res.events.push('key');
      if (!r.tiles.some(row => row.includes('G'))) markRoomCleared(w, r);
    } else if (it.t === 'w') {
      w.sword = true;
      res.events.push('sword');
    } else if (it.t === 'R') {
      w.relics = (w.relics || 0) + 1;
      res.events.push('relic');
      if (r.bonus) {
        w.bonusCleared = true;
        markRoomCleared(w, r);
        res.events.push('bonus_clear');
      }
    } else if (it.t === 'c') {
      w.won = true;
      markRoomCleared(w, r);
      res.events.push('crystal');
    } else if (it.t === 'j') {
      res.events.push('gem');
      if (!r.items.some(i => i.t === 'j')) {
        r.open = true;
        markRoomCleared(w, r);
        res.events.push('gate');
      }
    }
  }

  function restoreCrumbleOnReentry(nr) {
    if (!nr.open && !nr.cleared) return;
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        if (nr.def.map[y][x] === 'x' && nr.tiles[y][x] === 'o') nr.tiles[y][x] = 'x';
      }
    }
  }

  function move(w, dir) {
    const r = w.rooms[w.cur], [dx, dy] = DIRS[dir];
    w.face = dir;
    const res = { moved: false, path: [], events: [] };
    const nx = w.px + dx, ny = w.py + dy;

    if (!inB(nx, ny)) {
      // Aus Bonus-Raum nach Süden zurück in die Vorhalle
      if (r.bonus && dir === 'down' && w.rooms.r0) {
        const home = w.rooms.r0;
        w.cur = 'r0';
        w.px = 8; w.py = 13;
        home.entry = { x: 8, y: 13 };
        res.moved = true; res.room = true; res.dir = dir;
        res.fromRoom = r.id; res.toRoom = 'r0';
        res.path = [{ x: 8, y: 13 }];
        return res;
      }
      const nr = Object.values(w.rooms).find(o => !o.bonus && o.rx === r.rx + dx && o.ry === r.ry + dy);
      if (!nr) return res;
      const tx = (nx + W) % W, ty = (ny + H) % H;
      restoreCrumbleOnReentry(nr);
      if (!walkable(nr, tx, ty)) return res;
      if (r.def.clearOnExit && r.def.clearOnExit === dir) markRoomCleared(w, r);
      w.cur = nr.id;
      w.px = tx; w.py = ty;
      nr.entry = { x: tx, y: ty };
      nr.visited = true;
      recomputeBeams(nr);
      res.moved = true;
      res.room = true;
      res.dir = dir;
      res.fromRoom = r.id;
      res.toRoom = nr.id;
      res.path = [{ x: tx, y: ty }];
      collect(w, res);
      w.steps++;
      nr.steps++;
      return res;
    }

    if (r.tiles[ny][nx] === 'D') {
      if (w.keys > 0) {
        w.keys--;
        r.tiles[ny][nx] = '.';
        if (r.id === 'r0' || r.id === 'r1') markRoomCleared(w, r);
        recomputeBeams(r);
        res.events.push('door');
        res.doorPos = { x: nx, y: ny };
      } else {
        res.events.push('locked');
      }
      return res;
    }

    // Bonus-Portal S in Vorhalle
    if (r.tiles[ny][nx] === 'S') {
      if (isBonusUnlocked(w) && w.rooms.r12) {
        const br = w.rooms.r12;
        w.cur = 'r12';
        w.px = br.def.spawn.x;
        w.py = br.def.spawn.y;
        br.entry = { x: w.px, y: w.py };
        br.visited = true;
        recomputeBeams(br);
        res.moved = true;
        res.room = true;
        res.teleport = true;
        res.fromRoom = r.id;
        res.toRoom = 'r12';
        res.events.push('teleport');
        return res;
      } else {
        res.events.push('bonus_locked');
        return res;
      }
    }

    const b = blockAt(r, nx, ny);
    if (b) {
      if (!pushBlock(r, b, dx, dy, res)) {
        res.events.push('stuck');
        return res;
      }
    } else if (!walkable(r, nx, ny)) {
      return res;
    }

    const ox = w.px, oy = w.py;
    let x = nx, y = ny;
    res.path.push({ x, y });
    let slidPlayer = false;
    while (r.tiles[y][x] === 'I') {
      const ax = x + dx, ay = y + dy;
      if (!walkable(r, ax, ay)) break;
      x = ax; y = ay;
      res.path.push({ x, y });
      slidPlayer = true;
    }
    if (slidPlayer) res.events.push('ice');

    res.path.forEach(p => { w.px = p.x; w.py = p.y; collect(w, res); });
    w.px = x; w.py = y;

    if (r.tiles[oy][ox] === 'x') {
      r.tiles[oy][ox] = 'o';
      res.events.push('crumble');
      res.crumbled = { x: ox, y: oy };
    }

    // Runen-Teleporter (p / q)
    const landed = r.tiles[y][x];
    if (landed === 'p' || landed === 'q') {
      const partner = findTeleporterPartner(r, landed, x, y);
      if (partner && walkable(r, partner.x, partner.y)) {
        res.teleportFrom = { x, y };
        w.px = partner.x;
        w.py = partner.y;
        res.teleportTo = { x: partner.x, y: partner.y };
        res.events.push('teleport');
        collect(w, res);
      }
    }

    res.moved = true;
    w.steps++;
    r.steps++;
    checkRoomLocks(w, r, res);
    return res;
  }

  function press(w, r, n, res) {
    if (!r.order) return;
    if (r.open) { res.events.push('ding'); return; }
    if (r.order[r.seq] === n) {
      r.seq++;
      res.events.push('ding');
      res.progress = r.seq;
      if (r.seq === r.order.length) {
        r.open = true;
        markRoomCleared(w, r);
        res.events.push('gate');
      }
    } else {
      r.seq = 0;
      res.events.push('buzz');
      res.progress = 0;
    }
  }

  function classifyTarget(w, x, y) {
    const r = w.rooms[w.cur];
    if (!inB(x, y)) return null;
    if (bossOccupies(r, x, y) && !r.boss.shield) return { kind: 'boss', x, y, prio: 1 };
    if (w.sword && enemyAt(r, x, y)) return { kind: 'enemy', x, y, prio: 1 };
    const t = r.tiles[y][x];
    if (t === '/' || t === '\\') return { kind: 'mirror', x, y, prio: 2 };
    if (t === 'm') return { kind: 'tablet', x, y, prio: 2 };
    if (t === 't') return { kind: 'toggle', x, y, prio: 3 };
    if (t === '1' || t === '2' || t === '3' || t === '4') return { kind: 'color', x, y, sw: +t, prio: 4 };
    return null;
  }

  function findInteractable(w) {
    const [fdx, fdy] = DIRS[w.face];
    const front = classifyTarget(w, w.px + fdx, w.py + fdy);
    if (front) return { ...front, dir: w.face };
    let best = null;
    for (const d of DIR_LIST) {
      const [dx, dy] = DIRS[d];
      const cand = classifyTarget(w, w.px + dx, w.py + dy);
      if (cand && (!best || cand.prio < best.prio)) best = { ...cand, dir: d };
    }
    return best;
  }

  function canSafelyToggle(w) {
    const r = w.rooms[w.cur];
    const nextToggle = r.toggle ^ 1;
    const willBeSolid = (t) => (t === 'r' && nextToggle === 0) || (t === 'b' && nextToggle === 1);
    if (willBeSolid(r.tiles[w.py][w.px])) return { ok: false, reason: 'player' };
    for (const b of r.blocks) {
      if (willBeSolid(r.tiles[b.y][b.x])) return { ok: false, reason: 'block' };
    }
    return { ok: true };
  }

  /* ---------- Boss-Kampf Logik (Kristallwächter in r11) ---------- */
  function damageBoss(w, r, res) {
    const boss = r.boss;
    if (!boss || boss.defeated || boss.shield) return false;
    boss.hp--;
    boss.beamHold = 0;
    boss.stunTimer = 0;
    boss.attackZones = [];
    boss.attackPhase = 'idle';
    boss.attackTimer = 1.9;
    res.events.push('boss_hit');
    res.bossPos = { x: boss.x, y: boss.y };

    if (boss.hp <= 0) {
      boss.defeated = true;
      boss.active = false;
      r.open = true;
      recomputeBeams(r);
      res.events.push('boss_defeat', 'gate');
      return true;
    }

    // Nächste Phase: Boss versetzt sich & verdreht Spiegel!
    boss.phase = 4 - boss.hp; // Phase 2 bei 2 HP, Phase 3 bei 1 HP
    boss.shield = true;
    if (boss.phase === 2) {
      boss.x = 7; boss.y = 5;
      // Spiegel zurückdrehen für Phase 2 (Spieler muss Licht auf (7,5) lenken)
      flipMirrorAt(r, 2, 7, '\\');
      flipMirrorAt(r, 8, 7, '/');
    } else if (boss.phase === 3) {
      boss.x = 5; boss.y = 5;
      flipMirrorAt(r, 2, 7, '\\');
      flipMirrorAt(r, 8, 7, '/');
    }
    recomputeBeams(r);
    return true;
  }

  function flipMirrorAt(r, x, y, ch) {
    if (inB(x, y) && (r.tiles[y][x] === '/' || r.tiles[y][x] === '\\')) {
      r.tiles[y][x] = ch;
    }
  }

  function buildBossAttackZones(boss) {
    const zones = [];
    const pat = boss.patternIdx % 3;
    if (pat === 0) {
      // Vertikale Kristall-Spalte unter dem Boss + Nachbarspalte
      for (let y = boss.y + 1; y <= 13; y++) zones.push({ x: boss.x, y });
    } else if (pat === 1) {
      // Querbalken auf Höhe y=8 und y=10 (mit sicherer Lücke!)
      const row = boss.phase === 3 ? 9 : 8;
      for (let x = 1; x <= 9; x++) {
        if (x !== 2 && x !== 8) zones.push({ x, y: row });
      }
    } else {
      // Schachbrett-Kristallfeld rund um die Mitte (immer sichere Felder!)
      for (let y = 7; y <= 12; y++) {
        for (let x = 2; x <= 8; x++) {
          if ((x + y) % 2 === 0 && !(x === 2 && y === 7) && !(x === 8 && y === 7)) {
            zones.push({ x, y });
          }
        }
      }
    }
    boss.patternIdx++;
    return zones;
  }

  function tickBoss(w, dt) {
    const r = w.rooms[w.cur];
    const boss = r.boss;
    const res = { events: [] };
    if (!boss || !boss.active || boss.defeated) return res;

    // 1. Prüfen ob Lichtstrahl den Boss trifft -> Schild brechen!
    recomputeBeams(r);
    if (r.bossBeamHit) {
      if (boss.shield) {
        boss.shield = false;
        boss.stunTimer = 5.0;
        boss.beamHold = 0;
        boss.attackPhase = 'idle';
        boss.attackZones = [];
        res.events.push('boss_shield_break');
        res.bossPos = { x: boss.x, y: boss.y };
        return res;
      } else {
        // Anhaltender Lichtstrahl verletzt den Boss auch ohne Schwert nach 1.1s!
        boss.beamHold += dt;
        if (boss.beamHold >= 1.1) {
          damageBoss(w, r, res);
          return res;
        }
      }
    } else if (!boss.shield) {
      boss.stunTimer -= dt;
      if (boss.stunTimer <= 0) {
        boss.shield = true;
        boss.attackTimer = 1.4;
        res.events.push('boss_shield_up');
      }
      return res;
    }

    // 2. Angriffs-Zyklus (nur solange Schild aktiv ist)
    boss.attackTimer -= dt;
    if (boss.attackPhase === 'idle' && boss.attackTimer <= 0) {
      boss.attackPhase = 'warn';
      boss.attackZones = buildBossAttackZones(boss);
      boss.attackTimer = boss.phase === 3 ? 1.05 : (boss.phase === 2 ? 1.2 : 1.35);
      res.events.push('boss_warn');
    } else if (boss.attackPhase === 'warn' && boss.attackTimer <= 0) {
      boss.attackPhase = 'strike';
      boss.attackTimer = 0.38;
      res.events.push('boss_strike');
    } else if (boss.attackPhase === 'strike') {
      if (boss.attackZones.some(z => z.x === w.px && z.y === w.py)) {
        res.bossHitPlayer = true;
      }
      if (boss.attackTimer <= 0) {
        boss.attackPhase = 'idle';
        boss.attackZones = [];
        boss.attackTimer = boss.phase === 3 ? 1.6 : 2.1;
      }
    }
    return res;
  }

  function action(w, smart = true) {
    const r = w.rooms[w.cur];
    const res = { events: [] };
    let targetDir = w.face;
    let [dx, dy] = DIRS[targetDir];
    let x = w.px + dx, y = w.py + dy;

    if (smart) {
      const best = findInteractable(w);
      if (best) {
        targetDir = best.dir;
        w.face = targetDir;
        x = best.x;
        y = best.y;
      }
    }

    if (!inB(x, y)) {
      if (w.sword) res.events.push('slash');
      return res;
    }

    // Boss direkt schlagen, wenn Schild gebrochen
    if (bossOccupies(r, x, y)) {
      if (w.sword) res.events.push('slash');
      if (!r.boss.shield) {
        damageBoss(w, r, res);
      } else {
        res.events.push('boss_immune');
      }
      return res;
    }

    const t = r.tiles[y][x];
    if (t === '/' || t === '\\') {
      r.tiles[y][x] = t === '/' ? '\\' : '/';
      res.events.push('mirror');
      res.target = { x, y };
      checkRoomLocks(w, r, res);
      return res;
    }

    if (t === 'm') {
      res.events.push('read');
      res.text = r.text;
      res.target = { x, y };
      if (r.text && !w.journal.includes(r.text)) w.journal.push(r.text);
      return res;
    }

    if (t === 't') {
      const check = canSafelyToggle(w);
      if (!check.ok) {
        res.events.push('blocked_switch');
        res.blockReason = check.reason;
        res.target = { x, y };
        return res;
      }
      r.toggle ^= 1;
      res.events.push('switch');
      res.target = { x, y };
      checkRoomLocks(w, r, res);
      return res;
    }

    if (t === '1' || t === '2' || t === '3' || t === '4') {
      press(w, r, +t, res);
      res.sw = +t;
      res.target = { x, y };
      return res;
    }

    if (w.sword) {
      res.events.push('slash');
      res.target = { x, y };
      const e = enemyAt(r, x, y);
      if (e) {
        e.alive = false;
        res.events.push('kill');
        res.killedPos = { x: e.x, y: e.y };
      }
    }
    return res;
  }

  function stepEnemies(w) {
    const r = w.rooms[w.cur];
    r.enemies.forEach(e => {
      if (!e.alive) return;
      const nx = e.x + (e.ax === 'x' ? e.d : 0), ny = e.y + (e.ax === 'y' ? e.d : 0);
      const other = r.enemies.some(o => o !== e && o.alive && o.x === nx && o.y === ny);
      const t = inB(nx, ny) ? r.tiles[ny][nx] : '#';
      if (walkable(r, nx, ny) && t !== 'I' && t !== 'x' && t !== 'p' && t !== 'q' && !isEdge(nx, ny) && !other) {
        e.x = nx; e.y = ny;
      } else {
        e.d = -e.d;
      }
    });
  }

  function fastTravel(w, roomId) {
    const nr = w.rooms[roomId];
    if (!nr) return { moved: false, events: [] };
    if (nr.bonus) {
      if (!isBonusUnlocked(w)) return { moved: false, events: ['bonus_locked'] };
    } else if (!nr.visited) {
      return { moved: false, events: [] };
    }
    if (roomId === w.cur) return { moved: false, events: [] };
    nr.visited = true;
    restoreCrumbleOnReentry(nr);
    const sp = nr.def.spawn || nr.entry || { x: 5, y: 7 };
    const fromRoom = w.cur;
    w.cur = roomId;
    w.px = sp.x;
    w.py = sp.y;
    nr.entry = { x: sp.x, y: sp.y };
    recomputeBeams(nr);
    return { moved: true, room: true, teleport: true, fromRoom, toRoom: roomId, events: ['teleport'] };
  }

  function resetRoom(w) {
    const r = w.rooms[w.cur];
    const f = parseRoom(r.def);
    r.blocks = f.blocks;
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const c = f.tiles[y][x];
        if (c === '~' || c === 'x' || c === '/' || c === '\\') r.tiles[y][x] = c;
      }
    }
    r.items = r.items.filter(i => i.t !== 'j').concat(f.items.filter(i => i.t === 'j'));
    r.enemies.forEach((e, idx) => {
      if (e.alive && f.enemies[idx]) {
        e.x = f.enemies[idx].x;
        e.y = f.enemies[idx].y;
        e.d = f.enemies[idx].d;
      }
    });
    if (r.boss && !r.boss.defeated) {
      r.boss = createBossState(r.def.boss);
    }
    r.seq = 0;
    r.toggle = 0;

    const entry = r.entry || r.def.spawn;
    const entryWasGate = entry && r.def.map[entry.y][entry.x] === 'G';
    if (!r.cleared) {
      r.open = false;
    } else if (!entryWasGate) {
      r.open = true;
    }
    recomputeBeams(r);
    if (entry && walkable(r, entry.x, entry.y)) {
      w.px = entry.x; w.py = entry.y;
    } else if (r.def.spawn) {
      w.px = r.def.spawn.x; w.py = r.def.spawn.y;
      r.entry = { x: w.px, y: w.py };
    }
  }

  function serializeWorld(w) {
    const rooms = {};
    Object.keys(w.rooms).forEach(id => {
      const r = w.rooms[id];
      rooms[id] = {
        tiles: r.tiles.map(row => row.join('')),
        blocks: r.blocks.map(b => ({ x: b.x, y: b.y })),
        items: r.items.map(i => ({ x: i.x, y: i.y, t: i.t })),
        enemies: r.enemies.map(e => ({ x: e.x, y: e.y, sx: e.sx, sy: e.sy, ax: e.ax, d: e.d, alive: e.alive })),
        boss: r.boss ? { ...r.boss, attackZones: [] } : null,
        open: r.open,
        cleared: r.cleared,
        visited: r.visited,
        steps: r.steps,
        timeMs: r.timeMs,
        stars: r.stars || 0,
        seq: r.seq,
        toggle: r.toggle,
        entry: r.entry ? { x: r.entry.x, y: r.entry.y } : null
      };
    });
    return {
      v: 3,
      cur: w.cur,
      px: w.px,
      py: w.py,
      face: w.face,
      keys: w.keys,
      sword: w.sword,
      hearts: w.hearts,
      relics: w.relics || 0,
      won: w.won,
      bonusCleared: !!w.bonusCleared,
      journal: w.journal.slice(),
      steps: w.steps,
      elapsedMs: w.elapsedMs,
      hintsUsed: w.hintsUsed || 0,
      roomHints: { ...(w.roomHints || {}) },
      rooms
    };
  }

  function deserializeWorld(defs, startId, sx, sy, data) {
    if (!data || (data.v !== 2 && data.v !== 3) || !data.rooms) return null;
    const w = createWorld(defs, startId, sx, sy);
    if (!w.rooms[data.cur]) return null;
    w.cur = data.cur;
    w.px = data.px;
    w.py = data.py;
    w.face = DIRS[data.face] ? data.face : 'up';
    w.keys = Number(data.keys) || 0;
    w.sword = !!data.sword;
    w.hearts = Math.max(1, Math.min(3, Number(data.hearts) || 3));
    w.relics = Number(data.relics) || 0;
    w.won = !!data.won;
    w.bonusCleared = !!data.bonusCleared;
    w.journal = Array.isArray(data.journal) ? data.journal.slice() : [];
    w.steps = Number(data.steps) || 0;
    w.elapsedMs = Number(data.elapsedMs) || 0;
    w.hintsUsed = Number(data.hintsUsed) || 0;
    w.roomHints = data.roomHints ? { ...data.roomHints } : {};

    Object.keys(w.rooms).forEach(id => {
      const saved = data.rooms[id];
      const r = w.rooms[id];
      if (!saved) return;
      if (data.v === 3 && Array.isArray(saved.tiles) && saved.tiles.length === H) {
        r.tiles = saved.tiles.map(row => [...row]);
      } else if (data.v === 2 && Array.isArray(saved.tiles) && saved.tiles.length === H) {
        // v2 -> v3 Migration: geöffnete Türen, Wasserbrücken und eingestürzten Boden übernehmen, neue Deko/Relikte behalten
        for (let y = 0; y < H; y++) {
          for (let x = 0; x < W; x++) {
            const sc = saved.tiles[y][x];
            if (sc === '=' || sc === 'o' || (sc === '.' && r.tiles[y][x] === 'D')) {
              r.tiles[y][x] = sc;
            }
          }
        }
      }
      if (Array.isArray(saved.blocks)) r.blocks = saved.blocks.map(b => ({ x: b.x, y: b.y }));
      if (Array.isArray(saved.items)) {
        if (data.v === 2) {
          // Relikte aus v3-Map beibehalten
          const relics = r.items.filter(i => i.t === 'R');
          r.items = saved.items.map(i => ({ x: i.x, y: i.y, t: i.t })).concat(relics);
        } else {
          r.items = saved.items.map(i => ({ x: i.x, y: i.y, t: i.t }));
        }
      }
      if (Array.isArray(saved.enemies)) r.enemies = saved.enemies.map(e => ({ ...e }));
      if (saved.boss && r.boss) r.boss = { ...r.boss, ...saved.boss, attackZones: [] };
      r.open = !!saved.open;
      r.cleared = !!saved.cleared;
      r.visited = !!saved.visited;
      r.steps = Number(saved.steps) || 0;
      r.timeMs = Number(saved.timeMs) || 0;
      r.stars = Number(saved.stars) || (r.cleared ? calcStars(r, 0) : 0);
      r.seq = Number(saved.seq) || 0;
      r.toggle = saved.toggle ? 1 : 0;
      if (saved.entry) r.entry = { x: saved.entry.x, y: saved.entry.y };
      recomputeBeams(r);
    });
    return w;
  }

  G.Logic = {
    W, H, DIRS, DIR_LIST, EMIT_DIR,
    parseRoom, createWorld, move, action, stepEnemies, tickBoss, resetRoom, fastTravel,
    walkable, blockFree, blockAt, itemAt, enemyAt, bossOccupies, inB, isEdge,
    recomputeBeams, checkRoomLocks, findInteractable, canSafelyToggle,
    countTotalStars, isBonusUnlocked, calcStars, markRoomCleared,
    serializeWorld, deserializeWorld
  };
})(typeof window !== 'undefined' ? window : globalThis);
