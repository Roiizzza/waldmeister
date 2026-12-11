// Bully – Spielsimulation ohne Grafik. Läuft im Browser und headless (node).
// Für den Godot-Port: Skater ≈ CharacterBody3D, Puck ≈ eigener Integrator,
// Match ≈ Autoload/GameState mit Phasen-Statemaschine.
import { RINK, DOTS, PHYS, DIFF } from './config.js';

const { L, W, R, GOAL_X, GOAL_HW, GOAL_H, GOAL_D, BLUE } = RINK;
export const rand = (a, b) => a + Math.random() * (b - a);
export const randn = () => (Math.random() + Math.random() + Math.random() - 1.5) * 1.15;
export const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
const hyp = Math.hypot;
const sgn = (v) => (v < 0 ? -1 : 1);

// Kontakt eines Kreises (Radius r) mit der Bande. Normale zeigt ins Spielfeld.
export function boardContact(x, z, r) {
  const cx = L - R, cz = W - R;
  const ax = Math.abs(x), az = Math.abs(z);
  if (ax > cx && az > cz) {
    const dx = ax - cx, dz = az - cz, d = hyp(dx, dz), lim = R - r;
    if (d > lim) return { nx: -sgn(x) * dx / d, nz: -sgn(z) * dz / d, pen: d - lim };
    return null;
  }
  let res = null;
  if (ax > L - r) res = { nx: -sgn(x), nz: 0, pen: ax - (L - r) };
  if (az > W - r) {
    const p = az - (W - r);
    if (!res || p > res.pen) res = { nx: 0, nz: -sgn(z), pen: p };
  }
  return res;
}

export function clampInRink(p, margin) {
  for (let i = 0; i < 3; i++) {
    const c = boardContact(p.x, p.z, margin);
    if (!c) break;
    p.x += c.nx * c.pen; p.z += c.nz * c.pen;
  }
  return p;
}

export class Skater {
  constructor(team, role, idx) {
    this.team = team; this.role = role; this.idx = idx;
    this.dir = team === 0 ? 1 : -1;
    this.num = [19, 7, 88, 31, 12, 44, 9, 35][team * 4 + idx];
    this.pos = { x: 0, z: 0 }; this.vel = { x: 0, z: 0 };
    this.face = 0; this.human = false;
    this.input = { mx: 0, mz: 0, sprint: false };
    this.gv = { x: 0, z: 0 };
    this.stun = 0; this.pickupCD = 0; this.stamina = 1;
    this.checkT = 0; this.checkCD = 0;
    this.pokeT = 0; this.pokeCD = 0; this.pokeDone = false;
    this.butterfly = false; this.diveT = 0; this.diveDir = 0; this.holdT = 0;
    this.callPass = 0; this.stride = 0;
    this.ai = { t: Math.random() * 0.3, readT: 0 };
  }
  get isG() { return this.role === 'G'; }
  speed() { return hyp(this.vel.x, this.vel.z); }
  fwd() { return { x: Math.cos(this.face), z: Math.sin(this.face) }; }
  blade() {
    const reach = this.isG ? 0.55 : this.pokeT > 0 ? PHYS.pokeReach : PHYS.bladeDist + (this.human ? 0.15 : 0);
    const c = Math.cos(this.face), s = Math.sin(this.face), side = this.isG ? 0 : PHYS.bladeSide * (this.human ? 0.7 : 1);
    return { x: this.pos.x + c * reach - s * side, z: this.pos.z + s * reach + c * side };
  }
}

class Puck {
  constructor() {
    this.pos = { x: 0, y: 0, z: 0 }; this.vel = { x: 0, y: 0, z: 0 };
    this.owner = null; this.lastTouch = null; this.intended = null; this.intendedT = 0; this.inNet = 0;
  }
}

export const T_DROP = 1.6;

export class Match {
  // opts: Einstellungen aus DEFAULTS + human (bool)
  constructor(opts) {
    this.o = opts;
    this.D = DIFF[opts.difficulty] || DIFF.normal;
    this.skaters = [];
    const roles = ['C', 'LW', 'RW', 'G'];
    for (const t of [0, 1]) roles.forEach((r, i) => this.skaters.push(new Skater(t, r, i)));
    this.humanSk = null;
    if (opts.human) {
      this.humanSk = this.skaters.find((s) => s.team === 0 && (opts.role === 'goalie' ? s.isG : s.role === 'C'));
      this.humanSk.human = true;
    }
    this.puck = new Puck();
    this.score = [0, 0];
    this.shots = [0, 0];
    this.period = 1; this.ot = false; this.nextOT = false;
    this.clock = opts.periodMin * 60;
    this.events = [];
    this.icingCand = null;
    this.lastGoal = null;
    this.faceoff(0, 0);
  }

