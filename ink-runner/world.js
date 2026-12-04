/**
 * Prozeduraler Strecken-Generator (mit Tages-Seed-Unterstützung) & Skizzenbuch-Renderer:
 * Zirkel-Pendel, Boost-Tore, elastische Brücken, Rekord-Fahne, Sprung-Zoom & Seitenwechsel-Effekt.
 */

import { WORLD_H, RUNNER_FOOT_OFFSET, getPendulumBob } from './physics.js';

/**
 * Erzeugt den nächsten fairen, abwechslungsreichen Streckenabschnitt (nutzt world.rng für Tages-Skizze).
 */
export function generateNextSegment(world) {
  const rand = world.rng || Math.random;
  const estMeters = Math.max(0, (world.nextSpawnX - 115) * 0.048);
  const difficulty = Math.min(1, estMeters / 900);
  const minY = WORLD_H * 0.31;
  const maxY = WORLD_H * 0.77;

  const prevPlat = world.platforms[world.platforms.length - 1];
  const prevY = prevPlat ? prevPlat.y : WORLD_H * 0.64;

  // Verfügbare Muster je nach Fortschritt (sanfter Einstieg, dann volle Abwechslung)
  const available = [0, 1];
  if (estMeters >= 35) available.push(6); // Boost-Tor schon früh für Spaß!
  if (estMeters >= 60) available.push(2, 3, 4);
  if (estMeters >= 110) available.push(5); // Zirkel-Pendel ab ca. 110 m

  let pattern;
  let guard = 0;
  do {
    pattern = available[Math.floor(rand() * available.length)];
    guard++;
  } while (pattern === world.lastPattern && available.length > 1 && guard < 8);
  world.lastPattern = pattern;

  let gap = 128 + difficulty * 54 + rand() * (76 + difficulty * 42);
  let deltaY = (rand() - 0.52) * (135 + difficulty * 45);

  if (pattern === 1) {
    deltaY = 55 + rand() * 62;
    gap = 155 + rand() * 72;
  } else if (pattern === 3) {
    gap = 220 + difficulty * 45 + rand() * 45;
    deltaY = -(55 + rand() * 52);
  } else if (pattern === 5) {
    // Zirkel-Pendel braucht faire Lückenbreite zum Lesen des Schwungs
    gap = 200 + difficulty * 35 + rand() * 38;
    deltaY = (rand() - 0.5) * 75;
  } else if (pattern === 6) {
    // Boost-Tor-Bogen
    gap = 185 + difficulty * 45 + rand() * 45;
    deltaY = (rand() - 0.55) * 85;
  }

  const nextY = Math.max(minY, Math.min(maxY, prevY + deltaY));
  const nextW = Math.max(138, 225 - difficulty * 45 + rand() * 82);
  const nextX = world.nextSpawnX + gap;
  const gapCenterX = world.nextSpawnX + gap * 0.5;
  const midY = (prevY + nextY) * 0.5;

  if (pattern === 0) {
    const arcH = 54 + rand() * 26;
    for (let k = -1; k <= 1; k++) {
      world.drops.push({
        x: gapCenterX + k * 34,
        y: midY - arcH * (1 - Math.abs(k) * 0.28),
        collected: false,
        bob: k + 1.5
      });
    }
  } else if (pattern === 1) {
    for (let k = 0; k < 3; k++) {
      const t = (k + 1) / 4;
      world.drops.push({
        x: world.nextSpawnX + gap * t,
        y: prevY + (nextY - prevY) * t - 26,
        collected: false,
        bob: k * 0.8
      });
    }
  } else if (pattern === 2) {
    const hzY = Math.max(minY + 34, Math.min(maxY - 56, midY - 10));
    world.hazards.push({
      x: gapCenterX - 15,
      y: hzY - 26,
      w: 30,
      h: 52,
      seed: rand() * 10
    });
    world.drops.push({ x: gapCenterX, y: hzY - 58, collected: false, bob: 0.4 });
    world.drops.push({ x: gapCenterX, y: hzY + 58, collected: false, bob: 2.1 });
  } else if (pattern === 3) {
    world.updrafts.push({
      x: gapCenterX - 46,
      y: Math.min(prevY, nextY) - 125,
      w: 92,
      h: 270,
      strength: 1850,
      phase: rand() * Math.PI * 2
    });
    for (let k = -1; k <= 1; k++) {
      world.drops.push({
        x: gapCenterX + k * 28,
        y: Math.min(prevY, nextY) - 48 - (1 - Math.abs(k)) * 22,
        collected: false,
        bob: k + 2
      });
    }
  } else if (pattern === 4) {
    world.drops.push({ x: gapCenterX, y: midY - 36, collected: false, bob: 0.5 });
  } else if (pattern === 5) {
    // Schwingendes Zirkel-Pendel mit klar lesbarem Bogen
    const pivotY = Math.max(76, midY - 195);
    const length = Math.max(120, Math.min(185, midY - pivotY + 12));
    world.pendulums.push({
      pivotX: gapCenterX,
      pivotY,
      length,
      maxAngle: 0.62 + difficulty * 0.14,
      speed: 2.15 + difficulty * 0.55,
      phase: rand() * Math.PI * 2,
      bobRadius: 17
    });
    world.drops.push({ x: gapCenterX - 38, y: midY - 26, collected: false, bob: 0.3 });
    world.drops.push({ x: gapCenterX + 38, y: midY - 26, collected: false, bob: 1.7 });
  } else if (pattern === 6) {
    // Boost-Tor über der Lücke (belohnt elegante Kurve oder Schanzen-Flug)
    const gateTop = Math.max(minY - 34, midY - 115);
    const gateH = 88;
    world.gates.push({
      x: gapCenterX,
      y: gateTop,
      h: gateH,
      triggered: false,
      ripAnim: 0
    });
    world.drops.push({ x: gapCenterX - 42, y: gateTop + gateH * 0.58, collected: false, bob: 0.2 });
    world.drops.push({ x: gapCenterX + 42, y: gateTop + gateH * 0.52, collected: false, bob: 1.4 });
  }

  // Rekord-Fahne fest auf einer Plattform nahe dem bisherigen Bestwert platzieren
  let hasRecordFlagOnPlat = false;
  if (world.recordTargetMeters >= 30 && !world.recordFlag) {
    const platCenterMeters = ((nextX + nextW * 0.5) - 115) * 0.048;
    if (platCenterMeters >= world.recordTargetMeters) {
      world.recordFlag = {
        x: nextX + nextW * 0.5,
        y: nextY,
        label: `${world.recordTargetLabel} m`,
        passed: false,
        flip: 0
      };
      hasRecordFlagOnPlat = true;
    }
  }

  // Kleine Plattform-Hürde (nur wenn dort keine Rekord-Fahne steht)
  if (pattern === 4 && !hasRecordFlagOnPlat && nextW > 185) {
    const hx = nextX + nextW * 0.52;
    world.hazards.push({
      x: hx - 12,
      y: nextY - 40,
      w: 24,
      h: 40,
      seed: rand() * 10
    });
    world.drops.push({ x: hx, y: nextY - 72, collected: false, bob: 1.6 });
  }

  world.platforms.push({
    x: nextX,
    y: nextY,
    w: nextW,
    h: 28,
    seed: Math.floor(rand() * 1000)
  });

  world.nextSpawnX = nextX + nextW;
}

