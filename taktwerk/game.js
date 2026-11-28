import {
  CitySim, HALLS, BUILDINGS, RESEARCH, PAINTS, PERSONAL, STATION_UP, CITY_TIERS, SPAN, GAP,
  TOOLS, SUPPLY_ITEMS, SUPPLY_CONSUMERS, FAULT_TYPES,
  CUSTOM_DRIVES, CUSTOM_TRIMS, PRICE_STRATEGIES, LOAN_OFFERS, VEHICLE_DRIVE_SPECS
} from './line.mjs';
import { world } from './world.js';
import { SoundEngine } from './audio.js';

const SAVE_KEY = 'taktwerk.montage.v1';
const AUDIO_KEY = 'taktwerk.audio.v1';
const $ = s => document.querySelector(s);
const eur = n => Math.floor(n).toLocaleString('de-DE') + ' €';
const fmtNum = n => Math.floor(n).toLocaleString('de-DE');
const fmtTakt = s => (s > 0.2 ? s.toFixed(1).replace('.', ',') + ' s/Stk' : '—');
const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

function readSave() {
  try {
    return JSON.parse(localStorage.getItem(SAVE_KEY) || 'null');
  } catch {
    return null;
  }
}

let game = new CitySim(readSave());
const room = world($('#viewport'));
const sound = new SoundEngine();

try {
  const savedAudio = localStorage.getItem(AUDIO_KEY);
  if (savedAudio === 'off') sound.enabled = false;
} catch {}

// DOM references
const el = {
  tierLabel: $('#tierLabel'),
  navHall: $('#navHall'),
  navCampus: $('#navCampus'),
  navCity: $('#navCity'),
  navHq: $('#navHq'),
  navTrack: $('#navTrack'),
  buildBtn: $('#buildBtn'),
  contractBtn: $('#contractBtn'),
  contractBadge: $('#contractBadge'),
  faultAlertBtn: $('#faultAlertBtn'),
  faultCount: $('#faultCount'),
  cash: $('#cash'),
  powerBox: $('#powerBox'),
  power: $('#power'),
  adminBtn: $('#adminBtn'),
  helpBtn: $('#helpBtn'),

  supplyTicker: $('#supplyTicker'),

  hallHud: $('#hallHud'),
  autoGoal: $('#autoGoal'),
  hallSelect: $('#hallSelect'),
  nr: $('#nr'),
  mode: $('#mode'),
  stationJump: $('#stationJump'),
  stName: $('#stName'),
  taktRow: $('#taktRow'),
  wearRow: $('#wearRow'),
  wearText: $('#wearText'),
  wearFill: $('#wearFill'),
  steps: $('#steps'),
  cardActions: $('#cardActions'),
  buf: $('#buf'),
  pay: $('#pay'),
  targets: $('#targets'),
  worktip: $('#worktip'),
  tip: $('#tip'),
  fill: $('#fill'),
  zone: $('#zone'),
  needle: $('#needle'),
  toolBar: $('#toolBar'),

  campusHud: $('#campusHud'),
  cartTag: $('#cartTag'),
  toggleCartBtn: $('#toggleCartBtn'),
  campusToMapBtn: $('#campusToMapBtn'),

  hqHud: $('#hqHud'),
  hqRevRate: $('#hqRevRate'),
  hqModelTitle: $('#hqModelTitle'),
  hqSub: $('#hqSub'),
  openHqTermBtn: $('#openHqTermBtn'),
  hqExitBtn: $('#hqExitBtn'),

  trackHud: $('#trackHud'),
  trackCertTag: $('#trackCertTag'),
  trackCarSelect: $('#trackCarSelect'),
  trackKmh: $('#trackKmh'),
  trackCpText: $('#trackCpText'),
  trackLapText: $('#trackLapText'),
  trackTopText: $('#trackTopText'),
  trackResetBtn: $('#trackResetBtn'),
  trackExitBtn: $('#trackExitBtn'),

  cityHud: $('#cityHud'),
  citySpeedTag: $('#citySpeedTag'),
  cityTitle: $('#cityTitle'),
  citySub: $('#citySub'),
  cityIncome: $('#cityIncome'),
  cityPop: $('#cityPop'),
  cityShipped: $('#cityShipped'),
  cityRep: $('#cityRep'),
  plotCard: $('#plotCard'),
  camZoomIn: $('#camZoomIn'),
  camZoomOut: $('#camZoomOut'),
  camRotate: $('#camRotate'),
  camReset: $('#camReset'),

  promptBar: $('#promptBar'),
  notice: $('#notice'),
  hint: $('#hint'),
  quickModeBtn: $('#quickModeBtn'),
  lineBtn: $('#lineBtn'),
  stick: $('#stick'),
  overlay: $('#overlay'),
  sheet: $('#sheet')
};

// App UI state
let sheetOpen = null; // null | 'build' | 'hq' | 'contracts' | 'admin' | 'help' | 'unlocked'
let buildTab = 'stations'; // 'stations' | 'city' | 'logistics' | 'research' | 'player' | 'line'
let hqTab = 'model'; // 'model' | 'finance' | 'logistics'
let buildHallId = game.activeHallId;
let selectedPlot = null; // { type: 'hall'|'building'|'hq'|'track', id: string, key: string }
let confirmReset = false;
let adminFeedback = { text: '', err: false };
let drag = null;
let holdWork = null;
let holdRepair = null;
let activePrompt = null;
let targetNodes = new Map();
let noticeTimer = 0;
let savedChange = -1;
let lastHudKey = '';
let lastStationKey = '';
let lastSelectKey = '';
let lastTrackSelectKey = '';
let lastSupplyKey = '';

function saveGame() {
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify(game.snapshot()));
    savedChange = game.changed;
  } catch {}
}

function say(msg) {
  el.notice.textContent = msg;
  el.notice.classList.add('show');
  clearTimeout(noticeTimer);
  noticeTimer = setTimeout(() => el.notice.classList.remove('show'), 3000);
}

// =========================================================================
// HELD TOOL INVENTORY (1-5)
// =========================================================================
function renderToolBar() {
  const cur = room.getTool();
  el.toolBar.innerHTML = TOOLS.map(t => `
    <button type="button" class="tool-slot ${t.id === cur ? 'active' : ''}" data-tool="${t.id}" title="${esc(t.name)} (Taste ${t.key})">
      <span class="tool-key">${esc(t.key)}</span>
      <i class="tool-dot" style="background:${t.color}"></i>
      <span class="tool-label">${esc(t.short)}</span>
    </button>
  `).join('');
}

function selectTool(id, silent = false) {
  if (!TOOLS.some(t => t.id === id)) return;
  const changed = room.getTool() !== id;
  room.setTool(id);
  if (changed && !silent) sound.toolSwap();
  renderToolBar();
}

el.toolBar.addEventListener('click', e => {
  const btn = e.target.closest('[data-tool]');
  if (!btn) return;
  sound.unlock();
  selectTool(btn.dataset.tool, false);
});

renderToolBar();

// =========================================================================
// MODE SWITCHING (hall, campus, city, hq, track)
// =========================================================================
function replaceSimulation(rawObj) {
  drag = null;
  holdWork = null;
  holdRepair = null;
  selectedPlot = null;
  room.clearCitySelection();
  game = new CitySim(rawObj);
  buildHallId = game.activeHallId;
  saveGame();
  lastHudKey = '';
  lastStationKey = '';
  lastSelectKey = '';
  lastTrackSelectKey = '';
  lastSupplyKey = '';
  if (!game.cityUnlocked && room.getMode() !== 'hall') {
    setMode('hall');
  } else if (room.getMode() === 'hall') {
    room.visit(0);
  }
  syncHallSelect();
  syncTrackCarSelect();
  updatePlotCard();
  if (sheetOpen) renderSheet();
}

function getDefaultTrackHallId() {
  if (VEHICLE_DRIVE_SPECS[game.activeHallId] && game.hallMap[game.activeHallId]?.unlocked) {
    return game.activeHallId;
  }
  if (game.hallMap[game.customModel.baseHall]?.unlocked) {
    return game.customModel.baseHall;
  }
  return HALLS[0].id;
}

function paintForTrack(hallId) {
  if (game.customModel.baseHall === hallId) return game.customModel.paint;
  return game.hallMap[hallId]?.paint || 'sage';
}

function setMode(mode, opts = {}) {
  sound.unlock();
  if (mode !== 'hall' && !game.cityUnlocked) {
    const done = game.firstLineAutoCount();
    say(`Automatisiere erst alle 4 Stationen von Werk I (${done}/4 Roboter aktiv), dann öffnet das Werksgelände!`);
    return;
  }
  sound.click();
  drag = null;
  holdWork = null;
  holdRepair = null;
  activePrompt = null;
  el.promptBar.hidden = true;
  clearTargets();
  el.worktip.hidden = true;

  if (mode === 'campus') {
    room.enterCampus(opts.fromId ?? null);
  } else if (mode === 'hq') {
    room.enterHq();
  } else if (mode === 'track') {
    const vId = opts.hallId && VEHICLE_DRIVE_SPECS[opts.hallId] && game.hallMap[opts.hallId]?.unlocked
      ? opts.hallId
      : getDefaultTrackHallId();
    room.enterTrack(vId, paintForTrack(vId));
    syncTrackCarSelect(vId);
  } else {
    room.setMode(mode);
  }

  el.hallHud.hidden = mode !== 'hall';
  el.campusHud.hidden = mode !== 'campus';
  el.cityHud.hidden = mode !== 'city';
  el.hqHud.hidden = mode !== 'hq';
  el.trackHud.hidden = mode !== 'track';

  el.navHall.classList.toggle('active', mode === 'hall');
  el.navCampus.classList.toggle('active', mode === 'campus');
  el.navCity.classList.toggle('active', mode === 'city');
  el.navHq.classList.toggle('active', mode === 'hq');
  el.navTrack.classList.toggle('active', mode === 'track');

  el.quickModeBtn.textContent = mode === 'hall' ? 'Werksgelände' : mode === 'city' ? 'Werksgelände' : 'Zur Montage';

  if (mode === 'hall') {
    room.clearCitySelection();
    selectedPlot = null;
    el.plotCard.hidden = true;
    room.visit(opts.stationIdx ?? room.nearest());
    el.hint.textContent = game.cityUnlocked
      ? 'WASD laufen · Maus ziehen umsehen · 1–5 Werkzeug (+12% Bonus) · E Werkshof-Tor · M Stadt-Karte'
      : 'WASD laufen · Maus ziehen umsehen · 1–5 Werkzeug · Schrauben/Einsetzen/Prüfen bis 4/4 Roboter laufen';
  } else if (mode === 'campus') {
    updateCampusHud();
    el.hint.textContent = 'WASD laufen/fahren · Maus ziehen umsehen · F Elektrokarren ein-/aussteigen · E Tor / HQ / Teststrecke betreten';
  } else if (mode === 'hq') {
    el.hint.textContent = 'WASD im Showroom laufen · Maus ziehen umsehen · E Konzern-Terminal (Eigenes Modell & Finanzen) oder Ausgang';
  } else if (mode === 'track') {
    el.hint.textContent = 'W/S Gas & Bremse · A/D Lenken · Leertaste Handbremse · R Neustart · Alle 8 Tore fahren für +15 % Zertifizierung!';
  } else {
    updatePlotCard();
    el.hint.textContent = 'Klick Baufeld inspizieren · Ziehen verschieben · Rechtsklick/Q/E drehen · Mausrad zoomen · Doppelklick betreten';
  }
  lastStationKey = '';
}

function enterHall(hallId, stationIdx = 0) {
  if (!game.setActiveHall(hallId)) return;
  buildHallId = hallId;
  setMode('hall', { stationIdx });
  saveGame();
  say(game.activeHall.def.name + ' betreten');
}

function openSheet(kind, tab = null) {
  sound.unlock();
  sound.click();
  if (kind === 'build' && tab) buildTab = tab;
  if (kind === 'hq' && tab) hqTab = tab;
  if ((kind === 'contracts' || kind === 'hq') && !game.cityUnlocked) {
    say('Schaltet sich frei, sobald dein erstes Band (Werk I) vollautomatisiert läuft.');
    return;
  }
  sheetOpen = kind;
  confirmReset = false;
  adminFeedback = { text: '', err: false };
  if (!game.hallMap[buildHallId]?.unlocked) buildHallId = game.activeHallId;
  el.overlay.hidden = false;
  el.promptBar.hidden = true;
  renderSheet();
}

function closeSheet() {
  if (!sheetOpen) return;
  sheetOpen = null;
  confirmReset = false;
  el.overlay.hidden = true;
}

function clearTargets() {
  for (const node of targetNodes.values()) node.remove();
  targetNodes.clear();
}

function syncHallSelect() {
  const unlocked = game.halls.filter(h => h.unlocked);
  el.hallSelect.hidden = unlocked.length <= 1;
  const key = unlocked.map(h => h.id).join(',') + '|' + game.activeHallId;
  if (key === lastSelectKey) return;
  lastSelectKey = key;
  el.hallSelect.innerHTML = unlocked
    .map(h => `<option value="${h.id}"${h.id === game.activeHallId ? ' selected' : ''}>${esc(h.def.code + ' · ' + h.def.short)}</option>`)
    .join('');
}

function syncTrackCarSelect(forceId = null) {
  const unlockedV = game.vehicleHalls.filter(h => h.unlocked);
  const activeId = forceId || room.getTrackState().hallId;
  const key = unlockedV.map(h => `${h.id}:${game.certifiedHalls[h.id] ? 1 : 0}`).join(',') + '|' + activeId + '|' + game.customModel.baseHall + '|' + game.customModel.name;
  if (key === lastTrackSelectKey) return;
  lastTrackSelectKey = key;
  el.trackCarSelect.innerHTML = unlockedV.map(h => {
    const isFlagship = game.customModel.baseHall === h.id;
    const cert = game.certifiedHalls[h.id] ? ' ✓' : '';
    const label = isFlagship ? `${game.customModel.name} (${h.def.code})${cert}` : `${h.def.code} · ${h.def.vehicle}${cert}`;
    return `<option value="${h.id}"${h.id === activeId ? ' selected' : ''}>${esc(label)}</option>`;
  }).join('');
}

function updateCampusHud() {
  const inCart = room.isInCart();
  el.cartTag.textContent = inCart ? 'E-Karren aktiv' : 'Zu Fuß';
  el.cartTag.className = 'mode-tag ' + (inCart ? 'warn' : 'ok');
  el.toggleCartBtn.textContent = inCart ? 'Aussteigen [F]' : 'E-Karren fahren [F]';
}

