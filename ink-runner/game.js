/**
 * Ink Runner – Hauptsteuerung mit Zeichen-Zeitlupe, dynamischem Sprung-Zoom,
 * Seitenwechsel-Effekt, Rekord-Fahne, Tages-Skizze & freischaltbaren Tinten-Stilen.
 */

import {
  ZONES,
  INK_STYLES,
  isStyleUnlocked,
  getInkStyleById,
  applyInkStyle,
  getTodayDateKey,
  createSeededRng,
  getZoneIndexForMeters,
  createPaletteState,
  updatePaletteState,
  createPaperGrainPattern
} from './zones.js';
import {
  WORLD_H,
  RUNNER_FOOT_OFFSET,
  createRunner,
  InkRibbon,
  stepPhysics
} from './physics.js';
import { SketchAudio } from './audio.js';
import { generateNextSegment, renderWorld } from './world.js';

const STATE = {
  TITLE: 'TITLE_MENU',
  PLAYING: 'PLAYING',
  PAUSED: 'PAUSED',
  GAME_OVER: 'GAME_OVER'
};

// DOM-Elemente
const appEl = document.getElementById('app');
const canvas = document.getElementById('gameCanvas');
const ctx = canvas.getContext('2d');

const scoreDisplay = document.getElementById('scoreDisplay');
const bestDisplay = document.getElementById('bestDisplay');
const zoneDisplay = document.getElementById('zoneDisplay');
const modeHudLabel = document.getElementById('modeHudLabel');
const modeHudSep = document.getElementById('modeHudSep');
const comboWrap = document.getElementById('comboWrap');
const comboDisplay = document.getElementById('comboDisplay');

const pauseBtn = document.getElementById('pauseBtn');
const iconPause = document.getElementById('iconPause');
const iconPlay = document.getElementById('iconPlay');
const muteBtn = document.getElementById('muteBtn');
const iconSoundOn = document.getElementById('iconSoundOn');
const iconSoundOff = document.getElementById('iconSoundOff');

const zoneBanner = document.getElementById('zoneBanner');
const zoneBannerChapter = document.getElementById('zoneBannerChapter');
const zoneBannerTitle = document.getElementById('zoneBannerTitle');

const titleOverlay = document.getElementById('titleOverlay');
const pauseOverlay = document.getElementById('pauseOverlay');
const gameOverOverlay = document.getElementById('gameOverOverlay');

const startBtn = document.getElementById('startBtn');
const resumeBtn = document.getElementById('resumeBtn');
const pauseRestartBtn = document.getElementById('pauseRestartBtn');
const restartBtn = document.getElementById('restartBtn');

const modeButtons = Array.from(document.querySelectorAll('.mode-btn'));
const modeNote = document.getElementById('modeNote');
const titleStyleSwatches = document.getElementById('titleStyleSwatches');
const overStyleSwatches = document.getElementById('overStyleSwatches');
const titleStyleCaption = document.getElementById('titleStyleCaption');
const overStyleCaption = document.getElementById('overStyleCaption');

const recordLine = document.getElementById('recordLine');
const deathReasonEl = document.getElementById('deathReason');
const unlockNoticeEl = document.getElementById('unlockNotice');
const finalScoreEl = document.getElementById('finalScore');
const finalBestLabelEl = document.getElementById('finalBestLabel');
const finalBestEl = document.getElementById('finalBest');
const finalDropsEl = document.getElementById('finalDrops');
const finalZoneEl = document.getElementById('finalZone');

const audio = new SketchAudio();
const ribbon = new InkRibbon();
const paletteState = createPaletteState();

// Persistenz (Endlos-Rekord bleibt rückwärtskompatibel!)
const todayKey = getTodayDateKey();
let endlessBest = parseInt(localStorage.getItem('ink_runner_best') || '0', 10) || 0;
let totalDrops = parseInt(localStorage.getItem('ink_runner_total_drops') || '0', 10) || 0;
let dailyBest = loadDailyBest();
let selectedMode = 'endless';
let selectedStyleId = loadSelectedStyle();

