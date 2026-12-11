// Bully – KI für Feldspieler und Torhüter. Setzt nur Eingaben (input/gv/face)
// und löst Aktionen über die Match-Methoden aus – genau wie der Mensch.
import { RINK, PHYS } from './config.js';
import { clamp, rand, randn, clampInRink } from './sim.js';

const { GOAL_X, BLUE } = RINK;
const hyp = Math.hypot;
const dist = (a, b) => hyp(a.x - b.x, a.z - b.z);

function steer(s, tx, tz, sprint = false, arrive = 2.5) {
  const t = clampInRink({ x: tx, z: tz }, 1.2);
  const dx = t.x - s.pos.x, dz = t.z - s.pos.z, d = hyp(dx, dz);
  if (d < 0.25) { s.input.mx = 0; s.input.mz = 0; s.input.sprint = false; return d; }
  const m = Math.min(1, d / arrive);
  s.input.mx = dx / d * m; s.input.mz = dz / d * m;
  s.input.sprint = sprint && s.stamina > 0.25 && d > 4;
  return d;
}

function faceTo(s, x, z) { s.ai.face = Math.atan2(z - s.pos.z, x - s.pos.x); }

// Abstand eines Punktes zur Strecke a→b
function segDist(p, a, b) {
  const vx = b.x - a.x, vz = b.z - a.z, l2 = vx * vx + vz * vz || 1;
  const t = clamp(((p.x - a.x) * vx + (p.z - a.z) * vz) / l2, 0, 1);
  return hyp(a.x + vx * t - p.x, a.z + vz * t - p.z);
}

function nearestOpp(m, s) {
  let best = null, bd = 1e9;
  for (const o of m.skaters) {
    if (o.team === s.team || o.isG || o.stun > 0) continue;
    const d = dist(o.pos, s.pos);
    if (d < bd) { bd = d; best = o; }
  }
  return { o: best, d: bd };
}

function laneOpen(m, s, to) {
  let open = 99;
  for (const o of m.skaters) {
    if (o.team === s.team || o.isG) continue;
    open = Math.min(open, segDist(o.pos, s.pos, to.pos));
  }
  return open;
}

function bestPass(m, s) {
  const P = m.puck;
  let best = null, bs = -1.5;
  for (const t of m.skaters) {
    if (t.team !== s.team || t === s || t.isG || t.stun > 0) continue;
    const d = dist(t.pos, s.pos);
    if (d < 3 || d > 26) continue;
    if (m.o.offside && P.pos.x * s.dir < BLUE && t.pos.x * s.dir > BLUE + 0.3) continue;
    const open = laneOpen(m, s, t);
    if (open < 1.1) continue;
    const no = nearestOpp(m, t).d;
    const sc = (t.pos.x - s.pos.x) * s.dir * 0.15 + Math.min(open, 4) * 0.6 + Math.min(no, 6) * 0.4 - d * 0.04
      + (t.human && t.callPass > 0 ? 4 : t.human ? 0.4 : 0);
    if (sc > bs) { bs = sc; best = t; }
  }
  return best;
}

function aiShoot(m, s) {
  const D = m.D, g = m.goalieOf(1 - s.team);
  const gx = s.dir * GOAL_X;
  let tz = g.pos.z > 0.08 ? -0.62 : g.pos.z < -0.08 ? 0.62 : (Math.random() < 0.5 ? -0.62 : 0.62);
  let ty = Math.random() < 0.45 ? rand(0.05, 0.25) : rand(0.55, 1.05);
  tz += randn() * D.shotErr * 0.7;
  ty = Math.max(0.03, ty + randn() * D.shotErr * 0.35);
  const dGoal = hyp(gx - s.pos.x, s.pos.z);
  const speed = dGoal < 6 ? rand(17, 24) : rand(23, 32);
  m.shootAt(s, gx, ty, tz, speed);
}

// Rollen der Verteidiger: wer greift den Puckführer an, wer deckt wen
function assign(m, t) {
  const P = m.puck, res = new Map();
  const own = m.skaters.filter((s) => s.team === t && !s.isG && s.stun <= 0);
  if (P.owner && P.owner.team !== t && !P.owner.isG) {
    const c = P.owner;
    let pr = null, pd = 1e9;
    for (const s of own) { const d = dist(s.pos, c.pos); if (d < pd) { pd = d; pr = s; } }
    if (pr) res.set(pr, { type: 'press', o: c });
    const opps = m.skaters.filter((o) => o.team !== t && !o.isG && o !== c);
    const free = own.filter((s) => s !== pr && !s.human);
    for (const o of opps) {
      let bs = null, bd = 1e9;
      for (const s of free) { if (res.has(s)) continue; const d = dist(s.pos, o.pos); if (d < bd) { bd = d; bs = s; } }
      if (bs) res.set(bs, { type: 'mark', o });
    }
  } else if (!P.owner) {
    let ch = null, cd = 1e9, hd = 1e9;
    for (const s of own) {
      const d = dist(s.pos, P.pos);
      if (s.human) { hd = d; continue; }
      if (d < cd) { cd = d; ch = s; }
    }
    if (ch && !(hd + 2.5 < cd)) res.set(ch, { type: 'chase' });
  }
  return res;
}