  emit(type, data = {}) { this.events.push({ type, ...data }); }
  goalieOf(t) { return this.skaters[t * 4 + 3]; }
  mates(s) { return this.skaters.filter((o) => o.team === s.team && o !== s); }
  opps(s) { return this.skaters.filter((o) => o.team !== s.team); }

  // ---------- Bully ----------
  faceoff(fx, fz) {
    this.phase = 'faceoff'; this.phaseT = 0;
    this.fo = { x: fx, z: fz, pressed: -1 };
    const P = this.puck;
    P.owner = null; P.inNet = 0; P.lastTouch = null; P.intended = null;
    P.pos = { x: fx, y: 0.9, z: fz }; P.vel = { x: 0, y: 0, z: 0 };
    this.prevPX = fx; this.icingCand = null;
    for (const s of this.skaters) {
      s.vel = { x: 0, z: 0 }; s.stun = 0; s.pokeT = 0; s.checkT = 0; s.butterfly = false;
      s.holdT = 0; s.diveT = 0; s.pickupCD = 0; s.gv = { x: 0, z: 0 };
      const d = s.dir;
      if (s.isG) { s.pos = { x: -d * (GOAL_X - 0.7), z: 0 }; s.face = d > 0 ? 0 : Math.PI; continue; }
      if (s.role === 'C') s.pos = { x: fx - d * 1.3, z: fz };
      else s.pos = { x: fx - d * 2.8, z: fz + (s.role === 'LW' ? -3.8 : 3.8) * d };
      clampInRink(s.pos, 1.2);
      s.face = Math.atan2(fz - s.pos.z, fx - s.pos.x);
    }
    this.emit('faceoff', { x: fx, z: fz });
  }

  faceoffPress() {
    if (this.phase === 'faceoff' && this.fo.pressed < 0) this.fo.pressed = this.phaseT;
  }

  dropPuck() {
    const P = this.puck;
    const hc = this.humanSk && this.humanSk.role === 'C';
    let p0 = 0.5;
    if (hc) {
      const d = this.fo.pressed < 0 ? 9 : this.fo.pressed - T_DROP;
      p0 = d > -0.12 && d < 0.32 ? 0.82 : d < -0.12 ? 0.18 : 0.3;
    } else if (this.humanSk) {
      p0 = { leicht: 0.58, normal: 0.5, schwer: 0.42 }[this.o.difficulty] || 0.5;
    }
    const win = Math.random() < p0 ? 0 : 1;
    const d = win === 0 ? 1 : -1;
    P.pos.y = 0;
    P.vel = { x: -d * rand(3.4, 4.6), y: 0, z: rand(-2.2, 2.2) };
    for (const s of this.skaters) if (s.role === 'C') s.pickupCD = 0.3;
    P.lastTouch = this.skaters[win * 4];
    this.phase = 'live'; this.phaseT = 0;
    this.emit('drop', { win });
  }

  // ---------- Hauptschritt ----------
  step(dt) {
    this.phaseT += dt;
    const P = this.puck;
    if (this.phase === 'faceoff') {
      if (this.phaseT > 1.1) P.pos.y = 0.9 * Math.max(0, 1 - (this.phaseT - 1.1) / (T_DROP - 1.1)) ** 2;
      if (this.phaseT >= T_DROP) this.dropPuck();
      return;
    }
    if (this.phase === 'break' || this.phase === 'end') return;

    if (this.phase === 'live') {
      this.clock -= dt;
      if (this.clock <= 0) { this.clock = 0; this.endPeriod(); return; }
    } else {
      for (const s of this.skaters) if (!s.human || this.phase !== 'live') { s.input.mx = 0; s.input.mz = 0; s.gv = { x: 0, z: 0 }; }
    }

    this.updateSkaters(dt);
    this.updatePuck(dt);
    if (this.phase === 'live') this.rules(dt);

    if (this.phase === 'goal' && this.phaseT > 3.2) {
      if (this.ot) this.finish(); else this.faceoff(0, 0);
    } else if (this.phase === 'stop' && this.phaseT > 1.8) {
      this.faceoff(this.nextFO.x, this.nextFO.z);
    }
  }

  endPeriod() {
    this.emit('whistle', { reason: this.ot ? 'Ende der Verlängerung' : 'Drittelende' });
    const tie = this.score[0] === this.score[1];
    if (this.ot) return this.finish();
    if (this.period < this.o.periods) { this.phase = 'break'; this.nextOT = false; }
    else if (tie && this.o.overtime === 'sd') { this.phase = 'break'; this.nextOT = true; }
    else return this.finish();
    this.emit('break', { ot: this.nextOT });
  }

