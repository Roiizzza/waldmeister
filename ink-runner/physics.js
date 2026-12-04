/**
 * Anti-Hängenbleiben-Physik, Kurvenglättung, elastisch schwingendes Endlos-Tintenband,
 * Zirkel-Pendel, Boost-Tore & Rekord-Fahnen-Trigger.
 */

export const WORLD_H = 640;
export const RUNNER_FOOT_OFFSET = 18;
export const RUNNER_RADIUS = 14;
export const GRAVITY = 1240;
export const MAX_FALL_SPEED = 780;

export function createRunner(x, groundY) {
  return {
    x,
    y: groundY - RUNNER_FOOT_OFFSET,
    vx: 235,
    vy: 0,
    baseSpeed: 235,
    grounded: true,
    onPlatform: true,
    onInk: false,
    slopeAngle: 0,
    lastInkSlope: 0,
    inkCoyoteTimer: 0,
    boostTimer: 0,
    vaultTimer: 0,
    inUpdraft: false,
    squash: 1,
    stridePhase: 0,
    leanAngle: 0.12,
    scarf: Array.from({ length: 8 }, (_, i) => ({ x: x - i * 6, y: groundY - RUNNER_FOOT_OFFSET - 4 })),
    trail: []
  };
}

/**
 * Berechnet die aktuelle Position des Zirkel-Pendelkopfes zur Simulationszeit.
 */
export function getPendulumBob(p, time) {
  const angle = Math.sin(time * p.speed + p.phase) * p.maxAngle;
  return {
    angle,
    x: p.pivotX + Math.sin(angle) * p.length,
    y: p.pivotY + Math.cos(angle) * p.length
  };
}

/**
 * Endlos-Tintenband mit Echtzeit-Kurvenglättung & kleiner Feder-Elastizität pro Punkt.
 */
export class InkRibbon {
  constructor() {
    this.strokes = [];
    this.activeStroke = null;
    this.maxLength = 740;
    this.totalLength = 0;
  }

  reset() {
    this.strokes = [];
    this.activeStroke = null;
    this.totalLength = 0;
  }

  setViewportWidth(worldW) {
    this.maxLength = Math.max(620, Math.min(960, worldW * 0.92));
  }

  beginStroke(wx, wy) {
    const stroke = {
      points: [{ x: wx, y: wy, w: 7.2, dy: 0, vdy: 0 }],
      alpha: 1,
      finished: false
    };
    this.strokes.push(stroke);
    this.activeStroke = stroke;
    return stroke;
  }

  addPoint(wx, wy, onTrimParticle) {
    if (!this.activeStroke) {
      this.beginStroke(wx, wy);
      return null;
    }

    const pts = this.activeStroke.points;
    const last = pts[pts.length - 1];
    const dx = wx - last.x;
    const dy = wy - last.y;
    const dist = Math.hypot(dx, dy);

    if (dist < 10) return null;

    const steps = Math.max(1, Math.min(6, Math.ceil(dist / 20)));
    for (let s = 1; s <= steps; s++) {
      const t = s / steps;
      const px = last.x + dx * t;
      const py = last.y + dy * t;
      const speedNorm = Math.min(1, dist / 46);
      const width = 7.6 - speedNorm * 2.5;

      pts.push({ x: px, y: py, w: width, dy: 0, vdy: 0 });

      if (pts.length >= 3) {
        const i = pts.length - 2;
        const prev = pts[i - 1];
        const curr = pts[i];
        const next = pts[i + 1];
        curr.x = curr.x * 0.56 + (prev.x + next.x) * 0.22;
        curr.y = curr.y * 0.56 + (prev.y + next.y) * 0.22;
      }
    }

    this.recomputeLength();
    this.trimToBudget(onTrimParticle);
    return { dist, point: pts[pts.length - 1] };
  }

