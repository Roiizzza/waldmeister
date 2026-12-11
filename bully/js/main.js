// Bully – Einstieg: Menü, HUD, Spielschleife und Steuerung der eigenen Figur.
import { DEFAULTS, STORE_KEY, TEAMS, PHYS, RINK } from './config.js';
import { Match, clamp, randn } from './sim.js';
import { updateAI } from './ai.js';
import { Renderer } from './render.js';
import { Input } from './input.js';
import { Sfx } from './audio.js';

const $ = (id) => document.getElementById(id);
const STEP = 1 / 120;

// ---------- Einstellungen ----------
let settings = { ...DEFAULTS };
try { Object.assign(settings, JSON.parse(localStorage.getItem(STORE_KEY) || '{}')); } catch { /* ignorieren */ }
const save = () => { try { localStorage.setItem(STORE_KEY, JSON.stringify(settings)); } catch { /* voll/privat */ } };

const canvas = $('cv');
const ren = new Renderer(canvas, settings);
const inp = new Input(canvas);
const sfx = new Sfx(); sfx.setOn(settings.sound);
if (inp.touch) document.body.classList.add('touch');

let state = 'menu';     // 'menu' | 'play'
let m = new Match({ ...settings, human: false, periodMin: 20, difficulty: 'normal' });
ren.setMatch(m);
let charging = false, chargeT = 0, msgT = 0, hintT = 0;
let goals = [];

// ---------- Menü ----------
const form = $('settings');
function fillForm() {
  for (const el of form.querySelectorAll('[name]')) {
    const v = settings[el.name];
    if (el.type === 'checkbox') el.checked = !!v;
    else el.value = String(v);
  }
  $('sensVal').textContent = Number(settings.sens).toFixed(1);
}
form.addEventListener('input', (e) => {
  const el = e.target;
  if (!el.name) return;
  let v = el.type === 'checkbox' ? el.checked : el.value;
  if (['periodMin', 'periods', 'sens'].includes(el.name)) v = Number(v);
  settings[el.name] = v;
  if (el.name === 'sens') $('sensVal').textContent = v.toFixed(1);
  if (el.name === 'sound') sfx.setOn(v);
  if (el.name === 'quality') $('qualityNote').hidden = false;
  save();
});
fillForm();

function show(id, on = true) { $(id).classList.toggle('hidden', !on); }

$('btnStart').onclick = startGame;
$('btnHelp').onclick = () => show('help');
$('btnHelpClose').onclick = () => show('help', false);
$('btnResume').onclick = () => { sfx.init(); if (inp.touch) { show('pause', false); paused = false; } else inp.lock(); };
$('btnRestart').onclick = () => startGame();
$('btnQuit').onclick = toMenu;
$('btnBreak').onclick = () => { show('break', false); m.resume(); if (!inp.touch) inp.lock(); };
$('btnAgain').onclick = () => startGame();
$('btnEndMenu').onclick = toMenu;
$('tPause').addEventListener('click', () => { paused = true; });

let paused = false;
inp.onUnlock = () => { if (state === 'play' && m.phase !== 'break' && m.phase !== 'end') paused = true; };
document.addEventListener('pointerlockchange', () => { if (inp.locked) paused = false; });
addEventListener('resize', () => ren.resize());
document.addEventListener('visibilitychange', () => { if (document.hidden && state === 'play') paused = true; });

function startGame() {
  sfx.init();
  for (const id of ['menu', 'pause', 'end', 'break', 'help']) show(id, false);
  m = new Match({ ...settings, human: true });
  ren.setMatch(m);
  ren.view = 'fp';
  goals = [];
  state = 'play'; paused = false;
  inp.enabled = true;
  charging = false;
  document.body.classList.add('playing');
  document.body.classList.toggle('goalie', settings.role === 'goalie');
  setTouchLabels();
  if (!inp.touch) inp.lock();
  faceHuman();
}

function toMenu() {
  for (const id of ['pause', 'end', 'break']) show(id, false);
  inp.unlock();
  state = 'menu'; inp.enabled = false;
  document.body.classList.remove('playing', 'goalie');
  m = new Match({ ...settings, human: false, periodMin: 20 });
  ren.setMatch(m);
  fillForm();
  show('menu');
}

function setTouchLabels() {
  const g = settings.role === 'goalie';
  $('tShoot').textContent = g ? 'BUTTERFLY' : 'SCHUSS';
  $('tCheck').textContent = g ? 'HECHT' : 'CHECK';
  $('tSprint').style.display = g ? 'none' : '';
}

function faceHuman() {
  const s = m.humanSk;
  if (!s) return;
  ren.yaw = s.face; ren.pitch = s.isG ? -0.22 : -0.5;
}