  resume() {
    if (this.phase !== 'break') return;
    if (this.nextOT) this.ot = true; else this.period++;
    this.clock = this.o.periodMin * 60;
    this.faceoff(0, 0);
  }

  finish() {
    this.phase = 'end'; this.phaseT = 0;
    this.emit('end', { score: this.score.slice() });
  }

  // ---------- Aktionen ----------
  touch(s) {
    const P = this.puck;
    P.lastTouch = s; P.intended = null;
    this.icingCand = null;
  }

  markRelease(s) {
    const P = this.puck;
    this.icingCand = this.o.icing && P.pos.x * s.dir < 0 ? { team: s.team } : null;
  }

  shootAt(s, tx, ty, tz, speed) {
    const P = this.puck;
    if (P.owner !== s) return false;
    const dx = tx - P.pos.x, dz = tz - P.pos.z, d = Math.max(0.5, hyp(dx, dz));
    const t = d / speed;
    const vy = clamp((ty - 0.03 + 0.5 * PHYS.grav * t * t) / t, 0, 14);
    P.owner = null; P.pos.y = 0.03;
    P.vel = { x: dx / d * speed, y: vy, z: dz / d * speed };
    s.pickupCD = 0.45; P.lastTouch = s; P.intended = null;
    this.markRelease(s);
    this.emit('shot', { v: speed, team: s.team, s });
    return true;
  }

  passTo(s, to, err = 0) {
    const P = this.puck;
    if (P.owner !== s || !to) return false;
    const d0 = hyp(to.pos.x - P.pos.x, to.pos.z - P.pos.z);
    const speed = clamp(d0 * 1.25 + 7, 9, 23);
    const t = d0 / speed;
    // Zielpunkt: Schläger des Mitspielers, vorausberechnet
    const b = to.blade();
    const tx = b.x + to.vel.x * t * 0.9, tz = b.z + to.vel.z * t * 0.9;
    let a = Math.atan2(tz - P.pos.z, tx - P.pos.x) + randn() * err * 0.07;
    P.owner = null; P.pos.y = 0.02;
    P.vel = { x: Math.cos(a) * speed, y: 0, z: Math.sin(a) * speed };
    P.intended = to; P.intendedT = 1.8; P.lastTouch = s;
    s.pickupCD = 0.4;
    if (s.isG) s.holdT = 0;
    this.markRelease(s);
    this.emit('pass', { v: speed, s });
    return true;
  }

  passDir(s, angle, speed) {
    const P = this.puck;
    if (P.owner !== s) return false;
    P.owner = null; P.pos.y = 0.02;
    P.vel = { x: Math.cos(angle) * speed, y: 0, z: Math.sin(angle) * speed };
    P.lastTouch = s; P.intended = null; s.pickupCD = 0.4;
    this.markRelease(s);
    this.emit('pass', { v: speed, s });
    return true;
  }

  poke(s) {
    if (s.pokeCD > 0 || s.stun > 0 || s.isG) return;
    s.pokeT = 0.28; s.pokeCD = 0.9; s.pokeDone = false;
    this.emit('poke', { s });
  }

  check(s) {
    if (s.checkCD > 0 || s.stun > 0 || s.isG || this.puck.owner === s) return;
    s.checkT = 0.4; s.checkCD = 1.6;
    const f = s.fwd();
    s.vel.x += f.x * 2.2; s.vel.z += f.z * 2.2;
    s.stamina = Math.max(0, s.stamina - 0.12);
    this.emit('checkStart', { s });
  }

  goaliePass(g) {
    const P = this.puck;
    if (P.owner !== g) return;
    let best = null, bs = -1e9;
    for (const m of this.mates(g)) {
      if (m.stun > 0) continue;
      let open = 99;
      for (const o of this.opps(g)) if (!o.isG) open = Math.min(open, hyp(o.pos.x - m.pos.x, o.pos.z - m.pos.z));
      const d = hyp(m.pos.x - g.pos.x, m.pos.z - g.pos.z);
      const sc = Math.min(open, 6) - d * 0.08 + (m.human ? 0.6 : 0);
      if (sc > bs) { bs = sc; best = m; }
    }
    const f = g.fwd();
    P.pos = { x: g.pos.x + f.x * 0.6, y: 0, z: g.pos.z + f.z * 0.6 };
    if (best) this.passTo(g, best, 0.3);
    else this.passDir(g, g.face, 12);
  }