function loadDailyBest() {
  try {
    const raw = JSON.parse(localStorage.getItem('ink_runner_daily_best') || 'null');
    if (raw && raw.date === todayKey && typeof raw.score === 'number') {
      return raw.score;
    }
  } catch {
    // Ungültige Daten ignorieren
  }
  return 0;
}

function saveDailyBest(scoreVal) {
  dailyBest = scoreVal;
  try {
    localStorage.setItem('ink_runner_daily_best', JSON.stringify({ date: todayKey, score: scoreVal }));
  } catch {
    // Speicherfehler ignorieren
  }
}

function loadSelectedStyle() {
  const stored = localStorage.getItem('ink_runner_ink_style') || 'atelier';
  const style = getInkStyleById(stored);
  return isStyleUnlocked(style, Math.max(endlessBest, dailyBest), totalDrops) ? style.id : 'atelier';
}

function getActiveBest() {
  return selectedMode === 'daily' ? dailyBest : endlessBest;
}

function getHighestEverBest() {
  return Math.max(endlessBest, dailyBest);
}

// Viewport & Projektion
const view = {
  width: window.innerWidth,
  height: window.innerHeight,
  dpr: 1,
  scale: 1,
  worldW: 960
};

let gameState = STATE.TITLE;
let lastFrameTime = 0;
let zoneBannerTimer = 0;

// Welt-Zustand
const world = {
  time: 0,
  simTime: 0,
  timeScale: 1,
  cameraX: 0,
  cameraZoom: 1,
  meters: 0,
  bonusPoints: 0,
  dropsCollected: 0,
  combo: 1,
  comboTimer: 0,
  zoneIdx: 0,
  screenShake: 0,
  flashAlpha: 0,
  hideRunner: false,
  showNibRing: false,
  nextSpawnX: 0,
  lastPattern: -1,
  rng: Math.random,
  recordTargetMeters: 0,
  recordTargetLabel: 0,
  recordFlag: null,
  pageFlip: {
    active: false,
    progress: 0,
    fromPaper: '#F4F1EA',
    fromShade: '#EAE4D7'
  },
  runner: createRunner(140, WORLD_H * 0.64),
  platforms: [],
  ribbon,
  drops: [],
  hazards: [],
  updrafts: [],
  pendulums: [],
  gates: [],
  particles: [],
  floatingTexts: [],
  palette: applyInkStyle(ZONES[0], selectedStyleId),
  paperPattern: createPaperGrainPattern(ctx),
  pointer: {
    down: false,
    id: null,
    visible: false,
    sx: 0,
    sy: 0,
    wx: 0,
    wy: 0
  }
};

function resize() {
  const rect = appEl.getBoundingClientRect();
  view.width = Math.max(320, rect.width);
  view.height = Math.max(320, rect.height);
  view.dpr = Math.min(window.devicePixelRatio || 1, 2);
  view.scale = view.height / WORLD_H;
  view.worldW = view.width / view.scale;

  canvas.width = Math.round(view.width * view.dpr);
  canvas.height = Math.round(view.height * view.dpr);
  ctx.setTransform(view.dpr, 0, 0, view.dpr, 0, 0);

  ribbon.setViewportWidth(view.worldW);
}

window.addEventListener('resize', resize);
resize();

/**
 * Exakte Rückrechnung von Bildschirm-Koordinaten in Welt-Koordinaten — inklusive Sprung-Zoom!
 */
function screenToWorld(clientX, clientY) {
  const rect = canvas.getBoundingClientRect();
  const sx = clientX - rect.left;
  const sy = clientY - rect.top;
  const vx = sx / view.scale;
  const vy = sy / view.scale;
  const zoom = world.cameraZoom || 1;
  const anchorX = view.worldW * 0.24;
  const anchorY = WORLD_H * 0.78;

  return {
    sx,
    sy,
    x: world.cameraX + anchorX + (vx - anchorX) / zoom,
    y: anchorY + (vy - anchorY) / zoom
  };
}

function syncAudioIcons() {
  iconSoundOn.classList.toggle('is-hidden', audio.muted);
  iconSoundOff.classList.toggle('is-hidden', !audio.muted);
}
syncAudioIcons();

