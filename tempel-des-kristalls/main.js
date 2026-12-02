(function () {
  const L = window.Logic, WD = window.WORLD;
  const TS = 32, W = L.W, H = L.H, SC = 2;
  const cv = document.getElementById('cv'), ctx = cv.getContext('2d');
  cv.width = W * TS * SC; cv.height = H * TS * SC; ctx.scale(SC, SC);
  const $ = id => document.getElementById(id);
  const COL = { 1: '#4aa3ff', 2: '#ff5c5c', 3: '#4ade80', 4: '#fbbf24' };
  const IDS = WD.rooms.map(r => r.id);

  let w, running = false, t0 = 0;
  let nextEnemy = 0, invuln = 0, slashUntil = 0, lockUntil = 0, flash = 0, toastTimer = 0;
  let dialog = false, queued = null, hist = [];
  const src = { key: null, pad: null, swipe: null };
  const pv = { x: 0, y: 0 };
  const held = () => src.swipe || src.pad || src.key;

  /* ---------- Ton & Vibration ---------- */
  let ac = null;
  function beep(f, d, type, vol) {
    try {
      ac = ac || new (window.AudioContext || window.webkitAudioContext)();
      const o = ac.createOscillator(), g = ac.createGain();
      o.type = type || 'square'; o.frequency.value = f;
      g.gain.value = vol || 0.04; g.gain.exponentialRampToValueAtTime(0.0001, ac.currentTime + d);
      o.connect(g); g.connect(ac.destination); o.start(); o.stop(ac.currentTime + d);
    } catch (e) {}
  }
  const buzz = ms => { try { navigator.vibrate && navigator.vibrate(ms); } catch (e) {} };
  const SFX = {
    push: () => { beep(110, .12, 'sawtooth'); buzz(8); }, splash: () => { beep(300, .15, 'sine', .06); setTimeout(() => beep(200, .2, 'sine', .05), 90); buzz(20); },
    gate: () => { beep(330, .15); setTimeout(() => beep(440, .15), 120); setTimeout(() => beep(660, .25), 240); buzz([30, 40, 60]); },
    key: () => { beep(880, .1); setTimeout(() => beep(1320, .2), 90); buzz(30); }, door: () => beep(220, .25, 'triangle'),
    locked: () => { beep(120, .2, 'square'); buzz(40); }, ding: () => { beep(700, .2, 'sine', .06); buzz(15); }, buzz: () => { beep(90, .35, 'sawtooth', .06); buzz(80); },
    slash: () => beep(500, .08, 'sawtooth'), kill: () => { beep(180, .2, 'square'); buzz(25); }, hit: () => { beep(100, .3, 'sawtooth', .07); buzz(120); },
    sword: () => { beep(600, .1); setTimeout(() => beep(900, .2), 100); }, gem: () => { beep(988, .1, 'triangle', .06); setTimeout(() => beep(1318, .2, 'triangle', .06), 90); buzz(20); },
    crumble: () => beep(140, .12, 'sawtooth', .03), switch: () => { beep(520, .12, 'triangle', .06); buzz(20); },
    crystal: () => { [523, 659, 784, 1047].forEach((f, i) => setTimeout(() => beep(f, .3, 'triangle', .07), i * 140)); }
  };

  /* ---------- UI ---------- */
  function toast(text, ms) {
    const t = $('toast'); t.textContent = text; t.classList.add('on');
    clearTimeout(toastTimer); if (ms !== 0) toastTimer = setTimeout(() => t.classList.remove('on'), ms || 2800);
  }
  function hideToast() { $('toast').classList.remove('on'); dialog = false; }
  function banner(text) {
    const b = $('banner'); b.textContent = text; b.classList.add('on');
    setTimeout(() => b.classList.remove('on'), 1800);
  }
  function objective() {
    const r = w.rooms[w.cur], n = t => r.items.filter(i => i.t === t).length;
    switch (w.cur) {
      case 'r0':
        if (r.tiles[0][5] !== 'D') return 'Die Tür oben in der Mitte ist offen. Geh nach Norden ↑';
        if (n('k')) return 'Schiebe beide Blöcke auf die gelben Platten. Dann öffnet sich das Gitter oben links, und dahinter liegt der Schlüssel 🗝️.' + (n('w') ? ' Das Schwert ⚔️ liegt unten links.' : '');
        return 'Du hast den Schlüssel. Schließe die Tür oben in der Mitte auf ↑';
      case 'r1':
        if (r.tiles[0][5] !== 'D') return 'Die Tür oben ist offen. Geh nach Norden ↑';
        if (w.keys > 0) return 'Du hast einen Schlüssel. Geh zur Tür oben in der Mitte ↑';
        return 'Hier liegt kein Schlüssel. Er ist hinter dem Ausgang im Osten → (Raum 3). Lies vorher die Tafel oben links. Du rutschst, bis dich etwas stoppt.';
      case 'r2':
        if (n('k')) return 'Der Schlüssel liegt hinter dem Wasser oben. Schiebe zwei Blöcke nacheinander in die Wasser-Lücke in der Mitte, nur senkrecht von unten. Oben links hängt eine zweite Tafel.';
        return 'Zurück nach Westen ← und dann zur Tür im Norden der Eishalle. Die zweite Tafel oben links verrät mehr zur Farbfolge.';
      case 'r3':
        if (!r.open) return 'Schlage die vier Farbschalter oben in der richtigen Reihenfolge. Die Hinweise stehen auf den Tafeln in Raum 2 und 3 (📜).';
        return 'Das Tor im Osten → ist offen.';
      case 'r4':
        if (!r.open) return 'Sammle alle ' + n('j') + ' Edelsteine 🔶. Jedes Feld bricht weg, sobald du es verlässt. Plane deinen Weg!';
        return 'Alle Steine gesammelt. Das Tor im Osten → ist offen.';
      case 'r5':
        if (!r.open) return 'Schiebe beide Blöcke auf die gelben Platten oben rechts. Blöcke rutschen auf Eis, bis etwas sie stoppt.';
        return 'Das Tor im Süden ↓ ist offen.';
      case 'r6':
        return 'Rote und blaue Barrieren wechseln mit den Kristallschaltern (A, davorstehen). Immer nur eine Farbe ist offen. Finde den Weg nach Süden ↓.';
      case 'r7':
        if (!r.open) return 'Schiebe alle drei Blöcke auf die Platten. Dann öffnet sich das Tor im Westen ←. Blöcke kannst du nur schieben, nie ziehen.';
        return 'Das Tor im Westen ← ist offen.';
      default: return 'Nimm den Kristall 💎';
    }
  }
  function hud() {
    $('hearts').textContent = '❤️'.repeat(Math.max(0, w.hearts)) + '🖤'.repeat(Math.max(0, 3 - w.hearts));
    $('room').textContent = (IDS.indexOf(w.cur) + 1) + '/' + IDS.length + ' · ' + w.rooms[w.cur].name;
    $('inv').textContent = (w.sword ? '⚔️ ' : '') + '🗝️×' + w.keys;
    $('obj').textContent = objective();
  }

  /* ---------- Spielstart ---------- */
  function newGame() {
    w = L.createWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y);
    pv.x = w.px; pv.y = w.py; invuln = 0; hist = []; queued = null;
    hud(); banner(w.rooms[w.cur].name);
  }
  newGame();

  function handle(res) {
    const ev = res.events || [];
    ev.forEach(e => { if (SFX[e]) SFX[e](); });
    if (ev.includes('key')) toast('🗝️ Du hast einen Schlüssel gefunden!');
    if (ev.includes('sword')) toast('⚔️ Ein Schwert! Mit A greifst du an.');
    if (ev.includes('door')) toast('Die Tür ist aufgeschlossen.', 1600);
    if (ev.includes('locked')) toast('Die Tür ist verschlossen. Du brauchst einen Schlüssel.', 2200);
    if (ev.includes('gate')) toast('Irgendwo öffnet sich mit einem Knirschen ein Tor …', 2400);
    if (ev.includes('buzz')) toast('Falsch! Die Schalter springen zurück.', 2000);
    if (ev.includes('ding') && res.progress) toast('Der Schalter leuchtet auf … (' + res.progress + ' von ' + w.rooms[w.cur].order.length + ')', 1400);
    if (ev.includes('gem')) toast('🔶 Edelstein! Noch ' + w.rooms[w.cur].items.filter(i => i.t === 'j').length + ' übrig.', 1500);
    if (ev.includes('switch')) toast('Klick! Die Barrieren wechseln die Farbe.', 1400);
    if (ev.includes('read')) { toast(res.text, 0); dialog = true; }
    if (ev.includes('splash')) flash = performance.now() + 150;
    if (ev.includes('slash')) slashUntil = performance.now() + 160;
    if (ev.includes('crystal')) {
      running = false;
      setTimeout(() => {
        const s = Math.round((performance.now() - t0) / 1000);
        $('winTxt').textContent = 'Du hast den Tempel in ' + Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0') + ' Minuten und ' + w.steps + ' Schritten gemeistert.';
        $('win').classList.add('on');
      }, 900);
    }
    hud();
  }

  function snapshot() { try { hist.push(structuredClone(w)); if (hist.length > 250) hist.shift(); } catch (e) {} }
  function undo() {
    if (!running || !hist.length) { toast('Nichts zum Zurücknehmen.', 1200); return; }
    const hearts = w.hearts, prevRoom = w.cur;
    w = hist.pop(); w.hearts = hearts;
    pv.x = w.px; pv.y = w.py;
    if (w.cur !== prevRoom) banner(w.rooms[w.cur].name);
    hideToast(); hud(); beep(300, .08, 'triangle', .05);
  }

  function tryMove(dir) {
    const now = performance.now();
    if (!running || now < lockUntil) return false;
    if (dialog) hideToast();
    const before = structuredCloneSafe();
    const res = L.move(w, dir);
    if (res.moved || (res.events && res.events.includes('door'))) { if (before) { hist.push(before); if (hist.length > 250) hist.shift(); } }
    handle(res);
    if (res.room) { pv.x = w.px; pv.y = w.py; banner(w.rooms[w.cur].name); flash = now + 200; }
    const n = res.path.length;
    lockUntil = now + (n > 1 ? n * 55 : 95);
    return true;
  }
  function structuredCloneSafe() { try { return structuredClone(w); } catch (e) { return null; } }
  function doAction() {
    if (!running) return;
    if (dialog) { hideToast(); return; }
    const before = structuredCloneSafe();
    const res = L.action(w);
    const ev = res.events;
    if (before && (ev.includes('switch') || ev.includes('ding') || ev.includes('buzz') || ev.includes('kill'))) { hist.push(before); if (hist.length > 250) hist.shift(); }
    handle(res);
  }
  function doReset() {
    if (!running) return;
    snapshot(); L.resetRoom(w); toast('Der Raum wurde zurückgesetzt.', 1600); hud();
  }
  function hit() {
    const now = performance.now();
    w.hearts--; invuln = now + 1500; SFX.hit();
    const r = w.rooms[w.cur];
    if (r.entry) { w.px = r.entry.x; w.py = r.entry.y; }
    if (w.hearts <= 0) { w.hearts = 3; toast('Du wurdest besiegt. Neue Kraft! ❤️❤️❤️', 2400); }
    else toast('Autsch! Ein Gegner hat dich erwischt.', 1600);
    hud();
  }

  /* ---------- Eingabe ---------- */
  const keyDir = { ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: 'left', ArrowRight: 'right', w: 'up', s: 'down', a: 'left', d: 'right' };
  const stack = [];
  addEventListener('keydown', e => {
    const d = keyDir[e.key];
    if (d) { e.preventDefault(); if (!stack.includes(d)) { stack.push(d); queued = d; } src.key = stack[stack.length - 1]; }
    else if (e.key === ' ' || e.key === 'Enter' || e.key === 'e') { e.preventDefault(); doAction(); }
    else if (e.key === 'r') doReset();
    else if (e.key === 'z' || e.key === 'Backspace') { e.preventDefault(); undo(); }
  });
  addEventListener('keyup', e => {
    const d = keyDir[e.key];
    if (d) { const i = stack.indexOf(d); if (i > -1) stack.splice(i, 1); src.key = stack[stack.length - 1] || null; }
  });

  // Joystick-Kreis
  const pad = $('pad');
  const arrows = {}; pad.querySelectorAll('i').forEach(i => arrows[i.dataset.d] = i);
  function showDir(d) { Object.keys(arrows).forEach(k => arrows[k].classList.toggle('on', k === d)); }
  function padDirOf(e) {
    const r = pad.getBoundingClientRect();
    const dx = e.clientX - (r.left + r.width / 2), dy = e.clientY - (r.top + r.height / 2);
    if (Math.hypot(dx, dy) < 16) return null;
    return Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
  }
  function padSet(d) { if (d && d !== src.pad) queued = d; src.pad = d; showDir(d); }
  pad.addEventListener('pointerdown', e => { e.preventDefault(); pad.setPointerCapture(e.pointerId); padSet(padDirOf(e)); });
  pad.addEventListener('pointermove', e => { if (pad.hasPointerCapture(e.pointerId)) padSet(padDirOf(e)); });
  const padEnd = () => padSet(null);
  pad.addEventListener('pointerup', padEnd); pad.addEventListener('pointercancel', padEnd);

  // Wischen und Tippen direkt auf dem Spielfeld
  let sw = null;
  cv.addEventListener('pointerdown', e => { e.preventDefault(); cv.setPointerCapture(e.pointerId); sw = { x: e.clientX, y: e.clientY, t: performance.now(), moved: false }; });
  cv.addEventListener('pointermove', e => {
    if (!sw) return;
    let dx = e.clientX - sw.x, dy = e.clientY - sw.y;
    const len = Math.hypot(dx, dy);
    if (len > 22) {
      sw.moved = true;
      const d = Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
      if (d !== src.swipe) queued = d;
      src.swipe = d;
      if (len > 60) { sw.x = e.clientX - dx / len * 40; sw.y = e.clientY - dy / len * 40; }
    }
  });
  const swEnd = e => {
    if (sw && !sw.moved && performance.now() - sw.t < 300) doAction();
    sw = null; src.swipe = null;
  };
  cv.addEventListener('pointerup', swEnd); cv.addEventListener('pointercancel', () => { sw = null; src.swipe = null; });

  $('abtn').addEventListener('pointerdown', e => { e.preventDefault(); doAction(); });
  $('ubtn').addEventListener('click', undo);
  $('rbtn').addEventListener('click', doReset);
  $('jbtn').addEventListener('click', () => {
    const l = $('jlist'); l.innerHTML = '';
    if (!w.journal.length) { const d = document.createElement('p'); d.textContent = 'Noch nichts gefunden. Lies Steintafeln mit A.'; l.append(d); }
    w.journal.forEach(t => { const d = document.createElement('div'); d.className = 'clue'; d.textContent = t; l.append(d); });
    $('jour').classList.add('on');
  });
  $('jclose').addEventListener('click', () => $('jour').classList.remove('on'));
  $('go').addEventListener('click', () => { $('intro').classList.remove('on'); running = true; t0 = performance.now(); beep(440, .1); });
  $('again').addEventListener('click', () => { $('win').classList.remove('on'); newGame(); running = true; t0 = performance.now(); hideToast(); });

  function resize() {
    const st = $('stage').getBoundingClientRect();
    const s = Math.min(st.width / (W * TS), st.height / (H * TS));
    cv.style.width = Math.floor(W * TS * s) + 'px'; cv.style.height = Math.floor(H * TS * s) + 'px';
  }
  addEventListener('resize', resize); resize();

  /* ---------- Zeichnen ---------- */
  function rr(x, y, w_, h_, r, fill, stroke) {
    ctx.beginPath(); ctx.roundRect ? ctx.roundRect(x, y, w_, h_, r) : ctx.rect(x, y, w_, h_);
    if (fill) { ctx.fillStyle = fill; ctx.fill(); }
    if (stroke) { ctx.strokeStyle = stroke; ctx.stroke(); }
  }
  function wall(px, py) {
    ctx.fillStyle = '#141733'; ctx.fillRect(px, py, TS, TS);
    ctx.strokeStyle = '#2f3769'; ctx.lineWidth = 1;
    ctx.beginPath(); ctx.moveTo(px, py + 10.5); ctx.lineTo(px + TS, py + 10.5); ctx.moveTo(px, py + 21.5); ctx.lineTo(px + TS, py + 21.5);
    ctx.moveTo(px + 16.5, py); ctx.lineTo(px + 16.5, py + 10); ctx.moveTo(px + 8.5, py + 11); ctx.lineTo(px + 8.5, py + 21); ctx.moveTo(px + 24.5, py + 11); ctx.lineTo(px + 24.5, py + 21); ctx.moveTo(px + 16.5, py + 22); ctx.lineTo(px + 16.5, py + TS);
    ctx.stroke();
    ctx.fillStyle = '#8f9ae044'; ctx.fillRect(px, py, TS, 2);
  }
  function crystal(cx, cy, col, glow) {
    ctx.save(); if (glow) { ctx.shadowColor = col; ctx.shadowBlur = 14; }
    ctx.fillStyle = col; ctx.beginPath(); ctx.moveTo(cx, cy - 10); ctx.lineTo(cx + 8, cy); ctx.lineTo(cx, cy + 10); ctx.lineTo(cx - 8, cy); ctx.closePath(); ctx.fill(); ctx.restore();
    ctx.strokeStyle = '#000a'; ctx.lineWidth = 1.5; ctx.stroke();
  }
  function drawTile(r, x, y, t, time) {
    const px = x * TS, py = y * TS;
    ctx.fillStyle = ((x + y) & 1) ? '#4a5280' : '#4f5889'; ctx.fillRect(px, py, TS, TS);
    switch (t) {
      case '#': wall(px, py); break;
      case 'I':
        ctx.fillStyle = '#9fd8ee'; ctx.fillRect(px, py, TS, TS);
        ctx.strokeStyle = '#e4f7ff'; ctx.lineWidth = 2; ctx.beginPath();
        ctx.moveTo(px + 6, py + 14); ctx.lineTo(px + 14, py + 6); ctx.moveTo(px + 16, py + 26); ctx.lineTo(px + 26, py + 16); ctx.stroke();
        ctx.strokeStyle = '#7fbcd6'; ctx.lineWidth = 1; ctx.strokeRect(px + .5, py + .5, TS - 1, TS - 1); break;
      case '~':
        ctx.fillStyle = '#1d5aa8'; ctx.fillRect(px, py, TS, TS);
        ctx.strokeStyle = '#6fb1f0'; ctx.lineWidth = 2;
        for (let i = 0; i < 2; i++) {
          ctx.beginPath();
          for (let k = 0; k <= 16; k++) { const xx = px + k * 2, yy = py + 10 + i * 12 + Math.sin(time / 300 + k * .5 + x + i) * 2; k ? ctx.lineTo(xx, yy) : ctx.moveTo(xx, yy); }
          ctx.stroke();
        } break;
      case 'x':
        ctx.fillStyle = '#a88a5e'; ctx.fillRect(px, py, TS, TS);
        ctx.strokeStyle = '#6e5636'; ctx.lineWidth = 1.5; ctx.beginPath();
        ctx.moveTo(px + 4, py + 9); ctx.lineTo(px + 13, py + 15); ctx.lineTo(px + 10, py + 23); ctx.moveTo(px + 13, py + 15); ctx.lineTo(px + 24, py + 12); ctx.moveTo(px + 19, py + 21); ctx.lineTo(px + 28, py + 26); ctx.stroke();
        ctx.strokeStyle = '#d3b98a'; ctx.strokeRect(px + .5, py + .5, TS - 1, TS - 1); break;
      case 'o':
        ctx.fillStyle = '#05060f'; ctx.fillRect(px, py, TS, TS);
        ctx.fillStyle = '#1a1020'; ctx.fillRect(px + 3, py + 3, TS - 6, TS - 6); break;
      case 'r': case 'b': {
        const solid = (t === 'r') ? r.toggle === 0 : r.toggle === 1, col = t === 'r' ? '#e04b4b' : '#4a8fe0';
        if (solid) {
          rr(px + 1, py + 1, TS - 2, TS - 2, 4, col, '#0008');
          ctx.fillStyle = '#ffffff44'; ctx.fillRect(px + 4, py + 4, TS - 8, 4); ctx.fillStyle = '#00000033'; ctx.fillRect(px + 4, py + TS - 9, TS - 8, 5);
        } else {
          ctx.strokeStyle = col + '99'; ctx.lineWidth = 2; ctx.setLineDash([4, 4]); ctx.strokeRect(px + 4, py + 4, TS - 8, TS - 8); ctx.setLineDash([]);
        } break;
      }
      case 't':
        wall(px, py); crystal(px + 16, py + 16, r.toggle === 0 ? '#e04b4b' : '#4a8fe0', true); break;
      case 'P': {
        const on = L.blockAt(r, x, y);
        rr(px + 5, py + 5, TS - 10, TS - 10, 4, on ? '#e8c14a' : '#4b4426', '#0006'); break;
      }
      case 'G':
        if (r.open) { ctx.fillStyle = '#8a8fa8'; ctx.fillRect(px + 3, py, 4, 4); ctx.fillRect(px + 14, py, 4, 4); ctx.fillRect(px + 25, py, 4, 4); }
        else {
          ctx.fillStyle = '#0006'; ctx.fillRect(px, py, TS, TS);
          ctx.fillStyle = '#8a8fa8'; for (let i = 0; i < 4; i++) ctx.fillRect(px + 4 + i * 8, py + 1, 4, TS - 2);
          ctx.fillStyle = '#b5bad0'; ctx.fillRect(px, py + 5, TS, 4); ctx.fillRect(px, py + 22, TS, 4);
        } break;
      case 'D':
        rr(px + 2, py + 1, TS - 4, TS - 2, 4, '#7a4b22', '#3a2410');
        ctx.strokeStyle = '#5a3817'; ctx.beginPath(); ctx.moveTo(px + 11, py + 2); ctx.lineTo(px + 11, py + 30); ctx.moveTo(px + 21, py + 2); ctx.lineTo(px + 21, py + 30); ctx.stroke();
        ctx.fillStyle = '#f2c94c'; ctx.beginPath(); ctx.arc(px + 16, py + 16, 5, 0, 7); ctx.fill();
        ctx.fillStyle = '#3a2410'; ctx.fillRect(px + 15, py + 16, 2, 6); break;
      case 'm':
        wall(px, py);
        rr(px + 5, py + 4, TS - 10, TS - 7, 5, '#8d93ad', '#0006');
        ctx.fillStyle = '#4a506b'; ctx.fillRect(px + 10, py + 10, 12, 2); ctx.fillRect(px + 10, py + 15, 12, 2); ctx.fillRect(px + 10, py + 20, 8, 2); break;
      case '1': case '2': case '3': case '4': {
        wall(px, py);
        const n = +t, lit = r.open || (r.order && r.order.slice(0, r.seq).includes(n));
        ctx.save(); if (lit) { ctx.shadowColor = COL[n]; ctx.shadowBlur = 14; }
        ctx.fillStyle = lit ? COL[n] : COL[n] + '88'; ctx.beginPath(); ctx.arc(px + 16, py + 16, 9, 0, 7); ctx.fill(); ctx.restore();
        ctx.strokeStyle = '#000a'; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(px + 16, py + 16, 9, 0, 7); ctx.stroke(); break;
      }
    }
  }
  function drawExits(r, time) {
    const a = 0.5 + 0.35 * Math.sin(time / 280);
    const edges = [];
    for (let x = 1; x < W - 1; x++) { edges.push([x, 0, 0, -1]); edges.push([x, H - 1, 0, 1]); }
    for (let y = 1; y < H - 1; y++) { edges.push([0, y, -1, 0]); edges.push([W - 1, y, 1, 0]); }
    edges.forEach(([x, y, dx, dy]) => {
      const t = r.tiles[y][x];
      if (t === '#' || t === 'm' || '1234'.includes(t) || t === 't') return;
      if (!Object.values(w.rooms).some(o => o.rx === r.rx + dx && o.ry === r.ry + dy)) return;
      const cx = x * TS + 16, cy = y * TS + 16;
      ctx.save(); ctx.translate(cx, cy); ctx.rotate(Math.atan2(dy, dx));
      ctx.fillStyle = `rgba(255,216,74,${a})`; ctx.strokeStyle = '#000a'; ctx.lineWidth = 1.5;
      ctx.beginPath(); ctx.moveTo(-6, -8); ctx.lineTo(8, 0); ctx.lineTo(-6, 8); ctx.lineTo(-2, 0); ctx.closePath(); ctx.fill(); ctx.stroke();
      ctx.restore();
    });
  }
  function drawItem(it, time) {
    const px = it.x * TS, py = it.y * TS, bob = Math.sin(time / 250) * 2;
    ctx.fillStyle = `rgba(255,236,150,${0.18 + 0.12 * Math.sin(time / 300)})`;
    ctx.beginPath(); ctx.arc(px + 16, py + 16, 15, 0, 7); ctx.fill();
    if (it.t === 'k') {
      ctx.fillStyle = '#f2c94c'; ctx.strokeStyle = '#f2c94c'; ctx.lineWidth = 3;
      ctx.beginPath(); ctx.arc(px + 12, py + 13 + bob, 5, 0, 7); ctx.stroke();
      ctx.fillRect(px + 16, py + 12 + bob, 11, 3); ctx.fillRect(px + 22, py + 15 + bob, 3, 5); ctx.fillRect(px + 26, py + 15 + bob, 3, 4);
    } else if (it.t === 'w') {
      ctx.save(); ctx.translate(px + 16, py + 16 + bob); ctx.rotate(-Math.PI / 4);
      ctx.fillStyle = '#d6e4ff'; ctx.fillRect(-2, -13, 4, 17); ctx.fillStyle = '#c28a2b'; ctx.fillRect(-6, 4, 12, 3); ctx.fillStyle = '#7a4b22'; ctx.fillRect(-2, 7, 4, 6); ctx.restore();
    } else if (it.t === 'j') {
      ctx.save(); ctx.shadowColor = '#ffb03b'; ctx.shadowBlur = 12;
      ctx.fillStyle = '#ffb03b'; ctx.beginPath(); ctx.moveTo(px + 16, py + 6 + bob); ctx.lineTo(px + 24, py + 16 + bob); ctx.lineTo(px + 16, py + 26 + bob); ctx.lineTo(px + 8, py + 16 + bob); ctx.closePath(); ctx.fill(); ctx.restore();
      ctx.fillStyle = '#fff9'; ctx.beginPath(); ctx.moveTo(px + 16, py + 9 + bob); ctx.lineTo(px + 20, py + 16 + bob); ctx.lineTo(px + 16, py + 16 + bob); ctx.closePath(); ctx.fill();
    } else if (it.t === 'c') {
      ctx.save(); ctx.shadowColor = '#7cf0ff'; ctx.shadowBlur = 14 + Math.sin(time / 200) * 6;
      ctx.fillStyle = '#7cf0ff'; ctx.beginPath(); ctx.moveTo(px + 16, py + 3 + bob); ctx.lineTo(px + 26, py + 16 + bob); ctx.lineTo(px + 16, py + 29 + bob); ctx.lineTo(px + 6, py + 16 + bob); ctx.closePath(); ctx.fill(); ctx.restore();
      ctx.fillStyle = '#fff8'; ctx.beginPath(); ctx.moveTo(px + 16, py + 6 + bob); ctx.lineTo(px + 21, py + 16 + bob); ctx.lineTo(px + 16, py + 16 + bob); ctx.closePath(); ctx.fill();
    }
  }
  function drawBlock(b, on) {
    const px = b.vx * TS, py = b.vy * TS;
    rr(px + 2, py + 2, TS - 4, TS - 4, 5, '#8e94a8', on ? '#e8c14a' : '#0007');
    ctx.fillStyle = '#b4b9cb'; ctx.fillRect(px + 4, py + 4, TS - 8, 3); ctx.fillRect(px + 4, py + 4, 3, TS - 8);
    ctx.fillStyle = '#5d6379'; ctx.fillRect(px + 4, py + TS - 7, TS - 8, 3); ctx.fillRect(px + TS - 7, py + 4, 3, TS - 8);
    ctx.strokeStyle = '#6c7289'; ctx.lineWidth = 1; ctx.strokeRect(px + 10.5, py + 10.5, TS - 21, TS - 21);
  }
  function drawEnemy(e, time) {
    const px = e.vx * TS, py = e.vy * TS + Math.sin(time / 120 + e.x) * 1.5;
    ctx.fillStyle = '#0005'; ctx.beginPath(); ctx.ellipse(px + 16, py + 27, 10, 4, 0, 0, 7); ctx.fill();
    ctx.fillStyle = '#d94a4a'; ctx.beginPath(); ctx.arc(px + 16, py + 15, 11, Math.PI, 0); ctx.lineTo(px + 27, py + 26);
    for (let i = 0; i < 4; i++) ctx.lineTo(px + 27 - (i + 1) * 5.5, py + (i % 2 ? 26 : 22));
    ctx.closePath(); ctx.fill();
    ctx.fillStyle = '#fff'; ctx.beginPath(); ctx.arc(px + 12, py + 14, 3.2, 0, 7); ctx.arc(px + 20, py + 14, 3.2, 0, 7); ctx.fill();
    ctx.fillStyle = '#300'; ctx.beginPath(); ctx.arc(px + 12 + e.d * (e.ax === 'x' ? 1 : 0), py + 14 + (e.ax === 'y' ? e.d : 0), 1.6, 0, 7); ctx.arc(px + 20 + e.d * (e.ax === 'x' ? 1 : 0), py + 14 + (e.ax === 'y' ? e.d : 0), 1.6, 0, 7); ctx.fill();
  }
  function drawPlayer(x, y, face, time) {
    if (time < invuln && Math.floor(time / 80) % 2) return;
    const cx = x * TS + 16, cy = y * TS + 16;
    ctx.fillStyle = '#0006'; ctx.beginPath(); ctx.ellipse(cx, cy + 12, 9, 4, 0, 0, 7); ctx.fill();
    rr(cx - 7, cy - 1, 14, 13, 4, '#2f9e4f');
    ctx.fillStyle = '#7a4b22'; ctx.fillRect(cx - 7, cy + 5, 14, 2);
    ctx.fillStyle = '#f2c9a0'; ctx.beginPath(); ctx.arc(cx, cy - 5, 7, 0, 7); ctx.fill();
    ctx.fillStyle = '#2f9e4f'; ctx.beginPath(); ctx.moveTo(cx - 8, cy - 5); ctx.quadraticCurveTo(cx, cy - 18, cx + 8, cy - 5); ctx.lineTo(cx + 4, cy - 7); ctx.lineTo(cx - 4, cy - 7); ctx.closePath(); ctx.fill();
    ctx.fillStyle = '#222';
    if (face === 'left') ctx.fillRect(cx - 5, cy - 5, 2, 3);
    else if (face === 'right') ctx.fillRect(cx + 3, cy - 5, 2, 3);
    else if (face === 'down') { ctx.fillRect(cx - 4, cy - 5, 2, 3); ctx.fillRect(cx + 2, cy - 5, 2, 3); }
    if (w.sword) {
      const sl = time < slashUntil, d = L.DIRS[face];
      ctx.strokeStyle = sl ? '#fff' : '#cdd7ff'; ctx.lineWidth = sl ? 4 : 3; ctx.lineCap = 'round';
      const len = sl ? 22 : 11;
      ctx.beginPath(); ctx.moveTo(cx + d[0] * 6, cy + 2 + d[1] * 6); ctx.lineTo(cx + d[0] * len, cy + 2 + d[1] * len); ctx.stroke(); ctx.lineCap = 'butt';
    }
  }

  function draw(time) {
    const r = w.rooms[w.cur];
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const t = r.tiles[y][x];
      drawTile(r, x, y, t, time);
      if (t !== '#' && y > 0 && r.tiles[y - 1][x] === '#') { ctx.fillStyle = '#00000040'; ctx.fillRect(x * TS, y * TS, TS, 6); }
    }
    drawExits(r, time);
    r.items.forEach(it => drawItem(it, time));
    r.blocks.forEach(b => drawBlock(b, r.tiles[b.y][b.x] === 'P'));
    r.enemies.forEach(e => { if (e.alive) drawEnemy(e, time); });
    drawPlayer(pv.x, pv.y, w.face, time);
    if (time < flash) { ctx.fillStyle = '#ffffff22'; ctx.fillRect(0, 0, W * TS, H * TS); }
  }

  /* ---------- Hauptschleife ---------- */
  let last = performance.now();
  function frame(t) {
    const dt = Math.min(0.05, (t - last) / 1000); last = t;
    const r = w.rooms[w.cur];
    if (running) {
      if (t >= lockUntil) {
        const d = queued || held();
        if (d) { tryMove(d); queued = null; }
      }
      if (t >= nextEnemy) { L.stepEnemies(w); nextEnemy = t + 450; }
      if (t >= invuln && L.enemyAt(r, w.px, w.py)) hit();
    }
    const k = 1 - Math.exp(-dt * 20);
    pv.x += (w.px - pv.x) * k; pv.y += (w.py - pv.y) * k;
    r.blocks.forEach(b => { if (b.vx === undefined) { b.vx = b.x; b.vy = b.y; } b.vx += (b.x - b.vx) * k; b.vy += (b.y - b.vy) * k; });
    r.enemies.forEach(e => { if (e.vx === undefined) { e.vx = e.x; e.vy = e.y; } e.vx += (e.x - e.vx) * k * .6; e.vy += (e.y - e.vy) * k * .6; });
    draw(t);
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);

  window.__game = { get w() { return w; }, tryMove, doAction, undo, setRunning: v => { running = v; } };
})();