  loosePuck(from, vx, vz) {
    const P = this.puck;
    if (P.owner !== from) return;
    P.owner = null; P.pos.y = 0;
    P.vel = { x: vx, y: 0, z: vz };
    from.pickupCD = 0.7;
  }

  // ---------- Bewegung der Spieler ----------
  updateSkaters(dt) {
    const P = this.puck;
    for (const s of this.skaters) {
      s.pickupCD = Math.max(0, s.pickupCD - dt);
      s.pokeT = Math.max(0, s.pokeT - dt); s.pokeCD = Math.max(0, s.pokeCD - dt);
      s.checkT = Math.max(0, s.checkT - dt); s.checkCD = Math.max(0, s.checkCD - dt);
      s.stun = Math.max(0, s.stun - dt); s.diveT = Math.max(0, s.diveT - dt);
      s.callPass = Math.max(0, s.callPass - dt);

      if (s.isG) { this.moveGoalie(s, dt); continue; }

      const v = s.vel;
      let mx = s.input.mx, mz = s.input.mz;
      const ml = hyp(mx, mz);
      if (ml > 1) { mx /= ml; mz /= ml; }
      const spd = hyp(v.x, v.z);
      const sprinting = s.input.sprint && s.stamina > 0.05 && ml > 0.3;
      let vmax = sprinting ? PHYS.sprintSpeed : PHYS.maxSpeed;
      if (!s.human) vmax *= this.D.speed;
      if (P.owner === s) vmax *= 0.93;
      if (s.checkT > 0) vmax += 2;
      if (sprinting) s.stamina = Math.max(0, s.stamina - dt * 0.2);
      else s.stamina = Math.min(1, s.stamina + dt * (spd < 3 ? 0.16 : 0.09));

      if (s.stun > 0) { mx = 0; mz = 0; }
      const wx = mx * vmax, wz = mz * vmax;
      const dx = wx - v.x, dz = wz - v.z, dl = hyp(dx, dz);
      if (dl > 1e-5) {
        let a;
        if (s.stun > 0) a = 5;
        else if (Math.min(1, hyp(mx, mz)) < 0.08) a = PHYS.glide;
        else if (v.x * mx + v.z * mz < -0.2 * spd) a = PHYS.brake;
        else a = PHYS.accel * (1.15 - 0.45 * Math.min(1, spd / vmax));
        const st = Math.min(dl, a * dt);
        v.x += dx / dl * st; v.z += dz / dl * st;
        if (a === PHYS.brake && spd > 5) this.emit('scrape', { s, v: spd });
      }
      s.pos.x += v.x * dt; s.pos.z += v.z * dt;
      s.stride += spd * dt;

      if (!s.human) {
        // KI dreht sich weich in Richtung Ziel
        let ft = s.ai.face;
        if (ft === undefined || ft === null) ft = spd > 1 ? Math.atan2(v.z, v.x) : s.face;
        let da = ft - s.face;
        while (da > Math.PI) da -= Math.PI * 2;
        while (da < -Math.PI) da += Math.PI * 2;
        s.face += clamp(da, -7 * dt, 7 * dt);
      }

      // Stocheck: Puck abluchsen
      if (s.pokeT > 0 && !s.pokeDone && P.owner && P.owner.team !== s.team && !P.owner.isG) {
        const b = s.blade();
        if (hyp(b.x - P.pos.x, b.z - P.pos.z) < 0.7) {
          s.pokeDone = true;
          const chance = s.human ? 0.72 : this.D.poke;
          if (Math.random() < chance) {
            const o = P.owner, f = s.fwd();
            this.loosePuck(o, f.x * rand(2.5, 5) + o.vel.x * 0.4 + randn(), f.z * rand(2.5, 5) + o.vel.z * 0.4 + randn());
            s.pickupCD = 0.12;
            this.touch(s);
            this.emit('steal', { s });
          }
        }
      }

      // Gerangel: Gegner steht direkt auf dem Puck
      if (P.owner && P.owner.team !== s.team && !P.owner.isG && s.stun <= 0 &&
          hyp(s.pos.x - P.pos.x, s.pos.z - P.pos.z) < 0.6 && Math.random() < dt * 1.5) {
        const o = P.owner;
        this.loosePuck(o, (P.pos.x - o.pos.x) * 2 + randn(), (P.pos.z - o.pos.z) * 2 + randn());
        this.touch(s);
        this.emit('steal', { s });
      }

      this.collideBoards(s, dt);
      this.collideGoals(s);
    }
    this.collideSkaters();
  }