/**
 * Zeichnet die komplette Skizzenbuch-Szene inkl. Sprung-Zoom, Zeitlupen-Fokus & Seitenwechsel.
 */
export function renderWorld(ctx, world, view) {
  const { width, height, scale, worldW } = view;
  const pal = world.palette;
  const camX = world.cameraX;
  const zoom = world.cameraZoom || 1;
  const simTime = world.simTime ?? world.time;

  ctx.save();

  if (world.screenShake > 0.1) {
    ctx.translate(
      (Math.random() - 0.5) * world.screenShake,
      (Math.random() - 0.5) * world.screenShake
    );
  }

  // 1. Papier-Hintergrund
  const bgGrad = ctx.createLinearGradient(0, 0, 0, height);
  bgGrad.addColorStop(0, pal.paper);
  bgGrad.addColorStop(1, pal.paperShade);
  ctx.fillStyle = bgGrad;
  ctx.fillRect(-16, -16, width + 32, height + 32);

  if (world.paperPattern) {
    ctx.save();
    ctx.translate(-(camX * scale * 0.25) % 160, 0);
    ctx.fillStyle = world.paperPattern;
    ctx.fillRect(-160, 0, width + 320, height);
    ctx.restore();
  }

  // Virtuelle Welt-Skalierung + weicher Sprung-Zoom (verankert im unteren linken Sichtfeld)
  ctx.save();
  ctx.scale(scale, scale);

  if (Math.abs(zoom - 1) > 0.002) {
    const anchorX = worldW * 0.24;
    const anchorY = WORLD_H * 0.78;
    ctx.translate(anchorX, anchorY);
    ctx.scale(zoom, zoom);
    ctx.translate(-anchorX, -anchorY);
  }

  const visExtraW = worldW / zoom;

  // 2. Papier-Raster & Parallax-Skizzen
  drawPaperGrid(ctx, pal, camX, visExtraW);
  drawParallaxSketches(ctx, pal, camX, visExtraW, simTime);

  // 3. Unterer Seitenrand-Schimmer
  const abyssGrad = ctx.createLinearGradient(0, WORLD_H - 64, 0, WORLD_H);
  abyssGrad.addColorStop(0, 'rgba(0,0,0,0)');
  abyssGrad.addColorStop(1, pal.abyssTint);
  ctx.fillStyle = abyssGrad;
  ctx.fillRect(-140, WORLD_H - 64, visExtraW + 280, 64);

  // Welt-Kamera
  ctx.save();
  ctx.translate(-camX, 0);

  const visLeft = camX - 180;
  const visRight = camX + visExtraW + 220;

  // 4. Aufwinde
  for (const u of world.updrafts) {
    if (u.x + u.w < visLeft || u.x > visRight) continue;
    drawUpdraft(ctx, u, pal, simTime);
  }

  // 5. Plattformen
  for (const plat of world.platforms) {
    if (plat.x + plat.w < visLeft || plat.x > visRight) continue;
    drawPlatform(ctx, plat, pal);
  }

  // 6. Rekord-Fahne direkt in der Welt
  if (world.recordFlag && world.recordFlag.x >= visLeft && world.recordFlag.x <= visRight) {
    drawRecordFlag(ctx, world.recordFlag, pal, simTime);
  }

  // 7. Boost-Tore
  for (const gate of world.gates || []) {
    if (gate.x < visLeft || gate.x > visRight) continue;
    drawBoostGate(ctx, gate, pal, simTime);
  }

  // 8. Elastisches Endlos-Tintenband
  drawInkRibbon(ctx, world.ribbon, pal, world.runner.boostTimer > 0);

  // 9. Goldtropfen
  for (const drop of world.drops) {
    if (drop.collected || drop.x < visLeft || drop.x > visRight) continue;
    drawDrop(ctx, drop, pal);
  }

  // 10. Rotstift-Sperren
  for (const hz of world.hazards) {
    if (hz.x + hz.w < visLeft || hz.x > visRight) continue;
    drawHazard(ctx, hz, pal, simTime);
  }

  // 11. Schwingende Zirkel-Pendel
  for (const p of world.pendulums || []) {
    if (p.pivotX + p.length < visLeft || p.pivotX - p.length > visRight) continue;
    drawPendulum(ctx, p, pal, simTime);
  }

  // 12. Animierter Tusche-Läufer
  if (!world.hideRunner) {
    drawRunner(ctx, world.runner, pal);
  }

  // 13. Partikel & Schwebetexte
  for (const p of world.particles) {
    ctx.save();
    ctx.globalAlpha = Math.max(0, p.life);
    ctx.fillStyle = p.color;
    ctx.beginPath();
    ctx.arc(p.x, p.y, p.size * (0.45 + p.life * 0.55), 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  for (const ft of world.floatingTexts) {
    ctx.save();
    ctx.globalAlpha = Math.max(0, ft.life);
    ctx.font = '700 15px "Plus Jakarta Sans", system-ui, sans-serif';
    ctx.textAlign = 'center';
    ctx.fillStyle = ft.color;
    ctx.fillText(ft.text, ft.x, ft.y);
    ctx.restore();
  }

  ctx.restore(); // Ende Kamera
  ctx.restore(); // Ende Welt-Skalierung + Zoom

  // 14. Dezenter Fokus-Rand bei Zeichen-Zeitlupe (Bildschirm-Raum)
  const slowFocus = Math.max(0, Math.min(1, (1 - (world.timeScale || 1)) / 0.22));
  if (slowFocus > 0.04) {
    const vig = ctx.createRadialGradient(
      width * 0.5, height * 0.5, Math.min(width, height) * 0.34,
      width * 0.5, height * 0.5, Math.max(width, height) * 0.72
    );
    vig.addColorStop(0, 'rgba(0,0,0,0)');
    vig.addColorStop(1, pal.theme === 'dark'
      ? `rgba(118, 176, 255, ${(0.09 * slowFocus).toFixed(3)})`
      : `rgba(29, 91, 214, ${(0.075 * slowFocus).toFixed(3)})`
    );
    ctx.fillStyle = vig;
    ctx.fillRect(0, 0, width, height);
  }

  // 15. Feder-Ring am Zeiger (direkt in Screen-Koordinaten, damit er beim Zoom exakt unterm Finger bleibt!)
  if (world.pointer.visible && world.showNibRing) {
    drawNibRing(
      ctx,
      world.pointer.sx,
      world.pointer.sy,
      world.ribbon.getUsageRatio(),
      world.pointer.down,
      slowFocus,
      pal
    );
  }

  // 16. Sichtbarer Seitenwechsel-Effekt (diagonal umblätternde Skizzenbuch-Ecke)
  if (world.pageFlip && world.pageFlip.active) {
    drawPageTurnOverlay(ctx, width, height, world.pageFlip);
  }

  // 17. Kurzer Crash-Impuls
  if (world.flashAlpha > 0.01) {
    ctx.fillStyle = pal.hazardMain;
    ctx.globalAlpha = world.flashAlpha;
    ctx.fillRect(0, 0, width, height);
  }

  ctx.restore();
}

function drawPaperGrid(ctx, pal, camX, worldW) {
  const step = 36;
  const offX = -((camX * 0.45) % step);

  if (pal.gridMode === 'dots') {
    ctx.fillStyle = pal.grid;
    for (let x = offX - 120; x < worldW + 180; x += step) {
      for (let y = -80; y < WORLD_H + 80; y += step) {
        ctx.beginPath();
        ctx.arc(x, y, 1.35, 0, Math.PI * 2);
        ctx.fill();
      }
    }
    return;
  }

  ctx.strokeStyle = pal.grid;
  ctx.lineWidth = 1;
  ctx.beginPath();
  for (let x = offX - 120; x < worldW + 180; x += step) {
    ctx.moveTo(x, -120);
    ctx.lineTo(x, WORLD_H + 120);
  }
  for (let y = -108; y < WORLD_H + 120; y += step) {
    ctx.moveTo(-140, y);
    ctx.lineTo(worldW + 180, y);
  }
  ctx.stroke();

  ctx.strokeStyle = pal.marginLine;
  ctx.lineWidth = 1.1;
  ctx.beginPath();
  ctx.moveTo(-140, 86);
  ctx.lineTo(worldW + 180, 86);
  ctx.stroke();
}

function drawParallaxSketches(ctx, pal, camX, worldW, time) {
  ctx.save();
  ctx.strokeStyle = pal.bgSketchFar;
  ctx.lineWidth = 1.4;
  ctx.beginPath();
  const farScroll = camX * 0.14;
  for (let x = -140; x <= worldW + 180; x += 28) {
    const wx = x + farScroll;
    const y = WORLD_H * 0.68 + Math.sin(wx * 0.0042) * 44 + Math.cos(wx * 0.0095) * 18;
    if (x === -140) ctx.moveTo(x, y);
    else ctx.lineTo(x, y);
  }
  ctx.stroke();

  ctx.strokeStyle = pal.bgSketchMid;
  ctx.lineWidth = 1.25;
  const motifSpan = 380;
  const midScroll = camX * 0.32;
  const firstIdx = Math.floor((midScroll - 160) / motifSpan) - 1;
  const lastIdx = Math.ceil((midScroll + worldW + 180) / motifSpan) + 1;

  for (let idx = firstIdx; idx <= lastIdx; idx++) {
    const bx = idx * motifSpan - midScroll;
    const type = ((idx % 3) + 3) % 3;

    if (type === 0) {
      const cy = 175 + (((idx * 37) % 60) + 60) % 60;
      ctx.beginPath();
      ctx.arc(bx + 120, cy, 46, 0.25, Math.PI * 1.4);
      ctx.stroke();
      ctx.beginPath();
      ctx.moveTo(bx + 114, cy);
      ctx.lineTo(bx + 126, cy);
      ctx.moveTo(bx + 120, cy - 6);
      ctx.lineTo(bx + 120, cy + 6);
      ctx.stroke();
    } else if (type === 1) {
      const cy = 148 + Math.sin(time * 0.8 + idx) * 4;
      ctx.beginPath();
      ctx.moveTo(bx + 60, cy);
      ctx.quadraticCurveTo(bx + 72, cy - 12, bx + 84, cy - 2);
      ctx.quadraticCurveTo(bx + 96, cy - 14, bx + 108, cy);
      ctx.stroke();
    } else {
      const baseY = WORLD_H * 0.82;
      ctx.beginPath();
      ctx.moveTo(bx + 40, baseY);
      ctx.lineTo(bx + 210, baseY);
      ctx.moveTo(bx + 72, baseY + 60);
      ctx.lineTo(bx + 72, baseY);
      ctx.moveTo(bx + 178, baseY + 60);
      ctx.lineTo(bx + 178, baseY);
      ctx.stroke();
      ctx.beginPath();
      ctx.arc(bx + 125, baseY + 46, 46, Math.PI * 1.15, Math.PI * 1.85);
      ctx.stroke();
    }
  }
  ctx.restore();
}

function drawPlatform(ctx, plat, pal) {
  const { x, y, w, h } = plat;
  const bevel = 11;

  ctx.save();
  ctx.fillStyle = pal.platHatch;
  ctx.beginPath();
  ctx.moveTo(x + bevel + 4, y + 5);
  ctx.lineTo(x + w + 4, y + 5);
  ctx.lineTo(x + w + 4, y + h + 5);
  ctx.lineTo(x + 4, y + h + 5);
  ctx.lineTo(x + 4, y + bevel + 5);
  ctx.closePath();
  ctx.fill();

  ctx.beginPath();
  ctx.moveTo(x + bevel, y);
  ctx.lineTo(x + w - 4, y);
  ctx.quadraticCurveTo(x + w, y, x + w, y + 4);
  ctx.lineTo(x + w, y + h - 4);
  ctx.quadraticCurveTo(x + w, y + h, x + w - 4, y + h);
  ctx.lineTo(x + 4, y + h);
  ctx.quadraticCurveTo(x, y + h, x, y + h - 4);
  ctx.lineTo(x, y + bevel);
  ctx.closePath();

  ctx.fillStyle = pal.platFill;
  ctx.fill();

  ctx.save();
  ctx.clip();
  ctx.strokeStyle = pal.platHatch;
  ctx.lineWidth = 1.25;
  ctx.beginPath();
  for (let hx = x - h; hx < x + w + h; hx += 12) {
    ctx.moveTo(hx, y + h + 2);
    ctx.lineTo(hx + h, y - 2);
  }
  ctx.stroke();
  ctx.restore();

  ctx.strokeStyle = pal.platStroke;
  ctx.lineWidth = 2.2;
  ctx.lineJoin = 'round';
  ctx.stroke();

  ctx.strokeStyle = pal.platTopAccent;
  ctx.lineWidth = 3;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(x + bevel + 2, y + 2.5);
  ctx.lineTo(x + w - 7, y + 2.5);
  ctx.stroke();

  ctx.restore();
}

function drawRecordFlag(ctx, flag, pal, time) {
  const { x, y, label, passed, flip } = flag;
  const wave = Math.sin(time * 6.5) * 3.5;
  const poleH = 66;

  ctx.save();
  ctx.translate(x, y);

  // Fahnenstange
  ctx.strokeStyle = pal.platStroke;
  ctx.lineWidth = 2.6;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(0, 0);
  ctx.lineTo(0, -poleH);
  ctx.stroke();

  // Kleiner Sockel-Strich
  ctx.beginPath();
  ctx.moveTo(-8, 0);
  ctx.lineTo(8, 0);
  ctx.stroke();

  // Wimpel (klappt beim Überlaufen fröhlich hoch & färbt sich golden)
  const lift = passed ? Math.min(1, flip) * -5 : 0;
  ctx.fillStyle = passed ? pal.dropFill : pal.inkMain;
  ctx.beginPath();
  ctx.moveTo(1, -poleH + 2);
  ctx.quadraticCurveTo(22, -poleH + 6 + wave + lift, 44, -poleH + 12 + wave * 0.7 + lift);
  ctx.quadraticCurveTo(22, -poleH + 22 + wave * 0.4, 1, -poleH + 24);
  ctx.closePath();
  ctx.fill();

  ctx.strokeStyle = pal.platStroke;
  ctx.lineWidth = 1.6;
  ctx.stroke();

  // Handgeschriebenes Rekord-Etikett über der Fahne
  ctx.font = '700 12px "Plus Jakarta Sans", system-ui, sans-serif';
  ctx.textAlign = 'center';
  ctx.fillStyle = passed ? pal.dropFill : pal.platStroke;
  ctx.fillText(passed ? `Rekord geknackt!` : `Rekord ${label}`, 12, -poleH - 9);

  ctx.restore();
}

function drawBoostGate(ctx, gate, pal, time) {
  const { x, y, h, triggered, ripAnim } = gate;

  ctx.save();
  // Skizzierte Tor-Pfosten (oben und unten kleine Marker)
  ctx.strokeStyle = pal.inkBoost;
  ctx.lineWidth = 2.6;
  ctx.lineCap = 'round';

  // Oberer & unterer Pfosten-Abschluss
  ctx.beginPath();
  ctx.moveTo(x - 8, y);
  ctx.lineTo(x + 8, y);
  ctx.moveTo(x - 8, y + h);
  ctx.lineTo(x + 8, y + h);
  ctx.stroke();

  if (!triggered) {
    // Sanft schimmerndes Band mit Schwung-Pfeilen
    const sway = Math.sin(time * 7) * 4;
    ctx.strokeStyle = pal.inkBoost;
    ctx.lineWidth = 2.4;
    ctx.setLineDash([7, 5]);
    ctx.beginPath();
    ctx.moveTo(x, y + 3);
    ctx.quadraticCurveTo(x + sway, y + h * 0.5, x, y + h - 3);
    ctx.stroke();
    ctx.setLineDash([]);

    // Drei kleine Pfeile nach rechts als eindeutiges Boost-Symbol
    const cy = y + h * 0.5;
    const shift = Math.sin(time * 9) * 2.5;
    ctx.lineWidth = 2.2;
    for (let i = -1; i <= 1; i++) {
      const ax = x + i * 8 + shift;
      ctx.beginPath();
      ctx.moveTo(ax - 4, cy - 6);
      ctx.lineTo(ax + 2, cy);
      ctx.lineTo(ax - 4, cy + 6);
      ctx.stroke();
    }
  } else {
    // Zerrissenes Band flattert nach dem Durchflug weg
    const open = Math.min(1, ripAnim) * 26;
    ctx.globalAlpha = Math.max(0, 1 - ripAnim * 0.7);
    ctx.strokeStyle = pal.inkBoost;
    ctx.lineWidth = 2.4;
    ctx.beginPath();
    ctx.moveTo(x, y + 3);
    ctx.quadraticCurveTo(x + open, y + h * 0.25, x + open * 1.4, y + h * 0.34);
    ctx.moveTo(x, y + h - 3);
    ctx.quadraticCurveTo(x + open, y + h * 0.75, x + open * 1.4, y + h * 0.66);
    ctx.stroke();
  }

  ctx.restore();
}

function drawPendulum(ctx, p, pal, time) {
  const bob = getPendulumBob(p, time);

  ctx.save();

  // Gestrichelte Schwungbahn als sofort lesbare Vorwarnung
  ctx.strokeStyle = pal.hazardFill;
  ctx.lineWidth = 2;
  ctx.setLineDash([5, 6]);
  ctx.beginPath();
  ctx.arc(p.pivotX, p.pivotY, p.length, Math.PI * 0.5 - p.maxAngle, Math.PI * 0.5 + p.maxAngle);
  ctx.stroke();
  ctx.setLineDash([]);

  // Drehpunkt (Zirkel-Kreuz oben)
  ctx.strokeStyle = pal.platStroke;
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.arc(p.pivotX, p.pivotY, 4.5, 0, Math.PI * 2);
  ctx.moveTo(p.pivotX - 9, p.pivotY);
  ctx.lineTo(p.pivotX + 9, p.pivotY);
  ctx.stroke();

  // Pendel-Arm
  ctx.strokeStyle = pal.platStroke;
  ctx.lineWidth = 2.1;
  ctx.beginPath();
  ctx.moveTo(p.pivotX, p.pivotY + 4);
  ctx.lineTo(bob.x, bob.y);
  ctx.stroke();

  // Schraffierter Rotstift-Pendelkopf
  ctx.translate(bob.x, bob.y);
  ctx.rotate(-bob.angle);

  ctx.fillStyle = pal.hazardFill;
  ctx.beginPath();
  ctx.arc(0, 0, p.bobRadius, 0, Math.PI * 2);
  ctx.fill();

  // Schraffur im Kreis
  ctx.save();
  ctx.clip();
  ctx.strokeStyle = pal.hazardMain;
  ctx.lineWidth = 2;
  ctx.beginPath();
  for (let d = -p.bobRadius * 2; d <= p.bobRadius * 2; d += 7) {
    ctx.moveTo(d, -p.bobRadius);
    ctx.lineTo(d + p.bobRadius, p.bobRadius);
  }
  ctx.stroke();
  ctx.restore();

  // Kräftiger Rotstift-Ring & markante kleine Zacken
  ctx.strokeStyle = pal.hazardMain;
  ctx.lineWidth = 2.5;
  ctx.beginPath();
  ctx.arc(0, 0, p.bobRadius, 0, Math.PI * 2);
  ctx.stroke();

  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI * 0.5);
    ctx.beginPath();
    ctx.moveTo(Math.cos(a) * p.bobRadius, Math.sin(a) * p.bobRadius);
    ctx.lineTo(Math.cos(a) * (p.bobRadius + 4.5), Math.sin(a) * (p.bobRadius + 4.5));
    ctx.stroke();
  }

  ctx.restore();
}

