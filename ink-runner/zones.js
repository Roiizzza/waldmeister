/**
 * Skizzenbuch-Kapitel (Zonen), freischaltbare Tinten-Stile, Tages-Seed-PRNG
 * und gecachte Papier-Textur.
 */

export const ZONES = [
  {
    id: 'atelier',
    chapter: 'Kapitel 1',
    name: 'Atelier-Karo',
    theme: 'light',
    startMeters: 0,
    gridMode: 'square',
    paper: '#F4F1EA',
    paperShade: '#EAE4D7',
    grid: 'rgba(65, 92, 130, 0.11)',
    marginLine: 'rgba(201, 50, 39, 0.18)',
    bgSketchFar: 'rgba(44, 58, 74, 0.10)',
    bgSketchMid: 'rgba(44, 58, 74, 0.17)',
    platFill: '#ECE7DC',
    platHatch: 'rgba(30, 38, 48, 0.13)',
    platStroke: '#1E2530',
    platTopAccent: '#1D5BD6',
    inkMain: '#1D5BD6',
    inkCore: '#9EC2FF',
    inkBoost: '#D48312',
    inkBoostCore: '#FFE2A8',
    runnerBody: '#1B212A',
    runnerScarf: '#1D5BD6',
    runnerBoostScarf: '#D98614',
    dropFill: '#DDA11E',
    dropGlow: 'rgba(221, 161, 30, 0.28)',
    hazardMain: '#C93227',
    hazardFill: 'rgba(201, 50, 39, 0.14)',
    windColor: 'rgba(29, 91, 214, 0.34)',
    abyssTint: 'rgba(201, 50, 39, 0.14)'
  },
  {
    id: 'blueprint',
    chapter: 'Kapitel 2',
    name: 'Architektur-Skizze',
    theme: 'light',
    startMeters: 220,
    gridMode: 'millimeter',
    paper: '#EDF2F6',
    paperShade: '#DFE8F0',
    grid: 'rgba(34, 86, 148, 0.12)',
    marginLine: 'rgba(34, 86, 148, 0.22)',
    bgSketchFar: 'rgba(28, 66, 112, 0.10)',
    bgSketchMid: 'rgba(28, 66, 112, 0.18)',
    platFill: '#E1EAF2',
    platHatch: 'rgba(24, 58, 98, 0.15)',
    platStroke: '#163150',
    platTopAccent: '#0E7490',
    inkMain: '#125E8A',
    inkCore: '#9BE0FA',
    inkBoost: '#D97706',
    inkBoostCore: '#FDE68A',
    runnerBody: '#14263D',
    runnerScarf: '#0E7490',
    runnerBoostScarf: '#D97706',
    dropFill: '#E09B16',
    dropGlow: 'rgba(224, 155, 22, 0.30)',
    hazardMain: '#C82D32',
    hazardFill: 'rgba(200, 45, 50, 0.14)',
    windColor: 'rgba(14, 116, 144, 0.36)',
    abyssTint: 'rgba(200, 45, 50, 0.15)'
  },
  {
    id: 'watercolor',
    chapter: 'Kapitel 3',
    name: 'Aquarell-Abend',
    theme: 'light',
    startMeters: 480,
    gridMode: 'dots',
    paper: '#F5ECE0',
    paperShade: '#E9D9C5',
    grid: 'rgba(116, 78, 52, 0.14)',
    marginLine: 'rgba(182, 74, 48, 0.18)',
    bgSketchFar: 'rgba(122, 74, 46, 0.11)',
    bgSketchMid: 'rgba(92, 54, 38, 0.17)',
    platFill: '#EADCC9',
    platHatch: 'rgba(78, 48, 34, 0.14)',
    platStroke: '#38251C',
    platTopAccent: '#B94A2C',
    inkMain: '#284B7A',
    inkCore: '#A9C8F2',
    inkBoost: '#C85A17',
    inkBoostCore: '#FFD8A6',
    runnerBody: '#2A1D17',
    runnerScarf: '#B94A2C',
    runnerBoostScarf: '#E08B1A',
    dropFill: '#D88D16',
    dropGlow: 'rgba(216, 141, 22, 0.32)',
    hazardMain: '#BD2626',
    hazardFill: 'rgba(189, 38, 38, 0.15)',
    windColor: 'rgba(40, 75, 122, 0.35)',
    abyssTint: 'rgba(189, 38, 38, 0.16)'
  },
  {
    id: 'nightink',
    chapter: 'Kapitel 4',
    name: 'Nacht-Tusche',
    theme: 'dark',
    startMeters: 780,
    gridMode: 'dots',
    paper: '#171C24',
    paperShade: '#11161D',
    grid: 'rgba(196, 212, 236, 0.08)',
    marginLine: 'rgba(240, 184, 76, 0.18)',
    bgSketchFar: 'rgba(210, 222, 240, 0.08)',
    bgSketchMid: 'rgba(210, 222, 240, 0.15)',
    platFill: '#222A36',
    platHatch: 'rgba(232, 240, 250, 0.12)',
    platStroke: '#DFE6F0',
    platTopAccent: '#6EA8FF',
    inkMain: '#76B0FF',
    inkCore: '#EAF3FF',
    inkBoost: '#F2BC4E',
    inkBoostCore: '#FFF3CF',
    runnerBody: '#F2F5FA',
    runnerScarf: '#76B0FF',
    runnerBoostScarf: '#F2BC4E',
    dropFill: '#F4C14B',
    dropGlow: 'rgba(244, 193, 75, 0.36)',
    hazardMain: '#FF5E57',
    hazardFill: 'rgba(255, 94, 87, 0.18)',
    windColor: 'rgba(118, 176, 255, 0.36)',
    abyssTint: 'rgba(255, 94, 87, 0.18)'
  }
];