  moveGoalie(s, dt) {
    const side = -s.dir;
    const sp = s.human ? PHYS.goalieSpeed : this.D.goalieSpeed;
    let gx = s.gv.x, gz = s.gv.z;
    const gl = hyp(gx, gz);
    if (gl > sp) { gx = gx / gl * sp; gz = gz / gl * sp; }
    if (s.diveT > 0) { gz = s.diveDir * 5.5 * (s.diveT / 0.55); gx *= 0.3; }
    const k = 1 - Math.exp(-dt * (s.diveT > 0 ? 30 : 16));
    s.vel.x += (gx - s.vel.x) * k; s.vel.z += (gz - s.vel.z) * k;
    s.pos.x += s.vel.x * dt; s.pos.z += s.vel.z * dt;
    s.stride += hyp(s.vel.x, s.vel.z) * dt;
    // Torraum-Grenzen
    let lx = s.pos.x * side;
    const minL = GOAL_X - (s.human ? 6 : 2.6);
    lx = clamp(lx, minL, GOAL_X - 0.25);
    s.pos.x = lx * side;
    s.pos.z = clamp(s.pos.z, s.human ? -4 : -1.7, s.human ? 4 : 1.7);
    if (!s.human && s.ai.face !== undefined) s.face = s.ai.face;
  }

  collideBoards(s, dt) {
    const c = boardContact(s.pos.x, s.pos.z, PHYS.skaterR);
    if (!c) return;
    s.pos.x += c.nx * c.pen; s.pos.z += c.nz * c.pen;
    const vn = s.vel.x * c.nx + s.vel.z * c.nz;
    if (vn < 0) {
      s.vel.x -= vn * c.nx * 1.15; s.vel.z -= vn * c.nz * 1.15;
      if (vn < -4) this.emit('board', { v: -vn * 0.7, x: s.pos.x, z: s.pos.z });
    }
  }

  collideGoals(s) {
    const r = PHYS.skaterR;
    for (const side of [1, -1]) {
      const lx = s.pos.x * side;
      const x0 = GOAL_X - 0.05, x1 = GOAL_X + GOAL_D + 0.1, zh = GOAL_HW + 0.1;
      const cx = clamp(lx, x0, x1), cz = clamp(s.pos.z, -zh, zh);
      const dx = lx - cx, dz = s.pos.z - cz, d = hyp(dx, dz);
      if (d < r) {
        let nx, nz, pen;
        if (d > 1e-4) { nx = dx / d; nz = dz / d; pen = r - d; }
        else { nx = -1; nz = 0; pen = r + (lx - x0); }
        s.pos.x += nx * pen * side; s.pos.z += nz * pen;
        const vlx = s.vel.x * side, vn = vlx * nx + s.vel.z * nz;
        if (vn < 0) { s.vel.x -= vn * nx * side; s.vel.z -= vn * nz; }
      }
    }
  }

  collideSkaters() {
    const S = this.skaters, P = this.puck, r2 = PHYS.skaterR * 2;
    for (let i = 0; i < S.length; i++) for (let j = i + 1; j < S.length; j++) {
      const a = S[i], b = S[j];
      const dx = b.pos.x - a.pos.x, dz = b.pos.z - a.pos.z, d = hyp(dx, dz);
      if (d >= r2 || d < 1e-5) continue;
      const nx = dx / d, nz = dz / d, pen = r2 - d;
      const closing = (a.vel.x - b.vel.x) * nx + (a.vel.z - b.vel.z) * nz;
      if (a.isG || b.isG) {
        const s = a.isG ? b : a, sg = a.isG ? -1 : 1;
        if (a.isG && b.isG) continue;
        s.pos.x += nx * pen * sg; s.pos.z += nz * pen * sg;
        const vn = (s.vel.x * nx + s.vel.z * nz) * sg;
        if (vn < 0) { s.vel.x -= vn * nx * sg; s.vel.z -= vn * nz * sg; }
        continue;
      }
      a.pos.x -= nx * pen / 2; a.pos.z -= nz * pen / 2;
      b.pos.x += nx * pen / 2; b.pos.z += nz * pen / 2;
      if (closing <= 0) continue;
      let hit = null, checker = null;
      if (a.team !== b.team) {
        if (a.checkT > 0 && closing > 2.2 && b.stun <= 0) { checker = a; hit = b; }
        else if (b.checkT > 0 && closing > 2.2 && a.stun <= 0) { checker = b; hit = a; }
      }
      if (hit) {
        const sg = hit === b ? 1 : -1;
        hit.stun = 1.3;
        hit.vel.x += nx * sg * closing * 0.85; hit.vel.z += nz * sg * closing * 0.85;
        checker.vel.x *= 0.45; checker.vel.z *= 0.45;
        checker.checkT = 0;
        if (P.owner === hit) this.loosePuck(hit, hit.vel.x * 0.8 + randn(), hit.vel.z * 0.8 + randn());
        this.emit('check', { s: checker, hit, v: closing });
      } else {
        const imp = closing * 0.5 * 1.1;
        a.vel.x -= nx * imp; a.vel.z -= nz * imp;
        b.vel.x += nx * imp; b.vel.z += nz * imp;
        if (closing > 4) this.emit('bump', { v: closing });
      }
    }
  }