function drawInkRibbon(ctx, ribbon, pal, isBoosted) {
  const mainColor = isBoosted ? pal.inkBoost : pal.inkMain;
  const coreColor = isBoosted ? pal.inkBoostCore : pal.inkCore;

  for (const stroke of ribbon.strokes) {
    const pts = stroke.points;
    if (pts.length < 2) continue;

    ctx.save();
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';

    const isOldest = stroke === ribbon.strokes[0] && ribbon.getUsageRatio() > 0.72;
    for (let i = 0; i < pts.length - 1; i++) {
      const p0 = pts[i];
      const p1 = pts[i + 1];
      const y0 = p0.y + (p0.dy || 0);
      const y1 = p1.y + (p1.dy || 0);

      let segAlpha = stroke.alpha;
      if (isOldest && i < 5) {
        segAlpha *= 0.35 + (i / 5) * 0.65;
      }

      const midX = (p0.x + p1.x) * 0.5;
      const midY = (y0 + y1) * 0.5;
      const prevY = i === 0 ? y0 : (pts[i - 1].y + (pts[i - 1].dy || 0) + y0) * 0.5;
      const prevMidX = i === 0 ? p0.x : (pts[i - 1].x + p0.x) * 0.5;
      const w = (p0.w + p1.w) * 0.5;

      ctx.globalAlpha = Math.max(0, segAlpha);
      ctx.strokeStyle = mainColor;
      ctx.lineWidth = w;
      ctx.beginPath();
      ctx.moveTo(prevMidX, prevY);
      ctx.quadraticCurveTo(p0.x, y0, midX, midY);
      ctx.stroke();

      ctx.globalAlpha = Math.max(0, segAlpha * 0.55);
      ctx.strokeStyle = coreColor;
      ctx.lineWidth = Math.max(1.5, w * 0.28);
      ctx.beginPath();
      ctx.moveTo(prevMidX, prevY - 1);
      ctx.quadraticCurveTo(p0.x, y0 - 1, midX, midY - 1);
      ctx.stroke();
    }

    const a = pts[pts.length - 2];
    const b = pts[pts.length - 1];
    const ay = a.y + (a.dy || 0);
    const by = b.y + (b.dy || 0);
    ctx.globalAlpha = Math.max(0, stroke.alpha);
    ctx.strokeStyle = mainColor;
    ctx.lineWidth = b.w;
    ctx.beginPath();
    ctx.moveTo((a.x + b.x) * 0.5, (ay + by) * 0.5);
    ctx.lineTo(b.x, by);
    ctx.stroke();

    ctx.restore();
  }
}

