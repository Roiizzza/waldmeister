(function () {
  const L = window.Logic, WD = window.WORLD, D = window.Daily, S = window.Sound, FX = window.TempelFX;
  const TS = 32, W = L.W, H = L.H;
  const BASE_W = W * TS, BASE_H = H * TS;
  const stage = document.getElementById('stage');
  const cv = document.getElementById('cv');
  const ctx = cv.getContext('2d');
  const $ = id => document.getElementById(id);

  // Offscreen-Puffer für weiches Level-Gleiten & statisches 60-FPS-Kachel-Caching
  const slideBuf = document.createElement('canvas');
  const slideCtx = slideBuf.getContext('2d');
  const staticBuf = document.createElement('canvas');
  const staticCtx = staticBuf.getContext('2d');
  let staticKey = '';
  let slideAnim = null;

  const SAVE_KEY = 'crystalbound_save_v1';
  const DAILY_KEY = 'crystalbound_daily_v1';
  const PREFS_KEY = 'crystalbound_prefs_v1';

  const COL = { 1: '#4aa3ff', 2: '#ff5c5c', 3: '#4ade80', 4: '#fbbf24' };
  const CHAPTERS = WD.chapters || [];
  const TOTAL_LEVELS = WD.rooms.length;
  const TOTAL_STARS = TOTAL_LEVELS * 3;
  const TOTAL_RELICS = 10;

  const THEMES = {
    stone:   { flA: '#324b4c', flB: '#3e5a56', wall: '#141f2a', mortar: '#354d50', cap: '#728d78', tint: 'rgba(103,205,172,0.06)' },
    ice:     { flA: '#3d517c', flB: '#445987', wall: '#13203d', mortar: '#274375', cap: '#7cc6f5', tint: 'rgba(103,232,249,0.08)' },
    water:   { flA: '#384f73', flB: '#3e577e', wall: '#11223a', mortar: '#23466d', cap: '#5fb4d9', tint: 'rgba(56,189,248,0.07)' },
    color:   { flA: '#464974', flB: '#4e5280', wall: '#1b1a3a', mortar: '#35346d', cap: '#8a82cc', tint: 'rgba(167,139,250,0.06)' },
    ruin:    { flA: '#4b476b', flB: '#534e75', wall: '#1f1a33', mortar: '#3d335c', cap: '#9a84b8', tint: 'rgba(251,191,36,0.05)' },
    barrier: { flA: '#404770', flB: '#474f7a', wall: '#161b38', mortar: '#2e386d', cap: '#7b8bd4', tint: 'rgba(129,140,248,0.06)' },
    wind:    { flA: '#355464', flB: '#3c5f70', wall: '#10242e', mortar: '#214857', cap: '#5fd4b2', tint: 'rgba(52,211,153,0.07)' },
    lava:    { flA: '#543e52', flB: '#5e465c', wall: '#261420', mortar: '#4c263b', cap: '#d97b59', tint: 'rgba(251,146,60,0.07)' },
    shrine:  { flA: '#405078', flB: '#475985', wall: '#131d3b', mortar: '#2a4173', cap: '#7de3f5', tint: 'rgba(103,232,249,0.10)' },
    portal:  { flA: '#443d70', flB: '#4e4680', wall: '#1a1436', mortar: '#372a6b', cap: '#a985e8', tint: 'rgba(192,132,252,0.08)' },
    vault:   { flA: '#464166', flB: '#4e4870', wall: '#1d1633', mortar: '#3b2e61', cap: '#c9a25e', tint: 'rgba(246,196,83,0.06)' },
    citadel: { flA: '#364d75', flB: '#3d5885', wall: '#0f1c36', mortar: '#233f70', cap: '#67e8f9', tint: 'rgba(34,211,238,0.09)' }
  };

  let mode = 'main'; // 'main' | 'daily'
  let mainWorld = null;
  let dailyWorld = null;
  let dailyDef = null;
  let w = null;
  let running = false;
  let selectedChapter = 1;
  let levelDoneLock = false;

  let nextEnemy = 0, invuln = 0, slashUntil = 0, lockUntil = 0, flash = 0, flashCol = '#ffffff26';
  let shakeUntil = 0, shakeMag = 0, hitstopUntil = 0;
  let toastTimer = 0, bannerTimer = 0, chapSplashTimer = 0, lastShownChapter = 0;
  let dialog = false, hist = [];
  let inputQueue = []; // Input-Buffering (bis zu 2 Züge, 190ms Fenster)
  let particles = [], shockwaves = [], floaters = [];
  let blockVis = [];
  let weatherPool = null;
  let tapFx = null; // { x, y, t, dir } für dezentes Daumen-Feedback
  const pv = { x: WD.start.x, y: WD.start.y };
  const src = { key: null, swipe: null };
  let moveCool = 0, lastFrame = performance.now(), saveTimer = 0, ambientTimer = 0;

  /* ---------- Speicher & Einstellungen ---------- */
  function loadJSON(key, fallback) {
    try { const raw = localStorage.getItem(key); return raw ? JSON.parse(raw) : fallback; } catch (e) { return fallback; }
  }
  function saveJSON(key, val) {
    try { localStorage.setItem(key, JSON.stringify(val)); } catch (e) {}
  }

  let dailyState = loadJSON(DAILY_KEY, { completed: {}, streak: 0, lastDate: null });
  let prefs = Object.assign(
    { sfxMuted: false, musicMuted: false, swipeSens: 'medium', colorblind: false, reducedMotion: false },
    loadJSON(PREFS_KEY, {})
  );

  S.setSfxMuted(!!prefs.sfxMuted);
  S.setMusicMuted(!!prefs.musicMuted);

  function savePrefs() { saveJSON(PREFS_KEY, prefs); }
  function swipeThreshold() {
    return prefs.swipeSens === 'fine' ? 12 : prefs.swipeSens === 'wide' ? 28 : 18;
  }
  function enqueueDir(dir) {
    if (!dir) return;
    const now = performance.now();
    inputQueue = inputQueue.filter(e => now - e.ts < 190);
    if (inputQueue.length < 2) inputQueue.push({ dir, ts: now });
    else inputQueue[1] = { dir, ts: now };
  }
  function popBufferedDir(now) {
    while (inputQueue.length) {
      const item = inputQueue.shift();
      if (now - item.ts <= 190) return item.dir;
    }
    return null;
  }

  function saveGameNow() {
    if (!mainWorld) return;
    saveJSON(SAVE_KEY, { ts: Date.now(), world: L.serializeWorld(mainWorld) });
  }
  function scheduleSave() {
    clearTimeout(saveTimer);
    saveTimer = setTimeout(saveGameNow, 260);
  }
  function clearSavedGame() {
    try { localStorage.removeItem(SAVE_KEY); } catch (e) {}
  }

  function formatTime(ms) {
    const sec = Math.max(0, Math.floor((ms || 0) / 1000));
    const m = Math.floor(sec / 60), s = sec % 60;
    return m + ':' + (s < 10 ? '0' : '') + s;
  }
  function starStr(n) {
    const k = Math.max(0, Math.min(3, n || 0));
    return '★'.repeat(k) + '☆'.repeat(3 - k);
  }

  /* ---------- Audio-Sync & Zonen-Musik ---------- */
  function syncAudioUI() {
    const sfxIco = prefs.sfxMuted ? '🔇' : '🔊';
    const musIco = prefs.musicMuted ? '🔇' : '🎵';
    $('d-mute-btn').textContent = sfxIco;
    $('d-music-btn').textContent = musIco;
    $('m-mute-btn').textContent = sfxIco + ' Effekte: ' + (prefs.sfxMuted ? 'Aus' : 'An');
    $('m-music-btn').textContent = musIco + ' Musik: ' + (prefs.musicMuted ? 'Aus' : 'An');
  }
  function syncMusicZone() {
    if (!w) return;
    const r = w.rooms[w.cur];
    if (r.boss && !r.boss.defeated) S.setZone('boss');
    else S.setZone(r.theme || 'stone');
  }
  function toggleSfxMute() {
    prefs.sfxMuted = !prefs.sfxMuted;
    S.setSfxMuted(prefs.sfxMuted);
    savePrefs();
    syncAudioUI();
    toast(prefs.sfxMuted ? '🔇 Soundeffekte aus' : '🔊 Soundeffekte an', 1100);
  }
  function toggleMusicMute() {
    prefs.musicMuted = !prefs.musicMuted;
    S.setMusicMuted(prefs.musicMuted);
    if (!prefs.musicMuted && running) { S.startMusic(); syncMusicZone(); }
    savePrefs();
    syncAudioUI();
    toast(prefs.musicMuted ? '🔇 Tempelmusik aus' : '🎵 Tempelmusik an', 1100);
  }

  /* ---------- Partikel & Bildschirm-Effekte ---------- */
  function spawnParticles(gx, gy, color, count = 12, speed = 70, life = 0.45, size = 3) {
    const cx = (gx + 0.5) * TS, cy = (gy + 0.5) * TS;
    for (let i = 0; i < count; i++) {
      const a = Math.random() * Math.PI * 2;
      const sp = speed * (0.35 + Math.random() * 0.85);
      particles.push({ x: cx, y: cy, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, life, maxLife: life, color, size: size * (0.6 + Math.random() * 0.8) });
    }
  }
  function spawnDirectionalBurst(gx, gy, dir, color) {
    const [dx, dy] = L.DIRS[dir] || [0, -1];
    const cx = (gx + 0.5) * TS, cy = (gy + 0.5) * TS;
    for (let i = 0; i < 8; i++) {
      particles.push({
        x: cx + (Math.random() - 0.5) * 14,
        y: cy + (Math.random() - 0.5) * 14,
        vx: dx * (55 + Math.random() * 45) + (Math.random() - 0.5) * 20,
        vy: dy * (55 + Math.random() * 45) + (Math.random() - 0.5) * 20,
        life: 0.34, maxLife: 0.34, color, size: 2.8
      });
    }
  }
  function spawnTorchEmbers(r) {
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        if (r.tiles[y][x] === 'F' && Math.random() < 0.22) {
          particles.push({
            x: (x + 0.5) * TS + (Math.random() - 0.5) * 8,
            y: (y + 0.35) * TS,
            vx: (Math.random() - 0.5) * 12,
            vy: -14 - Math.random() * 18,
            life: 0.55 + Math.random() * 0.35,
            maxLife: 0.9,
            color: Math.random() < 0.5 ? '#fde047' : '#fb923c',
            size: 1.8
          });
        }
      }
    }
  }
  function updateParticles(dt) {
    for (let i = particles.length - 1; i >= 0; i--) {
      const p = particles[i];
      p.life -= dt;
      if (p.life <= 0) { particles.splice(i, 1); continue; }
      p.x += p.vx * dt; p.y += p.vy * dt;
      p.vx *= 0.94; p.vy *= 0.94;
    }
  }
  function triggerShake(mag, ms) {
    if (prefs.reducedMotion) return;
    shakeMag = mag;
    shakeUntil = performance.now() + ms;
  }
  function triggerHitstop(ms) {
    if (prefs.reducedMotion) return;
    hitstopUntil = Math.max(hitstopUntil, performance.now() + ms);
  }
  function spawnShockwave(gx, gy, color, r0 = 6, r1 = 36, dur = 340) {
    if (prefs.reducedMotion) return;
    shockwaves.push({ x: (gx + 0.5) * TS, y: (gy + 0.5) * TS, color, r0, r1, t0: performance.now(), dur });
  }
  function spawnFloater(gx, gy, text, color = '#fef08a') {
    floaters.push({ x: (gx + 0.5) * TS, y: (gy + 0.15) * TS, text, color, t0: performance.now(), dur: 820 });
  }
  function syncBlockVis(r, snap = false) {
    if (!r) { blockVis = []; return; }
    if (snap || blockVis.length !== r.blocks.length) {
      blockVis = r.blocks.map(b => ({ x: b.x, y: b.y }));
    }
  }

  /* ---------- Canvas-Größe (Vollbild auf Mobil, gestochen scharf mit HiDPI) ---------- */
  function resize() {
    const rect = stage.getBoundingClientRect();
    const pad = window.innerWidth >= 860 ? 28 : 4;
    const availW = Math.max(200, rect.width - pad);
    const availH = Math.max(220, rect.height - pad);
    const s = Math.min(availW / BASE_W, availH / BASE_H);
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    cv.style.width = Math.floor(BASE_W * s) + 'px';
    cv.style.height = Math.floor(BASE_H * s) + 'px';
    cv.width = Math.round(BASE_W * s * dpr);
    cv.height = Math.round(BASE_H * s * dpr);
    slideBuf.width = cv.width;
    slideBuf.height = cv.height;
    staticBuf.width = cv.width;
    staticBuf.height = cv.height;
    staticKey = '';
  }
  window.addEventListener('resize', resize);

  /* ---------- Banner, Kapitel-Splash & Toast ---------- */
  function banner(txt) {
    const el = $('banner');
    el.textContent = txt;
    el.classList.add('on');
    clearTimeout(bannerTimer);
    bannerTimer = setTimeout(() => el.classList.remove('on'), 1900);
  }
  function showChapterSplash(chapterId, force = false) {
    if (!chapterId || (!force && chapterId === lastShownChapter)) return;
    lastShownChapter = chapterId;
    const ch = CHAPTERS.find(c => c.id === chapterId);
    if (!ch) return;
    $('cs-icon').textContent = ch.icon;
    $('cs-sub').textContent = 'KAPITEL ' + ch.id + ' VON 10';
    $('cs-title').textContent = ch.name;
    $('cs-tag').textContent = ch.tag;
    const el = $('chap-splash');
    el.classList.add('on');
    clearTimeout(chapSplashTimer);
    chapSplashTimer = setTimeout(() => el.classList.remove('on'), 2100);
  }
  function toast(txt, ms = 1900, isDialog = false) {
    const el = $('toast');
    el.innerHTML = isDialog ? txt + '<span class="tap-hint">Tippen oder Taste drücken</span>' : txt;
    el.classList.toggle('dialog', isDialog);
    el.classList.add('on');
    dialog = isDialog;
    clearTimeout(toastTimer);
    if (!isDialog) toastTimer = setTimeout(() => el.classList.remove('on'), ms);
  }
  function hideToast() {
    $('toast').classList.remove('on', 'dialog');
    dialog = false;
  }

  /* ---------- Dynamische Zielbeschreibung ---------- */
  function objectiveText() {
    if (!w) return '';
    const r = w.rooms[w.cur];
    if (mode === 'daily') {
      const hasRec = r.tiles.some(row => row.includes('*'));
      if (hasRec && !r.open) return 'Lenke das goldene Licht über Spiegel auf den Empfänger (*), dann hole den Kristall!';
      return 'Erreiche den leuchtenden Kristall 💎 im Tages-Rätsel!';
    }
    if (r.boss && !r.boss.defeated) {
      if (r.boss.shield) return 'Drehe die Spiegel (Tippen), um den Schild von ' + r.boss.name + ' zu brechen!';
      return '⚡ Schild gebrochen! Tippe zum Schlagen oder halte den Lichtstrahl auf ihm!';
    }
    if (r.boss && r.boss.defeated) return '👑 Boss besiegt! Sammle den Kapitel-Kristall 💎 oben ein!';

    const gems = r.items.filter(i => i.t === 'j').length;
    if (gems > 0) return 'Sammle noch ' + gems + ' Edelstein' + (gems === 1 ? '' : 'e') + ', um das Kristall-Tor zu öffnen.';

    let plates = 0, litP = 0, recs = 0, litR = 0;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      if (r.tiles[y][x] === 'P') { plates++; if (L.blockAt(r, x, y)) litP++; }
      if (r.tiles[y][x] === '*') { recs++; if (r.litReceivers.includes(x + ',' + y)) litR++; }
    }
    if (!r.open && r.order) return 'Aktiviere die 4 Farbschalter in richtiger Folge (' + r.seq + '/4) — lies die Steintafel!';
    if (!r.open && plates > 0 && recs > 0) return 'Belege Druckplatten (' + litP + '/' + plates + ') & lenke Licht auf Empfänger (' + litR + '/' + recs + ').';
    if (!r.open && plates > 0) return 'Schiebe Steinblöcke auf alle Druckplatten (' + litP + '/' + plates + '), dann hole den Kristall!';
    if (!r.open && recs > 0) return 'Lenke das goldene Licht über Spiegel auf alle Empfänger (' + litR + '/' + recs + ')!';

    const hasDoor = r.tiles.some(row => row.includes('D'));
    if (hasDoor && w.keys === 0) return 'Finde den goldenen Schlüssel 🔑 für die verschlossene Tür!';
    if (hasDoor && w.keys > 0) return 'Öffne die Tür mit deinem Schlüssel 🔑 und birg den Kristall 💎!';
    const hasCrack = r.tiles.some(row => row.includes('X'));
    if (hasCrack) return 'Sammle Bomben 💣 und sprenge Riss-Wände (Tippen), um den Kristall 💎 zu erreichen!';
    return 'Erreiche den leuchtenden Ziel-Kristall 💎!';
  }

  /* ---------- 10-Kapitel / 100-Level Auswahlkarte (Desktop + Mobil) ---------- */
  function renderChapterMapInto(tabsEl, bannerEl, gridEl) {
    if (!mainWorld || !tabsEl || !bannerEl || !gridEl) return;
    tabsEl.innerHTML = '';
    CHAPTERS.forEach(ch => {
      const chRooms = WD.rooms.filter(d => d.chapter === ch.id);
      const cleared = chRooms.filter(d => mainWorld.rooms[d.id] && mainWorld.rooms[d.id].cleared).length;
      const btn = document.createElement('button');
      btn.className = 'chap-tab' + (selectedChapter === ch.id ? ' active' : '') + (cleared === 10 ? ' done' : '');
      btn.innerHTML = '<span>' + ch.icon + '</span><span>' + ch.id + '</span>';
      btn.title = 'Kapitel ' + ch.id + ': ' + ch.name + ' (' + cleared + '/10)';
      btn.addEventListener('click', () => {
        selectedChapter = ch.id;
        renderAllChapterMaps();
      });
      tabsEl.appendChild(btn);
    });

    const ch = CHAPTERS.find(c => c.id === selectedChapter) || CHAPTERS[0];
    const chRooms = WD.rooms.filter(d => d.chapter === ch.id);
    const chStars = chRooms.reduce((a, d) => a + ((mainWorld.rooms[d.id] && mainWorld.rooms[d.id].stars) || 0), 0);
    bannerEl.innerHTML = '<span>' + ch.icon + ' Kap. ' + ch.id + ': ' + ch.name + '</span><small>★ ' + chStars + '/30 · ' + ch.tag + '</small>';

    gridEl.innerHTML = '';
    chRooms.forEach(def => {
      const r = mainWorld.rooms[def.id];
      const unlocked = L.isLevelUnlocked(mainWorld, def.id);
      const isCur = mode === 'main' && mainWorld.cur === def.id;
      const hasRelic = def.map.some(row => row.includes('R'));
      const tile = document.createElement('button');
      tile.className = 'lvl-tile' +
        (isCur ? ' current' : '') +
        (r.cleared ? ' cleared' : '') +
        (def.isBoss ? ' boss' : '') +
        (!unlocked ? ' locked' : '');
      tile.title = 'Level ' + def.num + ': ' + def.name + (unlocked ? '' : ' (gesperrt)');

      let badge = '';
      if (def.isBoss) badge = '<span class="lbadge">👑</span>';
      else if (hasRelic) badge = '<span class="lbadge">' + (r.relicCollected ? '🏺' : '✨') + '</span>';

      tile.innerHTML = badge +
        '<span class="lnum">' + (unlocked ? def.num : '🔒') + '</span>' +
        '<span class="lstars">' + (r.cleared ? starStr(r.stars) : (unlocked ? (def.isBoss ? 'BOSS' : 'Offen') : def.num)) + '</span>';

      tile.addEventListener('click', () => {
        if (!unlocked) {
          S.play('level_locked');
          toast('🔒 Schließe zuerst Level ' + (def.num - 1) + ' ab!', 1600);
          return;
        }
        jumpToLevel(def.id);
      });
      gridEl.appendChild(tile);
    });
  }

  let chapterMapSignature;
  function renderAllChapterMaps() {
    const marker = mainWorld && [selectedChapter,mode,w?.cur,mainWorld.maxUnlocked,mainWorld.relics,mainWorld.won,
      ...mainWorld.orderIds.map(id => { const r = mainWorld.rooms[id]; return [r.stars,+r.cleared,+r.relicCollected].join(''); })].join('|');
    if (!marker || marker === chapterMapSignature) return;
    chapterMapSignature = marker;

    renderChapterMapInto($('d-chap-tabs'), $('d-chap-banner'), $('d-lvl-grid'));
    renderChapterMapInto($('m-chap-tabs'), $('m-chap-banner'), $('m-lvl-grid'));
    if (mainWorld) {
      const cleared = L.countCleared(mainWorld);
      const stars = L.countTotalStars(mainWorld);
      $('map-ov-sub').textContent = '✓ ' + cleared + '/' + TOTAL_LEVELS + ' gelöst · ★ ' + stars + '/' + TOTAL_STARS + ' · 🏺 ' + (mainWorld.relics || 0) + '/' + TOTAL_RELICS;
    }
  }

  /* ---------- HUD & Tipps ---------- */
  function renderHints() {
    const r = w.rooms[w.cur];
    const shown = (w.roomHints && w.roomHints[r.id]) || 0;
    const hints = r.hints || [];
    $('d-hint-btn').textContent = '💡 Tipp (' + shown + '/' + hints.length + ')';
    const build = (container) => {
      container.innerHTML = '';
      for (let i = 0; i < shown && i < hints.length; i++) {
        const div = document.createElement('div');
        div.className = 'hint-item';
        div.innerHTML = '<b>Tipp ' + (i + 1) + ':</b> ' + hints[i];
        container.appendChild(div);
      }
    };
    build($('d-hints'));
    build($('hint-ov-list'));
    $('hint-ov-title').textContent = '💡 Tipps · Lvl ' + (r.num || 1) + ' ' + r.name;
    $('hint-ov-obj').textContent = objectiveText();
    $('hint-more-btn').style.display = shown < hints.length ? 'inline-flex' : 'none';
    $('hint-more-btn').textContent = shown === 0 ? 'Ersten Tipp zeigen' : 'Nächsten Tipp (' + (shown + 1) + '/' + hints.length + ')';
  }

  function updateBossBar() {
    const r = w.rooms[w.cur];
    const bar = $('boss-bar');
    if (r.boss && r.boss.active && !r.boss.defeated) {
      bar.classList.add('on');
      bar.classList.toggle('vuln', !r.boss.shield);
      $('boss-name').textContent = '👑 ' + r.boss.name + ' (Ph. ' + r.boss.phase + '/' + r.boss.maxHp + ')';
      $('boss-status').textContent = r.boss.shield ? '🛡️ Schild — Spiegel nutzen!' : '⚡ Verwundbar!';
      $('boss-fill').style.width = Math.max(0, (r.boss.hp / r.boss.maxHp) * 100) + '%';
    } else {
      bar.classList.remove('on', 'vuln');
    }
  }

  function hud() {
    if (!w) return;
    const r = w.rooms[w.cur];
    const hearts = '♥'.repeat(w.hearts) + '♡'.repeat(Math.max(0, 3 - w.hearts));
    const invParts = [];
    if (w.keys > 0) invParts.push('🔑' + w.keys);
    if ((w.bombs || 0) > 0) invParts.push('💣' + w.bombs);
    if (w.sword) invParts.push('⚔');
    const invStr = invParts.join(' ');
    const obj = objectiveText();

    $('m-hearts').textContent = hearts;
    $('d-hearts').textContent = hearts;
    $('m-inv').textContent = invStr;
    $('d-inv').textContent = invStr || '—';
    $('m-obj').textContent = obj;
    $('d-obj').textContent = obj;

    if (mode === 'daily') {
      $('m-room').textContent = '📅 Tages-Rätsel';
      $('d-room-name').textContent = dailyDef.name;
      $('d-room-num').textContent = dailyDef.dateKey;
      $('d-chapter-sub').textContent = '📅 Tages-Herausforderung · Serie: ' + (dailyState.streak || 0);
      $('m-exit-daily').style.display = 'inline-flex';
      $('d-daily-btn').textContent = '🏛️ Zur Kampagne';
    } else {
      const ch = CHAPTERS.find(c => c.id === r.chapter) || CHAPTERS[0];
      $('m-room').textContent = 'L' + r.num + ' · ' + r.name;
      $('d-room-name').textContent = r.name;
      $('d-room-num').textContent = 'Level ' + r.num + ' / ' + TOTAL_LEVELS;
      $('d-chapter-sub').textContent = ch.icon + ' Kap. ' + ch.id + ' · ' + ch.name;
      $('m-exit-daily').style.display = 'none';
      $('d-daily-btn').textContent = '📅 Tages-Rätsel';
    }

    $('d-time').textContent = '⏱ ' + formatTime(w.elapsedMs);
    $('d-room-steps').textContent = 'Züge: ' + r.steps + (r.par ? '/' + r.par : '');
    const stars = mainWorld ? L.countTotalStars(mainWorld) : 0;
    const cleared = mainWorld ? L.countCleared(mainWorld) : 0;
    const relics = mainWorld ? (mainWorld.relics || 0) : 0;
    $('d-stars').textContent = '★ ' + stars + '/' + TOTAL_STARS;
    $('d-relics').textContent = '🏺 ' + relics + '/' + TOTAL_RELICS;
    $('d-cleared-pill').textContent = '✓ ' + cleared + '/' + TOTAL_LEVELS;
    $('d-streak').textContent = '🔥 ' + (dailyState.streak || 0);
    $('d-jour-cnt').textContent = w.journal.length ? '(' + w.journal.length + ')' : '';

    updateBossBar();
    renderHints();
    renderAllChapterMaps();
  }

  /* ---------- Undo & Reset ---------- */
  function remember(before) {
    if (window.CrystalRewind.capture(w) === before) return;
    hist.push(before);
    if (hist.length > 80) hist.shift();
  }

  function undo() {
    if (!running || dialog || levelDoneLock || !hist.length) {
      toast('Kein Zug zum Rückgängigmachen.', 1000);
      return;
    }
    if (!window.CrystalRewind.restore(w, hist.pop())) return;
    const r = w.rooms[w.cur];
    hideToast();
    inputQueue = [];
    lockUntil = 0;
    invuln = 0;
    particles = []; shockwaves = []; floaters = [];
    syncMusicZone();
    pv.x = w.px; pv.y = w.py;
    syncBlockVis(r, true);
    staticKey = '';
    S.tone(300, 0.08, 'triangle', 0.04);
    hud();
    if (mode === 'main') scheduleSave();
  }

  function doReset() {
    if (!running) return;
    hideToast();
    hist = [];
    inputQueue = [];
    levelDoneLock = false;
    L.resetRoom(w);
    pv.x = w.px; pv.y = w.py;
    syncBlockVis(w.rooms[w.cur], true);
    staticKey = '';
    S.tone(240, 0.14, 'triangle', 0.05);
    toast('Level zurückgesetzt ↺', 1100);
    hud();
    if (mode === 'main') scheduleSave();
  }

  /* ---------- Level-Wechsel & Start ---------- */
  function captureSlideBuffer(dx, dy) {
    slideCtx.clearRect(0, 0, slideBuf.width, slideBuf.height);
    slideCtx.drawImage(cv, 0, 0);
    slideAnim = { start: performance.now(), dur: 240, dx, dy };
  }

  function jumpToLevel(levelId, slideDir = null) {
    if (!mainWorld) return;
    S.ensure();
    if (slideDir) {
      const d = L.DIRS[slideDir] || [1, 0];
      captureSlideBuffer(d[0], d[1]);
    }
    mode = 'main';
    w = mainWorld;
    levelDoneLock = false;
    const res = L.selectLevel(mainWorld, levelId, false);
    if (!res.moved) return;
    const r = mainWorld.rooms[levelId];
    const prevChapter = lastShownChapter;
    selectedChapter = r.chapter || 1;
    pv.x = w.px; pv.y = w.py;
    syncBlockVis(r, true);
    staticKey = '';
    hist = [];
    inputQueue = [];
    particles = [];
    shockwaves = [];
    floaters = [];
    invuln = 0;
    running = true;
    hideToast();
    document.querySelectorAll('.ov').forEach(o => o.classList.remove('on'));
    S.play('teleport');
    S.startMusic();
    syncMusicZone();
    spawnParticles(w.px, w.py, '#67e8f9', 18, 95, 0.45, 3);
    spawnShockwave(w.px, w.py, '#67e8f9', 6, 30, 320);
    banner((r.def.isBoss ? '👑 ' : '') + 'Lvl ' + r.num + ' · ' + r.name);
    if (r.chapter && r.chapter !== prevChapter) showChapterSplash(r.chapter);
    hud();
    scheduleSave();
  }

  function initNewMainWorld() {
    mainWorld = L.createWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y);
    selectedChapter = 1;
    mode = 'main';
    w = mainWorld;
    levelDoneLock = false;
    pv.x = w.px; pv.y = w.py;
    syncBlockVis(w.rooms[w.cur], true);
    staticKey = '';
    hist = []; inputQueue = []; particles = []; shockwaves = []; floaters = []; invuln = 0;
    hideToast();
    document.querySelectorAll('.ov').forEach(o => o.classList.remove('on'));
    running = true;
    S.startMusic();
    syncMusicZone();
    hud();
    banner('Lvl 1 · ' + w.rooms[w.cur].name);
    showChapterSplash(1, true);
    scheduleSave();
  }

  function resumeSavedGame() {
    const saved = loadJSON(SAVE_KEY, null);
    if (!saved || !saved.world) return initNewMainWorld();
    const restored = L.deserializeWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y, saved.world);
    if (!restored) return initNewMainWorld();
    mainWorld = restored;
    mode = 'main';
    w = mainWorld;
    const r = w.rooms[w.cur];
    selectedChapter = (r && r.chapter) || 1;
    levelDoneLock = false;
    pv.x = w.px; pv.y = w.py;
    syncBlockVis(r, true);
    staticKey = '';
    hist = []; inputQueue = []; particles = []; shockwaves = []; floaters = []; invuln = 0;
    hideToast();
    document.querySelectorAll('.ov').forEach(o => o.classList.remove('on'));
    running = true;
    S.startMusic();
    syncMusicZone();
    hud();
    banner('Lvl ' + r.num + ' · ' + r.name);
    showChapterSplash(selectedChapter, true);
  }

  function startDailyMode() {
    S.ensure();
    const today = D.getTodayKey();
    dailyDef = D.generateDailyRoom(L, today);
    dailyWorld = L.createWorld([dailyDef], dailyDef.id, dailyDef.spawn.x, dailyDef.spawn.y);
    dailyWorld.sword = true;
    mode = 'daily';
    w = dailyWorld;
    levelDoneLock = false;
    pv.x = w.px; pv.y = w.py;
    syncBlockVis(w.rooms[w.cur], true);
    staticKey = '';
    hist = []; inputQueue = []; particles = []; shockwaves = []; floaters = []; invuln = 0;
    hideToast();
    document.querySelectorAll('.ov').forEach(o => o.classList.remove('on'));
    running = true;
    S.startMusic();
    syncMusicZone();
    hud();
    banner('📅 ' + dailyDef.name);
  }

  function exitDailyToMain() {
    if (!mainWorld) {
      const saved = loadJSON(SAVE_KEY, null);
      mainWorld = (saved && saved.world && L.deserializeWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y, saved.world))
        || L.createWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y);
    }
    mode = 'main';
    w = mainWorld;
    levelDoneLock = false;
    pv.x = w.px; pv.y = w.py;
    syncBlockVis(w.rooms[w.cur], true);
    staticKey = '';
    hist = []; inputQueue = []; particles = []; shockwaves = []; floaters = [];
    document.querySelectorAll('.ov').forEach(o => o.classList.remove('on'));
    running = true;
    S.startMusic();
    syncMusicZone();
    hud();
    const r = w.rooms[w.cur];
    banner('Lvl ' + r.num + ' · ' + r.name);
  }

  function refreshIntroBanners() {
    const saved = loadJSON(SAVE_KEY, null);
    const box = $('save-box'), rbtn = $('resume-btn');
    if (saved && saved.world) {
      const temp = L.deserializeWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y, saved.world);
      if (temp) {
        const curR = temp.rooms[temp.cur];
        const cleared = L.countCleared(temp);
        const stars = L.countTotalStars(temp);
        box.style.display = 'block';
        rbtn.style.display = 'inline-flex';
        box.textContent = 'Spielstand: Lvl ' + curR.num + ' (' + curR.name + ') · ✓ ' +
          cleared + '/' + TOTAL_LEVELS + ' · ★ ' + stars + '/' + TOTAL_STARS;
      } else {
        box.style.display = 'none'; rbtn.style.display = 'none';
      }
    } else {
      box.style.display = 'none'; rbtn.style.display = 'none';
    }
    const today = D.getTodayKey();
    const doneToday = !!dailyState.completed[today];
    $('intro-daily-info').textContent = '📅 Tages-Rätsel (' + today + '): ' +
      (doneToday ? 'Heute gemeistert ✓ · ' : 'Neu verfügbar! · ') +
      'Serie: 🔥 ' + (dailyState.streak || 0);
  }

  /* ---------- Level-Sieg & Tages-Sieg ---------- */
  function completeDaily() {
    running = false;
    const today = dailyDef.dateKey;
    const r = dailyWorld.rooms[dailyDef.id];
    const stars = L.calcStars(r, (dailyWorld.roomHints && dailyWorld.roomHints[r.id]) || 0);
    const prev = dailyState.completed[today];
    if (!prev) {
      const yest = new Date(); yest.setDate(yest.getDate() - 1);
      const yKey = D.getTodayKey(yest);
      dailyState.streak = (dailyState.lastDate === yKey) ? (dailyState.streak || 0) + 1 : 1;
      dailyState.lastDate = today;
      dailyState.completed[today] = { steps: r.steps, timeMs: dailyWorld.elapsedMs, stars };
    } else if (r.steps < prev.steps) {
      dailyState.completed[today] = { steps: r.steps, timeMs: dailyWorld.elapsedMs, stars: Math.max(stars, prev.stars || 1) };
    }
    saveJSON(DAILY_KEY, dailyState);
    $('daily-win-banner').textContent = starStr(stars) + ' · Serie: 🔥 ' + dailyState.streak + ' Tage';
    $('daily-win-txt').textContent = dailyDef.name + ' in ' + r.steps + ' Zügen (Par ' + dailyDef.par + ') und ' + formatTime(dailyWorld.elapsedMs) + ' gelöst!';
    $('daily-win').classList.add('on');
    hud();
  }

  function showLevelClearModal(r) {
    running = false;
    const nextNum = r.num + 1;
    const nextDef = WD.rooms.find(d => d.num === nextNum);
    const ch = CHAPTERS.find(c => c.id === r.chapter) || CHAPTERS[0];

    if (r.def.final || !nextDef) {
      // LEVEL 100 GRAND VICTORY!
      const totalStars = L.countTotalStars(mainWorld);
      const cleared = L.countCleared(mainWorld);
      $('win-record').textContent = '★ ' + totalStars + '/' + TOTAL_STARS + ' Sterne · 🏺 ' + (mainWorld.relics || 0) + '/' + TOTAL_RELICS + ' Relikte';
      $('win-txt').textContent = 'Du hast alle ' + cleared + ' Level gemeistert, den Großen Kristallwächter besiegt und den Tempelkristall in ' + formatTime(mainWorld.elapsedMs) + ' geborgen!';
      $('win').classList.add('on');
      saveGameNow();
      return;
    }

    $('lc-icon').textContent = r.def.isBoss ? '👑' : ch.icon;
    $('lc-title').textContent = r.def.isBoss ? 'Kapitel ' + r.chapter + ' gemeistert!' : 'Level ' + r.num + ' gelöst!';
    $('lc-stars').textContent = starStr(r.stars);
    $('lc-meta').textContent = 'Züge: ' + r.steps + ' (Par ' + (r.par || 36) + ') · ★ ' + L.countTotalStars(mainWorld) + '/' + TOTAL_STARS;
    const nextCh = CHAPTERS.find(c => c.id === nextDef.chapter) || ch;
    $('lc-sub').textContent = nextDef.chapter !== r.chapter
      ? 'Neues Kapitel freigeschaltet: ' + nextCh.icon + ' Kap. ' + nextCh.id + ' – ' + nextCh.name + '!'
      : 'Nächstes Level: ' + (nextDef.isBoss ? '👑 ' : '') + 'Lvl ' + nextDef.num + ' · ' + nextDef.name;
    $('lc-next-btn').textContent = '▶ Level ' + nextDef.num + ': ' + nextDef.name;
    $('lc-next-btn').dataset.nextId = nextDef.id;
    $('lvl-clear').classList.add('on');
    saveGameNow();
  }

  /* ---------- Spiel-Events verarbeiten ---------- */
  function handleEvents(res) {
    const ev = res.events || [];
    if (ev.includes('push')) { S.play('push'); if (res.pushedPos) spawnParticles(res.pushedPos.x, res.pushedPos.y, '#d6c6b0', 7, 44, 0.32, 2.5); }
    if (ev.includes('slide')) { S.play('slide'); if (res.pushedPos) spawnParticles(res.pushedPos.x, res.pushedPos.y, '#a5f3fc', 12, 60, 0.36, 2.5); }
    if (ev.includes('ice')) { S.play('ice'); spawnParticles(w.px, w.py, '#bae6fd', 6, 40, 0.3, 2.2); }
    if (ev.includes('arrow')) { S.play('arrow'); spawnDirectionalBurst(w.px, w.py, w.face, '#34d399'); }
    if (ev.includes('arrow_block')) { S.play('arrow_block'); triggerShake(2, 90); toast('Einbahn-Pfeil blockiert diese Richtung!', 1100); }
    if (ev.includes('splash')) {
      S.play('splash');
      if (res.splashPos) {
        spawnParticles(res.splashPos.x, res.splashPos.y, '#38bdf8', 18, 90, 0.55, 3.5);
        spawnShockwave(res.splashPos.x, res.splashPos.y, '#38bdf8', 5, 28, 320);
      }
      toast('Steinbrücke entstanden!', 1200);
    }
    if (ev.includes('gate')) {
      S.play('gate');
      triggerShake(4, 240);
      if (!prefs.reducedMotion) { flash = performance.now() + 200; flashCol = '#f6c45333'; }
      spawnShockwave(w.px, w.py, '#f6c453', 8, 52, 420);
      toast('✨ Das Kristall-Tor öffnet sich!', 1500);
    }
    if (ev.includes('key')) {
      S.play('key');
      if (res.collected) {
        spawnParticles(res.collected.x, res.collected.y, '#fde047', 16, 85, 0.5, 3);
        spawnFloater(res.collected.x, res.collected.y, '+1 🔑', '#fde047');
      }
      toast('🔑 Schlüssel gefunden!', 1300);
    }
    if (ev.includes('bomb_pick')) {
      S.play('bomb_pick');
      if (res.collected) {
        spawnParticles(res.collected.x, res.collected.y, '#fb923c', 16, 85, 0.5, 3);
        spawnFloater(res.collected.x, res.collected.y, '+1 💣', '#fb923c');
      }
      toast('💣 Bombe eingesammelt! Tippe neben einer Riss-Wand zum Sprengen.', 1700);
    }
    if (ev.includes('bomb')) {
      S.play('bomb');
      triggerShake(7, 320);
      triggerHitstop(60);
      if (!prefs.reducedMotion) { flash = performance.now() + 200; flashCol = '#fb923c44'; }
      if (res.blastPos) {
        spawnParticles(res.blastPos.x, res.blastPos.y, '#fb923c', 26, 135, 0.55, 4);
        spawnParticles(res.blastPos.x, res.blastPos.y, '#fef08a', 14, 95, 0.4, 3);
        spawnShockwave(res.blastPos.x, res.blastPos.y, '#fb923c', 6, 48, 360);
        spawnFloater(res.blastPos.x, res.blastPos.y, '💥', '#fef08a');
      }
      toast('💥 Riss-Wand gesprengt!', 1200);
    }
    if (ev.includes('need_bomb')) {
      S.play('need_bomb');
      triggerShake(3, 120);
      toast('🔒 Riss-Wand! Sammle zuerst eine Bombe 💣 ein.', 1500);
    }
    if (ev.includes('relic')) {
      S.play('relic');
      if (!prefs.reducedMotion) { flash = performance.now() + 260; flashCol = '#f6c45344'; }
      if (res.collected) {
        spawnParticles(res.collected.x, res.collected.y, '#fde047', 26, 110, 0.65, 3.6);
        spawnShockwave(res.collected.x, res.collected.y, '#fde047', 6, 46, 440);
        spawnFloater(res.collected.x, res.collected.y, '🏺 Relikt!', '#fde047');
      }
      toast('🏺 Geheimes Kapitel-Relikt gefunden! (' + (w.relics || 0) + '/' + TOTAL_RELICS + ')', 2100);
    }
    if (ev.includes('door')) {
      S.play('door');
      if (res.doorPos) spawnParticles(res.doorPos.x, res.doorPos.y, '#f6c453', 14, 75, 0.45, 3);
      toast('Tür aufgeschlossen!', 1100);
    }
    if (ev.includes('locked')) { S.play('locked'); triggerShake(3, 140); toast('Verschlossen — du brauchst einen Schlüssel 🔑!', 1400); }
    if (ev.includes('stuck')) S.play('stuck');
    if (ev.includes('sword')) {
      S.play('sword');
      if (res.collected) {
        spawnParticles(res.collected.x, res.collected.y, '#e2e8f0', 18, 95, 0.5, 3);
        spawnFloater(res.collected.x, res.collected.y, '⚔ Schwert!', '#e2e8f0');
      }
      toast('⚔ Tempelschwert erhalten! Tippe zum Angreifen.', 1900);
    }
    if (ev.includes('gem')) {
      S.play('gem');
      if (res.collected) {
        spawnParticles(res.collected.x, res.collected.y, '#67e8f9', 14, 80, 0.45, 3);
        spawnFloater(res.collected.x, res.collected.y, '💎', '#67e8f9');
      }
    }
    if (ev.includes('crumble')) { S.play('crumble'); if (res.crumbled) spawnParticles(res.crumbled.x, res.crumbled.y, '#948675', 8, 50, 0.38, 2.6); }
    if (ev.includes('mirror')) {
      S.play('mirror');
      if (res.target) {
        spawnParticles(res.target.x, res.target.y, '#fde047', 12, 70, 0.35, 2.6);
        spawnShockwave(res.target.x, res.target.y, '#fde047', 5, 22, 240);
      }
    }
    if (ev.includes('teleport')) {
      S.play('teleport');
      if (res.teleportFrom) {
        spawnParticles(res.teleportFrom.x, res.teleportFrom.y, '#c084fc', 16, 85, 0.45, 3);
        spawnShockwave(res.teleportFrom.x, res.teleportFrom.y, '#c084fc', 6, 30, 300);
      }
      if (res.teleportTo) {
        spawnParticles(res.teleportTo.x, res.teleportTo.y, '#67e8f9', 20, 95, 0.5, 3.2);
        spawnShockwave(res.teleportTo.x, res.teleportTo.y, '#67e8f9', 6, 32, 320);
      }
      if (!prefs.reducedMotion) { flash = performance.now() + 140; flashCol = '#c084fc30'; }
    }
    if (ev.includes('switch')) {
      S.play('switch');
      if (res.target) spawnParticles(res.target.x, res.target.y, w.rooms[w.cur].toggle ? '#ff5c5c' : '#4aa3ff', 14, 80, 0.45, 3);
      toast(w.rooms[w.cur].toggle ? '🔴 Rote Barrieren offen' : '🔵 Blaue Barrieren offen', 1100);
    }
    if (ev.includes('blocked_switch')) {
      S.play('blocked_switch');
      triggerShake(3, 140);
      toast(res.blockReason === 'player' ? 'Tritt erst von der Barriere herunter!' : 'Ein Steinblock blockiert die Barriere!', 1500);
    }
    if (ev.includes('read')) { S.play('read'); toast('📜 ' + res.text, 0, true); }
    if (ev.includes('ding')) {
      S.play('ding');
      if (res.target) spawnParticles(res.target.x, res.target.y, COL[res.sw] || '#fff', 14, 75, 0.45, 3);
      if (!ev.includes('gate') && res.progress) toast('Element ' + res.progress + '/4 richtig!', 1000);
    }
    if (ev.includes('buzz')) { S.play('buzz'); triggerShake(4, 180); toast('Falsche Reihenfolge — nochmal von vorn!', 1400); }
    if (ev.includes('slash')) { S.play('slash'); slashUntil = performance.now() + 155; }
    if (ev.includes('kill')) {
      S.play('kill');
      triggerHitstop(45);
      if (res.killedPos) {
        spawnParticles(res.killedPos.x, res.killedPos.y, '#f87171', 18, 100, 0.5, 3.2);
        spawnShockwave(res.killedPos.x, res.killedPos.y, '#f87171', 5, 28, 280);
      }
    }
    if (ev.includes('boss_warn')) S.play('boss_warn');
    if (ev.includes('boss_strike')) { S.play('boss_strike'); triggerShake(4, 150); }
    if (ev.includes('boss_shield_break')) {
      S.play('boss_shield_break');
      triggerShake(5, 220);
      triggerHitstop(55);
      if (!prefs.reducedMotion) { flash = performance.now() + 180; flashCol = '#fde04733'; }
      if (res.bossPos) {
        spawnParticles(res.bossPos.x, res.bossPos.y, '#fde047', 24, 110, 0.55, 3.5);
        spawnShockwave(res.bossPos.x, res.bossPos.y, '#fde047', 8, 52, 380);
        spawnFloater(res.bossPos.x, res.bossPos.y, '⚡ Schild gebrochen!', '#fde047');
      }
      toast('⚡ Schild gebrochen! Schlag zu oder halte das Licht!', 1700);
    }
    if (ev.includes('boss_shield_up')) { S.play('boss_shield_up'); toast('🛡️ Schild wieder aktiv — nutze die Spiegel!', 1400); }
    if (ev.includes('boss_immune')) { S.play('boss_immune'); triggerShake(3, 120); toast('🛡️ Immun! Lenke zuerst das Spiegel-Licht auf den Boss!', 1700); }
    if (ev.includes('boss_hit')) {
      S.play('boss_hit');
      triggerShake(6, 260);
      triggerHitstop(65);
      if (!prefs.reducedMotion) { flash = performance.now() + 200; flashCol = '#67e8f944'; }
      if (res.bossPos) {
        spawnParticles(res.bossPos.x, res.bossPos.y, '#67e8f9', 26, 120, 0.6, 3.6);
        spawnShockwave(res.bossPos.x, res.bossPos.y, '#67e8f9', 8, 56, 400);
        spawnFloater(res.bossPos.x, res.bossPos.y, '💥 Treffer!', '#67e8f9');
      }
      if (!ev.includes('boss_defeat')) toast('💥 Boss getroffen! Nächste Phase!', 1500);
    }
    if (ev.includes('boss_defeat')) {
      S.play('boss_defeat');
      triggerShake(9, 450);
      triggerHitstop(85);
      if (!prefs.reducedMotion) { flash = performance.now() + 340; flashCol = '#fde04755'; }
      if (res.bossPos) {
        spawnParticles(res.bossPos.x, res.bossPos.y, '#67e8f9', 36, 150, 0.85, 4);
        spawnParticles(res.bossPos.x, res.bossPos.y, '#fde047', 26, 125, 0.75, 3.4);
        spawnShockwave(res.bossPos.x, res.bossPos.y, '#fde047', 10, 74, 520);
        spawnFloater(res.bossPos.x, res.bossPos.y, '👑 Besiegt!', '#fde047');
      }
      toast('👑 Kapitel-Boss besiegt! Hol dir den Kristall oben!', 2200);
      syncMusicZone();
    }
    if (ev.includes('level_clear') && !levelDoneLock) {
      levelDoneLock = true;
      S.play(w.rooms[w.cur].def.final ? 'crystal' : 'level_clear');
      spawnParticles(w.px, w.py, '#67e8f9', 32, 140, 0.8, 3.8);
      spawnParticles(w.px, w.py, '#fde047', 22, 110, 0.7, 3.2);
      spawnShockwave(w.px, w.py, '#67e8f9', 8, 62, 460);
      const curRoom = w.rooms[w.cur], finishedWorld = w;
      setTimeout(() => {
        if (w !== finishedWorld || w.cur !== curRoom.id || !levelDoneLock) return;
        if (mode === 'daily') completeDaily();
        else showLevelClearModal(curRoom);
      }, 420);
    }
  }

  function stepMove(dir) {
    if (!running || dialog || levelDoneLock || performance.now() < lockUntil) return;
    const before = window.CrystalRewind.capture(w);
    const res = L.move(w, dir);
    remember(before);
    if (res.teleportTo) { pv.x = w.px; pv.y = w.py; }
    handleEvents(res);
    hud();
    if (res.moved && mode === 'main') scheduleSave();
  }

  function doAction(smart = true) {
    if (!running || levelDoneLock) return;
    if (dialog) { hideToast(); return; }
    const before = window.CrystalRewind.capture(w);
    const res = L.action(w, smart);
    remember(before);
    handleEvents(res);
    hud();
    if (mode === 'main') scheduleSave();
  }

  function hurt() {
    if (performance.now() < invuln || !running || levelDoneLock) return;
    S.play('hit');
    triggerShake(6, 260);
    flash = performance.now() + 260; flashCol = '#f8717148';
    spawnParticles(w.px, w.py, '#f87171', 16, 95, 0.48, 3.2);
    w.hearts--;
    invuln = performance.now() + 1150;
    if (w.hearts <= 0) {
      w.hearts = 3;
      const r = w.rooms[w.cur];
      const sp = r.def.spawn || { x: 5, y: 13 };
      w.px = sp.x; w.py = sp.y; pv.x = w.px; pv.y = w.py;
      toast('Erwischt — zurück zum Startpunkt!', 1500);
    }
    hud();
    if (mode === 'main') scheduleSave();
  }

  /* ---------- Tipps & Overlays ---------- */
  function revealNextHint() {
    if (!w) return;
    const r = w.rooms[w.cur];
    const hints = r.hints || [];
    w.roomHints = w.roomHints || {};
    const cur = w.roomHints[r.id] || 0;
    if (cur < hints.length) {
      w.roomHints[r.id] = cur + 1;
      w.hintsUsed = (w.hintsUsed || 0) + 1;
      S.play('read');
      renderHints();
      if (mode === 'main') scheduleSave();
    } else {
      toast('Alle Tipps für dieses Level sind bereits sichtbar.', 1300);
    }
  }

  function openMapModal() {
    S.ensure();
    if (mainWorld) selectedChapter = (mainWorld.rooms[mainWorld.cur] && mainWorld.rooms[mainWorld.cur].chapter) || selectedChapter;
    renderAllChapterMaps();
    $('map-ov').classList.add('on');
  }
  function openHintModal() {
    S.ensure();
    renderHints();
    $('hint-ov').classList.add('on');
  }
  function openMenuModal() {
    S.ensure();
    if (mainWorld) {
      $('menu-progress').textContent = '✓ ' + L.countCleared(mainWorld) + '/' + TOTAL_LEVELS +
        ' Level · ★ ' + L.countTotalStars(mainWorld) + '/' + TOTAL_STARS +
        ' · 🏺 ' + (mainWorld.relics || 0) + '/' + TOTAL_RELICS;
    }
    syncAudioUI();
    $('menu-ov').classList.add('on');
  }
  function openJournal() {
    S.ensure();
    const list = $('jlist');
    list.innerHTML = (w && w.journal.length)
      ? w.journal.map(t => '<div class="clue">' + t + '</div>').join('')
      : '<p style="text-align:center;color:#98a4cc">Noch keine Steintafeln gelesen. Tippe im Spiel auf eine Steintafel, um ihre Inschrift zu speichern.</p>';
    $('jour').classList.add('on');
  }
  function openStatsModal() {
    S.ensure();
    const today = D.getTodayKey();
    const doneToday = dailyState.completed[today];
    $('stats-best').textContent = mainWorld
      ? '✓ ' + L.countCleared(mainWorld) + '/100 Level · ★ ' + L.countTotalStars(mainWorld) + '/300 · 🏺 ' + (mainWorld.relics || 0) + '/10'
      : 'Noch kein Spielstand.';
    $('stats-daily-chip').textContent = '📅 Tages-Rätsel (' + today + '): ' +
      (doneToday ? ('Gelöst in ' + doneToday.steps + ' Zügen (' + starStr(doneToday.stars) + ') · ') : 'Noch offen · ') +
      'Serie: 🔥 ' + (dailyState.streak || 0);
    const tbl = $('stats-table');
    let html = '<thead><tr><th>Kapitel</th><th class="num">Level</th><th class="num">Sterne</th></tr></thead><tbody>';
    CHAPTERS.forEach(ch => {
      const chRooms = WD.rooms.filter(d => d.chapter === ch.id);
      const clr = mainWorld ? chRooms.filter(d => mainWorld.rooms[d.id] && mainWorld.rooms[d.id].cleared).length : 0;
      const st = mainWorld ? chRooms.reduce((a, d) => a + ((mainWorld.rooms[d.id] && mainWorld.rooms[d.id].stars) || 0), 0) : 0;
      html += '<tr><td>' + ch.icon + ' ' + ch.id + '. ' + ch.name + '</td>' +
        '<td class="num">' + clr + '/10</td>' +
        '<td class="num star-str">★ ' + st + '/30</td></tr>';
    });
    html += '</tbody>';
    tbl.innerHTML = html;
    $('stats-ov').classList.add('on');
  }

  /* ---------- Optionen, Barrierefreiheit & Spielstand-Transfer ---------- */
  function encodeSaveCode(worldObj) {
    const json = JSON.stringify({ world: L.serializeWorld(worldObj), daily: dailyState });
    const bytes = new TextEncoder().encode(json);
    let bin = '';
    for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
    return 'CB01-' + btoa(bin);
  }
  function decodeSaveCode(raw) {
    const cleaned = (raw || '').trim().replace(/\s+/g, '');
    if (!/^(CB01|TDK4)-/.test(cleaned)) return null;
    try {
      const bin = atob(cleaned.slice(5));
      const bytes = new Uint8Array(bin.length);
      for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
      const parsed = JSON.parse(new TextDecoder().decode(bytes));
      if (!parsed || !parsed.world) return null;
      const restored = L.deserializeWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y, parsed.world);
      if (!restored) return null;
      return { world: restored, daily: parsed.daily || null };
    } catch (e) {
      return null;
    }
  }

  function syncSettingsUI() {
    ['fine', 'medium', 'wide'].forEach(k => {
      const el = $('sens-' + k);
      if (el) el.classList.toggle('active', prefs.swipeSens === k);
    });
    const cb = $('opt-colorblind');
    cb.textContent = '👁️ Farbenblind-Symbole: ' + (prefs.colorblind ? 'An' : 'Aus');
    cb.classList.toggle('toggled', !!prefs.colorblind);
    const rm = $('opt-reduced-motion');
    rm.textContent = '✨ Reduzierte Effekte: ' + (prefs.reducedMotion ? 'An' : 'Aus');
    rm.classList.toggle('toggled', !!prefs.reducedMotion);
  }

  function openSettingsModal() {
    S.ensure();
    syncSettingsUI();
    $('transfer-status').textContent = '';
    $('transfer-status').className = 'transfer-status';
    $('settings-ov').classList.add('on');
  }

  /* ---------- Eingaben: Tastatur + Vollbild-Daumensteuerung (mit Input-Buffering!) ---------- */
  const KM = {
    ArrowUp: 'up', KeyW: 'up', ArrowDown: 'down', KeyS: 'down',
    ArrowLeft: 'left', KeyA: 'left', ArrowRight: 'right', KeyD: 'right'
  };
  const held = [];
  window.addEventListener('keydown', e => {
    if (document.activeElement && (document.activeElement.tagName === 'TEXTAREA' || document.activeElement.tagName === 'INPUT')) {
      if (e.code === 'Escape') document.activeElement.blur();
      return;
    }
    const anyModal = document.querySelector('.ov.on');
    if (anyModal) {
      if (e.code === 'Escape' && !$('intro').classList.contains('on')) {
        anyModal.classList.remove('on');
      } else if ((e.code === 'Enter' || e.code === 'Space') && $('lvl-clear').classList.contains('on')) {
        e.preventDefault();
        const nextId = $('lc-next-btn').dataset.nextId;
        if (nextId) jumpToLevel(nextId, 'right');
      }
      return;
    }
    if (KM[e.code]) {
      e.preventDefault(); S.ensure();
      const d = KM[e.code];
      if (!held.includes(d)) { held.push(d); enqueueDir(d); }
      src.key = held[held.length - 1];
    } else if (e.code === 'Space' || e.code === 'KeyE' || e.code === 'Enter') {
      e.preventDefault(); S.ensure(); doAction();
    } else if (e.code === 'KeyZ' || e.code === 'Backspace') { e.preventDefault(); undo(); }
    else if (e.code === 'KeyR') { e.preventDefault(); doReset(); }
    else if (e.code === 'KeyH') { e.preventDefault(); revealNextHint(); }
    else if (e.code === 'KeyN') { e.preventDefault(); openJournal(); }
    else if (e.code === 'KeyM') { e.preventDefault(); toggleSfxMute(); }
    else if (e.code === 'KeyK') { e.preventDefault(); toggleMusicMute(); }
  });
  window.addEventListener('keyup', e => {
    const d = KM[e.code];
    if (d) { const i = held.indexOf(d); if (i > -1) held.splice(i, 1); src.key = held[held.length - 1] || null; }
  });

  // Vollbild-Daumensteuerung direkt auf dem gesamten Stage-Bereich mit anpassbarer Empfindlichkeit & Input-Buffer
  let sw = null;
  stage.addEventListener('pointerdown', e => {
    if (e.target.closest('button') || e.target.closest('#toast.dialog')) return;
    e.preventDefault();
    S.ensure();
    try { stage.setPointerCapture(e.pointerId); } catch (err) {}
    sw = { x: e.clientX, y: e.clientY, t: performance.now(), moved: false };
  });

  stage.addEventListener('pointermove', e => {
    if (!sw) return;
    const dx = e.clientX - sw.x, dy = e.clientY - sw.y;
    const len = Math.hypot(dx, dy);
    const thresh = swipeThreshold();
    if (len > thresh) {
      sw.moved = true;
      const d = Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
      if (d !== src.swipe) {
        enqueueDir(d);
        tapFx = { x: w.px, y: w.py, t: performance.now(), dir: d };
      }
      src.swipe = d;
      const anchor = Math.max(22, thresh + 14);
      if (len > anchor + 18) { sw.x = e.clientX - dx / len * anchor; sw.y = e.clientY - dy / len * anchor; }
    }
  });

  stage.addEventListener('pointerup', e => {
    if (sw && !sw.moved && performance.now() - sw.t < 340) {
      if (dialog) {
        hideToast();
      } else if (running && !levelDoneLock) {
        const rect = cv.getBoundingClientRect();
        const tx = Math.floor((e.clientX - rect.left) / rect.width * W);
        const ty = Math.floor((e.clientY - rect.top) / rect.height * H);
        tapFx = { x: Math.max(0, Math.min(W - 1, tx)), y: Math.max(0, Math.min(H - 1, ty)), t: performance.now(), dir: null };
        const ddx = tx - w.px, ddy = ty - w.py;
        if (Math.abs(ddx) + Math.abs(ddy) === 1 && L.inB(tx, ty)) {
          const dir = ddx === 1 ? 'right' : ddx === -1 ? 'left' : ddy === 1 ? 'down' : 'up';
          const r = w.rooms[w.cur];
          const ch = r.tiles[ty][tx];
          if (ch === 'm' || ch === 't' || ch === '/' || ch === '\\' || ch === 'X' || '1234'.includes(ch) || (w.sword && L.enemyAt(r, tx, ty)) || L.bossOccupies(r, tx, ty)) {
            w.face = dir;
            doAction(false);
          } else {
            enqueueDir(dir);
          }
        } else {
          doAction(true);
        }
      }
    }
    sw = null; src.swipe = null;
  });
  stage.addEventListener('pointercancel', () => { sw = null; src.swipe = null; });

  $('toast').addEventListener('click', () => { if (dialog) hideToast(); });

  // Mobile Top-Bar Buttons
  $('m-undo-btn').addEventListener('click', () => { S.ensure(); undo(); });
  $('m-reset-btn').addEventListener('click', () => { S.ensure(); doReset(); });
  $('m-map-btn').addEventListener('click', openMapModal);
  $('m-lvl-chip').addEventListener('click', openMapModal);
  $('m-hint-btn').addEventListener('click', openHintModal);
  $('m-menu-btn').addEventListener('click', openMenuModal);
  $('m-exit-daily').addEventListener('click', exitDailyToMain);

  // Mobile Menü Buttons
  $('m-music-btn').addEventListener('click', toggleMusicMute);
  $('m-mute-btn').addEventListener('click', toggleSfxMute);
  $('m-jour-btn').addEventListener('click', () => { $('menu-ov').classList.remove('on'); openJournal(); });
  $('m-stats-btn').addEventListener('click', () => { $('menu-ov').classList.remove('on'); openStatsModal(); });
  $('m-daily-btn').addEventListener('click', () => { $('menu-ov').classList.remove('on'); startDailyMode(); });
  $('m-settings-btn').addEventListener('click', () => { $('menu-ov').classList.remove('on'); openSettingsModal(); });
  $('m-new-btn').addEventListener('click', () => {
    if (confirm('Neues Abenteuer ab Level 1 starten? Dein aktueller Fortschritt wird überschrieben.')) {
      clearSavedGame();
      initNewMainWorld();
    }
  });
  $('menu-close').addEventListener('click', () => $('menu-ov').classList.remove('on'));

  // Optionen, Barrierefreiheit & Spielstand-Transfer Buttons
  ['fine', 'medium', 'wide'].forEach(k => {
    $('sens-' + k).addEventListener('click', () => {
      prefs.swipeSens = k;
      savePrefs();
      syncSettingsUI();
      S.tone(540, 0.06, 'triangle', 0.035);
    });
  });
  $('opt-colorblind').addEventListener('click', () => {
    prefs.colorblind = !prefs.colorblind;
    staticKey = '';
    savePrefs();
    syncSettingsUI();
    S.tone(prefs.colorblind ? 660 : 420, 0.07, 'triangle', 0.04);
  });
  $('opt-reduced-motion').addEventListener('click', () => {
    prefs.reducedMotion = !prefs.reducedMotion;
    weatherPool = null;
    savePrefs();
    syncSettingsUI();
    S.tone(prefs.reducedMotion ? 440 : 620, 0.07, 'triangle', 0.04);
  });
  $('btn-export-save').addEventListener('click', async () => {
    if (!mainWorld) return;
    const code = encodeSaveCode(mainWorld);
    $('transfer-code').value = code;
    const st = $('transfer-status');
    try {
      if (navigator.clipboard && navigator.clipboard.writeText) {
        await navigator.clipboard.writeText(code);
        st.textContent = '✓ Spielstand-Code erzeugt & in Zwischenablage kopiert!';
      } else {
        $('transfer-code').select();
        st.textContent = '✓ Code erzeugt — jetzt markieren & kopieren!';
      }
      st.className = 'transfer-status ok';
      S.play('key');
    } catch (e) {
      $('transfer-code').select();
      st.textContent = '✓ Code erzeugt — bitte aus dem Feld kopieren.';
      st.className = 'transfer-status ok';
    }
  });
  $('btn-import-save').addEventListener('click', () => {
    const raw = $('transfer-code').value;
    const decoded = decodeSaveCode(raw);
    const st = $('transfer-status');
    if (!decoded) {
      st.textContent = 'Ungültiger Code. Bitte einen vollständigen Crystalbound- oder Kristalltempel-Code einfügen.';
      st.className = 'transfer-status err';
      S.play('buzz');
      return;
    }
    S.ensure();
    levelDoneLock = false;
    mainWorld = decoded.world;
    if (decoded.daily && typeof decoded.daily === 'object') {
      dailyState = Object.assign({ completed: {}, streak: 0, lastDate: null }, decoded.daily);
      saveJSON(DAILY_KEY, dailyState);
    }
    saveGameNow();
    mode = 'main';
    w = mainWorld;
    const r = w.rooms[w.cur];
    selectedChapter = (r && r.chapter) || 1;
    pv.x = w.px; pv.y = w.py;
    syncBlockVis(r, true);
    staticKey = '';
    hist = []; inputQueue = []; particles = []; shockwaves = []; floaters = [];
    running = true;
    syncMusicZone();
    hud();
    refreshIntroBanners();
    st.textContent = '✓ Spielstand geladen! (' + L.countCleared(mainWorld) + '/100 Level · ★ ' + L.countTotalStars(mainWorld) + ')';
    st.className = 'transfer-status ok';
    S.play('gate');
    if (!$('intro').classList.contains('on')) S.startMusic();
  });
  $('settings-close').addEventListener('click', () => $('settings-ov').classList.remove('on'));

  // Desktop Sidebar Buttons
  $('d-map-expand').addEventListener('click', openMapModal);
  $('d-undo-btn').addEventListener('click', () => { S.ensure(); undo(); });
  $('d-reset-btn').addEventListener('click', () => { S.ensure(); doReset(); });
  $('d-hint-btn').addEventListener('click', () => { S.ensure(); revealNextHint(); });
  $('d-jour-btn').addEventListener('click', openJournal);
  $('d-stats-btn').addEventListener('click', openStatsModal);
  $('d-mute-btn').addEventListener('click', toggleSfxMute);
  $('d-music-btn').addEventListener('click', toggleMusicMute);
  $('d-settings-btn').addEventListener('click', openSettingsModal);
  $('d-daily-btn').addEventListener('click', () => {
    if (mode === 'daily') exitDailyToMain();
    else startDailyMode();
  });
  $('d-restart-btn').addEventListener('click', () => {
    if (confirm('Neues Abenteuer ab Level 1 starten? Dein aktueller Fortschritt wird überschrieben.')) {
      clearSavedGame();
      initNewMainWorld();
    }
  });

  // Modal-Steuerung
  $('jclose').addEventListener('click', () => $('jour').classList.remove('on'));
  $('map-close').addEventListener('click', () => $('map-ov').classList.remove('on'));
  $('hint-close').addEventListener('click', () => $('hint-ov').classList.remove('on'));
  $('hint-more-btn').addEventListener('click', revealNextHint);
  $('stats-close').addEventListener('click', () => $('stats-ov').classList.remove('on'));
  $('stats-daily-btn').addEventListener('click', () => { $('stats-ov').classList.remove('on'); startDailyMode(); });

  $('lc-next-btn').addEventListener('click', () => {
    const nextId = $('lc-next-btn').dataset.nextId;
    if (nextId) jumpToLevel(nextId, 'right');
  });
  $('lc-replay-btn').addEventListener('click', () => {
    $('lvl-clear').classList.remove('on');
    running = true;
    doReset();
  });
  $('lc-map-btn').addEventListener('click', () => {
    $('lvl-clear').classList.remove('on');
    openMapModal();
  });

  $('resume-btn').addEventListener('click', () => { S.ensure(); resumeSavedGame(); });
  $('go').addEventListener('click', () => {
    if (loadJSON(SAVE_KEY,null)?.world && !confirm('Einen neuen Crystalbound-Spielstand beginnen? Dein Originalspiel bleibt unverändert.')) return;
    S.ensure(); clearSavedGame(); initNewMainWorld();
  });
  $('intro-import').addEventListener('click', openSettingsModal);
  $('intro-daily-btn').addEventListener('click', () => { S.ensure(); startDailyMode(); });
  $('again').addEventListener('click', () => { S.ensure(); clearSavedGame(); initNewMainWorld(); });
  $('win-map-btn').addEventListener('click', () => { $('win').classList.remove('on'); openMapModal(); });
  $('daily-back-btn').addEventListener('click', exitDailyToMain);
  $('daily-replay-btn').addEventListener('click', startDailyMode);

  /* ---------- Renderer (Offscreen-Caching + 2.5D + Wetter + 10 Boss-Designs) ---------- */
  function ensureStaticCache(r, theme) {
    const sig = r.id + '|' + cv.width + 'x' + cv.height + '|' + (prefs.colorblind ? 1 : 0) + '|' +
      (r.open ? 1 : 0) + '|' + r.toggle + '|' + r.seq + '|' + r.tiles.map(row => row.join('')).join('');
    if (sig === staticKey) return;
    staticKey = sig;
    const scaleX = staticBuf.width / BASE_W, scaleY = staticBuf.height / BASE_H;
    staticCtx.setTransform(scaleX, 0, 0, scaleY, 0, 0);
    staticCtx.clearRect(0, 0, BASE_W, BASE_H);
    FX.renderStaticRoom(staticCtx, r, TS, theme, !!prefs.colorblind, L);
  }

  function drawCrackedWall(px, py, now) {
    const pulse = 0.65 + 0.35 * Math.sin(now / 260);
    ctx.fillStyle = '#241825';
    ctx.fillRect(px, py, TS, TS);
    ctx.fillStyle = '#472c3a';
    ctx.fillRect(px + 2, py + 2, TS - 4, TS - 4);
    ctx.fillStyle = '#75485a';
    ctx.fillRect(px + 2, py + 2, TS - 4, 4);
    ctx.strokeStyle = 'rgba(251, 146, 60,' + (0.65 + 0.35 * pulse) + ')';
    ctx.lineWidth = 2.2;
    ctx.beginPath();
    ctx.moveTo(px + 6, py + 5); ctx.lineTo(px + 15, py + 14); ctx.lineTo(px + 11, py + 26);
    ctx.moveTo(px + 26, py + 7); ctx.lineTo(px + 15, py + 14); ctx.lineTo(px + 25, py + 25);
    ctx.stroke();
    ctx.strokeStyle = 'rgba(254, 240, 138,' + (0.45 * pulse) + ')';
    ctx.lineWidth = 1;
    ctx.stroke();
  }

  function drawOneWayArrow(px, py, ch, now) {
    ctx.fillStyle = '#1b3544';
    ctx.fillRect(px + 1, py + 1, TS - 2, TS - 2);
    ctx.strokeStyle = 'rgba(52, 211, 153, 0.48)';
    ctx.lineWidth = 1.2;
    ctx.strokeRect(px + 2, py + 2, TS - 4, TS - 4);

    const shift = prefs.reducedMotion ? 0 : (((now / 420) % 1) * 8 - 4);
    ctx.save();
    ctx.translate(px + 16, py + 16);
    const rot = ch === 'n' ? 0 : ch === 'd' ? Math.PI / 2 : ch === 's' ? Math.PI : -Math.PI / 2;
    ctx.rotate(rot);
    for (let k = -1; k <= 0; k++) {
      const yy = k * 9 + 4 - shift;
      const alpha = Math.max(0.28, 1 - Math.abs(yy) / 13);
      ctx.strokeStyle = 'rgba(110, 231, 183,' + alpha + ')';
      ctx.lineWidth = 2.6;
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      ctx.beginPath();
      ctx.moveTo(-7, yy + 4);
      ctx.lineTo(0, yy - 3);
      ctx.lineTo(7, yy + 4);
      ctx.stroke();
    }
    ctx.restore();
  }

  function drawTorchFlame(px, py, x, y, now) {
    const fl = prefs.reducedMotion ? 0 : Math.sin(now / 90 + x * 3 + y * 5) * 1.4;
    ctx.fillStyle = '#5c422c';
    ctx.fillRect(px + 14, py + 14, 4, 12);
    ctx.fillStyle = '#a16207';
    ctx.fillRect(px + 12, py + 13, 8, 3);
    const g = ctx.createRadialGradient(px + 16, py + 10, 1, px + 16, py + 10, 14 + fl);
    g.addColorStop(0, 'rgba(254, 240, 138, 0.95)');
    g.addColorStop(0.45, 'rgba(251, 146, 60, 0.55)');
    g.addColorStop(1, 'rgba(251, 146, 60, 0)');
    ctx.fillStyle = g;
    ctx.beginPath(); ctx.arc(px + 16, py + 10, 14 + fl, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = '#fb923c';
    ctx.beginPath();
    ctx.moveTo(px + 16, py + 3 - fl * 0.5);
    ctx.quadraticCurveTo(px + 21, py + 10, px + 16, py + 14);
    ctx.quadraticCurveTo(px + 11, py + 10, px + 16, py + 3 - fl * 0.5);
    ctx.fill();
    ctx.fillStyle = '#fef9c3';
    ctx.beginPath(); ctx.arc(px + 16, py + 10, 2.6, 0, Math.PI * 2); ctx.fill();
  }

  function drawEmitter(px, py, ch, now) {
    ctx.fillStyle = '#202850'; ctx.fillRect(px + 2, py + 2, TS - 4, TS - 4);
    ctx.strokeStyle = '#fbbf24'; ctx.lineWidth = 2; ctx.strokeRect(px + 3, py + 3, TS - 6, TS - 6);
    const pulse = 0.75 + 0.25 * Math.sin(now / 180);
    ctx.fillStyle = 'rgba(253, 224, 71,' + pulse + ')';
    ctx.beginPath(); ctx.arc(px + 16, py + 16, 6, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = '#fef9c3';
    ctx.beginPath();
    if (ch === '>') { ctx.moveTo(px + 28, py + 16); ctx.lineTo(px + 20, py + 11); ctx.lineTo(px + 20, py + 21); }
    else if (ch === '<') { ctx.moveTo(px + 4, py + 16); ctx.lineTo(px + 12, py + 11); ctx.lineTo(px + 12, py + 21); }
    else if (ch === '^') { ctx.moveTo(px + 16, py + 4); ctx.lineTo(px + 11, py + 12); ctx.lineTo(px + 21, py + 12); }
    else { ctx.moveTo(px + 16, py + 28); ctx.lineTo(px + 11, py + 20); ctx.lineTo(px + 21, py + 20); }
    ctx.closePath(); ctx.fill();
  }

  function drawReceiver(px, py, isLit, now) {
    ctx.fillStyle = isLit ? '#3b2e12' : '#1b2042';
    ctx.beginPath(); ctx.arc(px + 16, py + 16, 12, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = isLit ? '#fde047' : '#56649e';
    ctx.lineWidth = 2; ctx.stroke();
    if (isLit) {
      const g = ctx.createRadialGradient(px + 16, py + 16, 2, px + 16, py + 16, 18);
      g.addColorStop(0, 'rgba(254, 240, 138, 0.95)');
      g.addColorStop(1, 'rgba(251, 191, 36, 0)');
      ctx.fillStyle = g;
      ctx.beginPath(); ctx.arc(px + 16, py + 16, 18, 0, Math.PI * 2); ctx.fill();
    }
    ctx.fillStyle = isLit ? '#fef08a' : '#7a87b8';
    ctx.beginPath();
    for (let i = 0; i < 8; i++) {
      const ang = (i * Math.PI / 4) + (isLit ? now / 500 : 0);
      const rad = i % 2 === 0 ? 8 : 3.8;
      const sx = px + 16 + Math.cos(ang) * rad, sy = py + 16 + Math.sin(ang) * rad;
      if (i === 0) ctx.moveTo(sx, sy); else ctx.lineTo(sx, sy);
    }
    ctx.closePath(); ctx.fill();
  }

  function drawBeams(r, now) {
    if (!r.beams || !r.beams.length) return;
    const pulse = 0.8 + 0.2 * Math.sin(now / 120);
    ctx.save();
    ctx.lineCap = 'round';
    ctx.strokeStyle = 'rgba(251, 191, 36,' + (0.28 * pulse) + ')';
    ctx.lineWidth = 9;
    ctx.beginPath();
    r.beams.forEach(s => { ctx.moveTo((s.x1 + 0.5) * TS, (s.y1 + 0.5) * TS); ctx.lineTo((s.x2 + 0.5) * TS, (s.y2 + 0.5) * TS); });
    ctx.stroke();
    ctx.strokeStyle = '#fde047';
    ctx.lineWidth = 3.5;
    ctx.stroke();
    ctx.strokeStyle = '#ffffff';
    ctx.lineWidth = 1.4;
    ctx.stroke();
    ctx.restore();
  }

  function drawScene(r, now, dt) {
    const theme = THEMES[r.theme] || THEMES.stone;

    // 1. Statische 2.5D-Raumschicht aus dem Offscreen-Cache blitten (1 Draw-Call!)
    ensureStaticCache(r, theme);
    ctx.drawImage(staticBuf, 0, 0, BASE_W, BASE_H);

    // 2. Nur animierte Kachel-Overlays zeichnen
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const t = r.tiles[y][x], px = x * TS, py = y * TS;
        if (t === 'F') {
          drawTorchFlame(px, py, x, y, now);
        } else if (t === 'X') {
          drawCrackedWall(px, py, now);
        } else if (L.ARROW_DIR[t]) {
          drawOneWayArrow(px, py, t, now);
        } else if (t === '~') {
          const wave = Math.sin(now / 380 + x * 0.9 + y * 0.6) * 2.4;
          ctx.strokeStyle = 'rgba(125,211,252,0.44)'; ctx.lineWidth = 2;
          ctx.beginPath();
          ctx.moveTo(px + 3, py + 11 + wave); ctx.quadraticCurveTo(px + 16, py + 8 + wave, px + 29, py + 11 + wave);
          ctx.moveTo(px + 5, py + 23 - wave); ctx.quadraticCurveTo(px + 16, py + 20 - wave, px + 27, py + 23 - wave);
          ctx.stroke();
        } else if (t === 'P') {
          const pressed = !!L.blockAt(r, x, y);
          ctx.fillStyle = pressed ? '#4ade80' : '#f6c453';
          ctx.fillRect(px + 4, py + 4, TS - 8, TS - 8);
          ctx.fillStyle = '#2d2415'; ctx.fillRect(px + 8, py + 8, TS - 16, TS - 16);
          ctx.fillStyle = pressed ? '#86efac' : '#fde68a'; ctx.fillRect(px + 11, py + 11, TS - 22, TS - 22);
        } else if (L.EMIT_DIR[t]) {
          drawEmitter(px, py, t, now);
        } else if (t === '*') {
          drawReceiver(px, py, r.litReceivers.includes(x + ',' + y), now);
        } else if (t === 'p' || t === 'q' || t === 'u') {
          FX.drawTeleporter(ctx, px, py, t, now, !!prefs.colorblind);
        }
      }
    }

    drawBeams(r, now);

    // 3. Weich gleitende 2.5D-Steinblöcke
    syncBlockVis(r, false);
    r.blocks.forEach((b, idx) => {
      const bv = blockVis[idx] || b;
      const px = bv.x * TS, py = bv.y * TS;
      const onPlate = r.tiles[b.y][b.x] === 'P';
      ctx.fillStyle = 'rgba(0,0,0,0.4)';
      ctx.beginPath(); ctx.roundRect ? ctx.roundRect(px + 4, py + 7, TS - 6, TS - 6, 3) : ctx.rect(px + 4, py + 7, TS - 6, TS - 6); ctx.fill();
      ctx.fillStyle = onPlate ? '#75b887' : '#9c8c78';
      ctx.fillRect(px + 3, py + 3, TS - 6, TS - 6);
      ctx.fillStyle = onPlate ? '#a7f3c0' : '#d2c2ad';
      ctx.fillRect(px + 4, py + 4, TS - 8, 5);
      ctx.fillStyle = 'rgba(0,0,0,0.22)';
      ctx.fillRect(px + 3, py + TS - 6, TS - 6, 3);
      ctx.strokeStyle = onPlate ? '#1e4d34' : '#3d3328'; ctx.lineWidth = 2; ctx.strokeRect(px + 3, py + 3, TS - 6, TS - 6);
    });

    // 4. Items mit Bodenschatten & sanftem Schweben
    const bob = Math.sin(now / 260) * 2.2;
    r.items.forEach(it => {
      const cx = it.x * TS + 16, baseY = it.y * TS + 25;
      const px = cx, py = it.y * TS + 16 + bob;
      ctx.fillStyle = 'rgba(0,0,0,0.32)';
      ctx.beginPath(); ctx.ellipse(cx, baseY, 7 - bob * 0.3, 2.8, 0, 0, Math.PI * 2); ctx.fill();

      if (it.t === 'k') {
        ctx.fillStyle = '#fde047';
        ctx.beginPath(); ctx.arc(px - 4, py, 5.5, 0, Math.PI * 2); ctx.fill();
        ctx.fillRect(px, py - 2, 11, 4); ctx.fillRect(px + 7, py + 2, 3, 4);
      } else if (it.t === 'M') {
        ctx.fillStyle = '#1e293b';
        ctx.beginPath(); ctx.arc(px, py + 2, 8, 0, Math.PI * 2); ctx.fill();
        ctx.strokeStyle = '#fb923c'; ctx.lineWidth = 1.6; ctx.stroke();
        ctx.fillStyle = 'rgba(255,255,255,0.35)';
        ctx.beginPath(); ctx.arc(px - 3, py - 1, 2.2, 0, Math.PI * 2); ctx.fill();
        ctx.strokeStyle = '#d97706'; ctx.lineWidth = 2;
        ctx.beginPath(); ctx.moveTo(px + 3, py - 5); ctx.quadraticCurveTo(px + 7, py - 10, px + 9, py - 8); ctx.stroke();
        ctx.fillStyle = (Math.floor(now / 90) & 1) ? '#fef08a' : '#f97316';
        ctx.beginPath(); ctx.arc(px + 9, py - 8, 2.8, 0, Math.PI * 2); ctx.fill();
      } else if (it.t === 'w') {
        ctx.save(); ctx.translate(px, py); ctx.rotate(-0.6);
        ctx.fillStyle = '#f1f5f9'; ctx.fillRect(-2.2, -11, 4.4, 15);
        ctx.fillStyle = '#f6c453'; ctx.fillRect(-6, 3, 12, 3);
        ctx.fillStyle = '#7c4a21'; ctx.fillRect(-1.8, 6, 3.6, 5);
        ctx.restore();
      } else if (it.t === 'R') {
        const g = ctx.createRadialGradient(px, py, 2, px, py, 16);
        g.addColorStop(0, 'rgba(253, 224, 71, 0.78)'); g.addColorStop(1, 'rgba(253, 224, 71, 0)');
        ctx.fillStyle = g; ctx.beginPath(); ctx.arc(px, py, 16, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#f59e0b';
        ctx.beginPath(); ctx.moveTo(px - 6, py + 8); ctx.lineTo(px + 6, py + 8); ctx.lineTo(px + 4, py + 3);
        ctx.lineTo(px + 7, py - 4); ctx.lineTo(px - 7, py - 4); ctx.lineTo(px - 4, py + 3); ctx.closePath(); ctx.fill();
        ctx.fillStyle = '#fef08a'; ctx.fillRect(px - 4, py - 7, 8, 3);
      } else if (it.t === 'j') {
        ctx.fillStyle = '#67e8f9';
        ctx.beginPath(); ctx.moveTo(px, py - 9); ctx.lineTo(px + 8, py); ctx.lineTo(px, py + 9); ctx.lineTo(px - 8, py); ctx.closePath(); ctx.fill();
        ctx.strokeStyle = '#ffffff'; ctx.lineWidth = 1.4; ctx.stroke();
      } else if (it.t === 'c') {
        const g = ctx.createRadialGradient(px, py, 2, px, py, 20);
        g.addColorStop(0, 'rgba(103, 232, 249, 0.9)'); g.addColorStop(1, 'rgba(103, 232, 249, 0)');
        ctx.fillStyle = g; ctx.beginPath(); ctx.arc(px, py, 20, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#67e8f9';
        ctx.beginPath(); ctx.moveTo(px, py - 12); ctx.lineTo(px + 9, py); ctx.lineTo(px, py + 12); ctx.lineTo(px - 9, py); ctx.closePath(); ctx.fill();
        ctx.fillStyle = '#ffffff';
        ctx.beginPath(); ctx.moveTo(px, py - 7); ctx.lineTo(px + 4, py); ctx.lineTo(px, py + 4); ctx.lineTo(px - 4, py); ctx.closePath(); ctx.fill();
      }
    });

    // 5. Gegner mit leichtem Hüpfen & Bodenschatten
    r.enemies.forEach((e, idx) => {
      if (!e.alive) return;
      const hop = Math.abs(Math.sin(now / 220 + idx)) * 2.2;
      const ex = e.x * TS + 16, ey = e.y * TS + 16 - hop;
      ctx.fillStyle = 'rgba(0,0,0,0.38)'; ctx.beginPath(); ctx.ellipse(ex, e.y * TS + 26, 9, 3.8, 0, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#ef4444'; ctx.beginPath(); ctx.arc(ex, ey, 10, 0, Math.PI * 2); ctx.fill();
      ctx.strokeStyle = '#7f1d1d'; ctx.lineWidth = 2; ctx.stroke();
      ctx.fillStyle = '#fff'; ctx.fillRect(ex - 5, ey - 3, 3.5, 3.5); ctx.fillRect(ex + 1.5, ey - 3, 3.5, 3.5);
      ctx.fillStyle = '#111'; ctx.fillRect(ex - 4, ey - 2, 1.8, 1.8); ctx.fillRect(ex + 2.5, ey - 2, 1.8, 1.8);
    });

    // 6. Einzigartige Kapitel-Boss-Silhouette
    if (r.boss) FX.drawBossUnique(ctx, r.boss, r.chapter, now, TS);

    // 7. Klarer Ziel-Indikator mit Kontext-Icon
    const inter = L.findInteractable(w);
    if (inter) FX.drawActionReticle(ctx, inter, r, w, TS, now);

    // 8. Dezentes Daumen-Feedback beim Tippen oder Wischen (mit Richtungspfeil!)
    if (tapFx && now - tapFx.t < 240) {
      const p = 1 - (now - tapFx.t) / 240;
      const tx = (tapFx.x + 0.5) * TS, ty = (tapFx.y + 0.5) * TS;
      ctx.save();
      ctx.strokeStyle = 'rgba(103, 232, 249,' + (0.7 * p) + ')';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.arc(tx, ty, 6 + (1 - p) * 12, 0, Math.PI * 2);
      ctx.stroke();
      if (tapFx.dir) {
        const [ddx, ddy] = L.DIRS[tapFx.dir];
        const ax = tx + ddx * (11 + (1 - p) * 6), ay = ty + ddy * (11 + (1 - p) * 6);
        ctx.translate(ax, ay);
        ctx.rotate(Math.atan2(ddy, ddx));
        ctx.beginPath();
        ctx.moveTo(-4, -4); ctx.lineTo(2, 0); ctx.lineTo(-4, 4);
        ctx.stroke();
      }
      ctx.restore();
    }

    // 9. Spieler mit Atem-Animation, Laufschritt-Bounce & Schwert-Lichtbogen
    if (!(now < invuln && Math.floor(now / 80) % 2)) {
      const movingMag = Math.min(1, Math.hypot(w.px - pv.x, w.py - pv.y) * 2.5);
      const breath = Math.sin(now / 320) * 0.9;
      const walkBounce = movingMag * Math.abs(Math.sin(now / 70)) * 3.2;
      const px = pv.x * TS + 16, py = pv.y * TS + 16 - walkBounce;
      ctx.fillStyle = 'rgba(0,0,0,0.42)';
      ctx.beginPath(); ctx.ellipse(px, pv.y * TS + 27, 9.5 - walkBounce * 0.4, 4.2, 0, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#4772e8'; ctx.beginPath(); ctx.arc(px, py + 2.5 + breath * 0.3, 9.6, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#6893ff'; ctx.beginPath(); ctx.arc(px, py + 1.2 + breath * 0.3, 7.6, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#ffddb8'; ctx.beginPath(); ctx.arc(px, py - 4.2 + breath * 0.4, 6.5, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = '#1d4ed8'; ctx.fillRect(px - 6.8, py - 10.8 + breath * 0.4, 13.6, 4.6);
      ctx.fillStyle = '#67e8f9'; ctx.fillRect(px - 2, py - 9.8 + breath * 0.4, 4, 2);
      const [fx, fy] = L.DIRS[w.face];
      ctx.fillStyle = '#0f172a';
      ctx.fillRect(px + fx * 2.5 - 3, py + fy * 1.5 - 4.6 + breath * 0.4, 2, 2.2);
      ctx.fillRect(px + fx * 2.5 + 1.5, py + fy * 1.5 - 4.6 + breath * 0.4, 2, 2.2);
      if (now < slashUntil) {
        const sp = 1 - (slashUntil - now) / 155;
        const baseAng = Math.atan2(fy, fx);
        const sx = (pv.x + fx * 0.72) * TS + 16, sy = (pv.y + fy * 0.72) * TS + 16;
        ctx.save();
        ctx.lineCap = 'round';
        ctx.strokeStyle = 'rgba(103, 232, 249, 0.55)'; ctx.lineWidth = 7;
        ctx.beginPath(); ctx.arc(sx, sy, 13, baseAng - 1.1 + sp * 0.5, baseAng + 0.7 + sp * 0.6); ctx.stroke();
        ctx.strokeStyle = '#ffffff'; ctx.lineWidth = 3;
        ctx.stroke();
        ctx.restore();
      }
    }

    // 10. Partikel, Druckwellen & schwebende Pickup-Texte
    particles.forEach(p => {
      const a = Math.max(0, p.life / p.maxLife);
      ctx.save();
      ctx.globalAlpha = a;
      ctx.fillStyle = p.color;
      ctx.beginPath(); ctx.arc(p.x, p.y, p.size, 0, Math.PI * 2); ctx.fill();
      ctx.restore();
    });
    FX.drawShockwavesAndPopups(ctx, shockwaves, floaters, now);

    // 11. Fackel-Lichtscheine
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    const flicker = prefs.reducedMotion ? 1 : (0.92 + 0.08 * Math.sin(now / 75));
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        if (r.tiles[y][x] === 'F') {
          const lx = (x + 0.5) * TS, ly = (y + 0.4) * TS;
          const rad = 52 * flicker;
          const lg = ctx.createRadialGradient(lx, ly, 4, lx, ly, rad);
          lg.addColorStop(0, 'rgba(255, 188, 88, 0.22)');
          lg.addColorStop(1, 'rgba(255, 140, 40, 0)');
          ctx.fillStyle = lg;
          ctx.beginPath(); ctx.arc(lx, ly, rad, 0, Math.PI * 2); ctx.fill();
        }
      }
    }
    ctx.restore();

    // 12. Kapitel-Wetter & Atmosphären-Layer
    const tName = r.theme || 'stone';
    if (!weatherPool || weatherPool.theme !== tName) {
      weatherPool = FX.createWeatherPool(tName, BASE_W, BASE_H, !!prefs.reducedMotion);
    }
    FX.updateAndDrawWeather(ctx, weatherPool, tName, dt, now, BASE_W, BASE_H, !!prefs.reducedMotion);

    ctx.fillStyle = theme.tint;
    ctx.fillRect(0, 0, BASE_W, BASE_H);

    const vig = ctx.createRadialGradient(BASE_W / 2, BASE_H / 2, BASE_W * 0.36, BASE_W / 2, BASE_H / 2, BASE_H * 0.72);
    vig.addColorStop(0, 'rgba(0,0,0,0)');
    vig.addColorStop(1, 'rgba(4,6,18,0.42)');
    ctx.fillStyle = vig;
    ctx.fillRect(0, 0, BASE_W, BASE_H);
  }

  function render(now, dt) {
    const r = w.rooms[w.cur];
    const scaleX = cv.width / BASE_W, scaleY = cv.height / BASE_H;
    ctx.setTransform(scaleX, 0, 0, scaleY, 0, 0);

    let sx = 0, sy = 0;
    if (!prefs.reducedMotion && now < shakeUntil) {
      sx = (Math.random() - 0.5) * shakeMag;
      sy = (Math.random() - 0.5) * shakeMag;
    }

    if (slideAnim) {
      const p = Math.min(1, (now - slideAnim.start) / slideAnim.dur);
      const ease = 1 - Math.pow(1 - p, 3);
      const ox = -slideAnim.dx * BASE_W * ease;
      const oy = -slideAnim.dy * BASE_H * ease;
      const nx = slideAnim.dx * BASE_W * (1 - ease);
      const ny = slideAnim.dy * BASE_H * (1 - ease);

      ctx.save();
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.clearRect(0, 0, cv.width, cv.height);
      ctx.drawImage(slideBuf, ox * scaleX, oy * scaleY);
      ctx.restore();

      ctx.save();
      ctx.translate(nx + sx, ny + sy);
      drawScene(r, now, dt);
      ctx.restore();

      if (p >= 1) slideAnim = null;
    } else {
      ctx.save();
      ctx.translate(sx, sy);
      drawScene(r, now, dt);
      ctx.restore();
    }

    if (now < flash) {
      ctx.fillStyle = flashCol;
      ctx.fillRect(0, 0, BASE_W, BASE_H);
    }
  }

  /* ---------- Hauptschleife (mit Input-Buffering & Hitstop) ---------- */
  function loop(now) {
    const dt = Math.min(0.05, (now - lastFrame) / 1000);
    lastFrame = now;

    const frozen = now < hitstopUntil;

    if (running && w && !document.querySelector('.ov.on') && !frozen) {
      w.elapsedMs += dt * 1000;
      const r = w.rooms[w.cur];
      r.timeMs += dt * 1000;

      if (!dialog && !levelDoneLock) {
        if (now >= moveCool) {
          const d = popBufferedDir(now) || src.key || src.swipe;
          if (d) {
            stepMove(d);
            moveCool = now + 120;
          }
        }
        if (now >= nextEnemy) {
          L.stepEnemies(w);
          nextEnemy = now + 450;
        }
        if (L.enemyAt(r, w.px, w.py)) hurt();

        if (r.boss && r.boss.active && !r.boss.defeated) {
          const bRes = L.tickBoss(w, dt);
          if (bRes.events.length) { handleEvents(bRes); hud(); }
          if (bRes.bossHitPlayer) hurt();
          updateBossBar();
        }
      }

      if (Math.floor(w.elapsedMs / 1000) !== Math.floor((w.elapsedMs - dt * 1000) / 1000)) {
        $('d-time').textContent = '⏱ ' + formatTime(w.elapsedMs);
      }

      ambientTimer += dt;
      if (ambientTimer > 0.25) {
        ambientTimer = 0;
        if (!prefs.reducedMotion) spawnTorchEmbers(r);
      }
    }

    if (w) {
      const r = w.rooms[w.cur];
      if (!frozen) {
        const lerp = Math.min(1, dt * 22);
        pv.x += (w.px - pv.x) * lerp;
        pv.y += (w.py - pv.y) * lerp;
        syncBlockVis(r, false);
        for (let i = 0; i < r.blocks.length; i++) {
          blockVis[i].x += (r.blocks[i].x - blockVis[i].x) * lerp;
          blockVis[i].y += (r.blocks[i].y - blockVis[i].y) * lerp;
        }
        updateParticles(dt);
      }
      render(now, frozen ? 0 : dt);
    }
    requestAnimationFrame(loop);
  }

  // PWA Service Worker für Offline-Spielbarkeit registrieren
  if ('serviceWorker' in navigator && (location.protocol === 'https:' || location.hostname === 'localhost')) {
    window.addEventListener('load', () => {
      navigator.serviceWorker.register('./sw.js').catch(() => {});
    });
  }

  // Initialisierung
  mainWorld = L.createWorld(WD.rooms, WD.start.room, WD.start.x, WD.start.y);
  w = mainWorld;
  syncBlockVis(w.rooms[w.cur], true);
  resize();
  syncAudioUI();
  syncSettingsUI();
  refreshIntroBanners();
  hud();
  requestAnimationFrame(loop);
})();

