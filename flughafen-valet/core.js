/* Flughafen-Valet – Kern: Fahrzeuge, Physik (inkl. Anhänger), Kollision, Parkplatz-Welt.
   Keine DOM-Zugriffe, damit die Logik auch in Node getestet werden kann. */
(function (root) {
'use strict';
const PI = Math.PI, TAU = PI * 2;
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
function mulberry32(a) { return function () { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
function angDiff(a, b) { let d = (a - b) % TAU; if (d > PI) d -= TAU; if (d < -PI) d += TAU; return d; }

/* ---------- Fahrzeuge (Maße in Metern, Pose = Mitte der Hinterachse) ---------- */
const CARS = {
  klein:   { name: 'Kleinwagen',        L: 3.7,  W: 1.7,  wb: 2.4,  ro: 0.55, steer: 0.66 },
  limo:    { name: 'Limousine',         L: 4.8,  W: 1.85, wb: 2.9,  ro: 1.0,  steer: 0.56 },
  suv:     { name: 'SUV',               L: 4.7,  W: 2.0,  wb: 2.85, ro: 0.95, steer: 0.58 },
  van:     { name: 'Transporter',       L: 5.4,  W: 2.05, wb: 3.4,  ro: 1.05, steer: 0.52 },
  pickup:  { name: 'Pickup',            L: 5.3,  W: 2.0,  wb: 3.3,  ro: 1.1,  steer: 0.54 },
  kleinbus:{ name: 'Kleinbus',          L: 6.0,  W: 2.1,  wb: 3.8,  ro: 1.2,  steer: 0.5,  vmax: 6.2, srate: 3.0 },
  traktor: { name: 'Traktor',           L: 4.4,  W: 2.4,  wb: 2.6,  ro: 0.9,  steer: 0.62, vmax: 5.2, srate: 2.8, acc: 2.4 },
  lkw:     { name: 'Lkw',               L: 8.2,  W: 2.5,  wb: 4.8,  ro: 1.9,  steer: 0.5,  vmax: 5.0, srate: 2.3, acc: 2.0, brake: 8 },
  bus:     { name: 'Reisebus',          L: 12.0, W: 2.55, wb: 6.2,  ro: 2.9,  steer: 0.46, vmax: 4.8, srate: 2.1, acc: 1.8, brake: 7 },
  zug:     { name: 'Sattelzugmaschine', L: 6.3,  W: 2.5,  wb: 3.7,  ro: 1.5,  steer: 0.52, vmax: 5.0, srate: 2.3, acc: 2.0, brake: 8, hitch: -0.6 }
};
// ax = Lage der Achse als Anteil der Länge ab Kupplung; tongue = Deichsel
const TRAILERS = {
  gepaeck:  { name: 'Gepäckanhänger', L: 2.6,  W: 1.5,  tongue: 1.0, ax: 0.5 },
  wohn:     { name: 'Wohnwagen',      L: 5.6,  W: 2.2,  tongue: 1.5, ax: 0.55 },
  boot:     { name: 'Bootsanhänger',  L: 5.4,  W: 2.0,  tongue: 1.8, ax: 0.55 },
  pferd:    { name: 'Pferdeanhänger', L: 4.6,  W: 2.0,  tongue: 1.5, ax: 0.5 },
  acker:    { name: 'Ackerwagen',     L: 5.2,  W: 2.3,  tongue: 2.0, ax: 0.55 },
  lkwanh:   { name: 'Lkw-Anhänger',   L: 7.6,  W: 2.5,  tongue: 3.0, ax: 0.62 },
  auflieger:{ name: 'Auflieger',      L: 10.4, W: 2.55, tongue: 0,   ax: 0.78 }
};
const COLORS = ['#e4572e', '#3a7ca5', '#f2c14e', '#6a994e', '#f4f1de', '#9d8189', '#2b2d42', '#c0c5ce', '#7b2cbf', '#ff9f1c'];

function hitchDist(car) { return car.hitch !== undefined ? car.hitch : car.ro + 0.35; }
function trailerLt(tr) { return tr.tongue + tr.ax * tr.L; }
function comboLength(spec) {           // Länge Gespann (Front bis Heck) in m
  const c = CARS[spec.car]; if (!spec.tr) return c.L;
  const t = TRAILERS[spec.tr];
  return c.L - c.ro + hitchDist(c) + t.tongue + t.L;
}

/* ---------- Geometrie ---------- */
function mkObb(cx, cy, hl, hw, ang) { return { cx, cy, hl, hw, ang, c: Math.cos(ang), s: Math.sin(ang), r: Math.hypot(hl, hw) }; }
function sepAxis(a, b, ax, ay, dx, dy) {
  const ra = a.hl * Math.abs(a.c * ax + a.s * ay) + a.hw * Math.abs(-a.s * ax + a.c * ay);
  const rb = b.hl * Math.abs(b.c * ax + b.s * ay) + b.hw * Math.abs(-b.s * ax + b.c * ay);
  return Math.abs(dx * ax + dy * ay) > ra + rb;
}
function obbOverlap(a, b) {
  const dx = b.cx - a.cx, dy = b.cy - a.cy;
  if (dx * dx + dy * dy > (a.r + b.r) * (a.r + b.r)) return false;
  return !(sepAxis(a, b, a.c, a.s, dx, dy) || sepAxis(a, b, -a.s, a.c, dx, dy) ||
           sepAxis(a, b, b.c, b.s, dx, dy) || sepAxis(a, b, -b.s, b.c, dx, dy));
}
function corners(o) {
  const ux = o.c * o.hl, uy = o.s * o.hl, vx = -o.s * o.hw, vy = o.c * o.hw;
  return [[o.cx + ux + vx, o.cy + uy + vy], [o.cx + ux - vx, o.cy + uy - vy], [o.cx - ux - vx, o.cy - uy - vy], [o.cx - ux + vx, o.cy - uy + vy]];
}
function ptSeg(px, py, ax, ay, bx, by) {
  const dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy;
  let t = l2 ? ((px - ax) * dx + (py - ay) * dy) / l2 : 0; t = clamp(t, 0, 1);
  return Math.hypot(px - (ax + t * dx), py - (ay + t * dy));
}
function obbDist(a, b) {
  if (obbOverlap(a, b)) return 0;
  const A = corners(a), B = corners(b); let m = 1e9;
  for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) {
    const j2 = (j + 1) & 3, i2 = (i + 1) & 3;
    m = Math.min(m, ptSeg(A[i][0], A[i][1], B[j][0], B[j][1], B[j2][0], B[j2][1]), ptSeg(B[j][0], B[j][1], A[i][0], A[i][1], A[i2][0], A[i2][1]));
  }
  return m;
}
function circleVsObb(px, py, r, o) {          // Schubvektor oder null
  const dx = px - o.cx, dy = py - o.cy;
  const lx = dx * o.c + dy * o.s, ly = -dx * o.s + dy * o.c;
  const qx = clamp(lx, -o.hl, o.hl), qy = clamp(ly, -o.hw, o.hw);
  const ex = lx - qx, ey = ly - qy, d2 = ex * ex + ey * ey;
  if (d2 >= r * r) return null;
  let nx, ny, pen;
  if (d2 > 1e-9) { const d = Math.sqrt(d2); nx = ex / d; ny = ey / d; pen = r - d; }
  else { const ox = o.hl - Math.abs(lx), oy = o.hw - Math.abs(ly); if (ox < oy) { nx = lx < 0 ? -1 : 1; ny = 0; pen = ox + r; } else { nx = 0; ny = ly < 0 ? -1 : 1; pen = oy + r; } }
  return [(nx * o.c - ny * o.s) * pen, (nx * o.s + ny * o.c) * pen];
}

/* ---------- Fahrzeugzustand ---------- */
function newState(x, y, th, spec) { return { x, y, th, psi: th, v: 0, steer: 0, gear: 1, bump: false }; }
function carBody(st, spec, shrink) {
  const c = CARS[spec.car], k = shrink || 0, off = c.L / 2 - c.ro;
  return mkObb(st.x + Math.cos(st.th) * off, st.y + Math.sin(st.th) * off, c.L / 2 - k, c.W / 2 - k, st.th);
}
function hitchPos(st, spec) { const h = hitchDist(CARS[spec.car]); return [st.x - Math.cos(st.th) * h, st.y - Math.sin(st.th) * h]; }
function trBody(st, spec, shrink) {
  if (!spec.tr) return null;
  const t = TRAILERS[spec.tr], k = shrink || 0, hp = hitchPos(st, spec), d = t.tongue + t.L / 2;
  return mkObb(hp[0] - Math.cos(st.psi) * d, hp[1] - Math.sin(st.psi) * d, t.L / 2 - k, t.W / 2 - k, st.psi);
}

/* ---------- Welt: Raster für statische Hindernisse ---------- */
const CELL = 6;
function newWorld(W, H) { return { W, H, statics: [], grid: new Map(), big: [], slots: [], stations: [], bumps: [], decor: [], qid: 0 }; }
function addStatic(w, o) {
  o.c = Math.cos(o.ang); o.s = Math.sin(o.ang); o.r = Math.hypot(o.hl, o.hw);
  if (o.car === undefined) o.car = true; if (o.per === undefined) o.per = true;
  o.id = w.statics.length; w.statics.push(o);
  if (o.r > 14) { w.big.push(o); return o; }
  const x0 = Math.floor((o.cx - o.r) / CELL), x1 = Math.floor((o.cx + o.r) / CELL), y0 = Math.floor((o.cy - o.r) / CELL), y1 = Math.floor((o.cy + o.r) / CELL);
  for (let i = x0; i <= x1; i++) for (let j = y0; j <= y1; j++) { const k = i * 4096 + j; let a = w.grid.get(k); if (!a) w.grid.set(k, a = []); a.push(o); }
  return o;
}
function removeStatic(w, o) {
  o.dead = true;
  const x0 = Math.floor((o.cx - o.r) / CELL), x1 = Math.floor((o.cx + o.r) / CELL), y0 = Math.floor((o.cy - o.r) / CELL), y1 = Math.floor((o.cy + o.r) / CELL);
  for (let i = x0; i <= x1; i++) for (let j = y0; j <= y1; j++) { const a = w.grid.get(i * 4096 + j); if (a) { const k = a.indexOf(o); if (k >= 0) a.splice(k, 1); } }
}
function queryNear(w, cx, cy, r, fn) {
  const q = ++w.qid;
  for (const o of w.big) if (!o.dead) { o.q = q; if (fn(o)) return true; }
  const x0 = Math.floor((cx - r) / CELL), x1 = Math.floor((cx + r) / CELL), y0 = Math.floor((cy - r) / CELL), y1 = Math.floor((cy + r) / CELL);
  for (let i = x0; i <= x1; i++) for (let j = y0; j <= y1; j++) {
    const a = w.grid.get(i * 4096 + j); if (!a) continue;
    for (let n = 0; n < a.length; n++) { const o = a[n]; if (o.q === q) continue; o.q = q; if (fn(o)) return true; }
  }
  return false;
}
function bodyHits(w, b) {
  return queryNear(w, b.cx, b.cy, b.r + 0.5, o => o.car && obbOverlap(b, o));
}
function bumpAt(w, x, y) {
  for (const b of w.bumps) if (Math.abs(x - b.cx) < b.hl && Math.abs(y - b.cy) < b.hw) return true;
  return false;
}
function nearestDist(w, st, spec, range) {   // kleinster Abstand zu festen Hindernissen
  let m = range;
  const bodies = [carBody(st, spec), trBody(st, spec)].filter(Boolean);
  for (const b of bodies) queryNear(w, b.cx, b.cy, b.r + range, o => { if (!o.car) return false; const d = obbDist(b, o); if (d < m) m = d; return false; });
  return m;
}

/* ---------- Fahrphysik ---------- */
const V_FWD = 7.0, V_REV = 3.0;
/* inp: { steer:-1..1, gas:bool, power:0..1, brake:bool } – gear steht im Zustand. Kein Anrollen: ohne Gas bremst der Motor bis zum Stillstand.
   Rückgabe: 'hit' | 'jack' | null */
function stepVehicle(w, st, spec, inp, dt) {
  const car = CARS[spec.car], tr = spec.tr ? TRAILERS[spec.tr] : null;
  const g = st.gear, vTop = car.vmax || V_FWD;
  // Lenkung: Radwinkel folgt dem Sollwert; bei höherem Tempo wird der Einschlag begrenzt
  const lim = 1 / (1 + Math.pow(Math.abs(st.v) / 5.5, 2));
  const tgt = clamp(inp.steer, -1, 1) * car.steer * lim;
  const dS = tgt - st.steer, rate = (car.srate || 3.4) * dt;
  st.steer += Math.abs(dS) < rate ? dS : Math.sign(dS) * rate;
  // Geschwindigkeit
  st.bump = bumpAt(w, st.x, st.y);
  const vmax = Math.min(g > 0 ? vTop : Math.min(V_REV, vTop * 0.6), st.bump ? 2.6 : 99);
  let v = st.v;
  const toward = (t, a) => { const d = t - v; v += Math.abs(d) < a * dt ? d : Math.sign(d) * a * dt; };
  if (v * g < -0.01) toward(0, 9);                       // falsche Richtung: erst abbremsen
  else if (inp.brake) toward(0, car.brake || 10);
  else if (inp.gas) toward(g * vmax * clamp(inp.power == null ? 1 : inp.power, 0.12, 1), car.acc || 3.2);
  else toward(0, 4.5);                                   // Motorbremse
  if (st.bump && Math.abs(v) > vmax) v = Math.sign(v) * vmax;
  st.v = v;
  if (Math.abs(v) < 1e-3) return null;
  return advance(w, st, spec, v * dt);
}
/* Fährt eine vorzeichenbehaftete Strecke ds mit dem aktuellen Lenkwinkel; stoppt vor Hindernissen. */
function advance(w, st, spec, ds) {
  const car = CARS[spec.car], tr = spec.tr ? TRAILERS[spec.tr] : null;
  const n = Math.max(1, Math.ceil(Math.abs(ds) / 0.06)), d = ds / n, lt = tr ? trailerLt(tr) : 1, hd = hitchDist(car);
  const dth = d / car.wb * Math.tan(st.steer);
  for (let i = 0; i < n; i++) {
    const px = st.x, py = st.y, pth = st.th, ppsi = st.psi;
    st.x += d * Math.cos(st.th); st.y += d * Math.sin(st.th); st.th += dth;
    if (tr) { const dd = st.th - st.psi; st.psi += (d * Math.sin(dd) - hd * dth * Math.cos(dd)) / lt; }
    let bad = null;
    if (tr && Math.abs(angDiff(st.th, st.psi)) > 1.22) bad = 'jack';
    else if (bodyHits(w, carBody(st, spec, 0.03)) || (tr && bodyHits(w, trBody(st, spec, 0.03)))) bad = 'hit';
    if (bad) { st.x = px; st.y = py; st.th = pth; st.psi = ppsi; st.v = 0; return bad; }
  }
  return null;
}

/* ---------- Einparken prüfen ---------- */
function inSlot(p, s, tol) {
  const dx = p[0] - s.cx, dy = p[1] - s.cy, c = Math.cos(s.ang), sn = Math.sin(s.ang);
  const lx = dx * c + dy * sn, ly = -dx * sn + dy * c;
  return Math.abs(lx) <= s.hl + tol && Math.abs(ly) <= s.hw + tol;
}
function axisDev(a, b) { let d = Math.abs(angDiff(a, b)); return Math.min(d, PI - d); }
const PARK_ANG = 0.12;   // ~7°
function checkPark(st, spec, slot) {
  const body = carBody(st, spec), cs = corners(body);
  const res = { ok: false, why: '', prec: 0, off: 0, ang: 0 };
  let inside = cs.every(p => inSlot(p, slot, 0.06));
  let tb = null;
  if (spec.tr) { tb = trBody(st, spec); inside = inside && corners(tb).every(p => inSlot(p, slot, 0.06)); }
  const dA = axisDev(st.th, slot.ang);
  res.ang = dA;
  const dx = body.cx - slot.cx, dy = body.cy - slot.cy;
  res.off = Math.abs(-dx * Math.sin(slot.ang) + dy * Math.cos(slot.ang));
  let straight = true;
  if (spec.tr) { straight = axisDev(st.psi, slot.ang) < PARK_ANG + 0.04 && Math.abs(angDiff(st.th, st.psi)) < 0.2; }
  if (!inside) res.why = 'Noch nicht ganz im Parkfeld';
  else if (dA > PARK_ANG) res.why = 'Zu schief – gerade stellen';
  else if (!straight) res.why = 'Anhänger steht nicht gerade';
  else if (Math.abs(st.v) > 0.25) res.why = 'Erst anhalten';
  else res.ok = true;
  res.inside = inside; res.straight = straight;
  res.prec = clamp(1 - (res.off / 0.4) * 0.5 - (dA / 0.1) * 0.5, 0, 1);
  return res;
}

/* ---------- Spieler zu Fuß ---------- */
function resolveCircle(w, x, y, r) {
  for (let it = 0; it < 3; it++) {
    let moved = false;
    queryNear(w, x, y, r + 1, o => { if (!o.per) return false; const p = circleVsObb(x, y, r, o); if (p) { x += p[0]; y += p[1]; moved = true; } return false; });
    if (!moved) break;
  }
  return [x, y];
}
function circleFree(w, x, y, r) {
  return !queryNear(w, x, y, r + 1, o => o.per && !!circleVsObb(x, y, r, o));
}

/* ---------- Schichten (Level) ---------- */
// g: R1..R4 Querfelder, P Längsfeld, G Gespannfeld (bis ~13 m), H Schwerlastfeld (bis ~21 m)
const SHIFTS = [
  { name: 'Frühschicht', sub: 'Die ersten Kunden – viel Platz', jobs: [{ car: 'klein', g: 'R1' }, { car: 'limo', g: 'R1' }, { car: 'klein', g: 'R2' }], dens: 0.15, slotW: 3.0, parLen: 6.6, cones: 4, trolleys: 1, bumps: 0, nb: 0.3, walkers: 0 },
  { name: 'Vormittag', sub: 'Mehr Autos, engere Lücken', jobs: [{ car: 'suv', g: 'R2' }, { car: 'limo', g: 'R1' }, { car: 'van', g: 'R2' }], dens: 0.4, slotW: 2.85, parLen: 6.4, cones: 6, trolleys: 2, bumps: 1, nb: 0.6, walkers: 0 },
  { name: 'Parallelparken', sub: 'Längs zur Fahrbahn einparken', jobs: [{ car: 'klein', g: 'P' }, { car: 'limo', g: 'P' }, { car: 'suv', g: 'P' }, { car: 'klein', g: 'R2' }], dens: 0.5, slotW: 2.8, parLen: 6.2, cones: 6, trolleys: 2, bumps: 1, nb: 0.8, walkers: 1 },
  { name: 'Hochbetrieb', sub: 'Der Parkplatz füllt sich – Fußgänger kreuzen', jobs: [{ car: 'limo', g: 'R3' }, { car: 'van', g: 'R4' }, { car: 'klein', g: 'P' }, { car: 'suv', g: 'R3' }], dens: 0.72, slotW: 2.7, parLen: 6.0, cones: 8, trolleys: 3, bumps: 2, nb: 0.9, walkers: 2 },
  { name: 'Gespann-Premiere', sub: 'Die ersten Anhänger', jobs: [{ car: 'klein', tr: 'gepaeck', g: 'G' }, { car: 'suv', tr: 'wohn', g: 'G' }, { car: 'limo', g: 'R3' }], dens: 0.55, slotW: 2.8, parLen: 6.2, gespW: 3.7, cones: 6, trolleys: 2, bumps: 1, nb: 0.8, walkers: 1 },
  { name: 'Hof und Stall', sub: 'Traktor, Ackerwagen und Pferdeanhänger', jobs: [{ car: 'traktor', tr: 'acker', g: 'G' }, { car: 'pickup', tr: 'pferd', g: 'G' }, { car: 'kleinbus', g: 'G' }, { car: 'traktor', tr: 'acker', g: 'G' }], dens: 0.6, slotW: 2.75, parLen: 6.1, gespW: 3.7, cones: 7, trolleys: 2, bumps: 1, nb: 0.8, walkers: 1 },
  { name: 'Reisebus-Tag', sub: 'Große Busse im Schwerlastbereich', heavy: true, jobs: [{ car: 'kleinbus', g: 'G' }, { car: 'bus', g: 'H' }, { car: 'limo', g: 'P' }, { car: 'bus', g: 'H' }], dens: 0.6, slotW: 2.75, parLen: 6.0, gespW: 3.6, heavyW: 4.6, cones: 7, trolleys: 2, bumps: 1, nb: 0.8, walkers: 1 },
  { name: 'Urlaubsverkehr', sub: 'Wohnwagen, Boote und Pferde', jobs: [{ car: 'pickup', tr: 'boot', g: 'G' }, { car: 'klein', g: 'P' }, { car: 'suv', tr: 'gepaeck', g: 'G' }, { car: 'van', g: 'R4' }, { car: 'suv', tr: 'wohn', g: 'G' }], dens: 0.7, slotW: 2.65, parLen: 6.0, gespW: 3.4, cones: 9, trolleys: 3, bumps: 2, nb: 0.9, walkers: 2 },
  { name: 'Spedition', sub: 'Lkw und Lkw mit Anhänger', heavy: true, jobs: [{ car: 'lkw', g: 'H' }, { car: 'lkw', tr: 'lkwanh', g: 'H' }, { car: 'van', g: 'R4' }, { car: 'traktor', tr: 'acker', g: 'G' }, { car: 'lkw', g: 'H' }], dens: 0.7, slotW: 2.65, parLen: 6.0, gespW: 3.4, heavyW: 4.3, cones: 9, trolleys: 3, bumps: 2, nb: 0.9, walkers: 2 },
  { name: 'Rush Hour', sub: 'Voll, eng und viel Verkehr', jobs: [{ car: 'limo', g: 'R4' }, { car: 'suv', tr: 'wohn', g: 'G' }, { car: 'klein', g: 'P' }, { car: 'van', g: 'R3' }, { car: 'pickup', tr: 'boot', g: 'G' }], dens: 0.85, slotW: 2.6, parLen: 5.9, gespW: 3.3, cones: 10, trolleys: 4, bumps: 2, nb: 1, walkers: 3 },
  { name: 'Sattelzug-Meister', sub: 'Zugmaschine mit Auflieger, zentimetergenau', heavy: true, jobs: [{ car: 'zug', tr: 'auflieger', g: 'H' }, { car: 'bus', g: 'H' }, { car: 'zug', tr: 'auflieger', g: 'H' }, { car: 'lkw', tr: 'lkwanh', g: 'H' }], dens: 0.75, slotW: 2.6, parLen: 5.9, gespW: 3.3, heavyW: 5.0, cones: 8, trolleys: 3, bumps: 1, nb: 1, walkers: 2 },
  { name: 'Nachtschicht', sub: 'Dunkel, voll, alles dabei', night: true, heavy: true, jobs: [{ car: 'suv', tr: 'wohn', g: 'G' }, { car: 'limo', g: 'P' }, { car: 'bus', g: 'H' }, { car: 'traktor', tr: 'acker', g: 'G' }, { car: 'zug', tr: 'auflieger', g: 'H' }, { car: 'van', g: 'R4' }], dens: 0.85, slotW: 2.55, parLen: 5.8, gespW: 3.2, heavyW: 4.8, cones: 11, trolleys: 4, bumps: 2, nb: 1, walkers: 3 }
];
const NAMES = ['Frau Becker', 'Herr Yilmaz', 'Familie Novak', 'Dr. Lindner', 'Frau Okafor', 'Herr Schulz', 'Familie Rossi', 'Frau Jensen', 'Herr Weber', 'Frau Kowalski', 'Reisegruppe Nord', 'Spedition Hartmann', 'Landwirt Brandt', 'Herr Kaya'];
const DEST = ['Lissabon', 'Kreta', 'New York', 'Teneriffa', 'Dubai', 'Rom', 'Wien', 'Island', 'Tokio', 'Mallorca', 'Athen', 'Oslo'];

const WORLD_W = 130, WORLD_H = 112;
const DROP = { x: 18, y: 21.7, th: 0 };
const CUSTOMER = { x: 19.2, y: 16.3 };
const LOTX0 = 10.5, LOTX1 = 100.5, DEPTH = 5.8, YARD_Y0 = 88, YARD_D = 21;
const ROWS = { R1: { y0: 30, dir: 1, ch: 'A' }, R2: { y0: 43, dir: -1, ch: 'B' }, R3: { y0: 48.8, dir: 1, ch: 'C' }, R4: { y0: 61.4, dir: -1, ch: 'D' } };
const G_POOL = [{ car: 'klein', tr: 'gepaeck' }, { car: 'suv', tr: 'wohn' }, { car: 'pickup', tr: 'boot' }, { car: 'limo', tr: 'wohn' }, { car: 'pickup', tr: 'pferd' }, { car: 'traktor', tr: 'acker' }, { car: 'suv', tr: 'pferd' }, { car: 'kleinbus', tr: null }];
const H_POOL = [{ car: 'bus', tr: null }, { car: 'lkw', tr: null }, { car: 'zug', tr: 'auflieger' }, { car: 'lkw', tr: 'lkwanh' }, { car: 'kleinbus', tr: null }, { car: 'bus', tr: null }, { car: 'zug', tr: 'auflieger' }];

function placeCar(slot, spec, rng, jitter, dirSign) {
  const c = CARS[spec.car], th = slot.ang + (dirSign < 0 ? PI : 0) + (rng() - 0.5) * jitter * 0.05;
  const lat = (rng() - 0.5) * jitter * 0.3, lon = (rng() - 0.5) * jitter * 0.3;
  const cx = slot.cx + Math.cos(slot.ang) * lon - Math.sin(slot.ang) * lat, cy = slot.cy + Math.sin(slot.ang) * lon + Math.cos(slot.ang) * lat;
  const off = c.L / 2 - c.ro;
  return { x: cx - Math.cos(th) * off, y: cy - Math.sin(th) * off, th };
}
function placeCombo(s, spec, rng, flip) {   // Gespann/Schwerlast in langem Feld
  const car = CARS[spec.car], cl = comboLength(spec), th = s.ang + (flip ? PI : 0);
  const along = (rng() - 0.5) * Math.min(1.2, Math.max(0, 2 * s.hl - cl) * 0.5), lat = (rng() - 0.5) * 0.3;
  const cx = s.cx + Math.cos(s.ang) * along - Math.sin(s.ang) * lat, cy = s.cy + Math.sin(s.ang) * along + Math.cos(s.ang) * lat;
  const ux = Math.cos(th), uy = Math.sin(th), fx = cx + ux * cl / 2, fy = cy + uy * cl / 2;
  return { x: fx - ux * (car.L - car.ro), y: fy - uy * (car.L - car.ro), th, psi: th };
}

function walkerPos(wk, t) {
  const len = Math.abs(wk.y1 - wk.y0), T = len / wk.sp, cyc = 2 * (T + wk.dwell), u = (t + wk.phase) % cyc;
  let f, mv = true;
  if (u < T) f = u / T; else if (u < T + wk.dwell) { f = 1; mv = false; } else if (u < 2 * T + wk.dwell) f = 1 - (u - T - wk.dwell) / T; else { f = 0; mv = false; }
  const dirN = (u >= T + wk.dwell && u < 2 * T + wk.dwell) ? -1 : 1;
  return { x: wk.x, y: wk.y0 + (wk.y1 - wk.y0) * f, mv, dir: (wk.y1 > wk.y0 ? 1 : -1) * dirN };
}
function walkerHit(w, t, st, spec) {
  if (!w.walkers || !w.walkers.length) return false;
  const bodies = [carBody(st, spec), trBody(st, spec)].filter(Boolean);
  for (const wk of w.walkers) {
    const p = walkerPos(wk, t);
    for (const b of bodies) if (Math.abs(p.x - b.cx) < b.r + 1 && Math.abs(p.y - b.cy) < b.r + 1 && circleVsObb(p.x, p.y, 0.42, b)) return true;
  }
  return false;
}

function buildShift(idx, seedOffset) {
  const cfg = SHIFTS[idx], rng = mulberry32(5000 + idx * 131 + (seedOffset || 0));
  const w = newWorld(WORLD_W, WORLD_H); w.cfg = cfg; w.idx = idx; w.night = !!cfg.night; w.heavy = !!cfg.heavy;
  const S = (kind, cx, cy, hl, hw, ang, extra) => addStatic(w, Object.assign({ kind, cx, cy, hl, hw, ang: ang || 0 }, extra || {}));
  S('building', 65, 7, 65, 7, 0);
  S('kerb', 65, 17.7, 65, 0.3, 0, { per: false });
  const BH = cfg.heavy ? 112 : 72; S('fence', -1, BH / 2, 1, BH / 2 + 2, 0); S('fence', 131, BH / 2, 1, BH / 2 + 2, 0); S('fence', 65, BH + 1, 70, 1, 0);
  S('hedge', 55.5, 29.4, 45, 0.6, 0); S('hedge', 55.5, 68.7, 45, 1.3, 0);
  S('hedge', 119.5, 17.7, 8.5, 0.4, 0, { per: false });
  if (cfg.heavy) S('hedge', 55.5, 110.4, 45, 1.3, 0);
  w.stations.push({ id: 'T', name: 'Terminal', cx: 6, cy: 15.6, hl: 2.6, hw: 1.3, door: [9.6, 15.9], terminal: true });
  const nW = Math.floor((LOTX1 - LOTX0) / cfg.slotW), lastX = LOTX0 + nW * cfg.slotW;
  w.stations.push({ id: 'P1', name: 'P-West', cx: LOTX0 + 2.6, cy: 48.8, hl: 2.0, hw: 2.0, door: [LOTX0 + 2.6, 45.9] });
  w.stations.push({ id: 'P2', name: 'P-Ost', cx: lastX - 2.6, cy: 48.8, hl: 2.0, hw: 2.0, door: [lastX - 2.6, 45.9] });
  w.stations.push({ id: 'P3', name: 'P-Gespann', cx: 120, cy: 60.6, hl: 2.4, hw: 1.5, door: [120, 58.0] });
  const hW = cfg.heavyW || 4.4, nH = Math.floor((LOTX1 - LOTX0) / hW), lastH = LOTX0 + nH * hW;
  if (cfg.heavy) {
    w.stations.push({ id: 'P4', name: 'P-Hof West', cx: LOTX0 + 3.4, cy: 90.6, hl: 2.2, hw: 1.6, door: [LOTX0 + 3.4, 87.7] });
    w.stations.push({ id: 'P5', name: 'P-Hof Ost', cx: lastH - 3.4, cy: 90.6, hl: 2.2, hw: 1.6, door: [lastH - 3.4, 87.7] });
  }
  for (const st of w.stations) S('kiosk', st.cx, st.cy, st.hl, st.hw, 0, { st: st.id });
  // Parkfelder
  const slots = w.slots;
  for (const key of ['R1', 'R2', 'R3', 'R4']) {
    const R = ROWS[key];
    for (let i = 0; i < nW; i++) {
      const cx = LOTX0 + cfg.slotW * (i + 0.5);
      if ((key === 'R2' || key === 'R3') && (cx < LOTX0 + 6.4 || cx > lastX - 6.4)) continue;
      slots.push({ id: R.ch + String(i + 1).padStart(2, '0'), grp: key, cx, cy: R.y0 + DEPTH / 2, hl: DEPTH / 2, hw: cfg.slotW / 2 - 0.06, ang: PI / 2, dir: R.dir, idx: i, W: cfg.slotW });
    }
  }
  const nP = Math.floor((LOTX1 - 30) / cfg.parLen);
  for (let i = 0; i < nP; i++) slots.push({ id: 'P' + String(i + 1).padStart(2, '0'), grp: 'P', cx: 30 + cfg.parLen * (i + 0.5), cy: 27.3, hl: cfg.parLen / 2 - 0.05, hw: 1.3, ang: 0, idx: i, W: 2.6 });
  const gW = cfg.gespW || 3.6, nG = Math.min(8, Math.floor(28 / gW));
  for (let i = 0; i < nG; i++) slots.push({ id: 'G' + String(i + 1).padStart(2, '0'), grp: 'G', cx: 119.4, cy: 27 + gW * (i + 0.5), hl: 7.4, hw: gW / 2 - 0.06, ang: 0, idx: i, W: gW });
  if (cfg.heavy) {
    for (let i = 0; i < nH; i++) {
      const cx = LOTX0 + hW * (i + 0.5);
      if (cx < LOTX0 + 7 || cx > lastH - 7) continue;
      slots.push({ id: 'H' + String(i + 1).padStart(2, '0'), grp: 'H', cx, cy: YARD_Y0 + YARD_D / 2, hl: YARD_D / 2, hw: hW / 2 - 0.06, ang: PI / 2, dir: -1, idx: i, W: hW });
    }
  }
  // Aufträge
  const used = new Set(), jobs = [];
  cfg.jobs.forEach(j => {
    const spec = { car: j.car, tr: j.tr || null };
    const cand = slots.filter(s => s.grp === j.g && !used.has(s.id));
    const pick = cand[Math.floor(rng() * cand.length)];
    used.add(pick.id);
    const dist = Math.hypot(pick.cx - DROP.x, pick.cy - DROP.y), big = CARS[spec.car].L > 7;
    const par = Math.round(30 + dist / (big ? 2.3 : 3.0) + (spec.tr ? 35 : 10) + (big ? 25 : 0) + (j.g === 'P' ? 10 : 0));
    jobs.push({ spec, color: COLORS[Math.floor(rng() * COLORS.length)], slot: pick, par, name: NAMES[Math.floor(rng() * NAMES.length)], dest: DEST[Math.floor(rng() * DEST.length)] });
  });
  w.jobs = jobs;
  const forced = new Set();
  for (const j of jobs) {
    const s = j.slot;
    for (const d of [-1, 1]) if (rng() < cfg.nb) {
      const nb = slots.find(t => t.grp === s.grp && t.idx === s.idx + d);
      if (nb && !used.has(nb.id)) forced.add(nb.id);
    }
  }
  // Geparkte Fahrzeuge
  const pool = ['klein', 'klein', 'limo', 'limo', 'suv', 'suv', 'van', 'pickup'];
  for (const s of slots) {
    if (used.has(s.id)) continue;
    if (!(forced.has(s.id) || rng() < cfg.dens * (s.grp === 'G' ? 0.9 : s.grp === 'H' ? 0.75 : 1))) continue;
    const adj = jobs.some(j => j.slot.grp === s.grp && Math.abs(j.slot.idx - s.idx) === 1);
    if (s.grp === 'G' || s.grp === 'H') {
      const spec0 = (s.grp === 'G' ? G_POOL : H_POOL)[Math.floor(rng() * (s.grp === 'G' ? G_POOL.length : H_POOL.length))], spec = { car: spec0.car, tr: spec0.tr };
      const st0 = placeCombo(s, spec, rng, rng() < 0.5), color = COLORS[Math.floor(rng() * COLORS.length)];
      const cb = carBody(st0, spec);
      S('pcar', cb.cx, cb.cy, cb.hl, cb.hw, st0.th, { spec, color, ptype: 'car' });
      if (spec.tr) { const tb = trBody(st0, spec); S('ptr', tb.cx, tb.cy, tb.hl, tb.hw, st0.th, { spec, color: spec.tr === 'auflieger' || spec.tr === 'lkwanh' ? color : '#e9ecef', ptype: 'tr', tr: spec.tr }); }
      continue;
    }
    let spec = { car: pool[Math.floor(rng() * pool.length)], tr: null };
    if (s.grp === 'P' && CARS[spec.car].L > 4.8) spec.car = 'limo';
    const nose = (s.grp === 'P') ? (rng() < 0.5 ? 1 : -1) : (rng() < 0.6 ? (s.dir > 0 ? -1 : 1) : (s.dir > 0 ? 1 : -1));
    const p = placeCar(s, spec, rng, adj ? 0.3 : 1, nose);
    const cb = carBody(p, spec);
    S('pcar', cb.cx, cb.cy, cb.hl, cb.hw, p.th, { spec, color: COLORS[Math.floor(rng() * COLORS.length)], ptype: 'car' });
  }
  for (let i = 0; i < cfg.bumps; i++) {
    const bx = 28 + i * 40 + rng() * 6, by = i % 2 ? 58.0 : 39.4;
    w.bumps.push({ cx: bx, cy: by, hl: 0.7, hw: 3.4 });
  }
  // Kleine Hindernisse in Fahrgassen
  const bands = [{ y0: 36.8, y1: 42.0, x0: 14, x1: 98 }, { y0: 55.6, y1: 60.4, x0: 14, x1: 98 }, { y0: 19.2, y1: 24.8, x0: 34, x1: 108 }, { y0: 20, y1: cfg.heavy ? 104 : 66, x0: 1.5, x1: 8.5 }];
  if (cfg.heavy) bands.push({ y0: 72, y1: 86, x0: 14, x1: 98 }, { y0: 72, y1: 86, x0: 14, x1: 98 });
  const placed = [], total = cfg.cones + cfg.trolleys;
  let guard = 0;
  while (placed.length < total && guard++ < 500) {
    const b = bands[Math.floor(rng() * bands.length)];
    const x = b.x0 + rng() * (b.x1 - b.x0), y = b.y0 + rng() * (b.y1 - b.y0);
    if (placed.some(p => Math.hypot(p[0] - x, p[1] - y) < 4.5)) continue;
    if (Math.hypot(x - DROP.x, y - DROP.y) < 8) continue;
    if (y > 19 && y < 24.4 && x < DROP.x + 9) continue;     // Platz für lange Gespanne am Übergabepunkt
    if (w.stations.some(st => Math.hypot(st.cx - x, st.cy - y) < 5)) continue;
    if (w.bumps.some(bp => Math.abs(bp.cx - x) < 2.5)) continue;
    placed.push([x, y]);
    if (placed.length > cfg.cones) S('trolley', x, y, 0.5, 0.3, rng() * PI, {});
    else S(rng() < 0.7 ? 'cone' : 'bollard', x, y, 0.22, 0.22, 0, {});
  }
  jobs.forEach((j, n) => {
    if (n % 2 === 0 || idx < 1) return;
    const s = j.slot; if (s.grp === 'G' || s.grp === 'H') return;
    const out = s.grp === 'P' ? [0, s.cy > 24 ? -2.3 : 2.3] : [0, s.dir > 0 ? s.hl + 1.6 : -(s.hl + 1.6)];
    const ox = s.cx + (s.grp === 'P' ? s.hl + 1.2 : 0), oy = s.cy + out[1] + (s.grp === 'P' ? -1.0 : 0);
    if (!queryNear(w, ox, oy, 2, o => Math.hypot(o.cx - ox, o.cy - oy) < o.r + 0.8)) S('cone', ox, oy, 0.22, 0.22, 0, {});
  });
  // Fußgänger, die Fahrgassen queren
  w.walkers = [];
  const cross = [{ y0: 36.2, y1: 42.6 }, { y0: 55.0, y1: 60.8 }, { y0: 18.6, y1: 25.4 }];
  if (cfg.heavy) cross.push({ y0: 70.6, y1: 87.2 });
  for (let i = 0; i < (cfg.walkers || 0); i++) {
    const c = cross[i % cross.length]; let x = 24 + rng() * 66;
    if (c.y0 < 20 && Math.abs(x - DROP.x) < 10) x += 24;
    w.walkers.push({ x, y0: c.y0, y1: c.y1, sp: 1.0 + rng() * 0.5, dwell: 1.2 + rng() * 2, phase: rng() * 20, color: COLORS[Math.floor(rng() * COLORS.length)] });
  }
  return w;
}

const api = { CARS, TRAILERS, COLORS, SHIFTS, DROP, CUSTOMER, WORLD_W, WORLD_H, V_FWD, V_REV,
  clamp, mulberry32, angDiff, mkObb, obbOverlap, obbDist, corners, circleVsObb,
  newState, carBody, trBody, hitchPos, comboLength, hitchDist, trailerLt,
  newWorld, addStatic, removeStatic, queryNear, bodyHits, bumpAt, nearestDist,
  stepVehicle, advance, checkPark, resolveCircle, circleFree, buildShift, placeCar, walkerPos, walkerHit, PARK_ANG, YARD_Y0 };
root.ValetCore = api;
if (typeof module !== 'undefined') module.exports = api;
})(typeof window !== 'undefined' ? window : globalThis);