function drawUpdraft(ctx, u, pal, time) {
  ctx.save();
  ctx.strokeStyle = pal.windColor;
  ctx.lineWidth = 2;
  ctx.lineCap = 'round';

  for (let s = 0; s < 3; s++) {
    const laneX = u.x + u.w * (0.24 + s * 0.26);
    const cycle = ((time * 1.45 + s * 0.37 + u.phase) % 1);
    const segBottom = u.y + u.h - cycle * (u.h * 0.85);
    const segTop = Math.max(u.y, segBottom - 78);

    ctx.globalAlpha = Math.sin(cycle * Math.PI) * 0.85;
    ctx.beginPath();
    for (let y = segBottom; y >= segTop; y -= 8) {
      const sway = Math.sin(y * 0.065 + time * 6 + s) * 7;
      if (y === segBottom) ctx.moveTo(laneX + sway, y);
      else ctx.lineTo(laneX + sway, y);
    }
    ctx.stroke();
  }
  ctx.restore();
}

function drawDrop(ctx, drop, pal) {
  const y = drop.y + Math.sin(drop.bob) * 4.5;
  ctx.save();
  ctx.translate(drop.x, y);

  ctx.fillStyle = pal.dropGlow;
  ctx.beginPath();
  ctx.arc(0, 1, 14, 0, Math.PI * 2);
  ctx.fill();

  ctx.fillStyle = pal.dropFill;
  ctx.beginPath();
  ctx.moveTo(0, -10.5);
  ctx.bezierCurveTo(7.5, -2.5, 8.5, 8.5, 0, 9.5);
  ctx.bezierCurveTo(-8.5, 8.5, -7.5, -2.5, 0, -10.5);
  ctx.closePath();
  ctx.fill();

  ctx.fillStyle = '#FFFFFF';
  ctx.globalAlpha = 0.85;
  ctx.beginPath();
  ctx.ellipse(-2.3, 1.5, 1.8, 3.2, -0.3, 0, Math.PI * 2);
  ctx.fill();

  ctx.restore();
}