  // ---------- Puck ----------
  updatePuck(dt) {
    const P = this.puck;
    if (P.intendedT > 0) { P.intendedT -= dt; if (P.intendedT <= 0) P.intended = null; }
    if (P.owner) {
      const o = P.owner;
      const px = P.pos.x, py = P.pos.y, pz = P.pos.z;
      if (o.isG) {
        const f = o.fwd();
        P.pos = { x: o.pos.x + f.x * 0.3 - f.z * 0.35, y: 0.75, z: o.pos.z + f.z * 0.3 + f.x * 0.35 };
        P.vel = { x: 0, y: 0, z: 0 };
        return;
      }
      const b = o.blade();
      const k = 1 - Math.exp(-dt * 22);
      P.pos.x += (b.x - P.pos.x) * k; P.pos.z += (b.z - P.pos.z) * k; P.pos.y = 0;
      P.vel = { x: o.vel.x, y: 0, z: o.vel.z };
      const c = boardContact(P.pos.x, P.pos.z, PHYS.puckR + 0.02);
      if (c) { P.pos.x += c.nx * c.pen; P.pos.z += c.nz * c.pen; }
      this.puckGoals(px, py, pz, true);
      return;
    }
    const sp = hyp(P.vel.x, P.vel.y, P.vel.z);
    const n = clamp(Math.ceil(sp * dt / 0.07), 1, 14);
    const h = dt / n;
    for (let i = 0; i < n; i++) {
      const px = P.pos.x, py = P.pos.y, pz = P.pos.z;
      if (P.pos.y > 0 || P.vel.y > 0) P.vel.y -= PHYS.grav * h;
      P.pos.x += P.vel.x * h; P.pos.y += P.vel.y * h; P.pos.z += P.vel.z * h;
      if (P.pos.y <= 0) {
        P.pos.y = 0;
        if (P.vel.y < -1.4) { P.vel.y = -P.vel.y * 0.28; this.emit('ice', { v: P.vel.y }); }
        else P.vel.y = 0;
      }
      const hs = hyp(P.vel.x, P.vel.z);
      if (hs > 0) {
        const dec = (P.pos.y === 0 ? PHYS.puckFric + PHYS.puckDrag * hs : 0.012 * hs) * h;
        const f = Math.max(0, hs - dec) / hs;
        P.vel.x *= f; P.vel.z *= f;
      }
      const c = boardContact(P.pos.x, P.pos.z, PHYS.puckR);
      if (c) {
        P.pos.x += c.nx * c.pen; P.pos.z += c.nz * c.pen;
        const vn = P.vel.x * c.nx + P.vel.z * c.nz;
        if (vn < 0) {
          const e = P.pos.y > RINK.BOARD_H ? 0.35 : PHYS.boardRest;
          P.vel.x -= (1 + e) * vn * c.nx; P.vel.z -= (1 + e) * vn * c.nz;
          if (vn < -2) this.emit(P.pos.y > RINK.BOARD_H ? 'glass' : 'board', { v: -vn, x: P.pos.x, z: P.pos.z });
        }
      }
      this.puckGoals(px, py, pz, false);
      if (this.phase === 'live' && !P.inNet) this.puckGoalies();
      if (P.owner || this.phase !== 'live') { if (P.owner) break; }
    }
    if (this.phase === 'live' && !P.owner && !P.inNet) this.pickup();
  }