function triggerPrompt(p) {
  if (!p) return;
  sound.unlock();
  if (p.kind === 'toCampus') {
    setMode('campus', { fromId: p.id || game.activeHallId });
  } else if (p.kind === 'enterHall') {
    enterHall(p.id, 0);
  } else if (p.kind === 'enterHq') {
    setMode('hq');
  } else if (p.kind === 'enterTrack') {
    setMode('track');
  } else if (p.kind === 'hqTerminal') {
    openSheet('hq');
  }
}

function statusMeta(st) {
  switch (st) {
    case 'running': return { label: 'Läuft', cls: 'ok' };
    case 'recording': return { label: 'Programmierung', cls: 'warn' };
    case 'fault': return { label: 'Störung!', cls: 'bad' };
    case 'blocked': return { label: 'Stau am Ausgang', cls: 'bad' };
    case 'starved': return { label: 'Wartet auf Zulauf', cls: 'warn' };
    case 'waiting': return { label: 'Teil rollt an', cls: '' };
    case 'locked': return { label: 'Gesperrt', cls: '' };
    default: return { label: 'Bereit', cls: '' };
  }
}

// =========================================================================
// CITY PLOT INSPECTOR
// =========================================================================
function updatePlotCard() {
  if (room.getMode() !== 'city' || !selectedPlot) {
    el.plotCard.hidden = true;
    return;
  }
  el.plotCard.hidden = false;

  if (selectedPlot.type === 'hq') {
    const rev = game.revenuePerMinute();
    el.plotCard.innerHTML = `
      <div class="plot-head">
        <div class="plot-title">
          <span class="st-badge">HQ</span>
          <h3>Konzernzentrale &amp; Showroom</h3>
        </div>
        <button type="button" data-plot-act="close" aria-label="Schließen">×</button>
      </div>
      <p class="plot-desc">Begehbarer Glas-Showroom mit 3 Fahrzeug-Drehtellern und deinem Konzern-Terminal für Modell-Konfiguration, Kredite und Lieferketten.</p>
      <div class="plot-meta">
        <span>Flaggschiff: <strong>${esc(game.customModel.name)}</strong></span>
        <span>Live-Umsatz: ${eur(rev)}/Min · Offener Kredit: ${eur(game.loanDebt)}</span>
      </div>
      <div class="plot-actions">
        <button type="button" class="primary" data-plot-act="enterHq">Showroom betreten</button>
        <button type="button" data-plot-act="openHqTerm">Konzern-Terminal</button>
      </div>
    `;
    return;
  }

  if (selectedPlot.type === 'track') {
    const certCount = Object.keys(game.certifiedHalls).filter(k => game.certifiedHalls[k]).length;
    el.plotCard.innerHTML = `
      <div class="plot-head">
        <div class="plot-title">
          <span class="st-badge">TEST</span>
          <h3>Probefahrt-Teststrecke</h3>
        </div>
        <button type="button" data-plot-act="close" aria-label="Schließen">×</button>
      </div>
      <p class="plot-desc">Fahre deine selbst gefertigten Fahrzeuge in der 3D-Cockpit-Perspektive durch 8 Prüf-Tore. Jede zertifizierte Baureihe bringt dauerhaft +15 % Verkaufswert!</p>
      <div class="plot-meta">
        <span>Zertifizierte Fahrzeuglinien: ${certCount} / ${HALLS.length}</span>
      </div>
      <div class="plot-actions">
        <button type="button" class="primary" data-plot-act="enterTrack">Probefahrt starten</button>
      </div>
    `;
    return;
  }

  if (selectedPlot.type === 'hall') {
    const hall = game.hallMap[selectedPlot.id];
    const def = hall.def;
    const openCount = hall.stations.filter(s => s.open).length;
    const autoCount = hall.stations.filter(s => s.auto).length;
    const faultCount = hall.stations.filter(s => s.fault).length;
    const paint = PAINTS.find(p => p.id === hall.paint) || PAINTS[0];
    const check = game.canUnlockHall(hall.id);
    const price = game.hallPrice(hall.id);
    const reqNames = def.requires.map(r => BUILDINGS.find(b => b.id === r)?.short || r).join(', ');
    const cert = !!game.certifiedHalls[hall.id];
    const sup = game.supplyStatusFor(hall.id);

    el.plotCard.innerHTML = `
      <div class="plot-head">
        <div class="plot-title">
          <span class="st-badge">${esc(def.code)}</span>
          <h3>${esc(def.name)}</h3>
        </div>
        <button type="button" data-plot-act="close" aria-label="Schließen">×</button>
      </div>
      <p class="plot-desc">${esc(def.desc)}</p>
      <div class="plot-meta">
        <span>Status: ${hall.unlocked ? (faultCount ? `${faultCount} Störung aktiv!` : 'In Betrieb') : 'Freies Baufeld'}</span>
        <span>Strombedarf: ${def.power} MW${cert ? ' · Zertifiziert (+15 %)' : ''}</span>
        ${hall.unlocked
          ? `<span>Stationen: ${openCount}/4 · Roboter aktiv: ${autoCount}/4 · Ausgeliefert: ${fmtNum(hall.shipped)}</span>
             <span>Lack: ${esc(paint.name)} · Zulieferung: ${sup.ownChain ? 'Werkskette (+28 %)' : sup.supplied ? 'Lager (+12 %)' : 'Notkauf (−10 %)'}</span>`
          : (reqNames ? `<span>Voraussetzung: ${esc(reqNames)}</span>` : '<span>Sofort baubar</span>')
        }
      </div>
      <div class="plot-actions">
        ${hall.unlocked
          ? `<button type="button" class="primary" data-plot-act="enter" data-id="${hall.id}">Werkhalle betreten</button>
             <button type="button" data-plot-act="manageHall" data-id="${hall.id}">Stationen</button>
             <button type="button" data-plot-act="testHall" data-id="${hall.id}">Testfahren</button>`
          : `<button type="button" class="primary" data-plot-act="unlockHall" data-id="${hall.id}" ${check.ok ? '' : 'disabled'}>
               Werkhalle errichten (${eur(price)})
             </button>
             ${!check.ok && check.reason ? `<span class="tag warn">${esc(check.reason)}</span>` : ''}`
        }
      </div>
    `;
    return;
  }

  const def = BUILDINGS.find(b => b.id === selectedPlot.id);
  if (!def) return;
  const hall = game.hallMap[def.id];
  const lv = game.buildings[def.id] || 0;
  const maxed = lv >= def.max;
  const price = game.buildingPrice(def.id);
  const canAfford = !maxed && game.money >= price;
  const openCount = hall ? hall.stations.filter(s => s.open).length : 0;
  const autoCount = hall ? hall.stations.filter(s => s.auto).length : 0;

  el.plotCard.innerHTML = `
    <div class="plot-head">
      <div class="plot-title">
        <span class="st-badge">${esc(def.code)}</span>
        <h3>${esc(def.name)}</h3>
      </div>
      <button type="button" data-plot-act="close" aria-label="Schließen">×</button>
    </div>
    <p class="plot-desc">${esc(def.desc)}</p>
    <div class="plot-meta">
      <span>Stufe: ${lv} / ${def.max}</span>
      ${lv > 0
        ? `<span>Band: ${openCount}/4 Stationen · Roboter aktiv: ${autoCount}/4 · Produziert: ${fmtNum(hall.shipped)}</span><span>${esc(def.effect(lv))}</span>`
        : `<span>Noch nicht gebaut · Eigenes Produktionsband ab Stufe 1</span><span>${esc(def.effect(1))}</span>`
      }
    </div>
    <div class="plot-actions">
      ${lv > 0
        ? `<button type="button" class="primary" data-plot-act="enter" data-id="${def.id}">Anlage betreten</button>
           <button type="button" data-plot-act="manageHall" data-id="${def.id}">Stationen &amp; Roboter</button>`
        : ''
      }
      ${!maxed
        ? `<button type="button" class="${lv === 0 ? 'primary' : ''}" data-plot-act="buyBuilding" data-id="${def.id}" ${canAfford ? '' : 'disabled'}>
             ${lv === 0 ? 'Anlage bauen' : 'Ausbauen St. ' + (lv + 1)} (${eur(price)})
           </button>`
        : '<span class="tag ok">Maximal ausgebaut</span>'
      }
      ${def.id === 'akademie' && lv > 0 ? '<button type="button" data-plot-act="openResearch">Forschung</button>' : ''}
    </div>
  `;
}

// =========================================================================
// SHARED LOGISTICS & MAINTENANCE HTML RENDERER
// =========================================================================
function buildLogisticsHtml() {
  const faults = game.activeFaults();
  const maintCost = game.maintenancePrice();
  const maintMax = game.maintenanceTeam >= 3;
  let html = '';

  if (faults.length > 0) {
    html += `<div class="section-title">Aktive Störungen (${faults.length})</div>`;
    html += `<div class="grid">` + faults.map(f => {
      const fd = FAULT_TYPES.find(x => x.id === f.fault) || FAULT_TYPES[0];
      return `<div class="panel-card highlight">
        <div class="card-top">
          <h3>${esc(f.code + ' · ' + f.hallName)} (St. 0${f.i + 1})</h3>
          <span class="tag bad">${esc(fd.name)}</span>
        </div>
        <p class="desc">${esc(fd.desc)}</p>
        <div class="btn-row">
          <button type="button" class="primary" data-act="goto" data-hall="${f.hallId}" data-i="${f.i}">Zur Störung &amp; reparieren</button>
        </div>
      </div>`;
    }).join('') + `</div>`;
  }

  html += `<div class="section-title">Instandhaltung &amp; Schicht-Wartung</div>`;
  html += `<div class="panel-card ${maintMax ? 'done' : 'highlight'}">
    <div class="card-top">
      <h3>Werks-Instandhaltungsteam</h3>
      <span class="tag ${game.maintenanceTeam > 0 ? 'ok' : 'warn'}">Stufe ${game.maintenanceTeam} / 3</span>
    </div>
    <p class="desc">Automatisierte Stationen nutzen sich im Dauerbetrieb ab. Du kannst Störungen selbst in First-Person am Takt-Terminal reparieren — oder ein Instandhaltungsteam einstellen, das Verschleiß verlangsamt und Störungen selbstständig behebt.</p>
    <div class="stat-line">${game.maintenanceTeam === 0
      ? 'Kein Team aktiv — du reparierst Störungen manuell in der Halle.'
      : game.maintenanceTeam === 1
      ? '1 Techniker-Trupp aktiv: reduziert Verschleiß und behebt Störungen langsam automatisch.'
      : game.maintenanceTeam === 2
      ? '2 Schicht-Trupps aktiv: deutliche Verschleiß-Reduktion & schnelle Auto-Reparatur.'
      : 'Vollbesetzte Werks-Instandhaltung: minimale Abnutzung & Sofort-Diagnose auf allen 12 Bändern!'}</div>
    <div class="btn-row">
      <button type="button" class="primary" data-act="buyMaintenance" ${!maintMax && game.money >= maintCost ? '' : 'disabled'}>
        ${maintMax ? 'Maximal besetzt' : `Team vergrößern St. ${game.maintenanceTeam + 1} (${eur(maintCost)})`}
      </button>
    </div>
  </div>`;

  html += `<div class="section-title">Physische Lieferkette &amp; Rohstofflager</div>`;
  html += `<div class="stat-line">Eigene Zuliefer-Bänder (Presswerk, Lackiererei, Batteriewerk, Akademie, Bahnhof) füllen dein Lager kostenlos und bringen <strong>+28 % Verkaufsmarge &amp; +15 % Takt</strong>. Bei Engpass kannst du hier nachbestellen.</div>`;
  html += `<div class="grid">` + SUPPLY_ITEMS.map(item => {
    const qty = Math.floor(game.stock[item.id] || 0);
    const prodLv = game.buildings[item.producer] || 0;
    const prodDef = BUILDINGS.find(b => b.id === item.producer);
    const cost = Math.ceil(item.batchCost * game.costDiscount());
    return `<div class="panel-card ${qty < 4 ? 'highlight' : prodLv > 0 ? 'done' : ''}">
      <div class="card-top">
        <h3><i style="display:inline-block;width:10px;height:10px;border-radius:2px;background:${item.color};margin-right:6px"></i>${esc(item.name)}</h3>
        <span class="tag ${qty < 4 ? 'bad' : 'ok'}">${qty} ${esc(item.unit)}</span>
      </div>
      <div class="stat-line">Zuliefer-Werk: <strong>${esc(prodDef?.short || item.producer)}</strong> (${prodLv > 0 ? 'Stufe ' + prodLv + ' aktiv' : 'noch nicht gebaut'})</div>
      <div class="btn-row">
        <button type="button" class="primary" data-act="orderSupply" data-id="${item.id}" ${game.money >= cost ? '' : 'disabled'}>
          +${item.batchQty} ${esc(item.unit)} bestellen (${eur(cost)})
        </button>
        ${prodLv > 0 ? `<button type="button" data-act="goto" data-hall="${item.producer}" data-i="0">Zum Werk</button>` : ''}
      </div>
    </div>`;
  }).join('') + `</div>`;

  return html;
}

// =========================================================================
// SHEETS (AUSBAU, HQ-TERMINAL, AUFTRÄGE, ADMIN, HANDBUCH, FREISCHALTUNG)
// =========================================================================
function renderSheet() {
  if (!sheetOpen) return;
  if (sheetOpen === 'build') renderBuildSheet();
  else if (sheetOpen === 'hq') renderHqSheet();
  else if (sheetOpen === 'contracts') renderContractsSheet();
  else if (sheetOpen === 'admin') renderAdminSheet();
  else if (sheetOpen === 'help') renderHelpSheet();
  else if (sheetOpen === 'unlocked') renderUnlockedSheet();
}