// ---------- Meldungen ----------
function msg(text, sub = '', t = 1.6, cls = '') {
  $('msgMain').textContent = text; $('msgSub').textContent = sub;
  $('msg').className = cls; msgT = t;
}
function hint(text, t = 1.2) { $('hint').textContent = text; hintT = t; }

// ---------- eigene Figur ----------
function humanControl(dt) {
  const s = m.humanSk;
  if (!s) return;
  const sens = 0.0022 * settings.sens;
  ren.yaw += inp.dx * sens;
  ren.pitch = clamp(ren.pitch - inp.dy * sens * (settings.invertY ? -1 : 1), -1.25, 0.75);
  if (inp.down('view')) ren.view = ren.view === 'fp' ? 'tp' : 'fp';
  s.face = ren.yaw;
  const mv = inp.moveVec();
  const fx = Math.cos(ren.yaw), fz = Math.sin(ren.yaw);
  const wx = fx * mv.y - fz * mv.x, wz = fz * mv.y + fx * mv.x;
  const live = m.phase === 'live';
  const P = m.puck;

  if (!s.isG) {
    s.input.mx = live ? wx : 0; s.input.mz = live ? wz : 0;
    s.input.sprint = inp.hold('sprint');
    if (m.phase === 'faceoff' && inp.down('shoot')) m.faceoffPress();
    if (!live) { charging = false; return; }
    if (P.owner === s) {
      if (inp.down('shoot')) { charging = true; chargeT = 0; }
      if (charging) chargeT += dt;
      if (charging && !inp.hold('shoot')) { charging = false; humanShoot(s); }
      else if (inp.down('pass')) { charging = false; humanPass(s); }
    } else {
      charging = false;
      if (inp.down('shoot')) m.poke(s);
      if (inp.down('check')) m.check(s);
      if (inp.down('pass') || inp.down('call')) {
        const mate = P.owner && P.owner.team === s.team;
        s.callPass = 1.4;
        hint(mate ? 'Pass gefordert!' : 'Frei!');
      }
    }
  } else {
    s.gv = live ? { x: wx * PHYS.goalieSpeed, z: wz * PHYS.goalieSpeed } : { x: 0, z: 0 };
    if (P.owner === s) {
      s.butterfly = false; s.holdT += dt;
      if (inp.down('shoot') || inp.down('pass') || s.holdT > 6) humanPass(s);
      else if (s.holdT < 0.1) hint('Puck gefangen – Klick oder Rechtsklick zum Passen', 2);
    } else {
      s.butterfly = live && inp.hold('shoot');
      if (live && inp.down('check') && s.diveT <= 0) {
        s.diveDir = Math.abs(wz) > 0.2 ? Math.sign(wz) : Math.sign(P.pos.z - s.pos.z) || 1;
        s.diveT = 0.55;
      }
    }
  }
}

function humanShoot(s) {
  const ch = Math.min(1, chargeT / 0.9);
  const aim = ren.aimPoint(s);
  const spd = s.speed();
  const P = m.puck;
  const speed = 15 + 19 * ch;
  const d = Math.hypot(aim.x - P.pos.x, aim.z - P.pos.z);
  const err = 0.012 + 0.03 * ch + 0.012 * spd / 10;
  const a = Math.atan2(aim.z - P.pos.z, aim.x - P.pos.x) + randn() * err;
  const tx = P.pos.x + Math.cos(a) * d, tz = P.pos.z + Math.sin(a) * d;
  const ty = Math.max(0.02, aim.y + randn() * err * d * 0.6);
  m.shootAt(s, tx, ty, tz, speed);
  if (ch > 0.8) ren.shake = 0.5;
}

function humanPass(s) {
  const P = m.puck;
  const f = { x: Math.cos(ren.yaw), z: Math.sin(ren.yaw) };
  let best = null, bs = Math.cos(80 * Math.PI / 180);
  for (const t of m.mates(s)) {
    if (t.isG) continue;
    const dx = t.pos.x - s.pos.x, dz = t.pos.z - s.pos.z, d = Math.hypot(dx, dz) || 1;
    const c = (dx * f.x + dz * f.z) / d;
    if (c > bs) { bs = c; best = t; }
  }
  if (s.isG) {
    P.pos = { x: s.pos.x + f.x * 0.6, y: 0, z: s.pos.z + f.z * 0.6 };
  }
  if (best) m.passTo(s, best, 0.25);
  else m.passDir(s, ren.yaw, 16);
}

// ---------- Ereignisse ----------
function near(x, z) {
  const c = ren.cam.position;
  return clamp(1 - Math.hypot(x - c.x, z - c.z) / 55, 0.12, 1);
}