/**
 * Fünf freischaltbare Tinten- und Schal-Stile (jeweils abgestimmt auf helles & dunkles Papier).
 */
export const INK_STYLES = [
  {
    id: 'atelier',
    name: 'Atelier-Blau',
    requirementText: 'Standard',
    unlockMeters: 0,
    unlockDrops: 0,
    swatch: '#1D5BD6',
    light: { inkMain: '#1D5BD6', inkCore: '#A3C5FF', runnerScarf: '#1D5BD6', platTopAccent: '#1D5BD6' },
    dark: { inkMain: '#76B0FF', inkCore: '#EAF3FF', runnerScarf: '#76B0FF', platTopAccent: '#6EA8FF' }
  },
  {
    id: 'emerald',
    name: 'Smaragd-Feder',
    requirementText: 'ab 150 m',
    unlockMeters: 150,
    unlockDrops: 0,
    swatch: '#0F7A5A',
    light: { inkMain: '#0F7A5A', inkCore: '#8BE2C6', runnerScarf: '#0F7A5A', platTopAccent: '#0F7A5A' },
    dark: { inkMain: '#4BD3A5', inkCore: '#DDFBF0', runnerScarf: '#4BD3A5', platTopAccent: '#4BD3A5' }
  },
  {
    id: 'carmine',
    name: 'Karmin-Tusche',
    requirementText: 'ab 350 m',
    unlockMeters: 350,
    unlockDrops: 0,
    swatch: '#B02A4A',
    light: { inkMain: '#B02A4A', inkCore: '#F7A8BA', runnerScarf: '#B02A4A', platTopAccent: '#B02A4A' },
    dark: { inkMain: '#F47B97', inkCore: '#FFE3EA', runnerScarf: '#F47B97', platTopAccent: '#F47B97' }
  },
  {
    id: 'ochre',
    name: 'Ocker-Gold',
    requirementText: 'ab 600 m',
    unlockMeters: 600,
    unlockDrops: 0,
    swatch: '#B86E0E',
    light: { inkMain: '#B86E0E', inkCore: '#FCD89D', runnerScarf: '#B86E0E', platTopAccent: '#B86E0E' },
    dark: { inkMain: '#F2B84B', inkCore: '#FFF2CE', runnerScarf: '#F2B84B', platTopAccent: '#F2B84B' }
  },
  {
    id: 'violet',
    name: 'Nacht-Violett',
    requirementText: 'ab 40 Tropfen',
    unlockMeters: 0,
    unlockDrops: 40,
    swatch: '#5B3FA6',
    light: { inkMain: '#5B3FA6', inkCore: '#C9B6FA', runnerScarf: '#5B3FA6', platTopAccent: '#5B3FA6' },
    dark: { inkMain: '#B092FF', inkCore: '#EFE8FF', runnerScarf: '#B092FF', platTopAccent: '#B092FF' }
  }
];

export function isStyleUnlocked(style, bestMeters, totalDrops) {
  return bestMeters >= style.unlockMeters && totalDrops >= style.unlockDrops;
}

export function getInkStyleById(styleId) {
  return INK_STYLES.find((s) => s.id === styleId) || INK_STYLES[0];
}

export function applyInkStyle(palette, styleId) {
  const style = getInkStyleById(styleId);
  const variant = palette.theme === 'dark' ? style.dark : style.light;
  return {
    ...palette,
    inkMain: variant.inkMain,
    inkCore: variant.inkCore,
    runnerScarf: variant.runnerScarf,
    platTopAccent: variant.platTopAccent
  };
}

/**
 * Liefert das heutige lokale Datum als Schlüssel (JJJJ-MM-TT) für die Tages-Skizze.
 */