function renderUnlockedSheet() {
  el.sheet.innerHTML = `
    <div class="sheet-head">
      <h2>Band 1 vollautomatisiert — Industriekonzern freigeschaltet!</h2>
      <button type="button" class="close-btn" data-act="close">Schließen</button>
    </div>
    <div class="sheet-body">
      <div class="panel-card done">
        <div class="card-top">
          <h3>Dein erstes Autowerk läuft selbstständig (4/4 Roboter aktiv)</h3>
          <span class="tag ok">Phase 2 erreicht</span>
        </div>
        <p class="desc">Alle vier Stationen von Werk I fertigen und liefern deine V8-Klassiker jetzt vollautomatisch aus. Ab sofort steht dir das gesamte 3D-Werksgelände offen:</p>
        <div class="stat-line">• <strong>Frei begehbares 3D-Werksgelände:</strong> Tritt durch das Werkshof-Tor hinaus, fahre mit dem <strong>E-Karren [F]</strong> und betritt jedes Werk direkt durch das Hallentor.</div>
        <div class="stat-line">• <strong>Konzern-HQ &amp; Showroom:</strong> Konfiguriere dein eigenes Flaggschiff-Automodell, steuere Kredite und verfolge den Live-Umsatz.</div>
        <div class="stat-line">• <strong>Cockpit-Teststrecke:</strong> Fahre deine eigenen Fahrzeuge selbst über den Prüfkurs und zertifiziere jede Baureihe für <strong>+15 % Verkaufswert</strong>!</div>
        <div class="stat-line">• <strong>Physische Lieferketten &amp; 12 eigene Bänder:</strong> Presswerk, Lackiererei, Batteriewerk, Akademie &amp; Bahnhof beliefern deine Fahrzeugwerke per Werks-LKW.</div>
        <div class="btn-row" style="margin-top:8px">
          <button type="button" class="primary" data-act="goCampusNow">Jetzt aufs 3D-Werksgelände gehen</button>
          <button type="button" data-act="goCityNow">Zur Stadt-Karte</button>
          <button type="button" data-act="close">In Werk I bleiben</button>
        </div>
      </div>
    </div>
  `;
}

function renderHqSheet() {
  const tabs = [
    ['model', 'Eigenes Automodell'],
    ['finance', 'Bilanz & Kredite'],
    ['logistics', 'Lieferkette & Wartung']
  ];
  let body = '';

  if (hqTab === 'model') {
    const cm = game.customModel;
    const unlockedV = game.vehicleHalls.filter(h => h.unlocked);
    const valPct = Math.round(game.customModelValueMult(cm.baseHall) * 100);
    const taktPct = Math.round(game.customModelTaktMult(cm.baseHall) * 100);
    const cert = !!game.certifiedHalls[cm.baseHall];
    const rec = game.testRecords[cm.baseHall];

    body += `<div class="panel-card highlight">
      <div class="card-top">
        <h3>Flaggschiff: ${esc(cm.name)}</h3>
        <span class="tag ${cert ? 'ok' : 'warn'}">${cert ? 'Zertifiziert (+15 %)' : 'Unzertifiziert'}</span>
      </div>
      <div class="stat-line">Wert-Faktor auf Basis-Werk: <strong>${valPct} %</strong> · Takt-Faktor: <strong>${taktPct} %</strong>${rec ? ` · Rundenrekord: ${rec.bestLap.toFixed(1).replace('.', ',')} s (${rec.topKmh} km/h)` : ''}</div>
      <div class="admin-input-row" style="margin-top:6px">
        <input type="text" id="hqModelNameInput" maxlength="26" value="${esc(cm.name)}" placeholder="Modellname eingeben">
        <button type="button" class="primary" data-hq="saveName">Namen übernehmen</button>
      </div>
      <div class="btn-row" style="margin-top:4px">
        <button type="button" class="primary" data-act="testHall" data-id="${cm.baseHall}">Flaggschiff auf Teststrecke fahren</button>
        <button type="button" data-act="goto" data-hall="${cm.baseHall}" data-i="0">Basis-Werkhalle betreten</button>
      </div>
    </div>`;

    body += `<div class="section-title">1. Basis-Plattform (Produzierende Werkhalle)</div>`;
    body += `<div class="btn-row">` + unlockedV.map(h =>
      `<button type="button" class="${cm.baseHall === h.id ? 'dark' : ''}" data-hq="setBase" data-val="${h.id}">${esc(h.def.code + ' · ' + h.def.vehicle)}</button>`
    ).join('') + `</div>`;

    body += `<div class="section-title">2. Antriebsstrang</div>`;
    body += `<div class="grid">` + CUSTOM_DRIVES.map(d => {
      const reqOk = !d.requires || (game.buildings[d.requires] || 0) > 0;
      const reqName = d.requires ? BUILDINGS.find(b => b.id === d.requires)?.short : '';
      const active = cm.drive === d.id;
      return `<div class="panel-card ${active ? 'done' : ''}">
        <div class="card-top">
          <h3>${esc(d.name)}</h3>
          <span class="tag ${active ? 'ok' : reqOk ? '' : 'warn'}">${active ? 'Gewählt' : reqOk ? Math.round(d.valMult * 100) + ' % Wert' : 'Benötigt ' + esc(reqName)}</span>
        </div>
        <p class="desc">${esc(d.desc)}</p>
        <div class="btn-row">
          <button type="button" class="${active ? 'dark' : 'primary'}" data-hq="setDrive" data-val="${d.id}" ${reqOk && !active ? '' : 'disabled'}>
            ${active ? 'Aktiv' : 'Auswählen'}
          </button>
        </div>
      </div>`;
    }).join('') + `</div>`;

    body += `<div class="section-title">3. Ausstattungslinie &amp; Preisstrategie</div>`;
    body += `<div class="grid">` + CUSTOM_TRIMS.map(t => {
      const active = cm.trim === t.id;
      return `<div class="panel-card ${active ? 'done' : ''}">
        <div class="card-top">
          <h3>${esc(t.name)}</h3>
          <span class="tag ${active ? 'ok' : ''}">${Math.round(t.valMult * 100)} % Erlös</span>
        </div>
        <p class="desc">${esc(t.desc)}</p>
        <div class="btn-row">
          <button type="button" class="${active ? 'dark' : ''}" data-hq="setTrim" data-val="${t.id}" ${active ? 'disabled' : ''}>${active ? 'Aktiv' : 'Wählen'}</button>
        </div>
      </div>`;
    }).join('') + `</div>`;

    body += `<div class="btn-row" style="margin-top:8px">` + PRICE_STRATEGIES.map(p =>
      `<button type="button" class="${cm.priceStrategy === p.id ? 'dark' : ''}" data-hq="setPrice" data-val="${p.id}" title="${esc(p.desc)}">${esc(p.name)} (${Math.round(p.valMult * 100)} % Wert)</button>`
    ).join('') + `</div>`;

    body += `<div class="section-title">4. Showroom- &amp; Serienlack</div>`;
    body += `<div class="paint-bar">` + PAINTS.map(p => {
      const owned = !!game.unlockedPaints[p.id];
      const active = cm.paint === p.id;
      const cost = Math.ceil(p.cost * game.costDiscount());
      const disabled = !owned && game.money < cost;
      return `<button type="button" class="swatch ${active ? 'active' : ''}" data-hq="setPaint" data-val="${p.id}" ${disabled ? 'disabled' : ''}>
        <i style="background:${p.hex}"></i>${esc(p.name)}${owned ? '' : ` (${eur(cost)})`}
      </button>`;
    }).join('') + `</div>`;
  } else if (hqTab === 'finance') {
    const rev = game.revenuePerMinute();
    const auto = game.campusAutoStats();
    const certCount = Object.keys(game.certifiedHalls).filter(k => game.certifiedHalls[k]).length;

    body += `<div class="grid">
      <div class="panel-card highlight">
        <div class="card-top"><h3>Konzern-Kennzahlen</h3><span class="tag ok">${esc(game.cityTier().name)}</span></div>
        <div class="stat-line">Kontostand: <strong>${eur(game.money)}</strong></div>
        <div class="stat-line">Live-Umsatz: <strong>${eur(rev)} / Min</strong></div>
        <div class="stat-line">Ausgeliefert gesamt: <strong>${fmtNum(game.totalShipped())} Einheiten</strong></div>
        <div class="stat-line">Aktive Roboter: <strong>${auto.activeRobots} / ${auto.totalSlots}</strong> · Zertifiziert: <strong>${certCount}/${HALLS.length}</strong></div>
      </div>
      <div class="panel-card ${game.loanDebt > 0 ? 'highlight' : 'done'}">
        <div class="card-top"><h3>Industrie-Kreditlinie</h3><span class="tag ${game.loanDebt > 0 ? 'warn' : 'ok'}">${game.loanDebt > 0 ? eur(game.loanDebt) + ' offen' : 'Schuldenfrei'}</span></div>
        <p class="desc">Bei offenem Kredit werden 20 % laufender Einnahmen automatisch getilgt. Du kannst Schulden jederzeit vorzeitig ablösen.</p>
        <div class="btn-row">
          <button type="button" data-hq="repay" data-val="1000" ${game.loanDebt > 0 && game.money >= 1000 ? '' : 'disabled'}>1.000 € tilgen</button>
          <button type="button" data-hq="repay" data-val="10000" ${game.loanDebt > 0 && game.money >= 10000 ? '' : 'disabled'}>10.000 € tilgen</button>
          <button type="button" class="primary" data-hq="repayAll" ${game.loanDebt > 0 && game.money > 0 ? '' : 'disabled'}>Maximal tilgen</button>
        </div>
      </div>
    </div>`;

    body += `<div class="section-title">Investitionskredite aufnehmen</div>`;
    body += `<div class="grid">` + LOAN_OFFERS.map(l => `
      <div class="panel-card">
        <div class="card-top">
          <h3>${esc(l.name)}</h3>
          <span class="tag ok">+${eur(l.amount)}</span>
        </div>
        <p class="desc">${esc(l.desc)}</p>
        <div class="stat-line">Rückzahlung gesamt: <strong>${eur(l.repay)}</strong></div>
        <div class="btn-row">
          <button type="button" class="primary" data-hq="takeLoan" data-val="${l.id}" ${game.loanDebt <= 500000 ? '' : 'disabled'}>Kredit abrufen</button>
        </div>
      </div>
    `).join('') + `</div>`;
  } else if (hqTab === 'logistics') {
    body += buildLogisticsHtml();
  }

  el.sheet.innerHTML = `
    <div class="sheet-head">
      <h2>Konzern-Terminal · ${esc(game.customModel.name)}</h2>
      <button type="button" class="close-btn" data-act="close">Schließen</button>
    </div>
    <div class="tabs">
      ${tabs.map(([id, label]) => `<button type="button" class="${hqTab === id ? 'active' : ''}" data-hqtab="${id}">${esc(label)}</button>`).join('')}
    </div>
    <div class="sheet-body">${body}</div>
  `;
}