function handleEvents() {
  const hs = m.humanSk;
  for (const e of m.events) {
    const P = m.puck;
    switch (e.type) {
      case 'shot': sfx.play('shot', e.v, near(P.pos.x, P.pos.z)); ren.spray(P.pos.x, P.pos.z, P.vel.x * 0.1, P.vel.z * 0.1, 8, 0.8); ren.crowd.excite = Math.max(ren.crowd.excite, 0.2); break;
      case 'pass': sfx.play('pass', e.v, near(P.pos.x, P.pos.z)); break;
      case 'pickup': sfx.play('pickup', 1, near(P.pos.x, P.pos.z)); if (e.s === hs) hint('Puck!', 0.8); break;
      case 'board': case 'glass': sfx.play(e.type, e.v, near(e.x, e.z)); break;
      case 'post': sfx.play('post'); msg('Pfosten!', '', 1); ren.crowd.excite = 0.6; break;
      case 'save': sfx.play('save', 1, near(P.pos.x, P.pos.z)); ren.crowd.excite = Math.max(ren.crowd.excite, 0.35);
        if (hs && e.g === hs) hint(e.hold ? 'Gefangen!' : 'Parade!', 1); break;
      case 'check': sfx.play('check', 1, near(e.hit.pos.x, e.hit.pos.z)); ren.spray(e.hit.pos.x, e.hit.pos.z, e.hit.vel.x, e.hit.vel.z, 16, 1.4);
        if (hs && (e.hit === hs || e.s === hs)) { ren.shake = 1; hint(e.hit === hs ? 'Gecheckt!' : 'Check!', 1); }
        ren.crowd.excite = Math.max(ren.crowd.excite, 0.45); break;
      case 'steal': if (hs && e.s === hs) hint('Puck erobert!', 1); break;
      case 'poke': sfx.play('poke', 1, near(e.s.pos.x, e.s.pos.z)); break;
      case 'scrape': sfx.play('scrape', 1, near(e.s.pos.x, e.s.pos.z)); if (Math.random() < 0.3) ren.spray(e.s.pos.x, e.s.pos.z, e.s.vel.x, e.s.vel.z, 3, 0.9); break;
      case 'drop': sfx.play('drop'); if (hs && hs.role === 'C') hint(e.win === 0 ? 'Bully gewonnen' : 'Bully verloren', 1); break;
      case 'faceoff': faceHuman(); if (state === 'play') msg('Bully', hs && hs.role === 'C' ? 'Klick, sobald der Puck fällt' : '', 1.4, 'small'); break;
      case 'goal': {
        sfx.play('horn'); sfx.play('whistle');
        ren.crowd.excite = e.team === 0 ? 1 : 0.5; ren.shake = 0.6;
        const who = e.scorer ? `#${e.scorer.num}${e.scorer === hs ? ' (du)' : ''}` : 'Eigentor';
        msg('TOR!', `${TEAMS[e.team].name} · ${who}`, 3, e.team === 0 ? 'home' : 'away');
        goals.push({ team: e.team, who, t: m.lastGoal });
        break;
      }
      case 'whistle':
        sfx.play('whistle');
        if (e.reason !== 'Drittelende' && e.reason !== 'Ende der Verlängerung') msg(e.reason, e.reason === 'Abseits' ? 'Bully in der neutralen Zone' : e.reason === 'Icing' ? 'Bully im Verteidigungsdrittel' : '', 1.8, 'small');
        break;
      case 'break':
        if (state !== 'play') { m.resume(); break; }
        inp.unlock();
        $('breakTitle').textContent = e.ot ? 'Unentschieden!' : `Ende ${m.period}. Drittel`;
        $('breakSub').textContent = e.ot ? 'Verlängerung: Das nächste Tor entscheidet.' : `Stand ${m.score[0]} : ${m.score[1]} · Schüsse ${m.shots[0]} : ${m.shots[1]}`;
        show('break');
        break;
      case 'end':
        if (state !== 'play') { m = new Match({ ...settings, human: false, periodMin: 20 }); ren.setMatch(m); break; }
        sfx.play('horn');
        inp.unlock();
        showEnd();
        break;
    }
  }
  m.events.length = 0;
}

function showEnd() {
  const [a, b] = m.score;
  $('endTitle').textContent = a > b ? 'Sieg!' : a < b ? 'Niederlage' : 'Unentschieden';
  $('endScore').innerHTML = `<span style="color:${TEAMS[0].css}">${TEAMS[0].name}</span> ${a} : ${b} <span style="color:${TEAMS[1].css}">${TEAMS[1].name}</span>`;
  $('endStats').innerHTML = `Schüsse aufs Tor: ${m.shots[0]} : ${m.shots[1]}${m.ot ? ' · nach Verlängerung' : ''}<br>` +
    (goals.length ? goals.map((g) => `${g.t.period === 'V' ? 'Verl.' : g.t.period + '. Drittel'} – <b style="color:${TEAMS[g.team].css}">${TEAMS[g.team].short}</b> ${g.who}`).join('<br>') : 'Keine Tore');
  show('end');
}