function drawHazard(ctx, hz, pal, time) {
  const { x, y, w, h, seed } = hz;
  ctx.save();
  ctx.fillStyle = pal.hazardFill;
  ctx.fillRect(x, y, w, h);

  ctx.save();
  ctx.beginPath();
  ctx.rect(x, y, w, h);
  ctx.clip();
  ctx.strokeStyle = pal.hazardMain;
  ctx.lineWidth = 2;
  ctx.beginPath();
  for (let hy = y - w; hy < y + h + w; hy += 9) {
    ctx.moveTo(x - 2, hy);
    ctx.lineTo(x + w + 2, hy + w * 0.7);
  }
  ctx.stroke();
  ctx.restore();

  ctx.strokeStyle = pal.hazardMain;
  ctx.lineWidth = 2.4;
  ctx.lineJoin = 'round';
  ctx.strokeRect(x, y, w, h);

  const pulse = Math.sin(time * 7 + seed) * 1.1;
  ctx.beginPath();
  ctx.moveTo(x - 3 - pulse, y + 6);
  ctx.lineTo(x + 2, y + 10);
  ctx.moveTo(x + w + 3 + pulse, y + h - 8);
  ctx.lineTo(x + w - 2, y + h - 12);
  ctx.moveTo(x + w * 0.5, y - 5 - pulse);
  ctx.lineTo(x + w * 0.5 - 4, y + 1);
  ctx.moveTo(x + w * 0.5, y - 5 - pulse);
  ctx.lineTo(x + w * 0.5 + 4, y + 1);
  ctx.stroke();

  ctx.restore();
}