function renderBuildSheet() {
  const tabs = [
    ['stations', 'Stationen & Roboter'],
    ['city', game.cityUnlocked ? 'Stadt & Standbeine' : `Stadt (${game.firstLineAutoCount()}/4)`],
    ...(game.cityUnlocked ? [['logistics', 'Logistik & Wartung']] : []),
    ['research', 'Forschung'],
    ['player', 'Charakter'],
    ['line', 'Bandübersicht']
  ];
  let body = '';

  if (buildTab === 'stations') {
    const unlockedHalls = game.halls.filter(h => h.unlocked);
    if (!game.hallMap[buildHallId]?.unlocked) buildHallId = game.activeHallId;
    const hall = game.hallMap[buildHallId];

    if (!game.cityUnlocked) {
      const done = game.firstLineAutoCount();
      body += `<div class="panel-card highlight">
        <div class="card-top">
          <h3>Ziel: Erstes Autoband voll automatisieren</h3>
          <span class="tag warn">${done} / 4 Roboter aktiv</span>
        </div>
        <p class="desc">Schalte alle 4 Stationen frei, kaufe je einen Roboterarm und programmiere ihn einmal per Hand. Sobald alle 4 Stationen automatisch laufen, öffnet sich dein gesamtes 3D-Werksgelände mit HQ, Teststrecke und weiteren Standbeinen.</p>
      </div>`;
    }

    if (unlockedHalls.length > 1) {
      body += `<div class="btn-row">` + unlockedHalls.map(h =>
        `<button type="button" class="${h.id === hall.id ? 'dark' : ''}" data-act="selectBuildHall" data-hall="${h.id}">${esc(h.def.code + ' · ' + h.def.short)}</button>`
      ).join('') + `</div>`;
    }

    if (game.buildings.lackiererei > 0) {
      body += `<div class="paint-bar"><strong style="font-size:12px">Lackierung (${esc(hall.def.short)}):</strong>` +
        PAINTS.map(p => {
          const owned = !!game.unlockedPaints[p.id];
          const active = hall.paint === p.id;
          const cost = Math.ceil(p.cost * game.costDiscount());
          const disabled = !owned && game.money < cost;
          return `<button type="button" class="swatch ${active ? 'active' : ''}" data-act="paint" data-hall="${hall.id}" data-paint="${p.id}" ${disabled ? 'disabled' : ''}>
            <i style="background:${p.hex}"></i>${esc(p.name)}${owned ? (p.bonus ? ` (+${Math.round(p.bonus * 100)}%)` : '') : ` (${eur(cost)})`}
          </button>`;
        }).join('') + `</div>`;
    }

    body += `<div class="grid-wide">` + hall.specs.map((sp, i) => {
      const s = hall.stations[i];
      const st = statusMeta(hall.status(i));
      const canOpen = !s.open && (i === 0 || hall.stations[i - 1].open);
      const openCost = hall.price(i, 'open');
      const robCost = hall.price(i, 'robot');
      const takt = s.open ? fmtTakt(hall.estTakt(i)) : '—';
      const wearPct = Math.max(0, Math.round(100 - (s.wear || 0)));

      const blueprintSrc = game.research.blueprints && s.open && s.robot
        ? game.halls.find(oh => oh.id !== hall.id && oh.stations[i].program)
        : null;

      let inner = '';
      if (!s.open) {
        inner = `<p class="desc">Bauteil: ${esc(sp.part)} · Grundprämie: ${eur(sp.pay)}</p>
          <div class="btn-row">
            <button type="button" class="primary" data-act="buyOp" data-hall="${hall.id}" data-i="${i}" data-k="open" ${canOpen && game.money >= openCost ? '' : 'disabled'}>
              Station freischalten (${eur(openCost)})
            </button>
          </div>`;
      } else {
        const upRows = Object.entries(STATION_UP).map(([k, [name, desc, , max]]) => {
          const lv = s[k];
          const cost = hall.price(i, k);
          return `<div class="up-row">
            <div><strong>${esc(name)} (${lv}/${max})</strong><small>${esc(desc)}</small></div>
            <button type="button" data-act="buyOp" data-hall="${hall.id}" data-i="${i}" data-k="${k}" ${lv < max && game.money >= cost ? '' : 'disabled'}>
              ${lv >= max ? 'Max' : eur(cost)}
            </button>
          </div>`;
        }).join('');

        let robRow = '';
        if (!s.robot) {
          robRow = `<div class="up-row">
            <div><strong>Roboterarm kaufen</strong><small>Wiederholt deine programmierten Handgriffe automatisch</small></div>
            <button type="button" class="primary" data-act="buyOp" data-hall="${hall.id}" data-i="${i}" data-k="robot" ${game.money >= robCost ? '' : 'disabled'}>${eur(robCost)}</button>
          </div>`;
        } else {
          robRow = `<div class="up-row">
            <div><strong>Roboterarm ${s.fault ? '· STÖRUNG' : s.auto ? '· Aktiv' : s.program ? '· Pausiert' : '· Nicht programmiert'}</strong>
            <small>${s.fault ? 'An der Station in First-Person reparieren!' : s.programTime ? 'Aufnahme-Takt: ' + s.programTime.toFixed(1).replace('.', ',') + ' s' : 'Klicke Programmieren und führe 1 Durchgang vor'}</small></div>
            <div style="display:flex;gap:4px">
              ${s.program ? `<button type="button" data-act="toggleAuto" data-hall="${hall.id}" data-i="${i}">${s.auto ? 'Pause' : 'Start'}</button>` : ''}
              <button type="button" class="${!s.program ? 'primary' : ''}" data-act="teach" data-hall="${hall.id}" data-i="${i}">${s.program ? 'Neu' : 'Programmieren'}</button>
              ${blueprintSrc ? `<button type="button" data-act="copyBlueprint" data-src="${blueprintSrc.id}" data-hall="${hall.id}" data-i="${i}" title="Programm von ${esc(blueprintSrc.def.code)} übernehmen">Vorlage</button>` : ''}
            </div>
          </div>`;
        }

        inner = `<div class="stat-line">Takt: ${takt} · Erlös: ${eur(hall.reward(i, false))} · Gefertigt: ${fmtNum(s.made)} · Zustand: ${wearPct}%</div>
          <div class="up-list">${upRows}${robRow}</div>
          <div class="btn-row">
            <button type="button" class="${s.fault ? 'primary' : ''}" data-act="goto" data-hall="${hall.id}" data-i="${i}">${s.fault ? 'Zur Störung gehen' : 'Zur Station'}</button>
          </div>`;
      }

      return `<div class="panel-card ${s.open ? (s.fault ? 'highlight' : s.auto ? 'done' : 'highlight') : 'locked'}">
        <div class="card-top">
          <h3>0${i + 1} · ${esc(sp.name)}</h3>
          <span class="tag ${st.cls}">${esc(st.label)}</span>
        </div>
        ${inner}
      </div>`;
    }).join('') + `</div>`;
  } else if (buildTab === 'city') {
    if (!game.cityUnlocked) {
      const done = game.firstLineAutoCount();
      body += `<div class="panel-card locked">
        <div class="card-top">
          <h3>Industriestadt &amp; weitere Standbeine gesperrt</h3>
          <span class="tag warn">${done} / 4 Stationen automatisiert</span>
        </div>
        <p class="desc">Bringe zuerst dein erstes Autowerk (Werk I) komplett zum Laufen: Schalte alle 4 Stationen frei, kaufe je einen Roboterarm und programmiere jeden Roboter einmal per Hand. Danach kannst du das 3D-Werksgelände, HQ, Teststrecke und alle Gewerbe-Standbeine nutzen.</p>
        <div class="btn-row">
          <button type="button" class="primary" data-tab="stations">Zu Werk I Stationen</button>
        </div>
      </div>`;
    } else {
      const autoStats = game.campusAutoStats();
      body += `<div class="stat-line">Industriegelände: <strong>${autoStats.openHalls} / 12 Anlagen aktiv</strong> · <strong>${autoStats.activeRobots} / ${autoStats.totalSlots} Roboter automatisiert</strong> — jede neue Anlage startest du selbst am Band!</div>`;

      body += `<div class="section-title">Industrie- &amp; Gewerbeanlagen (mit eigenem First-Person-Band &amp; Zulieferung)</div>`;
      body += `<div class="grid">` + BUILDINGS.map(b => {
        const lv = game.buildings[b.id] || 0;
        const h = game.hallMap[b.id];
        const maxed = lv >= b.max;
        const price = game.buildingPrice(b.id);
        const autoCount = h ? h.stations.filter(s => s.auto).length : 0;
        return `<div class="panel-card ${lv > 0 ? (autoCount === 4 ? 'done' : 'highlight') : ''}">
          <div class="card-top">
            <h3>${esc(b.code + ' · ' + b.name)}</h3>
            <span class="tag ${lv > 0 ? 'ok' : ''}">Stufe ${lv}/${b.max}</span>
          </div>
          <p class="desc">${esc(b.desc)}</p>
          <div class="stat-line">${lv > 0 ? `Roboter: ${autoCount}/4 · Produziert: ${fmtNum(h.shipped)} · ${esc(b.effect(lv))}` : 'Stufe 1: ' + esc(b.effect(1))}</div>
          <div class="btn-row">
            ${lv > 0 ? `<button type="button" class="primary" data-act="goto" data-hall="${b.id}" data-i="0">Betreten</button>` : ''}
            <button type="button" class="${lv === 0 ? 'primary' : ''}" data-act="buyBuilding" data-id="${b.id}" ${!maxed && game.money >= price ? '' : 'disabled'}>
              ${maxed ? 'Maximal' : (lv === 0 ? 'Bauen' : 'St. ' + (lv + 1)) + ' (' + eur(price) + ')'}
            </button>
            <button type="button" data-act="focusPlot" data-key="building:${b.id}">Karte</button>
          </div>
        </div>`;
      }).join('') + `</div>`;

      body += `<div class="section-title">Weitere Fahrzeug-Werkhallen (${game.vehicleHalls.filter(h => h.unlocked).length} / ${HALLS.length})</div>`;
      body += `<div class="grid">` + game.vehicleHalls.map(h => {
        const def = h.def;
        const check = game.canUnlockHall(h.id);
        const price = game.hallPrice(h.id);
        const reqs = def.requires.map(r => BUILDINGS.find(b => b.id === r)?.short || r).join(', ');
        const cert = !!game.certifiedHalls[h.id];
        return `<div class="panel-card ${h.unlocked ? 'done' : 'locked'}">
          <div class="card-top">
            <h3>${esc(def.code + ' · ' + def.short)}</h3>
            <span class="tag ${h.unlocked ? 'ok' : ''}">${h.unlocked ? (cert ? 'Zertifiziert' : 'Aktiv') : def.power + ' MW'}</span>
          </div>
          <p class="desc">${esc(def.desc)}</p>
          ${h.unlocked
            ? `<div class="stat-line">Ausgeliefert: ${fmtNum(h.shipped)} · Roboter aktiv: ${h.stations.filter(s => s.auto).length}/4</div>
               <div class="btn-row">
                 <button type="button" class="primary" data-act="goto" data-hall="${h.id}" data-i="0">Betreten</button>
                 <button type="button" data-act="testHall" data-id="${h.id}">Testfahren</button>
                 <button type="button" data-act="focusPlot" data-key="hall:${h.id}">Karte</button>
               </div>`
            : `<div class="stat-line">${reqs ? 'Benötigt: ' + esc(reqs) : 'Sofort baubar'}</div>
               <div class="btn-row">
                 <button type="button" class="primary" data-act="unlockHall" data-id="${h.id}" ${check.ok ? '' : 'disabled'}>Bauen (${eur(price)})</button>
                 <button type="button" data-act="focusPlot" data-key="hall:${h.id}">Baufeld</button>
               </div>`
          }
        </div>`;
      }).join('') + `</div>`;
    }
  } else if (buildTab === 'logistics') {
    body += buildLogisticsHtml();
  } else if (buildTab === 'research') {
    if (!game.cityUnlocked) {
      body += `<div class="panel-card locked">
        <div class="card-top">
          <h3>Forschung ab Industriestadt verfügbar</h3>
          <span class="tag warn">${game.firstLineAutoCount()} / 4 Roboter aktiv</span>
        </div>
        <p class="desc">Automatisiere zuerst dein erstes Autowerk vollständig und baue danach das Ingenieurbüro &amp; die Akademie in deiner Stadt.</p>
      </div>`;
    } else {
      body += `<div class="section-title">Stadt- &amp; Werksforschung</div>`;
      body += `<div class="grid">` + RESEARCH.map(r => {
        const owned = !!game.research[r.id];
        const reqB = r.requires ? BUILDINGS.find(b => b.id === r.requires) : null;
        const hasReq = !r.requires || (game.buildings[r.requires] || 0) >= 1;
        const cost = Math.ceil(r.cost * game.costDiscount());
        return `<div class="panel-card ${owned ? 'done' : ''}">
          <div class="card-top">
            <h3>${esc(r.name)}</h3>
            <span class="tag ${owned ? 'ok' : hasReq ? '' : 'warn'}">${owned ? 'Erforscht' : hasReq ? 'Verfügbar' : 'Benötigt ' + esc(reqB.short)}</span>
          </div>
          <p class="desc">${esc(r.desc)}</p>
          <div class="btn-row">
            <button type="button" class="primary" data-act="buyResearch" data-id="${r.id}" ${!owned && hasReq && game.money >= cost ? '' : 'disabled'}>
              ${owned ? 'Aktiv' : 'Erforschen (' + eur(cost) + ')'}
            </button>
          </div>
        </div>`;
      }).join('') + `</div>`;
    }
  } else if (buildTab === 'player') {
    body += `<div class="section-title">Persönliche Fähigkeiten (First-Person)</div>`;
    body += `<div class="grid">` + Object.entries(PERSONAL).map(([k, [name, desc]]) => {
      const lv = game.player[k];
      const cost = game.activeHall.price(0, k);
      return `<div class="panel-card highlight">
        <div class="card-top">
          <h3>${esc(name)}</h3>
          <span class="tag">Stufe ${lv}/5</span>
        </div>
        <p class="desc">${esc(desc)}</p>
        <div class="btn-row">
          <button type="button" class="primary" data-act="buyOp" data-hall="${game.activeHallId}" data-i="0" data-k="${k}" ${lv < 5 && game.money >= cost ? '' : 'disabled'}>
            ${lv >= 5 ? 'Maximal' : 'Verbessern (' + eur(cost) + ')'}
          </button>
        </div>
      </div>`;
    }).join('') + `</div>`;
  } else if (buildTab === 'line') {
    const hall = game.activeHall;
    body += `<div class="section-title">Aktive Werkhalle: ${esc(hall.def.name)} · Ausgeliefert: ${fmtNum(hall.shipped)}</div>`;
    body += `<div class="grid-wide">` + hall.specs.map((sp, i) => {
      const s = hall.stations[i];
      const st = statusMeta(hall.status(i));
      const out = hall.outgoing(i).length;
      const cap = hall.capacity(i);
      const spareReady = i < 3 && hall.outgoing(i).some(p => p.x > (i + 1) * SPAN - 7 * GAP && p.x < (i + 1) * SPAN - 0.1 && !p.work.some(Boolean));
      return `<div class="panel-card ${s.open ? (s.fault ? 'highlight' : s.auto ? 'done' : 'highlight') : 'locked'}">
        <div class="card-top">
          <h3>0${i + 1} · ${esc(sp.name)}</h3>
          <span class="tag ${st.cls}">${esc(st.label)}</span>
        </div>
        <div class="stat-line">Takt: ${s.open ? fmtTakt(hall.estTakt(i)) : '—'} · Ausgangspuffer: ${out}/${cap} · Gefertigt: ${fmtNum(s.made)} · Zustand: ${Math.max(0, Math.round(100 - (s.wear || 0)))}%</div>
        <div class="btn-row">
          <button type="button" data-act="goto" data-hall="${hall.id}" data-i="${i}">Hingehen</button>
          ${s.open && s.robot && s.program ? `<button type="button" data-act="toggleAuto" data-hall="${hall.id}" data-i="${i}">${s.auto ? 'Roboter pausieren' : 'Roboter starten'}</button>` : ''}
          ${s.open && s.robot ? `<button type="button" class="${!s.program ? 'primary' : ''}" data-act="teach" data-hall="${hall.id}" data-i="${i}">Programmieren</button>` : ''}
          ${i < 3 ? `<button type="button" data-act="sellSpare" data-hall="${hall.id}" data-i="${i}" ${spareReady ? '' : 'disabled'}>Ersatzteil verkaufen</button>` : ''}
        </div>
      </div>`;
    }).join('') + `</div>`;

    if (game.halls.filter(h => h.unlocked).length > 1) {
      body += `<div class="section-title">Alle freigeschalteten Werkhallen</div>`;
      body += `<div class="grid">` + game.halls.filter(h => h.unlocked).map(h => `
        <div class="panel-card">
          <div class="card-top">
            <h3>${esc(h.def.code + ' · ' + h.def.short)}</h3>
            <span class="tag ok">${fmtNum(h.shipped)} Stk</span>
          </div>
          <div class="stat-line">Roboter aktiv: ${h.stations.filter(s => s.auto).length}/4 · Stationen: ${h.stations.filter(s => s.open).length}/4</div>
          <div class="btn-row">
            <button type="button" class="primary" data-act="goto" data-hall="${h.id}" data-i="0">Halle betreten</button>
          </div>
        </div>
      `).join('') + `</div>`;
    }
  }

  el.sheet.innerHTML = `
    <div class="sheet-head">
      <h2>${game.cityUnlocked ? 'Ausbau · Werke & Industriestadt' : 'Ausbau · Werk I (Erstes Band)'}</h2>
      <button type="button" class="close-btn" data-act="close">Schließen</button>
    </div>
    <div class="tabs">
      ${tabs.map(([id, label]) => `<button type="button" class="${buildTab === id ? 'active' : ''}" data-tab="${id}">${esc(label)}</button>`).join('')}
    </div>
    <div class="sheet-body">${body}</div>
  `;
}