  endStroke() {
    if (this.activeStroke) {
      const pts = this.activeStroke.points;
      if (pts.length >= 4) {
        for (let i = 1; i < pts.length - 1; i++) {
          pts[i].x = pts[i].x * 0.65 + (pts[i - 1].x + pts[i + 1].x) * 0.175;
          pts[i].y = pts[i].y * 0.65 + (pts[i - 1].y + pts[i + 1].y) * 0.175;
        }
      }
      this.activeStroke.finished = true;
      this.activeStroke = null;
      this.recomputeLength();
    }
  }

  recomputeLength() {
    let sum = 0;
    for (const s of this.strokes) {
      const pts = s.points;
      for (let i = 0; i < pts.length - 1; i++) {
        sum += Math.hypot(pts[i + 1].x - pts[i].x, pts[i + 1].y - pts[i].y);
      }
    }
    this.totalLength = sum;
    return sum;
  }

  trimToBudget(onTrimParticle) {
    let excess = this.totalLength - this.maxLength;
    while (excess > 1 && this.strokes.length > 0) {
      const oldest = this.strokes[0];
      const pts = oldest.points;

      if (pts.length < 2) {
        this.strokes.shift();
        continue;
      }

      const segLen = Math.hypot(pts[1].x - pts[0].x, pts[1].y - pts[0].y);
      if (segLen <= excess + 0.5) {
        if (onTrimParticle && Math.random() < 0.45) {
          onTrimParticle(pts[0].x, pts[0].y);
        }
        pts.shift();
        excess -= segLen;
        this.totalLength -= segLen;
        if (pts.length < 2) {
          if (oldest === this.activeStroke) break;
          this.strokes.shift();
        }
      } else {
        const ratio = excess / segLen;
        const nx = pts[0].x + (pts[1].x - pts[0].x) * ratio;
        const ny = pts[0].y + (pts[1].y - pts[0].y) * ratio;
        if (onTrimParticle && Math.random() < 0.35) {
          onTrimParticle(nx, ny);
        }
        pts[0].x = nx;
        pts[0].y = ny;
        this.totalLength -= excess;
        excess = 0;
      }
    }
    this.totalLength = Math.max(0, this.totalLength);
  }

  /**
   * Aktualisiert Feder-Schwingungen aller Strichpunkte und löst alte Striche sanft auf.
   */
  update(dt, runnerX, cameraX) {
    for (let i = this.strokes.length - 1; i >= 0; i--) {
      const s = this.strokes[i];
      const pts = s.points;

      // Elastische Rückstell-Feder pro Stützpunkt
      for (let p = 0; p < pts.length; p++) {
        const pt = pts[p];
        if (Math.abs(pt.dy) > 0.01 || Math.abs(pt.vdy) > 0.01) {
          const acc = -165 * pt.dy - 14 * pt.vdy;
          pt.vdy += acc * dt;
          pt.dy += pt.vdy * dt;
          pt.dy = Math.max(-7, Math.min(11, pt.dy));
        } else {
          pt.dy = 0;
          pt.vdy = 0;
        }
      }

      if (s === this.activeStroke) continue;
      if (pts.length < 2) {
        this.strokes.splice(i, 1);
        continue;
      }

      let maxX = -Infinity;
      for (const p of pts) {
        if (p.x > maxX) maxX = p.x;
      }

      if (maxX < runnerX - 95) {
        s.alpha -= dt * 1.15;
      }
      if (s.alpha <= 0.02 || maxX < cameraX - 240) {
        this.strokes.splice(i, 1);
      }
    }
    this.recomputeLength();
  }

  getUsageRatio() {
    return Math.min(1, this.totalLength / Math.max(1, this.maxLength));
  }
}

/**
 * Findet die beste einseitige Auflagefläche (nur von oben tragend) aller Tintenstriche
 * und liefert zusätzlich die berührten Stützpunkte für das elastische Mitschwingen.
 */