// ---------- HUD ----------
const mini = $('mini'), mg = mini.getContext('2d');
function drawMini() {
  const w = mini.width, h = mini.height, sx = w / (RINK.L * 2 + 2), sz = h / (RINK.W * 2 + 2);
  const X = (x) => (x + RINK.L + 1) * sx, Z = (z) => (z + RINK.W + 1) * sz;
  mg.clearRect(0, 0, w, h);
  mg.fillStyle = 'rgba(230,242,250,0.85)'; mg.strokeStyle = '#33404f'; mg.lineWidth = 2;
  mg.beginPath(); mg.roundRect(X(-RINK.L), Z(-RINK.W), RINK.L * 2 * sx, RINK.W * 2 * sz, RINK.R * sx); mg.fill(); mg.stroke();
  mg.fillStyle = '#c8202a'; mg.fillRect(X(0) - 1, Z(-RINK.W), 2, RINK.W * 2 * sz);
  mg.fillStyle = '#1d4fb0'; for (const b of [-RINK.BLUE, RINK.BLUE]) mg.fillRect(X(b) - 1, Z(-RINK.W), 2, RINK.W * 2 * sz);
  mg.fillStyle = '#c8202a'; for (const g of [-RINK.GOAL_X, RINK.GOAL_X]) mg.fillRect(X(g) - 0.5, Z(-RINK.GOAL_HW * 2), 2, RINK.GOAL_HW * 4 * sz);
  for (const s of m.skaters) {
    const me = s === m.humanSk;
    mg.fillStyle = TEAMS[s.team].css;
    mg.beginPath(); mg.arc(X(s.pos.x), Z(s.pos.z), me ? 5 : 3.6, 0, Math.PI * 2); mg.fill();
    if (me) {
      mg.strokeStyle = '#fff'; mg.lineWidth = 2; mg.stroke();
      mg.beginPath(); mg.moveTo(X(s.pos.x), Z(s.pos.z)); mg.lineTo(X(s.pos.x + Math.cos(ren.yaw) * 4), Z(s.pos.z + Math.sin(ren.yaw) * 4)); mg.stroke();
    }
  }
  mg.fillStyle = '#000'; mg.beginPath(); mg.arc(X(m.puck.pos.x), Z(m.puck.pos.z), 2.6, 0, Math.PI * 2); mg.fill();
  mg.strokeStyle = '#ffd34d'; mg.lineWidth = 1.5; mg.stroke();
}

function updateHUD(dt) {
  const mm = Math.floor(m.clock / 60), ss = Math.floor(m.clock % 60);
  $('sHome').textContent = m.score[0]; $('sAway').textContent = m.score[1];
  $('sClock').textContent = `${mm}:${String(ss).padStart(2, '0')}`;
  $('sPer').textContent = m.ot ? 'Verl.' : `${m.period}/${m.o.periods}`;
  const hs = m.humanSk;
  if (hs && !hs.isG) {
    $('stamFill').style.width = (hs.stamina * 100).toFixed(0) + '%';
    $('charge').classList.toggle('on', charging);
    $('chargeFill').style.width = (Math.min(1, chargeT / 0.9) * 100).toFixed(0) + '%';
  }
  document.body.classList.toggle('hasPuck', !!hs && m.puck.owner === hs);
  msgT -= dt; $('msg').classList.toggle('show', msgT > 0);
  hintT -= dt; $('hint').classList.toggle('show', hintT > 0);
  $('cross').classList.toggle('hidden', ren.view === 'tp');
  const pauseVis = state === 'play' && paused && m.phase !== 'break' && m.phase !== 'end';
  show('pause', pauseVis);
  drawMini();
}

// ---------- Schleife ----------
let last = performance.now(), acc = 0, crowdLvl = 0;
function frame(now) {
  requestAnimationFrame(frame);
  const dt = Math.min(0.05, (now - last) / 1000); last = now;
  const running = state === 'menu' || (!paused && m.phase !== 'break' && m.phase !== 'end');
  if (state === 'play' && !paused) humanControl(dt);
  if (running) {
    acc += dt;
    while (acc >= STEP) {
      if (m.phase === 'live') updateAI(m, STEP);
      m.step(STEP);
      acc -= STEP;
    }
    handleEvents();
  } else acc = 0;
  crowdLvl += ((ren.crowd.excite + (m.phase === 'goal' ? 0.6 : 0)) - crowdLvl) * Math.min(1, dt * 2);
  sfx.crowd(crowdLvl);
  ren.render(m, dt);
  if (state === 'play') updateHUD(dt);
  inp.endFrame();
}
requestAnimationFrame(frame);

// Zugriff für Tests in der Browser-Konsole
window.bully = { get match() { return m; }, ren, settings };
