(function () {
  const L = window.Logic, WD = window.WORLD, D = window.Daily, S = window.Sound;
  const TS = 32, W = L.W, H = L.H;
  const BASE_W = W * TS, BASE_H = H * TS;
  const cv = document.getElementById('cv');
  const ctx = cv.getContext('2d');
  const $ = id => document.getElementById(id);

  // Offscreen-Puffer für weiches Zelda-Raumgleiten
  const slideBuf = document.createElement('canvas');
  const slideCtx = slideBuf.getContext('2d');
  let slideAnim = null; // { start, dur, dx, dy }

  const SAVE_KEY = 'tempel_des_kristalls_save_v2';
  const RECORDS_KEY = 'tempel_des_kristalls_records_v2';
  const DAILY_KEY = 'tempel_des_kristalls_daily_v3';
  const PREFS_KEY = 'tempel_des_kristalls_prefs_v2';

  const COL = { 1: '#4aa3ff', 2: '#ff5c5c', 3: '#4ade80', 4: '#fbbf24' };
  const MAIN_DEFS = WD.rooms.filter(r => !r.bonus);
  const MAIN_IDS = MAIN_DEFS.map(r => r.id);

  const THEMES = {
    stone:   { flA: '#434b74', flB: '#4a537e', wall: '#171c38', mortar: '#2c3663', cap: '#6a78b8', tint: 'rgba(130,150,255,0.04)' },
    ice:     { flA: '#3d517c', flB: '#445987', wall: '#13203d', mortar: '#274375', cap: '#7cc6f5', tint: 'rgba(103,232,249,0.08)' },
    water:   { flA: '#384f73', flB: '#3e577e', wall: '#11223a', mortar: '#23466d', cap: '#5fb4d9', tint: 'rgba(56,189,248,0.07)' },
    color:   { flA: '#464974', flB: '#4e5280', wall: '#1b1a3a', mortar: '#35346d', cap: '#8a82cc', tint: 'rgba(167,139,250,0.06)' },
    ruin:    { flA: '#4b476b', flB: '#534e75', wall: '#1f1a33', mortar: '#3d335c', cap: '#9a84b8', tint: 'rgba(251,191,36,0.05)' },
    barrier: { flA: '#404770', flB: '#474f7a', wall: '#161b38', mortar: '#2e386d', cap: '#7b8bd4', tint: 'rgba(129,140,248,0.06)' },
    vault:   { flA: '#464166', flB: '#4e4870', wall: '#1d1633', mortar: '#3b2e61', cap: '#c9a25e', tint: 'rgba(246,196,83,0.06)' },
    shrine:  { flA: '#405078', flB: '#475985', wall: '#131d3b', mortar: '#2a4173', cap: '#7de3f5', tint: 'rgba(103,232,249,0.10)' }
  };

  let mode = 'main'; // 'main' | 'daily'
  let mainWorld = null;
  let dailyWorld = null;
  let dailyDef = null;
  let w = null;
  let running = false;

  let nextEnemy = 0, invuln = 0, slashUntil = 0, lockUntil = 0, flash = 0, flashCol = '#ffffff26';
  let shakeUntil = 0, shakeMag = 0;
  let toastTimer = 0, bannerTimer = 0;
  let dialog = false, queued = null, hist = [];
  let particles = [];
  let dpr = Math.min(2.5, window.devicePixelRatio || 1);
  let saveTimer = null;
  let minimapHitboxes = [];

  const src = { key: null, pad: null, swipe: null };
  const pv = { x: 0, y: 0 };
  const held = () => src.swipe || src.pad || src.key;

  /* ---------- Persistenz ---------- */
  function loadJSON(key, fallback) {
    try { const raw = localStorage.getItem(key); return raw ? JSON.parse(raw) : fallback; }
    catch (e) { return fallback; }
  }
  function saveJSON(key, val) {
    try { localStorage.setItem(key, JSON.stringify(val)); } catch (e) {}
  }

  let prefs = loadJSON(PREFS_KEY, { muted: false, musicMuted: false, touchDesktop: false });
  let records = loadJSON(RECORDS_KEY, { clears: 0, bestTimeMs: null, bestSteps: null, roomBest: {}, roomStars: {}, bonusCleared: false });
  let dailyState = loadJSON(DAILY_KEY, { streak: 0, lastDate: null, completed: {} });

  function applyPrefs() {
    S.setSfxMuted(!!prefs.muted);
    S.setMusicMuted(!!prefs.musicMuted);
    const sfxIco = prefs.muted ? '🔇' : '🔊';
    const musIco = prefs.musicMuted ? '🔇' : '🎵';
    if ($('m-mute-btn')) $('m-mute-btn').textContent = sfxIco;
    if ($('d-mute-btn')) $('d-mute-btn').textContent = sfxIco;
    if ($('m-music-btn')) { $('m-music-btn').textContent = musIco; $('m-music-btn').style.opacity = prefs.musicMuted ? '0.55' : '1'; }
    if ($('d-music-btn')) { $('d-music-btn').textContent = musIco; $('d-music-btn').style.opacity = prefs.musicMuted ? '0.55' : '1'; }
    document.body.classList.toggle('show-touch', !!prefs.touchDesktop);
  }

  function scheduleSave() {
    if (mode !== 'main') return;
    clearTimeout(saveTimer);
    saveTimer = setTimeout(() => {
      if (!mainWorld) return;
      saveJSON(SAVE_KEY, {
        world: L.serializeWorld(mainWorld),
        savedAt: Date.now()
      });
    }, 180);
  }

  function clearSave() {
    clearTimeout(saveTimer);
    try { localStorage.removeItem(SAVE_KEY); } catch (e) {}
  }

  function formatTime(ms) {
    const s = Math.max(0, Math.floor((ms || 0) / 1000));
    return Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0');
  }

  function syncMusicZone() {
    if (!w) return;
    const r = w.rooms[w.cur];
    if (r.boss && r.boss.active && !r.boss.defeated) S.setZone('boss');
    else S.setZone(r.theme || 'stone');
  }

  /* ---------- Partikel & Effekte ---------- */
  function spawnParticles(tx, ty, color, count = 10, speed = 75, life = 0.45, size = 3.2) {
    const cx = tx * TS + TS / 2, cy = ty * TS + TS / 2;
    for (let i = 0; i < count; i++) {
      const ang = Math.random() * Math.PI * 2;
      const sp = speed * (0.35 + Math.random() * 0.85);
      particles.push({
        x: cx + (Math.random() - 0.5) * 10,
        y: cy + (Math.random() - 0.5) * 10,
        vx: Math.cos(ang) * sp,
        vy: Math.sin(ang) * sp,
        life, maxLife: life, color,
        size: size * (0.6 + Math.random() * 0.7)
      });
    }
  }

  function triggerShake(mag = 4, ms = 180) {
    shakeMag = mag;
    shakeUntil = performance.now() + ms;
  }

  function captureSlide(dir) {
    const d = L.DIRS[dir];
    if (!d) return;
    slideBuf.width = cv.width;
    slideBuf.height = cv.height;
    slideCtx.clearRect(0, 0, slideBuf.width, slideBuf.height);
    slideCtx.drawImage(cv, 0, 0);
    slideAnim = { start: performance.now(), dur: 240, dx: d[0], dy: d[1] };
  }

  /* ---------- UI & Zielanzeige ---------- */
  function toast(text, ms, isDialog = false) {
    const t = $('toast');
    t.className = 'on' + (isDialog ? ' dialog' : '');
    if (isDialog) {
      t.innerHTML = '';
      const span = document.createElement('span');
      span.textContent = text;
      const hint = document.createElement('span');
      hint.className = 'tap-hint';
      hint.textContent = 'Tippen oder Taste drücken zum Schließen';
      t.append(span, hint);
    } else {
      t.textContent = text;
    }
    clearTimeout(toastTimer);
    if (ms !== 0) toastTimer = setTimeout(() => { t.classList.remove('on', 'dialog'); dialog = false; }, ms || 2600);
  }

  function hideToast() {
    $('toast').classList.remove('on', 'dialog');
    dialog = false;
  }

  function banner(text) {
    const b = $('banner');
    b.textContent = text;
    b.classList.add('on');
    clearTimeout(bannerTimer);
    bannerTimer = setTimeout(() => b.classList.remove('on'), 1900);
  }

  function objective() {
    const r = w.rooms[w.cur];
    const count = t => r.items.filter(i => i.t === t).length;
    if (mode === 'daily') {
      if (r.def.archetype === 'ice') return 'Tages-Eisprüfung: Sammle alle ' + count('j') + ' Edelsteine 🔶 und erreiche den Kristall 💎 oben.';
      if (r.def.archetype === 'mirror') return r.open ? 'Das Tor ist offen — hol dir den Tages-Kristall 💎!' : 'Tages-Spiegelkammer: Drehe die Spiegel (A), bis das Licht den Empfänger trifft.';
      return 'Tages-Barrierenweiche: Schalte Rot/Blau-Barrieren (A) um und erreiche den Kristall 💎 ganz oben.';
    }
    switch (w.cur) {
      case 'r0':
        if (r.tiles[0][5] !== 'D') return L.isBonusUnlocked(w)
          ? 'Nordtür offen ↑ · Das goldene Bonus-Portal unten rechts ✨ ist freigeschaltet!'
          : 'Die Nordtür ist offen. Geh weiter in die Eishalle ↑';
        if (count('k')) return 'Belege beide gelben Druckplatten für das Gitter zum Schlüssel 🗝️.' + (count('w') ? ' Unten links liegt das Schwert ⚔️.' : '');
        return 'Du hast den Schlüssel 🗝️ — schließe die Tür oben in der Mitte auf ↑';
      case 'r1':
        if (r.tiles[0][5] !== 'D') return 'Die Nordtür ist offen. Weiter zur Halle der Farben ↑';
        if (w.keys > 0) return 'Mit dem Schlüssel geht es zur Nordtür oben in der Mitte ↑';
        return 'Rutsche über das Eis zum Ost-Ausgang → (Wasserkammer) und lies oben links Tafel I.';
      case 'r2':
        if (count('k')) return 'Baue mit zwei Blöcken eine Brücke durch das Wasser für Schlüssel 🗝️, Tafel II & Relikt 🏺.';
        return 'Zurück nach Westen ← in die Eishalle und dann durch die Nordtür ↑';
      case 'r3':
        if (!r.open) return 'Aktiviere die vier Element-Schalter oben in der Reihenfolge der beiden Tafeln (📜).';
        return 'Das Osttor → ist offen!';
      case 'r4':
        if (!r.open) return 'Sammle alle ' + count('j') + ' Edelsteine 🔶 auf dem brüchigen Boden ein.';
        return 'Alle Edelsteine gefunden! Das Osttor → ist offen.';
      case 'r5':
        if (!r.open) return 'Lass beide Steinblöcke über das Eis auf die gelben Platten oben rechts gleiten.';
        return 'Das Osttor → zur Eisbrücke ist offen!';
      case 'r6':
        return 'Lass zwei Blöcke über das Eis in den Wassergraben rutschen, um den Weg nach Süden ↓ zu bauen.';
      case 'r7':
        return 'Nutze die Kristallschalter (A), um rote/blaue Barrieren umzuschalten und nach Süden ↓ zu gelangen.';
      case 'r8':
        if (!r.open) return 'Schiebe alle drei Blöcke auf die Druckplatten, um das Westtor ← zu öffnen.';
        return 'Das Westtor ← zur Kristall-Weiche ist offen!';
      case 'r9':
        if (r.tiles[0][5] !== 'D') return 'Die finale Nordtür ↑ ist offen — stell dich dem Kristallwächter!';
        if (w.keys > 0) return 'Meisterschlüssel 🗝️ bereit! Öffne die finale Nordtür ↑ zum Kristallschrein!';
        if (!r.open) return 'Schiebe beide Blöcke durch geöffnete Barrieren auf die linken Druckplatten (öffnet Westtor ←).';
        return 'Das Westtor ← zum Wächter-Gewölbe (letzter Schlüssel) ist offen!';
      case 'r10':
        if (count('k')) return r.open ? 'Das Gitter oben rechts ist offen — hol dir den Meisterschlüssel 🗝️!' : 'Sammle alle ' + count('j') + ' Edelsteine 🔶 auf dem brüchigen Boden.';
        return 'Meisterschlüssel 🗝️ gefunden! Kehre nach Osten → zur Kristall-Weiche zurück.';
      case 'r11':
        if (r.boss && !r.boss.defeated) {
          return r.boss.shield
            ? 'Kristallwächter (Phase ' + r.boss.phase + '/3): Drehe einen Spiegel (A), um den Schild mit Licht zu brechen!'
            : '⚡ Schild gebrochen! Schlage den Wächter mit dem Schwert (A) oder halte den Lichtstrahl auf ihm!';
        }
        return 'Der Kristallwächter ist besiegt — hol dir den Tempelkristall 💎!';
      case 'r12':
        if (w.bonusCleared) return '✨ Kammer des Lichts gemeistert! Geh nach Süden ↓ zurück zur Vorhalle.';
        return r.open ? 'Das Schatzgitter ist offen — hol dir das Goldene Licht-Relikt 🏺!' : 'Nutze Teleporter, drehe alle 4 Spiegel ins Ziel und schiebe den Block auf die Platte!';
      default:
        return 'Finde den Tempelkristall 💎';
    }
  }

  function updateBossBar() {
    const bar = $('boss-bar');
    const r = w.rooms[w.cur];
    if (!r || !r.boss || !r.boss.active || r.boss.defeated) {
      bar.classList.remove('on', 'vuln');
      return;
    }
    const b = r.boss;
    bar.classList.add('on');
    bar.classList.toggle('vuln', !b.shield);
    $('boss-name').textContent = '💎 Kristallwächter · Phase ' + b.phase + '/3';
    $('boss-status').textContent = b.shield ? '🛡️ Schild aktiv' : '⚡ Verwundbar!';
    $('boss-fill').style.width = Math.max(0, (b.hp / b.maxHp) * 100) + '%';
  }

  function updateHintsUI() {
    const r = w.rooms[w.cur];
    const shown = (w.roomHints && w.roomHints[w.cur]) || 0;
    const total = r.hints.length;
    const dBtn = $('d-hint-btn');
    if (dBtn) {
      dBtn.textContent = shown >= total ? '💡 Alle Tipps (' + total + '/' + total + ')' : '💡 Tipp (' + shown + '/' + total + ')';
      dBtn.disabled = shown >= total;
    }
    const dList = $('d-hints');
    if (dList) {
      dList.innerHTML = '';
      for (let i = 0; i < shown; i++) {
        const div = document.createElement('div');
        div.className = 'hint-item';
        div.innerHTML = '<b>Tipp ' + (i + 1) + ':</b> ';
        div.append(document.createTextNode(r.hints[i]));
        dList.append(div);
      }
    }
    if ($('hint-ov').classList.contains('on')) renderHintOverlay();
  }

  function revealNextHint() {
    if (!w) return;
    const r = w.rooms[w.cur];
    w.roomHints = w.roomHints || {};
    const shown = w.roomHints[w.cur] || 0;
    if (shown >= r.hints.length) {
      toast('Alle Tipps für diesen Raum sind bereits sichtbar.', 1600);
      return;
    }
    w.roomHints[w.cur] = shown + 1;
    w.hintsUsed = (w.hintsUsed || 0) + 1;
    S.tone(620, 0.1, 'sine', 0.04);
    updateHintsUI();
    scheduleSave();
  }

  function renderHintOverlay() {
    const r = w.rooms[w.cur];
    const shown = (w.roomHints && w.roomHints[w.cur]) || 0;
    $('hint-ov-title').textContent = '💡 Tipps · ' + r.name;
    $('hint-ov-obj').textContent = objective();
    const list = $('hint-ov-list');
    list.innerHTML = '';
    if (shown === 0) {
      const p = document.createElement('p');
      p.style.fontSize = '13px';
      p.textContent = 'Noch kein Tipp geöffnet. Ohne Tipps und innerhalb der Par-Schritte winken ★★★!';
      list.append(p);
    } else {
      for (let i = 0; i < shown; i++) {
        const div = document.createElement('div');
        div.className = 'hint-item';
        div.innerHTML = '<b>Tipp ' + (i + 1) + ':</b> ';
        div.append(document.createTextNode(r.hints[i]));
        list.append(div);
      }
    }
    const more = $('hint-more-btn');
    more.disabled = shown >= r.hints.length;
    more.textContent = shown >= r.hints.length ? 'Alle Tipps offen' : 'Tipp ' + (shown + 1) + ' von ' + r.hints.length + ' zeigen';
  }

  function updateActionButton() {
    const btn = $('abtn'), ico = $('a-ico'), lbl = $('a-lbl');
    if (!btn || !w) return;
    const target = L.findInteractable(w);
    if (target) {
      btn.classList.add('ready');
      if (target.kind === 'mirror') { ico.textContent = '🪞'; lbl.textContent = 'Drehen'; }
      else if (target.kind === 'tablet') { ico.textContent = '📜'; lbl.textContent = 'Lesen'; }
      else if (target.kind === 'toggle') { ico.textContent = '💎'; lbl.textContent = 'Wechsel'; }
      else if (target.kind === 'color') { ico.textContent = '🔘'; lbl.textContent = 'Schalter'; }
      else if (target.kind === 'enemy' || target.kind === 'boss') { ico.textContent = '⚔️'; lbl.textContent = 'Schlag'; }
    } else {
      btn.classList.remove('ready');
      ico.textContent = w.sword ? '⚔️' : 'A';
      lbl.textContent = w.sword ? 'Schwert' : 'Aktion';
    }
  }

  function hud() {
    const r = w.rooms[w.cur];
    const isDaily = mode === 'daily';
    const idx = isDaily ? 1 : (r.bonus ? 13 : MAIN_IDS.indexOf(w.cur) + 1);
    const heartsStr = '❤️'.repeat(Math.max(0, w.hearts)) + '🖤'.repeat(Math.max(0, 3 - w.hearts));
    const invStr = isDaily ? '📅 ' + dailyDef.dateKey.slice(5) : ((w.sword ? '⚔️ ' : '') + '🗝️×' + w.keys);
    const objStr = objective();

    $('m-hearts').textContent = heartsStr;
    $('m-room').textContent = isDaily ? r.name : (r.bonus ? '✨ ' + r.name : idx + '/12 · ' + r.name);
    $('m-inv').textContent = invStr;
    $('m-obj').textContent = objStr;
    $('m-exit-daily').style.display = isDaily ? 'inline-flex' : 'none';

    $('d-hearts').textContent = heartsStr;
    $('d-room-name').textContent = r.name;
    $('d-room-num').textContent = isDaily ? '📅 ' + dailyDef.dateKey : (r.bonus ? '✨ Bonus' : idx + ' / 12');
    $('d-inv').textContent = invStr;
    $('d-obj').textContent = objStr;
    $('d-steps').textContent = '👣 ' + w.steps;
    $('d-room-steps').textContent = 'Raum: ' + r.steps + (r.par ? '/' + r.par : '');
    $('d-time').textContent = '⏱ ' + formatTime(w.elapsedMs);

    const stars = mainWorld ? L.countTotalStars(mainWorld) : 0;
    const relics = mainWorld ? (mainWorld.relics || 0) : 0;
    $('d-stars').textContent = '★ ' + stars + '/36';
    $('d-relics').textContent = '🏺 ' + Math.min(5, relics) + '/5';
    $('d-streak').textContent = '🔥 ' + (dailyState.streak || 0);

    const clearedCnt = mainWorld ? MAIN_IDS.filter(id => mainWorld.rooms[id].cleared).length : 0;
    $('d-cleared-count').textContent = clearedCnt + '/12 gelöst';
    $('d-map-card').style.display = isDaily ? 'none' : 'flex';
    $('d-daily-btn').textContent = isDaily ? '🏛️ Zurück zum Tempel' : '📅 Tages-Rätsel';

    const jc = w.journal.length;
    $('d-jour-cnt').textContent = jc ? '(' + jc + ')' : '';
    const jb = $('m-jour-badge');
    jb.textContent = jc;
    jb.classList.toggle('on', jc > 0);

    updateBossBar();
    updateHintsUI();
    updateActionButton();
    if (!isDaily) {
      drawMinimap($('minimap-cv'));
      if ($('map-ov').classList.contains('on')) drawMinimap($('map-ov-cv'));
    }
  }

  /* ---------- Interaktive Minikarte (4x3 + Bonus + Schnellreise) ---------- */
  function drawMinimap(canvas) {
    if (!canvas || !mainWorld) return;
    const c = canvas.getContext('2d');
    const cw = canvas.width, ch = canvas.height;
    c.clearRect(0, 0, cw, ch);

    const cols = 4, rows = 3;
    const padX = 10, padY = 8, gapX = 10, gapY = 10;
    const bonusH = 34;
    const gridH = ch - padY * 2 - bonusH - 10;
    const cellW = (cw - padX * 2 - gapX * (cols - 1)) / cols;
    const cellH = (gridH - gapY * (rows - 1)) / rows;

    const boxes = [];
    const byCoord = {};
    MAIN_IDS.forEach(id => { const rm = mainWorld.rooms[id]; byCoord[rm.rx + ',' + rm.ry] = rm; });

    // Verbindungen
    MAIN_IDS.forEach(id => {
      const rm = mainWorld.rooms[id];
      if (!rm.visited) return;
      const x1 = padX + rm.rx * (cellW + gapX) + cellW / 2;
      const y1 = padY + rm.ry * (cellH + gapY) + cellH / 2;
      const checkEdge = (dx, dy, cells) => {
        const nb = byCoord[(rm.rx + dx) + ',' + (rm.ry + dy)];
        if (!nb) return;
        let chEdge = null;
        for (const [cx, cy] of cells) {
          const t = rm.tiles[cy][cx];
          if (!'#Fm1234t^v<>'.includes(t)) { chEdge = t; break; }
        }
        if (!chEdge) return;
        const x2 = padX + nb.rx * (cellW + gapX) + cellW / 2;
        const y2 = padY + nb.ry * (cellH + gapY) + cellH / 2;
        const locked = chEdge === 'D';
        const gated = chEdge === 'G' && !rm.open;
        c.strokeStyle = locked ? '#fbbf24' : (gated ? '#f87171' : '#67e8f9');
        c.lineWidth = locked || gated ? 2.5 : 3.5;
        c.beginPath(); c.moveTo(x1, y1); c.lineTo(x2, y2); c.stroke();
        if (locked) {
          c.fillStyle = '#fbbf24';
          c.beginPath(); c.arc((x1 + x2) / 2, (y1 + y2) / 2, 4, 0, Math.PI * 2); c.fill();
        }
      };
      const north = [], south = [], west = [], east = [];
      for (let x = 1; x < W - 1; x++) { north.push([x, 0]); south.push([x, H - 1]); }
      for (let y = 1; y < H - 1; y++) { west.push([0, y]); east.push([W - 1, y]); }
      checkEdge(0, -1, north); checkEdge(0, 1, south); checkEdge(-1, 0, west); checkEdge(1, 0, east);
    });

    // 12 Haupträume
    MAIN_IDS.forEach((id, idx) => {
      const rm = mainWorld.rooms[id];
      const rx = padX + rm.rx * (cellW + gapX);
      const ry = padY + rm.ry * (cellH + gapY);
      const isCur = mode === 'main' && mainWorld.cur === id;
      boxes.push({ id, x: rx, y: ry, w: cellW, h: cellH });

      c.beginPath();
      c.roundRect ? c.roundRect(rx, ry, cellW, cellH, 7) : c.rect(rx, ry, cellW, cellH);
      if (!rm.visited) {
        c.fillStyle = '#121830'; c.fill();
        c.strokeStyle = '#242e57'; c.lineWidth = 1; c.stroke();
        c.fillStyle = '#475480'; c.font = '700 11px system-ui';
        c.textAlign = 'center'; c.textBaseline = 'middle';
        c.fillText('?', rx + cellW / 2, ry + cellH / 2);
        return;
      }

      c.fillStyle = isCur ? '#255294' : (rm.cleared ? '#173d35' : '#1f284d');
      c.fill();
      c.strokeStyle = isCur ? '#67e8f9' : (rm.cleared ? '#4ade80' : '#5a6cb5');
      c.lineWidth = isCur ? 2.4 : 1.4;
      c.stroke();

      c.fillStyle = isCur ? '#ffffff' : '#d8e0ff';
      c.font = '700 10.5px system-ui';
      c.textAlign = 'left'; c.textBaseline = 'top';
      c.fillText('R' + (idx + 1), rx + 5, ry + 3);

      // Relikt- oder Schlüssel-Indikator rechts oben
      let topIco = '';
      if (rm.items.some(i => i.t === 'c')) topIco = '💎';
      else if (rm.items.some(i => i.t === 'k')) topIco = '🗝️';
      else if (rm.items.some(i => i.t === 'R')) topIco = '🏺';
      else if (rm.text && !mainWorld.journal.includes(rm.text)) topIco = '📜';
      if (topIco) {
        c.font = '10px system-ui';
        c.textAlign = 'right'; c.textBaseline = 'top';
        c.fillText(topIco, rx + cellW - 4, ry + 3);
      }

      // Sterne unten
      if (rm.stars > 0) {
        c.font = '700 10px system-ui';
        c.fillStyle = '#fbbf24';
        c.textAlign = 'center'; c.textBaseline = 'bottom';
        c.fillText('★'.repeat(rm.stars) + '☆'.repeat(3 - rm.stars), rx + cellW / 2, ry + cellH - 2);
      }
    });

    // Bonus-Schatzkammer Leiste unten
    const by = padY + gridH + 8;
    const bw = cw - padX * 2;
    const unlocked = L.isBonusUnlocked(mainWorld);
    const br = mainWorld.rooms.r12;
    const isBonusCur = mode === 'main' && mainWorld.cur === 'r12';
    boxes.push({ id: 'r12', x: padX, y: by, w: bw, h: bonusH });

    c.beginPath();
    c.roundRect ? c.roundRect(padX, by, bw, bonusH, 8) : c.rect(padX, by, bw, bonusH);
    c.fillStyle = isBonusCur ? '#3d3316' : (unlocked ? (br.cleared ? '#1e3b2e' : '#29224a') : '#101428');
    c.fill();
    c.strokeStyle = isBonusCur ? '#fbbf24' : (unlocked ? '#f6c453' : '#2a335c');
    c.lineWidth = isBonusCur ? 2.2 : 1.3;
    c.stroke();

    c.font = '700 11.5px system-ui';
    c.fillStyle = unlocked ? '#ffe9ad' : '#6b76a3';
    c.textAlign = 'center'; c.textBaseline = 'middle';
    const bTxt = unlocked
      ? (br.cleared ? '✨ Kammer des Lichts · Gemeistert ✓' : '✨ Kammer des Lichts · Schnellreise bereit')
      : '🔒 Kammer des Lichts (18★ oder 3 Relikte)';
    c.fillText(bTxt, padX + bw / 2, by + bonusH / 2);

    canvas._boxes = boxes;
  }

  function onMinimapClick(canvas, e) {
    if (!canvas._boxes || mode !== 'main' || !running) return;
    const rCur = w.rooms[w.cur];
    if (rCur.boss && rCur.boss.active && !rCur.boss.defeated) {
      toast('Während des Bosskampfs ist keine Schnellreise möglich!', 1800);
      return;
    }
    const rect = canvas.getBoundingClientRect();
    const x = (e.clientX - rect.left) * (canvas.width / rect.width);
    const y = (e.clientY - rect.top) * (canvas.height / rect.height);
    const hitBox = canvas._boxes.find(b => x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h);
    if (!hitBox) return;

    const target = mainWorld.rooms[hitBox.id];
    if (!target) return;
    if (hitBox.id === 'r12') {
      if (!L.isBonusUnlocked(mainWorld)) {
        S.play('bonus_locked');
        toast('🔒 Sammle 18★ oder 3 Relikte (oder besiege den Boss), um die Kammer des Lichts zu öffnen!', 2500);
        return;
      }
      target.visited = true;
    }
    if (!target.visited) {
      toast('Diesen Raum hast du noch nicht entdeckt.', 1500);
      return;
    }
    if (hitBox.id === mainWorld.cur) return;

    S.ensure();
    snapshot();
    const res = L.fastTravel(mainWorld, hitBox.id);
    if (res.moved) {
      pv.x = w.px; pv.y = w.py;
      S.play('teleport');
      spawnParticles(w.px, w.py, '#67e8f9', 22, 100, 0.55, 3.4);
      flash = performance.now() + 180; flashCol = '#67e8f933';
      $('map-ov').classList.remove('on');
      banner('✨ ' + target.name);
      syncMusicZone();
      hud();
      scheduleSave();
    }
  }

  $('minimap-cv').addEventListener('click', e => onMinimapClick($('minimap-cv'), e));
  $('map-ov-cv').addEventListener('click', e => onMinimapClick($('map-ov-cv'), e));

  /* ---------- Spielstart, Modi & Migration ---------- */
  function newMainGame() {
    mode = 'main';
    mainWorld = L.createWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y);
    w = mainWorld;
    pv.x = w.px; pv.y = w.py;
    invuln = 0; hist = []; queued = null; particles = []; slideAnim = null;
    clearSave();
    syncMusicZone();
    hud();
    banner('1/12 · ' + w.rooms[w.cur].name);
  }

  function loadSavedMainGame() {
    const saved = loadJSON(SAVE_KEY, null);
    if (!saved || !saved.world) return false;
    const restored = L.deserializeWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y, saved.world);
    if (!restored) return false;
    // Auch ältere v2 hintLevel übernehmen
    if (saved.hintLevel && !Object.keys(restored.roomHints || {}).length) {
      restored.roomHints = { ...saved.hintLevel };
    }
    mode = 'main';
    mainWorld = restored;
    w = mainWorld;
    pv.x = w.px; pv.y = w.py;
    invuln = 0; hist = []; queued = null; particles = []; slideAnim = null;
    syncMusicZone();
    hud();
    return true;
  }

  function startDailyMode() {
    const today = D.getTodayKey();
    dailyDef = D.generateDailyRoom(L, today);
    dailyWorld = L.createWorld([dailyDef], 'daily', dailyDef.spawn.x, dailyDef.spawn.y);
    mode = 'daily';
    w = dailyWorld;
    pv.x = w.px; pv.y = w.py;
    invuln = 0; hist = []; queued = null; particles = []; slideAnim = null;
    closeAllOverlays();
    $('intro').classList.remove('on');
    $('daily-win').classList.remove('on');
    running = true;
    S.ensure();
    S.startMusic();
    syncMusicZone();
    hud();
    banner('📅 ' + dailyDef.name);
  }

  function returnToMainTemple() {
    if (!mainWorld) newMainGame();
    mode = 'main';
    w = mainWorld;
    pv.x = w.px; pv.y = w.py;
    hist = []; queued = null; particles = []; slideAnim = null;
    closeAllOverlays();
    $('daily-win').classList.remove('on');
    running = true;
    syncMusicZone();
    hud();
    banner(w.rooms[w.cur].name);
  }

  function refreshIntroBanners() {
    const saved = loadJSON(SAVE_KEY, null);
    const box = $('save-box'), rbtn = $('resume-btn');
    if (saved && saved.world && saved.world.rooms) {
      const def = WD.rooms.find(r => r.id === saved.world.cur);
      const cleared = MAIN_IDS.filter(id => saved.world.rooms[id] && saved.world.rooms[id].cleared).length;
      box.style.display = 'block';
      rbtn.style.display = 'inline-flex';
      box.textContent = 'Spielstand: ' + (def ? def.name : 'Tempel') +
        ' · ' + cleared + '/12 Räume · ⏱ ' + formatTime(saved.world.elapsedMs);
    } else {
      box.style.display = 'none';
      rbtn.style.display = 'none';
    }
    const today = D.getTodayKey();
    const doneToday = !!dailyState.completed[today];
    $('intro-daily-info').textContent = '📅 Tages-Rätsel (' + today + '): ' +
      (doneToday ? 'Heute gemeistert ✓ · ' : 'Neu verfügbar! · ') +
      '🔥 Serie: ' + (dailyState.streak || 0) + ' Tage';
  }

  newMainGame();
  applyPrefs();
  refreshIntroBanners();

  function recordRoomBest(roomId) {
    if (mode !== 'main') return;
    const rm = mainWorld.rooms[roomId];
    if (!rm || !rm.cleared) return;
    if (rm.steps > 0 && (!records.roomBest[roomId] || rm.steps < records.roomBest[roomId])) {
      records.roomBest[roomId] = rm.steps;
    }
    records.roomStars = records.roomStars || {};
    if ((rm.stars || 0) > (records.roomStars[roomId] || 0)) {
      records.roomStars[roomId] = rm.stars;
    }
    if (roomId === 'r12' && rm.cleared) records.bonusCleared = true;
    saveJSON(RECORDS_KEY, records);
  }

  function buildStatsTable(tableEl) {
    tableEl.innerHTML = '<thead><tr><th>Raum</th><th>Sterne</th><th class="num">Schritte</th><th class="num">Best</th></tr></thead><tbody></tbody>';
    const tb = tableEl.querySelector('tbody');
    WD.rooms.forEach((def, idx) => {
      const rm = mainWorld.rooms[def.id];
      const tr = document.createElement('tr');
      const st = rm.stars > 0 ? '<span class="star-str">' + '★'.repeat(rm.stars) + '☆'.repeat(3 - rm.stars) + '</span>' : (rm.visited ? 'Offen' : '—');
      const best = records.roomBest[def.id];
      const curSteps = rm.visited ? rm.steps + (def.par ? '/' + def.par : '') : '—';
      const label = def.bonus ? '✨ ' + def.name : (idx + 1) + '. ' + def.name;
      tr.innerHTML = '<td>' + label + '</td><td>' + st + '</td><td class="num">' + curSteps + '</td><td class="num">' + (best || '—') + '</td>';
      tb.append(tr);
    });
  }

  function showDailyVictory() {
    running = false;
    const today = dailyDef.dateKey;
    const prev = dailyState.completed[today];
    if (!prev) {
      // Streak prüfen (gestern abgeschlossen?)
      const yest = new Date(Date.now() - 86400000);
      const yKey = D.getTodayKey(yest);
      dailyState.streak = (dailyState.lastDate === yKey) ? (dailyState.streak || 0) + 1 : 1;
      dailyState.lastDate = today;
      dailyState.completed[today] = { steps: w.steps, timeMs: w.elapsedMs };
    } else {
      if (w.steps < prev.steps) prev.steps = w.steps;
      if (w.elapsedMs < prev.timeMs) prev.timeMs = w.elapsedMs;
    }
    saveJSON(DAILY_KEY, dailyState);

    $('daily-win-banner').textContent = '🔥 Tages-Serie: ' + dailyState.streak + ' Tag(e) · Datum: ' + today;
    $('daily-win-txt').textContent = 'Du hast die ' + dailyDef.name + ' in ' + formatTime(w.elapsedMs) +
      ' und ' + w.steps + ' Schritten gelöst (Par: ' + dailyDef.par + ', Optimal: ' + (dailyDef.optimalSteps || dailyDef.par) + ').';
    $('daily-win').classList.add('on');
    hud();
  }

  function showVictory() {
    if (mode === 'daily') { showDailyVictory(); return; }
    running = false;
    Object.keys(mainWorld.rooms).forEach(recordRoomBest);

    const prevTime = records.bestTimeMs;
    const prevSteps = records.bestSteps;
    const isNewTime = !prevTime || mainWorld.elapsedMs < prevTime;
    const isNewSteps = !prevSteps || mainWorld.steps < prevSteps;
    records.clears = (records.clears || 0) + 1;
    if (isNewTime) records.bestTimeMs = mainWorld.elapsedMs;
    if (isNewSteps) records.bestSteps = mainWorld.steps;
    saveJSON(RECORDS_KEY, records);
    scheduleSave();

    const recEl = $('win-record');
    if (isNewTime || isNewSteps) {
      recEl.style.display = 'block';
      recEl.textContent = '✨ Neuer persönlicher Rekord! (' +
        (isNewTime ? 'Bestzeit ' + formatTime(mainWorld.elapsedMs) : '') +
        (isNewTime && isNewSteps ? ' & ' : '') +
        (isNewSteps ? 'Wenigste Schritte: ' + mainWorld.steps : '') + ')';
    } else {
      recEl.style.display = 'none';
    }

    const stars = L.countTotalStars(mainWorld);
    $('win-txt').textContent =
      'Du hast den Kristallwächter besiegt und alle 12 Tempelräume in ' + formatTime(mainWorld.elapsedMs) +
      ' und ' + mainWorld.steps + ' Schritten gemeistert! Wertung: ★ ' + stars + '/36 · Relikte: 🏺 ' +
      Math.min(5, mainWorld.relics || 0) + '/5. Die geheime Kammer des Lichts steht dir nun offen!';
    buildStatsTable($('win-table'));
    $('win').classList.add('on');
  }

  /* ---------- Ereignis-Verarbeitung ---------- */
  function handle(res) {
    const ev = res.events || [];
    ev.forEach(e => S.play(e));

    if (ev.includes('push') && res.pushedPos) spawnParticles(res.pushedPos.x, res.pushedPos.y, '#b6bfd6', 7, 45, 0.35, 2.5);
    if (ev.includes('slide') && res.pushedPos) spawnParticles(res.pushedPos.x, res.pushedPos.y, '#9be8ff', 10, 65, 0.4, 2.8);
    if (ev.includes('ice')) spawnParticles(w.px, w.py, '#cceeff', 6, 40, 0.3, 2.2);
    if (ev.includes('crumble') && res.crumbled) spawnParticles(res.crumbled.x, res.crumbled.y, '#c7a46c', 12, 65, 0.45, 3);
    if (ev.includes('splash') && res.splashPos) {
      spawnParticles(res.splashPos.x, res.splashPos.y, '#7dd3fc', 18, 95, 0.55, 3.5);
      flash = performance.now() + 140; flashCol = '#7dd3fc26';
      triggerShake(2.5, 130);
    }
    if (ev.includes('mirror') && res.target) {
      spawnParticles(res.target.x, res.target.y, '#fde68a', 10, 70, 0.38, 2.6);
    }
    if (ev.includes('teleport')) {
      if (res.teleportFrom) spawnParticles(res.teleportFrom.x, res.teleportFrom.y, '#67e8f9', 14, 80, 0.45, 3);
      spawnParticles(w.px, w.py, '#a78bfa', 18, 95, 0.5, 3.2);
      flash = performance.now() + 130; flashCol = '#67e8f928';
      pv.x = w.px; pv.y = w.py;
    }
    if (ev.includes('key')) {
      toast('🗝️ Schlüssel gefunden!');
      spawnParticles(w.px, w.py, '#fbbf24', 18, 95, 0.55, 3.5);
    }
    if (ev.includes('relic')) {
      const msg = ev.includes('bonus_clear')
        ? '🏆 Goldenes Licht-Relikt geborgen! Du hast die Kammer des Lichts gemeistert!'
        : '🏺 Geheimes Tempel-Relikt entdeckt! (' + Math.min(5, w.relics) + '/5)';
      toast(msg, 3000);
      spawnParticles(w.px, w.py, '#fbbf24', 26, 115, 0.7, 3.8);
      flash = performance.now() + 200; flashCol = '#fbbf2433';
      recordRoomBest(w.cur);
    }
    if (ev.includes('bonus_locked')) {
      toast('🔒 Geheimes Portal: Sammle 18★ oder 3 Relikte (oder besiege den Boss), um einzutreten!', 2600);
    }
    if (ev.includes('sword')) {
      toast('⚔️ Tempelschwert erhalten! Mit Aktion (Leertaste/A) greifst du an.');
      spawnParticles(w.px, w.py, '#d6e4ff', 18, 95, 0.55, 3.5);
    }
    if (ev.includes('door')) {
      toast('🔓 Die Tempeltür öffnet sich!', 1800);
      if (res.doorPos) spawnParticles(res.doorPos.x, res.doorPos.y, '#fbbf24', 16, 85, 0.5, 3.2);
      triggerShake(3, 150);
    }
    if (ev.includes('locked')) toast('🔒 Verschlossen! Du brauchst einen Schlüssel.', 2200);
    if (ev.includes('gate')) {
      toast('✨ Ein schweres Tempelgitter öffnet sich!', 2300);
      flash = performance.now() + 180; flashCol = '#fbbf2424';
      triggerShake(4, 220);
      recordRoomBest(w.cur);
    }
    if (ev.includes('buzz')) {
      toast('❌ Falsche Reihenfolge! Die Schalter setzen sich zurück.', 2000);
      triggerShake(3.5, 180);
    }
    if (ev.includes('ding') && res.progress) {
      toast('✨ Element-Schalter leuchtet (' + res.progress + ' / ' + w.rooms[w.cur].order.length + ')', 1400);
      if (res.target) spawnParticles(res.target.x, res.target.y, COL[res.sw] || '#fff', 14, 80, 0.45, 3);
    }
    if (ev.includes('gem')) {
      const rem = w.rooms[w.cur].items.filter(i => i.t === 'j').length;
      toast(rem ? '🔶 Edelstein! Noch ' + rem + ' übrig.' : '🔶 Letzter Edelstein eingesammelt!', 1500);
      spawnParticles(w.px, w.py, '#ffb03b', 16, 90, 0.5, 3.2);
    }
    if (ev.includes('switch')) {
      const col = w.rooms[w.cur].toggle === 0 ? '#f87171' : '#60a5fa';
      toast(w.rooms[w.cur].toggle === 0 ? '🔵 Blaue Barrieren sind jetzt offen!' : '🔴 Rote Barrieren sind jetzt offen!', 1500);
      if (res.target) spawnParticles(res.target.x, res.target.y, col, 16, 90, 0.45, 3.2);
      flash = performance.now() + 120; flashCol = col + '22';
    }
    if (ev.includes('blocked_switch')) {
      toast(res.blockReason === 'block'
        ? '⚠️ Ein Steinblock steht auf einer Barriere — schiebe ihn zuerst weg!'
        : '⚠️ Tritt erst von der Barriere herunter, bevor du umschaltest!', 2200);
      triggerShake(2.5, 130);
    }
    if (ev.includes('read')) { toast(res.text, 0, true); dialog = true; }
    if (ev.includes('slash')) {
      slashUntil = performance.now() + 170;
      if (res.target) spawnParticles(res.target.x, res.target.y, '#e2e8f0', 6, 55, 0.25, 2.2);
    }
    if (ev.includes('kill') && res.killedPos) {
      spawnParticles(res.killedPos.x, res.killedPos.y, '#f87171', 18, 100, 0.5, 3.6);
      triggerShake(3, 140);
    }
    if (ev.includes('boss_shield_break') && res.bossPos) {
      toast('⚡ Schild des Kristallwächters gebrochen! Jetzt angreifen oder Strahl halten!', 2200);
      spawnParticles(res.bossPos.x, res.bossPos.y, '#67e8f9', 26, 120, 0.65, 3.8);
      flash = performance.now() + 160; flashCol = '#67e8f936';
      triggerShake(4, 200);
    }
    if (ev.includes('boss_immune')) {
      toast('🛡️ Der Schild ist aktiv! Lenke erst einen Spiegel-Lichtstrahl auf den Wächter.', 2200);
      triggerShake(2, 110);
    }
    if (ev.includes('boss_hit') && res.bossPos) {
      const b = w.rooms[w.cur].boss;
      spawnParticles(res.bossPos.x, res.bossPos.y, '#fbbf24', 28, 120, 0.65, 4);
      flash = performance.now() + 180; flashCol = '#fbbf2438';
      triggerShake(5, 240);
      if (b && !b.defeated) toast('💥 Treffer! Kristallwächter geht in Phase ' + b.phase + '/3!', 2000);
    }
    if (ev.includes('boss_defeat') && res.bossPos) {
      toast('🏆 Der Kristallwächter zerspringt! Das Heiligtum ist offen!', 2800);
      spawnParticles(res.bossPos.x, res.bossPos.y, '#67e8f9', 42, 150, 0.95, 4.4);
      spawnParticles(res.bossPos.x, res.bossPos.y, '#fbbf24', 30, 130, 0.85, 3.6);
      flash = performance.now() + 340; flashCol = '#ffffff55';
      triggerShake(6, 340);
      syncMusicZone();
    }
    if (ev.includes('crystal')) {
      spawnParticles(w.px, w.py, '#67e8f9', 42, 145, 1.0, 4.2);
      spawnParticles(w.px, w.py, '#fbbf24', 30, 120, 0.9, 3.6);
      flash = performance.now() + 450; flashCol = '#67e8f955';
      triggerShake(4.5, 280);
      setTimeout(showVictory, 950);
    }

    hud();
    if (ev.length || res.moved) scheduleSave();
  }

  function structuredCloneSafe() {
    try { return structuredClone(w); } catch (e) { return JSON.parse(JSON.stringify(w)); }
  }

  function snapshot() {
    const snap = structuredCloneSafe();
    if (snap) { hist.push(snap); if (hist.length > 400) hist.shift(); }
  }

  function undo() {
    if (!running || !hist.length) { toast('Nichts zum Zurücknehmen.', 1200); return; }
    const hearts = w.hearts, elapsed = w.elapsedMs, prevRoom = w.cur;
    w = hist.pop();
    if (mode === 'main') mainWorld = w; else dailyWorld = w;
    w.hearts = hearts;
    w.elapsedMs = elapsed;
    pv.x = w.px; pv.y = w.py;
    L.recomputeBeams(w.rooms[w.cur]);
    if (w.cur !== prevRoom) {
      banner(w.rooms[w.cur].name);
      syncMusicZone();
    }
    hideToast();
    hud();
    S.tone(320, 0.08, 'triangle', 0.045);
    scheduleSave();
  }

  function tryMove(dir) {
    const now = performance.now();
    if (!running || now < lockUntil) return false;
    if (dialog) hideToast();
    const before = structuredCloneSafe();
    // Bei Raumwechsel vorheriges Bild für Zelda-Slide sichern
    const prevCur = w.cur;
    const res = L.move(w, dir);
    if (res.moved || (res.events && res.events.includes('door'))) {
      if (before) { hist.push(before); if (hist.length > 400) hist.shift(); }
    }
    if (res.room) {
      if (res.fromRoom) recordRoomBest(res.fromRoom);
      if (!res.teleport && res.dir && prevCur !== w.cur) captureSlide(res.dir);
      pv.x = w.px; pv.y = w.py;
      const rNow = w.rooms[w.cur];
      const idx = MAIN_IDS.indexOf(w.cur) + 1;
      banner(rNow.bonus ? '✨ ' + rNow.name : (idx > 0 ? idx + '/12 · ' + rNow.name : rNow.name));
      syncMusicZone();
    }
    handle(res);
    const n = res.path.length;
    lockUntil = now + (res.room ? 210 : (n > 1 ? Math.min(260, n * 48) : 92));
    return true;
  }

  function doAction() {
    if (!running) return;
    if (dialog) { hideToast(); return; }
    const before = structuredCloneSafe();
    const res = L.action(w, true);
    const ev = res.events;
    if (before && (ev.includes('switch') || ev.includes('mirror') || ev.includes('ding') || ev.includes('buzz') || ev.includes('kill'))) {
      hist.push(before);
      if (hist.length > 400) hist.shift();
    }
    handle(res);
  }

  function doReset() {
    if (!running) return;
    snapshot();
    L.resetRoom(w);
    pv.x = w.px; pv.y = w.py;
    toast('↺ Raum wurde sicher zurückgesetzt.', 1600);
    S.tone(260, 0.12, 'triangle', 0.05, 0, 180);
    syncMusicZone();
    hud();
    scheduleSave();
  }

  function hit(customMsg) {
    const now = performance.now();
    w.hearts--;
    invuln = now + 1650;
    S.play('hit');
    triggerShake(5, 220);
    spawnParticles(w.px, w.py, '#f87171', 16, 95, 0.45, 3.4);
    const r = w.rooms[w.cur];
    if (w.hearts <= 0) {
      w.hearts = 3;
      if (r.boss && !r.boss.defeated) {
        L.resetRoom(w);
        toast('❤️ Neue Kraft! Der Kristallwächter startet von vorn.', 2400);
      } else {
        if (r.entry && L.walkable(r, r.entry.x, r.entry.y)) { w.px = r.entry.x; w.py = r.entry.y; }
        else if (r.def.spawn) { w.px = r.def.spawn.x; w.py = r.def.spawn.y; }
        toast('❤️ Neue Kraft! Zurück zum Raumeingang.', 2200);
      }
    } else {
      if (!r.boss || r.boss.defeated) {
        if (r.entry && L.walkable(r, r.entry.x, r.entry.y)) { w.px = r.entry.x; w.py = r.entry.y; }
        else if (r.def.spawn) { w.px = r.def.spawn.x; w.py = r.def.spawn.y; }
      }
      toast(customMsg || '💥 Ein Tempelwächter hat dich erwischt!', 1700);
    }
    pv.x = w.px; pv.y = w.py;
    hud();
    scheduleSave();
  }

  /* ---------- Overlays ---------- */
  const OVERLAYS = ['jour', 'map-ov', 'hint-ov', 'stats-ov'];
  function closeAllOverlays() { OVERLAYS.forEach(id => $(id).classList.remove('on')); }
  function anyOverlayOpen() {
    return $('intro').classList.contains('on') || $('win').classList.contains('on') ||
      $('daily-win').classList.contains('on') || OVERLAYS.some(id => $(id).classList.contains('on'));
  }

  function openJournal() {
    const l = $('jlist');
    l.innerHTML = '';
    if (!w.journal.length) {
      const p = document.createElement('p');
      p.textContent = 'Noch keine Steintafeln entdeckt. Tritt an eine Tafel heran und drücke Aktion (A / Leertaste).';
      l.append(p);
    } else {
      w.journal.forEach(t => {
        const d = document.createElement('div');
        d.className = 'clue';
        d.textContent = t;
        l.append(d);
      });
    }
    closeAllOverlays();
    $('jour').classList.add('on');
  }

  function openMapModal() {
    if (mode === 'daily') {
      toast('Im Tages-Rätsel gibt es nur diese eine Spezialkammer.', 1800);
      return;
    }
    closeAllOverlays();
    const cleared = MAIN_IDS.filter(id => mainWorld.rooms[id].cleared).length;
    const stars = L.countTotalStars(mainWorld);
    $('map-ov-sub').textContent = 'Aktuell: ' + mainWorld.rooms[mainWorld.cur].name +
      ' · ' + cleared + '/12 gelöst · ★ ' + stars + '/36 · 🏺 ' + Math.min(5, mainWorld.relics || 0) + '/5';
    $('map-ov').classList.add('on');
    drawMinimap($('map-ov-cv'));
  }

  function openHintModal() {
    closeAllOverlays();
    renderHintOverlay();
    $('hint-ov').classList.add('on');
  }

  function openStatsModal() {
    closeAllOverlays();
    const bestEl = $('stats-best');
    if (records.clears > 0) {
      bestEl.textContent = '🏆 Siege: ' + records.clears +
        ' · Bestzeit: ' + formatTime(records.bestTimeMs) +
        ' · Wenigste Schritte: ' + records.bestSteps;
    } else {
      bestEl.textContent = '★ ' + L.countTotalStars(mainWorld) + '/36 Sterne · 🏺 ' + Math.min(5, mainWorld.relics || 0) + '/5 Relikte';
    }
    const today = D.getTodayKey();
    $('stats-daily-chip').textContent = '📅 Tages-Rätsel (' + today + '): ' +
      (dailyState.completed[today] ? 'Heute gelöst ✓' : 'Noch offen') + ' · 🔥 Serie: ' + (dailyState.streak || 0);
    $('stats-daily-btn').textContent = mode === 'daily' ? '🏛️ Zum Tempel' : '📅 Tages-Rätsel';
    buildStatsTable($('stats-table'));
    $('stats-ov').classList.add('on');
  }

  function toggleSfxMute() {
    prefs.muted = !prefs.muted;
    saveJSON(PREFS_KEY, prefs);
    applyPrefs();
    if (!prefs.muted) S.tone(520, 0.08, 'sine', 0.04);
  }

  function toggleMusicMute() {
    prefs.musicMuted = !prefs.musicMuted;
    saveJSON(PREFS_KEY, prefs);
    applyPrefs();
    if (!prefs.musicMuted && running) S.startMusic();
  }

  /* ---------- Eingaben ---------- */
  const keyDir = {
    arrowup: 'up', arrowdown: 'down', arrowleft: 'left', arrowright: 'right',
    w: 'up', s: 'down', a: 'left', d: 'right'
  };
  const stack = [];
  addEventListener('keydown', e => {
    const k = e.key.toLowerCase();
    if (k === 'escape') {
      if (dialog) hideToast();
      else closeAllOverlays();
      return;
    }
    if (anyOverlayOpen()) return;
    const d = keyDir[k];
    if (d) {
      e.preventDefault(); S.ensure();
      if (!stack.includes(d)) { stack.push(d); queued = d; }
      src.key = stack[stack.length - 1];
    } else if (k === ' ' || k === 'enter' || k === 'e') {
      e.preventDefault(); S.ensure(); doAction();
    } else if (k === 'r') {
      e.preventDefault(); S.ensure(); doReset();
    } else if (k === 'z' || k === 'backspace') {
      e.preventDefault(); S.ensure(); undo();
    } else if (k === 'h') {
      e.preventDefault(); S.ensure(); revealNextHint();
    } else if (k === 'm') {
      e.preventDefault(); toggleSfxMute();
    } else if (k === 'k') {
      e.preventDefault(); toggleMusicMute();
    } else if (k === 'n' || k === 'j') {
      e.preventDefault(); openJournal();
    }
  });
  addEventListener('keyup', e => {
    const d = keyDir[e.key.toLowerCase()];
    if (d) {
      const i = stack.indexOf(d);
      if (i > -1) stack.splice(i, 1);
      src.key = stack[stack.length - 1] || null;
    }
  });
  addEventListener('blur', () => { stack.length = 0; src.key = null; src.pad = null; src.swipe = null; showDir(null); });

  const pad = $('pad');
  const arrows = {};
  pad.querySelectorAll('i').forEach(i => arrows[i.dataset.d] = i);
  function showDir(d) { Object.keys(arrows).forEach(k => arrows[k].classList.toggle('on', k === d)); }
  function padDirOf(e) {
    const r = pad.getBoundingClientRect();
    const dx = e.clientX - (r.left + r.width / 2), dy = e.clientY - (r.top + r.height / 2);
    if (Math.hypot(dx, dy) < 14) return null;
    return Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
  }
  function padSet(d) { if (d && d !== src.pad) queued = d; src.pad = d; showDir(d); }
  pad.addEventListener('pointerdown', e => { e.preventDefault(); S.ensure(); pad.setPointerCapture(e.pointerId); padSet(padDirOf(e)); });
  pad.addEventListener('pointermove', e => { if (pad.hasPointerCapture(e.pointerId)) padSet(padDirOf(e)); });
  const padEnd = () => padSet(null);
  pad.addEventListener('pointerup', padEnd);
  pad.addEventListener('pointercancel', padEnd);

  let sw = null;
  cv.addEventListener('pointerdown', e => { e.preventDefault(); S.ensure(); cv.setPointerCapture(e.pointerId); sw = { x: e.clientX, y: e.clientY, t: performance.now(), moved: false }; });
  cv.addEventListener('pointermove', e => {
    if (!sw) return;
    const dx = e.clientX - sw.x, dy = e.clientY - sw.y;
    const len = Math.hypot(dx, dy);
    if (len > 20) {
      sw.moved = true;
      const d = Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
      if (d !== src.swipe) queued = d;
      src.swipe = d;
      if (len > 54) { sw.x = e.clientX - dx / len * 34; sw.y = e.clientY - dy / len * 34; }
    }
  });
  cv.addEventListener('pointerup', e => {
    if (sw && !sw.moved && performance.now() - sw.t < 320) {
      if (dialog) hideToast();
      else {
        const rect = cv.getBoundingClientRect();
        const tx = Math.floor((e.clientX - rect.left) / rect.width * W);
        const ty = Math.floor((e.clientY - rect.top) / rect.height * H);
        const ddx = tx - w.px, ddy = ty - w.py;
        if (Math.abs(ddx) + Math.abs(ddy) === 1) {
          const dir = ddx === 1 ? 'right' : ddx === -1 ? 'left' : ddy === 1 ? 'down' : 'up';
          const r = w.rooms[w.cur];
          const ch = r.tiles[ty][tx];
          if (ch === 'm' || ch === 't' || ch === '/' || ch === '\\' || '1234'.includes(ch) || (w.sword && L.enemyAt(r, tx, ty)) || L.bossOccupies(r, tx, ty)) {
            w.face = dir; doAction();
          } else queued = dir;
        } else doAction();
      }
    }
    sw = null; src.swipe = null;
  });
  cv.addEventListener('pointercancel', () => { sw = null; src.swipe = null; });

  $('toast').addEventListener('click', () => { if (dialog) hideToast(); });

  $('abtn').addEventListener('pointerdown', e => { e.preventDefault(); S.ensure(); doAction(); });
  $('ubtn').addEventListener('click', () => { S.ensure(); undo(); });
  $('rbtn').addEventListener('click', () => { S.ensure(); doReset(); });
  $('jbtn').addEventListener('click', openJournal);
  $('m-map-btn').addEventListener('click', openMapModal);
  $('m-hint-btn').addEventListener('click', openHintModal);
  $('m-stats-btn').addEventListener('click', openStatsModal);
  $('m-mute-btn').addEventListener('click', toggleSfxMute);
  $('m-music-btn').addEventListener('click', toggleMusicMute);
  $('m-exit-daily').addEventListener('click', returnToMainTemple);

  $('d-undo-btn').addEventListener('click', () => { S.ensure(); undo(); });
  $('d-reset-btn').addEventListener('click', () => { S.ensure(); doReset(); });
  $('d-jour-btn').addEventListener('click', openJournal);
  $('d-stats-btn').addEventListener('click', openStatsModal);
  $('d-hint-btn').addEventListener('click', () => { S.ensure(); revealNextHint(); });
  $('d-mute-btn').addEventListener('click', toggleSfxMute);
  $('d-music-btn').addEventListener('click', toggleMusicMute);
  $('d-touch-btn').addEventListener('click', () => {
    prefs.touchDesktop = !prefs.touchDesktop;
    saveJSON(PREFS_KEY, prefs);
    applyPrefs();
  });
  $('d-daily-btn').addEventListener('click', () => {
    if (mode === 'daily') returnToMainTemple();
    else startDailyMode();
  });
  $('stats-daily-btn').addEventListener('click', () => {
    if (mode === 'daily') returnToMainTemple();
    else startDailyMode();
  });
  $('intro-daily-btn').addEventListener('click', startDailyMode);
  $('daily-back-btn').addEventListener('click', returnToMainTemple);
  $('daily-replay-btn').addEventListener('click', startDailyMode);

  function confirmRestart() {
    closeAllOverlays();
    newMainGame();
    running = true;
    S.startMusic();
    hideToast();
    toast('Neues Abenteuer gestartet!', 1500);
  }
  $('d-restart-btn').addEventListener('click', confirmRestart);
  $('stats-new-btn').addEventListener('click', confirmRestart);

  $('jclose').addEventListener('click', () => $('jour').classList.remove('on'));
  $('map-close').addEventListener('click', () => $('map-ov').classList.remove('on'));
  $('hint-close').addEventListener('click', () => $('hint-ov').classList.remove('on'));
  $('hint-more-btn').addEventListener('click', () => { S.ensure(); revealNextHint(); renderHintOverlay(); });
  $('stats-close').addEventListener('click', () => $('stats-ov').classList.remove('on'));

  OVERLAYS.forEach(id => {
    $(id).addEventListener('click', e => { if (e.target === $(id)) $(id).classList.remove('on'); });
  });

  $('resume-btn').addEventListener('click', () => {
    S.ensure();
    if (loadSavedMainGame()) {
      $('intro').classList.remove('on');
      running = true;
      S.startMusic();
      banner(w.rooms[w.cur].name);
      S.tone(523, 0.1, 'triangle', 0.05);
      S.tone(659, 0.14, 'triangle', 0.05, 0.08);
    }
  });

  $('go').addEventListener('click', () => {
    S.ensure();
    newMainGame();
    $('intro').classList.remove('on');
    running = true;
    S.startMusic();
    S.tone(440, 0.1, 'triangle', 0.05);
    S.tone(660, 0.14, 'triangle', 0.05, 0.08);
  });

  $('again').addEventListener('click', () => {
    S.ensure();
    $('win').classList.remove('on');
    newMainGame();
    running = true;
    S.startMusic();
    hideToast();
  });

  $('win-bonus-btn').addEventListener('click', () => {
    S.ensure();
    $('win').classList.remove('on');
    mode = 'main';
    w = mainWorld;
    w.rooms.r12.visited = true;
    L.fastTravel(mainWorld, 'r12');
    pv.x = w.px; pv.y = w.py;
    running = true;
    S.startMusic();
    syncMusicZone();
    hud();
    banner('✨ Kammer des Lichts');
  });

  /* ---------- Dynamische HDPI-Canvas-Skalierung ---------- */
  function resize() {
    const st = $('stage').getBoundingClientRect();
    const padPx = window.innerWidth >= 860 ? 24 : 4;
    const availW = Math.max(120, st.width - padPx);
    const availH = Math.max(160, st.height - padPx);
    const scale = Math.min(availW / BASE_W, availH / BASE_H);
    const cssW = Math.floor(BASE_W * scale);
    const cssH = Math.floor(BASE_H * scale);
    cv.style.width = cssW + 'px';
    cv.style.height = cssH + 'px';
    dpr = Math.min(2.5, window.devicePixelRatio || 1);
    const targetW = Math.max(BASE_W, Math.round(cssW * dpr));
    const targetH = Math.max(BASE_H, Math.round(cssH * dpr));
    if (cv.width !== targetW || cv.height !== targetH) {
      cv.width = targetW;
      cv.height = targetH;
    }
  }
  if (typeof ResizeObserver !== 'undefined') new ResizeObserver(resize).observe($('stage'));
  addEventListener('resize', resize);
  resize();

  /* ---------- Grafik-Renderer ---------- */
  function hash2(x, y) { return ((x * 374761393 + y * 668265263) ^ 0x5bf03635) >>> 0; }

  function rr(x, y, w_, h_, r, fill, stroke, lw = 1) {
    ctx.beginPath();
    ctx.roundRect ? ctx.roundRect(x, y, w_, h_, r) : ctx.rect(x, y, w_, h_);
    if (fill) { ctx.fillStyle = fill; ctx.fill(); }
    if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = lw; ctx.stroke(); }
  }

  function drawWall(px, py, th, x, y) {
    ctx.fillStyle = th.wall;
    ctx.fillRect(px, py, TS, TS);
    ctx.strokeStyle = th.mortar;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(px, py + 10.5); ctx.lineTo(px + TS, py + 10.5);
    ctx.moveTo(px, py + 21.5); ctx.lineTo(px + TS, py + 21.5);
    ctx.moveTo(px + 16.5, py); ctx.lineTo(px + 16.5, py + 10);
    ctx.moveTo(px + 8.5, py + 11); ctx.lineTo(px + 8.5, py + 21);
    ctx.moveTo(px + 24.5, py + 11); ctx.lineTo(px + 24.5, py + 21);
    ctx.moveTo(px + 16.5, py + 22); ctx.lineTo(px + 16.5, py + TS);
    ctx.stroke();
    ctx.fillStyle = th.cap + '44';
    ctx.fillRect(px, py, TS, 2.5);
    ctx.fillStyle = '#00000044';
    ctx.fillRect(px, py + TS - 2.5, TS, 2.5);
    if ((hash2(x, y) % 7) === 0) {
      ctx.fillStyle = th.cap + '28';
      ctx.fillRect(px + 4, py + 13, 6, 4);
    }
  }

  function drawTorch(px, py, th, x, y, time) {
    drawWall(px, py, th, x, y);
    const fl = Math.sin(time / 75 + x * 3 + y * 5) * 1.4;
    // Wandhalterung
    ctx.fillStyle = '#4b3b2c';
    ctx.fillRect(px + 14, py + 16, 4, 10);
    ctx.fillStyle = '#80694f';
    ctx.fillRect(px + 12, py + 14, 8, 3);
    // Äußere Flamme
    ctx.save();
    ctx.shadowColor = '#fb923c';
    ctx.shadowBlur = 12;
    ctx.fillStyle = '#f97316';
    ctx.beginPath();
    ctx.moveTo(px + 16, py + 5 + fl * 0.6);
    ctx.quadraticCurveTo(px + 22, py + 11, px + 16, py + 15);
    ctx.quadraticCurveTo(px + 10, py + 11, px + 16, py + 5 + fl * 0.6);
    ctx.fill();
    // Heller Flammenkern
    ctx.fillStyle = '#fef08a';
    ctx.beginPath();
    ctx.arc(px + 16 + fl * 0.3, py + 11.5, 2.6, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  function drawCrystalShape(cx, cy, col, glow, scale = 1) {
    ctx.save();
    if (glow) { ctx.shadowColor = col; ctx.shadowBlur = 14; }
    ctx.fillStyle = col;
    ctx.beginPath();
    ctx.moveTo(cx, cy - 10 * scale);
    ctx.lineTo(cx + 8 * scale, cy);
    ctx.lineTo(cx, cy + 10 * scale);
    ctx.lineTo(cx - 8 * scale, cy);
    ctx.closePath();
    ctx.fill();
    ctx.fillStyle = '#ffffff88';
    ctx.beginPath();
    ctx.moveTo(cx, cy - 8 * scale);
    ctx.lineTo(cx + 4 * scale, cy);
    ctx.lineTo(cx, cy);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
    ctx.strokeStyle = '#000a';
    ctx.lineWidth = 1.4;
    ctx.beginPath();
    ctx.moveTo(cx, cy - 10 * scale);
    ctx.lineTo(cx + 8 * scale, cy);
    ctx.lineTo(cx, cy + 10 * scale);
    ctx.lineTo(cx - 8 * scale, cy);
    ctx.closePath();
    ctx.stroke();
  }

  function drawElementGlyph(cx, cy, n) {
    ctx.save();
    ctx.strokeStyle = '#071022'; ctx.fillStyle = '#071022';
    ctx.lineWidth = 1.8; ctx.lineCap = 'round';
    if (n === 1) {
      ctx.beginPath();
      ctx.moveTo(cx - 5, cy - 1); ctx.quadraticCurveTo(cx - 2.5, cy - 4, cx, cy - 1); ctx.quadraticCurveTo(cx + 2.5, cy + 2, cx + 5, cy - 1);
      ctx.moveTo(cx - 4, cy + 3); ctx.quadraticCurveTo(cx - 1.5, cy, cx + 1, cy + 3); ctx.quadraticCurveTo(cx + 3, cy + 5, cx + 5, cy + 3);
      ctx.stroke();
    } else if (n === 2) {
      ctx.beginPath();
      ctx.moveTo(cx, cy - 5.5); ctx.quadraticCurveTo(cx + 5, cy, cx + 3.2, cy + 4.2);
      ctx.quadraticCurveTo(cx, cy + 6, cx - 3.2, cy + 4.2); ctx.quadraticCurveTo(cx - 5, cy, cx, cy - 5.5);
      ctx.fill();
    } else if (n === 3) {
      ctx.beginPath();
      ctx.moveTo(cx - 4.5, cy + 4.5); ctx.quadraticCurveTo(cx - 4, cy - 4, cx + 4.5, cy - 4.5);
      ctx.quadraticCurveTo(cx + 4, cy + 4, cx - 4.5, cy + 4.5); ctx.fill();
      ctx.strokeStyle = '#b9fbc0'; ctx.lineWidth = 1.2;
      ctx.beginPath(); ctx.moveTo(cx - 3.5, cy + 3.5); ctx.lineTo(cx + 2.5, cy - 2.5); ctx.stroke();
    } else if (n === 4) {
      ctx.beginPath(); ctx.arc(cx, cy, 3, 0, Math.PI * 2); ctx.fill();
      for (let i = 0; i < 8; i++) {
        const a = i * Math.PI / 4;
        ctx.beginPath(); ctx.moveTo(cx + Math.cos(a) * 4.2, cy + Math.sin(a) * 4.2);
        ctx.lineTo(cx + Math.cos(a) * 6.2, cy + Math.sin(a) * 6.2); ctx.stroke();
      }
    }
    ctx.restore();
  }

  function drawTile(r, x, y, t, time, th) {
    const px = x * TS, py = y * TS;
    ctx.fillStyle = ((x + y) & 1) ? th.flA : th.flB;
    ctx.fillRect(px, py, TS, TS);
    ctx.strokeStyle = '#ffffff0a'; ctx.lineWidth = 1;
    ctx.strokeRect(px + 0.5, py + 0.5, TS - 1, TS - 1);
    const h = hash2(x, y);
    if ((h % 11) === 0 && t === '.') {
      ctx.fillStyle = '#0000001c';
      ctx.fillRect(px + 6 + (h % 12), py + 8 + ((h >> 4) % 12), 4, 2);
    }

    switch (t) {
      case '#': drawWall(px, py, th, x, y); break;
      case 'F': drawTorch(px, py, th, x, y, time); break;
      case 'I': {
        const grd = ctx.createLinearGradient(px, py, px + TS, py + TS);
        grd.addColorStop(0, '#a8e3fa'); grd.addColorStop(1, '#7fc4e8');
        ctx.fillStyle = grd; ctx.fillRect(px, py, TS, TS);
        ctx.strokeStyle = '#eaf9ff'; ctx.lineWidth = 1.8;
        ctx.beginPath();
        ctx.moveTo(px + 5, py + 13); ctx.lineTo(px + 13, py + 5);
        ctx.moveTo(px + 17, py + 27); ctx.lineTo(px + 27, py + 17);
        ctx.stroke();
        ctx.strokeStyle = '#5ea5cc'; ctx.lineWidth = 1;
        ctx.strokeRect(px + 0.5, py + 0.5, TS - 1, TS - 1);
        break;
      }
      case '~': {
        ctx.fillStyle = '#144c94'; ctx.fillRect(px, py, TS, TS);
        ctx.fillStyle = '#0d366e'; ctx.fillRect(px, py, TS, 4);
        ctx.strokeStyle = '#7dd3fc'; ctx.lineWidth = 1.8;
        for (let i = 0; i < 2; i++) {
          ctx.beginPath();
          for (let k = 0; k <= 16; k++) {
            const xx = px + k * 2;
            const yy = py + 11 + i * 11 + Math.sin(time / 320 + k * 0.55 + x * 1.3 + i * 2) * 1.9;
            k ? ctx.lineTo(xx, yy) : ctx.moveTo(xx, yy);
          }
          ctx.stroke();
        }
        break;
      }
      case '=': {
        ctx.fillStyle = '#1859a8'; ctx.fillRect(px, py, TS, TS);
        rr(px + 2.5, py + 2.5, TS - 5, TS - 5, 4, '#7d859c', '#93c5fd', 1.4);
        ctx.fillStyle = '#9aa3ba'; ctx.fillRect(px + 5, py + 5, TS - 10, 3);
        ctx.strokeStyle = '#586075'; ctx.lineWidth = 1;
        ctx.strokeRect(px + 8.5, py + 8.5, TS - 17, TS - 17);
        break;
      }
      case 'x': {
        rr(px + 1, py + 1, TS - 2, TS - 2, 3, '#a8875b', '#d9be8f', 1);
        ctx.strokeStyle = '#5e4526'; ctx.lineWidth = 1.5;
        ctx.beginPath();
        ctx.moveTo(px + 5, py + 9); ctx.lineTo(px + 14, py + 15); ctx.lineTo(px + 10, py + 24);
        ctx.moveTo(px + 14, py + 15); ctx.lineTo(px + 24, py + 11);
        ctx.moveTo(px + 19, py + 20); ctx.lineTo(px + 27, py + 26);
        ctx.stroke();
        break;
      }
      case 'o': {
        ctx.fillStyle = '#050712'; ctx.fillRect(px, py, TS, TS);
        ctx.fillStyle = '#120d21'; ctx.fillRect(px + 3, py + 4, TS - 6, TS - 6);
        ctx.strokeStyle = '#25213d'; ctx.strokeRect(px + 0.5, py + 0.5, TS - 1, TS - 1);
        break;
      }
      case 'r': case 'b': {
        const solid = (t === 'r') ? r.toggle === 0 : r.toggle === 1;
        const col = t === 'r' ? '#e54d4d' : '#4a93e8';
        const hi = t === 'r' ? '#ff9c9c' : '#9ccaff';
        if (solid) {
          rr(px + 1.5, py + 1.5, TS - 3, TS - 3, 5, col, '#0a0c1a', 1.4);
          ctx.fillStyle = hi + '77'; ctx.fillRect(px + 4, py + 4, TS - 8, 4);
          ctx.fillStyle = '#00000038'; ctx.fillRect(px + 4, py + TS - 8, TS - 8, 4);
          ctx.strokeStyle = '#ffffff44'; ctx.lineWidth = 1.2;
          ctx.strokeRect(px + 8, py + 8, TS - 16, TS - 16);
        } else {
          ctx.fillStyle = col + '18'; ctx.fillRect(px + 3, py + 3, TS - 6, TS - 6);
          ctx.strokeStyle = col + 'aa'; ctx.lineWidth = 1.6;
          ctx.setLineDash([4, 3]); ctx.strokeRect(px + 4, py + 4, TS - 8, TS - 8); ctx.setLineDash([]);
        }
        break;
      }
      case 't': {
        drawWall(px, py, th, x, y);
        const activeCol = r.toggle === 0 ? '#f05252' : '#4a93e8';
        drawCrystalShape(px + 16, py + 16, activeCol, true, 1 + Math.sin(time / 240) * 0.06);
        break;
      }
      case '^': case 'v': case '<': case '>': {
        drawWall(px, py, th, x, y);
        const d = L.DIRS[L.EMIT_DIR[t]];
        ctx.save();
        ctx.shadowColor = '#fbbf24'; ctx.shadowBlur = 12;
        ctx.fillStyle = '#fbbf24';
        ctx.beginPath(); ctx.arc(px + 16, py + 16, 7.5, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#fffbeb';
        ctx.beginPath(); ctx.arc(px + 16 + d[0] * 6, py + 16 + d[1] * 6, 4.2, 0, Math.PI * 2); ctx.fill();
        ctx.restore();
        break;
      }
      case '/': case '\\': {
        // Drehbare Kristallspiegel auf Sockel
        rr(px + 5, py + 5, TS - 10, TS - 10, 6, '#1f284a', '#5365a8', 1.4);
        ctx.save();
        ctx.shadowColor = '#67e8f9'; ctx.shadowBlur = 10;
        ctx.strokeStyle = '#e0f2fe'; ctx.lineWidth = 4.6; ctx.lineCap = 'round';
        ctx.beginPath();
        if (t === '/') { ctx.moveTo(px + 7, py + TS - 7); ctx.lineTo(px + TS - 7, py + 7); }
        else { ctx.moveTo(px + 7, py + 7); ctx.lineTo(px + TS - 7, py + TS - 7); }
        ctx.stroke();
        ctx.strokeStyle = '#38bdf8'; ctx.lineWidth = 1.8;
        ctx.stroke();
        ctx.restore();
        ctx.lineCap = 'butt';
        break;
      }
      case '*': {
        const lit = r.litReceivers && r.litReceivers.includes(x + ',' + y);
        rr(px + 4, py + 4, TS - 8, TS - 8, 7, lit ? '#3d3316' : '#1b213d', lit ? '#fbbf24' : '#4f5d96', 1.5);
        drawCrystalShape(px + 16, py + 16, lit ? '#fde047' : '#64748b', lit, lit ? 1.08 : 0.88);
        break;
      }
      case 'p': case 'q': {
        const col = t === 'p' ? '#38bdf8' : '#c084fc';
        const ang = (time / 700) * (t === 'p' ? 1 : -1);
        ctx.save();
        ctx.translate(px + 16, py + 16);
        ctx.fillStyle = col + '26';
        ctx.beginPath(); ctx.arc(0, 0, 12, 0, Math.PI * 2); ctx.fill();
        ctx.strokeStyle = col; ctx.lineWidth = 1.8;
        ctx.beginPath(); ctx.arc(0, 0, 11, 0, Math.PI * 2); ctx.stroke();
        ctx.rotate(ang);
        ctx.strokeStyle = '#ffffffaa'; ctx.lineWidth = 1.4;
        ctx.strokeRect(-6, -6, 12, 12);
        ctx.restore();
        break;
      }
      case 'S': {
        const open = L.isBonusUnlocked(w);
        ctx.save();
        ctx.translate(px + 16, py + 16);
        if (open) {
          ctx.shadowColor = '#fbbf24'; ctx.shadowBlur = 14;
          ctx.fillStyle = 'rgba(251,191,36,0.28)';
          ctx.beginPath(); ctx.arc(0, 0, 13, 0, Math.PI * 2); ctx.fill();
          ctx.rotate(time / 500);
          ctx.strokeStyle = '#fde047'; ctx.lineWidth = 2;
          ctx.strokeRect(-8, -8, 16, 16);
          ctx.rotate(Math.PI / 4);
          ctx.strokeStyle = '#67e8f9'; ctx.lineWidth = 1.6;
          ctx.strokeRect(-7, -7, 14, 14);
        } else {
          ctx.fillStyle = '#181e38';
          ctx.beginPath(); ctx.arc(0, 0, 11, 0, Math.PI * 2); ctx.fill();
          ctx.strokeStyle = '#475580'; ctx.lineWidth = 1.5;
          ctx.stroke();
          ctx.fillStyle = '#64748b'; ctx.fillRect(-3, -1, 6, 5);
        }
        ctx.restore();
        break;
      }
      case 'P': {
        const on = !!L.blockAt(r, x, y);
        rr(px + 4, py + 4, TS - 8, TS - 8, 5, on ? '#f5cb4c' : '#4a4124', on ? '#fff2b2' : '#85733a', 1.4);
        ctx.strokeStyle = on ? '#8a6209' : '#2e2714'; ctx.lineWidth = 1.2;
        ctx.strokeRect(px + 9, py + 9, TS - 18, TS - 18);
        break;
      }
      case 'G': {
        if (r.open) {
          ctx.fillStyle = '#9aa2bd';
          ctx.fillRect(px + 3, py, 4, 5); ctx.fillRect(px + 14, py, 4, 5); ctx.fillRect(px + 25, py, 4, 5);
        } else {
          ctx.fillStyle = '#00000066'; ctx.fillRect(px, py, TS, TS);
          ctx.fillStyle = '#9aa2bd'; for (let i = 0; i < 4; i++) ctx.fillRect(px + 4 + i * 8, py + 1, 4, TS - 2);
          ctx.fillStyle = '#cfd5ea'; ctx.fillRect(px, py + 5, TS, 4); ctx.fillRect(px, py + 22, TS, 4);
        }
        break;
      }
      case 'D': {
        rr(px + 2, py + 1, TS - 4, TS - 2, 4, '#7d4d23', '#38210d', 1.5);
        ctx.strokeStyle = '#573415'; ctx.lineWidth = 1.2;
        ctx.beginPath();
        ctx.moveTo(px + 11, py + 2); ctx.lineTo(px + 11, py + 30);
        ctx.moveTo(px + 21, py + 2); ctx.lineTo(px + 21, py + 30);
        ctx.stroke();
        ctx.fillStyle = '#f6c453'; ctx.beginPath(); ctx.arc(px + 16, py + 15, 5.2, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#38210d'; ctx.fillRect(px + 15, py + 15, 2, 6);
        break;
      }
      case 'm': {
        drawWall(px, py, th, x, y);
        const unread = r.text && !w.journal.includes(r.text);
        rr(px + 5, py + 4, TS - 10, TS - 7, 5, '#98a0bd', unread ? '#fbbf24' : '#252b42', unread ? 1.8 : 1.2);
        ctx.fillStyle = '#3f4766';
        ctx.fillRect(px + 9, py + 10, 14, 2); ctx.fillRect(px + 9, py + 15, 14, 2); ctx.fillRect(px + 9, py + 20, 9, 2);
        break;
      }
      case '1': case '2': case '3': case '4': {
        drawWall(px, py, th, x, y);
        const n = +t;
        const lit = r.open || (r.order && r.order.slice(0, r.seq).includes(n));
        ctx.save();
        if (lit) { ctx.shadowColor = COL[n]; ctx.shadowBlur = 16; }
        ctx.fillStyle = lit ? COL[n] : COL[n] + '99';
        ctx.beginPath(); ctx.arc(px + 16, py + 16, 10, 0, Math.PI * 2); ctx.fill();
        ctx.restore();
        ctx.strokeStyle = lit ? '#ffffffcc' : '#000a'; ctx.lineWidth = 1.8;
        ctx.beginPath(); ctx.arc(px + 16, py + 16, 10, 0, Math.PI * 2); ctx.stroke();
        drawElementGlyph(px + 16, py + 16, n);
        break;
      }
    }
  }

  function drawBeams(r, time) {
    if (!r.beams || !r.beams.length) return;
    ctx.save();
    ctx.lineCap = 'round';
    const pulse = 0.78 + 0.22 * Math.sin(time / 120);
    // Äußerer Lichtschein
    ctx.strokeStyle = `rgba(253,224,71,${0.32 * pulse})`;
    ctx.lineWidth = 9;
    ctx.beginPath();
    r.beams.forEach(s => {
      ctx.moveTo(s.x1 * TS + 16, s.y1 * TS + 16);
      ctx.lineTo(s.x2 * TS + 16, s.y2 * TS + 16);
    });
    ctx.stroke();

    // Heller Lichtkern
    ctx.strokeStyle = `rgba(254,249,195,${0.92 * pulse})`;
    ctx.lineWidth = 3;
    ctx.stroke();
    ctx.restore();
  }

  function drawBoss(boss, time) {
    if (!boss || !boss.active || boss.defeated) return;
    // Warn- & Einschlagszonen am Boden
    if (boss.attackZones && boss.attackZones.length) {
      boss.attackZones.forEach(z => {
        const px = z.x * TS, py = z.y * TS;
        if (boss.attackPhase === 'warn') {
          const p = 0.35 + 0.35 * Math.sin(time / 70);
          ctx.fillStyle = `rgba(251,146,60,${p * 0.55})`;
          ctx.fillRect(px + 2, py + 2, TS - 4, TS - 4);
          ctx.strokeStyle = `rgba(251,191,36,${0.6 + p * 0.4})`;
          ctx.lineWidth = 2;
          ctx.strokeRect(px + 3, py + 3, TS - 6, TS - 6);
        } else if (boss.attackPhase === 'strike') {
          ctx.save();
          ctx.shadowColor = '#ef4444'; ctx.shadowBlur = 14;
          ctx.fillStyle = 'rgba(239,68,68,0.82)';
          ctx.fillRect(px + 2, py + 2, TS - 4, TS - 4);
          drawCrystalShape(px + 16, py + 16, '#fecaca', false, 0.75);
          ctx.restore();
        }
      });
    }

    // Kristallwächter-Körper
    const cx = boss.x * TS + 16;
    const cy = boss.y * TS + 16 + Math.sin(time / 200) * 2.6;
    ctx.fillStyle = '#00000066';
    ctx.beginPath(); ctx.ellipse(cx, boss.y * TS + 29, 13, 5, 0, 0, Math.PI * 2); ctx.fill();

    // Äußerer Kristall-Schild
    if (boss.shield) {
      ctx.save();
      ctx.strokeStyle = 'rgba(103,232,249,0.85)';
      ctx.fillStyle = 'rgba(56,189,248,0.18)';
      ctx.lineWidth = 2.2;
      ctx.beginPath();
      for (let i = 0; i < 6; i++) {
        const a = time / 600 + i * Math.PI / 3;
        const x_ = cx + Math.cos(a) * 18, y_ = cy + Math.sin(a) * 18;
        i ? ctx.lineTo(x_, y_) : ctx.moveTo(x_, y_);
      }
      ctx.closePath(); ctx.fill(); ctx.stroke();
      ctx.restore();
    } else {
      // Verwundbarkeits-Ring (goldenes Pulsieren)
      ctx.save();
      ctx.strokeStyle = '#fbbf24';
      ctx.lineWidth = 2.4;
      ctx.beginPath();
      ctx.arc(cx, cy, 17 + Math.sin(time / 90) * 2, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }

    // Kernkristall + böse Augen
    const coreCol = boss.shield ? '#38bdf8' : '#f87171';
    drawCrystalShape(cx, cy, coreCol, true, 1.35);
    ctx.fillStyle = '#fff';
    ctx.beginPath();
    ctx.arc(cx - 4, cy - 1, 2.5, 0, Math.PI * 2);
    ctx.arc(cx + 4, cy - 1, 2.5, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#1e1b4b';
    ctx.beginPath();
    ctx.arc(cx - 4, cy - 1, 1.3, 0, Math.PI * 2);
    ctx.arc(cx + 4, cy - 1, 1.3, 0, Math.PI * 2);
    ctx.fill();
  }

  function drawExits(r, time) {
    if (mode === 'daily') return;
    const a = 0.55 + 0.35 * Math.sin(time / 270);
    const edges = [];
    for (let x = 1; x < W - 1; x++) { edges.push([x, 0, 0, -1]); edges.push([x, H - 1, 0, 1]); }
    for (let y = 1; y < H - 1; y++) { edges.push([0, y, -1, 0]); edges.push([W - 1, y, 1, 0]); }
    edges.forEach(([x, y, dx, dy]) => {
      const t = r.tiles[y][x];
      if ('#Fm1234t^v<>'.includes(t)) return;
      if (!r.bonus && !Object.values(w.rooms).some(o => !o.bonus && o.rx === r.rx + dx && o.ry === r.ry + dy)) return;
      if (r.bonus && dy !== 1) return;
      const cx = x * TS + 16, cy = y * TS + 16;
      ctx.save(); ctx.translate(cx, cy); ctx.rotate(Math.atan2(dy, dx));
      ctx.fillStyle = `rgba(255,216,74,${a})`; ctx.strokeStyle = '#000c'; ctx.lineWidth = 1.4;
      ctx.beginPath(); ctx.moveTo(-6, -7.5); ctx.lineTo(8, 0); ctx.lineTo(-6, 7.5); ctx.lineTo(-2, 0); ctx.closePath();
      ctx.fill(); ctx.stroke(); ctx.restore();
    });
  }

  function drawItem(it, time) {
    const px = it.x * TS, py = it.y * TS;
    const bob = Math.sin(time / 240 + it.x) * 2.2;
    const auraCol = it.t === 'c' ? '103,232,249' : (it.t === 'w' ? '196,218,255' : (it.t === 'R' ? '251,191,36' : '255,220,115'));
    const grd = ctx.createRadialGradient(px + 16, py + 16, 2, px + 16, py + 16, 17);
    grd.addColorStop(0, `rgba(${auraCol},${0.34 + 0.14 * Math.sin(time / 260)})`);
    grd.addColorStop(1, `rgba(${auraCol},0)`);
    ctx.fillStyle = grd;
    ctx.beginPath(); ctx.arc(px + 16, py + 16, 17, 0, Math.PI * 2); ctx.fill();

    if (it.t === 'k') {
      ctx.fillStyle = '#f6c453'; ctx.strokeStyle = '#f6c453'; ctx.lineWidth = 2.8;
      ctx.beginPath(); ctx.arc(px + 11, py + 14 + bob, 4.8, 0, Math.PI * 2); ctx.stroke();
      ctx.fillRect(px + 15, py + 12.5 + bob, 12, 3);
      ctx.fillRect(px + 21, py + 15.5 + bob, 2.8, 5);
      ctx.fillRect(px + 25, py + 15.5 + bob, 2.8, 3.8);
    } else if (it.t === 'w') {
      ctx.save(); ctx.translate(px + 16, py + 16 + bob); ctx.rotate(-Math.PI / 4);
      ctx.fillStyle = '#e2eeff'; ctx.fillRect(-2.2, -13, 4.4, 17);
      ctx.fillStyle = '#9bb8e8'; ctx.fillRect(0, -13, 2.2, 17);
      ctx.fillStyle = '#d49a2a'; ctx.fillRect(-6.5, 4, 13, 3);
      ctx.fillStyle = '#7a4b22'; ctx.fillRect(-2, 7, 4, 6);
      ctx.restore();
    } else if (it.t === 'R') {
      // Goldenes Tempel-Relikt (Kelch/Urne mit Rubin)
      ctx.save(); ctx.shadowColor = '#fbbf24'; ctx.shadowBlur = 12;
      ctx.fillStyle = '#f59e0b';
      ctx.beginPath();
      ctx.moveTo(px + 10, py + 9 + bob); ctx.lineTo(px + 22, py + 9 + bob);
      ctx.lineTo(px + 19, py + 19 + bob); ctx.lineTo(px + 13, py + 19 + bob);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#fde68a';
      ctx.fillRect(px + 14.5, py + 19 + bob, 3, 4);
      ctx.fillRect(px + 11, py + 23 + bob, 10, 2.6);
      ctx.fillStyle = '#38bdf8';
      ctx.beginPath(); ctx.arc(px + 16, py + 14 + bob, 2.4, 0, Math.PI * 2); ctx.fill();
      ctx.restore();
    } else if (it.t === 'j') {
      drawCrystalShape(px + 16, py + 16 + bob, '#ffb03b', true, 1);
    } else if (it.t === 'c') {
      drawCrystalShape(px + 16, py + 16 + bob, '#67e8f9', true, 1.22 + Math.sin(time / 220) * 0.08);
    }
  }

  function drawBlock(b, on) {
    const px = b.vx * TS, py = b.vy * TS;
    ctx.fillStyle = '#00000044'; ctx.fillRect(px + 3, py + TS - 3, TS - 6, 4);
    rr(px + 2, py + 2, TS - 4, TS - 4, 5, '#8c94ad', on ? '#fbbf24' : '#14182b', on ? 2 : 1.4);
    ctx.fillStyle = '#bac2db'; ctx.fillRect(px + 4, py + 4, TS - 8, 3); ctx.fillRect(px + 4, py + 4, 3, TS - 8);
    ctx.fillStyle = '#5a627a'; ctx.fillRect(px + 4, py + TS - 7, TS - 8, 3); ctx.fillRect(px + TS - 7, py + 4, 3, TS - 8);
    ctx.strokeStyle = on ? '#fde68a' : '#656e8a'; ctx.lineWidth = 1.3;
    ctx.strokeRect(px + 10, py + 10, TS - 20, TS - 20);
    if (on) { ctx.fillStyle = '#fbbf24'; ctx.beginPath(); ctx.arc(px + 16, py + 16, 3, 0, Math.PI * 2); ctx.fill(); }
  }

  function drawEnemy(e, time) {
    const px = e.vx * TS, py = e.vy * TS + Math.sin(time / 120 + e.x) * 1.8;
    ctx.fillStyle = '#00000055'; ctx.beginPath(); ctx.ellipse(px + 16, py + 27, 10, 4, 0, 0, Math.PI * 2); ctx.fill();
    ctx.save(); ctx.shadowColor = '#ef4444'; ctx.shadowBlur = 8;
    ctx.fillStyle = '#dc3f4b'; ctx.beginPath(); ctx.arc(px + 16, py + 15, 11, Math.PI, 0); ctx.lineTo(px + 27, py + 26);
    for (let i = 0; i < 4; i++) ctx.lineTo(px + 27 - (i + 1) * 5.5, py + (i % 2 ? 26 : 22));
    ctx.closePath(); ctx.fill(); ctx.restore();
    ctx.fillStyle = '#fff'; ctx.beginPath(); ctx.arc(px + 12, py + 14, 3.2, 0, Math.PI * 2); ctx.arc(px + 20, py + 14, 3.2, 0, Math.PI * 2); ctx.fill();
    const ox = e.ax === 'x' ? e.d * 1.2 : 0, oy = e.ax === 'y' ? e.d * 1.2 : 0;
    ctx.fillStyle = '#28050a'; ctx.beginPath(); ctx.arc(px + 12 + ox, py + 14 + oy, 1.7, 0, Math.PI * 2); ctx.arc(px + 20 + ox, py + 14 + oy, 1.7, 0, Math.PI * 2); ctx.fill();
  }

  function drawPlayer(x, y, face, time) {
    if (time < invuln && Math.floor(time / 75) % 2) return;
    const cx = x * TS + 16, cy = y * TS + 16;
    const bob = Math.sin(time / 180) * 0.8;
    ctx.fillStyle = '#00000066'; ctx.beginPath(); ctx.ellipse(cx, cy + 12, 9.5, 4, 0, 0, Math.PI * 2); ctx.fill();
    rr(cx - 7.5, cy - 1 + bob, 15, 13, 4, '#2da454', '#16522a', 1);
    ctx.fillStyle = '#855223'; ctx.fillRect(cx - 7, cy + 5 + bob, 14, 2.4);
    ctx.fillStyle = '#f6c453'; ctx.fillRect(cx - 1.5, cy + 5 + bob, 3, 2.4);
    ctx.fillStyle = '#f5cfa6'; ctx.beginPath(); ctx.arc(cx, cy - 5 + bob, 7, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = '#2da454'; ctx.beginPath();
    ctx.moveTo(cx - 8.5, cy - 5 + bob); ctx.quadraticCurveTo(cx, cy - 19 + bob, cx + 8.5, cy - 5 + bob);
    ctx.lineTo(cx + 4, cy - 7 + bob); ctx.lineTo(cx - 4, cy - 7 + bob); ctx.closePath(); ctx.fill();
    ctx.fillStyle = '#1b1d2e';
    if (face === 'left') ctx.fillRect(cx - 5, cy - 5 + bob, 2.2, 3);
    else if (face === 'right') ctx.fillRect(cx + 3, cy - 5 + bob, 2.2, 3);
    else if (face === 'down') { ctx.fillRect(cx - 4.2, cy - 5 + bob, 2.2, 3); ctx.fillRect(cx + 2, cy - 5 + bob, 2.2, 3); }
    if (w.sword) {
      const sl = time < slashUntil, d = L.DIRS[face];
      if (sl) {
        const ang = Math.atan2(d[1], d[0]);
        ctx.save(); ctx.strokeStyle = 'rgba(255,255,255,0.85)'; ctx.lineWidth = 4; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.arc(cx, cy + 1, 21, ang - 0.85, ang + 0.85); ctx.stroke(); ctx.restore();
      }
      ctx.strokeStyle = sl ? '#ffffff' : '#dce6ff'; ctx.lineWidth = sl ? 4 : 2.8; ctx.lineCap = 'round';
      const len = sl ? 23 : 11.5;
      ctx.beginPath(); ctx.moveTo(cx + d[0] * 6, cy + 2 + d[1] * 6); ctx.lineTo(cx + d[0] * len, cy + 2 + d[1] * len); ctx.stroke(); ctx.lineCap = 'butt';
    }
  }

  function drawInteractHighlight(time) {
    const target = L.findInteractable(w);
    if (!target) return;
    const px = target.x * TS, py = target.y * TS;
    const pulse = 0.55 + 0.4 * Math.sin(time / 180);
    ctx.save();
    ctx.strokeStyle = `rgba(251,191,36,${pulse})`; ctx.lineWidth = 2;
    const m = 3, Lc = 7;
    ctx.beginPath();
    ctx.moveTo(px + m, py + m + Lc); ctx.lineTo(px + m, py + m); ctx.lineTo(px + m + Lc, py + m);
    ctx.moveTo(px + TS - m - Lc, py + m); ctx.lineTo(px + TS - m, py + m); ctx.lineTo(px + TS - m, py + m + Lc);
    ctx.moveTo(px + m, py + TS - m - Lc); ctx.lineTo(px + m, py + TS - m); ctx.lineTo(px + m + Lc, py + TS - m);
    ctx.moveTo(px + TS - m - Lc, py + TS - m); ctx.lineTo(px + TS - m, py + TS - m); ctx.lineTo(px + TS - m, py + TS - m - Lc);
    ctx.stroke();
    ctx.restore();
  }

  function drawLighting(r, th, time) {
    ctx.fillStyle = th.tint;
    ctx.fillRect(0, 0, BASE_W, BASE_H);

    // Flackerndes Wandfackel-Licht
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        if (r.tiles[y][x] !== 'F') continue;
        const fx = x * TS + 16, fy = y * TS + 14;
        const rad = 76 + Math.sin(time / 110 + x * 4 + y) * 7;
        const fg = ctx.createRadialGradient(fx, fy, 4, fx, fy, rad);
        fg.addColorStop(0, 'rgba(251,146,60,0.22)');
        fg.addColorStop(1, 'rgba(251,146,60,0)');
        ctx.fillStyle = fg;
        ctx.fillRect(fx - rad, fy - rad, rad * 2, rad * 2);
      }
    }

    // Spieler-Fackelschein
    const px = pv.x * TS + 16, py = pv.y * TS + 16;
    const grd = ctx.createRadialGradient(px, py, 8, px, py, 108);
    grd.addColorStop(0, 'rgba(255,232,175,0.11)');
    grd.addColorStop(1, 'rgba(255,232,175,0)');
    ctx.fillStyle = grd;
    ctx.fillRect(0, 0, BASE_W, BASE_H);

    const crys = r.items.find(i => i.t === 'c');
    if (crys) {
      const cx = crys.x * TS + 16, cy = crys.y * TS + 16;
      const rad = 115 + Math.sin(time / 300) * 14;
      const cg = ctx.createRadialGradient(cx, cy, 8, cx, cy, rad);
      cg.addColorStop(0, 'rgba(103,232,249,0.28)');
      cg.addColorStop(1, 'rgba(103,232,249,0)');
      ctx.fillStyle = cg;
      ctx.fillRect(0, 0, BASE_W, BASE_H);
    }

    const vig = ctx.createRadialGradient(BASE_W / 2, BASE_H / 2, BASE_W * 0.38, BASE_W / 2, BASE_H / 2, BASE_H * 0.72);
    vig.addColorStop(0, 'rgba(0,0,0,0)');
    vig.addColorStop(1, 'rgba(4,6,16,0.34)');
    ctx.fillStyle = vig;
    ctx.fillRect(0, 0, BASE_W, BASE_H);
  }

  function renderCurrentRoom(time) {
    const r = w.rooms[w.cur];
    const th = THEMES[r.theme] || THEMES.stone;

    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const t = r.tiles[y][x];
        drawTile(r, x, y, t, time, th);
        if (t !== '#' && t !== 'F' && y > 0 && (r.tiles[y - 1][x] === '#' || r.tiles[y - 1][x] === 'F')) {
          ctx.fillStyle = '#00000044';
          ctx.fillRect(x * TS, y * TS, TS, 6);
        }
      }
    }

    drawExits(r, time);
    drawBeams(r, time);
    r.items.forEach(it => drawItem(it, time));
    r.blocks.forEach(b => drawBlock(b, r.tiles[b.y][b.x] === 'P'));
    r.enemies.forEach(e => { if (e.alive) drawEnemy(e, time); });
    if (r.boss) drawBoss(r.boss, time);
    drawInteractHighlight(time);
    drawPlayer(pv.x, pv.y, w.face, time);

    particles.forEach(p => {
      const a = Math.max(0, p.life / p.maxLife);
      ctx.globalAlpha = a;
      ctx.fillStyle = p.color;
      ctx.beginPath();
      ctx.arc(p.x, p.y, p.size * a, 0, Math.PI * 2);
      ctx.fill();
    });
    ctx.globalAlpha = 1;

    drawLighting(r, th, time);

    if (time < flash) {
      ctx.fillStyle = flashCol;
      ctx.fillRect(0, 0, BASE_W, BASE_H);
    }
  }

  function draw(time) {
    ctx.clearRect(0, 0, cv.width, cv.height);
    const sx = cv.width / BASE_W, sy = cv.height / BASE_H;

    // Weiches Zelda-Raumgleiten
    if (slideAnim) {
      const raw = (time - slideAnim.start) / slideAnim.dur;
      if (raw >= 1) {
        slideAnim = null;
      } else {
        const ease = 1 - Math.pow(1 - raw, 3);
        const offX = slideAnim.dx * BASE_W * (1 - ease);
        const offY = slideAnim.dy * BASE_H * (1 - ease);
        // Altes Raum-Bild gleitet raus
        ctx.save();
        ctx.drawImage(slideBuf, (offX - slideAnim.dx * BASE_W) * sx, (offY - slideAnim.dy * BASE_H) * sy, cv.width, cv.height);
        ctx.restore();
        // Neuer Raum gleitet rein
        ctx.save();
        ctx.scale(sx, sy);
        ctx.translate(offX, offY);
        renderCurrentRoom(time);
        ctx.restore();
        return;
      }
    }

    ctx.save();
    ctx.scale(sx, sy);
    if (time < shakeUntil) {
      const f = (shakeUntil - time) / 200;
      ctx.translate((Math.random() - 0.5) * shakeMag * f * 2, (Math.random() - 0.5) * shakeMag * f * 2);
    }
    renderCurrentRoom(time);
    ctx.restore();
  }

  /* ---------- Hauptschleife ---------- */
  let last = performance.now();
  let lastTimerSec = -1;
  let emberTick = 0;

  function frame(t) {
    const dt = Math.min(0.05, (t - last) / 1000);
    last = t;
    const r = w.rooms[w.cur];

    if (running && !anyOverlayOpen()) {
      w.elapsedMs += dt * 1000;
      r.timeMs += dt * 1000;
      const curSec = Math.floor(w.elapsedMs / 1000);
      if (curSec !== lastTimerSec) {
        lastTimerSec = curSec;
        if ($('d-time')) $('d-time').textContent = '⏱ ' + formatTime(w.elapsedMs);
      }
      if (t >= lockUntil) {
        const d = queued || held();
        if (d) { tryMove(d); queued = null; }
      }
      if (t >= nextEnemy) {
        L.stepEnemies(w);
        nextEnemy = t + 460;
        updateActionButton();
      }
      if (r.boss && r.boss.active && !r.boss.defeated) {
        const bRes = L.tickBoss(w, dt);
        if (bRes.events.length) handle(bRes);
        if (bRes.bossHitPlayer && t >= invuln) hit('⚡ Kristallwelle des Wächters hat dich getroffen!');
      }
      if (t >= invuln && L.enemyAt(r, w.px, w.py)) hit();
    }

    // Gelegentliche Fackel-Glutpartikel
    emberTick += dt;
    if (emberTick > 0.25) {
      emberTick = 0;
      for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
        if (r.tiles[y][x] === 'F' && Math.random() < 0.22) {
          particles.push({
            x: x * TS + 16 + (Math.random() - 0.5) * 6,
            y: y * TS + 8,
            vx: (Math.random() - 0.5) * 14,
            vy: -18 - Math.random() * 14,
            life: 0.6, maxLife: 0.6,
            color: Math.random() < 0.5 ? '#fb923c' : '#fde047',
            size: 2.1
          });
        }
      }
    }

    const k = 1 - Math.exp(-dt * 22);
    pv.x += (w.px - pv.x) * k;
    pv.y += (w.py - pv.y) * k;
    r.blocks.forEach(b => {
      if (b.vx === undefined) { b.vx = b.x; b.vy = b.y; }
      b.vx += (b.x - b.vx) * k; b.vy += (b.y - b.vy) * k;
    });
    r.enemies.forEach(e => {
      if (e.vx === undefined) { e.vx = e.x; e.vy = e.y; }
      e.vx += (e.x - e.vx) * k * 0.65; e.vy += (e.y - e.vy) * k * 0.65;
    });

    for (let i = particles.length - 1; i >= 0; i--) {
      const p = particles[i];
      p.x += p.vx * dt; p.y += p.vy * dt;
      p.vx *= 0.92; p.vy *= 0.92;
      p.life -= dt;
      if (p.life <= 0) particles.splice(i, 1);
    }

    draw(t);
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);

  window.__game = {
    get w() { return w; },
    get mode() { return mode; },
    tryMove, doAction, undo, doReset, revealNextHint, startDailyMode, returnToMainTemple,
    setRunning: v => { running = v; }
  };
})();