function syncModeUI() {
  for (const btn of modeButtons) {
    btn.classList.toggle('is-active', btn.dataset.mode === selectedMode);
  }
  const isDaily = selectedMode === 'daily';
  modeHudLabel.classList.toggle('is-hidden', !isDaily);
  modeHudSep.classList.toggle('is-hidden', !isDaily);
  if (isDaily) {
    const [, mm, dd] = todayKey.split('-');
    modeNote.textContent = `Heutige Strecke (${dd}.${mm}.) · Tages-Rekord: ${dailyBest} m`;
  } else {
    modeNote.textContent = `Endlos-Rekord: ${endlessBest} m`;
  }
  bestDisplay.textContent = `${getActiveBest()} m`;
}

function applySelectedStyleVisuals() {
  const style = getInkStyleById(selectedStyleId);
  const variant = world.palette.theme === 'dark' ? style.dark : style.light;
  document.documentElement.style.setProperty('--ink-accent', variant.inkMain);
  paletteState.palette = applyInkStyle(paletteState.palette, selectedStyleId);
  world.palette = paletteState.palette;
}

function renderStylePickers(previewStyle = null) {
  const maxBest = getHighestEverBest();
  const containers = [
    { el: titleStyleSwatches, cap: titleStyleCaption },
    { el: overStyleSwatches, cap: overStyleCaption }
  ];

  const activeStyle = previewStyle || getInkStyleById(selectedStyleId);
  const activeUnlocked = isStyleUnlocked(activeStyle, maxBest, totalDrops);
  const captionText = activeUnlocked
    ? activeStyle.name
    : `${activeStyle.name} · ${activeStyle.requirementText}`;

  for (const { el, cap } of containers) {
    cap.textContent = captionText;
    el.innerHTML = '';

    for (const style of INK_STYLES) {
      const unlocked = isStyleUnlocked(style, maxBest, totalDrops);
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'swatch-btn';
      if (style.id === selectedStyleId) btn.classList.add('is-selected');
      if (!unlocked) btn.classList.add('is-locked');
      btn.setAttribute('role', 'radio');
      btn.setAttribute('aria-checked', String(style.id === selectedStyleId));
      btn.setAttribute('aria-label', unlocked ? style.name : `${style.name} gesperrt (${style.requirementText})`);
      btn.title = unlocked ? style.name : `${style.name} (${style.requirementText})`;

      const dot = document.createElement('span');
      dot.className = 'swatch-dot';
      dot.style.backgroundColor = style.swatch;
      btn.appendChild(dot);

      if (!unlocked) {
        const lock = document.createElement('span');
        lock.className = 'swatch-lock';
        lock.innerHTML = '<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round"><rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/></svg>';
        btn.appendChild(lock);
      }

      btn.addEventListener('click', () => {
        if (unlocked) {
          selectedStyleId = style.id;
          try {
            localStorage.setItem('ink_runner_ink_style', selectedStyleId);
          } catch {
            // Ignorieren
          }
          applySelectedStyleVisuals();
          renderStylePickers();
        } else {
          // Gesperrten Stil kurz als Hinweis anzeigen
          renderStylePickers(style);
        }
      });

      el.appendChild(btn);
    }
  }
}

function spawnParticles(x, y, color, count, speedMax, sizeBase = 2.6) {
  for (let i = 0; i < count; i++) {
    const ang = Math.random() * Math.PI * 2;
    const spd = 25 + Math.random() * speedMax;
    world.particles.push({
      x,
      y,
      vx: Math.cos(ang) * spd,
      vy: Math.sin(ang) * spd - 20,
      life: 1,
      decay: 1.5 + Math.random() * 1.4,
      size: sizeBase + Math.random() * 2.5,
      color
    });
  }
}

function addFloatingText(x, y, text, color) {
  world.floatingTexts.push({ x, y, text, color, life: 1 });
}

function showZoneBanner(zone) {
  zoneBannerChapter.textContent = zone.chapter;
  zoneBannerTitle.textContent = zone.name;
  zoneBanner.classList.add('is-visible');
  zoneBannerTimer = 2.3;
}

function triggerPageFlip(fromPaper, fromShade) {
  world.pageFlip = {
    active: true,
    progress: 0,
    fromPaper,
    fromShade
  };
}