function renderContractsSheet() {
  const tier = game.cityTier();
  const score = game.cityScore();
  const repPct = Math.round(Math.min(1.5, game.reputation * 0.015) * 100);

  const contractCards = game.contracts.map(c => {
    const h = game.hallMap[c.hallId];
    const paint = c.paint ? PAINTS.find(p => p.id === c.paint) : null;
    const pct = Math.min(100, Math.round((c.progress / c.target) * 100));
    const paintMismatch = paint && h.paint !== paint.id;
    return `<div class="panel-card highlight">
      <div class="card-top">
        <h3>${esc(c.title)}</h3>
        <span class="tag ok">+${eur(c.reward)}</span>
      </div>
      <p class="desc">Liefere <strong>${c.target} × ${esc(h.def.vehicle)}</strong>${paint ? ` in Lackierung <strong>${esc(paint.name)}</strong>` : ''}.</p>
      <div class="progress-bar"><div class="progress-fill" style="width:${pct}%"></div></div>
      <div class="stat-line">Fortschritt: ${c.progress} / ${c.target} · +${c.rep} Ruf</div>
      ${paintMismatch ? `<div class="stat-line" style="color:var(--warn)">Hinweis: ${esc(h.def.code)} lackiert aktuell nicht in ${esc(paint.name)}.</div>` : ''}
      <div class="btn-row">
        <button type="button" class="primary" data-act="goto" data-hall="${h.id}" data-i="3">Zu ${esc(h.def.code)}</button>
        ${paintMismatch && game.buildings.lackiererei > 0 ? `<button type="button" data-act="openPaintFor" data-hall="${h.id}">Lack umstellen</button>` : ''}
      </div>
    </div>`;
  }).join('');

  const tiersHtml = CITY_TIERS.map(t => {
    const reached = score >= t.minScore;
    return `<div class="panel-card ${reached ? 'done' : 'locked'}">
      <div class="card-top">
        <h3>${esc(t.name)}</h3>
        <span class="tag ${reached ? 'ok' : ''}">${reached ? 'Erreicht' : 'Ab ' + t.minScore + ' Pkt'}</span>
      </div>
      <p class="desc">${esc(t.desc)}</p>
    </div>`;
  }).join('');

  el.sheet.innerHTML = `
    <div class="sheet-head">
      <h2>Flottenaufträge &amp; Stadtrang</h2>
      <button type="button" class="close-btn" data-act="close">Schließen</button>
    </div>
    <div class="sheet-body">
      <div class="stat-line">Aktueller Rang: <strong>${esc(tier.name)}</strong> (${score} Ausbaupunkte) · Erledigte Aufträge: <strong>${fmtNum(game.contractsDone)}</strong> · Ruf: <strong>${Math.floor(game.reputation)}</strong> (+${repPct}% Wertbonus)</div>
      <div class="section-title">Laufende Lieferaufträge</div>
      <div class="grid">${contractCards}</div>
      <div class="section-title">Entwicklungsstufen zur Industriestadt</div>
      <div class="grid">${tiersHtml}</div>
    </div>
  `;
}

function renderAdminSheet() {
  const jsonText = JSON.stringify(game.snapshot(), null, 2);
  el.sheet.innerHTML = `
    <div class="sheet-head">
      <h2>Admin-Menü · Spielstand &amp; Geld</h2>
      <button type="button" class="close-btn" data-act="close">Schließen</button>
    </div>
    <div class="sheet-body">
      <div class="admin-grid">
        <div class="admin-box">
          <h3>Geld verwalten</h3>
          <div class="stat-line">Aktuelles Guthaben: <strong>${eur(game.money)}</strong></div>
          <div class="admin-input-row">
            <input type="number" id="adminMoneyInput" min="0" max="1000000000000" step="1000" value="${Math.floor(game.money)}">
            <button type="button" class="primary" data-admin="setMoney">Setzen</button>
          </div>
          <div class="btn-row">
            <button type="button" data-admin="addMoney" data-val="1000">+1.000 €</button>
            <button type="button" data-admin="addMoney" data-val="10000">+10.000 €</button>
            <button type="button" data-admin="addMoney" data-val="100000">+100.000 €</button>
            <button type="button" data-admin="addMoney" data-val="1000000">+1 Mio €</button>
            <button type="button" data-admin="zeroMoney">0 €</button>
          </div>
        </div>

        <div class="admin-box">
          <h3>Ruf &amp; Simulationstempo</h3>
          <div class="admin-input-row">
            <input type="number" id="adminRepInput" min="0" max="100000" step="5" value="${Math.floor(game.reputation)}">
            <button type="button" class="primary" data-admin="setRep">Ruf setzen</button>
          </div>
          <div class="stat-line">Simulationstempo (alle Werke):</div>
          <div class="btn-row">
            ${[1, 2, 5, 10].map(sp =>
              `<button type="button" class="${game.simSpeed === sp ? 'dark' : ''}" data-admin="setSpeed" data-val="${sp}">${sp}×</button>`
            ).join('')}
          </div>
        </div>
      </div>

      <div class="admin-box">
        <h3>Schnell-Aktionen für Werk, Konzern &amp; Test</h3>
        <div class="btn-row">
          <button type="button" data-admin="autoWerk1">Werk I voll automatisieren (4/4)</button>
          <button type="button" data-admin="unlockCity">Werksgelände &amp; HQ freischalten</button>
          <button type="button" data-admin="unlockHalls">Alle 5 Werkhallen &amp; Stationen öffnen</button>
          <button type="button" data-admin="buildCity1">Alle Standbeine bauen (St. 1)</button>
          <button type="button" data-admin="buildCityMax">Alle Standbeine maximieren (St. 5)</button>
          <button type="button" data-admin="unlockResearch">Alle Forschungen freischalten</button>
          <button type="button" data-admin="maxPlayer">Charakter maximieren</button>
          <button type="button" data-admin="autoActive">Aktive Halle voll automatisieren</button>
          <button type="button" data-admin="addStock">Alle Rohstoffe +50</button>
          <button type="button" data-admin="triggerFault">Störung testen (aktive Halle)</button>
          <button type="button" class="primary" data-admin="sandbox">Komplette Industriestadt (Sandbox)</button>
        </div>
      </div>

      <div class="admin-box">
        <h3>Spielstand direkt bearbeiten (JSON)</h3>
        <textarea id="adminJson" class="json-box" spellcheck="false">${esc(jsonText)}</textarea>
        <div class="btn-row">
          <button type="button" data-admin="refreshJson">Aktuellen Stand laden</button>
          <button type="button" data-admin="copyJson">JSON kopieren</button>
          <button type="button" class="primary" data-admin="applyJson">Spielstand anwenden</button>
        </div>
        ${adminFeedback.text ? `<div class="inline-msg ${adminFeedback.err ? 'err' : ''}">${esc(adminFeedback.text)}</div>` : ''}
      </div>

      <div class="admin-box">
        <h3>Spielstand zurücksetzen</h3>
        <div class="btn-row">
          ${confirmReset
            ? `<button type="button" class="danger" data-admin="resetConfirm">Wirklich komplett löschen</button>
               <button type="button" data-admin="resetCancel">Abbrechen</button>`
            : `<button type="button" class="danger" data-admin="resetAsk">Spielstand auf Anfang zurücksetzen</button>`
          }
        </div>
      </div>
    </div>
  `;
}

function renderHelpSheet() {
  el.sheet.innerHTML = `
    <div class="sheet-head">
      <h2>Spielziel &amp; Steuerung</h2>
      <button type="button" class="close-btn" data-act="close">Schließen</button>
    </div>
    <div class="sheet-body">
      <div class="btn-row">
        <button type="button" class="${sound.enabled ? 'dark' : ''}" data-act="toggleSound">
          Werkstatt-Sound: ${sound.enabled ? 'Ein' : 'Aus'}
        </button>
      </div>
      <div class="help-grid">
        <div class="panel-card">
          <h3>Phase 1: Erstes Band &amp; Werkzeuge (1–5)</h3>
          <p class="desc">Laufe in 1:1 First-Person am Band entlang. Wähle unten (Tasten <strong>1–5</strong>) das passende Werkzeug (Schlagschrauber, Schweißgerät, Sprühpistole, Zange, Prüf-Tablet) für <strong>+12 % Tempo-Bonus</strong>, kaufe Roboterarme und programmiere alle 4 Stationen.</p>
        </div>
        <div class="panel-card">
          <h3>Frei begehbares 3D-Werksgelände &amp; E-Karren</h3>
          <p class="desc">Ab 4/4 Robotern trittst du durch das Werkshof-Tor (<strong>E</strong>) auf den 3D-Campus. Fahre mit dem <strong>Werks-Elektrokarren (F)</strong> über das Gelände und betritt jedes Werk, das HQ oder die Teststrecke direkt vor Ort.</p>
        </div>
        <div class="panel-card">
          <h3>HQ-Showroom, Teststrecke &amp; Lieferketten</h3>
          <p class="desc">Im <strong>Konzern-HQ</strong> konfigurierst du dein eigenes Flaggschiff-Automodell und steuerst Kredite. Auf der <strong>Cockpit-Teststrecke</strong> fährst du deine Autos selbst für +15 % Wertbonus. Eigene Zuliefer-Bänder füllen dein Rohstofflager (+28 % Marge)!</p>
        </div>
        <div class="panel-card">
          <h3>Wartung, Störungen &amp; Tasten</h3>
          <p class="desc">Laufende Roboter nutzen sich ab — repariere Störungen direkt am funkenden Takt-Terminal in First-Person oder stelle ein Instandhaltungsteam ein. <strong>WASD</strong> laufen/fahren · <strong>1–5</strong> Werkzeug · <strong>E</strong> Interagieren · <strong>F</strong> E-Karren · <strong>M</strong> Karte · <strong>F9</strong> Admin.</p>
        </div>
      </div>
    </div>
  `;
}

// =========================================================================
// CLICK HANDLERS FOR HEADER, HUDs, SHEETS & PLOT INSPECTOR
// =========================================================================
el.navHall.addEventListener('click', () => setMode('hall'));
el.navCampus.addEventListener('click', () => setMode('campus', { fromId: game.activeHallId }));
el.navCity.addEventListener('click', () => setMode('city'));
el.navHq.addEventListener('click', () => setMode('hq'));
el.navTrack.addEventListener('click', () => setMode('track'));
el.buildBtn.addEventListener('click', () => openSheet('build'));
el.contractBtn.addEventListener('click', () => openSheet('contracts'));
el.adminBtn.addEventListener('click', () => openSheet('admin'));
el.helpBtn.addEventListener('click', () => openSheet('help'));

el.faultAlertBtn.addEventListener('click', () => {
  const list = game.activeFaults();
  if (!list.length) return;
  const f = list[0];
  enterHall(f.hallId, f.i);
  say(`Störung in ${f.code} · Station 0${f.i + 1} — am Takt-Terminal reparieren!`);
});

el.supplyTicker.addEventListener('click', () => {
  if (game.cityUnlocked) openSheet('hq', 'logistics');
});

el.quickModeBtn.addEventListener('click', () => {
  const m = room.getMode();
  if (m === 'hall' || m === 'city') setMode('campus', { fromId: game.activeHallId });
  else setMode('hall');
});
el.lineBtn.addEventListener('click', () => openSheet('build', 'line'));

el.hallSelect.addEventListener('change', () => {
  enterHall(el.hallSelect.value, 0);
});

el.stationJump.addEventListener('click', e => {
  const btn = e.target.closest('[data-jump]');
  if (!btn) return;
  sound.unlock();
  sound.click();
  room.visit(Number(btn.dataset.jump) || 0);
});

el.toggleCartBtn.addEventListener('click', () => {
  sound.unlock();
  room.toggleCart();
  sound.horn();
  updateCampusHud();
});

el.campusToMapBtn.addEventListener('click', () => setMode('city'));
el.openHqTermBtn.addEventListener('click', () => openSheet('hq'));
el.hqExitBtn.addEventListener('click', () => setMode('campus', { fromId: 'hq' }));

el.trackCarSelect.addEventListener('change', () => {
  const vId = el.trackCarSelect.value;
  sound.click();
  room.enterTrack(vId, paintForTrack(vId));
  say(`Testfahrzeug gewechselt: ${game.hallMap[vId]?.def.vehicle || vId}`);
});

el.trackResetBtn.addEventListener('click', () => {
  const cur = room.getTrackState().hallId;
  sound.click();
  room.enterTrack(cur, paintForTrack(cur));
  say('Probefahrt neu gestartet');
});

el.trackExitBtn.addEventListener('click', () => setMode('campus', { fromId: 'track' }));

el.promptBar.addEventListener('click', () => triggerPrompt(activePrompt));

el.camZoomIn.addEventListener('click', () => { sound.click(); room.zoomCity(-12); });
el.camZoomOut.addEventListener('click', () => { sound.click(); room.zoomCity(12); });
el.camRotate.addEventListener('click', () => { sound.click(); room.rotateCity(-140); });
el.camReset.addEventListener('click', () => { sound.click(); room.resetCityCamera(); });

// Direct First-Person station actions on the HUD card
el.cardActions.addEventListener('click', e => {
  const btn = e.target.closest('[data-card-act]');
  if (!btn) return;
  sound.unlock();
  const hall = game.activeHall;
  const i = Number(btn.dataset.i);
  const act = btn.dataset.cardAct;

  if (act === 'open') {
    if (game.buyStationOp(hall.id, i, 'open')) {
      sound.build();
      saveGame();
      say(`Station 0${i + 1} (${hall.specs[i].name}) freigeschaltet!`);
    }
  } else if (act === 'buyRobot') {
    if (game.buyStationOp(hall.id, i, 'robot')) {
      sound.build();
      saveGame();
      say(`Roboterarm an Station 0${i + 1} installiert — klicke jetzt auf „Roboter programmieren“!`);
    }
  } else if (act === 'teach') {
    if (hall.teach(i)) {
      sound.click();
      saveGame();
      say(`Programmierung gestartet: Führe alle Schritte an Station 0${i + 1} einmal komplett vor!`);
    } else {
      say('Beende erst die laufende Aufnahme oder Störung.');
    }
  } else if (act === 'cancelTeach') {
    if (hall.cancelTeach()) {
      sound.click();
      saveGame();
      say('Programmierung abgebrochen.');
    }
  } else if (act === 'toggleAuto') {
    const s = hall.stations[i];
    if (s && s.robot && s.program) {
      s.auto = !s.auto;
      s.run = null;
      game.changed++;
      sound.click();
      saveGame();
      say(s.auto ? `Roboter an Station 0${i + 1} gestartet` : `Roboter an Station 0${i + 1} pausiert`);
    }
  }
  lastStationKey = '';
});

el.plotCard.addEventListener('click', e => {
  const btn = e.target.closest('[data-plot-act]');
  if (!btn) return;
  sound.unlock();
  const act = btn.dataset.plotAct;
  const id = btn.dataset.id;
  if (act === 'close') {
    selectedPlot = null;
    room.clearCitySelection();
    updatePlotCard();
  } else if (act === 'enter') {
    enterHall(id, 0);
  } else if (act === 'enterHq') {
    setMode('hq');
  } else if (act === 'openHqTerm') {
    openSheet('hq');
  } else if (act === 'enterTrack') {
    setMode('track');
  } else if (act === 'testHall') {
    setMode('track', { hallId: id });
  } else if (act === 'manageHall') {
    buildHallId = id;
    openSheet('build', 'stations');
  } else if (act === 'unlockHall') {
    if (game.unlockHall(id)) {
      sound.build();
      saveGame();
      say(game.hallMap[id].def.name + ' errichtet!');
      updatePlotCard();
    }
  } else if (act === 'buyBuilding') {
    const wasZero = (game.buildings[id] || 0) === 0;
    if (game.buyBuilding(id)) {
      sound.build();
      saveGame();
      const b = BUILDINGS.find(x => x.id === id);
      say(wasZero
        ? `${b.name} gebaut — betrete die Anlage, um am Band zu arbeiten & Roboter anzulernen!`
        : `${b.name} auf Stufe ${game.buildings[id]} ausgebaut`);
      updatePlotCard();
    }
  } else if (act === 'openResearch') {
    openSheet('build', 'research');
  }
});

