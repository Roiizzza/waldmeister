/* Reine Spiellogik v4 (ohne DOM) — unterstützt 100 Level, 10 Spezial-Bosse,
   Einbahn-Pfeilfelder (n/s/a/d), Bomben (M) & Riss-Wände (X), Lichtspiegel,
   Runen-Teleporter (p/q/u), Barrieren, Eis, Wasserbrücken und Tages-Rätsel. */
(function (G) {
  const W = 11, H = 15;
  const DIRS = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] };
  const DIR_LIST = ['up', 'right', 'down', 'left'];
  const OPP_DIR = { up: 'down', down: 'up', left: 'right', right: 'left' };
  const EMIT_DIR = { '^': 'up', v: 'down', '<': 'left', '>': 'right' };
  const ARROW_DIR = { n: 'up', s: 'down', a: 'left', d: 'right' };
  const SOLID = '#FX~Dmt1234o^v<>/\\*'; // X=Riss-Wand (sprengbar mit Bombe)
  const NOBLOCK = 'xopquS';             // Blöcke dürfen nicht auf brüchigem Boden, Loch oder Teleportern landen

  function parseRoom(def) {
    const tiles = [], blocks = [], items = [], enemies = [];
    if (def.map.length !== H) throw new Error(def.id + ' hat ' + def.map.length + ' Zeilen');
    def.map.forEach((row, y) => {
      if (row.length !== W) throw new Error(def.id + ' Zeile ' + y + ' hat Länge ' + row.length);
      tiles.push([]);
      [...row].forEach((ch, x) => {
        let t = ch;
        if (ch === 'B') { blocks.push({ x, y }); t = '.'; }
        else if (ch === 'k' || ch === 'w' || ch === 'c' || ch === 'j' || ch === 'R' || ch === 'M') {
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
      num: def.num || 1,
      chapter: def.chapter || 1,
      name: def.name,
      rx: def.rx || 0,
      ry: def.ry || 0,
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
      relicCollected: false,
      steps: 0,
      timeMs: 0,
      stars: 0,
      seq: 0,
      toggle: 0,
      order: def.order || null,
      text: def.text || '',
      hints: def.hints || [],
      par: def.par || null,
      entry: def.spawn ? { x: def.spawn.x, y: def.spawn.y } : { x: 5, y: 13 }
    };
    recomputeBeams(room);
    return room;
  }

  function createBossState(cfg) {
    const maxHp = cfg.maxHp || 3;
    const pos0 = (cfg.positions && cfg.positions[0]) || { x: cfg.x || 5, y: cfg.y || 5 };
    return {
      active: true,
      defeated: false,
      name: cfg.name || 'Kristallwächter',
      color: cfg.color || '#67e8f9',
      hp: maxHp,
      maxHp,
      phase: 1,
      x: pos0.x,
      y: pos0.y,
      shield: true,
      stunTimer: 0,
      beamHold: 0,
      attackTimer: cfg.startDelay || 2.1,
      attackPhase: 'idle', // 'idle' | 'warn' | 'strike'
      attackZones: [],
      patternIdx: 0
    };
  }

  function createWorld(defs, startId, sx, sy) {
    const rooms = {};
    defs.forEach(d => { rooms[d.id] = parseRoom(d); });
    const startRoom = rooms[startId] || rooms[defs[0].id];
    const startX = typeof sx === 'number' ? sx : startRoom.entry.x;
    const startY = typeof sy === 'number' ? sy : startRoom.entry.y;
    const w = {
      rooms,
      orderIds: defs.map(d => d.id),
      cur: startRoom.id,
      px: startX,
      py: startY,
      face: 'up',
      keys: 0,
      bombs: startRoom.def.startBombs || 0,
      sword: startRoom.def.startSword !== undefined ? !!startRoom.def.startSword : (startRoom.num > 1),
      hearts: 3,
      relics: 0,
      maxUnlocked: 1,
      won: false,
      bonusCleared: false,
      journal: [],
      steps: 0,
      elapsedMs: 0,
      hintsUsed: 0,
      roomHints: {}
    };
    startRoom.entry = { x: startX, y: startY };
    startRoom.visited = true;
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

  function canEnterArrow(t, moveDir) {
    const ad = ARROW_DIR[t];
    if (!ad || !moveDir) return true;
    return OPP_DIR[ad] !== moveDir;
  }

  function walkable(r, x, y, moveDir) {
    if (!inB(x, y)) return false;
    const t = r.tiles[y][x];
    if (SOLID.includes(t)) return false;
    if (t === 'G' && !r.open) return false;
    if (isBarrierSolid(r, t)) return false;
    if (moveDir && !canEnterArrow(t, moveDir)) return false;
    if (blockAt(r, x, y)) return false;
    if (bossOccupies(r, x, y)) return false;
    return true;
  }

  function blockFree(r, x, y, moveDir) {
    if (!walkable(r, x, y, moveDir)) return false;
    if (isEdge(x, y)) return false;
    const t = r.tiles[y][x];
    if (NOBLOCK.includes(t) || t === 't') return false;
    if (itemAt(r, x, y) || enemyAt(r, x, y)) return false;
    return true;
  }

  /* ---------- Lichtstrahl-Raycaster ---------- */
  function reflectDir(mirror, dir) {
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
          if (t === '#' || t === 'F' || t === 'X' || t === 'D' || t === 'm' || t === 't' || '1234^v<>'.includes(t)) break;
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
    return Object.values(w.rooms).reduce((acc, r) => acc + (r.stars || 0), 0);
  }

  function countCleared(w) {
    return Object.values(w.rooms).reduce((acc, r) => acc + (r.cleared ? 1 : 0), 0);
  }

  function isBonusUnlocked(w) {
    return !!(w.won || w.relics >= 3 || countTotalStars(w) >= 18);
  }

  function calcStars(r, hintsInRoom) {
    if (!r.cleared) return 0;
    const h = hintsInRoom || 0;
    const par = r.par || 45;
    if (h === 0 && r.steps <= par) return 3;
    if (h <= 1 || r.steps <= Math.ceil(par * 1.4)) return 2;
    return 1;
  }

  function markRoomCleared(w, r) {
    r.cleared = true;
    const h = (w.roomHints && w.roomHints[r.id]) || 0;
    const s = calcStars(r, h);
    if (s > (r.stars || 0)) r.stars = s;
    const nextNum = (r.num || 1) + 1;
    if (nextNum > (w.maxUnlocked || 1)) w.maxUnlocked = Math.min(w.orderIds.length, nextNum);
  }

  function roomConditions(r) {
    let plates=0,litPlates=0,receivers=0,litReceivers=0,gems=0;
    for (let y=0;y<H;y++) for (let x=0;x<W;x++) {
      const t=r.tiles[y][x];
      if(t==='P'){plates++;if(blockAt(r,x,y))litPlates++;}
      if(t==='*'){receivers++;if(r.litReceivers.includes(x+','+y))litReceivers++;}
    }
    for(const i of r.items) if(i.t==='j')gems++;
    return {plates,litPlates,receivers,litReceivers,gems,code:r.order?.length||0};
  }

  function checkRoomLocks(w, r, res) {
    recomputeBeams(r);
    if ((r.boss && !r.boss.defeated) || r.open) return;
    const c=roomConditions(r);
    const good=(c.plates===c.litPlates && c.receivers===c.litReceivers);
    const triggered=r.def.allSeals
      ? good && c.gems===0 && r.seq>=c.code
      : good && (c.plates>0||c.receivers>0);
    if(triggered){
      r.open=true;
      recomputeBeams(r);
      if(res)res.events.push('gate');
    }
  }

  function removeBlock(r, b) {
    const idx = r.blocks.indexOf(b);
    if (idx > -1) r.blocks.splice(idx, 1);
  }

  function pushBlock(r, b, dir, res) {
    const [dx, dy] = DIRS[dir];
    const bx = b.x + dx, by = b.y + dy;
    if (!inB(bx, by)) return false;
    if (r.tiles[by][bx] === '~') {
      removeBlock(r, b);
      r.tiles[by][bx] = '=';
      res.events.push('splash');
      res.splashPos = { x: bx, y: by };
      return true;
    }
    if (!blockFree(r, bx, by, dir)) return false;
    b.x = bx; b.y = by;
    let slid = false, usedArrow = false;
    let curDir = dir;
    let guard = 0;
    while (guard++ < 30) {
      const tile = r.tiles[b.y][b.x];
      if (tile === 'I') {
        const [sdx, sdy] = DIRS[curDir];
        const ax = b.x + sdx, ay = b.y + sdy;
        if (!inB(ax, ay)) break;
        if (r.tiles[ay][ax] === '~') {
          removeBlock(r, b);
          r.tiles[ay][ax] = '=';
          res.events.push('splash');
          res.splashPos = { x: ax, y: ay };
          return true;
        }
        if (!blockFree(r, ax, ay, curDir)) break;
        b.x = ax; b.y = ay;
        slid = true;
      } else if (ARROW_DIR[tile]) {
        curDir = ARROW_DIR[tile];
        const [adx, ady] = DIRS[curDir];
        const ax = b.x + adx, ay = b.y + ady;
        if (!inB(ax, ay)) break;
        if (r.tiles[ay][ax] === '~') {
          removeBlock(r, b);
          r.tiles[ay][ax] = '=';
          res.events.push('splash');
          res.splashPos = { x: ax, y: ay };
          return true;
        }
        if (!blockFree(r, ax, ay, curDir)) break;
        b.x = ax; b.y = ay;
        usedArrow = true;
      } else {
        break;
      }
    }
    res.events.push(usedArrow ? 'arrow' : (slid ? 'slide' : 'push'));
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
    } else if (it.t === 'M') {
      w.bombs = (w.bombs || 0) + 1;
      res.events.push('bomb_pick');
    } else if (it.t === 'w') {
      w.sword = true;
      res.events.push('sword');
    } else if (it.t === 'R') {
      if (!r.relicCollected) {
        r.relicCollected = true;
        w.relics = (w.relics || 0) + 1;
      }
      res.events.push('relic');
    } else if (it.t === 'c') {
      markRoomCleared(w, r);
      res.events.push('level_clear', 'crystal');
      if (r.def.final || r.id === 'daily') {
        w.won = true;
      }
    } else if (it.t === 'j') {
      res.events.push('gem');
      if (!r.def.allSeals && !r.items.some(i => i.t === 'j')) {
        r.open = true;
        recomputeBeams(r);
        res.events.push('gate');
      }
    }
  }

  function move(w, dir) {
    const r = w.rooms[w.cur], [dx, dy] = DIRS[dir];
    w.face = dir;
    const res = { moved: false, path: [], events: [] };
    const nx = w.px + dx, ny = w.py + dy;

    if (!inB(nx, ny)) return res;

    if (r.tiles[ny][nx] === 'D') {
      if (w.keys > 0) {
        w.keys--;
        r.tiles[ny][nx] = '.';
        recomputeBeams(r);
        res.events.push('door');
        res.doorPos = { x: nx, y: ny };
      } else {
        res.events.push('locked');
      }
      return res;
    }

    const b = blockAt(r, nx, ny);
    if (b) {
      if (!pushBlock(r, b, dir, res)) {
        res.events.push('stuck');
        return res;
      }
    } else if (!walkable(r, nx, ny, dir)) {
      if (ARROW_DIR[r.tiles[ny][nx]] && !canEnterArrow(r.tiles[ny][nx], dir)) {
        res.events.push('arrow_block');
      }
      return res;
    }

    const ox = w.px, oy = w.py;
    let x = nx, y = ny;
    let curDir = dir;
    res.path.push({ x, y });
    let slidIce = false, slidArrow = false;
    let guard = 0;
    while (guard++ < 36) {
      const tile = r.tiles[y][x];
      if (tile === 'I') {
        const [sdx, sdy] = DIRS[curDir];
        const ax = x + sdx, ay = y + sdy;
        if (!walkable(r, ax, ay, curDir)) break;
        x = ax; y = ay;
        res.path.push({ x, y });
        slidIce = true;
      } else if (ARROW_DIR[tile]) {
        curDir = ARROW_DIR[tile];
        w.face = curDir;
        const [adx, ady] = DIRS[curDir];
        const ax = x + adx, ay = y + ady;
        if (!walkable(r, ax, ay, curDir)) break;
        x = ax; y = ay;
        res.path.push({ x, y });
        slidArrow = true;
      } else {
        break;
      }
    }
    if (slidIce) res.events.push('ice');
    if (slidArrow) res.events.push('arrow');

    // Brüchigen Boden beim Verlassen einbrechen lassen (auch wenn über mehrere Felder geglitten wurde)
    if (r.tiles[oy][ox] === 'x') {
      r.tiles[oy][ox] = 'o';
      res.events.push('crumble');
      res.crumbled = { x: ox, y: oy };
    }
    for (let i = 0; i < res.path.length; i++) {
      const p = res.path[i];
      w.px = p.x; w.py = p.y;
      collect(w, res);
      if (i < res.path.length - 1 && r.tiles[p.y][p.x] === 'x') {
        r.tiles[p.y][p.x] = 'o';
        if (!res.events.includes('crumble')) res.events.push('crumble');
      }
    }
    w.px = x; w.py = y;

    // Runen-Teleporter (p / q / u)
    const landed = r.tiles[y][x];
    if (landed === 'p' || landed === 'q' || landed === 'u') {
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
    if (r.open || (r.def.allSeals && r.seq===r.order.length)) { res.events.push('ding'); return; }
    if (r.order[r.seq] === n) {
      r.seq++;
      res.events.push('ding');
      res.progress = r.seq;
      if (r.seq === r.order.length) {
        if(r.def.allSeals) checkRoomLocks(w,r,res);
        else {r.open=true;recomputeBeams(r);res.events.push('gate');}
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
    if (t === 'X') return { kind: 'crack', x, y, prio: w.bombs > 0 ? 1 : 5 };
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

  /* ---------- 10 Spezial-Bosse (alle 10 Level) ---------- */
  function flipMirrorAt(r, x, y, ch) {
    if (inB(x, y) && (r.tiles[y][x] === '/' || r.tiles[y][x] === '\\')) {
      r.tiles[y][x] = ch;
    }
  }

  function damageBoss(w, r, res) {
    const boss = r.boss;
    const cfg = r.def.boss || {};
    if (!boss || boss.defeated || boss.shield) return false;
    boss.hp--;
    boss.beamHold = 0;
    boss.stunTimer = 0;
    boss.attackZones = [];
    boss.attackPhase = 'idle';
    boss.attackTimer = 1.8;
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

    boss.phase = (boss.maxHp - boss.hp) + 1;
    boss.shield = true;
    const positions = cfg.positions || [{ x: 5, y: 5 }, { x: 7, y: 5 }, { x: 3, y: 5 }, { x: 5, y: 5 }];
    const nextPos = positions[(boss.phase - 1) % positions.length];
    if (nextPos) { boss.x = nextPos.x; boss.y = nextPos.y; }

    // Spiegel für nächste Phase zurückdrehen, damit der Spieler aktiv neu ausrichten muss
    if (cfg.resetMirrors) {
      cfg.resetMirrors.forEach(m => flipMirrorAt(r, m.x, m.y, m.ch));
    } else {
      flipMirrorAt(r, 2, 7, '\\');
      flipMirrorAt(r, 8, 7, '/');
    }
    recomputeBeams(r);
    return true;
  }

  function buildBossAttackZones(r, boss) {
    const cfg = r.def.boss || {};
    const style = cfg.attackStyle || 'classic';
    const zones = [];
    const pat = boss.patternIdx % 3;

    if (style === 'cross' && pat === 0) {
      for (let y = boss.y + 1; y <= 13; y++) zones.push({ x: boss.x, y });
      for (let x = 2; x <= 8; x++) if (x !== 2 && x !== 8) zones.push({ x, y: 9 });
    } else if (style === 'ring' && pat === 1) {
      for (let y = 7; y <= 11; y++) {
        for (let x = 3; x <= 7; x++) {
          if (x === 3 || x === 7 || y === 7 || y === 11) zones.push({ x, y });
        }
      }
    } else if (pat === 0) {
      for (let y = boss.y + 1; y <= 13; y++) zones.push({ x: boss.x, y });
    } else if (pat === 1) {
      const row = boss.phase >= 3 ? 9 : 8;
      for (let x = 1; x <= 9; x++) {
        if (x !== 2 && x !== 8) zones.push({ x, y: row });
      }
    } else {
      for (let y = 7; y <= 12; y++) {
        for (let x = 2; x <= 8; x++) {
          if ((x + y) % 2 === 0 && !(x === 2 && y === 7) && !(x === 8 && y === 7)) {
            zones.push({ x, y });
          }
        }
      }
    }
    boss.patternIdx++;
    // Nur begehbare Innenfelder gefährden (nie Spawn-Ecke blockieren)
    return zones.filter(z => inB(z.x, z.y) && r.tiles[z.y][z.x] !== '#' && r.tiles[z.y][z.x] !== 'F');
  }

  function tickBoss(w, dt) {
    const r = w.rooms[w.cur];
    const boss = r.boss;
    const res = { events: [] };
    if (!boss || !boss.active || boss.defeated) return res;
    const cfg = r.def.boss || {};
    const speedMul = cfg.speedMul || 1.0;

    recomputeBeams(r);
    if (r.bossBeamHit) {
      if (boss.shield) {
        boss.shield = false;
        boss.stunTimer = 5.2;
        boss.beamHold = 0;
        boss.attackPhase = 'idle';
        boss.attackZones = [];
        res.events.push('boss_shield_break');
        res.bossPos = { x: boss.x, y: boss.y };
        return res;
      } else {
        boss.beamHold += dt;
        if (boss.beamHold >= 1.05) {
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

    boss.attackTimer -= dt * speedMul;
    if (boss.attackPhase === 'idle' && boss.attackTimer <= 0) {
      boss.attackPhase = 'warn';
      boss.attackZones = buildBossAttackZones(r, boss);
      boss.attackTimer = boss.phase >= 3 ? 1.05 : (boss.phase === 2 ? 1.2 : 1.35);
      res.events.push('boss_warn');
    } else if (boss.attackPhase === 'warn' && boss.attackTimer <= 0) {
      boss.attackPhase = 'strike';
      boss.attackTimer = 0.36;
      res.events.push('boss_strike');
    } else if (boss.attackPhase === 'strike') {
      if (boss.attackZones.some(z => z.x === w.px && z.y === w.py)) {
        res.bossHitPlayer = true;
      }
      if (boss.attackTimer <= 0) {
        boss.attackPhase = 'idle';
        boss.attackZones = [];
        boss.attackTimer = boss.phase >= 3 ? 1.55 : 2.05;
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
    // Riss-Wand sprengen (Bombe)
    if (t === 'X') {
      if ((w.bombs || 0) > 0) {
        w.bombs--;
        r.tiles[y][x] = '.';
        res.events.push('bomb');
        res.blastPos = { x, y };
        res.target = { x, y };
        checkRoomLocks(w, r, res);
      } else {
        res.events.push('need_bomb');
        res.target = { x, y };
      }
      return res;
    }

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
      const dir = e.ax === 'x' ? (e.d > 0 ? 'right' : 'left') : (e.d > 0 ? 'down' : 'up');
      const nx = e.x + (e.ax === 'x' ? e.d : 0), ny = e.y + (e.ax === 'y' ? e.d : 0);
      const other = r.enemies.some(o => o !== e && o.alive && o.x === nx && o.y === ny);
      const t = inB(nx, ny) ? r.tiles[ny][nx] : '#';
      if (walkable(r, nx, ny, dir) && t !== 'I' && t !== 'x' && t !== 'p' && t !== 'q' && t !== 'u' && !ARROW_DIR[t] && !isEdge(nx, ny) && !other) {
        e.x = nx; e.y = ny;
      } else {
        e.d = -e.d;
      }
    });
  }

  function isLevelUnlocked(w, levelId) {
    const r = w.rooms[levelId];
    if (!r) return false;
    return r.num <= (w.maxUnlocked || 1) || r.visited || r.cleared;
  }

  function resetRoom(w) {
    const r = w.rooms[w.cur];
    const f = parseRoom(r.def);
    r.tiles = f.tiles;
    r.blocks = f.blocks;
    // Bereits eingesammeltes Relikt nicht doppelt vergeben
    r.items = f.items.filter(i => !(i.t === 'R' && r.relicCollected));
    r.enemies = f.enemies;
    r.boss = r.def.boss ? createBossState(r.def.boss) : null;
    r.seq = 0;
    r.toggle = 0;
    r.open = false;
    r.steps = 0;
    w.keys = 0;
    w.bombs = r.def.startBombs || 0;
    w.hearts = 3;
    w.sword = r.def.startSword !== undefined ? !!r.def.startSword : (r.num > 1);
    const sp = r.def.spawn || { x: 5, y: 13 };
    w.px = sp.x;
    w.py = sp.y;
    w.face = 'up';
    r.entry = { x: sp.x, y: sp.y };
    recomputeBeams(r);
  }

  function selectLevel(w, levelId, force = false) {
    const nr = w.rooms[levelId];
    if (!nr) return { moved: false, events: [] };
    if (!force && !isLevelUnlocked(w, levelId)) return { moved: false, events: ['level_locked'] };
    const fromRoom = w.cur;
    w.cur = levelId;
    nr.visited = true;
    resetRoom(w);
    return { moved: true, room: true, teleport: true, fromRoom, toRoom: levelId, events: ['teleport'] };
  }

  // Alias für Rückwärtskompatibilität
  const fastTravel = selectLevel;

  function serializeWorld(w) {
    const progress = {};
    Object.keys(w.rooms).forEach(id => {
      const r = w.rooms[id];
      if (r.visited || r.cleared || r.stars || r.relicCollected) {
        progress[id] = {
          c: r.cleared ? 1 : 0,
          v: r.visited ? 1 : 0,
          s: r.stars || 0,
          r: r.relicCollected ? 1 : 0,
          b: r.bestSteps || 0
        };
      }
    });
    const curR = w.rooms[w.cur];
    return {
      v: 4,
      cur: w.cur,
      maxUnlocked: w.maxUnlocked || 1,
      px: w.px,
      py: w.py,
      face: w.face,
      keys: w.keys,
      bombs: w.bombs || 0,
      sword: w.sword,
      hearts: w.hearts,
      relics: w.relics || 0,
      won: w.won,
      journal: w.journal.slice(-20),
      steps: w.steps,
      elapsedMs: w.elapsedMs,
      hintsUsed: w.hintsUsed || 0,
      roomHints: { ...(w.roomHints || {}) },
      layouts: Object.fromEntries(w.orderIds.map(id=>[id,w.rooms[id].def.layoutRevision]).filter(([,rev])=>rev)),
      progress,
      curState: curR ? {
        layoutRevision: curR.def.layoutRevision || null,
        tiles: curR.tiles.map(row => row.join('')),
        blocks: curR.blocks.map(b => ({ x: b.x, y: b.y })),
        items: curR.items.map(i => ({ x: i.x, y: i.y, t: i.t })),
        enemies: curR.enemies.map(e => ({ ...e })),
        boss: curR.boss ? { ...curR.boss, attackZones: [] } : null,
        open: curR.open,
        steps: curR.steps,
        seq: curR.seq,
        toggle: curR.toggle
      } : null
    };
  }

  function deserializeWorld(defs, startId, sx, sy, data) {
    if (!data) return null;
    // Migration von v2/v3-Spielständen (12 Räume -> erste Kapitel)
    if (data.v === 2 || data.v === 3) {
      const w = createWorld(defs, startId, sx, sy);
      const oldCleared = data.rooms ? Object.values(data.rooms).filter(r => r && r.cleared).length : 0;
      const unlocked = Math.max(1, Math.min(defs.length, oldCleared + 1));
      w.maxUnlocked = unlocked;
      for (let i = 0; i < Math.min(oldCleared, defs.length); i++) {
        const r = w.rooms[defs[i].id];
        r.visited = true;
        r.cleared = true;
        r.stars = 2;
      }
      const targetId = defs[Math.min(unlocked - 1, defs.length - 1)].id;
      selectLevel(w, targetId, true);
      w.elapsedMs = Number(data.elapsedMs) || 0;
      w.steps = Number(data.steps) || 0;
      return w;
    }

    if (data.v !== 4) return null;
    const w = createWorld(defs, startId, sx, sy);
    w.maxUnlocked = Math.max(1, Math.min(defs.length, Number(data.maxUnlocked) || 1));
    w.relics = Number(data.relics) || 0;
    w.won = !!data.won;
    w.journal = Array.isArray(data.journal) ? data.journal.slice() : [];
    w.steps = Number(data.steps) || 0;
    w.elapsedMs = Number(data.elapsedMs) || 0;
    w.hintsUsed = Number(data.hintsUsed) || 0;
    w.roomHints = data.roomHints ? { ...data.roomHints } : {};
    for(const id of w.orderIds){
      const rev=w.rooms[id].def.layoutRevision;
      if(rev && (data.layouts?.[id] ?? (data.cur===id?data.curState?.layoutRevision:null))!==rev){
        w.hintsUsed=Math.max(0,w.hintsUsed-(Number(w.roomHints[id])||0));
        delete w.roomHints[id];
      }
    }

    if (data.progress) {
      Object.keys(data.progress).forEach(id => {
        const p = data.progress[id];
        const r = w.rooms[id];
        if (!r || !p) return;
        r.cleared = !!p.c;
        r.visited = !!p.v || r.cleared;
        r.stars = Number(p.s) || 0;
        r.relicCollected = !!p.r;
        if (p.b) r.bestSteps = Number(p.b);
        if (r.relicCollected) r.items = r.items.filter(i => i.t !== 'R');
      });
    }

    const curId = w.rooms[data.cur] ? data.cur : startId;
    w.cur = curId;
    const curR = w.rooms[curId];
    curR.visited = true;
    if(curR.def.layoutRevision && curR.def.layoutRevision!==data.curState?.layoutRevision){
      resetRoom(w);
      w.revisedRoom=curId;
      return w;
    }
    w.px = typeof data.px === 'number' ? data.px : curR.entry.x;
    w.py = typeof data.py === 'number' ? data.py : curR.entry.y;
    w.face = DIRS[data.face] ? data.face : 'up';
    w.keys = Number(data.keys) || 0;
    w.bombs = Number(data.bombs) || 0;
    w.sword = !!data.sword;
    w.hearts = Math.max(1, Math.min(3, Number(data.hearts) || 3));

    if (data.curState && Array.isArray(data.curState.tiles) && data.curState.tiles.length === H) {
      curR.tiles = data.curState.tiles.map(row => [...row]);
      if (Array.isArray(data.curState.blocks)) curR.blocks = data.curState.blocks.map(b => ({ x: b.x, y: b.y }));
      if (Array.isArray(data.curState.items)) curR.items = data.curState.items.map(i => ({ x: i.x, y: i.y, t: i.t }));
      if (Array.isArray(data.curState.enemies)) curR.enemies = data.curState.enemies.map(e => ({ ...e }));
      if (data.curState.boss && curR.boss) curR.boss = { ...curR.boss, ...data.curState.boss, attackZones: [] };
      curR.open = !!data.curState.open;
      curR.steps = Number(data.curState.steps) || 0;
      curR.seq = Number(data.curState.seq) || 0;
      curR.toggle = data.curState.toggle ? 1 : 0;
      recomputeBeams(curR);
    }
    return w;
  }

  G.Logic = {
    W, H, DIRS, DIR_LIST, OPP_DIR, EMIT_DIR, ARROW_DIR,
    parseRoom, createWorld, move, action, stepEnemies, tickBoss,
    resetRoom, selectLevel, fastTravel, isLevelUnlocked,
    walkable, blockFree, blockAt, itemAt, enemyAt, bossOccupies, inB, isEdge,
    recomputeBeams, checkRoomLocks, roomConditions, findInteractable, canSafelyToggle,
    countTotalStars, countCleared, isBonusUnlocked, calcStars, markRoomCleared,
    serializeWorld, deserializeWorld
  };
})(typeof window !== 'undefined' ? window : globalThis);