export function updateAI(m, dt) {
  const A = [assign(m, 0), assign(m, 1)];
  for (const s of m.skaters) {
    if (s.human) continue;
    s.ai.t -= dt;
    if (s.isG) goalieAI(m, s, dt);
    else if (s.stun <= 0) skaterAI(m, s, dt, A[s.team].get(s));
    else { s.input.mx = 0; s.input.mz = 0; }
  }
}

// Abseits vermeiden: nicht vor dem Puck in die Angriffszone laufen
function offsideX(m, s, tx) {
  if (!m.o.offside || m.puck.pos.x * s.dir >= BLUE) return tx;
  return s.dir * Math.min(tx * s.dir, BLUE - 1);
}

function skaterAI(m, s, dt, role) {
  const P = m.puck, D = m.D, dir = s.dir;
  const c = P.owner;
  const oppGX = dir * GOAL_X, ownGX = -dir * GOAL_X;
  s.ai.face = null;

  // 1) Ich habe den Puck
  if (c === s) {
    const lx = s.pos.x * dir;
    const dGoal = hyp(oppGX - s.pos.x, s.pos.z);
    const press = nearestOpp(m, s);
    if (s.ai.t <= 0) {
      s.ai.t = D.decide * rand(0.7, 1.3);
      const angleOK = lx < GOAL_X - 0.8 && Math.abs(s.pos.z) < (GOAL_X - lx) * 1.2 + 0.8;
      const pShoot = !angleOK ? 0 : dGoal < 5 ? 0.75 : dGoal < 9 ? 0.42 : dGoal < 14 ? 0.16 : dGoal < 19 ? 0.03 : 0;
      if (Math.random() < pShoot) { aiShoot(m, s); return; }
      const caller = m.skaters.find((t) => t.team === s.team && t.human && t.callPass > 0);
      if (caller && laneOpen(m, s, caller) > 0.9 && Math.random() < 0.85) { m.passTo(s, caller, D.passErr); return; }
      if ((press.d < 2.6 && Math.random() < 0.55) || Math.random() < 0.1) {
        const to = bestPass(m, s);
        if (to) { m.passTo(s, to, D.passErr); return; }
      }
    }
    let tx = dir * (GOAL_X - 6), tz = s.pos.z * 0.6;
    if (lx > GOAL_X - 8) { tx = dir * (GOAL_X - 3.5); tz = (s.pos.z >= 0 ? 1 : -1) * 2.2; }
    if (lx > GOAL_X - 1.2) { tx = dir * (GOAL_X - 5); tz = (s.pos.z >= 0 ? 1 : -1) * 3; }
    // Gegnern ausweichen
    const fx = (tx - s.pos.x), fz = (tz - s.pos.z), fl = hyp(fx, fz) || 1;
    const ux = fx / fl, uz = fz / fl;
    let side = 0;
    for (const o of m.skaters) {
      if (o.team === s.team) continue;
      const rx = o.pos.x - s.pos.x, rz = o.pos.z - s.pos.z;
      const ahead = rx * ux + rz * uz, lat = -rx * uz + rz * ux;
      if (ahead > -0.3 && ahead < 5 && Math.abs(lat) < 2.4) side -= (lat >= 0 ? 1 : -1) * (2.4 - Math.abs(lat)) * (1 - ahead / 6);
    }
    const ax = s.pos.x + ux * 4 - uz * side * 1.4, az = s.pos.z + uz * 4 + ux * side * 1.4;
    steer(s, ax, az, press.d > 3 && press.d < 9, 1);
    return;
  }

  // 2) Mitspieler hat den Puck
  if (c && c.team === s.team) {
    const ai = m.skaters.filter((t) => t.team === s.team && !t.isG && t !== c && !t.human);
    const k = ai.indexOf(s);
    let tx, tz;
    if (c.isG) {
      tx = -dir * (GOAL_X - 9) + dir * k * 7; tz = k === 0 ? 7 : k === 1 ? -7 : 0;
    } else if (k === 0) { tx = c.pos.x + dir * 6; tz = c.pos.z > 0 ? -5 : 5; }
    else if (k === 1) { tx = c.pos.x - dir * 5; tz = -c.pos.z * 0.4; }
    else { tx = c.pos.x + dir * 3; tz = c.pos.z > 0 ? 3 : -3; }
    tx = dir * clamp(tx * dir, -GOAL_X + 4, GOAL_X - 2.5);
    tx = offsideX(m, s, tx);
    steer(s, tx, tz, dist(s.pos, { x: tx, z: tz }) > 8);
    faceTo(s, c.pos.x, c.pos.z);
    if (s.speed() > 3) s.ai.face = null;
    return;
  }

  // 3) Gegner hat den Puck
  if (c && c.team !== s.team) {
    if (c.isG) {
      const k = s.idx;
      steer(s, ownGX + dir * (10 + k * 5), (k - 1) * 5);
      return;
    }
    if (role && role.type === 'press') {
      const gx = ownGX - c.pos.x, gz = -c.pos.z, gl = hyp(gx, gz) || 1;
      const d = dist(s.pos, c.pos), dp = dist(s.pos, P.pos);
      let tx = c.pos.x + gx / gl * 0.9 + c.vel.x * 0.25, tz = c.pos.z + gz / gl * 0.9 + c.vel.z * 0.25;
      if (d < 2.5) { tx = P.pos.x + gx / gl * 0.4; tz = P.pos.z + gz / gl * 0.4; }
      steer(s, tx, tz, d > 3, 1.2);
      if (dp < 4.5) faceTo(s, P.pos.x, P.pos.z);
      if (dp < 2.2 && s.pokeCD <= 0 && Math.random() < dt * 4) m.poke(s);
      else if (D.check > 0 && d < 3.2 && d > 1 && s.checkCD <= 0 && Math.random() < dt * D.check * 1.4) { faceTo(s, c.pos.x, c.pos.z); s.face = s.ai.face; m.check(s); }
      return;
    }
    if (role && role.type === 'mark') {
      const o = role.o;
      const gx = ownGX - o.pos.x, gz = -o.pos.z, gl = hyp(gx, gz) || 1;
      steer(s, o.pos.x + gx / gl * 1.8, o.pos.z + gz / gl * 1.8, dist(s.pos, o.pos) > 7);
      return;
    }
    steer(s, ownGX + dir * 6, c.pos.z * 0.3);
    return;
  }

  // 4) Freier Puck
  if (role && role.type === 'chase') {
    const d = dist(s.pos, P.pos);
    const t = Math.min(0.7, d / 9);
    const tx = P.pos.x + P.vel.x * t, tz = P.pos.z + P.vel.z * t;
    // Schläger ist vorne rechts: Körper leicht daneben ansteuern
    const f = s.fwd();
    steer(s, tx - f.x * 0.8 + f.z * 0.25, tz - f.z * 0.8 - f.x * 0.25, d > 3, 0.6);
    if (d < 3) faceTo(s, P.pos.x, P.pos.z);
    return;
  }
  const mine = P.lastTouch && P.lastTouch.team === s.team;
  const k = s.idx;
  const tx = clamp(P.pos.x - dir * (mine ? 2 : 6), -GOAL_X + 3, GOAL_X - 3);
  const tz = clamp(P.pos.z * 0.3 + (k === 0 ? 0 : k === 1 ? -5 : 5), -10, 10);
  steer(s, offsideX(m, s, tx), tz);
}