function setupTitleDemo() {
  world.platforms = [];
  world.drops = [];
  world.hazards = [];
  world.updrafts = [];
  world.pendulums = [];
  world.gates = [];
  world.particles = [];
  world.floatingTexts = [];
  world.recordFlag = null;
  world.cameraZoom = 1;
  world.timeScale = 1;
  ribbon.reset();

  const baseY = WORLD_H * 0.72;
  world.platforms.push({ x: -120, y: baseY, w: 3200, h: 28, seed: 1 });
  world.runner = createRunner(160, baseY);
  world.runner.baseSpeed = 165;
  world.runner.vx = 165;
  world.cameraX = 0;
  world.hideRunner = false;
  world.showNibRing = false;
  world.zoneIdx = 0;

  paletteState.currentIdx = 0;
  paletteState.blend = 1;
  paletteState.palette = applyInkStyle(ZONES[0], selectedStyleId);
  world.palette = paletteState.palette;
  appEl.dataset.zoneTheme = 'light';
  applySelectedStyleVisuals();
  syncModeUI();
  renderStylePickers();
}

function startRun() {
  audio.init();
  gameState = STATE.PLAYING;

  titleOverlay.classList.add('is-hidden');
  pauseOverlay.classList.add('is-hidden');
  gameOverOverlay.classList.add('is-hidden');
  recordLine.classList.add('is-hidden');
  unlockNoticeEl.classList.add('is-hidden');
  pauseBtn.classList.remove('is-hidden');
  iconPause.classList.remove('is-hidden');
  iconPlay.classList.add('is-hidden');

  world.simTime = 0;
  world.timeScale = 1;
  world.cameraZoom = 1;
  world.meters = 0;
  world.bonusPoints = 0;
  world.dropsCollected = 0;
  world.combo = 1;
  world.comboTimer = 0;
  world.zoneIdx = 0;
  world.screenShake = 0;
  world.flashAlpha = 0;
  world.hideRunner = false;
  world.showNibRing = true;
  world.platforms = [];
  world.drops = [];
  world.hazards = [];
  world.updrafts = [];
  world.pendulums = [];
  world.gates = [];
  world.particles = [];
  world.floatingTexts = [];
  world.lastPattern = -1;
  world.recordFlag = null;
  world.pageFlip.active = false;
  ribbon.reset();
  ribbon.setViewportWidth(view.worldW);

  // Zufallsquelle je nach Modus: Tages-Seed oder frei
  world.rng = selectedMode === 'daily'
    ? createSeededRng(`ink-runner-daily-${todayKey}`)
    : Math.random;

  // Rekord-Fahne für den aktuellen Modus vormerken (ab 30 m Rekord)
  const prevBest = getActiveBest();
  world.recordTargetLabel = prevBest;
  // ~82 % des Gesamtscores kommen aus Laufdistanz, Rest aus Tropfen/Toren
  world.recordTargetMeters = prevBest >= 30 ? Math.max(25, Math.round(prevBest * 0.82)) : 0;

  paletteState.currentIdx = 0;
  paletteState.fromZone = applyInkStyle(ZONES[0], selectedStyleId);
  paletteState.toZone = paletteState.fromZone;
  paletteState.blend = 1;
  paletteState.palette = { ...paletteState.fromZone };
  world.palette = paletteState.palette;
  appEl.dataset.zoneTheme = 'light';
  applySelectedStyleVisuals();

  const startY = WORLD_H * 0.64;
  const startW = Math.max(360, view.worldW * 0.56);
  world.platforms.push({ x: 20, y: startY, w: startW, h: 28, seed: 7 });

  world.runner = createRunner(115, startY);
  world.cameraX = 0;
  world.nextSpawnX = 20 + startW;

  while (world.nextSpawnX < world.cameraX + view.worldW * 2.4) {
    generateNextSegment(world);
  }

  syncModeUI();
  syncHUD();
}