function drawRunner(ctx, runner, pal) {
  const isBoosted = runner.boostTimer > 0;
  const scarfColor = isBoosted ? pal.runnerBoostScarf : pal.runnerScarf;

  if (isBoosted || runner.inUpdraft) {
    for (let i = runner.trail.length - 1; i >= 1; i--) {
      const t = runner.trail[i];
      if (!t.boost) continue;
      const ratio = 1 - i / runner.trail.length;
      ctx.save();
      ctx.globalAlpha = ratio * 0.22;
      ctx.fillStyle = scarfColor;
      ctx.beginPath();
      ctx.arc(t.x, t.y, 10 * ratio, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }
  }

  ctx.save();
  ctx.strokeStyle = scarfColor;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  for (let i = 0; i < runner.scarf.length - 1; i++) {
    const a = runner.scarf[i];
    const b = runner.scarf[i + 1];
    ctx.lineWidth = Math.max(1.8, 5.2 * (1 - i / runner.scarf.length));
    ctx.beginPath();
    ctx.moveTo(a.x, a.y);
    ctx.lineTo(b.x, b.y);
    ctx.stroke();
  }
  ctx.restore();

  ctx.save();
  ctx.translate(runner.x, runner.y + RUNNER_FOOT_OFFSET);
  ctx.scale(runner.squash, 2 - runner.squash);
  ctx.translate(0, -RUNNER_FOOT_OFFSET);
  ctx.rotate(runner.leanAngle);

  const stride = runner.stridePhase;
  const bounce = runner.grounded ? Math.abs(Math.sin(stride)) * -2.6 : 0;

  ctx.strokeStyle = pal.runnerBody;
  ctx.fillStyle = pal.runnerBody;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';

  const legAmp = runner.grounded ? 0.72 : 0.35;
  const legA = Math.sin(stride) * legAmp;
  const legB = Math.sin(stride + Math.PI) * legAmp;

  const drawLeg = (angle, alpha) => {
    ctx.save();
    ctx.globalAlpha = alpha;
    ctx.lineWidth = 3.4;
    const hipY = 3 + bounce;
    const kneeX = Math.sin(angle) * 7.5 + (runner.grounded ? 1.5 : 3);
    const kneeY = hipY + Math.cos(angle) * 7.5;
    const bend = angle > 0 ? angle * 0.45 : -0.35;
    const footX = kneeX + Math.sin(angle - bend) * 7.5;
    const footY = kneeY + Math.cos(angle - bend) * 7.5;

    ctx.beginPath();
    ctx.moveTo(0, hipY);
    ctx.lineTo(kneeX, kneeY);
    ctx.lineTo(footX, footY);
    ctx.stroke();
    ctx.restore();
  };

  drawLeg(legB, 0.58);

  ctx.save();
  ctx.globalAlpha = 0.55;
  ctx.lineWidth = 2.8;
  const armBack = Math.sin(stride) * 0.65;
  ctx.beginPath();
  ctx.moveTo(0, -4 + bounce);
  ctx.lineTo(Math.sin(armBack) * 10, 4 + bounce);
  ctx.stroke();
  ctx.restore();

  ctx.beginPath();
  ctx.moveTo(0, -7 + bounce);
  ctx.quadraticCurveTo(5.5, -2 + bounce, 3.2, 4.5 + bounce);
  ctx.lineTo(-3.2, 4.5 + bounce);
  ctx.quadraticCurveTo(-5, -2 + bounce, 0, -7 + bounce);
  ctx.closePath();
  ctx.fill();

  drawLeg(legA, 1);

  ctx.lineWidth = 3;
  const armFront = Math.sin(stride + Math.PI) * 0.7;
  ctx.beginPath();
  ctx.moveTo(1, -4 + bounce);
  ctx.lineTo(2 + Math.sin(armFront) * 10, 3.5 + bounce);
  ctx.stroke();

  const headY = -12.5 + bounce;
  ctx.beginPath();
  ctx.arc(1.5, headY, 6.2, 0, Math.PI * 2);
  ctx.fill();

  ctx.fillStyle = pal.paper;
  ctx.beginPath();
  ctx.arc(4.3, headY - 1, 1.65, 0, Math.PI * 2);
  ctx.fill();

  ctx.strokeStyle = scarfColor;
  ctx.lineWidth = 3;
  ctx.beginPath();
  ctx.moveTo(-3.2, -6.8 + bounce);
  ctx.lineTo(4.2, -6.2 + bounce);
  ctx.stroke();

  ctx.restore();
}

function drawNibRing(ctx, sx, sy, usageRatio, isDown, slowFocus, pal) {
  ctx.save();
  ctx.translate(sx, sy);

  const radius = isDown ? 14 : 10;
  if (slowFocus > 0.08) {
    ctx.strokeStyle = pal.inkMain;
    ctx.globalAlpha = 0.22 * slowFocus;
    ctx.lineWidth = 5;
    ctx.beginPath();
    ctx.arc(0, 0, radius + 4, 0, Math.PI * 2);
    ctx.stroke();
    ctx.globalAlpha = 1;
  }

  ctx.strokeStyle = pal.grid;
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.arc(0, 0, radius, 0, Math.PI * 2);
  ctx.stroke();

  ctx.strokeStyle = usageRatio > 0.85 ? pal.inkBoost : pal.inkMain;
  ctx.lineWidth = 2.4;
  ctx.beginPath();
  ctx.arc(0, 0, radius, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.06, 1 - usageRatio));
  ctx.stroke();

  ctx.fillStyle = pal.inkMain;
  ctx.beginPath();
  ctx.arc(0, 0, isDown ? 3 : 2.2, 0, Math.PI * 2);
  ctx.fill();

  ctx.restore();
}