  puckGoals(px, py, pz, carried) {
    const P = this.puck, r = PHYS.puckR;
    for (const side of [1, -1]) {
      const lx0 = px * side, lx1 = P.pos.x * side;
      if (P.inNet) {
        if (P.inNet !== side) continue;
        let lx = lx1, hit = false;
        if (lx > GOAL_X + GOAL_D - r) { lx = GOAL_X + GOAL_D - r; hit = true; }
        if (lx < GOAL_X + r) { lx = GOAL_X + r; hit = true; }
        P.pos.x = lx * side;
        if (Math.abs(P.pos.z) > GOAL_HW - r) { P.pos.z = sgn(P.pos.z) * (GOAL_HW - r); hit = true; }
        if (P.pos.y > GOAL_H - r) { P.pos.y = GOAL_H - r; hit = true; }
        if (hit) { P.vel.x *= 0.25; P.vel.y *= 0.25; P.vel.z *= 0.25; }
        continue;
      }
      if (lx0 < GOAL_X && lx1 >= GOAL_X) {
        const t = (GOAL_X - lx0) / (lx1 - lx0);
        const zc = pz + (P.pos.z - pz) * t, yc = py + (P.pos.y - py) * t;
        const az = Math.abs(zc);
        if (az < GOAL_HW - r && yc < GOAL_H - r) {
          if (this.phase === 'live') {
            if (carried) { const o = P.owner; P.owner = null; o.pickupCD = 1; }
            P.inNet = side;
            this.scoreGoal(side > 0 ? 0 : 1);
          } else {
            P.pos.x = side * (GOAL_X - r); P.vel.x *= -0.3;
          }
          continue;
        }
        if (az < GOAL_HW + 0.06 && yc < GOAL_H + 0.06) {
          // Pfosten oder Latte
          P.pos.x = side * (GOAL_X - r - 0.01);
          P.vel.x = -P.vel.x * 0.6;
          if (yc > GOAL_H - r) P.vel.y = -Math.abs(P.vel.y) * 0.5;
          else P.vel.z += sgn(zc) * Math.abs(P.vel.x) * 0.25;
          if (carried) { const o = P.owner; P.owner = null; o.pickupCD = 0.5; }
          this.emit('post', { v: Math.abs(P.vel.x) });
          continue;
        }
      }
      const inBox = lx1 > GOAL_X - r * 0.5 && lx1 < GOAL_X + GOAL_D + r && Math.abs(P.pos.z) < GOAL_HW + r && P.pos.y < GOAL_H + r;
      if (!inBox) continue;
      if (carried) { const o = P.owner; P.owner = null; o.pickupCD = 0.5; P.vel = { x: 0, y: 0, z: 0 }; }
      if (lx0 >= GOAL_X + GOAL_D) { P.pos.x = side * (GOAL_X + GOAL_D + r); P.vel.x = -P.vel.x * 0.35; }
      else if (Math.abs(pz) >= GOAL_HW + r - 0.02) { P.pos.z = sgn(pz) * (GOAL_HW + r); P.vel.z = -P.vel.z * 0.35; }
      else if (py >= GOAL_H) { P.pos.y = GOAL_H + r; P.vel.y = Math.abs(P.vel.y) * 0.2; }
      else { P.pos.x = side * (GOAL_X - r); P.vel.x = -P.vel.x * 0.4; }
    }
  }

  puckGoalies() {
    const P = this.puck, r = PHYS.puckR;
    for (const t of [0, 1]) {
      const g = this.goalieOf(t);
      const side = -g.dir;
      const lx = (P.pos.x - g.pos.x) * side;        // >0 = hinter dem Torwart
      const y = P.pos.y;
      const size = g.human ? 1.0 : this.D.goalieSize;
      let hit = false;
      if (Math.abs(lx) < 0.27 + r) {
        const z = P.pos.z - g.pos.z;
        if (g.diveT > 0) hit = y < 0.6 && Math.abs(z - g.diveDir * 0.5) < 0.95 * size;
        else if (g.butterfly) hit = (y < 0.5 && Math.abs(z) < 0.86 * size) || (y >= 0.5 && y < 1.08 && Math.abs(z) < 0.52 * size);
        else hit = (y < 0.62 && Math.abs(z) < 0.4 * size && !(Math.abs(z) < 0.09 && y < 0.24)) || (y >= 0.62 && y < 1.5 && Math.abs(z) < 0.64 * size);
      } else if (!g.butterfly && g.diveT <= 0 && lx < -0.2 && lx > -0.6 && y < 0.1 && Math.abs(P.pos.z - g.pos.z) < 0.45 * size) {
        hit = true; // Fanghand-seitiger Stock vor dem Torwart
      }
      if (!hit && hyp(P.vel.x, P.vel.z) < 1.5 && y < 0.3 && hyp(P.pos.x - g.pos.x, P.pos.z - g.pos.z) < 0.65) hit = true; // Puck abdecken
      if (!hit) continue;
      const toward = P.vel.x * side;
      const sp = hyp(P.vel.x, P.vel.y, P.vel.z);
      if (toward < -1 && sp > 3) continue; // Puck fliegt schon wieder weg
      const shooter = P.lastTouch;
      if (shooter && shooter.team !== t && sp > 6) this.shots[1 - t]++;
      this.touch(g);
      if (sp < 8 || (y > 0.62 && Math.random() < 0.5) || (sp < 18 && Math.random() < 0.3)) {
        P.owner = g; g.holdT = 0;
        P.vel = { x: 0, y: 0, z: 0 };
        this.emit('save', { hold: true, g, v: sp });
      } else {
        P.pos.x = g.pos.x - side * (0.3 + r);
        P.vel.x = -P.vel.x * rand(0.22, 0.42);
        P.vel.z = P.vel.z * 0.35 + rand(-4, 4);
        P.vel.y = y > 0.4 ? rand(0.5, 2.5) : 0;
        this.emit('save', { hold: false, g, v: sp });
      }
      return;
    }
  }