function togglePause() {
  if (gameState === STATE.PLAYING) {
    gameState = STATE.PAUSED;
    ribbon.endStroke();
    world.pointer.down = false;
    pauseOverlay.classList.remove('is-hidden');
    iconPause.classList.add('is-hidden');
    iconPlay.classList.remove('is-hidden');
  } else if (gameState === STATE.PAUSED) {
    gameState = STATE.PLAYING;
    lastFrameTime = 0;
    pauseOverlay.classList.add('is-hidden');
    iconPause.classList.remove('is-hidden');
    iconPlay.classList.add('is-hidden');
  }
}

function endRun(reason) {
  if (gameState === STATE.GAME_OVER) return;
  gameState = STATE.GAME_OVER;
  world.hideRunner = true;
  world.showNibRing = false;
  world.pointer.down = false;
  world.timeScale = 1;
  ribbon.endStroke();

  audio.playCrash();
  world.screenShake = 14;
  world.flashAlpha = 0.24;

  spawnParticles(world.runner.x, world.runner.y, world.palette.runnerBody, 20, 210, 3);
  spawnParticles(world.runner.x, world.runner.y, world.palette.inkMain, 14, 180, 2.5);

  // Vorher freigeschaltete Stile merken, um neue Freischaltungen anzuzeigen
  const prevUnlockedIds = new Set(
    INK_STYLES.filter((s) => isStyleUnlocked(s, getHighestEverBest(), totalDrops)).map((s) => s.id)
  );

  const finalMeters = Math.floor(world.meters + world.bonusPoints);
  totalDrops += world.dropsCollected;
  try {
    localStorage.setItem('ink_runner_total_drops', String(totalDrops));
  } catch {
    // Ignorieren
  }

  let isNewBest = false;
  if (selectedMode === 'daily') {
    if (finalMeters > dailyBest) {
      saveDailyBest(finalMeters);
      isNewBest = finalMeters > 0;
    }
  } else if (finalMeters > endlessBest) {
    endlessBest = finalMeters;
    isNewBest = finalMeters > 0;
    try {
      localStorage.setItem('ink_runner_best', String(endlessBest));
    } catch {
      // Ignorieren
    }
  }

  // Neu freigeschaltete Stile prüfen
  const newlyUnlocked = INK_STYLES.filter(
    (s) => !prevUnlockedIds.has(s.id) && isStyleUnlocked(s, getHighestEverBest(), totalDrops)
  );
  if (newlyUnlocked.length > 0) {
    unlockNoticeEl.textContent = `Neuer Tinten-Stil frei: ${newlyUnlocked.map((s) => s.name).join(', ')}`;
    unlockNoticeEl.classList.remove('is-hidden');
  } else {
    unlockNoticeEl.classList.add('is-hidden');
  }

  bestDisplay.textContent = `${getActiveBest()} m`;
  finalScoreEl.textContent = `${finalMeters} m`;
  finalBestLabelEl.textContent = selectedMode === 'daily' ? 'Tages-Rekord' : 'Rekord';
  finalBestEl.textContent = `${getActiveBest()} m`;
  finalDropsEl.textContent = String(world.dropsCollected);
  finalZoneEl.textContent = ZONES[world.zoneIdx].name;
  deathReasonEl.textContent = reason;
  recordLine.textContent = selectedMode === 'daily' ? 'Neuer Tages-Rekord' : 'Neuer Rekord';
  recordLine.classList.toggle('is-hidden', !isNewBest);
  pauseBtn.classList.add('is-hidden');

  syncModeUI();
  renderStylePickers();

  setTimeout(() => {
    if (gameState === STATE.GAME_OVER) {
      gameOverOverlay.classList.remove('is-hidden');
    }
  }, 220);
}

function syncHUD() {
  const totalScore = Math.floor(world.meters + world.bonusPoints);
  scoreDisplay.textContent = String(totalScore);
  bestDisplay.textContent = `${Math.max(getActiveBest(), totalScore)} m`;
  zoneDisplay.textContent = ZONES[world.zoneIdx].name;

  if (world.combo > 1) {
    comboWrap.classList.remove('is-hidden');
    comboDisplay.textContent = `${world.combo}× Fluss`;
  } else {
    comboWrap.classList.add('is-hidden');
  }
}