export function getTodayDateKey() {
  const d = new Date();
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

/**
 * Deterministischer Zufallsgenerator (Mulberry32) aus einem Text-Seed.
 */
export function createSeededRng(seedStr) {
  let h = 2166136261;
  for (let i = 0; i < seedStr.length; i++) {
    h ^= seedStr.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  let a = h >>> 0;
  return function nextRand() {
    a |= 0;
    a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function parseColor(str) {
  if (str.startsWith('#')) {
    const hex = str.slice(1);
    const num = parseInt(hex, 16);
    return [(num >> 16) & 255, (num >> 8) & 255, num & 255, 1];
  }
  const m = str.match(/rgba?\(([^)]+)\)/);
  if (!m) return [0, 0, 0, 1];
  const parts = m[1].split(',').map((s) => parseFloat(s.trim()));
  return [parts[0] || 0, parts[1] || 0, parts[2] || 0, parts[3] ?? 1];
}

function lerpColor(aStr, bStr, t) {
  const a = parseColor(aStr);
  const b = parseColor(bStr);
  const r = Math.round(a[0] + (b[0] - a[0]) * t);
  const g = Math.round(a[1] + (b[1] - a[1]) * t);
  const bl = Math.round(a[2] + (b[2] - a[2]) * t);
  const al = +(a[3] + (b[3] - a[3]) * t).toFixed(3);
  return al >= 0.999 ? `rgb(${r}, ${g}, ${bl})` : `rgba(${r}, ${g}, ${bl}, ${al})`;
}

const COLOR_KEYS = [
  'paper', 'paperShade', 'grid', 'marginLine',
  'bgSketchFar', 'bgSketchMid',
  'platFill', 'platHatch', 'platStroke', 'platTopAccent',
  'inkMain', 'inkCore', 'inkBoost', 'inkBoostCore',
  'runnerBody', 'runnerScarf', 'runnerBoostScarf',
  'dropFill', 'dropGlow',
  'hazardMain', 'hazardFill', 'windColor', 'abyssTint'
];

export function getZoneIndexForMeters(meters) {
  if (meters < ZONES[1].startMeters) return 0;
  if (meters < ZONES[2].startMeters) return 1;
  if (meters < ZONES[3].startMeters) return 2;
  const extra = meters - ZONES[3].startMeters;
  if (extra < 340) return 3;
  return Math.floor((extra - 340) / 340) % ZONES.length;
}

export function createPaletteState() {
  return {
    currentIdx: 0,
    fromZone: ZONES[0],
    toZone: ZONES[0],
    blend: 1,
    palette: { ...ZONES[0] }
  };
}

export function updatePaletteState(state, targetIdx, dt, styleId = 'atelier') {
  if (targetIdx !== state.currentIdx) {
    state.fromZone = { ...state.palette };
    state.toZone = applyInkStyle(ZONES[targetIdx], styleId);
    state.currentIdx = targetIdx;
    state.blend = 0;
  }

  if (state.blend < 1) {
    state.blend = Math.min(1, state.blend + dt * 1.15);
    const eased = state.blend * state.blend * (3 - 2 * state.blend);
    const out = {
      id: state.toZone.id,
      chapter: state.toZone.chapter,
      name: state.toZone.name,
      theme: eased > 0.45 ? state.toZone.theme : state.fromZone.theme,
      gridMode: eased > 0.5 ? state.toZone.gridMode : state.fromZone.gridMode
    };
    for (const k of COLOR_KEYS) {
      out[k] = lerpColor(state.fromZone[k], state.toZone[k], eased);
    }
    state.palette = out;
  } else {
    state.palette = applyInkStyle(ZONES[state.currentIdx], styleId);
  }
  return state.palette;
}

/**
 * Erzeugt einmalig eine kleine gekachelte Papierfaser-Textur für 60-FPS-Rendering.
 */
export function createPaperGrainPattern(ctx) {
  const tile = document.createElement('canvas');
  tile.width = 160;
  tile.height = 160;
  const tctx = tile.getContext('2d');

  let seed = 4219;
  const rand = () => {
    seed = (seed * 16807) % 2147483647;
    return (seed - 1) / 2147483646;
  };

  for (let i = 0; i < 650; i++) {
    const x = rand() * tile.width;
    const y = rand() * tile.height;
    const dark = rand() > 0.45;
    tctx.fillStyle = dark ? 'rgba(20, 24, 30, 0.028)' : 'rgba(255, 255, 255, 0.032)';
    tctx.fillRect(x, y, 1 + rand() * 1.5, 1 + rand() * 1.2);
  }

  tctx.lineWidth = 0.7;
  for (let i = 0; i < 36; i++) {
    const x = rand() * tile.width;
    const y = rand() * tile.height;
    const len = 4 + rand() * 9;
    const ang = rand() * Math.PI * 2;
    tctx.strokeStyle = rand() > 0.5 ? 'rgba(30, 35, 42, 0.025)' : 'rgba(255, 255, 255, 0.025)';
    tctx.beginPath();
    tctx.moveTo(x, y);
    tctx.lineTo(x + Math.cos(ang) * len, y + Math.sin(ang) * len);
    tctx.stroke();
  }

  return ctx.createPattern(tile, 'repeat');
}