function findBestInkSupport(strokes, x, prevFeetY, feetY, vy, wasOnInk) {
  let best = null;
  const snapDown = wasOnInk ? 20 : 12;
  const snapUp = wasOnInk ? 22 : 14;

  for (const stroke of strokes) {
    if (stroke.alpha < 0.2) continue;
    const pts = stroke.points;
    if (pts.length < 2) continue;

    for (let i = 0; i < pts.length - 1; i++) {
      let a = pts[i];
      let b = pts[i + 1];

      if (a.x > b.x) {
        const tmp = a;
        a = b;
        b = tmp;
      }

      const spanX = b.x - a.x;
      if (spanX < 2.2) continue;
      if (x < a.x - 5 || x > b.x + 5) continue;

      const t = Math.max(0, Math.min(1, (x - a.x) / spanX));
      const surfY = a.y + (b.y - a.y) * t - 3.2;

      const rawSlope = Math.atan2(b.y - a.y, spanX);
      if (rawSlope < -1.18) continue;

      const crossedFromAbove = prevFeetY <= surfY + snapUp && feetY >= surfY - snapDown;
      const ridingContinuously = wasOnInk && Math.abs(feetY - surfY) <= 22 && vy >= -280;

      if ((crossedFromAbove && vy >= -110) || ridingContinuously) {
        if (!best || surfY < best.surfY) {
          best = {
            surfY,
            slope: Math.max(-1.05, Math.min(1.05, rawSlope)),
            ptA: a,
            ptB: b,
            t
          };
        }
      }
    }
  }

  return best;
}