function goalieAI(m, s, dt) {
  const P = m.puck, D = m.D, side = -s.dir;
  if (P.owner === s) {
    s.gv = { x: 0, z: 0 }; s.butterfly = false;
    s.holdT += dt;
    s.ai.face = side > 0 ? Math.PI : 0;
    if (s.holdT > 1.1) m.goaliePass(s);
    return;
  }
  const front = GOAL_X - P.pos.x * side;
  let tz, depth;
  if (front < 0.2) { tz = (P.pos.z >= 0 ? 1 : -1) * 0.75; depth = 0.35; }
  else {
    const n = hyp(front, P.pos.z) || 1;
    const dd = clamp(0.45 + front * 0.045, 0.45, 1.3);
    tz = P.pos.z / n * dd; depth = front / n * dd;
    depth = Math.max(depth, 0.35);
  }
  s.butterfly = false;
  const sp = hyp(P.vel.x, P.vel.z);
  const toward = P.vel.x * side;
  const shooterOpp = P.lastTouch && P.lastTouch.team !== s.team;
  if (!P.owner && sp > 7 && toward > 3 && shooterOpp) {
    s.ai.readT += dt;
    if (s.ai.readT > D.goalieDelay) {
      const gl = s.pos.x * side;
      const tt = (gl - P.pos.x * side) / toward;
      if (tt > 0 && tt < 1.6) {
        const zp = P.pos.z + P.vel.z * tt;
        const yp = Math.max(0, P.pos.y + P.vel.y * tt - 0.5 * 9.81 * tt * tt);
        tz = clamp(zp, -1.3, 1.3);
        depth = GOAL_X - gl;
        s.butterfly = yp < 0.42;
        if (Math.abs(zp - s.pos.z) > 0.9 && tt < 0.32 && s.diveT <= 0 && Math.random() < 0.5) {
          s.diveT = 0.55; s.diveDir = zp > s.pos.z ? 1 : -1;
        }
      }
    }
  } else {
    s.ai.readT = 0;
    if (!P.owner && front < 3.5 && Math.abs(P.pos.z) < 2.5) s.butterfly = true;
  }
  const tx = side * (GOAL_X - depth);
  const dx = tx - s.pos.x, dz = tz - s.pos.z, d = hyp(dx, dz);
  const v = Math.min(D.goalieSpeed, d * 9);
  s.gv = d > 1e-3 ? { x: dx / d * v, z: dz / d * v } : { x: 0, z: 0 };
  s.ai.face = Math.atan2(P.pos.z - s.pos.z, P.pos.x - s.pos.x);
  void PHYS;
}