el.overlay.addEventListener('click', e => {
  if (e.target === el.overlay) closeSheet();
});

el.sheet.addEventListener('click', e => {
  const tabBtn = e.target.closest('[data-tab]');
  if (tabBtn) {
    sound.click();
    buildTab = tabBtn.dataset.tab;
    renderSheet();
    return;
  }

  const hqTabBtn = e.target.closest('[data-hqtab]');
  if (hqTabBtn) {
    sound.click();
    hqTab = hqTabBtn.dataset.hqtab;
    renderSheet();
    return;
  }

  const hqBtn = e.target.closest('[data-hq]');
  if (hqBtn) {
    sound.unlock();
    const act = hqBtn.dataset.hq;
    const val = hqBtn.dataset.val;
    if (act === 'saveName') {
      const name = $('#hqModelNameInput')?.value || '';
      if (game.setCustomModel({ name })) {
        sound.click();
        say('Flaggschiff-Name gespeichert: ' + game.customModel.name);
      }
    } else if (act === 'setBase') {
      if (game.setCustomModel({ baseHall: val })) {
        sound.click();
        say('Basis-Plattform geändert');
      }
    } else if (act === 'setDrive') {
      if (game.setCustomModel({ drive: val })) {
        sound.click();
        say('Antrieb aktualisiert');
      }
    } else if (act === 'setTrim') {
      if (game.setCustomModel({ trim: val })) {
        sound.click();
        say('Ausstattung aktualisiert');
      }
    } else if (act === 'setPrice') {
      if (game.setCustomModel({ priceStrategy: val })) {
        sound.click();
        say('Preisstrategie aktualisiert');
      }
    } else if (act === 'setPaint') {
      if (!game.unlockedPaints[val]) {
        if (!game.buyPaint(game.customModel.baseHall, val)) return;
      }
      game.setCustomModel({ paint: val });
      sound.click();
      say('Showroom-Lackierung aktualisiert');
    } else if (act === 'takeLoan') {
      if (game.takeLoan(val)) {
        sound.contract();
        say('Industriekredit gutgeschrieben!');
      }
    } else if (act === 'repay') {
      if (game.repayLoan(Number(val))) {
        sound.click();
        say('Kredittilgung verbucht');
      }
    } else if (act === 'repayAll') {
      if (game.repayLoan(game.loanDebt)) {
        sound.contract();
        say('Tilgung erfolgreich verbucht!');
      }
    }
    saveGame();
    lastHudKey = '';
    lastStationKey = '';
    renderSheet();
    return;
  }

  const adm = e.target.closest('[data-admin]');
  if (adm) {
    sound.unlock();
    const act = adm.dataset.admin;
    adminFeedback = { text: '', err: false };
    if (act === 'setMoney') {
      const val = Number($('#adminMoneyInput')?.value);
      game.adminSetMoney(val);
      say('Guthaben gesetzt: ' + eur(game.money));
    } else if (act === 'addMoney') {
      const val = Number(adm.dataset.val);
      game.adminAddMoney(val);
      say('+' + eur(val) + ' gutgeschrieben');
    } else if (act === 'zeroMoney') {
      game.adminSetMoney(0);
      say('Guthaben auf 0 € gesetzt');
    } else if (act === 'setRep') {
      const val = Number($('#adminRepInput')?.value);
      game.adminSetReputation(val);
      say('Ruf auf ' + Math.floor(game.reputation) + ' gesetzt');
    } else if (act === 'setSpeed') {
      game.simSpeed = Number(adm.dataset.val) || 1;
      game.changed++;
      say('Simulationstempo: ' + game.simSpeed + '×');
    } else if (act === 'autoWerk1') {
      game.adminAutomateHall(HALLS[0].id, false);
      sound.contract();
      say('Werk I voll automatisiert (4/4) — Werksgelände & HQ freigeschaltet!');
    } else if (act === 'unlockCity') {
      game.adminUnlockCity();
      sound.build();
      say('Werksgelände, HQ, Teststrecke & Standbeine freigeschaltet');
    } else if (act === 'unlockHalls') {
      game.adminUnlockAllHalls();
      sound.build();
      say('Alle 5 Werkhallen & Stationen geöffnet');
    } else if (act === 'buildCity1') {
      game.adminBuildAllCity(false);
      sound.build();
      say('Alle Standbeine auf mindestens Stufe 1 gebaut');
    } else if (act === 'buildCityMax') {
      game.adminBuildAllCity(true);
      sound.build();
      say('Alle Standbeine maximiert');
    } else if (act === 'unlockResearch') {
      game.adminUnlockResearch();
      sound.contract();
      say('Alle Forschungen freigeschaltet');
    } else if (act === 'maxPlayer') {
      game.adminMaxPlayer();
      say('Charakter-Fähigkeiten maximiert');
    } else if (act === 'autoActive') {
      game.adminAutomateHall(game.activeHallId, true);
      sound.build();
      say(game.activeHall.def.name + ' voll automatisiert');
    } else if (act === 'addStock') {
      for (const item of SUPPLY_ITEMS) {
        game.stock[item.id] = Math.min(999, (game.stock[item.id] || 0) + 50);
      }
      game.changed++;
      sound.click();
      say('Alle 4 Rohstoffe um +50 aufgefüllt');
    } else if (act === 'triggerFault') {
      const h = game.activeHall;
      const idx = h.stations.findIndex(s => s.open && !s.fault);
      if (idx >= 0 && h.triggerFault(idx)) {
        sound.alarm();
        closeSheet();
        setMode('hall', { stationIdx: idx });
        say(`Test-Störung an ${h.def.code} · Station 0${idx + 1} ausgelöst!`);
        saveGame();
        return;
      } else {
        adminFeedback = { text: 'Keine freie offene Station für eine Störung gefunden.', err: true };
      }
    } else if (act === 'sandbox') {
      game.adminSandboxFullCity();
      sound.contract();
      say('Komplette Industriestadt im Sandbox-Modus aufgebaut!');
    } else if (act === 'refreshJson') {
      adminFeedback = { text: 'Aktueller Spielstand geladen.', err: false };
    } else if (act === 'copyJson') {
      const txt = $('#adminJson')?.value || '';
      if (navigator.clipboard?.writeText) {
        navigator.clipboard.writeText(txt).then(() => {
          adminFeedback = { text: 'JSON-Spielstand in die Zwischenablage kopiert.', err: false };
          renderSheet();
        }).catch(() => {
          adminFeedback = { text: 'Kopieren nicht erlaubt — bitte Textfeld manuell kopieren.', err: true };
          renderSheet();
        });
        return;
      }
      adminFeedback = { text: 'Zwischenablage nicht verfügbar — Textfeld manuell kopieren.', err: true };
    } else if (act === 'applyJson') {
      try {
        const parsed = JSON.parse($('#adminJson')?.value || '');
        if (!parsed || typeof parsed !== 'object') throw new Error('Kein gültiges JSON-Objekt');
        replaceSimulation(parsed);
        adminFeedback = { text: 'Spielstand erfolgreich übernommen & gespeichert!', err: false };
        say('Spielstand aus JSON geladen');
      } catch (err) {
        adminFeedback = { text: 'Ungültiges JSON: ' + (err?.message || 'Fehler'), err: true };
      }
    } else if (act === 'resetAsk') {
      confirmReset = true;
    } else if (act === 'resetCancel') {
      confirmReset = false;
    } else if (act === 'resetConfirm') {
      confirmReset = false;
      localStorage.removeItem(SAVE_KEY);
      replaceSimulation(null);
      adminFeedback = { text: 'Spielstand komplett zurückgesetzt.', err: false };
      say('Neues Spiel gestartet');
    }
    saveGame();
    lastHudKey = '';
    lastStationKey = '';
    lastSupplyKey = '';
    updatePlotCard();
    renderSheet();
    return;
  }

  const btn = e.target.closest('[data-act]');
  if (!btn) return;
  sound.unlock();
  const act = btn.dataset.act;

  if (act === 'close') {
    closeSheet();
    return;
  }
  if (act === 'goCampusNow') {
    closeSheet();
    setMode('campus', { fromId: game.activeHallId });
    return;
  }
  if (act === 'goCityNow') {
    closeSheet();
    setMode('city');
    return;
  }
  if (act === 'testHall') {
    closeSheet();
    setMode('track', { hallId: btn.dataset.id });
    return;
  }
  if (act === 'buyMaintenance') {
    if (game.buyMaintenance()) {
      sound.build();
      saveGame();
      say(`Instandhaltungsteam auf Stufe ${game.maintenanceTeam} erweitert!`);
      lastHudKey = '';
      renderSheet();
    }
    return;
  }
  if (act === 'orderSupply') {
    const id = btn.dataset.id;
    if (game.orderSupply(id)) {
      const item = SUPPLY_ITEMS.find(x => x.id === id);
      sound.click();
      saveGame();
      say(`+${item.batchQty} ${item.unit} ${item.name} eingelagert`);
      lastSupplyKey = '';
      lastHudKey = '';
      renderSheet();
    }
    return;
  }
  if (act === 'toggleSound') {
    sound.enabled = !sound.enabled;
    try { localStorage.setItem(AUDIO_KEY, sound.enabled ? 'on' : 'off'); } catch {}
    if (sound.enabled) sound.click();
    renderSheet();
    return;
  }
  if (act === 'selectBuildHall') {
    sound.click();
    buildHallId = btn.dataset.hall;
    renderSheet();
    return;
  }
  if (act === 'buyOp') {
    const hId = btn.dataset.hall;
    const i = Number(btn.dataset.i);
    const k = btn.dataset.k;
    if (game.buyStationOp(hId, i, k)) {
      sound.build();
      saveGame();
      lastStationKey = '';
      renderSheet();
    }
    return;
  }
  if (act === 'paint') {
    if (game.buyPaint(btn.dataset.hall, btn.dataset.paint)) {
      sound.click();
      saveGame();
      renderSheet();
    }
    return;
  }
  if (act === 'unlockHall') {
    const id = btn.dataset.id;
    if (game.unlockHall(id)) {
      sound.build();
      saveGame();
      say(game.hallMap[id].def.name + ' errichtet!');
      renderSheet();
    }
    return;
  }
  if (act === 'buyBuilding') {
    const id = btn.dataset.id;
    const wasZero = (game.buildings[id] || 0) === 0;
    if (game.buyBuilding(id)) {
      sound.build();
      saveGame();
      const b = BUILDINGS.find(x => x.id === id);
      say(wasZero
        ? `${b.name} errichtet — betrete das neue Produktionsband!`
        : `${b.name} auf Stufe ${game.buildings[id]} ausgebaut`);
      renderSheet();
    }
    return;
  }
  if (act === 'buyResearch') {
    const id = btn.dataset.id;
    if (game.buyResearch(id)) {
      sound.contract();
      saveGame();
      const r = RESEARCH.find(x => x.id === id);
      say('Forschung abgeschlossen: ' + r.name);
      renderSheet();
    }
    return;
  }
  if (act === 'focusPlot') {
    const key = btn.dataset.key;
    const [type, id] = key.split(':');
    closeSheet();
    setMode('city');
    selectedPlot = { type, id, key };
    room.focusCityPlot(key);
    updatePlotCard();
    return;
  }
  if (act === 'goto') {
    closeSheet();
    enterHall(btn.dataset.hall, Number(btn.dataset.i) || 0);
    return;
  }
  if (act === 'openPaintFor') {
    buildHallId = btn.dataset.hall;
    openSheet('build', 'stations');
    return;
  }
  if (act === 'toggleAuto') {
    const s = game.hallMap[btn.dataset.hall]?.stations[Number(btn.dataset.i)];
    if (s && s.robot && s.program) {
      s.auto = !s.auto;
      s.run = null;
      game.changed++;
      sound.click();
      saveGame();
      lastStationKey = '';
      renderSheet();
    }
    return;
  }
  if (act === 'teach') {
    const hId = btn.dataset.hall;
    const i = Number(btn.dataset.i);
    closeSheet();
    enterHall(hId, i);
    const hall = game.activeHall;
    if (hall.teach(i)) {
      say('Programmierung gestartet: Führe alle Schritte an Station 0' + (i + 1) + ' einmal komplett vor!');
    } else {
      say('Beende erst die laufende Aufnahme oder Störung.');
    }
    lastStationKey = '';
    return;
  }
  if (act === 'copyBlueprint') {
    const ok = game.copyBlueprint(btn.dataset.src, Number(btn.dataset.i), btn.dataset.hall);
    if (ok) {
      sound.contract();
      saveGame();
      say('Roboter-Vorlage erfolgreich übertragen!');
      renderSheet();
    }
    return;
  }
  if (act === 'sellSpare') {
    const hall = game.hallMap[btn.dataset.hall];
    if (hall && hall.sellSpare(Number(btn.dataset.i))) {
      sound.click();
      saveGame();
      say('Ersatzteil aus dem Puffer verkauft');
      renderSheet();
    }
  }
});