export function stepPhysics(world, dt, callbacks) {
  const { runner, platforms, ribbon, drops, hazards, updrafts } = world;
  const pendulums = world.pendulums || [];
  const gates = world.gates || [];

  const meters = world.meters;
  runner.baseSpeed = Math.min(395, 240 + meters * 0.16);

  if (runner.boostTimer > 0) {
    runner.boostTimer = Math.max(0, runner.boostTimer - dt);
  }
  if (runner.inkCoyoteTimer > 0) {
    runner.inkCoyoteTimer = Math.max(0, runner.inkCoyoteTimer - dt);
  }

  const boostFactor = runner.boostTimer > 0 ? 1.34 : 1.0;
  const targetVx = runner.baseSpeed * boostFactor;
  runner.vx += (targetVx - runner.vx) * Math.min(1, 7.5 * dt);

  if (runner.vaultTimer > 0) {
    runner.vaultTimer = Math.max(0, runner.vaultTimer - dt);
  }

  const estDisp = Math.hypot(runner.vx * dt, runner.vy * dt);
  const subSteps = Math.max(2, Math.min(8, Math.ceil(estDisp / 5.5)));
  const subDt = dt / subSteps;

  let wasGrounded = runner.grounded;
  let wasOnInk = runner.onInk;
  let simTime = world.simTime ?? world.time;

  for (let step = 0; step < subSteps; step++) {
    simTime += subDt;
    const prevY = runner.y;
    const prevFeetY = prevY + RUNNER_FOOT_OFFSET;

    // Aufwinde
    runner.inUpdraft = false;
    for (const u of updrafts) {
      if (runner.x >= u.x && runner.x <= u.x + u.w && runner.y >= u.y && runner.y <= u.y + u.h) {
        runner.inUpdraft = true;
        runner.vy -= u.strength * subDt;
        if (runner.vy < -350) runner.vy = -350;
      }
    }

    runner.vy = Math.min(MAX_FALL_SPEED, runner.vy + GRAVITY * subDt);
    runner.x += runner.vx * subDt;
    runner.y += runner.vy * subDt;

    const feetY = runner.y + RUNNER_FOOT_OFFSET;
    let supported = false;
    let onPlat = false;
    let onInk = false;
    let currentSlope = 0;

    // 1. Plattformen + automatische Kanten-Hilfe (Ledge-Vault)
    for (const plat of platforms) {
      const withinHoriz = runner.x + 11 >= plat.x && runner.x - 11 <= plat.x + plat.w;
      if (!withinHoriz) continue;

      if (prevFeetY <= plat.y + 14 && feetY >= plat.y - 2 && runner.vy >= -60) {
        if (!wasGrounded && runner.vy > 220) {
          runner.squash = 1.26;
          callbacks.onLand(runner.x, plat.y);
        }
        runner.y = plat.y - RUNNER_FOOT_OFFSET;
        runner.vy = 0;
        supported = true;
        onPlat = true;
        currentSlope = 0;
        break;
      }

      const nearFrontEdge = runner.x >= plat.x - 16 && runner.x <= plat.x + 28;
      if (nearFrontEdge && feetY > plat.y + 10 && feetY <= plat.y + 54 && runner.vaultTimer <= 0) {
        runner.y = plat.y - RUNNER_FOOT_OFFSET - 3;
        runner.vy = -135;
        runner.vx = Math.max(runner.baseSpeed * 0.94, runner.vx * 0.96);
        runner.vaultTimer = 0.24;
        runner.squash = 0.84;
        supported = true;
        onPlat = true;
        currentSlope = 0;
        callbacks.onVault(plat.x + 4, plat.y);
        break;
      }
    }

    // 2. Gezeichnetes Endlos-Tintenband (mit elastischer Feder-Durchbiegung!)
    if (!supported) {
      const inkHit = findBestInkSupport(
        ribbon.strokes,
        runner.x,
        prevFeetY,
        feetY,
        runner.vy,
        wasOnInk || runner.inkCoyoteTimer > 0
      );

      if (inkHit) {
        const impactStrength = !wasGrounded ? Math.min(180, Math.max(55, runner.vy * 0.36)) : 32;
        if (!wasGrounded && runner.vy > 240) {
          runner.squash = 1.22;
          callbacks.onLand(runner.x, inkHit.surfY);
        }

        // Elastischer Druck auf die berührten Strichpunkte
        inkHit.ptA.vdy = Math.min(160, inkHit.ptA.vdy + impactStrength * (1 - inkHit.t) * subDt * 18);
        inkHit.ptB.vdy = Math.min(160, inkHit.ptB.vdy + impactStrength * inkHit.t * subDt * 18);

        runner.y = inkHit.surfY - RUNNER_FOOT_OFFSET;
        currentSlope = inkHit.slope;
        supported = true;
        onInk = true;
        runner.lastInkSlope = currentSlope;
        runner.inkCoyoteTimer = 0.085;

        const targetVy = runner.vx * Math.tan(currentSlope);
        runner.vy = Math.max(-520, Math.min(540, targetVy));

        if (currentSlope < -0.55) {
          runner.vx = Math.max(runner.baseSpeed * 0.82, runner.vx * (1 - 0.55 * subDt));
        }

        if (currentSlope > 0.16) {
          const justBoosted = runner.boostTimer <= 0.06;
          runner.boostTimer = Math.max(runner.boostTimer, 0.52);
          if (justBoosted) {
            callbacks.onBoost(runner.x, inkHit.surfY);
          }
          if (Math.random() < 0.22) {
            callbacks.onBoostSpark(runner.x - 4, inkHit.surfY);
          }
        }
      }
    }

    // 3. Schanzen-Abwurf
    if (!supported && wasOnInk && runner.lastInkSlope < -0.14 && runner.vy > -440) {
      const launchVy = runner.vx * Math.tan(runner.lastInkSlope) * 1.12 - 58;
      runner.vy = Math.max(-540, Math.min(runner.vy, launchVy));
      runner.squash = 0.86;
      callbacks.onLaunch(runner.x, runner.y + RUNNER_FOOT_OFFSET);
      runner.lastInkSlope = 0;
    }

    runner.grounded = supported;
    runner.onPlatform = onPlat;
    runner.onInk = onInk;
    runner.slopeAngle += (currentSlope - runner.slopeAngle) * Math.min(1, 18 * subDt);

    wasGrounded = supported;
    wasOnInk = onInk;

    // 4. Boost-Tore durchfliegen
    for (const gate of gates) {
      if (gate.triggered) continue;
      if (Math.abs(runner.x - gate.x) <= 18 && runner.y >= gate.y - 12 && runner.y <= gate.y + gate.h + 12) {
        gate.triggered = true;
        gate.ripAnim = 0.01;
        runner.boostTimer = Math.max(runner.boostTimer, 0.95);
        if (runner.vy > -60) {
          runner.vy = Math.min(runner.vy, -95);
        }
        runner.squash = 0.84;
        if (callbacks.onBoostGate) {
          callbacks.onBoostGate(gate.x, runner.y);
        }
      }
    }

    // 5. Rotstift-Sperren
    for (const hz of hazards) {
      const pad = 5;
      const cx = Math.max(hz.x + pad, Math.min(runner.x, hz.x + hz.w - pad));
      const cy = Math.max(hz.y + pad, Math.min(runner.y, hz.y + hz.h - pad));
      if (Math.hypot(runner.x - cx, runner.y - cy) < RUNNER_RADIUS - 1) {
        callbacks.onCrash('In eine Rotstift-Sperre gelaufen.');
        return;
      }
    }

    // 6. Schwingende Zirkel-Pendel (faire innere Hitbox)
    for (const p of pendulums) {
      const bob = getPendulumBob(p, simTime);
      const hitDist = (p.bobRadius - 3) + (RUNNER_RADIUS - 2);
      if (Math.hypot(runner.x - bob.x, runner.y - bob.y) < hitDist) {
        callbacks.onCrash('Vom Zirkel-Pendel erwischt.');
        return;
      }
    }
  }

  // 7. Rekord-Fahne in der Welt überlaufen
  if (world.recordFlag && !world.recordFlag.passed && runner.x >= world.recordFlag.x) {
    world.recordFlag.passed = true;
    world.recordFlag.flip = 0.01;
    if (callbacks.onPassRecordFlag) {
      callbacks.onPassRecordFlag(world.recordFlag.x, world.recordFlag.y - 36);
    }
  }

  // 8. Goldtropfen einsammeln
  for (const drop of drops) {
    if (drop.collected) continue;
    drop.bob += 4.2 * dt;
    const dy = drop.y + Math.sin(drop.bob) * 4.5;
    if (Math.hypot(runner.x - drop.x, runner.y - dy) < RUNNER_RADIUS + 20) {
      drop.collected = true;
      callbacks.onCollectDrop(drop.x, dy);
    }
  }

  // 9. Absturz über den unteren Seitenrand
  if (runner.y - RUNNER_FOOT_OFFSET > WORLD_H + 46) {
    callbacks.onCrash('Über den unteren Seitenrand gestürzt.');
    return;
  }

  // Lauf-Animation & Schal
  if (runner.grounded) {
    runner.stridePhase += (runner.vx * dt) * 0.072;
  } else {
    runner.stridePhase += dt * 4.5;
  }

  const targetLean = runner.grounded
    ? 0.14 + (runner.boostTimer > 0 ? 0.22 : 0) + runner.slopeAngle * 0.45
    : Math.max(-0.22, Math.min(0.32, runner.vy * 0.00055));
  runner.leanAngle += (targetLean - runner.leanAngle) * Math.min(1, 12 * dt);
  runner.squash += (1 - runner.squash) * Math.min(1, 11 * dt);

  const anchorX = runner.x - 4 - Math.sin(runner.leanAngle) * 5;
  const anchorY = runner.y - 6;
  runner.scarf[0].x = anchorX;
  runner.scarf[0].y = anchorY;
  const flutter = Math.sin((world.simTime ?? world.time) * 13) * (runner.boostTimer > 0 ? 3.2 : 1.7);
  for (let i = 1; i < runner.scarf.length; i++) {
    const prev = runner.scarf[i - 1];
    const node = runner.scarf[i];
    const targetX = prev.x - 5.8;
    const targetY = prev.y + flutter * (i / runner.scarf.length) - runner.vy * 0.003;
    node.x += (targetX - node.x) * Math.min(1, 24 * dt);
    node.y += (targetY - node.y) * Math.min(1, 20 * dt);
  }

  runner.trail.unshift({
    x: runner.x,
    y: runner.y,
    boost: runner.boostTimer > 0 || runner.inUpdraft
  });
  if (runner.trail.length > 14) runner.trail.pop();
}
