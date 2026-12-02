/* Reine Spiellogik (ohne DOM), damit sie per Node getestet werden kann. */
(function (G) {
  const W = 11, H = 15;
  const DIRS = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] };
  const SOLID = '#~Dmt1234o';          // nie begehbar
  const NOBLOCK = 'xorbt';             // Blöcke dürfen hier nicht landen

  function parseRoom(def) {
    const tiles = [], blocks = [], items = [], enemies = [];
    if (def.map.length !== H) throw new Error(def.id + ' hat ' + def.map.length + ' Zeilen');
    def.map.forEach((row, y) => {
      if (row.length !== W) throw new Error(def.id + ' Zeile ' + y + ' hat Länge ' + row.length);
      tiles.push([]);
      [...row].forEach((ch, x) => {
        let t = ch;
        if (ch === 'B') { blocks.push({ x, y }); t = '.'; }
        else if (ch === 'k' || ch === 'w' || ch === 'c' || ch === 'j') { items.push({ x, y, t: ch }); t = '.'; }
        else if (ch === 'e') { enemies.push({ x, y, ax: 'x', d: 1, alive: true }); t = '.'; }
        else if (ch === 'E') { enemies.push({ x, y, ax: 'y', d: 1, alive: true }); t = '.'; }
        tiles[y].push(t);
      });
    });
    return { id: def.id, name: def.name, rx: def.rx, ry: def.ry, def, tiles, blocks, items, enemies,
      open: false, seq: 0, toggle: 0, order: def.order || null, text: def.text || '', entry: null };
  }

  function createWorld(defs, startId, sx, sy) {
    const rooms = {};
    defs.forEach(d => { rooms[d.id] = parseRoom(d); });
    const w = { rooms, cur: startId, px: sx, py: sy, face: 'up', keys: 0, sword: false, hearts: 3, won: false, journal: [], steps: 0 };
    rooms[startId].entry = { x: sx, y: sy };
    return w;
  }

  const inB = (x, y) => x >= 0 && y >= 0 && x < W && y < H;
  const blockAt = (r, x, y) => r.blocks.find(b => b.x === x && b.y === y);
  const itemAt = (r, x, y) => r.items.find(i => i.x === x && i.y === y);
  const enemyAt = (r, x, y) => r.enemies.find(e => e.alive && e.x === x && e.y === y);

  function walkable(r, x, y) {
    if (!inB(x, y)) return false;
    const t = r.tiles[y][x];
    if (SOLID.includes(t)) return false;
    if (t === 'G' && !r.open) return false;
    if (t === 'r' && r.toggle === 0) return false;
    if (t === 'b' && r.toggle === 1) return false;
    if (blockAt(r, x, y)) return false;
    return true;
  }
  const blockFree = (r, x, y) => walkable(r, x, y) && !NOBLOCK.includes(r.tiles[y][x]) && !itemAt(r, x, y) && !enemyAt(r, x, y);

  function updatePlates(r, res) {
    if (r.open) return;
    let n = 0, ok = true;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (r.tiles[y][x] === 'P') { n++; if (!blockAt(r, x, y)) ok = false; }
    if (n > 0 && ok) { r.open = true; if (res) res.events.push('gate'); }
  }

  function removeBlock(r, b) { r.blocks.splice(r.blocks.indexOf(b), 1); }

  function pushBlock(r, b, dx, dy, res) {
    const bx = b.x + dx, by = b.y + dy;
    if (!inB(bx, by)) return false;
    if (r.tiles[by][bx] === '~') { removeBlock(r, b); r.tiles[by][bx] = '.'; res.events.push('splash'); return true; }
    if (!blockFree(r, bx, by)) return false;
    b.x = bx; b.y = by;
    while (r.tiles[b.y][b.x] === 'I') {
      const ax = b.x + dx, ay = b.y + dy;
      if (!inB(ax, ay)) break;
      if (r.tiles[ay][ax] === '~') { removeBlock(r, b); r.tiles[ay][ax] = '.'; res.events.push('splash'); return true; }
      if (!blockFree(r, ax, ay)) break;
      b.x = ax; b.y = ay;
    }
    res.events.push('push');
    return true;
  }

  function collect(w, res) {
    const r = w.rooms[w.cur];
    const it = itemAt(r, w.px, w.py);
    if (!it) return;
    r.items.splice(r.items.indexOf(it), 1);
    if (it.t === 'k') { w.keys++; res.events.push('key'); }
    else if (it.t === 'w') { w.sword = true; res.events.push('sword'); }
    else if (it.t === 'c') { w.won = true; res.events.push('crystal'); }
    else if (it.t === 'j') {
      res.events.push('gem');
      if (!r.items.some(i => i.t === 'j')) { r.open = true; res.events.push('gate'); }
    }
  }

  function move(w, dir) {
    const r = w.rooms[w.cur], [dx, dy] = DIRS[dir];
    w.face = dir;
    const res = { moved: false, path: [], events: [] };
    const nx = w.px + dx, ny = w.py + dy;
    if (!inB(nx, ny)) {
      const nr = Object.values(w.rooms).find(o => o.rx === r.rx + dx && o.ry === r.ry + dy);
      if (!nr) return res;
      const tx = (nx + W) % W, ty = (ny + H) % H;
      if (!walkable(nr, tx, ty)) return res;
      w.cur = nr.id; w.px = tx; w.py = ty; nr.entry = { x: tx, y: ty };
      res.moved = true; res.room = true; res.path = [{ x: tx, y: ty }];
      collect(w, res); w.steps++;
      return res;
    }
    if (r.tiles[ny][nx] === 'D') {
      if (w.keys > 0) { w.keys--; r.tiles[ny][nx] = '.'; res.events.push('door'); }
      else res.events.push('locked');
      return res;
    }
    const b = blockAt(r, nx, ny);
    if (b) { if (!pushBlock(r, b, dx, dy, res)) { res.events.push('stuck'); return res; } }
    else if (!walkable(r, nx, ny)) return res;
    const ox = w.px, oy = w.py;
    let x = nx, y = ny;
    res.path.push({ x, y });
    while (r.tiles[y][x] === 'I') {
      const ax = x + dx, ay = y + dy;
      if (!walkable(r, ax, ay)) break;
      x = ax; y = ay; res.path.push({ x, y });
    }
    res.path.forEach(p => { w.px = p.x; w.py = p.y; collect(w, res); });
    w.px = x; w.py = y;
    if (r.tiles[oy][ox] === 'x') { r.tiles[oy][ox] = 'o'; res.events.push('crumble'); res.crumbled = { x: ox, y: oy }; }
    res.moved = true; w.steps++;
    updatePlates(r, res);
    return res;
  }

  function press(r, n, res) {
    if (r.open) { res.events.push('ding'); return; }
    if (r.order[r.seq] === n) {
      r.seq++; res.events.push('ding'); res.progress = r.seq;
      if (r.seq === r.order.length) { r.open = true; res.events.push('gate'); }
    } else { r.seq = 0; res.events.push('buzz'); res.progress = 0; }
  }

  function action(w) {
    const r = w.rooms[w.cur], [dx, dy] = DIRS[w.face];
    const x = w.px + dx, y = w.py + dy;
    const res = { events: [] };
    if (!inB(x, y)) { if (w.sword) res.events.push('slash'); return res; }
    const t = r.tiles[y][x];
    if (t === 'm') {
      res.events.push('read'); res.text = r.text;
      if (!w.journal.includes(r.text)) w.journal.push(r.text);
      return res;
    }
    if (t === 't') { r.toggle ^= 1; res.events.push('switch'); return res; }
    if (t === '1' || t === '2' || t === '3' || t === '4') { press(r, +t, res); res.sw = +t; return res; }
    if (w.sword) {
      res.events.push('slash');
      const e = enemyAt(r, x, y);
      if (e) { e.alive = false; res.events.push('kill'); }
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
      if (walkable(r, nx, ny) && t !== 'I' && t !== 'x' && !other) { e.x = nx; e.y = ny; }
      else e.d = -e.d;
    });
  }

  function resetRoom(w) {
    const r = w.rooms[w.cur];
    const f = parseRoom(r.def);
    r.blocks = f.blocks;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const c = f.tiles[y][x];
      if (c === '~' || c === 'x') r.tiles[y][x] = c;
    }
    r.items = r.items.filter(i => i.t !== 'j').concat(f.items.filter(i => i.t === 'j'));
    r.open = false; r.seq = 0; r.toggle = 0;
    if (r.entry) { w.px = r.entry.x; w.py = r.entry.y; }
  }

  G.Logic = { W, H, DIRS, parseRoom, createWorld, move, action, stepEnemies, resetRoom, walkable, blockAt, itemAt, enemyAt, inB };
})(typeof window !== 'undefined' ? window : globalThis);