/**
 * Sichtbarer Skizzenbuch-Seitenwechsel: diagonale umblätternde Blattkante mit Faltschatten.
 */
function drawPageTurnOverlay(ctx, width, height, flip) {
  const p = flip.progress;
  // Ease-in-out
  const eased = p < 0.5 ? 2 * p * p : 1 - Math.pow(-2 * p + 2, 2) / 2;
  const edgeX = width * (1.18 - eased * 1.48);
  const slant = Math.min(220, width * 0.22);
  const curlW = Math.min(96, width * 0.14) * Math.sin(eased * Math.PI);

  ctx.save();

  // Weicher Schatten der sich hebenden Seite auf das neue Kapitel
  const shGrad = ctx.createLinearGradient(edgeX - 42, 0, edgeX + 12, 0);
  shGrad.addColorStop(0, 'rgba(15, 20, 28, 0)');
  shGrad.addColorStop(1, 'rgba(15, 20, 28, 0.24)');
  ctx.fillStyle = shGrad;
  ctx.beginPath();
  ctx.moveTo(edgeX - 42, 0);
  ctx.lineTo(edgeX + 6, 0);
  ctx.lineTo(edgeX - slant + 6, height);
  ctx.lineTo(edgeX - slant - 42, height);
  ctx.closePath();
  ctx.fill();

  // Umgeknickte Rückseite der alten Skizzenbuch-Seite
  const curlGrad = ctx.createLinearGradient(edgeX, 0, edgeX + curlW + 10, 0);
  curlGrad.addColorStop(0, flip.fromPaper);
  curlGrad.addColorStop(0.55, flip.fromShade);
  curlGrad.addColorStop(1, 'rgba(20, 26, 34, 0.16)');

  ctx.fillStyle = curlGrad;
  ctx.beginPath();
  ctx.moveTo(edgeX, 0);
  ctx.lineTo(edgeX + curlW, 0);
  ctx.lineTo(edgeX - slant + curlW * 1.15, height);
  ctx.lineTo(edgeX - slant, height);
  ctx.closePath();
  ctx.fill();

  // Kniff-Linie der Papierkante
  ctx.strokeStyle = 'rgba(255, 255, 255, 0.45)';
  ctx.lineWidth = 1.5;
  ctx.beginPath();
  ctx.moveTo(edgeX, 0);
  ctx.lineTo(edgeX - slant, height);
  ctx.stroke();

  ctx.restore();
}