// --- EINGABEN ---
canvas.addEventListener('pointerdown', (e) => {
  if (gameState === STATE.TITLE) {
    startRun();
  }

  const pt = screenToWorld(e.clientX, e.clientY);
  world.pointer.sx = pt.sx;
  world.pointer.sy = pt.sy;
  world.pointer.wx = pt.x;
  world.pointer.wy = pt.y;
  world.pointer.visible = true;

  if (gameState !== STATE.PLAYING) return;
  audio.init();

  if (world.pointer.down) return;
  try {
    canvas.setPointerCapture(e.pointerId);
  } catch {
    // Optional
  }

  world.pointer.down = true;
  world.pointer.id = e.pointerId;
  ribbon.beginStroke(pt.x, pt.y);
  spawnParticles(pt.x, pt.y, world.palette.inkMain, 4, 65, 2.2);
  audio.playScribble(0.35);
});

canvas.addEventListener('pointermove', (e) => {
  const pt = screenToWorld(e.clientX, e.clientY);
  world.pointer.sx = pt.sx;
  world.pointer.sy = pt.sy;
  world.pointer.wx = pt.x;
  world.pointer.wy = pt.y;
  world.pointer.visible = true;

  if (!world.pointer.down || e.pointerId !== world.pointer.id || gameState !== STATE.PLAYING) {
    return;
  }

  const res = ribbon.addPoint(pt.x, pt.y, (tx, ty) => {
    spawnParticles(tx, ty, world.palette.inkMain, 1, 35, 1.8);
  });

  if (res) {
    if (Math.random() < 0.25) {
      spawnParticles(res.point.x, res.point.y, world.palette.inkMain, 1, 45, 1.8);
    }
    audio.playScribble(Math.min(1, res.dist / 36));
  }
});

function releasePointer(e) {
  if (e.pointerId !== world.pointer.id) return;
  world.pointer.down = false;
  world.pointer.id = null;
  ribbon.endStroke();
}

canvas.addEventListener('pointerup', releasePointer);
canvas.addEventListener('pointercancel', releasePointer);
canvas.addEventListener('pointerleave', () => {
  if (!world.pointer.down) {
    world.pointer.visible = false;
  }
});

// UI-Buttons
for (const btn of modeButtons) {
  btn.addEventListener('click', () => {
    selectedMode = btn.dataset.mode === 'daily' ? 'daily' : 'endless';
    syncModeUI();
  });
}

startBtn.addEventListener('click', () => startRun());
restartBtn.addEventListener('click', () => startRun());
pauseRestartBtn.addEventListener('click', () => startRun());
resumeBtn.addEventListener('click', () => togglePause());
pauseBtn.addEventListener('click', (e) => {
  e.stopPropagation();
  togglePause();
});
muteBtn.addEventListener('click', (e) => {
  e.stopPropagation();
  audio.init();
  audio.toggleMute();
  syncAudioIcons();
});

window.addEventListener('keydown', (e) => {
  if (e.code === 'Space' || e.code === 'Enter') {
    if (gameState === STATE.TITLE || gameState === STATE.GAME_OVER) {
      e.preventDefault();
      startRun();
    } else if (gameState === STATE.PAUSED) {
      e.preventDefault();
      togglePause();
    }
  } else if (e.code === 'KeyP' || e.code === 'Escape') {
    if (gameState === STATE.PLAYING || gameState === STATE.PAUSED) {
      e.preventDefault();
      togglePause();
    }
  } else if (e.code === 'KeyM') {
    audio.init();
    audio.toggleMute();
    syncAudioIcons();
  }
});