  pickup() {
    const P = this.puck;
    if (P.pos.y > 0.45) return;
    let best = null, bd = 1e9;
    for (const s of this.skaters) {
      if (s.isG || s.stun > 0 || s.pickupCD > 0) continue;
      const b = s.blade();
      const d = hyp(b.x - P.pos.x, b.z - P.pos.z);
      const rr = (P.intended === s ? PHYS.receiveR : PHYS.pickupR) + (s.pokeT > 0 ? 0.2 : 0) + (s.human ? 0.12 : 0);
      if (d < rr && d < bd) { bd = d; best = s; }
    }
    if (!best) return;
    const rel = hyp(P.vel.x - best.vel.x, P.vel.z - best.vel.z);
    const lim = P.intended === best ? 26 : 19;
    if (rel > lim && Math.random() < 0.7) {
      const a = Math.atan2(P.vel.z, P.vel.x) + rand(-0.6, 0.6), s2 = hyp(P.vel.x, P.vel.z) * 0.55;
      P.vel.x = Math.cos(a) * s2; P.vel.z = Math.sin(a) * s2; P.vel.y = rand(0, 1.5);
      best.pickupCD = 0.25;
      this.touch(best);
      this.emit('deflect', { s: best });
      return;
    }
    P.owner = best;
    this.touch(best);
    this.emit('pickup', { s: best, v: rel });
  }

  scoreGoal(team) {
    this.score[team]++;
    this.shots[team]++;
    const P = this.puck;
    const sc = P.lastTouch && P.lastTouch.team === team ? P.lastTouch : null;
    this.lastGoal = { team, scorer: sc, period: this.ot ? 'V' : this.period, clock: this.clock };
    this.phase = 'goal'; this.phaseT = 0;
    this.icingCand = null;
    this.emit('goal', { team, scorer: sc });
  }

  stoppage(reason, fx, fz) {
    this.phase = 'stop'; this.phaseT = 0;
    this.nextFO = { x: fx, z: fz };
    this.emit('whistle', { reason });
  }

  rules(dt) {
    const P = this.puck;
    const x = P.pos.x, px = this.prevPX;
    this.prevPX = x;
    if (this.o.offside) {
      for (const t of [0, 1]) {
        const d = t === 0 ? 1 : -1;
        if (px * d < BLUE && x * d >= BLUE) {
          const ent = P.owner ? P.owner : P.lastTouch;
          if (!ent || ent.team !== t) continue;
          const off = this.skaters.some((s) => s.team === t && !s.isG && s !== P.owner && s.pos.x * d > BLUE + 0.4);
          if (off) { this.stoppage('Abseits', d * DOTS.neutralX, sgn(P.pos.z) * DOTS.z); return; }
        }
      }
    }
    // Sicherheitsnetz: liegt der Puck lange unerreichbar, gibt es ein Bully
    if (!P.owner && hyp(P.vel.x, P.vel.z) < 0.4) this.stillT = (this.stillT || 0) + dt; else this.stillT = 0;
    if (this.stillT > 6) {
      this.stillT = 0;
      const fx = Math.abs(P.pos.x) > BLUE ? sgn(P.pos.x) * DOTS.endX : sgn(P.pos.x) * DOTS.neutralX;
      this.stoppage('Puck blockiert', fx, sgn(P.pos.z) * DOTS.z);
      return;
    }
    if (this.icingCand && !P.owner && !P.inNet) {
      const d = this.icingCand.team === 0 ? 1 : -1;
      if (x * d > GOAL_X + 0.2) {
        this.stoppage('Icing', -d * DOTS.endX, sgn(P.pos.z) * DOTS.z);
        return;
      }
    }
  }
}
