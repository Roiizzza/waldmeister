/* Flughafen-Valet – Spielablauf, Eingabe, Darstellung */
(function () {
'use strict';
const C = ValetCore, CARS = C.CARS, TRAILERS = C.TRAILERS, SHIFTS = C.SHIFTS, clamp = C.clamp, angDiff = C.angDiff;
const $ = id => document.getElementById(id);
const cv = $('cv'), ctx = cv.getContext('2d');
const SAVE_KEY = 'flughafen-valet:save';

/* ---------------- Speicherstand ---------------- */
function loadSave() {
  let s = null; try { s = JSON.parse(localStorage.getItem(SAVE_KEY)); } catch (e) {}
  s = s && typeof s === 'object' ? s : {};
  if (!Array.isArray(s.stars)) s.stars = [];
  while (s.stars.length < SHIFTS.length) s.stars.push(0);
  s.cash = +s.cash || 0; s.snd = s.snd === 0 ? 0 : 1; s.seen = s.seen ? 1 : 0;
  return s;
}
function persist() { try { localStorage.setItem(SAVE_KEY, JSON.stringify(save)); } catch (e) {} }
let save = loadSave();
/* ---------------- Admin-Modus (Testen/Cheats; Ergebnisse zählen dann nicht für Sterne/Konto) ---------------- */
const ADMIN_KEY = 'flughafen-valet:admin';
const admin = { on: false, god: false };
try { admin.on = localStorage.getItem(ADMIN_KEY) === '1' || /[?&]admin\b/.test(location.search); } catch (e) {}
function setAdmin(v) { admin.on = v; if (!v) admin.god = false; try { localStorage.setItem(ADMIN_KEY, v ? '1' : '0'); } catch (e) {} const b = document.getElementById('bAdmin'); if (b) b.style.display = v ? '' : 'none'; }

/* ---------------- Ton ---------------- */
let AC = null, eng = null;
function audioInit() {
  if (AC) { if (AC.state === 'suspended') AC.resume(); return; }
  try {
    AC = new (window.AudioContext || window.webkitAudioContext)();
    const o = AC.createOscillator(), g = AC.createGain(), f = AC.createBiquadFilter();
    o.type = 'sawtooth'; o.frequency.value = 50; f.type = 'lowpass'; f.frequency.value = 260; g.gain.value = 0;
    o.connect(f); f.connect(g); g.connect(AC.destination); o.start(); eng = { o, g };
  } catch (e) { AC = null; }
}
function beep(f, d, v, type, slide) {
  if (!AC || !save.snd) return;
  const t = AC.currentTime, o = AC.createOscillator(), g = AC.createGain();
  o.type = type || 'square'; o.frequency.setValueAtTime(f, t); if (slide) o.frequency.exponentialRampToValueAtTime(slide, t + d);
  g.gain.setValueAtTime(v || 0.05, t); g.gain.exponentialRampToValueAtTime(0.0001, t + d);
  o.connect(g); g.connect(AC.destination); o.start(t); o.stop(t + d + 0.02);
}
const sfx = {
  click() { beep(660, 0.07, 0.04, 'triangle'); },
  thud() { beep(120, 0.22, 0.12, 'sawtooth', 50); },
  good() { beep(523, 0.12, 0.06, 'triangle'); setTimeout(() => beep(784, 0.18, 0.06, 'triangle'), 110); },
  fanfare() { [523, 659, 784, 1047].forEach((f, i) => setTimeout(() => beep(f, 0.2, 0.06, 'triangle'), i * 120)); },
  tube() { beep(300, 0.9, 0.05, 'sine', 1400); },
  warn() { beep(200, 0.15, 0.05, 'square'); }
};
function engineUpdate(v, on) {
  if (!eng || !AC) return;
  const t = AC.currentTime;
  eng.g.gain.setTargetAtTime(on && save.snd ? 0.025 + Math.min(0.03, Math.abs(v) * 0.005) : 0, t, 0.08);
  eng.o.frequency.setTargetAtTime(48 + Math.abs(v) * 13, t, 0.08);
}

/* ---------------- Eingabe ---------------- */
const inp = { steer: 0, wheelTouch: false, gas: false, brake: false, keys: {}, joy: { x: 0, y: 0, id: null, bx: 0, by: 0 }, fwdHold: 0, backHold: 0, lastWheelTap: 0 };
let G = null;               // aktuelles Spiel
let screenOn = true;

addEventListener('keydown', e => {
  if (e.repeat && ['KeyE', 'Enter', 'KeyR', 'KeyZ'].includes(e.code)) return;
  audioInit();
  inp.keys[e.code] = true;
  if (['Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.code)) e.preventDefault();
  if (!G || screenOn) return;
  if (e.code === 'KeyE' || e.code === 'Enter') doAction();
  else if (e.code === 'KeyR') toggleGear();
  else if (e.code === 'KeyZ') cycleZoom();
  else if (e.code === 'Escape' || e.code === 'KeyP') pauseGame();
  else if (e.code === 'F9' && admin.on) { e.preventDefault(); adminPanel(); }
});
addEventListener('keyup', e => { inp.keys[e.code] = false; });
addEventListener('blur', () => { inp.keys = {}; inp.gas = inp.brake = false; });
document.addEventListener('visibilitychange', () => { if (document.hidden && G && !screenOn) pauseGame(); });

function hold(el, on, off) {
  el.addEventListener('pointerdown', e => { e.preventDefault(); audioInit(); try { el.setPointerCapture(e.pointerId); } catch (x) {} on(e); });
  const up = e => { off(e); };
  el.addEventListener('pointerup', up); el.addEventListener('pointercancel', up); el.addEventListener('lostpointercapture', up);
  el.addEventListener('contextmenu', e => e.preventDefault());
}
hold($('gas'), () => { inp.gas = true; inp.power = 0.4; $('gas').classList.add('on'); }, () => { inp.gas = false; $('gas').classList.remove('on'); });
hold($('brake'), () => { inp.brake = true; $('brake').classList.add('on'); }, () => { inp.brake = false; $('brake').classList.remove('on'); });
(function wheel() {
  const z = $('wheelzone'); let sx = 0, s0 = 0, id = null;
  z.addEventListener('pointerdown', e => {
    e.preventDefault(); audioInit(); if (id !== null) return;
    id = e.pointerId; try { z.setPointerCapture(id); } catch (x) {}
    const now = performance.now(); if (now - inp.lastWheelTap < 280) inp.steer = 0; inp.lastWheelTap = now;
    sx = e.clientX; s0 = inp.steer; inp.wheelTouch = true;
  });
  z.addEventListener('pointermove', e => {
    if (e.pointerId !== id) return;
    const range = Math.max(70, z.getBoundingClientRect().width * 0.36);
    let v = s0 + (e.clientX - sx) / range; if (Math.abs(v) < 0.04) v = 0;
    inp.steer = clamp(v, -1, 1);
  });
  const end = e => { if (e.pointerId !== id) return; id = null; inp.wheelTouch = false; };
  z.addEventListener('pointerup', end); z.addEventListener('pointercancel', end); z.addEventListener('lostpointercapture', end);
})();
$('act').addEventListener('pointerdown', e => { e.preventDefault(); audioInit(); doAction(); });
$('gear').addEventListener('pointerdown', e => { e.preventDefault(); audioInit(); toggleGear(); });
$('bPause').addEventListener('pointerdown', e => { e.preventDefault(); audioInit(); pauseGame(); });
$('bZoom').addEventListener('pointerdown', e => { e.preventDefault(); cycleZoom(); });
$('bSnd').addEventListener('pointerdown', e => { e.preventDefault(); audioInit(); save.snd = save.snd ? 0 : 1; persist(); $('bSnd').textContent = save.snd ? '🔊' : '🔇'; });
$('bSnd').textContent = save.snd ? '🔊' : '🔇';
$('bAdmin').addEventListener('pointerdown', e => { e.preventDefault(); adminPanel(); });
$('bAdmin').style.display = admin.on ? '' : 'none';

// Laufen: schwebender Joystick auf der linken Bildschirmhälfte
cv.addEventListener('pointerdown', e => {
  audioInit();
  if (!G || screenOn || G.phase !== 'foot' || inp.joy.id !== null || e.clientX > innerWidth * 0.62) return;
  e.preventDefault(); try { cv.setPointerCapture(e.pointerId); } catch (x) {}
  inp.joy.id = e.pointerId; inp.joy.bx = e.clientX; inp.joy.by = e.clientY; inp.joy.x = inp.joy.y = 0;
  const s = $('stick'); s.style.display = 'block'; s.style.left = (e.clientX - 60) + 'px'; s.style.top = (e.clientY - 60) + 'px';
  s.firstElementChild.style.transform = 'translate(0,0)';
});
cv.addEventListener('pointermove', e => {
  if (e.pointerId !== inp.joy.id) return;
  let dx = e.clientX - inp.joy.bx, dy = e.clientY - inp.joy.by; const m = Math.hypot(dx, dy), R = 46;
  if (m > R) { dx = dx / m * R; dy = dy / m * R; }
  inp.joy.x = dx / R; inp.joy.y = dy / R;
  $('stick').firstElementChild.style.transform = `translate(${dx}px,${dy}px)`;
});
function joyEnd(e) { if (e.pointerId !== inp.joy.id) return; inp.joy.id = null; inp.joy.x = inp.joy.y = 0; $('stick').style.display = 'none'; }
cv.addEventListener('pointerup', joyEnd); cv.addEventListener('pointercancel', joyEnd);

/* ---------------- Darstellung / Kamera ---------------- */
let vw = 0, vh = 0, dpr = 1, baseScale = 20, zoomIdx = 0;
const ZOOMS = [1, 0.62, 0.38];
const cam = { x: 20, y: 20 };
let light = null, lctx = null;
function resize() {
  vw = innerWidth; vh = innerHeight; dpr = Math.min(2, window.devicePixelRatio || 1);
  cv.width = Math.round(vw * dpr); cv.height = Math.round(vh * dpr);
  baseScale = vw < vh ? Math.min(vw / 17, vh / 22) : Math.min(vw / 26, vh / 16);
  light = document.createElement('canvas'); light.width = cv.width; light.height = cv.height; lctx = light.getContext('2d');
}
addEventListener('resize', resize); addEventListener('orientationchange', () => setTimeout(resize, 150));
resize();
function cycleZoom() { zoomIdx = (zoomIdx + 1) % ZOOMS.length; }
let autoZ = 1;
const scale = () => baseScale * ZOOMS[zoomIdx] * autoZ;

/* ---------------- Hilfsfunktionen Zeichnen ---------------- */
function rr(x, y, w, h, r) {
  r = Math.min(r, w / 2, h / 2);
  ctx.beginPath(); ctx.moveTo(x + r, y); ctx.lineTo(x + w - r, y); ctx.arcTo(x + w, y, x + w, y + r, r); ctx.lineTo(x + w, y + h - r); ctx.arcTo(x + w, y + h, x + w - r, y + h, r);
  ctx.lineTo(x + r, y + h); ctx.arcTo(x, y + h, x, y + h - r, r); ctx.lineTo(x, y + r); ctx.arcTo(x, y, x + r, y, r); ctx.closePath();
}
function shade(hex, k) {
  const n = parseInt(hex.slice(1), 16); let r = n >> 16, g = (n >> 8) & 255, b = n & 255;
  r = clamp(Math.round(r * k), 0, 255); g = clamp(Math.round(g * k), 0, 255); b = clamp(Math.round(b * k), 0, 255);
  return '#' + ((1 << 24) + (r << 16) + (g << 8) + b).toString(16).slice(1);
}
const LOOK = {
  klein: { rw: [.10, .22], roof: [.22, .50], ws: [.50, .66] },
  limo: { rw: [.08, .20], roof: [.20, .52], ws: [.52, .68] },
  suv: { rw: [.06, .16], roof: [.16, .58], ws: [.58, .73] },
  van: { rw: [.04, .10], roof: [.10, .62], ws: [.62, .80] },
  pickup: { rw: [.40, .46], roof: [.46, .78], ws: [.78, .90], bed: [.02, .39] },
  kleinbus: { rw: [.03, .08], roof: [.08, .74], ws: [.74, .90] }
};
const BIG = { traktor: 1, lkw: 1, bus: 1, zug: 1 };

function drawCar(x, y, th, spec, color, o) {
  o = o || {};
  const c = CARS[spec.car], L = c.L, W = c.W, bx = -c.ro, lk = LOOK[spec.car], xf = f => bx + f * L;
  if (BIG[spec.car]) return drawBig(x, y, th, spec, color, o);
  ctx.save(); ctx.translate(x, y); ctx.rotate(th);
  ctx.fillStyle = 'rgba(0,0,0,.3)'; rr(bx + 0.1, -W / 2 + 0.16, L, W, 0.4); ctx.fill();
  // Räder
  ctx.fillStyle = '#14171c';
  for (const sy of [-1, 1]) {
    const wy = sy * (W / 2 - 0.1);
    ctx.fillRect(-0.32, wy - 0.14, 0.64, 0.28);
    ctx.save(); ctx.translate(c.wb, wy); ctx.rotate(o.steer || 0); ctx.fillRect(-0.32, -0.14, 0.64, 0.28); ctx.restore();
  }
  // Karosserie
  ctx.fillStyle = color; rr(bx, -W / 2, L, W, 0.42); ctx.fill();
  ctx.lineWidth = 0.06; ctx.strokeStyle = 'rgba(0,0,0,.38)'; ctx.stroke();
  const glass = '#1d2a3a', roof = shade(color, 1.12);
  if (lk.bed) { ctx.fillStyle = shade(color, 0.55); rr(xf(lk.bed[0]), -W / 2 + 0.14, (lk.bed[1] - lk.bed[0]) * L, W - 0.28, 0.12); ctx.fill(); }
  ctx.fillStyle = glass; rr(xf(lk.rw[0]), -W / 2 + 0.17, (lk.rw[1] - lk.rw[0]) * L, W - 0.34, 0.12); ctx.fill();
  ctx.beginPath(); ctx.moveTo(xf(lk.ws[0]), -W / 2 + 0.14); ctx.lineTo(xf(lk.ws[1]), -W / 2 + 0.3); ctx.lineTo(xf(lk.ws[1]), W / 2 - 0.3); ctx.lineTo(xf(lk.ws[0]), W / 2 - 0.14); ctx.closePath(); ctx.fill();
  ctx.fillStyle = roof; rr(xf(lk.roof[0]), -W / 2 + 0.16, (lk.roof[1] - lk.roof[0]) * L, W - 0.32, 0.18); ctx.fill();
  ctx.strokeStyle = 'rgba(0,0,0,.18)'; ctx.lineWidth = 0.04; ctx.stroke();
  // Spiegel
  ctx.fillStyle = shade(color, 0.8); ctx.fillRect(xf(lk.ws[0]) + 0.05, -W / 2 - 0.1, 0.2, 0.12); ctx.fillRect(xf(lk.ws[0]) + 0.05, W / 2 - 0.02, 0.2, 0.12);
  // Lichter
  const fx = bx + L - 0.14;
  ctx.fillStyle = o.lights ? '#fff7c2' : '#e9e4c0'; ctx.fillRect(fx, -W / 2 + 0.1, 0.12, 0.3); ctx.fillRect(fx, W / 2 - 0.4, 0.12, 0.3);
  ctx.fillStyle = o.brake ? '#ff3b3b' : '#8a1f1f'; ctx.fillRect(bx + 0.02, -W / 2 + 0.1, 0.1, 0.3); ctx.fillRect(bx + 0.02, W / 2 - 0.4, 0.1, 0.3);
  if (o.rev) { ctx.fillStyle = '#fff'; ctx.fillRect(bx + 0.02, -0.15, 0.1, 0.3); }
  if (o.brake) { ctx.fillStyle = 'rgba(255,60,60,.25)'; ctx.fillRect(bx - 0.5, -W / 2, 0.5, W); }
  ctx.restore();
}
function drawBig(x, y, th, spec, color, o) {
  const k = spec.car, c = CARS[k], L = c.L, W = c.W, bx = -c.ro, xf = f => bx + f * L;
  ctx.save(); ctx.translate(x, y); ctx.rotate(th);
  ctx.fillStyle = 'rgba(0,0,0,.3)'; rr(bx + 0.12, -W / 2 + 0.2, L, W, 0.3); ctx.fill();
  const wheel = (ax, wy, w2, st) => { ctx.save(); ctx.translate(ax, wy); if (st) ctx.rotate(o.steer || 0); ctx.fillStyle = '#14171c'; ctx.fillRect(-w2 / 2, -0.17, w2, 0.34); ctx.restore(); };
  const glass = '#1d2a3a';
  if (k === 'traktor') {
    for (const sy of [-1, 1]) { wheel(0, sy * (W / 2 - 0.2), 1.3); wheel(c.wb, sy * (W / 2 - 0.55), 0.8, 1); }
    ctx.fillStyle = color; rr(xf(0.28), -0.5, L * 0.72, 1.0, 0.25); ctx.fill();            // Motorhaube
    ctx.fillStyle = shade(color, 0.7); ctx.fillRect(xf(0.9), -0.3, 0.22, 0.6);
    ctx.fillStyle = color; rr(bx, -W / 2 + 0.35, L * 0.3, W - 0.7, 0.2); ctx.fill();
    ctx.fillStyle = glass; rr(xf(0.0) + 0.1, -0.75, L * 0.24, 1.5, 0.12); ctx.fill();    // Kabine
    ctx.fillStyle = shade(color, 1.15); rr(xf(0.0) + 0.2, -0.65, L * 0.2, 1.3, 0.1); ctx.fill();
    ctx.fillStyle = '#e8e5c0'; ctx.fillRect(bx + L - 0.12, -0.45, 0.1, 0.25); ctx.fillRect(bx + L - 0.12, 0.2, 0.1, 0.25);
  } else if (k === 'bus') {
    for (const sy of [-1, 1]) { wheel(0, sy * (W / 2 - 0.1), 1.0); wheel(-1.0, sy * (W / 2 - 0.1), 1.0); wheel(c.wb, sy * (W / 2 - 0.1), 1.0, 1); }
    ctx.fillStyle = color; rr(bx, -W / 2, L, W, 0.45); ctx.fill(); ctx.lineWidth = 0.06; ctx.strokeStyle = 'rgba(0,0,0,.4)'; ctx.stroke();
    ctx.fillStyle = shade(color, 1.18); rr(bx + 0.4, -W / 2 + 0.25, L - 1.5, W - 0.5, 0.25); ctx.fill();   // Dach
    ctx.fillStyle = '#c9d2db'; for (let i = 0; i < 3; i++) ctx.fillRect(bx + 1.2 + i * 3.2, -0.35, 1.2, 0.7);   // Luken
    ctx.fillStyle = glass; ctx.beginPath(); ctx.moveTo(bx + L - 1.0, -W / 2 + 0.15); ctx.lineTo(bx + L - 0.15, -W / 2 + 0.45); ctx.lineTo(bx + L - 0.15, W / 2 - 0.45); ctx.lineTo(bx + L - 1.0, W / 2 - 0.15); ctx.closePath(); ctx.fill();
    ctx.fillRect(bx + 0.1, -W / 2 + 0.14, 0.3, W - 0.28);
    ctx.fillStyle = '#fff'; ctx.fillRect(bx + 0.5, -W / 2 + 0.05, L - 1.6, 0.1); ctx.fillRect(bx + 0.5, W / 2 - 0.15, L - 1.6, 0.1);
  } else {                                                       // lkw, zug
    for (const sy of [-1, 1]) { wheel(0, sy * (W / 2 - 0.12), 1.0); if (k === 'zug') wheel(-1.2, sy * (W / 2 - 0.12), 1.0); wheel(c.wb, sy * (W / 2 - 0.12), 1.0, 1); }
    const cab = k === 'zug' ? 0.4 : 0.26;
    ctx.fillStyle = color; rr(xf(1 - cab), -W / 2, L * cab, W, 0.25); ctx.fill(); ctx.lineWidth = 0.06; ctx.strokeStyle = 'rgba(0,0,0,.4)'; ctx.stroke();
    ctx.fillStyle = glass; ctx.beginPath(); ctx.moveTo(xf(1 - cab * 0.32), -W / 2 + 0.18); ctx.lineTo(xf(1 - cab * 0.12), -W / 2 + 0.3); ctx.lineTo(xf(1 - cab * 0.12), W / 2 - 0.3); ctx.lineTo(xf(1 - cab * 0.32), W / 2 - 0.18); ctx.closePath(); ctx.fill();
    ctx.fillStyle = shade(color, 1.15); rr(xf(1 - cab) + 0.2, -W / 2 + 0.3, L * cab * 0.45, W - 0.6, 0.15); ctx.fill();
    if (k === 'lkw') { ctx.fillStyle = '#586271'; rr(bx, -W / 2 + 0.1, L * (1 - cab) - 0.1, W - 0.2, 0.12); ctx.fill(); ctx.fillStyle = '#3b424b'; rr(bx + 0.15, -W / 2 + 0.25, L * (1 - cab) - 0.4, W - 0.5, 0.1); ctx.fill(); ctx.fillStyle = '#d99b2b'; rr(bx + 0.4, -0.5, L * (1 - cab) - 1.0, 1.0, 0.1); ctx.fill(); }
    else { ctx.fillStyle = '#2a2f36'; ctx.fillRect(-0.6, -0.9, 1.3, 1.8); ctx.fillStyle = '#c8d0d8'; ctx.beginPath(); ctx.arc(-0.1, 0, 0.45, 0, 7); ctx.fill(); }
    ctx.fillStyle = '#e8e5c0'; ctx.fillRect(bx + L - 0.12, -W / 2 + 0.12, 0.1, 0.3); ctx.fillRect(bx + L - 0.12, W / 2 - 0.42, 0.1, 0.3);
  }
  const fx = bx + L - 0.12;
  if (o.lights) { ctx.fillStyle = '#fff7c2'; ctx.fillRect(fx, -W / 2 + 0.12, 0.12, 0.3); ctx.fillRect(fx, W / 2 - 0.42, 0.12, 0.3); }
  ctx.fillStyle = o.brake ? '#ff3b3b' : '#8a1f1f'; ctx.fillRect(bx + 0.02, -W / 2 + 0.1, 0.1, 0.3); ctx.fillRect(bx + 0.02, W / 2 - 0.4, 0.1, 0.3);
  if (o.rev) { ctx.fillStyle = '#fff'; ctx.fillRect(bx + 0.02, -0.15, 0.1, 0.3); }
  ctx.restore();
}
function drawTrailer(type, cx, cy, ang, o) {
  const t = TRAILERS[type], L = t.L, W = t.W;
  ctx.save(); ctx.translate(cx, cy); ctx.rotate(ang);
  ctx.fillStyle = 'rgba(0,0,0,.28)'; rr(-L / 2 + 0.1, -W / 2 + 0.16, L, W, 0.3); ctx.fill();
  // Deichsel
  ctx.strokeStyle = '#2a2f36'; ctx.lineWidth = 0.14; ctx.beginPath(); ctx.moveTo(L / 2, -0.3); ctx.lineTo(L / 2 + t.tongue, 0); ctx.lineTo(L / 2, 0.3); ctx.stroke();
  // Räder
  const axx = L / 2 - t.ax * L; ctx.fillStyle = '#14171c';
  for (const sy of [-1, 1]) { ctx.fillRect(axx - 0.36, sy * (W / 2 - 0.02) - 0.14, 0.72, 0.28); if (type === 'auflieger' || type === 'lkwanh') ctx.fillRect(axx - 1.4, sy * (W / 2 - 0.02) - 0.14, 0.72, 0.28); }
  if (type === 'wohn') {
    ctx.fillStyle = '#eef0f2'; rr(-L / 2, -W / 2, L, W, 0.35); ctx.fill(); ctx.strokeStyle = 'rgba(0,0,0,.3)'; ctx.lineWidth = 0.06; ctx.stroke();
    ctx.fillStyle = '#d7dde3'; rr(-L / 2 + 0.25, -W / 2 + 0.22, L - 0.5, W - 0.44, 0.25); ctx.fill();
    ctx.fillStyle = '#4a90d9'; ctx.fillRect(-L / 2 + 0.3, -0.12, L - 0.6, 0.24);
    ctx.fillStyle = '#b8c4cf'; rr(-L * 0.18, -0.55, 0.9, 1.1, 0.12); ctx.fill();
    ctx.fillStyle = '#5b6b78'; rr(L / 2 - 0.9, -W / 2 + 0.12, 0.6, 0.35, 0.1); ctx.fill(); rr(L / 2 - 0.9, W / 2 - 0.47, 0.6, 0.35, 0.1); ctx.fill();
  } else if (type === 'boot') {
    ctx.fillStyle = '#7a828c'; rr(-L / 2, -0.28, L, 0.56, 0.1); ctx.fill();
    ctx.fillStyle = '#f4f4f4'; ctx.beginPath(); ctx.moveTo(-L / 2 + 0.1, -W / 2 + 0.2); ctx.lineTo(L / 2 - 0.9, -W / 2 + 0.28); ctx.quadraticCurveTo(L / 2 + 0.1, 0, L / 2 - 0.9, W / 2 - 0.28); ctx.lineTo(-L / 2 + 0.1, W / 2 - 0.2); ctx.closePath(); ctx.fill();
    ctx.strokeStyle = '#c8362e'; ctx.lineWidth = 0.16; ctx.stroke();
    ctx.fillStyle = '#b9d7ee'; rr(-L * 0.12, -0.45, 1.1, 0.9, 0.2); ctx.fill();
  } else if (type === 'pferd') {
    ctx.fillStyle = '#f2f0ea'; rr(-L / 2, -W / 2, L, W, 0.3); ctx.fill(); ctx.strokeStyle = 'rgba(0,0,0,.3)'; ctx.lineWidth = 0.06; ctx.stroke();
    ctx.fillStyle = '#c7ccd2'; rr(-L / 2 + 0.2, -W / 2 + 0.2, L - 0.4, W - 0.4, 0.2); ctx.fill();
    ctx.fillStyle = '#8a6a4a'; ctx.fillRect(-0.1, -0.1, 0.1, 0.2); ctx.fillStyle = '#6b4a2f'; ctx.beginPath(); ctx.ellipse(-0.5, -0.45, 0.35, 0.22, 0, 0, 7); ctx.fill(); ctx.beginPath(); ctx.ellipse(0.9, 0.45, 0.35, 0.22, 0, 0, 7); ctx.fill();
  } else if (type === 'acker') {
    ctx.fillStyle = '#7a5a2e'; rr(-L / 2, -W / 2, L, W, 0.12); ctx.fill(); ctx.strokeStyle = 'rgba(0,0,0,.4)'; ctx.lineWidth = 0.08; ctx.stroke();
    ctx.fillStyle = '#c9a227'; rr(-L / 2 + 0.2, -W / 2 + 0.2, L - 0.4, W - 0.4, 0.2); ctx.fill();
    ctx.strokeStyle = 'rgba(120,90,10,.6)'; ctx.lineWidth = 0.05; for (let i = -2; i <= 2; i++) { ctx.beginPath(); ctx.moveTo(-L / 2 + 0.3, i * 0.38); ctx.lineTo(L / 2 - 0.3, i * 0.38); ctx.stroke(); }
  } else if (type === 'lkwanh' || type === 'auflieger') {
    ctx.fillStyle = type === 'auflieger' ? (o && o.color ? o.color : '#dfe3e8') : '#5d7aa0'; rr(-L / 2, -W / 2, L, W, 0.12); ctx.fill(); ctx.strokeStyle = 'rgba(0,0,0,.35)'; ctx.lineWidth = 0.07; ctx.stroke();
    ctx.fillStyle = 'rgba(255,255,255,.28)'; rr(-L / 2 + 0.25, -W / 2 + 0.25, L - 0.5, W - 0.5, 0.12); ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,.18)'; ctx.lineWidth = 0.05; for (let x = -L / 2 + 1.5; x < L / 2 - 1; x += 1.5) { ctx.beginPath(); ctx.moveTo(x, -W / 2 + 0.3); ctx.lineTo(x, W / 2 - 0.3); ctx.stroke(); }
  } else {
    ctx.fillStyle = '#3b424b'; rr(-L / 2, -W / 2, L, W, 0.12); ctx.fill();
    ctx.fillStyle = '#242a31'; rr(-L / 2 + 0.12, -W / 2 + 0.12, L - 0.24, W - 0.24, 0.08); ctx.fill();
    ctx.fillStyle = '#d99b2b'; rr(-L / 2 + 0.25, -0.35, L - 0.7, 0.7, 0.1); ctx.fill();
  }
  if (o && o.brake) { ctx.fillStyle = '#ff3b3b'; ctx.fillRect(-L / 2 - 0.02, -W / 2 + 0.1, 0.1, 0.25); ctx.fillRect(-L / 2 - 0.02, W / 2 - 0.35, 0.1, 0.25); }
  ctx.restore();
}
function drawPerson(x, y, face, anim, vest, skin) {
  ctx.save(); ctx.translate(x, y); ctx.rotate(face); ctx.scale(1.3, 1.3);
  const sw = Math.sin(anim) * 0.14;
  ctx.fillStyle = 'rgba(0,0,0,.28)'; ctx.beginPath(); ctx.ellipse(0.05, 0.08, 0.34, 0.4, 0, 0, 7); ctx.fill();
  ctx.fillStyle = '#2b2f3a'; ctx.fillRect(-0.15 + sw, -0.27, 0.26, 0.16); ctx.fillRect(-0.15 - sw, 0.11, 0.26, 0.16);   // Füße
  ctx.fillStyle = vest; ctx.beginPath(); ctx.ellipse(0, 0, 0.2, 0.36, 0, 0, 7); ctx.fill();               // Schultern
  ctx.fillStyle = shade(vest, 0.7); ctx.fillRect(-0.04, -0.34, 0.08, 0.68);
  ctx.fillStyle = skin || '#e8b98a'; ctx.beginPath(); ctx.arc(0.03, 0, 0.17, 0, 7); ctx.fill();         // Kopf
  ctx.fillStyle = '#222a35'; ctx.beginPath(); ctx.arc(-0.01, 0, 0.17, 1.2, 5.1); ctx.fill();            // Haare / Mütze
  ctx.restore();
}

/* ---------------- Spielzustand ---------------- */
function nowTime() { return performance.now() / 1000; }
function fmtT(t) { t = Math.max(0, Math.floor(t)); return Math.floor(t / 60) + ':' + String(t % 60).padStart(2, '0'); }
let toastTimer = 0;
function toast(msg, cls, ms) {
  const t = $('toast'); t.textContent = msg; t.className = 'show ' + (cls || '');
  clearTimeout(toastTimer); toastTimer = setTimeout(() => { t.className = ''; }, ms || 1800);
}

function startShift(i) {
  const w = C.buildShift(i);
  G = { w, idx: i, ji: -1, results: [], cash: 0, paused: false, phase: 'foot', time: 0, hitCool: 0, shake: 0, flash: 0, minimap: makeMini(w), tubeT: 0, p: { x: 10.4, y: 15.9, face: 0, anim: 0 }, snapT: 0 };
  cam.x = G.p.x; cam.y = G.p.y; closeScreen(); startJob(0);
}
function startJob(n) {
  const job = G.w.jobs[n]; G.ji = n; G.job = job; G.spec = job.spec;
  G.cs = C.newState(C.DROP.x, C.DROP.y, C.DROP.th); G.cs.gear = 1;
  G.arr = { t: 0, dur: 1.9 }; G.carStat = null; G.boarded = false; G.parked = false; G.hits = 0; G.carT = 0; G.lastChk = null; G.chk = null;
  G.cust = { x: C.CUSTOMER.x, y: C.CUSTOMER.y, mode: 'wait', t: 0 };
  G.p.x = 10.4; G.p.y = 15.9; G.phase = 'foot'; inp.steer = 0; inp.gas = inp.brake = false;
  setBody(); toast('Auftrag ' + (n + 1) + '/' + G.w.jobs.length + ': ' + job.name + ' fährt vor', '', 2200);
  G.sndArrive = true;
}
function setBody() {
  document.body.classList.remove('nocontrol', 'foot', 'car');
  if (!G || screenOn) { document.body.classList.add('nocontrol'); return; }
  document.body.classList.add(G.phase === 'car' ? 'car' : 'foot');
}
function addCarStatics() {
  const sp = G.spec, w = G.w, cb = C.carBody(G.cs, sp), a = C.addStatic(w, { kind: 'pcar', cx: cb.cx, cy: cb.cy, hl: cb.hl, hw: cb.hw, ang: G.cs.th, spec: sp, color: G.job.color, ptype: 'car', mine: true });
  let b = null;
  if (sp.tr) { const tb = C.trBody(G.cs, sp); b = C.addStatic(w, { kind: 'ptr', cx: tb.cx, cy: tb.cy, hl: tb.hl, hw: tb.hw, ang: G.cs.psi, spec: sp, color: '#e9ecef', ptype: 'tr', tr: sp.tr, mine: true }); }
  G.carStat = [a, b];
}
function removeCarStatics() { if (!G.carStat) return; G.carStat.forEach(o => o && C.removeStatic(G.w, o)); G.carStat = null; }

function carCenter() { const c = CARS[G.spec.car]; return [G.cs.x + Math.cos(G.cs.th) * (c.L / 2 - c.ro), G.cs.y + Math.sin(G.cs.th) * (c.L / 2 - c.ro)]; }
function distToCar(px, py) {
  const cb = C.carBody(G.cs, G.spec); let d = distPtObb(px, py, cb);
  if (G.spec.tr) d = Math.min(d, distPtObb(px, py, C.trBody(G.cs, G.spec)));
  return d;
}
function distPtObb(px, py, o) {
  const dx = px - o.cx, dy = py - o.cy, lx = dx * o.c + dy * o.s, ly = -dx * o.s + dy * o.c;
  return Math.hypot(Math.max(0, Math.abs(lx) - o.hl), Math.max(0, Math.abs(ly) - o.hw));
}
function stationNear(px, py) {
  let best = null, bd = 1.5;
  for (const s of G.w.stations) { if (s.terminal) continue; const d = distPtObb(px, py, C.mkObb(s.cx, s.cy, s.hl, s.hw, 0)); if (d < bd) { bd = d; best = s; } }
  return best;
}
function nearestStation(px, py) {
  let best = null, bd = 1e9;
  for (const s of G.w.stations) { if (s.terminal) continue; const d = Math.hypot(s.door[0] - px, s.door[1] - py); if (d < bd) { bd = d; best = s; } }
  return best;
}

function boardCar(fromParked) {
  removeCarStatics(); G.phase = 'car'; G.boarded = true; G.parked = false;
  if (!fromParked) { G.cust.mode = 'leave'; }
  setBody(); sfx.click(); toast(fromParked ? 'Wieder eingestiegen' : 'Los geht’s – Feld ' + G.job.slot.id, 'good');
}
function findExit() {
  const c = carCenter(), half = CARS[G.spec.car].L / 2 + (G.spec.tr ? 1 : 0);
  const door = nearestStation(c[0], c[1]).door; let best = null, bd = 1e9;
  for (let r = half * 0 + 1.3; r < 12; r += 0.5) {
    for (let k = 0; k < 28; k++) {
      const a = k / 28 * Math.PI * 2, x = c[0] + Math.cos(a) * (r + half * 0.6), y = c[1] + Math.sin(a) * (r + half * 0.6);
      if (!C.circleFree(G.w, x, y, 0.4)) continue;
      const d = Math.hypot(x - door[0], y - door[1]);
      if (d < bd) { bd = d; best = [x, y]; }
    }
    if (best) break;
  }
  return best || [c[0], c[1]];
}
function exitCar() {
  const chk = C.checkPark(G.cs, G.spec, G.job.slot);
  if (!chk.ok) { toast(chk.why, 'warn', 1800); sfx.warn(); return; }
  G.lastChk = chk; G.parked = true; G.cs.v = 0; addCarStatics();
  const e = findExit(); G.p.x = e[0]; G.p.y = e[1]; G.phase = 'foot'; setBody(); sfx.good();
  toast('Geparkt! Jetzt zur Rohrpost-Station', 'good', 2200);
}
function takeTube(st) {
  G.phase = 'tube'; G.tubeT = 0; G.tubeSt = st; setBody(); $('fade').textContent = 'Rohrpost → Terminal'; $('fade').classList.add('on'); sfx.tube();
}
function scoreJob() {
  const job = G.job, chk = G.lastChk, prec = chk.prec, par = job.par, tt = G.carT;
  const tf = clamp(1 - (tt - par) / par, 0, 1), h = G.hits;
  const hitB = h === 0 ? 10 : h === 1 ? 5 : 0;
  const pay = Math.max(10, 20 + Math.round(15 * prec) + hitB + Math.round(10 * tf) - 3 * h);
  const q = 0.45 * prec + 0.35 * (h === 0 ? 1 : h === 1 ? 0.5 : h === 2 ? 0.2 : 0) + 0.2 * tf;
  const stars = q >= 0.78 ? 3 : q >= 0.5 ? 2 : 1;
  const r = { spec: job.spec, slot: job.slot.id, name: job.name, prec, hits: h, time: tt, par, pay, stars };
  G.results.push(r); G.cash += pay; return r;
}
function finishTube() {
  const r = scoreJob();
  G.p.x = 10.4; G.p.y = 15.9; G.p.face = 0;
  $('fade').classList.remove('on');
  toast('★'.repeat(r.stars) + '☆'.repeat(3 - r.stars) + '  +' + r.pay + ' €', 'good', 2600); sfx.fanfare();
  if (G.ji + 1 < G.w.jobs.length) startJob(G.ji + 1); else endShift();
}
function endShift() {
  const st = Math.round(G.results.reduce((a, r) => a + r.stars, 0) / G.results.length);
  if (!G.cheat) { const oldS = save.stars[G.idx] || 0; if (st > oldS) save.stars[G.idx] = st; save.cash += G.cash; persist(); } G.phase = 'done'; G.finalStars = st; setBody();
  showSummary();
}

function toggleGear() {
  if (!G || G.phase !== 'car' || G.paused || screenOn) return;
  if (Math.abs(G.cs.v) > 0.5) { toast('Erst anhalten', 'warn', 900); sfx.warn(); return; }
  G.cs.gear *= -1; G.cs.v = 0; sfx.click();
}
function doAction() {
  if (!G || screenOn || G.paused) return;
  if (G.phase === 'car') { exitCar(); return; }
  if (G.phase !== 'foot') return;
  const p = G.p;
  if (!G.boarded) { if (!G.arr && distToCar(p.x, p.y) < 1.5) boardCar(false); return; }
  const st = stationNear(p.x, p.y), nearCar = G.parked && distToCar(p.x, p.y) < 1.4;
  if (st && G.parked) takeTube(st); else if (nearCar) { boardCar(true); }
}
function pauseGame() {
  if (!G || screenOn || G.phase === 'tube' || G.phase === 'done') return;
  G.paused = true; showScreen(`<h2>Pause</h2><p>Schicht ${G.idx + 1}: ${SHIFTS[G.idx].name}</p>
  <div class="row"><button class="btn main" data-a="resume">Weiter</button><button class="btn" data-a="restart">Schicht neu starten</button><button class="btn" data-a="help">Steuerung</button><button class="btn" data-a="menu">Hauptmenü</button></div>`);
}

/* ---------------- Update ---------------- */
function nearestSens(range) { return C.nearestDist(G.w, G.cs, G.spec, range); }
let sensT = 0;
function update(dt) {
  if (!G) return;
  const keys = inp.keys;
  G.time += dt; G.hitCool = Math.max(0, G.hitCool - dt); G.shake = Math.max(0, G.shake - dt * 2.5); G.flash = Math.max(0, G.flash - dt * 2.5);
  // Kunde fährt vor
  if (G.arr) { G.arr.t += dt; if (G.arr.t >= G.arr.dur) { G.arr = null; addCarStatics(); G.carStat[0].cust = true; sfx.click(); toast('Kunde wartet – Einsteigen!', '', 1500); } }
  if (G.cust) {
    if (G.cust.mode === 'leave') { G.cust.t += dt; G.cust.y -= dt * 1.7; if (G.cust.y < 14.2) G.cust = null; }
  }
  if (G.phase === 'tube') {
    G.tubeT += dt;
    if (G.tubeT > 1.5) finishTube();
    return;
  }
  G.wt = (G.wt || 0) + dt;
  if (G.phase === 'car') updateCar(dt); else if (G.phase === 'foot') updateFoot(dt);
  engineUpdate(G.cs.v, G.phase === 'car');
}
function updateFoot(dt) {
  const k = inp.keys; let mx = inp.joy.x, my = inp.joy.y;
  if (k.KeyA || k.ArrowLeft) mx -= 1; if (k.KeyD || k.ArrowRight) mx += 1; if (k.KeyW || k.ArrowUp) my -= 1; if (k.KeyS || k.ArrowDown) my += 1;
  const m = Math.hypot(mx, my); if (m > 1) { mx /= m; my /= m; }
  const p = G.p, sp = 6.4;
  if (m > 0.08) {
    p.face = Math.atan2(my, mx); p.anim += dt * 11;
    let nx = p.x + mx * sp * dt, ny = p.y + my * sp * dt;
    const r = C.resolveCircle(G.w, nx, ny, 0.34); p.x = clamp(r[0], 0.5, C.WORLD_W - 0.5); p.y = clamp(r[1], 14.5, C.WORLD_H - 0.5);
  } else p.anim = 0;
  G.chk = null;
}
function updateCar(dt) {
  const k = inp.keys, cs = G.cs; G.carT += dt;
  // Tastatur: Lenken
  const kl = k.KeyA || k.ArrowLeft, kr = k.KeyD || k.ArrowRight;
  if (kl || kr) { inp.steer = clamp(inp.steer + ((kr ? 1 : 0) - (kl ? 1 : 0)) * 2.4 * dt, -1, 1); }
  else if (!inp.wheelTouch && Math.abs(cs.v) > 0.25) { const r = (0.9 + Math.abs(cs.v) * 0.25) * dt; inp.steer = Math.abs(inp.steer) < r ? 0 : inp.steer - Math.sign(inp.steer) * r; }
  // Tastatur: Gas/Bremse mit automatischem Richtungswechsel im Stand
  const fw = k.KeyW || k.ArrowUp, bk = k.KeyS || k.ArrowDown;
  let gas = inp.gas, brake = inp.brake || !!k.Space;
  if (fw || bk) {
    const want = fw ? 1 : -1;
    if (cs.gear === want) gas = true;
    else if (Math.abs(cs.v) < 0.15) { (want > 0 ? (inp.fwdHold += dt) : (inp.backHold += dt)); if ((want > 0 ? inp.fwdHold : inp.backHold) > 0.25) { cs.gear = want; cs.v = 0; inp.fwdHold = inp.backHold = 0; } brake = true; }
    else brake = true;
  } else inp.fwdHold = inp.backHold = 0;
  const pk = k.KeyW || k.ArrowUp || k.KeyS || k.ArrowDown;
  if (gas || pk) inp.power = Math.min(1, (inp.power || 0.4) + dt * 0.9); else inp.power = 0.4;
  let left = dt;
  while (left > 0) {
    const d = Math.min(left, 1 / 60); left -= d;
    const res = C.stepVehicle(G.w, cs, G.spec, { steer: inp.steer, gas, brake, power: inp.power }, d);
    if (res === 'hit') crash();
    else if (res === 'jack' && G.hitCool <= 0) { G.hitCool = 1; toast('Knickwinkel! Gespann erst gerade ziehen', 'warn', 1500); sfx.warn(); }
  }
  if (C.walkerHit(G.w, G.wt, cs, G.spec)) { if (Math.abs(cs.v) > 0.3) cs.v = 0; crash(); }
  G.chk = C.checkPark(cs, G.spec, G.job.slot);
  // Parksensor
  sensT -= dt; const sd = nearestSens(1.6);
  G.sensD = sd;
  if (sd < 1.5 && Math.abs(cs.v) > 0.05 && sensT <= 0) { sensT = 0.1 + sd * 0.3; beep(sd < 0.4 ? 1500 : 1000, 0.05, 0.035, 'square'); }
}
function crash() {
  if (admin.on && admin.god) return;
  if (G.hitCool > 0) return; G.hitCool = 0.7; G.hits++; G.shake = 1; G.flash = 1; sfx.thud();
  if (navigator.vibrate) { try { navigator.vibrate(60); } catch (e) {} }
  toast('Kontakt! Vorsichtiger', 'warn', 1300);
}

/* ---------------- Zeichnen: Welt ---------------- */
function camUpdate(dt) {
  if (!G) { return; }
  let tx, ty;
  if (G.phase === 'car') { const c = carCenter(); tx = c[0] + Math.cos(G.cs.th) * G.cs.v * 0.45; ty = c[1] + Math.sin(G.cs.th) * G.cs.v * 0.45; }
  else { tx = G.p.x; ty = G.p.y; }
  const az = G.phase === 'car' ? clamp(9 / C.comboLength(G.spec), 0.42, 1) : 1; autoZ += (az - autoZ) * (1 - Math.exp(-3 * dt));
  const k = 1 - Math.exp(-5 * dt);
  cam.x += (tx - cam.x) * k; cam.y += (ty - cam.y) * k;
}
function drawWorld(t) {
  const w = G.w, s = scale(), focusY = vh * (G.phase === 'car' && vh > vw ? 0.40 : 0.44);
  const sh = G.shake > 0 ? [(Math.random() - 0.5) * 0.25 * G.shake, (Math.random() - 0.5) * 0.25 * G.shake] : [0, 0];
  ctx.setTransform(dpr * s, 0, 0, dpr * s, dpr * (vw / 2 - (cam.x + sh[0]) * s), dpr * (focusY - (cam.y + sh[1]) * s));
  const x0 = cam.x - vw / 2 / s - 2, x1 = cam.x + vw / 2 / s + 2, y0 = cam.y - focusY / s - 2, y1 = cam.y + (vh - focusY) / s + 2;
  ctx.fillStyle = '#26352b'; ctx.fillRect(x0, y0, x1 - x0, y1 - y0);
  // Asphalt
  ctx.fillStyle = '#3c424b'; ctx.fillRect(0, 14, 130, mapH(w) - 14);
  ctx.fillStyle = '#353b44';
  for (const r of [[10.5, 30, 90, 5.8], [10.5, 43, 90, 11.6], [10.5, 61.4, 90, 5.8]]) { /* leichte Fugen */ }
  // Gehweg + Bordstein
  ctx.fillStyle = '#a7adb5'; ctx.fillRect(0, 14, 130, 3.4);
  ctx.strokeStyle = 'rgba(0,0,0,.12)'; ctx.lineWidth = 0.05; ctx.beginPath();
  for (let x = Math.max(0, Math.floor(x0 / 2) * 2); x < Math.min(130, x1); x += 2) { ctx.moveTo(x, 14); ctx.lineTo(x, 17.4); } ctx.stroke();
  ctx.fillStyle = '#d9dde2'; ctx.fillRect(0, 17.4, 130, 0.6);
  // Terminal
  ctx.fillStyle = '#2a3340'; ctx.fillRect(0, 0, 130, 14);
  ctx.fillStyle = '#34414f'; for (let x = 0; x < 130; x += 10) ctx.fillRect(x + 0.3, 0.6, 9.4, 10);
  ctx.fillStyle = '#7fa6c4'; ctx.fillRect(0, 11.4, 130, 2.6);
  ctx.fillStyle = '#cfe6f5'; for (let x = 0; x < 130; x += 3.25) ctx.fillRect(x, 11.4, 0.08, 2.6);
  ctx.fillStyle = '#e8eef5'; ctx.font = 'bold 3.2px system-ui,sans-serif'; ctx.textAlign = 'center'; ctx.fillText('FLUGHAFEN · TERMINAL 1', 65, 8.4);
  ctx.fillStyle = '#ffb703'; ctx.font = 'bold 1.1px system-ui,sans-serif'; ctx.fillText('ABFLUG ✈ DEPARTURES', 65, 10.4);
  // Kundenhalt-Markierung
  ctx.fillStyle = 'rgba(255,183,3,.18)'; ctx.fillRect(C.DROP.x - 4.2, 18.6, 8.4, 6.2);
  ctx.strokeStyle = '#ffb703'; ctx.lineWidth = 0.14; ctx.setLineDash([0.6, 0.5]); ctx.strokeRect(C.DROP.x - 4.2, 18.6, 8.4, 6.2); ctx.setLineDash([]);
  ctx.fillStyle = '#ffd36b'; ctx.font = 'bold 0.8px system-ui,sans-serif'; ctx.fillText('ÜBERGABE', C.DROP.x, 25.3);
  // Parkfelder
  drawSlots(x0, x1, y0, y1, t);
  // Bodenrampen
  for (const b of w.bumps) {
    if (b.cx < x0 - 2 || b.cx > x1 + 2) continue;
    ctx.fillStyle = '#e2b007'; ctx.fillRect(b.cx - b.hl, b.cy - b.hw, b.hl * 2, b.hw * 2);
    ctx.fillStyle = '#17191d'; for (let y = b.cy - b.hw; y < b.cy + b.hw; y += 0.9) ctx.fillRect(b.cx - b.hl, y, b.hl * 2, 0.45);
  }
  // Zielfeld
  drawTarget(t);
  // Hindernisse und geparkte Autos
  const near = [];
  for (const o of w.statics) { if (o.dead) continue; if (o.cx < x0 - 12 || o.cx > x1 + 12 || o.cy < y0 - 12 || o.cy > y1 + 12) if (o.r < 14) continue; near.push(o); }
  for (const o of near) {
    switch (o.kind) {
      case 'hedge': ctx.fillStyle = '#2f6b3a'; rr(o.cx - o.hl, o.cy - o.hw, o.hl * 2, o.hw * 2, 0.5); ctx.fill(); ctx.fillStyle = '#3d8a4a'; for (let x = o.cx - o.hl + 1; x < o.cx + o.hl; x += 2.2) { if (x < x0 || x > x1) continue; ctx.beginPath(); ctx.arc(x, o.cy, o.hw * 0.7, 0, 7); ctx.fill(); } break;
      case 'kerb': break;
      case 'pcar': { const c = CARS[o.spec.car], off = c.L / 2 - c.ro; drawCar(o.cx - Math.cos(o.ang) * off, o.cy - Math.sin(o.ang) * off, o.ang, o.spec, o.color, {}); break; }
      case 'ptr': drawTrailer(o.tr, o.cx, o.cy, o.ang, { color: o.color }); break;
      case 'cone': ctx.fillStyle = 'rgba(0,0,0,.3)'; ctx.beginPath(); ctx.arc(o.cx + 0.07, o.cy + 0.1, 0.27, 0, 7); ctx.fill(); ctx.fillStyle = '#1d2026'; ctx.fillRect(o.cx - 0.24, o.cy - 0.24, 0.48, 0.48); ctx.fillStyle = '#ff6a1a'; ctx.beginPath(); ctx.arc(o.cx, o.cy, 0.2, 0, 7); ctx.fill(); ctx.fillStyle = '#fff'; ctx.beginPath(); ctx.arc(o.cx, o.cy, 0.11, 0, 7); ctx.fill(); ctx.fillStyle = '#ff6a1a'; ctx.beginPath(); ctx.arc(o.cx, o.cy, 0.05, 0, 7); ctx.fill(); break;
      case 'bollard': ctx.fillStyle = 'rgba(0,0,0,.3)'; ctx.beginPath(); ctx.arc(o.cx + 0.07, o.cy + 0.1, 0.25, 0, 7); ctx.fill(); ctx.fillStyle = '#8b939e'; ctx.beginPath(); ctx.arc(o.cx, o.cy, 0.23, 0, 7); ctx.fill(); ctx.strokeStyle = '#ffd23f'; ctx.lineWidth = 0.1; ctx.stroke(); break;
      case 'trolley': ctx.save(); ctx.translate(o.cx, o.cy); ctx.rotate(o.ang); ctx.fillStyle = 'rgba(0,0,0,.28)'; ctx.fillRect(-0.45, -0.22, 1, 0.64); ctx.fillStyle = '#9aa4b0'; rr(-0.5, -0.3, 1, 0.6, 0.06); ctx.fill(); ctx.strokeStyle = '#59636f'; ctx.lineWidth = 0.05; ctx.stroke(); ctx.fillStyle = '#4a90d9'; ctx.fillRect(-0.22, -0.16, 0.5, 0.32); ctx.fillStyle = '#323943'; ctx.fillRect(0.4, -0.32, 0.1, 0.64); ctx.restore(); break;
      default: break;
    }
  }
  // Rohrpost-Stationen
  for (const st of w.stations) drawStation(st, t);
  for (const wk of w.walkers || []) { const q = C.walkerPos(wk, G.wt || 0); if (q.x < x0 - 2 || q.x > x1 + 2 || q.y < y0 - 2 || q.y > y1 + 2) continue; drawPerson(q.x, q.y, q.dir > 0 ? Math.PI / 2 : -Math.PI / 2, q.mv ? (G.wt || 0) * 9 : 0, wk.color, '#d9a679'); }
  // Kunde
  if (G.cust) { const c = G.cust; drawPerson(c.x, c.y, c.mode === 'leave' ? -Math.PI / 2 : Math.PI / 2, c.mode === 'leave' ? t * 11 : 0, '#3a7ca5', '#d9a679'); if (c.mode === 'wait') { ctx.fillStyle = '#5b3a1e'; rr(c.x + 0.45, c.y - 0.2, 0.5, 0.7, 0.08); ctx.fill(); } }
  // Ankommendes Kundenauto
  if (G.arr) {
    const e = 1 - Math.pow(1 - G.arr.t / G.arr.dur, 2), x = 1 + (C.DROP.x - 1) * e;
    drawCar(x, C.DROP.y, 0, G.spec, G.job.color, { brake: G.arr.t / G.arr.dur > 0.6, lights: true });
    if (G.spec.tr) { const tb = C.trBody({ x, y: C.DROP.y, th: 0, psi: 0 }, G.spec); drawTrailer(G.spec.tr, tb.cx, tb.cy, 0, { color: G.job.color }); }
  }
  // Fahrzeug des Spielers
  if (G.phase === 'car') {
    const cs = G.cs, brk = (inp.brake || inp.keys.Space) && Math.abs(cs.v) > 0.1 || (G.parkedBrake);
    if (G.spec.tr) { const tb = C.trBody(cs, G.spec); drawTrailer(G.spec.tr, tb.cx, tb.cy, cs.psi, { brake: brk, color: G.job.color }); }
    drawCar(cs.x, cs.y, cs.th, G.spec, G.job.color, { steer: cs.steer, brake: brk || Math.abs(cs.v) < 0.05, rev: cs.gear < 0, lights: true });
  } else if (G.phase === 'foot' || G.phase === 'tube') {
    drawPerson(G.p.x, G.p.y, G.p.face, G.p.anim, '#ff8a00', '#e8b98a');
  }
  drawHint(t);
  if (G.w.night) drawNight(s, focusY);
}
function drawSlots(x0, x1, y0, y1, t) {
  ctx.strokeStyle = 'rgba(255,255,255,.78)'; ctx.lineWidth = 0.12; ctx.lineCap = 'butt'; ctx.beginPath();
  const labels = [];
  for (const s of G.w.slots) {
    if (s.cx < x0 - 8 || s.cx > x1 + 8 || s.cy < y0 - 8 || s.cy > y1 + 8) continue;
    if (s.grp === 'P') {
      ctx.moveTo(s.cx - s.hl - 0.05, s.cy - 1.3); ctx.lineTo(s.cx - s.hl - 0.05, s.cy + 1.3); ctx.moveTo(s.cx + s.hl + 0.05, s.cy - 1.3); ctx.lineTo(s.cx + s.hl + 0.05, s.cy + 1.3);
      ctx.moveTo(s.cx - s.hl, s.cy - 1.3); ctx.lineTo(s.cx + s.hl, s.cy - 1.3);
    } else if (s.grp === 'G') {
      ctx.moveTo(s.cx - s.hl, s.cy - s.hw - 0.06); ctx.lineTo(s.cx + s.hl, s.cy - s.hw - 0.06); ctx.moveTo(s.cx - s.hl, s.cy + s.hw + 0.06); ctx.lineTo(s.cx + s.hl, s.cy + s.hw + 0.06);
      ctx.moveTo(s.cx + s.hl, s.cy - s.hw - 0.06); ctx.lineTo(s.cx + s.hl, s.cy + s.hw + 0.06);
    } else {
      const back = s.cy - s.dir * s.hl, front = s.cy + s.dir * s.hl, xl = s.cx - s.W / 2, xr = s.cx + s.W / 2;
      ctx.moveTo(xl, back); ctx.lineTo(xl, front); ctx.moveTo(xr, back); ctx.lineTo(xr, front); ctx.moveTo(xl, back); ctx.lineTo(xr, back);
    }
    labels.push(s);
  }
  ctx.stroke();
  if (scale() > 10) {
    ctx.fillStyle = 'rgba(255,255,255,.55)'; ctx.font = 'bold 0.8px system-ui,sans-serif'; ctx.textAlign = 'center';
    for (const s of labels) { if (s.grp === 'P') ctx.fillText(s.id, s.cx, s.cy + 0.3); else if (s.grp === 'G') ctx.fillText(s.id, s.cx + s.hl - 1.3, s.cy + 0.3); else ctx.fillText(s.id, s.cx, s.cy + s.dir * (s.hl - 0.9) + 0.28); }
  }
}
function drawTarget(t) {
  if (!G.job) return;
  const s = G.job.slot, pulse = 0.5 + 0.5 * Math.sin(t * 4);
  const chk = G.phase === 'car' ? G.chk : null;
  let col = '53,208,127';
  if (chk) { if (chk.ok) col = '53,208,127'; else if (chk.inside) col = '255,183,3'; }
  ctx.save(); ctx.translate(s.cx, s.cy); ctx.rotate(s.ang);
  ctx.fillStyle = `rgba(${col},${0.16 + 0.1 * pulse})`; ctx.fillRect(-s.hl, -s.hw, s.hl * 2, s.hw * 2);
  ctx.strokeStyle = `rgba(${col},${0.7 + 0.3 * pulse})`; ctx.lineWidth = 0.18; ctx.strokeRect(-s.hl, -s.hw, s.hl * 2, s.hw * 2);
  // Mittellinie
  ctx.setLineDash([0.5, 0.5]); ctx.lineWidth = 0.07; ctx.beginPath(); ctx.moveTo(-s.hl + 0.3, 0); ctx.lineTo(s.hl - 0.3, 0); ctx.stroke(); ctx.setLineDash([]);
  ctx.restore();
  ctx.fillStyle = `rgba(${col},.95)`; ctx.font = 'bold 1.3px system-ui,sans-serif'; ctx.textAlign = 'center'; ctx.fillText(s.id, s.cx, s.cy + 0.45);
}
function drawStation(st, t) {
  ctx.save(); ctx.translate(st.cx, st.cy);
  const pulse = 0.5 + 0.5 * Math.sin(t * 3);
  ctx.fillStyle = 'rgba(0,0,0,.3)'; rr(-st.hl + 0.15, -st.hw + 0.2, st.hl * 2, st.hw * 2, 0.5); ctx.fill();
  ctx.fillStyle = '#e7edf3'; rr(-st.hl, -st.hw, st.hl * 2, st.hw * 2, 0.5); ctx.fill();
  ctx.fillStyle = '#2f8f95'; rr(-st.hl + 0.25, -st.hw + 0.25, st.hl * 2 - 0.5, st.hw * 2 - 0.5, 0.4); ctx.fill();
  ctx.fillStyle = `rgba(120,255,240,${0.25 + 0.2 * pulse})`; rr(-st.hl + 0.5, -st.hw + 0.5, st.hl * 2 - 1, st.hw * 2 - 1, 0.3); ctx.fill();
  ctx.fillStyle = '#fff'; ctx.font = 'bold ' + Math.min(0.62, st.hl * 0.24) + 'px system-ui,sans-serif'; ctx.textAlign = 'center'; ctx.fillText('ROHRPOST', 0, -0.05);
  ctx.fillStyle = '#d6fffa'; ctx.font = 'bold 0.5px system-ui,sans-serif'; ctx.fillText(st.name, 0, 0.55);
  ctx.restore();
  // Tür-Markierung
  const active = st.terminal ? false : G.parked;
  if (!st.terminal) {
    ctx.beginPath(); ctx.arc(st.door[0], st.door[1], 0.55, 0, 7); ctx.fillStyle = active ? `rgba(56,214,200,${0.3 + 0.3 * pulse})` : 'rgba(255,255,255,.12)'; ctx.fill();
    ctx.strokeStyle = active ? '#38d6c8' : 'rgba(255,255,255,.3)'; ctx.lineWidth = 0.08; ctx.stroke();
  }
}
function drawHint(t) {
  let tx, ty, show = true, px, py, r;
  if (G.phase === 'car') { const c = carCenter(); px = c[0]; py = c[1]; tx = G.job.slot.cx; ty = G.job.slot.cy; r = CARS[G.spec.car].L / 2 + 1.7; if (Math.hypot(tx - px, ty - py) < 7) show = false; }
  else if (G.phase === 'foot') {
    px = G.p.x; py = G.p.y; r = 1.9;
    if (!G.boarded) { const c = carCenter(); tx = c[0]; ty = c[1]; if (distToCar(px, py) < 2) show = false; }
    else { const st = nearestStation(px, py); tx = st.door[0]; ty = st.door[1]; if (!G.parked) show = false; if (Math.hypot(tx - px, ty - py) < 2.5) show = false; }
  } else show = false;
  if (!show) return;
  const a = Math.atan2(ty - py, tx - px), pulse = 0.5 + 0.5 * Math.sin(t * 5), d = Math.hypot(tx - px, ty - py);
  ctx.save(); ctx.translate(px + Math.cos(a) * (r + 0.2 * pulse), py + Math.sin(a) * (r + 0.2 * pulse)); ctx.rotate(a);
  ctx.fillStyle = G.phase === 'foot' && G.boarded ? '#38d6c8' : '#ffb703'; ctx.strokeStyle = 'rgba(0,0,0,.5)'; ctx.lineWidth = 0.08;
  ctx.beginPath(); ctx.moveTo(0.8, 0); ctx.lineTo(-0.3, 0.6); ctx.lineTo(-0.05, 0); ctx.lineTo(-0.3, -0.6); ctx.closePath(); ctx.fill(); ctx.stroke();
  ctx.restore();
  ctx.fillStyle = '#fff'; ctx.font = 'bold 0.8px system-ui,sans-serif'; ctx.textAlign = 'center'; ctx.strokeStyle = 'rgba(0,0,0,.6)'; ctx.lineWidth = 0.12;
  const lx = px + Math.cos(a) * (r + 1.6), ly = py + Math.sin(a) * (r + 1.6) + 0.3; ctx.strokeText(Math.round(d) + ' m', lx, ly); ctx.fillText(Math.round(d) + ' m', lx, ly);
}
function drawNight(s, focusY) {
  lctx.setTransform(1, 0, 0, 1, 0, 0); lctx.globalCompositeOperation = 'source-over'; lctx.clearRect(0, 0, light.width, light.height);
  lctx.fillStyle = 'rgba(3,7,20,.66)'; lctx.fillRect(0, 0, light.width, light.height);
  lctx.globalCompositeOperation = 'destination-out';
  lctx.setTransform(dpr * s, 0, 0, dpr * s, dpr * (vw / 2 - cam.x * s), dpr * (focusY - cam.y * s));
  const glow = (x, y, r, a) => { const g = lctx.createRadialGradient(x, y, 0, x, y, r); g.addColorStop(0, `rgba(0,0,0,${a})`); g.addColorStop(1, 'rgba(0,0,0,0)'); lctx.fillStyle = g; lctx.beginPath(); lctx.arc(x, y, r, 0, 7); lctx.fill(); };
  for (const st of G.w.stations) glow(st.cx, st.cy, 7, 0.9);
  glow(C.DROP.x, 20, 10, 0.85);
  for (let x = 12; x < 100; x += 18) { glow(x, 39.4, 8, 0.55); glow(x + 9, 58, 8, 0.55); glow(x + 9, 22, 8, 0.5); }
  glow(119, 41, 14, 0.5);
  if (G.phase === 'car') {
    const cs = G.cs, c = CARS[G.spec.car], fx = cs.x + Math.cos(cs.th) * (c.L - c.ro), fy = cs.y + Math.sin(cs.th) * (c.L - c.ro), R = 15;
    const g = lctx.createRadialGradient(fx, fy, 0, fx, fy, R); g.addColorStop(0, 'rgba(0,0,0,1)'); g.addColorStop(1, 'rgba(0,0,0,0)');
    lctx.fillStyle = g; lctx.beginPath(); lctx.moveTo(fx, fy); lctx.arc(fx, fy, R, cs.th - 0.4, cs.th + 0.4); lctx.closePath(); lctx.fill();
    glow(cs.x, cs.y, 3.2, 0.7);
  } else glow(G.p.x, G.p.y, 6, 0.9);
  lctx.globalCompositeOperation = 'source-over';
  ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.drawImage(light, 0, 0);
}

/* ---------------- Minikarte ---------------- */
const mini = $('mini'), mctx = mini.getContext('2d');
const MINI_W = 300, MINI_H = 180, MINI_VIEW = 56, MINI_BK = 5;
function mapH(w) { return w.heavy ? C.WORLD_H : 72; }
function makeMini(w) {
  const H = mapH(w), c = document.createElement('canvas'); c.width = C.WORLD_W * MINI_BK; c.height = H * MINI_BK; const x = c.getContext('2d');
  x.scale(MINI_BK, MINI_BK); x.fillStyle = '#26352b'; x.fillRect(0, 0, C.WORLD_W, H); x.fillStyle = '#3c424b'; x.fillRect(0, 14, C.WORLD_W, H - 14);
  x.fillStyle = '#2a3340'; x.fillRect(0, 0, C.WORLD_W, 14); x.fillStyle = '#a7adb5'; x.fillRect(0, 14, C.WORLD_W, 3.4);
  x.strokeStyle = 'rgba(255,255,255,.4)'; x.lineWidth = 0.18; x.beginPath();
  for (const s of w.slots) {
    if (s.grp === 'G') { x.moveTo(s.cx - s.hl, s.cy - s.hw); x.lineTo(s.cx + s.hl, s.cy - s.hw); }
    else if (s.grp === 'P') { x.moveTo(s.cx - s.hl, s.cy - 1.3); x.lineTo(s.cx + s.hl, s.cy - 1.3); }
    else { x.moveTo(s.cx - s.W / 2, s.cy - s.dir * s.hl); x.lineTo(s.cx - s.W / 2, s.cy + s.dir * s.hl); }
  }
  x.stroke();
  x.fillStyle = '#2f6b3a'; for (const o of w.statics) if (o.kind === 'hedge') x.fillRect(o.cx - o.hl, o.cy - o.hw, o.hl * 2, o.hw * 2);
  return c;
}
function drawMini(t) {
  if (!G) return;
  const px = G.phase === 'car' ? carCenter()[0] : G.p.x, py = G.phase === 'car' ? carCenter()[1] : G.p.y;
  const k = MINI_W / MINI_VIEW, vh2 = MINI_H / k, H = mapH(G.w);
  const cx = clamp(px, MINI_VIEW / 2, C.WORLD_W - MINI_VIEW / 2), cy = clamp(py, vh2 / 2, H - vh2 / 2), vx = cx - MINI_VIEW / 2, vy = cy - vh2 / 2;
  mctx.setTransform(1, 0, 0, 1, 0, 0); mctx.fillStyle = '#14181d'; mctx.fillRect(0, 0, MINI_W, MINI_H);
  mctx.setTransform(k, 0, 0, k, -vx * k, -vy * k); mctx.drawImage(G.minimap, 0, 0, C.WORLD_W, H);
  for (const o of G.w.statics) { if (o.dead || o.cx < vx - 12 || o.cx > vx + MINI_VIEW + 12 || o.cy < vy - 12 || o.cy > vy + vh2 + 12) continue; if (o.kind === 'pcar' || o.kind === 'ptr') { mctx.fillStyle = o.mine ? '#fff' : o.kind === 'ptr' ? '#6f7885' : '#8d96a3'; mctx.save(); mctx.translate(o.cx, o.cy); mctx.rotate(o.ang); mctx.fillRect(-o.hl, -o.hw, o.hl * 2, o.hw * 2); mctx.restore(); } else if (o.kind === 'cone' || o.kind === 'bollard' || o.kind === 'trolley') { mctx.fillStyle = '#ff8a3a'; mctx.fillRect(o.cx - 0.5, o.cy - 0.5, 1, 1); } }
  for (const wk of G.w.walkers || []) { const q = C.walkerPos(wk, G.wt || 0); mctx.fillStyle = '#ffe14a'; mctx.beginPath(); mctx.arc(q.x, q.y, 0.9, 0, 7); mctx.fill(); }
  for (const st of G.w.stations) { mctx.fillStyle = st.terminal ? '#ffb703' : '#38d6c8'; mctx.beginPath(); mctx.arc(st.cx, st.cy, 1.6, 0, 7); mctx.fill(); }
  const s = G.job.slot, blink = Math.sin(t * 6) > 0;
  mctx.save(); mctx.translate(s.cx, s.cy); mctx.rotate(s.ang); mctx.fillStyle = blink ? '#35d07f' : '#1f8a55'; mctx.fillRect(-s.hl, -s.hw, s.hl * 2, s.hw * 2); mctx.restore();
  mctx.fillStyle = '#ff8a00'; mctx.strokeStyle = '#000'; mctx.lineWidth = 0.3; mctx.beginPath(); mctx.arc(px, py, 1.7, 0, 7); mctx.fill(); mctx.stroke();
  if (!G.boarded && G.carStat === null && G.arr) { /* Auto fährt vor */ }
}

/* ---------------- HUD ---------------- */
function updateHud() {
  if (!G || screenOn) return;
  const job = G.job, sp = G.spec;
  $('hShift').textContent = 'Schicht ' + (G.idx + 1) + ' · Auftrag ' + (G.ji + 1) + '/' + G.w.jobs.length;
  $('hTime').textContent = G.boarded ? fmtT(G.carT) + ' / ' + fmtT(job.par) : '';
  $('hCust').textContent = job.name + ' → ' + job.dest;
  $('hCar').textContent = CARS[sp.car].name + (sp.tr ? ' + ' + TRAILERS[sp.tr].name : '') + ' · Feld ' + job.slot.id;
  $('sCash').textContent = '€ ' + G.cash; $('sHits').textContent = '⚠ ' + G.hits; $('sHits').className = G.hits ? 'bad' : '';
  const goal = $('goal'), act = $('act'), pb = $('parkbadge'); goal.className = '';
  let al = '…', ok = false, pulse = false;
  if (G.phase === 'foot') {
    if (!G.boarded) { goal.textContent = G.arr ? 'Kunde fährt vor …' : 'Geh zum Kundenauto'; const near = !G.arr && distToCar(G.p.x, G.p.y) < 1.5; al = 'Einsteigen'; ok = near; pulse = near; }
    else {
      const st = stationNear(G.p.x, G.p.y), nc = G.parked && distToCar(G.p.x, G.p.y) < 1.4;
      goal.textContent = 'Zur Rohrpost-Station (' + nearestStation(G.p.x, G.p.y).name + ')';
      if (st && G.parked) { al = 'Rohrpost nehmen'; ok = true; pulse = true; } else if (nc) { al = 'Wieder einsteigen'; ok = true; } else al = 'Rohrpost';
    }
  } else if (G.phase === 'car') {
    const ch = G.chk;
    if (ch && ch.ok) { goal.textContent = 'Parkfeld passt – aussteigen!'; goal.className = 'ok'; al = 'Aussteigen'; ok = true; pulse = true; }
    else { goal.textContent = 'Parke auf Feld ' + job.slot.id; al = 'Aussteigen'; ok = false; }
    if (ch) { pb.className = 'on' + (ch.ok ? ' ok' : ''); pb.textContent = ch.ok ? '✔ Perfekt – Handbremse & aussteigen' : (ch.inside ? ch.why : 'Fahre ins grüne Feld'); }
    const sd = G.sensD == null ? 9 : G.sensD, sens = $('sens'); sens.className = sd < 1.6 ? 'on' : '';
    [...sens.children].forEach((e, i) => { const lvl = (i + 1) / 6, th = 1.6 - lvl * 1.5, on = sd < 1.6 - i * 0.25; e.style.height = (8 + i * 3.5) + 'px'; e.className = on ? (i < 2 ? 'a' : i < 4 ? 'b' : 'c') : ''; });
    $('gearSub').textContent = Math.round(Math.abs(G.cs.v) * 3.6) + ' km/h';
    const gb = $('gear'); gb.firstChild.nodeValue = G.cs.gear > 0 ? 'D' : 'R'; gb.classList.toggle('rev', G.cs.gear < 0);
  } else { goal.textContent = 'Rohrpost unterwegs …'; }
  if (G.phase !== 'car') { pb.className = ''; $('sens').className = ''; }
  act.firstChild ? (act.textContent = al) : (act.textContent = al); act.classList.toggle('dis', !ok); act.classList.toggle('pulse', pulse);
  $('wheel').style.transform = 'rotate(' + (inp.steer * 150) + 'deg)';
}

/* ---------------- Bildschirme ---------------- */
function showScreen(html) { screenOn = true; $('panel').innerHTML = html; $('screen').classList.add('on'); setBody(); }
function closeScreen() { screenOn = false; $('screen').classList.remove('on'); setBody(); }
function stars(n) { return '★'.repeat(n) + '☆'.repeat(3 - n); }
function menu() {
  G = null; document.body.className = 'nocontrol'; engineUpdate(0, false);
  const tot = save.stars.reduce((a, b) => a + b, 0);
  let h = `<h1 id="mtitle">Flughafen‑Valet</h1><p>Übernimm Kundenautos am Terminal, parke sie auf dem richtigen Feld und fahre per Rohrpost zurück. Konto: <b>${save.cash} €</b> · Sterne: <b>${tot}/${SHIFTS.length * 3}</b></p><div class="shifts">`;
  SHIFTS.forEach((s, i) => {
    const lock = !admin.on && i > 0 && !save.stars[i - 1];
    h += `<button class="shift ${lock ? 'lock' : ''}" data-a="shift" data-i="${i}" ${lock ? 'disabled' : ''}><b>${i + 1}. ${s.name}${s.night ? ' 🌙' : ''}</b><small>${lock ? 'Schließe die vorige Schicht ab' : s.sub}</small><span class="stars">${lock ? '🔒' : stars(save.stars[i] || 0)}</span> <small style="display:inline">${s.jobs.length} Autos</small></button>`;
  });
  h += `</div><div class="row"><button class="btn" data-a="help">So geht’s</button><a class="btn" href="../">← Spielwiese</a>${admin.on ? '<button class="btn" data-a="adm">🛠 Admin</button>' : ''}</div>`;
  showScreen(h);
  const mt = $('mtitle'); if (mt) { let n = 0, t0 = 0; mt.addEventListener('click', () => { const now = Date.now(); n = now - t0 < 800 ? n + 1 : 1; t0 = now; if (n >= 5 && !admin.on) { setAdmin(true); sfx.fanfare(); menu(); toast('Admin-Modus aktiv', 'good', 1800); } }); }
}
function helpPanel(back) {
  showScreen(`<h2>So geht’s</h2>
  <div class="help">
   <div><b>1. Einsteigen</b><br>Lauf zum Kundenauto (linke Bildschirmhälfte ziehen) und tippe <b>Einsteigen</b>.</div>
   <div><b>2. Fahren</b><br>Lenkrad links ziehen, <b>Gas</b>/<b>Bremse</b> rechts. <b>D/R</b> wechselt vorwärts und rückwärts (im Stand).</div>
   <div><b>3. Parken</b><br>Ganz ins grüne Feld, gerade, anhalten – dann <b>Aussteigen</b>. Ohne Gas bremst das Fahrzeug bis zum Stillstand – es rollt nicht von allein an. Gas ruhig dosieren: je länger gedrückt, desto schneller.</div>
   <div><b>4. Rohrpost</b><br>Zur Station laufen und <b>Rohrpost nehmen</b>: Du landest wieder am Terminal.</div>
   <div><b>Anhänger</b><br>Rückwärts lenkt der Anhänger gegen: Lenke zum Anhänger hin, um ihn zu drehen. Zu stark = Knickwinkel!</div>
   <div><b>Wertung</b><br>Mittig & gerade parken, keine Kontakte, schnell sein = mehr Trinkgeld und Sterne.</div>
   <div><b>Tastatur</b><br>W/S Gas·Bremse (S im Stand = rückwärts), A/D lenken, Leertaste Bremse, E Aktion, R D/R, Z Zoom, Esc Pause.</div>
   <div><b>Parksensor</b><br>Piept schneller, je näher ein Hindernis ist. Der Balken unten zeigt den Abstand.</div>
  </div><div class="row"><button class="btn main" data-a="${back}">${back === 'resume' ? 'Weiter' : 'Zu den Schichten'}</button></div>`);
  save.seen = 1; persist();
}
function introPanel(i) {
  const s = SHIFTS[i];
  const list = s.jobs.map(j => `<tr><td>${CARS[j.car].name}${j.tr ? ' + ' + TRAILERS[j.tr].name : ''}</td><td>${{ R1: 'Querparken', R2: 'Querparken', R3: 'Querparken', R4: 'Querparken', P: 'Längsparken', G: 'Gespann-Feld', H: 'Schwerlast-Hof' }[j.g]}</td></tr>`).join('');
  showScreen(`<h2>Schicht ${i + 1}: ${s.name}${s.night ? ' 🌙' : ''}</h2><p>${s.sub}</p><table class="sum"><tr><th>Fahrzeug</th><th>Aufgabe</th></tr>${list}</table>
  <div class="row"><button class="btn main" data-a="go" data-i="${i}">Schicht starten</button><button class="btn" data-a="menu">Zurück</button></div>`);
}
function showSummary() {
  const rows = G.results.map((r, i) => `<tr><td>${i + 1}. ${CARS[r.spec.car].name}${r.spec.tr ? ' + ' + TRAILERS[r.spec.tr].name : ''}</td><td>${r.slot}</td><td>${Math.round(r.prec * 100)}%</td><td>${r.hits}</td><td>${fmtT(r.time)}</td><td>${stars(r.stars)}</td><td>${r.pay} €</td></tr>`).join('');
  const last = G.idx + 1 >= SHIFTS.length;
  showScreen(`<h2>Schicht geschafft!</h2><div class="big">${stars(G.finalStars)} · ${G.cash} €</div>
  <table class="sum"><tr><th>Auto</th><th>Feld</th><th>Präzision</th><th>Kontakte</th><th>Zeit</th><th>Wertung</th><th>Lohn</th></tr>${rows}</table>
  <div class="row">${last ? '' : `<button class="btn main" data-a="intro" data-i="${G.idx + 1}">Nächste Schicht</button>`}<button class="btn ${last ? 'main' : ''}" data-a="intro" data-i="${G.idx}">Nochmal</button><button class="btn" data-a="menu">Menü</button></div>`);
  sfx.fanfare();
}
$('panel').addEventListener('click', e => {
  const b = e.target.closest('[data-a]'); if (!b) return; audioInit(); sfx.click();
  const a = b.dataset.a, i = +b.dataset.i;
  if (a === 'shift') introPanel(i);
  else if (a === 'intro') introPanel(i);
  else if (a === 'go') startShift(i);
  else if (a === 'menu') menu();
  else if (a === 'help') helpPanel(G && G.paused ? 'resume' : 'menu');
  else if (a === 'resume') { G.paused = false; closeScreen(); }
  else if (a === 'restart') { startShift(G.idx); }
  else if (a.startsWith('adm')) adminCmd(a, i);
});
$('panel').addEventListener('pointerdown', e => e.stopPropagation());

/* ---------------- Admin-Befehle ---------------- */
function adminPanel() {
  const inGame = G && G.phase !== 'done';
  if (inGame) { if (screenOn && !G.paused) return; G.paused = true; }
  const on = v => v ? '✅' : '⬜';
  const row = (a, t, extra) => `<button class="btn" data-a="${a}" ${extra || ''}>${t}</button>`;
  let h = `<h2>🛠 Admin</h2><p>Aktiv – Ergebnisse aus Admin-Läufen zählen nicht für Sterne und Konto.${inGame ? ' Schicht ' + (G.idx + 1) + ', Auftrag ' + (G.ji + 1) + '/' + G.w.jobs.length + '.' : ''}</p><div class="row">`;
  h += row('adm:unlock', '🔓 Alle Level: 3 Sterne') + row('adm:cash', '💶 +1000 €') + row('adm:reset', '🗑 Spielstand löschen');
  if (inGame) {
    h += `</div><div class="row">` + row('adm:god', on(admin.god) + ' Gott-Modus (keine Treffer)') + row('adm:park', '🅿 Sofort einparken') + row('adm:skip', '⏭ Auftrag überspringen') + row('adm:tocar', '🚶 Zum Auto') + row('adm:tostation', '🚇 Zur Station') + row('adm:fixcar', '🔧 Gespann geradeziehen');
    h += `</div><div class="row">` + SHIFTS.map((s, k) => `<button class="btn" data-a="adm:shift" data-i="${k}">${k + 1}</button>`).join('');
  }
  h += `</div><div class="row">` + row('adm:off', 'Admin ausschalten') + (inGame ? `<button class="btn main" data-a="resume">Weiter</button>` : `<button class="btn main" data-a="menu">Menü</button>`) + `</div>`;
  showScreen(h);
}
function adminCmd(a, i) {
  const c = a.slice(4); const inGame = G && G.phase !== 'done';
  if (c === 'unlock') { save.stars = SHIFTS.map(() => 3); persist(); toast('Alle Level 3 Sterne', 'good', 1200); }
  else if (c === 'cash') { save.cash += 1000; persist(); toast('Konto: ' + save.cash + ' €', 'good', 1200); }
  else if (c === 'reset') { if (!confirm('Spielstand wirklich löschen?')) return; save.stars = SHIFTS.map(() => 0); save.cash = 0; persist(); toast('Spielstand gelöscht', 'warn', 1200); }
  else if (c === 'off') { setAdmin(false); if (inGame) { G.paused = false; closeScreen(); } else menu(); return; }
  else if (c === 'shift') { startShift(i); G.cheat = true; return; }
  else if (inGame) {
    G.cheat = true;
    if (c === 'god') admin.god = !admin.god;
    else if (c === 'fixcar' && G.phase === 'car') { G.cs.psi = G.cs.th; G.cs.steer = 0; }
    else if (c === 'tocar') { const q = carCenter(); const e = G.phase === 'car' ? null : C.resolveCircle(G.w, q[0] + 0.5, q[1] - 2.2, 0.34); if (e) { G.p.x = e[0]; G.p.y = e[1]; } }
    else if (c === 'tostation') { const st = nearestStation(G.p.x, G.p.y); if (G.phase !== 'car') { G.p.x = st.door[0]; G.p.y = st.door[1]; } else toast('Erst aussteigen', 'warn', 1200); }
    else if (c === 'park' || c === 'skip') {
      if (!G.boarded) { const q = carCenter(); G.p.x = q[0] + 1; G.p.y = q[1] - 2.2; boardCar(false); }
      if (G.phase === 'car') {
        const s = G.job.slot, sp = G.spec, car = CARS[sp.car], th = s.ang + Math.PI * (s.grp === 'G' || s.grp === 'P' ? 0 : (s.dir > 0 ? 1 : 0));
        const cl = C.comboLength(sp), ux = Math.cos(th), uy = Math.sin(th);
        Object.assign(G.cs, { th, psi: th, v: 0, steer: 0, x: s.cx + ux * cl / 2 - ux * (car.L - car.ro), y: s.cy + uy * cl / 2 - uy * (car.L - car.ro) });
        G.cs.gear = 1; exitCar();
      }
      if (c === 'skip' && G.parked) { const st = nearestStation(G.p.x, G.p.y); G.p.x = st.door[0]; G.p.y = st.door[1]; G.paused = false; closeScreen(); takeTube(st); return; }
    }
  }
  adminPanel();
}

/* ---------------- Hauptschleife ---------------- */
let last = performance.now();
function frame(now) {
  const dt = Math.min(0.05, (now - last) / 1000); last = now; const t = now / 1000;
  if (G && !screenOn && !G.paused) update(dt);
  if (G) { camUpdate(dt); drawWorld(t); drawMini(t); updateHud(); }
  else { ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.fillStyle = '#10151c'; ctx.fillRect(0, 0, cv.width, cv.height); }
  requestAnimationFrame(frame);
}
menu(); if (!save.seen) helpPanel('menu');
requestAnimationFrame(frame);
window.__valet = { admin, setAdmin, adminCmd, adminPanel, get G() { return G; }, C, inp, startShift, doAction, cam, setZoom(i) { zoomIdx = i; }, get screenOn() { return screenOn; }, closeScreen };
})();