// --- PHYSIK-CALLBACKS ---
const physicsCallbacks = {
  onLand(x, y) {
    audio.playLand();
    spawnParticles(x, y, world.palette.platStroke, 5, 65, 2);
  },
  onVault(x, y) {
    audio.playHop(420);
    spawnParticles(x, y, world.palette.platTopAccent, 7, 90, 2.2);
  },
  onLaunch(x, y) {
    audio.playHop(490);
    spawnParticles(x, y, world.palette.inkMain, 6, 85, 2.1);
  },
  onBoost(x, y) {
    audio.playBoost();
    spawnParticles(x, y, world.palette.inkBoost, 7, 110, 2.4);
  },
  onBoostSpark(x, y) {
    spawnParticles(x, y, world.palette.inkBoost, 1, 55, 1.9);
  },
  onBoostGate(x, y) {
    world.combo = Math.min(8, world.combo + 1);
    world.comboTimer = 4.6;
    const bonus = 15 + world.combo * 5;
    world.bonusPoints += bonus;
    audio.playGateBreak();
    spawnParticles(x, y, world.palette.inkBoost, 16, 175, 2.8);
    spawnParticles(x, y, world.palette.inkMain, 8, 130, 2.2);
    addFloatingText(x, y - 20, `Tor +${bonus}`, world.palette.inkBoost);
  },
  onPassRecordFlag(x, y) {
    audio.playRecordFlag();
    spawnParticles(x, y, world.palette.dropFill, 20, 170, 3);
    spawnParticles(x, y, world.palette.inkMain, 12, 140, 2.4);
    addFloatingText(x, y - 26, 'Rekord übertroffen!', world.palette.dropFill);
  },
  onCollectDrop(x, y) {
    world.dropsCollected += 1;
    world.combo = Math.min(8, world.combo + 1);
    world.comboTimer = 4.2;
    const bonus = 5 * world.combo;
    world.bonusPoints += bonus;
    audio.playDrop(world.combo);
    spawnParticles(x, y, world.palette.dropFill, 10, 125, 2.5);
    addFloatingText(x, y - 16, `+${bonus}`, world.palette.dropFill);
  },
  onCrash(reason) {
    endRun(reason);
  }
};

