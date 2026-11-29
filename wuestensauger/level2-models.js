'use strict';
/* ===== Wüstensauger – Level 2: Prozedurale 3D-Modelle (Fahrzeuge, Roboter, Anlagen, Pflanzen, Bäume) ===== */
window.createL2Models = function (G) {
  const { THREE, bx, cy, MT, GCY, blob, sign, addWheels, addCab, addBeacon, addLed, modelDriver, TAU } = G;

  const WATER_BLUE = 0x2f9ae0;
  const WATER_DARK = 0x1a5f94;
  const ECO_GREEN  = 0x3aa85c;
  const ECO_DARK   = 0x216b3a;
  const STEEL      = 0xd9dee2;
  const FRAME      = 0x34393f;
  const BRASS      = 0xe0b248;

  // Hand-Wasserpistole (ersetzt Handsauger in Level 2)
  function modelWaterPistol(lv) {
    const g = new THREE.Group();
    const t = Math.min(4, lv || 0);
    const bodyCol = [0x2b8cd4, 0x2299c8, 0x2ca87a, 0x2282b8, 0x1ca39a][t];
    const barrel = cy(g, 0.045 + t * 0.008, 0.055 + t * 0.008, 1.05, 0xcfd4d9, 0, 0, -0.08, 16);
    barrel.rotation.x = Math.PI / 2;
    const tip = cy(g, 0.068 + t * 0.012, 0.045 + t * 0.008, 0.16, BRASS, 0, 0, -0.66, 14);
    tip.rotation.x = Math.PI / 2;
    // Drucktank oben
    const tank = cy(g, 0.11 + t * 0.014, 0.11 + t * 0.014, 0.48, bodyCol, 0, 0.14, 0.24, 18);
    tank.rotation.x = Math.PI / 2;
    // Transparenter Wasserstand im Tank
    const gauge = bx(g, 0.045, 0.045, 0.32, 0x76dcff, -0.11 - t * 0.01, 0.14, 0.24);
    gauge.material = MT(0x76dcff, { emissive: 0x1c7ab8, emissiveIntensity: 0.65 });
    g.userData.waterGauge = gauge;
    // Griff & Gehäuse
    bx(g, 0.15, 0.14, 0.44, bodyCol, 0, -0.02, 0.30);
    const grip = bx(g, 0.08, 0.22, 0.09, 0x2a2d31, 0, -0.17, 0.42);
    grip.rotation.x = 0.25;
    bx(g, 0.16 + t * 0.04, 0.06, 0.14, 0x2a2d31, 0, -0.02, -0.52);
    g.traverse(m => { if (m.isMesh) { m.castShadow = false; m.receiveShadow = false; } });
    return g;
  }

  // Wassersilo (Hauptsilo in Level 2 mit sichtbarem Wasserstand & Pumpstation)
  function modelWaterSilo(lv) {
    const g = new THREE.Group();
    const n = 3 + Math.min(6, lv || 0), H = 2.6, R = 4.6;
    cy(g, R + 1.4, R + 1.6, 0.55, 0x6f7378, 0, 0.27, 0, 28);
    // Blauer Stahltank mit Ringen
    for (let k = 0; k < n; k++) {
      cy(g, R, R, H, k % 2 ? 0xdde7f0 : 0xc7d8e6, 0, 0.55 + H / 2 + k * H, 0, 28);
      cy(g, R + 0.12, R + 0.12, 0.22, WATER_DARK, 0, 0.55 + (k + 1) * H, 0, 28);
    }
    const top = 0.55 + n * H;
    cy(g, R, 1.0, 2.2, WATER_BLUE, 0, top + 1.1, 0, 28);
    cy(g, 0.9, 0.9, 0.7, 0x9aa1a8, 0, top + 2.5, 0, 12);
    // Großes Sichtfenster mit lebendigem Wasserstand
    const hh = Math.max(3.6, n * H - 4.4);
    bx(g, 1.1, hh + 0.2, 0.18, 0x1c2730, 0, 4.6 + hh / 2, R + 0.03);
    const fill = new THREE.Mesh(
      new THREE.BoxGeometry(0.76, 1, 0.16),
      new THREE.MeshBasicMaterial({ color: 0x45c4ff })
    );
    fill.position.set(0, 4.65, R + 0.09);
    g.add(fill);
    g.userData.fill = { m: fill, y0: 4.65, h: hh };
    // Pumpenhaus & Füllstutzen vorn
    bx(g, 3.6, 2.2, 2.6, WATER_DARK, -R - 1.5, 1.3, 1.2);
    cy(g, 0.35, 0.35, 2.8, WATER_BLUE, -R - 0.5, 2.3, 1.2, 10).rotation.z = Math.PI / 2;
    const ring = new THREE.Mesh(
      new THREE.RingGeometry(6.8, 7.6, 36),
      new THREE.MeshBasicMaterial({ color: 0x45c4ff, transparent: true, opacity: 0.45, side: THREE.DoubleSide })
    );
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.08;
    g.add(ring);
    const sg = sign('WASSERSILO', 5.0, 1.2, '#10324a', '#7de2ff');
    sg.position.set(0, 3.0, R + 0.16);
    g.add(sg);
    g.userData.top = top;
    return g;
  }

  // Brunnen (umgebautes Außenlager)
  function modelWell(lv) {
    const g = new THREE.Group();
    const tier = Math.max(1, lv || 1);
    const hTank = 2.6 + tier * 0.7;
    bx(g, 6.4, 0.3, 6.4, 0x6f7378, 0, 0.15, 0);
    // Blauer Füllring
    const ring = new THREE.Mesh(
      new THREE.RingGeometry(4.4, 5.0, 28),
      new THREE.MeshBasicMaterial({ color: 0x45c4ff, transparent: true, opacity: 0.42, side: THREE.DoubleSide })
    );
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.07;
    g.add(ring);
    // Bohrturm / Pumpe
    cy(g, 1.1, 1.3, 1.4, 0x5c646c, -1.6, 0.85, -1.4, 12);
    cy(g, 0.25, 0.25, 3.2, WATER_DARK, -1.6, 2.6, -1.4, 10);
    // Wassertank
    cy(g, 1.55, 1.55, hTank, 0xd8e8f2, 1.4, 0.3 + hTank / 2, 0.6, 18);
    cy(g, 1.62, 1.62, 0.25, WATER_BLUE, 1.4, 0.3 + hTank, 0.6, 18);
    // Wasserstandsanzeige
    const hh = Math.max(1.8, hTank - 0.8);
    bx(g, 0.45, hh + 0.12, 0.1, 0x1b2630, 1.4, 0.65 + hh / 2, 2.16);
    const fill = new THREE.Mesh(
      new THREE.BoxGeometry(0.32, 1, 0.12),
      new THREE.MeshBasicMaterial({ color: 0x45c4ff })
    );
    fill.position.set(1.4, 0.65, 2.2);
    g.add(fill);
    g.userData.fill = { m: fill, y0: 0.65, h: hh };
    // Rohrverbindung
    const pipe = cy(g, 0.18, 0.18, 3.2, WATER_BLUE, -0.1, 1.8, -0.4, 8);
    pipe.rotation.z = Math.PI / 2;
    const sg = sign('BRUNNEN ST.' + tier, 4.2, 0.9, '#10324a', '#7de2ff');
    sg.position.set(0, hTank + 1.5, 2.2);
    g.add(sg);
    return g;
  }

  // Werkstatt + Mechaniker-NPC
  function modelWorkshop() {
    const g = new THREE.Group();
    bx(g, 18, 0.3, 12, 0x6f747a, 0, 0.15, 0);
    bx(g, 15, 5.2, 8.2, 0xc7ced4, 0, 2.9, -1.2);
    bx(g, 15.8, 0.55, 9.2, ECO_DARK, 0, 5.75, -1.2);
    // Zwei Rolltore
    for (const x of [-4.0, 3.6]) {
      bx(g, 4.4, 3.8, 0.2, 0x49545e, x, 2.2, 2.95);
      bx(g, 4.7, 0.28, 0.3, ECO_GREEN, x, 4.25, 3.05);
    }
    // Werkzeug-Regal & Hebebühne davor
    bx(g, 2.6, 1.4, 0.8, 0xc8362b, -6.2, 0.85, 4.2);
    bx(g, 4.2, 0.2, 2.6, 0x3a3f46, 4.0, 0.26, 4.8);
    for (const sx of [-1.7, 1.7]) cy(g, 0.14, 0.14, 2.6, ECO_GREEN, 4.0 + sx, 1.4, 4.8, 8);
    const sg = sign('WERKSTATT · UMBAU', 7.8, 1.4, '#153827', '#86f2ab');
    sg.position.set(0, 6.7, 3.3);
    g.add(sg);
    // Mechaniker-NPC vor der Werkstatt
    const mech = modelDriver();
    mech.scale.setScalar(1.12);
    mech.position.set(-1.0, 0.3, 4.4);
    g.add(mech);
    g.userData.mech = mech;
    return g;
  }

  // Erntelager & Verkaufsstation am Hof
  function modelHarvestDepot() {
    const g = new THREE.Group();
    bx(g, 14, 0.3, 10, 0x746d5f, 0, 0.15, 0);
    bx(g, 11.4, 4.2, 6.8, 0xcfb48a, 0, 2.4, -0.8);
    for (const s of [-1, 1]) {
      const r = bx(g, 12.2, 0.32, 4.4, 0x2e7d47, 0, 5.2, -0.8 + s * 1.8);
      r.rotation.x = -s * 0.38;
    }
    // Marktkisten mit Ernte davor
    const crateCols = [0xf07828, 0xd93829, 0xe6c15a, 0x4ca64c];
    crateCols.forEach((col, i) => {
      bx(g, 1.4, 0.7, 1.1, 0x8a643c, -3.6 + i * 2.4, 0.65, 3.6);
      bx(g, 1.1, 0.35, 0.85, col, -3.6 + i * 2.4, 1.05, 3.6);
    });
    const sg = sign('ERNTELAGER & VERKAUF', 7.6, 1.3, '#1d472c', '#f4d36c');
    sg.position.set(0, 6.4, 2.9);
    g.add(sg);
    return g;
  }

  // Saatgutlager
  function modelSeedShed() {
    const g = new THREE.Group();
    bx(g, 8.6, 0.25, 6.6, 0x706c62, 0, 0.12, 0);
    bx(g, 6.6, 3.0, 4.4, 0xb8a37e, 0, 1.75, -0.4);
    bx(g, 7.2, 0.35, 5.0, 0x3b8a4e, 0, 3.4, -0.4);
    for (let i = 0; i < 4; i++) bx(g, 0.9, 0.7, 0.7, 0xd9c89a, -2.2 + i * 1.45, 0.6, 2.4);
    const sg = sign('SAATGUTLAGER', 4.8, 0.95, '#1d472c', '#9ef7ba');
    sg.position.set(0, 4.2, 2.1);
    g.add(sg);
    return g;
  }

  // Rasensprenger (klein / groß) & Auto-Bewässerungsstation
  function modelSprinkler(big) {
    const g = new THREE.Group();
    const sc = big ? 1.65 : 1.0;
    cy(g, 0.45 * sc, 0.55 * sc, 0.35 * sc, 0x3a424a, 0, 0.18 * sc, 0, 12);
    cy(g, 0.12 * sc, 0.16 * sc, 1.15 * sc, WATER_BLUE, 0, 0.8 * sc, 0, 10);
    const arm = new THREE.Group();
    arm.position.y = 1.38 * sc;
    bx(arm, 1.6 * sc, 0.1 * sc, 0.1 * sc, STEEL, 0, 0, 0);
    for (const sx of [-0.75 * sc, 0.75 * sc]) {
      cy(arm, 0.08 * sc, 0.08 * sc, 0.18 * sc, BRASS, sx, 0.08 * sc, 0, 8);
    }
    g.add(arm);
    g.userData.arm = arm;
    // Sichtbarer Bewässerungsradius als zarter blauer Ring
    const rad = big ? window.L2CFG.BUILDINGS.sprinkler_l.r : window.L2CFG.BUILDINGS.sprinkler_s.r;
    const ring = new THREE.Mesh(
      new THREE.RingGeometry(rad - 0.35, rad, 40),
      new THREE.MeshBasicMaterial({ color: 0x45c4ff, transparent: true, opacity: 0.22, side: THREE.DoubleSide })
    );
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.08;
    g.add(ring);
    return g;
  }

  function modelIrrigationStation() {
    const g = new THREE.Group();
    bx(g, 5.2, 0.3, 5.2, 0x5c636b, 0, 0.15, 0);
    cy(g, 1.4, 1.5, 3.2, WATER_BLUE, 0, 1.9, 0, 16);
    const arm = new THREE.Group();
    arm.position.y = 3.8;
    bx(arm, 6.4, 0.18, 0.22, STEEL, 0, 0, 0);
    bx(arm, 0.22, 0.18, 6.4, STEEL, 0, 0, 0);
    g.add(arm);
    g.userData.arm = arm;
    const rad = window.L2CFG.BUILDINGS.irrig_stat.r;
    const ring = new THREE.Mesh(
      new THREE.RingGeometry(rad - 0.5, rad, 48),
      new THREE.MeshBasicMaterial({ color: 0x45c4ff, transparent: true, opacity: 0.2, side: THREE.DoubleSide })
    );
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.1;
    g.add(ring);
    const sg = sign('BEWÄSSERUNG', 3.8, 0.8, '#10324a', '#7de2ff');
    sg.position.set(0, 4.7, 0);
    g.add(sg);
    return g;
  }

  // Gewächshaus
  function modelGreenhouse() {
    const g = new THREE.Group();
    bx(g, 9.6, 0.3, 14.4, 0x6f7378, 0, 0.15, 0);
    const glassMat = new THREE.MeshStandardMaterial({
      color: 0xa6e6f5, transparent: true, opacity: 0.42, roughness: 0.15, metalness: 0.2
    });
    const dome = new THREE.Mesh(new THREE.BoxGeometry(8.8, 3.6, 13.6), glassMat);
    dome.position.y = 2.1;
    g.add(dome);
    // Rahmenbögen
    for (let z = -6.4; z <= 6.5; z += 3.2) {
      bx(g, 9.0, 0.18, 0.18, 0xdfe4e8, 0, 3.9, z);
      for (const sx of [-4.4, 4.4]) bx(g, 0.18, 3.8, 0.18, 0xdfe4e8, sx, 2.0, z);
    }
    // Grüne Beete im Inneren
    for (const sx of [-2.4, 0, 2.4]) {
      bx(g, 1.5, 0.5, 11.4, 0x5c422c, sx, 0.55, 0);
      bx(g, 1.2, 0.45, 10.8, 0x42a84c, sx, 0.95, 0);
    }
    const sg = sign('GEWÄCHSHAUS', 4.6, 0.9, '#194a2d', '#9ef7ba');
    sg.position.set(0, 4.6, 7.0);
    g.add(sg);
    return g;
  }

  /* ---- Level-2-Fahrzeuge ---- */
  function modelSprayBuggy() {
    const g = new THREE.Group();
    g.add(blob(4.2, 6.2));
    bx(g, 2.2, 0.5, 4.0, FRAME, 0, 0.72, 0);
    addCab(g, 1.9, 1.25, 1.5, WATER_BLUE, 0, 1.95, -0.9);
    const tk = cy(g, 0.82, 0.82, 2.1, 0x76d4ff, 0, 1.85, 1.0, 16);
    tk.rotation.x = Math.PI / 2;
    // Sprühbalken vorn
    bx(g, 4.6, 0.14, 0.16, STEEL, 0, 0.85, -2.35);
    for (const sx of [-2.0, -1.0, 0, 1.0, 2.0]) cy(g, 0.08, 0.06, 0.22, BRASS, sx, 0.72, -2.35, 8);
    addWheels(g, [[-1.15, -1.1], [1.15, -1.1], [-1.15, 1.3], [1.15, 1.3]], 0.5, 0.4, 2, WATER_DARK);
    addBeacon(g, 0, 2.8, -0.9);
    return g;
  }

  function modelWaterTruck() {
    const g = new THREE.Group();
    g.add(blob(5.2, 9.6));
    bx(g, 2.6, 0.6, 6.2, FRAME, 0, 1.0, 0);
    addCab(g, 2.4, 1.8, 1.9, WATER_BLUE, 0, 2.2, -2.1);
    const tk = cy(g, 1.15, 1.15, 3.9, 0xd8eefc, 0, 2.35, 1.2, 18);
    tk.rotation.x = Math.PI / 2;
    for (const z of [-0.3, 1.2, 2.7]) {
      const r = cy(g, 1.18, 1.18, 0.16, WATER_BLUE, 0, 2.35, z, 18);
      r.rotation.x = Math.PI / 2;
    }
    // Ausklappbarer Sprühbalken
    bx(g, 6.8, 0.18, 0.22, STEEL, 0, 1.1, -3.5);
    for (let sx = -3.0; sx <= 3.01; sx += 1.2) cy(g, 0.09, 0.07, 0.24, BRASS, sx, 0.94, -3.5, 8);
    addWheels(g, [[-1.4, -2], [1.4, -2], [-1.4, 1.1], [1.4, 1.1], [-1.4, 2.5], [1.4, 2.5]], 0.62, 0.5, 2, FRAME);
    addBeacon(g, 0, 3.4, -2.1);
    return g;
  }

  function modelMegaIrrigator() {
    const g = new THREE.Group();
    g.add(blob(6.8, 13));
    bx(g, 3.4, 0.8, 8.6, FRAME, 0, 1.25, 0);
    addCab(g, 3.1, 2.3, 2.4, WATER_DARK, 0, 2.85, -3.0);
    const tk = cy(g, 1.65, 1.65, 5.5, 0x8ad8ff, 0, 3.3, 1.5, 20);
    tk.rotation.x = Math.PI / 2;
    for (const z of [-0.8, 1.5, 3.8]) {
      const r = cy(g, 1.7, 1.7, 0.2, WATER_DARK, 0, 3.3, z, 20);
      r.rotation.x = Math.PI / 2;
    }
    // Breiter Mega-Sprüharm
    bx(g, 11.0, 0.24, 0.28, STEEL, 0, 1.6, -4.9);
    for (let sx = -5.0; sx <= 5.01; sx += 1.66) cy(g, 0.12, 0.09, 0.3, BRASS, sx, 1.38, -4.9, 8);
    addWheels(g, [[-1.9, -3], [1.9, -3], [-1.9, 0], [1.9, 0], [-1.9, 3], [1.9, 3]], 0.85, 0.7, 2, 0x23272b);
    addBeacon(g, 0, 4.25, -3.0);
    return g;
  }

  function modelSeederVehicle() {
    const g = new THREE.Group();
    g.add(blob(5.6, 9.8));
    bx(g, 3.0, 0.65, 6.6, FRAME, 0, 1.05, 0);
    addCab(g, 2.6, 1.9, 2.1, ECO_GREEN, 0, 2.35, -2.0);
    // Saatgut-Trichter
    bx(g, 2.8, 1.5, 3.4, 0xe8d59a, 0, 2.25, 1.3);
    bx(g, 2.9, 0.2, 3.5, ECO_DARK, 0, 3.05, 1.3);
    // Säschar hinten/vorn
    bx(g, 5.8, 0.25, 0.45, ECO_DARK, 0, 0.85, -3.6);
    for (let sx = -2.4; sx <= 2.41; sx += 0.8) bx(g, 0.12, 0.55, 0.24, STEEL, sx, 0.5, -3.6);
    addWheels(g, [[-1.6, -2.0], [1.6, -2.0], [-1.6, 1.2], [1.6, 1.2], [-1.6, 2.6], [1.6, 2.6]], 0.72, 0.58, 2, ECO_DARK);
    addBeacon(g, 0, 3.55, -2.0);
    return g;
  }

  function modelTreePlanter() {
    const g = new THREE.Group();
    g.add(blob(5.4, 9.4));
    bx(g, 2.8, 0.6, 6.4, FRAME, 0, 1.0, 0);
    addCab(g, 2.4, 1.8, 1.9, 0x2d7a47, 0, 2.25, -2.0);
    // Setzling-Gestell hinten mit kleinen Bäumchen
    bx(g, 2.6, 0.4, 3.4, 0x6b4b2e, 0, 1.5, 1.3);
    for (const [sx, sz] of [[-0.7, 0.5], [0.7, 0.5], [-0.7, 2.0], [0.7, 2.0]]) {
      cy(g, 0.08, 0.1, 0.9, 0x6b4b2e, sx, 2.15, sz, 6);
      cy(g, 0.02, 0.48, 1.0, 0x3da34d, sx, 2.95, sz, 7);
    }
    // Pflanzbohrer vorn
    cy(g, 0.22, 0.06, 1.3, STEEL, 0, 0.95, -3.5, 8);
    addWheels(g, [[-1.5, -1.9], [1.5, -1.9], [-1.5, 1.4], [1.5, 1.4]], 0.72, 0.58, 2, 0x2d7a47);
    addBeacon(g, 0, 3.4, -2.0);
    return g;
  }

  function modelHarvesterVehicle() {
    const g = new THREE.Group();
    g.add(blob(5.8, 10.0));
    bx(g, 3.0, 0.7, 6.4, FRAME, 0, 1.1, 0);
    addCab(g, 2.5, 1.9, 2.0, 0xe09f24, 0, 2.45, -1.8);
    // Erntetank hinten
    bx(g, 2.8, 1.6, 3.2, 0xf2c95c, 0, 2.35, 1.4);
    // Rotierende Haspel vorn
    const reel = cy(g, 0.58, 0.58, 4.6, 0xd94826, 0, 0.85, -3.7, 10);
    reel.rotation.z = Math.PI / 2;
    g.userData.brush = reel;
    bx(g, 4.8, 0.24, 0.7, 0x3a3f46, 0, 0.55, -3.5);
    addWheels(g, [[-1.6, -1.8], [1.6, -1.8], [-1.6, 1.6], [1.6, 1.6]], 0.76, 0.62, 2, 0xb87614);
    addBeacon(g, 0, 3.65, -1.8);
    return g;
  }

  function modelWaterTanker() {
    const g = new THREE.Group();
    g.add(blob(4.8, 8.6));
    bx(g, 2.4, 0.6, 5.6, FRAME, 0, 0.95, 0);
    addCab(g, 2.2, 1.65, 1.7, 0x1c6da8, 0, 2.05, -1.9);
    const tk = cy(g, 1.05, 1.05, 3.5, 0x48b8f0, 0, 2.25, 1.1, 18);
    tk.rotation.x = Math.PI / 2;
    bx(g, 0.6, 0.6, 0.08, 0x9de6ff, -1.12, 2.25, 1.1).material = MT(0x9de6ff, { emissive: 0x2288cc });
    addWheels(g, [[-1.25, -1.6], [1.25, -1.6], [-1.25, 1.0], [1.25, 1.0], [-1.25, 2.2], [1.25, 2.2]], 0.56, 0.45, 2, FRAME);
    addBeacon(g, 0, 3.1, -1.9);
    return g;
  }

  function modelL2Vehicle(kind) {
    switch (kind) {
      case 'spray_buggy': return modelSprayBuggy();
      case 'water_truck': return modelWaterTruck();
      case 'mega_irrigator': return modelMegaIrrigator();
      case 'seeder_veh': return modelSeederVehicle();
      case 'tree_planter': return modelTreePlanter();
      case 'harvester': return modelHarvesterVehicle();
      case 'water_tanker': return modelWaterTanker();
      default: return modelSprayBuggy();
    }
  }

  /* ---- Level-2-Roboter ---- */
  function modelL2Robot(kind) {
    const g = new THREE.Group();
    if (kind === 'l2_water_drone') {
      g.add(blob(1.6, 1.6, 0.04));
      cy(g, 0.34, 0.4, 0.24, WATER_BLUE, 0, 0.14, 0, 14);
      cy(g, 0.24, 0.22, 0.32, 0x9de6ff, 0, -0.14, 0, 12);
      g.userData.props = [];
      for (let k = 0; k < 4; k++) {
        const a = k / 4 * TAU + Math.PI / 4, x = Math.cos(a) * 0.65, z = Math.sin(a) * 0.65;
        const arm = bx(g, 0.07, 0.05, 0.72, FRAME, x / 2, 0.16, z / 2);
        arm.rotation.y = -a + Math.PI / 2;
        const pr = new THREE.Group();
        pr.position.set(x, 0.26, z);
        bx(pr, 0.62, 0.016, 0.06, STEEL, 0, 0, 0);
        bx(pr, 0.06, 0.016, 0.62, STEEL, 0, 0, 0);
        g.add(pr);
        g.userData.props.push(pr);
      }
      addLed(g, 0, 0.34, 0.3, 0.06);
      return g;
    }
    const colMap = {
      l2_water_bot: WATER_BLUE,
      l2_seed_bot: ECO_GREEN,
      l2_harvest_bot: 0xe6a628,
      l2_garden_bot: 0x2ca87a,
      l2_trans_bot: 0x4e7aa8,
      l2_tree_bot: 0x2d7a47
    };
    const c = colMap[kind] || WATER_BLUE;
    const big = kind === 'l2_garden_bot' || kind === 'l2_tree_bot';
    const sc = big ? 1.35 : 1.0;
    g.add(blob(1.8 * sc, 2.0 * sc, 0.05));
    cy(g, 0.6 * sc, 0.65 * sc, 0.28 * sc, c, 0, 0.26 * sc, 0, 16);
    cy(g, 0.66 * sc, 0.66 * sc, 0.08 * sc, FRAME, 0, 0.14 * sc, 0, 16);
    // Tank / Aufbau je Rolle
    if (kind === 'l2_water_bot' || kind === 'l2_garden_bot') {
      cy(g, 0.34 * sc, 0.34 * sc, 0.5 * sc, 0x8ad8ff, 0, 0.62 * sc, 0.1 * sc, 12);
      bx(g, 1.3 * sc, 0.08 * sc, 0.08 * sc, STEEL, 0, 0.34 * sc, -0.68 * sc);
    } else if (kind === 'l2_seed_bot' || kind === 'l2_tree_bot') {
      bx(g, 0.7 * sc, 0.48 * sc, 0.6 * sc, 0xe8d59a, 0, 0.6 * sc, 0.05 * sc);
      if (kind === 'l2_tree_bot') cy(g, 0.02, 0.32, 0.65, 0x3da34d, 0, 1.15 * sc, 0.05 * sc, 7);
    } else if (kind === 'l2_harvest_bot' || kind === 'l2_trans_bot') {
      bx(g, 0.85 * sc, 0.45 * sc, 0.85 * sc, 0xd9a84a, 0, 0.58 * sc, 0.08 * sc);
    }
    cy(g, 0.02, 0.02, 0.55 * sc, 0x888, 0.24 * sc, 0.82 * sc, 0.2 * sc, 5);
    addLed(g, 0.24 * sc, 1.12 * sc, 0.2 * sc, 0.08);
    return g;
  }

  /* ---- InstancedMesh-Geometrien für Vegetation & Bäume ---- */
  function createTreeGeometries() {
    const trunk = new THREE.CylinderGeometry(0.18, 0.32, 1.0, 7);
    trunk.translate(0, 0.5, 0);

    const broadleafCrown = new THREE.IcosahedronGeometry(1.0, 1);
    broadleafCrown.scale(1.0, 0.85, 1.0);

    const coniferCrown = new THREE.ConeGeometry(0.95, 2.2, 7);
    coniferCrown.translate(0, 1.1, 0);

    const palmCrown = new THREE.CylinderGeometry(1.15, 0.2, 0.65, 7);
    palmCrown.translate(0, 0.2, 0);

    const fruitCluster = new THREE.IcosahedronGeometry(0.18, 0);

    return { trunk, broadleafCrown, coniferCrown, palmCrown, fruitCluster };
  }

  function createCropGeometry() {
    // Kompaktes 2-Kreuz-Büschel + Fruchtkrone (geringer Vertex-Count für tausende Instanzen)
    const g = new THREE.ConeGeometry(0.45, 0.9, 5);
    g.translate(0, 0.45, 0);
    return g;
  }

  function createGrassTuftGeometry() {
    const g = new THREE.ConeGeometry(0.32, 0.55, 4);
    g.translate(0, 0.27, 0);
    return g;
  }

  return {
    modelWaterPistol,
    modelWaterSilo,
    modelWell,
    modelWorkshop,
    modelHarvestDepot,
    modelSeedShed,
    modelSprinkler,
    modelIrrigationStation,
    modelGreenhouse,
    modelL2Vehicle,
    modelL2Robot,
    createTreeGeometries,
    createCropGeometry,
    createGrassTuftGeometry
  };
};