// =========================================================================
// KEYBOARD & CANVAS POINTER INTERACTION
// =========================================================================
const isTyping = t => t && (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA' || t.tagName === 'SELECT');

window.addEventListener('keydown', e => {
  if (e.code === 'F9') {
    e.preventDefault();
    if (sheetOpen === 'admin') closeSheet();
    else openSheet('admin');
    return;
  }
  if (e.code === 'Escape') {
    if (sheetOpen) closeSheet();
    else if (selectedPlot) {
      selectedPlot = null;
      room.clearCitySelection();
      updatePlotCard();
    }
    return;
  }
  if (isTyping(e.target)) return;
  if (sheetOpen) return;

  const mode = room.getMode();

  if (e.code === 'KeyM') {
    setMode(mode === 'city' ? 'hall' : 'city');
    return;
  }
  if (e.code === 'KeyB') {
    openSheet('build');
    return;
  }
  if (e.code === 'KeyC' && game.cityUnlocked) {
    openSheet('contracts');
    return;
  }
  if (e.code === 'KeyE' && mode !== 'city' && activePrompt) {
    e.preventDefault();
    triggerPrompt(activePrompt);
    return;
  }
  if (e.code === 'KeyF' && mode === 'campus') {
    e.preventDefault();
    sound.unlock();
    room.toggleCart();
    sound.horn();
    updateCampusHud();
    return;
  }
  if (e.code === 'KeyR' && mode === 'track') {
    e.preventDefault();
    const cur = room.getTrackState().hallId;
    room.enterTrack(cur, paintForTrack(cur));
    say('Probefahrt neu gestartet');
    return;
  }
  if (mode === 'hall' && /^Digit[1-5]$/.test(e.code)) {
    const idx = Number(e.code[5]) - 1;
    if (e.shiftKey && idx < 4) {
      room.visit(idx);
    } else if (TOOLS[idx]) {
      sound.unlock();
      selectTool(TOOLS[idx].id, false);
    }
    return;
  }
  room.keys.add(e.code);
});

window.addEventListener('keyup', e => {
  room.keys.delete(e.code);
});

window.addEventListener('blur', () => {
  room.keys.clear();
  releasePlayerWork();
});

// Canvas pointer (Hall/Campus/HQ look + City pan/rotate/click-plot)
let camDrag = null;
let lastCityClick = { time: 0, key: '' };

room.canvas.addEventListener('contextmenu', e => e.preventDefault());

room.canvas.addEventListener('pointerdown', e => {
  if (sheetOpen) return;
  sound.unlock();
  room.canvas.setPointerCapture(e.pointerId);
  camDrag = {
    id: e.pointerId,
    x: e.clientX,
    y: e.clientY,
    sx: e.clientX,
    sy: e.clientY,
    btn: e.button,
    shift: e.shiftKey,
    moved: false
  };
});

room.canvas.addEventListener('pointermove', e => {
  if (!camDrag || camDrag.id !== e.pointerId) return;
  const dx = e.clientX - camDrag.x;
  const dy = e.clientY - camDrag.y;
  camDrag.x = e.clientX;
  camDrag.y = e.clientY;
  if (Math.hypot(e.clientX - camDrag.sx, e.clientY - camDrag.sy) > 6) camDrag.moved = true;

  const mode = room.getMode();
  if (mode === 'hall' || mode === 'campus' || mode === 'hq') {
    room.look(dx, dy);
  } else if (mode === 'city' && camDrag.moved) {
    if (camDrag.btn === 2 || camDrag.shift) {
      room.rotateCity(dx);
    } else {
      room.panCity(dx, dy);
    }
  }
});

room.canvas.addEventListener('pointerup', e => {
  if (!camDrag || camDrag.id !== e.pointerId) return;
  const wasClick = !camDrag.moved && camDrag.btn === 0;
  camDrag = null;
  if (room.getMode() === 'city' && wasClick) {
    const hit = room.pickCityPlot(e.clientX, e.clientY);
    if (hit) {
      sound.click();
      const now = performance.now();
      const isDouble = lastCityClick.key === hit.key && now - lastCityClick.time < 420;
      if (isDouble) {
        if (hit.type === 'hq') {
          setMode('hq');
          lastCityClick = { time: 0, key: '' };
          return;
        }
        if (hit.type === 'track') {
          setMode('track');
          lastCityClick = { time: 0, key: '' };
          return;
        }
        if (game.hallMap[hit.id]?.unlocked) {
          enterHall(hit.id, 0);
          lastCityClick = { time: 0, key: '' };
          return;
        }
      }
      lastCityClick = { time: now, key: hit.key };
      selectedPlot = hit;
      room.focusCityPlot(hit.key);
      updatePlotCard();
    } else {
      selectedPlot = null;
      room.clearCitySelection();
      updatePlotCard();
    }
  }
});

room.canvas.addEventListener('pointercancel', () => { camDrag = null; });

room.canvas.addEventListener('wheel', e => {
  if (sheetOpen || room.getMode() !== 'city') return;
  e.preventDefault();
  room.zoomCity(e.deltaY * 0.045);
}, { passive: false });

// Touch Joystick
let stickDrag = null;
el.stick.addEventListener('pointerdown', e => {
  sound.unlock();
  el.stick.setPointerCapture(e.pointerId);
  stickDrag = e.pointerId;
  updateStick(e);
});
el.stick.addEventListener('pointermove', e => {
  if (stickDrag === e.pointerId) updateStick(e);
});
function endStick() {
  stickDrag = null;
  room.joystick(0, 0);
  el.stick.firstElementChild.style.transform = '';
}
el.stick.addEventListener('pointerup', endStick);
el.stick.addEventListener('pointercancel', endStick);

function updateStick(e) {
  const r = el.stick.getBoundingClientRect();
  let dx = (e.clientX - (r.left + r.width / 2)) / (r.width / 2);
  let dy = (e.clientY - (r.top + r.height / 2)) / (r.height / 2);
  const len = Math.hypot(dx, dy);
  if (len > 1) { dx /= len; dy /= len; }
  room.joystick(dx, dy);
  el.stick.firstElementChild.style.transform = `translate(${dx * 26}px, ${dy * 26}px)`;
}

// =========================================================================
// WORKBENCH TARGETS & FIRST-PERSON FAULT REPAIR (HALL MODE)
// =========================================================================
function releasePlayerWork() {
  if (holdRepair) {
    holdRepair = null;
  }
  const hall = game.activeHall;
  if (drag) {
    const i = drag.i;
    const kind = drag.kind;
    const valid = drag.fraction >= 0.86;
    const res = hall.release(i, valid);
    if (valid) {
      if (kind === 'wire') sound.wire();
      else sound.fit();
    } else {
      sound.testFail();
    }
    drag = null;
    return res;
  }
  if (holdWork) {
    const { i, kind } = holdWork;
    const res = hall.release(i, false);
    if (kind === 'test') {
      if (res.pass) {
        sound.testPass(res.perfect);
        if (res.perfect) say('Präzisionstreffer! +1 Ruf & Qualitätsbonus');
      } else {
        sound.testFail();
      }
    }
    holdWork = null;
    return res;
  }
}

window.addEventListener('pointermove', e => {
  if (!drag || drag.pointerId !== e.pointerId) return;
  const hall = game.activeHall;
  const op = hall.specs[drag.i].ops[drag.j];
  const a = room.project(drag.i, op.from);
  const b = room.project(drag.i, op.point);
  const vx = b.x - a.x;
  const vy = b.y - a.y;
  const len2 = vx * vx + vy * vy || 1;
  const proj = ((e.clientX - a.x) * vx + (e.clientY - a.y) * vy) / len2;
  const distTarget = Math.hypot(e.clientX - b.x, e.clientY - b.y);
  drag.fraction = distTarget < 44 ? 1 : Math.max(0, Math.min(1, proj));
  drag.x = e.clientX;
  drag.y = e.clientY;
});

window.addEventListener('pointerup', e => {
  if (holdRepair && holdRepair.pointerId === e.pointerId) holdRepair = null;
  else if (drag && drag.pointerId === e.pointerId) releasePlayerWork();
  else if (holdWork && holdWork.pointerId === e.pointerId) releasePlayerWork();
});

window.addEventListener('pointercancel', () => releasePlayerWork());

function syncTargets(hall, i) {
  const s = hall.stations[i];
  const p = hall.dock(i);
  const activeKeys = new Set();

  // 1) First-Person Fault Repair target at the station's Takt-Terminal
  if (room.getMode() === 'hall' && !sheetOpen && s.open && s.fault && !room.far(i)) {
    const pr = room.project(i, [-2.55, 1.55, -1.92]);
    if (pr.visible) {
      const fd = FAULT_TYPES.find(x => x.id === s.fault) || FAULT_TYPES[0];
      const key = `repair:${hall.id}:${i}:${s.fault}`;
      activeKeys.add(key);
      let btn = targetNodes.get(key);
      if (!btn) {
        btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'target repair';
        btn.textContent = 'Reparieren: ' + fd.name;
        btn.addEventListener('pointerdown', e => {
          e.stopPropagation();
          sound.unlock();
          selectTool('wrench', false);
          holdRepair = { i, pointerId: e.pointerId };
        });
        el.targets.append(btn);
        targetNodes.set(key, btn);
      }
      btn.classList.toggle('active', !!(holdRepair && holdRepair.i === i));
      btn.style.left = pr.x + 'px';
      btn.style.top = pr.y + 'px';
    }
  }

  // 2) Regular First-Person assembly tasks
  if (room.getMode() === 'hall' && !sheetOpen && s.open && !s.auto && !s.fault && !room.far(i) && p) {
    const avail = hall.available(i, p);
    for (const j of avail) {
      const op = hall.specs[i].ops[j];
      const isDrag = op.kind === 'fit' || op.kind === 'wire';
      const pt = isDrag ? op.from : op.point;
      const pr = room.project(i, pt);
      if (!pr.visible) continue;
      const key = `${hall.id}:${i}:${j}`;
      activeKeys.add(key);
      let btn = targetNodes.get(key);
      if (!btn) {
        btn = document.createElement('button');
        btn.type = 'button';
        const kindCls = op.kind === 'fit' ? 'drag' : op.kind;
        btn.className = 'target ' + kindCls;
        const label = op.kind === 'fit' ? 'Einsetzen: ' + op.name
          : op.kind === 'wire' ? 'Verkabeln: ' + op.name
          : op.kind === 'test' ? 'Prüfen: ' + op.name
          : op.kind === 'press' ? 'Pressen: ' + op.name
          : op.kind === 'spray' ? 'Sprühen: ' + op.name
          : op.kind === 'weld' ? 'Schweißen: ' + op.name
          : 'Schrauben: ' + op.name;
        btn.textContent = label;
        btn.addEventListener('pointerdown', e => {
          e.stopPropagation();
          sound.unlock();
          const matchTool = TOOLS.find(t => t.kinds.includes(op.kind)) || TOOLS[0];
          const toolMatched = room.getTool() === matchTool.id;
          if (!hall.begin(i, j, 'player', toolMatched)) return;
          if (!toolMatched) selectTool(matchTool.id, false);
          if (isDrag) {
            drag = { i, j, kind: op.kind, toolMatched, pointerId: e.pointerId, fraction: 0, x: e.clientX, y: e.clientY };
          } else {
            holdWork = { i, j, kind: op.kind, toolMatched, pointerId: e.pointerId };
          }
        });
        el.targets.append(btn);
        targetNodes.set(key, btn);
      }
      const isActive = (drag && drag.i === i && drag.j === j) || (holdWork && holdWork.i === i && holdWork.j === j);
      btn.classList.toggle('active', !!isActive);
      btn.style.left = (drag && drag.i === i && drag.j === j ? drag.x : pr.x) + 'px';
      btn.style.top = (drag && drag.i === i && drag.j === j ? drag.y : pr.y) + 'px';

      if (drag && drag.i === i && drag.j === j) {
        const dest = room.project(i, op.point);
        if (dest.visible) {
          const dKey = 'drop:' + key;
          activeKeys.add(dKey);
          let drop = targetNodes.get(dKey);
          if (!drop) {
            drop = document.createElement('div');
            drop.className = 'target drop';
            drop.textContent = op.kind === 'wire' ? 'Hier stecken' : 'Hier einsetzen';
            el.targets.append(drop);
            targetNodes.set(dKey, drop);
          }
          drop.classList.toggle('near', drag.fraction >= 0.86);
          drop.style.left = dest.x + 'px';
          drop.style.top = dest.y + 'px';
        }
      }
    }
  }

  for (const [k, node] of targetNodes) {
    if (!activeKeys.has(k)) {
      node.remove();
      targetNodes.delete(k);
    }
  }

  // 3) Worktip progress bar (repair OR assembly task)
  if (room.getMode() === 'hall' && !sheetOpen && holdRepair && holdRepair.i === i && s.fault) {
    const fd = FAULT_TYPES.find(x => x.id === s.fault) || FAULT_TYPES[0];
    el.worktip.hidden = false;
    el.worktip.classList.remove('test');
    el.tip.textContent = `${fd.name} beheben — gedrückt halten`;
    el.fill.style.width = Math.round((s.repairProgress || 0) * 100) + '%';
    return;
  }

  const run = s.run?.who === 'player' ? s.run : null;
  if (room.getMode() === 'hall' && !sheetOpen && run && p) {
    const op = hall.specs[i].ops[run.j];
    const bonusTxt = (holdWork?.toolMatched || drag?.toolMatched) ? ' (+12 % Werkzeug-Bonus)' : '';
    el.worktip.hidden = false;
    el.worktip.classList.toggle('test', op.kind === 'test');
    if (op.kind === 'test') {
      const [lo, hi] = hall.testWindow();
      el.tip.textContent = op.name + ' — im grünen Bereich loslassen!' + bonusTxt;
      el.zone.style.left = (lo * 100) + '%';
      el.zone.style.width = ((hi - lo) * 100) + '%';
      el.needle.style.left = ((run.reading || 0) * 100) + '%';
    } else if (op.kind === 'fit') {
      el.tip.textContent = op.name + ' — Bauteil in die Aufnahme ziehen' + bonusTxt;
      el.fill.style.width = Math.round((drag?.fraction || 0) * 100) + '%';
    } else if (op.kind === 'wire') {
      el.tip.textContent = op.name + ' — Kabel zum markierten Anschluss ziehen' + bonusTxt;
      el.fill.style.width = Math.round((drag?.fraction || 0) * 100) + '%';
    } else if (op.kind === 'press') {
      el.tip.textContent = op.name + ' — Hydraulikpresse gedrückt halten' + bonusTxt;
      el.fill.style.width = Math.round((p.work[run.j] || 0) * 100) + '%';
    } else if (op.kind === 'spray') {
      el.tip.textContent = op.name + ' — Sprühpistole gedrückt halten' + bonusTxt;
      el.fill.style.width = Math.round((p.work[run.j] || 0) * 100) + '%';
    } else if (op.kind === 'weld') {
      el.tip.textContent = op.name + ' — Schweißbrenner gedrückt halten' + bonusTxt;
      el.fill.style.width = Math.round((p.work[run.j] || 0) * 100) + '%';
    } else {
      el.tip.textContent = op.name + ' — Schrauber gedrückt halten' + bonusTxt;
      el.fill.style.width = Math.round((p.work[run.j] || 0) * 100) + '%';
    }
  } else {
    el.worktip.hidden = true;
  }
}

// =========================================================================
// MAIN HUD UPDATE & SIMULATION LOOP
// =========================================================================
function updateSupplyTicker() {
  const show = game.cityUnlocked && room.getMode() !== 'track';
  el.supplyTicker.hidden = !show;
  if (!show) return;
  const key = SUPPLY_ITEMS.map(it => `${it.id}:${Math.floor(game.stock[it.id] || 0)}:${game.buildings[it.producer] || 0}`).join('|');
  if (key === lastSupplyKey) return;
  lastSupplyKey = key;
  el.supplyTicker.innerHTML = SUPPLY_ITEMS.map(it => {
    const qty = Math.floor(game.stock[it.id] || 0);
    const own = (game.buildings[it.producer] || 0) > 0;
    const cls = qty < 4 ? 'low' : own ? 'ok' : '';
    return `<span class="supply-item ${cls}"><i style="background:${it.color}"></i>${esc(it.name)}: <strong>${qty}</strong></span>`;
  }).join('');
}

function updateHud() {
  const used = game.powerUsed();
  const cap = game.powerCap();
  const tier = game.cityTier();
  const autoCount = game.firstLineAutoCount();
  const autoStats = game.campusAutoStats();
  const faults = game.activeFaults();
  const revMin = game.revenuePerMinute();
  const hudKey = `${Math.floor(game.money)}|${used}|${cap}|${game.contracts.length}|${tier.name}|${game.population()}|${game.totalShipped()}|${Math.floor(game.reputation)}|${game.simSpeed}|${game.cityUnlocked}|${autoCount}|${autoStats.activeRobots}|${autoStats.totalSlots}|${faults.length}|${revMin}|${game.customModel.name}`;

  if (hudKey !== lastHudKey) {
    lastHudKey = hudKey;
    el.cash.textContent = eur(game.money);
    el.power.textContent = `${used.toFixed(1).replace('.', ',')} / ${cap} MW`;
    el.powerBox.hidden = !game.cityUnlocked;
    el.powerBox.classList.toggle('overload', used > cap);
    el.contractBtn.hidden = !game.cityUnlocked;
    el.contractBadge.textContent = String(game.contracts.length);

    el.navCampus.classList.toggle('phase-locked', !game.cityUnlocked);
    el.navCity.textContent = game.cityUnlocked ? 'Stadt-Karte' : `Stadt (${autoCount}/4)`;
    el.navCity.classList.toggle('phase-locked', !game.cityUnlocked);
    el.navHq.hidden = !game.cityUnlocked;
    el.navTrack.hidden = !game.cityUnlocked;
    el.quickModeBtn.hidden = !game.cityUnlocked;
    el.tierLabel.textContent = game.cityUnlocked ? tier.name : `Werk I · Band ${autoCount}/4`;

    el.faultAlertBtn.hidden = faults.length === 0;
    el.faultCount.textContent = String(faults.length);

    // Phase 1 Goal Banner inside First-Person card
    el.autoGoal.hidden = game.cityUnlocked;
    if (!game.cityUnlocked) {
      el.autoGoal.innerHTML = `<strong>Ziel: Erstes Autoband automatisieren (${autoCount}/4)</strong><br>Kaufe &amp; programmiere alle 4 Roboterarme — danach öffnen Gelände, HQ &amp; Teststrecke.<div class="auto-bar"><span style="width:${autoCount * 25}%"></span></div>`;
    }

    el.cityTitle.textContent = tier.name;
    el.citySpeedTag.textContent = game.simSpeed + '×';
    el.cityIncome.textContent = `Automatisierung: ${autoStats.activeRobots} / ${autoStats.totalSlots} Roboter (${autoStats.openHalls}/12 Werke) · ${eur(revMin)}/Min`;
    el.cityPop.textContent = fmtNum(game.population());
    el.cityShipped.textContent = fmtNum(game.totalShipped());
    el.cityRep.textContent = fmtNum(game.reputation);

    el.hqRevRate.textContent = eur(revMin) + '/Min';
    el.hqModelTitle.textContent = game.customModel.name;
  }

  updateSupplyTicker();
  syncHallSelect();

  const mode = room.getMode();

  // Context prompt bar ([E] interactions in hall, campus, hq)
  activePrompt = !sheetOpen ? room.getPrompt(game) : null;
  if (activePrompt) {
    el.promptBar.hidden = false;
    el.promptBar.textContent = `[E] ${activePrompt.label} — ${activePrompt.action}`;
  } else {
    el.promptBar.hidden = true;
  }

  if (mode === 'track') {
    syncTrackCarSelect();
    const ts = room.getTrackState();
    const cert = !!game.certifiedHalls[ts.hallId];
    el.trackKmh.textContent = String(ts.kmh);
    el.trackCpText.textContent = `Tor ${ts.cpIndex + 1} / ${ts.cpTotal} · ${ts.cpLabel}`;
    el.trackLapText.textContent = `Zeit: ${ts.lapTime.toFixed(1).replace('.', ',')} s`;
    el.trackTopText.textContent = `Spitze: ${ts.topKmh} km/h`;
    el.trackCertTag.textContent = cert ? 'Zertifiziert (+15 %)' : 'Prüffahrt';
    el.trackCertTag.className = 'mode-tag ' + (cert ? 'ok' : 'warn');
    return;
  }

  if (mode === 'hall') {
    const hall = game.activeHall;
    const i = room.nearest();
    const s = hall.stations[i];
    const sp = hall.specs[i];
    const p = hall.dock(i);
    const st = statusMeta(hall.status(i));
    const phaseDone = p ? sp.phases.map((_, ph) => sp.ops.every((o, j) => o.phase !== ph || p.work[j] >= 1)) : [];
    const curPhase = p ? sp.ops.find((_, j) => p.work[j] < 1)?.phase : -1;
    const out = hall.outgoing(i).length;
    const capBuf = hall.capacity(i);
    const canOpenHere = !s.open && (i === 0 || hall.stations[i - 1].open);
    const openCost = hall.price(i, 'open');
    const robCost = hall.price(i, 'robot');
    const canAffordOpen = canOpenHere && game.money >= openCost;
    const canAffordRob = s.open && !s.robot && game.money >= robCost;
    const isRecHere = hall.record?.i === i;
    const recCount = isRecHere ? hall.record.cues.length : 0;
    const wearInt = Math.round(s.wear || 0);
    const faultMask = hall.stations.map(x => x.fault ? '1' : '0').join('');

    const stKey = `${hall.id}|${i}|${s.open}|${s.robot}|${!!s.program}|${s.auto}|${s.staff}|${st.label}|${curPhase}|${phaseDone.join('')}|${out}|${capBuf}|${Math.round(hall.estTakt(i) * 10)}|${hall.reward(i, true)}|${isRecHere}|${recCount}|${canAffordOpen}|${canAffordRob}|${wearInt}|${s.fault || ''}|${faultMask}`;

    if (stKey !== lastStationKey) {
      lastStationKey = stKey;
      el.nr.textContent = '0' + (i + 1);
      el.stName.textContent = sp.name;
      el.mode.textContent = s.fault ? 'Störung!'
        : isRecHere ? `Aufnahme ${recCount}/${sp.ops.length}`
        : !s.open ? 'Gesperrt'
        : s.auto ? 'Roboter aktiv'
        : s.robot ? 'Roboter bereit'
        : s.staff ? 'Team + Hand'
        : 'Handarbeit';
      el.mode.className = 'mode-tag ' + st.cls;
      el.taktRow.textContent = `Takt: ${s.open ? fmtTakt(hall.estTakt(i)) : '—'} · ${st.label}`;

      // Station quick-jump buttons
      Array.from(el.stationJump.children).forEach((btn, idx) => {
        btn.classList.toggle('active', idx === i);
        btn.classList.toggle('fault', !!hall.stations[idx].fault);
      });

      // Wear indicator
      const showWear = s.open && (wearInt > 0 || !!s.fault);
      el.wearRow.hidden = !showWear;
      if (showWear) {
        const health = Math.max(0, 100 - wearInt);
        el.wearText.textContent = s.fault ? 'STÖRUNG — am Terminal reparieren!' : `Zustand: ${health} %`;
        el.wearFill.style.width = health + '%';
        el.wearFill.className = health < 28 || s.fault ? 'bad' : health < 60 ? 'warn' : 'ok';
      }

      el.steps.innerHTML = sp.phases.map((label, idx) => {
        const cls = phaseDone[idx] ? 'done' : idx === curPhase ? 'now' : '';
        return `<li class="${cls}">${idx + 1}. ${esc(label)}</li>`;
      }).join('');

      // Inline First-Person action buttons right on the workbench card!
      let actHtml = '';
      if (!s.open) {
        actHtml = `<button type="button" class="primary" data-card-act="open" data-i="${i}" ${canAffordOpen ? '' : 'disabled'}>
          Station freischalten (${eur(openCost)})
        </button>`;
      } else if (s.fault) {
        const fd = FAULT_TYPES.find(x => x.id === s.fault) || FAULT_TYPES[0];
        actHtml = `<span class="tag bad" style="padding:5px 8px">Störung: ${esc(fd.name)} — Ziel am Terminal gedrückt halten!</span>`;
      } else if (!s.robot) {
        actHtml = `<button type="button" class="primary" data-card-act="buyRobot" data-i="${i}" ${canAffordRob ? '' : 'disabled'}>
          Roboterarm kaufen (${eur(robCost)})
        </button>`;
      } else if (isRecHere) {
        actHtml = `<button type="button" class="danger" data-card-act="cancelTeach" data-i="${i}">
          Aufnahme abbrechen (${recCount}/${sp.ops.length})
        </button>`;
      } else if (!s.program) {
        actHtml = `<button type="button" class="primary" data-card-act="teach" data-i="${i}">
          Roboter programmieren
        </button>`;
      } else {
        actHtml = `<button type="button" class="${s.auto ? '' : 'primary'}" data-card-act="toggleAuto" data-i="${i}">
          ${s.auto ? 'Roboter pausieren' : 'Roboter starten'}
        </button>
        <button type="button" data-card-act="teach" data-i="${i}">Neu programmieren</button>`;
      }
      el.cardActions.innerHTML = actHtml;

      el.buf.textContent = i < 3 ? `Puffer: ${out}/${capBuf}` : `Ausgeliefert: ${fmtNum(hall.shipped)}`;
      el.pay.textContent = s.open ? `Prämie: ${eur(hall.reward(i, !s.auto))}` : `Freischalten: ${eur(openCost)}`;
    }

    syncTargets(hall, i);
  }
}

const trackCallbacks = {
  onCheckpoint(idx, total, label) {
    sound.checkpoint();
    say(`Tor ${idx}/${total}: ${label}`);
  },
  onLapComplete(hallId, lapSec, topKmh) {
    const res = game.completeTestLap(hallId, lapSec, topKmh);
    sound.contract();
    saveGame();
    lastHudKey = '';
    lastTrackSelectKey = '';
    if (res) {
      const name = game.customModel.baseHall === hallId ? game.customModel.name : game.hallMap[hallId]?.def.vehicle;
      if (res.firstCert) {
        say(`${name} ZERTIFIZIERT (${lapSec.toFixed(1).replace('.', ',')} s · ${Math.round(topKmh)} km/h)! +15 % dauerhafter Verkaufswert & +${eur(res.cashBonus)}`);
      } else {
        say(`Runde abgeschlossen (${lapSec.toFixed(1).replace('.', ',')} s · ${Math.round(topKmh)} km/h)${res.isRecord ? ' — NEUER REKORD!' : ''} +${eur(res.cashBonus)}`);
      }
    }
  }
};

let lastTime = performance.now();
let saveAccum = 0;

function tick(now) {
  const dt = Math.min(0.05, (now - lastTime) / 1000);
  lastTime = now;

  const playing = !sheetOpen;
  const mode = room.getMode();
  const events = game.advance(dt, playing);

  // First-Person Fault Repair tick
  if (holdRepair && playing && mode === 'hall') {
    const res = game.activeHall.repairStation(holdRepair.i, dt * 0.65);
    if (res === 'progress') {
      sound.repair(now);
    } else if (res === 'done') {
      holdRepair = null;
      sound.complete();
      saveGame();
      lastStationKey = '';
      lastHudKey = '';
      say('Störung erfolgreich behoben! +Bonus & +1 Ruf');
    } else {
      holdRepair = null;
    }
  }

  // First-Person Assembly Hold Sound
  if (holdWork && playing && mode === 'hall') {
    const run = game.activeHall.stations[holdWork.i].run;
    if (run?.who === 'player') {
      if (holdWork.kind === 'bolt') sound.wrench(now);
      else if (holdWork.kind === 'weld') sound.weld(now);
      else if (holdWork.kind === 'press') sound.press(now);
      else if (holdWork.kind === 'spray') sound.spray(now);
    } else {
      holdWork = null;
      sound.complete();
    }
  }

  // Track cockpit engine sound
  if (mode === 'track' && playing) {
    const ts = room.getTrackState();
    if (ts.kmh > 4) {
      const isElectric = ts.hallId === 'elektro' || (game.customModel.baseHall === ts.hallId && game.customModel.drive === 'ev');
      sound.engine(now, ts.speedNorm, isElectric);
    }
  }

  for (const ev of events) {
    if (ev.type === 'cityUnlocked') {
      sound.contract();
      saveGame();
      lastHudKey = '';
      lastStationKey = '';
      openSheet('unlocked');
    } else if (ev.type === 'fault') {
      const h = game.hallMap[ev.hall];
      const fd = FAULT_TYPES.find(x => x.id === ev.fault) || FAULT_TYPES[0];
      sound.alarm();
      lastStationKey = '';
      lastHudKey = '';
      say(`Störung in ${h.def.code} · St. 0${ev.i + 1}: ${fd.name}!`);
    } else if (ev.type === 'autoRepaired') {
      const h = game.hallMap[ev.hall];
      lastStationKey = '';
      lastHudKey = '';
      say(`Instandhaltungsteam hat ${h.def.code} · St. 0${ev.i + 1} repariert.`);
    } else if (ev.type === 'stage' && ev.hall === game.activeHallId && mode === 'hall') {
      sound.complete();
    } else if (ev.type === 'shipped') {
      if (ev.bonus > 0) {
        sound.contract();
        say(`${game.hallMap[ev.hall].def.vehicle} ausgeliefert! +${eur(ev.bonus)} Bonus`);
      }
    }
  }

  room.render(dt, game, playing, drag, trackCallbacks);
  updateHud();

  saveAccum += dt;
  if (saveAccum > 1.5 && game.changed !== savedChange) {
    saveGame();
    saveAccum = 0;
  }

  requestAnimationFrame(tick);
}

// Initial state
setMode('hall');
updateHud();
requestAnimationFrame(tick);