function update(rawDt) {
  world.time += rawDt;

  if (world.screenShake > 0) world.screenShake = Math.max(0, world.screenShake - 48 * rawDt);
  if (world.flashAlpha > 0) world.flashAlpha = Math.max(0, world.flashAlpha - 1.4 * rawDt);

  if (zoneBannerTimer > 0) {
    zoneBannerTimer -= rawDt;
    if (zoneBannerTimer <= 0) {
      zoneBanner.classList.remove('is-visible');
    }
  }

  // Sichtbarer Seitenwechsel-Effekt läuft unabhängig von Zeitlupe flüssig durch
  if (world.pageFlip.active) {
    world.pageFlip.progress += rawDt * 1.45;
    if (world.pageFlip.progress >= 1) {
      world.pageFlip.active = false;
      world.pageFlip.progress = 1;
    }
  }

  // Partikel & Schwebetexte
  for (let i = world.particles.length - 1; i >= 0; i--) {
    const p = world.particles[i];
    p.x += p.vx * rawDt;
    p.y += p.vy * rawDt;
    p.vy += 260 * rawDt;
    p.life -= p.decay * rawDt;
    if (p.life <= 0) world.particles.splice(i, 1);
  }

  for (let i = world.floatingTexts.length - 1; i >= 0; i--) {
    const ft = world.floatingTexts[i];
    ft.y -= 36 * rawDt;
    ft.life -= 1.2 * rawDt;
    if (ft.life <= 0) world.floatingTexts.splice(i, 1);
  }

  // Live-Demo im Titelbildschirm
  if (gameState === STATE.TITLE) {
    const r = world.runner;
    r.x += r.vx * rawDt;
    r.stridePhase += r.vx * rawDt * 0.072;
    r.y = WORLD_H * 0.72 - RUNNER_FOOT_OFFSET;
    world.cameraX = r.x - view.worldW * 0.22;

    r.scarf[0].x = r.x - 4;
    r.scarf[0].y = r.y - 6;
    for (let i = 1; i < r.scarf.length; i++) {
      r.scarf[i].x += (r.scarf[i - 1].x - 5.8 - r.scarf[i].x) * Math.min(1, 22 * rawDt);
      r.scarf[i].y += (r.scarf[i - 1].y + Math.sin(world.time * 10 + i) * 1.4 - r.scarf[i].y) * Math.min(1, 18 * rawDt);
    }

    if (r.x > 2200) {
      r.x = 160;
      for (let i = 0; i < r.scarf.length; i++) {
        r.scarf[i].x = r.x - i * 5.8;
      }
    }
    return;
  }

  if (gameState !== STATE.PLAYING) return;

  // Sanfte Fokus-Zeitlupe beim Zeichnen (78 % Tempo, weiches Ein- & Ausblenden)
  const targetScale = world.pointer.down ? 0.78 : 1.0;
  world.timeScale += (targetScale - world.timeScale) * Math.min(1, 14 * rawDt);
  const dt = rawDt * world.timeScale;
  world.simTime += dt;

  // Zerrissene Boost-Tore & Rekord-Fahne weiteranimieren
  for (const gate of world.gates) {
    if (gate.triggered && gate.ripAnim < 1.5) {
      gate.ripAnim += rawDt * 3.2;
    }
  }
  if (world.recordFlag && world.recordFlag.passed && world.recordFlag.flip < 1) {
    world.recordFlag.flip = Math.min(1, world.recordFlag.flip + rawDt * 3.5);
  }

  if (world.combo > 1) {
    world.comboTimer -= dt;
    if (world.comboTimer <= 0) {
      world.combo = 1;
    }
  }

  // Physik-Schritt
  const prevX = world.runner.x;
  stepPhysics(world, dt, physicsCallbacks);
  if (gameState !== STATE.PLAYING) return;

  world.meters += Math.max(0, world.runner.x - prevX) * 0.048;

  // Kapitel- & Seitenwechsel prüfen
  const nextZoneIdx = getZoneIndexForMeters(world.meters);
  if (nextZoneIdx !== world.zoneIdx) {
    const prevPaper = world.palette.paper;
    const prevShade = world.palette.paperShade;
    world.zoneIdx = nextZoneIdx;
    showZoneBanner(ZONES[nextZoneIdx]);
    triggerPageFlip(prevPaper, prevShade);
    audio.playZoneTurn();
  }
  world.palette = updatePaletteState(paletteState, world.zoneIdx, rawDt, selectedStyleId);
  if (appEl.dataset.zoneTheme !== world.palette.theme) {
    appEl.dataset.zoneTheme = world.palette.theme;
    applySelectedStyleVisuals();
  }

  // Dynamischer Sprung-Zoom: zoomt bei hohen Schanzen-Sprüngen oder Aufwinden leicht heraus
  const highFactor = Math.max(0, Math.min(1, (WORLD_H * 0.36 - world.runner.y) / 185));
  const targetZoom = world.runner.inUpdraft
    ? Math.min(0.89, 1 - highFactor * 0.14)
    : 1 - highFactor * 0.14;
  world.cameraZoom += (targetZoom - world.cameraZoom) * Math.min(1, 3.8 * rawDt);

  // Kamera mit großzügiger Weitsicht nach rechts
  const leadFraction = view.worldW > 760 ? 0.23 : 0.27;
  const boostLead = world.runner.boostTimer > 0 ? 34 : 0;
  const targetCamX = world.runner.x - view.worldW * leadFraction + boostLead;
  world.cameraX += (targetCamX - world.cameraX) * Math.min(1, 10 * rawDt);

  // Elastisches Tintenband aktualisieren & alte Objekte aufräumen
  ribbon.update(rawDt, world.runner.x, world.cameraX);

  while (world.nextSpawnX < world.cameraX + (view.worldW / world.cameraZoom) * 2.2) {
    generateNextSegment(world);
  }

  const cullX = world.cameraX - 280;
  world.platforms = world.platforms.filter((p) => p.x + p.w > cullX);
  world.drops = world.drops.filter((d) => !d.collected && d.x > cullX);
  world.hazards = world.hazards.filter((h) => h.x + h.w > cullX);
  world.updrafts = world.updrafts.filter((u) => u.x + u.w > cullX);
  world.pendulums = world.pendulums.filter((p) => p.pivotX + p.length > cullX);
  world.gates = world.gates.filter((g) => g.x > cullX);

  syncHUD();
}

function loop(timestamp) {
  if (!lastFrameTime) lastFrameTime = timestamp;
  const dt = Math.min(0.045, Math.max(0.001, (timestamp - lastFrameTime) / 1000));
  lastFrameTime = timestamp;

  update(dt);
  renderWorld(ctx, world, view);
  requestAnimationFrame(loop);
}

setupTitleDemo();
requestAnimationFrame(loop);
