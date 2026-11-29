'use strict';
/* ===== Wüstensauger – Level 2: Hauptsteuerung, Übergang, Werkzeuge, Missionen, Admin ===== */
window.createLevel2 = function (G) {
  const {
    $, THREE, scene, cam, hand, ring, P, K, hold, VEH, ROB, VSP, STN, SILO, DEALER, PYR, MUS, HQ, OASIS,
    D, D0, FK, RELP, PL, ITEMS, SILOC, BAGC,
    gh, cleanPct, relCount, recount, markDirty, refreshTerrain, buildPlants, buildStations, buildMuseum,
    makeBelt, syncVeh, syncRobots, batSync, plugUpd, showVac,
    dismount, heliOff, openShop, closeShop, renderShop, renderFleet, openMap, drawMap,
    clamp, lerp, TAU, burst, glint, sfx, toast, fmt, save, hum, eng,
    getS, setS, getMode, setMode, setDirty, getTm, getSaveKey, getEncD, setUplNull,
    cpos, cdir, HEND
  } = G;

  const CFG = window.L2CFG;
  const M = window.createL2Models(G);
  const W = window.createL2World(G, M);
  const V = window.createL2Vehicles(G, M, W);
  const UI = window.createL2UI(G, M, W, V);

  let growthSpeedMul = 1;
  let activeInScene = false;
  let transition = null;
  let cinEl = null;
  let tutClock = 0;
  let missionClock = 0;
  let lastMilestonePct = -1;
  let pistolMeshLv = -1;
  let sowCooldown = 0;
  let refillToastClock = 0;
  let l2AimPt = null;

  /* ---- Standard-Level-2-Spielstand (isoliert unter S.level2) ---- */
  function defaultL2State() {
    const seeds = {};
    seeds[1] = 80; // Start-Grassaatgut für sofortiges Testen nach Übergang
    return {
      oc: CFG.START_OC,
      exchanged: false,
      siloLv: 0,
      siloWater: CFG.WATER_SILO[0].cap,
      pistol: { tank: 0, range: 0, width: 0, power: 0, eff: 0, refill: 0 },
      pistolWater: CFG.PISTOL.tank.val[0],
      toolMode: 'water',     // 'water' | 'sow'
      selectedSeed: 1,       // 1..11
      seeds,
      harvest: {},
      wells: Array.from({ length: STN.length }, () => 0),
      wellWater: Array.from({ length: STN.length }, () => 0),
      convertedVeh: {},
      convertedRob: {},
      ownedVeh: {},
      ownedRob: {},
      buildings: {
        water_pipes: 0,
        seed_store: 0,
        harvest_store: 0,
        auto_sell: 0,
        greenhouse: 0,
        l2_driver: 0,
        l2_solar: 0,
        l2_akku: 0,
        l2_veh_up: 0,
        l2_rob_up: 0
      },
      sprinklers: [],
      trees: [],
      treeSeq: 0,
      timeOfDay: CFG.INITIAL_HOUR,
      mission: 0,
      tut: 0,
      completed: false,
      allSeedsUnlocked: false,
      allVehUnlocked: false,
      allWellsUnlocked: false,
      greenRewardAcc: 0,
      cfg: { va: {}, vz: {}, rz: {} },
      st: {
        watered: 0,
        refills: 0,
        seeded: 0,
        greenCells: 0,
        harvested: 0,
        soldOC: 0,
        greenOC: 0,
        shopVisits: 0,
        converted: 0,
        convertedRob: 0,
        l2VehBought: 0,
        l2RobBought: 0
      },
      grid: null
    };
  }

  function ensureL2State(S) {
    const def = defaultL2State();
    if (!S.level2 || typeof S.level2 !== 'object') {
      S.level2 = def;
      return S.level2;
    }
    const cur = S.level2;
    S.level2 = Object.assign(def, cur);
    S.level2.pistol = Object.assign(def.pistol, cur.pistol || {});
    S.level2.buildings = Object.assign(def.buildings, cur.buildings || {});
    S.level2.cfg = Object.assign({ va: {}, vz: {}, rz: {} }, cur.cfg || {});
    S.level2.st = Object.assign(def.st, cur.st || {});
    S.level2.seeds = Object.assign({ 1: 0 }, cur.seeds || {});
    S.level2.harvest = cur.harvest && typeof cur.harvest === 'object' ? cur.harvest : {};
    S.level2.convertedVeh = cur.convertedVeh && typeof cur.convertedVeh === 'object' ? cur.convertedVeh : {};
    S.level2.convertedRob = cur.convertedRob && typeof cur.convertedRob === 'object' ? cur.convertedRob : {};
    S.level2.ownedVeh = cur.ownedVeh && typeof cur.ownedVeh === 'object' ? cur.ownedVeh : {};
    S.level2.ownedRob = cur.ownedRob && typeof cur.ownedRob === 'object' ? cur.ownedRob : {};
    if (!Array.isArray(S.level2.wells) || S.level2.wells.length !== STN.length) {
      S.level2.wells = Array.from({ length: STN.length }, (_, i) => (cur.wells && cur.wells[i]) | 0);
    }
    if (!Array.isArray(S.level2.wellWater) || S.level2.wellWater.length !== STN.length) {
      S.level2.wellWater = Array.from({ length: STN.length }, (_, i) => (cur.wellWater && cur.wellWater[i]) || 0);
    }
    if (!Array.isArray(S.level2.sprinklers)) S.level2.sprinklers = [];
    if (!Array.isArray(S.level2.trees)) S.level2.trees = [];
    return S.level2;
  }

  function isL2() {
    return (getS().level || 1) === 2;
  }

  function isL1CompleteForQuest() {
    const S = getS();
    return (S.level || 1) === 1 && cleanPct() >= 0.98 && relCount() >= 20;
  }

  function pistolStat(l2, key) {
    const lv = clamp(l2.pistol[key] | 0, 0, CFG.PISTOL[key].val.length - 1);
    return CFG.PISTOL[key].val[lv];
  }

  function showWaterPistol(l2) {
    const lv = Math.max(l2.pistol.tank | 0, l2.pistol.power | 0);
    if (pistolMeshLv === lv && hand.children.length > 0 && hand.userData.isL2Pistol) return;
    while (hand.children.length) hand.remove(hand.children[0]);
    const m = M.modelWaterPistol(lv);
    m.scale.setScalar(0.95);
    hand.add(m);
    hand.userData.isL2Pistol = true;
    pistolMeshLv = lv;
  }

  /* ---- Aktivierung von Level 2 (beim Laden eines L2-Spielstands oder nach Übergang) ---- */
  function activateLevel2Scene(fromLoad) {
    const S = getS();
    const l2 = ensureL2State(S);
    UI.ensureDomElements(selectHotbarSlot, toggleSowMode);

    // Maske bauen & gespeichertes Raster dekodieren
    W.buildPlantableMask();
    if (fromLoad && l2.grid) {
      W.decodeGrid(l2.grid);
      l2.grid = null;
    }

    // Gebäude, Brunnen, Sprenger, Gewächshäuser & Bäume aufbauen
    W.rebuildStructures(l2);
    W.setVisible(true);
    W.applyDayNight(l2, true);
    W.syncTreeInstances(l2);
    W.syncCropAndGrassInstances();

    // Bestehende Flotte sauber auf Parkplatz/Roboter-Bucht abstellen & umgebaute/neue synchronisieren
    V.parkAllLevel1Fleet(l2);
    V.setNewFleetVisible(true);

    // Handwerkzeug auf Wasserpistole umstellen
    pistolMeshLv = -1;
    showWaterPistol(l2);

    // UI aktivieren
    UI.setLevel2UiActive(true);
    UI.renderHotbar(l2);
    UI.showTutorial(l2);
    lastMilestonePct = Math.floor(W.greenPct() * 100);
    activeInScene = true;
    markDirty(0, G.NS, 0, G.NS);
    refreshTerrain(true);
  }

  /* ---- Backup des Level-1-Spielstands (vor Übergang) ---- */
  function backupLevel1Save() {
    const S = getS();
    if ((S.level || 1) !== 1) return;
    try {
      const snap = JSON.parse(JSON.stringify(S));
      snap.level = 1;
      snap.savedAt = Date.now();
      snap.D = getEncD();
      localStorage.setItem(CFG.BACKUP_KEY, JSON.stringify(snap));
    } catch (e) {}
  }

  /* ---- Übergang Level 1 -> Level 2 (einmalig, mit ~10 s Kamerafahrt) ---- */
  function ensureCinOverlay() {
    if (cinEl) return cinEl;
    cinEl = document.createElement('div');
    cinEl.id = 'l2Cin';
    cinEl.hidden = true;
    cinEl.innerHTML = '<div class="l2-cin-bar"><h2>Level 2: Die Wiederbegrünung</h2><p id="l2CinTxt">Du hast die Wüste freigelegt. Jetzt beginnt die Verwandlung in eine grüne, lebendige Welt …</p></div>' +
      '<button type="button" id="l2CinSkip">Kamerafahrt überspringen ⏭</button>';
    document.body.appendChild(cinEl);
    $('l2CinSkip').addEventListener('click', () => {
      if (transition && transition.t < 8.4) transition.t = 8.4;
    });
    return cinEl;
  }

  function startTransition(opts) {
    const o = opts || {};
    const S = getS();
    if (transition) return;
    if (S.level === 2 && !o.forceReset) {
      toast('Du befindest dich bereits in Level 2');
      return;
    }

    // 1. Level-1-Spielstand sichern (vor jeglicher Veränderung)
    if ((S.level || 1) === 1) {
      backupLevel1Save();
    }

    // Optional (Admin): Vollständigen Level-1-Fuhrpark gewähren, bevor er geparkt wird
    if (o.withFullL1Fleet) {
      S.lv.sweep = Math.max(S.lv.sweep, 1);
      S.lv.truck = Math.max(S.lv.truck, 1);
      S.lv.mega = Math.max(S.lv.mega, 0);
      S.lv.crawler = Math.max(S.lv.crawler, 0);
      S.lv.tanker = Math.max(S.lv.tanker, 0);
      S.lv.moto = Math.max(S.lv.moto, 0);
      S.lv.robo = Math.max(S.lv.robo, 2);
      S.lv.robo2 = Math.max(S.lv.robo2, 1);
      S.lv.drone = Math.max(S.lv.drone, 1);
      syncVeh();
      syncRobots();
    }

    // 2. Steuerung & Menüs deaktivieren
    if (getMode() === 'shop') closeShop();
    $('fleet').hidden = true;
    $('mapP').hidden = true;
    $('help').hidden = true;
    $('batP').hidden = true;
    $('adm').hidden = true;
    if (P.mode === 'drive') dismount();
    if (P.mode === 'fly') heliOff();
    if (P.inP && G.exitPyr) G.exitPyr();
    try { if (document.pointerLockElement) document.exitPointerLock(); } catch (e) {}
    hold.m = hold.k = hold.t = false;
    hum(0); eng(0, 0);
    setMode('transition');

    ensureCinOverlay();
    cinEl.hidden = false;
    $('hud').style.visibility = 'hidden';

    // 3. ~10 Sekunden programmatische Kamerafahrt
    transition = {
      t: 0,
      dur: 10.0,
      swapped: false,
      forceReset: !!o.forceReset
    };
    sfx('big');
  }

  function finishTransitionSwap() {
    const S = getS();
    // Verbleibenden Restsand glätten, falls per Admin direkt gestartet wurde
    for (let k = 0; k < D.length; k++) D[k] = 0;
    recount();
    if (PL.H) { PL.H.fill(0); plugUpd(); }

    // Level 2 sauber initialisieren
    S.level = 2;
    if (transition && transition.forceReset) {
      V.clearNewFleet();
      W.clearAllSoil();
      S.level2 = defaultL2State();
    } else {
      S.level2 = defaultL2State();
      W.clearAllSoil();
    }
    // Spieler am Betriebshof vor dem Wassersilo absetzen
    P.x = 2;
    P.z = 8;
    P.y = gh(P.x, P.z);
    P.yaw = Math.PI * 0.85;
    P.pitch = -0.14;
    P.vy = 0;

    activateLevel2Scene(false);
    setDirty(true);
    save();
  }

  function stepTransition(dt) {
    if (!transition) return false;
    transition.t += dt;
    const t = transition.t;
    const fade = $('fade');

    // Kamerafahrt-Wegpunkte (Hof -> Wüste -> Oase -> Pyramide -> zurück zum Hof)
    const keys = [
      { t: 0.0,  p: [32, 18, 42],    l: [0, 4, -12],     txt: 'Der Betriebshof nach der großen Sandräumung …' },
      { t: 2.8,  p: [180, 52, 80],   l: [60, 6, -40],    txt: 'Die freigelegte Landschaft wartet auf Wasser und neues Leben …' },
      { t: 5.6,  p: [350, 38, -110], l: [390, 4, -145],  txt: 'Von der Oase bis zur Pyramide – überall kann Grün entstehen …' },
      { t: 8.2,  p: [190, 72, -390], l: [250, 26, -500], txt: 'Das Wassersilo wird in Betrieb genommen und die Wasserpistole ausgerüstet …' },
      { t: 10.0, p: [14, 10, 22],    l: [16, 5, -24],    txt: 'Willkommen in Level 2: Wiederbegrünung!' }
    ];
    let seg = 0;
    while (seg < keys.length - 2 && t > keys[seg + 1].t) seg++;
    const a = keys[seg], b = keys[seg + 1];
    const u = clamp((t - a.t) / Math.max(0.01, b.t - a.t), 0, 1);
    const sm = u * u * (3 - 2 * u);
    cam.position.set(lerp(a.p[0], b.p[0], sm), lerp(a.p[1], b.p[1], sm), lerp(a.p[2], b.p[2], sm));
    cam.lookAt(lerp(a.l[0], b.l[0], sm), lerp(a.l[1], b.l[1], sm), lerp(a.l[2], b.l[2], sm));
    const txtEl = $('l2CinTxt');
    if (txtEl) txtEl.textContent = a.txt;

    // Überblendung bei 8.0–9.0 s
    if (t >= 8.0 && t < 9.1) {
      fade.classList.add('on');
      if (t >= 8.55 && !transition.swapped) {
        transition.swapped = true;
        finishTransitionSwap();
      }
    } else if (t >= 9.1) {
      fade.classList.remove('on');
    }

    if (t >= transition.dur) {
      fade.classList.remove('on');
      if (!transition.swapped) finishTransitionSwap();
      cinEl.hidden = true;
      $('hud').style.visibility = '';
      transition = null;
      setMode('play');
      toast('Level 2 gestartet! Startkapital: ' + CFG.START_OC + ' Öko-Credits');
      sfx('big');
      return true;
    }
    return true;
  }

  /* ---- Hotbar, Wasserpistole, Säen & Ernten ---- */
  function selectHotbarSlot(slot) {
    if (!isL2()) return;
    const l2 = ensureL2State(getS());
    if (slot === 0) {
      l2.toolMode = 'water';
      sfx('click');
      UI.renderHotbar(l2);
      return;
    }
    const sd = CFG.SEED_BY_ID[slot];
    if (!sd) return;
    const pct = W.greenPct() * 100;
    if (pct < sd.unlockPct && !l2.allSeedsUnlocked) {
      sfx('deny');
      toast(sd.name + ' erst ab ' + sd.unlockPct + ' % Begrünung freigeschaltet');
      return;
    }
    l2.selectedSeed = slot;
    l2.toolMode = 'sow';
    sfx('click');
    UI.renderHotbar(l2);
  }

  function toggleSowMode() {
    if (!isL2()) return;
    const l2 = ensureL2State(getS());
    l2.toolMode = l2.toolMode === 'water' ? 'sow' : 'water';
    sfx('click');
    toast(l2.toolMode === 'sow' ? 'Modus: Säen (' + (CFG.SEED_BY_ID[l2.selectedSeed]?.name || 'Gras') + ')' : 'Modus: Wasserpistole');
    UI.renderHotbar(l2);
  }

  function quickSowAtAim() {
    if (!isL2() || getMode() !== 'play' || P.mode !== 'foot') return;
    const l2 = ensureL2State(getS());
    if (!l2AimPt) {
      toast('Auf freien Boden zielen zum Säen');
      return;
    }
    const sd = CFG.SEED_BY_ID[l2.selectedSeed] || CFG.SEEDS[0];
    if ((l2.seeds[sd.id] | 0) <= 0) {
      sfx('deny');
      toast('Kein ' + sd.name + '-Saatgut mehr – im Shop (Saatgut) kaufen');
      return;
    }
    const rad = sd.isTree ? 2.5 : 3.2;
    const placed = W.sowArea(l2AimPt.x, l2AimPt.z, rad, sd.id, l2, sd.isTree ? 1 : 6);
    if (placed > 0) {
      sfx('click');
      burst(l2AimPt.x, l2AimPt.y + 0.3, l2AimPt.z, sd.isTree ? 8 : 4, sd.color, 2.2, 2.0);
      setDirty(true);
      UI.renderHotbar(l2);
    } else {
      toast(sd.isTree ? 'Hier kann kein Baum gepflanzt werden (Mindestabstand / bepflanzbarer Boden)' : 'Hier ist kein Platz zum Säen');
    }
  }

  function aimL2() {
    cam.getWorldPosition(cpos);
    cam.getWorldDirection(cdir);
    l2AimPt = null;
    if (P.mode !== 'foot') return;
    const l2 = ensureL2State(getS());
    const reach = pistolStat(l2, 'range');
    for (let s = 0.6; s <= reach; s += 0.25) {
      const x = cpos.x + cdir.x * s;
      const y = cpos.y + cdir.y * s;
      const z = cpos.z + cdir.z * s;
      const g = gh(x, z);
      if (y <= g + 0.05) {
        l2AimPt = { x, y: g, z };
        break;
      }
    }
  }

  function actionStepL2(dt) {
    const l2 = ensureL2State(getS());
    const act = hold.m || hold.k || hold.t;
    if (sowCooldown > 0) sowCooldown -= dt;
    if (refillToastClock > 0) refillToastClock -= dt;

    // Automatisches Nachfüllen am Wassersilo oder aktiven Brunnen (verbraucht echtes Wasser!)
    const cap = pistolStat(l2, 'tank');
    const ns = W.nearestWaterSource(l2, P.x, P.z);
    if (P.mode === 'foot' && ns.d < ns.src.r + 2.5 && l2.pistolWater < cap - 0.1) {
      const want = Math.min(cap - l2.pistolWater, pistolStat(l2, 'refill') * dt);
      const got = W.takeWaterFrom(l2, ns.src, want);
      if (got > 0) {
        const wasLow = l2.pistolWater < cap * 0.92;
        l2.pistolWater = Math.min(cap, l2.pistolWater + got);
        if (wasLow && l2.pistolWater >= cap * 0.95) {
          l2.st.refills++;
          sfx('buy');
          toast('Wassertank aufgefüllt (' + ns.src.name + ')');
        }
        if (Math.random() < dt * 8) W.spawnSpray(ns.src.x, gh(ns.src.x, ns.src.z) + 1.4, ns.src.z, 0, 2.2, 0, 0x5ccfff, 1);
        setDirty(true);
      } else if (refillToastClock <= 0) {
        refillToastClock = 3.0;
        toast(ns.src.name + ' ist leer – kurz warten bis Wasser nachgepumpt wird');
      }
    }

    if (P.mode !== 'foot') { hum(0); return; }

    if (act && l2AimPt) {
      if (l2.toolMode === 'sow') {
        if (sowCooldown <= 0) {
          sowCooldown = 0.28;
          quickSowAtAim();
        }
        hum(0);
      } else {
        // Wasserpistole sprühen (KEIN Sandsaugen!)
        const eff = pistolStat(l2, 'eff');
        const pw = pistolStat(l2, 'power');
        const width = pistolStat(l2, 'width');
        const use = 7.5 * eff * (0.65 + pw * 0.25) * dt;
        if (l2.pistolWater >= use) {
          l2.pistolWater -= use;
          W.waterArea(l2AimPt.x, l2AimPt.z, width, pw * dt * 2.4, l2);
          // Sichtbarer Wasserstrahl von Pistole zum Zielpunkt
          const vx = (l2AimPt.x - HEND.x) * 2.6;
          const vy = (l2AimPt.y - HEND.y) * 2.6 + 2.4;
          const vz = (l2AimPt.z - HEND.z) * 2.6;
          W.spawnSpray(HEND.x, HEND.y, HEND.z, vx, vy, vz, 0x58ccff, 3);
          if (Math.random() < dt * 18) {
            W.spawnSpray(l2AimPt.x, l2AimPt.y + 0.15, l2AimPt.z, (Math.random() - 0.5) * 3, 2.0, (Math.random() - 0.5) * 3, 0x9ce6ff, 2);
          }
          hum(0.28, 3);
          setDirty(true);
        } else {
          hum(0);
          if (refillToastClock <= 0) {
            refillToastClock = 2.4;
            sfx('deny');
            toast('Wassertank leer – am Wassersilo oder Brunnen nachfüllen');
          }
        }
      }
    } else {
      hum(0);
    }

    // Zielring für Wasserpistole / Saatgut
    if (l2AimPt && getMode() === 'play') {
      ring.visible = true;
      ring.position.set(l2AimPt.x, l2AimPt.y + 0.08, l2AimPt.z);
      const r = l2.toolMode === 'sow' ? 3.0 : pistolStat(l2, 'width');
      ring.scale.set(r, r, r);
      ring.material.color.setHex(l2.toolMode === 'sow' ? 0x7ef0a6 : 0x48c4ff);
      ring.material.opacity = act ? 0.72 : 0.42;
    } else {
      ring.visible = false;
    }
  }

  /* ---- Hinweis-Text (Fadenkreuz / Interaktion) ---- */
  function scanHintL2() {
    const l2 = ensureL2State(getS());
    if (P.mode === 'drive' && P.veh && P.veh.l2Role) {
      const sp = CFG.L2_VEH[P.veh.l2Role];
      return sp.n + ' · ' + (P.veh.l2Work ? 'Arbeit AN' : 'Arbeit AUS') + ' (F/Klick) · E: Aussteigen' + (sp.mode === 'seed' || sp.mode === 'tree' ? ' · Saat: ' + (CFG.SEED_BY_ID[l2.selectedSeed]?.name || 'Gras') : '');
    }
    const nv = V.nearestDriveableL2Veh();
    if (nv) return 'E: Einsteigen · ' + CFG.L2_VEH[nv.l2Role].n;
    const oldV = V.nearestOldParkedVeh();
    if (oldV) {
      const canConv = !!CFG.CONVERT_VEH[oldV.kind];
      return VSP[oldV.kind].n + (canConv ? ' (Altbestand) · in der Werkstatt beim Mechaniker umbauen' : ' (Altbestand · geparkt)');
    }
    if (Math.hypot(P.x - CFG.WORKSHOP.x, P.z - CFG.WORKSHOP.z) < 12) return 'E: Mechaniker-Werkstatt (Fahrzeuge & Roboter umbauen)';
    if (Math.hypot(P.x - CFG.HARVEST_DEPOT.x, P.z - CFG.HARVEST_DEPOT.z) < 11) return 'E: Erntelager & Verkaufsstation';
    if (Math.hypot(P.x - DEALER.x, P.z - DEALER.z) < 11) return 'E: Öko-Handel & Shop';
    const ns = W.nearestWaterSource(l2, P.x, P.z);
    if (ns.d < ns.src.r + 2.5) {
      const cap = pistolStat(l2, 'tank');
      return ns.src.name + (l2.pistolWater < cap - 0.5 ? ' · Tank wird gefüllt …' : ' · Tank voll (' + fmt(l2.pistolWater) + ' L)');
    }
    // Reife Pflanzen / Apfelbäume in der Nähe?
    const c = W.cellAt(P.x, P.z);
    for (let dj = -2; dj <= 2; dj++) {
      for (let di = -2; di <= 2; di++) {
        const i = clamp(c.i + di, 0, G.NS), j = clamp(c.j + dj, 0, G.NS);
        const k = i + j * G.NV;
        if (W.soilCrop[k] >= 2 && W.soilGrowth[k] >= 250) {
          return 'E: Reife ' + CFG.SEED_BY_ID[W.soilCrop[k]].name + ' ernten';
        }
      }
    }
    for (const tr of l2.trees) {
      if (tr.species === 'apple' && tr.fruitReady && Math.hypot(tr.x - P.x, tr.z - P.z) < 7) {
        return 'E: Reife Äpfel ernten';
      }
    }
    if (l2AimPt) {
      const ac = W.cellAt(l2AimPt.x, l2AimPt.z);
      if (!W.plantable[ac.k]) return 'Befestigte Fläche / Straße – nicht bepflanzbar';
      const cid = W.soilCrop[ac.k];
      if (cid >= 2) {
        const sd = CFG.SEED_BY_ID[cid];
        const gp = Math.round(W.soilGrowth[ac.k] / 255 * 100);
        return sd.name + ' · ' + gp + ' % gewachsen · Feuchte ' + Math.round(W.soilWet[ac.k] / 255 * 100) + ' %';
      }
      const gp = Math.round(W.soilGreen[ac.k] / 255 * 100);
      const wp = Math.round(W.soilWet[ac.k] / 255 * 100);
      return (gp >= 98 ? 'Dauerhaft begrünt ✓' : 'Begrünung ' + gp + ' %') + ' · Feuchte ' + wp + ' % · ' + (l2.toolMode === 'sow' ? 'Linksklick: Säen' : 'Linksklick: Sprühen · R/Rechtsklick: Säen');
    }
    return '';
  }

  /* ---- Interaktion (Taste E / Touch-Nutzen) in Level 2 ---- */
  function useTapL2() {
    if (getMode() !== 'play') return;
    const l2 = ensureL2State(getS());
    if (P.mode === 'drive') {
      const v = P.veh;
      P.mode = 'foot';
      hand.visible = true;
      const w = (CFG.L2_VEH[v.l2Role]?.w || 2.8) + 1.4;
      P.x = v.x - Math.cos(v.yaw) * w;
      P.z = v.z + Math.sin(v.yaw) * w;
      P.y = gh(P.x, P.z);
      P.vy = 0;
      v.v = 0;
      v.l2Work = false;
      P.veh = null;
      hum(0);
      return;
    }
    const nv = V.nearestDriveableL2Veh();
    if (nv) {
      P.mode = 'drive';
      P.veh = nv;
      nv.l2Work = false;
      nv.ai = false;
      hand.visible = false;
      ring.visible = false;
      toast(CFG.L2_VEH[nv.l2Role].n + ' · WASD fahren · F/Klick Arbeit an/aus · E aussteigen');
      sfx('engine', 2);
      return;
    }
    if (Math.hypot(P.x - CFG.WORKSHOP.x, P.z - CFG.WORKSHOP.z) < 12) {
      UI.setShopTab(3);
      openShop();
      return;
    }
    if (Math.hypot(P.x - CFG.HARVEST_DEPOT.x, P.z - CFG.HARVEST_DEPOT.z) < 11) {
      UI.setShopTab(5);
      openShop();
      return;
    }
    if (Math.hypot(P.x - DEALER.x, P.z - DEALER.z) < 11) {
      l2.st.shopVisits++;
      openShop();
      return;
    }
    // Manuelles Ernten in Reichweite
    const got = W.harvestArea(P.x, P.z, 6.0, l2, l2.harvest, W.harvestCap(l2));
    if (got > 0) {
      sfx('coin');
      toast('+' + got + ' geerntet · im Erntelager gespeichert');
      setDirty(true);
      return;
    }
  }

  /* ---- Shop-Kauf, Umtausch, Umbau & Verkauf ---- */
  function handleShopClick(e) {
    const S = getS();
    // Level 1: Übergangsauftrag annehmen
    const startBtn = e.target.closest('button[data-l2start]');
    if (startBtn) {
      startTransition({ withFullL1Fleet: false });
      return true;
    }
    if (!isL2()) return false;
    const l2 = ensureL2State(S);

    // Einmaliger Euro -> OC Umtausch
    const exBtn = e.target.closest('button[data-l2ex]');
    if (exBtn) {
      if (l2.exchanged) return true;
      const eur = Math.floor(S.money || 0);
      const gain = Math.min(CFG.EXCHANGE_MAX_OC, Math.floor(eur / CFG.EXCHANGE_RATE));
      if (gain <= 0) { sfx('deny'); return true; }
      const spentEur = gain * CFG.EXCHANGE_RATE;
      S.money = Math.max(0, S.money - spentEur);
      l2.oc += gain;
      l2.exchanged = true;
      sfx('big');
      toast('Umgetauscht: ' + fmt(spentEur) + ' € → +' + fmt(gain) + ' Öko-Credits!');
      setDirty(true);
      save();
      renderShop();
      return true;
    }

    // Werkstatt-Umbau (ohne Duplikate)
    const convBtn = e.target.closest('button[data-l2conv]');
    if (convBtn) {
      const [kind, id] = convBtn.dataset.l2conv.split(':');
      const ok = kind === 'v' ? V.convertVehicle(id, l2, false) : V.convertRobot(id, l2, false);
      if (ok) { setDirty(true); save(); renderShop(); }
      return true;
    }

    // Einzelne Erntesorte verkaufen
    const sellOne = e.target.closest('button[data-l2sell]');
    if (sellOne) {
      const cid = +sellOne.dataset.l2sell;
      const cnt = l2.harvest[cid] | 0;
      const sd = CFG.SEED_BY_ID[cid];
      if (cnt > 0 && sd) {
        const val = cnt * sd.sellOC;
        l2.oc += val;
        l2.st.soldOC += val;
        l2.harvest[cid] = 0;
        sfx('coin');
        toast('+' + fmt(val) + ' OC für ' + fmt(cnt) + ' × ' + sd.name);
        setDirty(true);
        save();
        renderShop();
      }
      return true;
    }

    // Käufe im Level-2-Shop
    const buyBtn = e.target.closest('button[data-l2buy]');
    if (buyBtn) {
      const parts = buyBtn.dataset.l2buy.split(':');
      const type = parts[0];
      if (type === 'pistol') {
        const key = parts[1];
        const track = CFG.PISTOL[key];
        const nxt = (l2.pistol[key] | 0) + 1;
        if (!track || nxt >= track.cost.length) return true;
        const c = track.cost[nxt];
        if (l2.oc < c) { sfx('deny'); return true; }
        l2.oc -= c;
        l2.pistol[key] = nxt;
        if (key === 'tank') l2.pistolWater = track.val[nxt];
        showWaterPistol(l2);
        sfx('buy');
        toast('Wasserpistole: ' + track.name[nxt]);
      } else if (type === 'silo') {
        const nxt = (l2.siloLv | 0) + 1;
        if (nxt >= CFG.WATER_SILO.length) return true;
        const c = CFG.WATER_SILO[nxt].cost;
        if (l2.oc < c) { sfx('deny'); return true; }
        l2.oc -= c;
        l2.siloLv = nxt;
        W.rebuildStructures(l2);
        sfx('buy');
        toast(CFG.WATER_SILO[nxt].name + ' ausgebaut!');
      } else if (type === 'well') {
        const idx = +parts[1];
        const tier = l2.wells[idx] | 0;
        if (tier >= CFG.WELL_TIERS.length) return true;
        const spec = CFG.WELL_TIERS[tier];
        if (l2.oc < spec.cost) { sfx('deny'); return true; }
        l2.oc -= spec.cost;
        l2.wells[idx] = tier + 1;
        l2.wellWater[idx] = Math.max(l2.wellWater[idx] || 0, spec.cap * 0.5);
        W.rebuildStructures(l2);
        sfx('buy');
        toast('Brunnen ' + (idx + 1) + ': ' + spec.name + ' aktiv!');
      } else if (type === 'seed') {
        const sid = +parts[1];
        const multPack = +parts[2] || 1;
        const sd = CFG.SEED_BY_ID[sid];
        if (!sd) return true;
        const cost = multPack === 5 ? sd.packCost * 4 : sd.packCost * multPack;
        if (l2.oc < cost) { sfx('deny'); return true; }
        l2.oc -= cost;
        l2.seeds[sid] = (l2.seeds[sid] | 0) + sd.packSize * multPack;
        sfx('buy');
        toast('+' + fmt(sd.packSize * multPack) + ' ' + sd.name + '-Saatgut');
        UI.renderHotbar(l2);
      } else if (type === 'veh') {
        const role = parts[1];
        const sp = CFG.L2_VEH[role];
        const cur = l2.ownedVeh[role] | 0;
        if (!sp || cur >= sp.cost.length) return true;
        const c = sp.cost[cur];
        if (l2.oc < c) { sfx('deny'); return true; }
        l2.oc -= c;
        l2.ownedVeh[role] = cur + 1;
        l2.st.l2VehBought++;
        V.syncNewFleet(l2);
        sfx('buy');
        toast(sp.n + ' steht auf dem Betriebshof (E einsteigen)');
      } else if (type === 'rob') {
        const role = parts[1];
        const sp = CFG.L2_ROB[role];
        const cur = l2.ownedRob[role] | 0;
        if (!sp || cur >= sp.cost.length) return true;
        const c = sp.cost[cur];
        if (l2.oc < c) { sfx('deny'); return true; }
        l2.oc -= c;
        l2.ownedRob[role] = cur + 1;
        l2.st.l2RobBought++;
        V.syncNewFleet(l2);
        sfx('buy');
        toast(sp.n + ' gestartet!');
      } else if (type === 'bld') {
        const key = parts[1];
        const bc = CFG.BUILDINGS[key];
        const cur = l2.buildings[key] | 0;
        const maxN = key === 'harvest_store' ? bc.cap.length - 1 : bc.maxCount;
        if (!bc || cur >= maxN) return true;
        const nxtIdx = key === 'harvest_store' ? cur + 1 : cur;
        const c = bc.cost(nxtIdx);
        if (l2.oc < c) { sfx('deny'); return true; }
        l2.oc -= c;
        l2.buildings[key] = cur + 1;
        W.rebuildStructures(l2);
        sfx('buy');
        toast(bc.n + ' ausgebaut!');
      } else if (type === 'sp') {
        const spKey = parts[1];
        const bc = CFG.BUILDINGS[spKey];
        const cur = l2.sprinklers.filter(x => x.type === spKey).length;
        if (!bc || cur >= bc.maxCount) return true;
        const c = bc.cost(cur);
        if (l2.oc < c) { sfx('deny'); return true; }
        // Sinnvolle freie Position am Spieler oder in einem noch trockenen Feld nahe dem Hof
        let px = P.x, pz = P.z;
        const pc = W.cellAt(px, pz);
        if (!W.plantable[pc.k]) {
          const ang = (l2.sprinklers.length * 1.15) % TAU;
          const dist = 48 + l2.sprinklers.length * 9;
          px = Math.cos(ang) * dist;
          pz = Math.sin(ang) * dist;
        }
        l2.oc -= c;
        l2.sprinklers.push({ type: spKey, x: Math.round(px), z: Math.round(pz), active: true });
        W.rebuildStructures(l2);
        sfx('buy');
        toast(bc.n + ' aufgestellt (Radius ' + bc.r + ' m)');
      }
      setDirty(true);
      save();
      renderShop();
      return true;
    }
    return false;
  }

  function sellAllHarvest() {
    if (!isL2()) return false;
    const l2 = ensureL2State(getS());
    const val = W.harvestValueOf(l2.harvest);
    if (val <= 0) return true;
    l2.oc += val;
    l2.st.soldOC += val;
    l2.harvest = {};
    sfx('coin');
    toast('Ernte verkauft: +' + fmt(val) + ' OC');
    setDirty(true);
    save();
    renderShop();
    return true;
  }

  /* ---- Missionen, Meilensteine & Tutorial-Fortschritt ---- */
  function checkMissionsAndMilestones(dt, l2) {
    missionClock += dt;
    if (missionClock >= 1.0) {
      missionClock = 0;
      const pct = W.greenPct();
      const pct100 = Math.floor(pct * 100);

      // Meilenstein-Benachrichtigungen
      if (pct100 > lastMilestonePct) {
        for (const ms of CFG.MILESTONES) {
          if (ms.pct > lastMilestonePct && ms.pct <= pct100 && ms.pct > 0) {
            toast('Meilenstein ' + ms.pct + ' %: ' + ms.label);
            sfx('big');
          }
        }
        lastMilestonePct = pct100;
      }

      // Aktive Mission prüfen
      const m = CFG.MISSIONS[l2.mission | 0];
      if (m && m.ok(l2, pct)) {
        l2.oc += m.rw;
        l2.mission++;
        sfx('big');
        toast('Mission erfüllt: ' + m.t + ' · +' + fmt(m.rw) + ' OC');
        setDirty(true);
      }

      // Level-2-Abschluss bei >= 98 % Begrünung
      if (!l2.completed && pct >= 0.98) {
        l2.completed = true;
        sfx('big');
        toast('GLÜCKWUNSCH! Level 2 abgeschlossen – Die Landschaft ist vollständig begrünt!');
        setDirty(true);
        save();
      }
    }

    // Tutorial-Fortschritt
    if (l2.tut >= 0 && l2.tut < CFG.L2_TUT.length && getMode() !== 'start') {
      tutClock += dt;
      if (tutClock >= 0.4) {
        tutClock = 0;
        const st = CFG.L2_TUT[l2.tut];
        if (st && st.bar) {
          $('tutB').firstElementChild.style.width = Math.round(clamp(st.bar(l2), 0, 1) * 100) + '%';
        }
        if (st && st.ok && st.ok(l2)) {
          sfx('big');
          toast('✓ ' + st.t);
          l2.tut++;
          if (l2.tut >= CFG.L2_TUT.length) l2.tut = -1;
          UI.showTutorial(l2);
          setDirty(true);
        }
      }
    }
  }

  /* ---- Haupt-Update in Level 2 (wird aus index.html update(dt) gerufen) ---- */
  function updateL2(dt, jx, jy) {
    if (transition) {
      stepTransition(dt);
      return true;
    }
    if (!isL2()) return false;
    const S = getS();
    const l2 = ensureL2State(S);
    if (!activeInScene) activateLevel2Scene(true);

    const mode = getMode();
    if (mode === 'play') {
      if (P.mode === 'foot') {
        eng(0, 0);
        G.moveFoot(dt);
        aimL2();
        G.T.hint = scanHintL2();
        actionStepL2(dt);
      } else if (P.mode === 'drive' && P.veh && P.veh.l2Role) {
        V.driveStep(dt, l2, jx, jy);
        G.T.hint = scanHintL2();
      }
      S.pt += dt;
    } else {
      hum(0);
      eng(0, 0);
    }

    // Welt- & Flottensimulation
    W.stepWorld(dt, l2, growthSpeedMul);
    V.updateAllFleet(dt, l2);
    checkMissionsAndMilestones(dt, l2);
    showWaterPistol(l2);

    // Kompass
    if (mode === 'play' || mode === 'start') {
      UI.drawCompass($('cmp'), $('cmp').getContext('2d'), l2);
    }
    return true;
  }

  /* ---- Level-2-Offline-Fortschritt (trennt sauber von L1-Sand/Museum) ---- */
  function offlineL2() {
    if (!isL2()) return false;
    const S = getS();
    const l2 = ensureL2State(S);
    const now = Date.now();
    const sec = Math.min(4 * 3600, (now - (S.savedAt || now)) / 1000);
    if (sec < 60) return true;
    // Wassersilo & Brunnen füllen sich
    const ss = W.siloSpec(l2);
    l2.siloWater = Math.min(ss.cap, l2.siloWater + ss.rate * sec * 0.5);
    for (let i = 0; i < STN.length; i++) {
      const ws = W.wellSpec(l2.wells[i] | 0);
      if (ws) l2.wellWater[i] = Math.min(ws.cap, (l2.wellWater[i] || 0) + ws.rate * sec * 0.5);
    }
    // Gewächshäuser produzieren Offline-Ernte
    const nGh = l2.buildings.greenhouse | 0;
    let ghMade = 0;
    if (nGh > 0) {
      const cap = W.harvestCap(l2);
      const cur = W.totalHarvestIn(l2.harvest);
      ghMade = Math.min(cap - cur, Math.floor(sec * nGh * 0.08));
      if (ghMade > 0) l2.harvest[2] = (l2.harvest[2] || 0) + ghMade;
    }
    const el = $('offl');
    if (el) {
      el.hidden = false;
      el.textContent = 'Level 2 · Während du weg warst (' + Math.round(sec / 60) + ' min): Wassersilo & Brunnen wurden aufgefüllt' + (ghMade > 0 ? ', Gewächshäuser erzeugten +' + fmt(ghMade) + ' Ernte.' : '.');
    }
    return true;
  }

  /* ---- Speichern: kompaktes Raster in S.level2.grid serialisieren ---- */
  function beforeSave() {
    if (!isL2()) return;
    const l2 = ensureL2State(getS());
    l2.grid = W.encodeGrid();
  }

  function afterSave() {
    if (!isL2()) return;
    const S = getS();
    if (S.level2) S.level2.grid = null;
  }

  /* ---- Alle 21 Admin-Schaltflächen für Level 2 ---- */
  function handleAdmin(cmd) {
    const S = getS();
    if (cmd === 'complete_l1') {
      // Echte Welt- & Fortschrittsdaten für Level 1 vollständig abschließen
      for (let k = 0; k < D.length; k++) D[k] = 0;
      recount();
      for (let i = 0; i < 20; i++) S.rel[i] = 1;
      for (const k of RELP) if (FK[k]) { FK[k] = 0; S.fk.push(k); }
      if (PL.H) { PL.H.fill(0); plugUpd(); }
      buildMuseum();
      markDirty(0, G.NS, 0, G.NS);
      refreshTerrain(true);
      setDirty(true);
      save();
      toast('Level 1 abgeschlossen (100 % sauber + 20/20 Relikte) – Händler bietet „Die Wiederbegrünung“!');
      sfx('big');
      return true;
    }
    if (cmd === 'start_l2') {
      startTransition({ withFullL1Fleet: false });
      return true;
    }
    if (cmd === 'start_l2_fleet') {
      startTransition({ withFullL1Fleet: true });
      return true;
    }
    if (cmd === 'restore_l1') {
      try {
        const bak = localStorage.getItem(CFG.BACKUP_KEY);
        if (!bak) {
          sfx('deny');
          toast('Kein gesicherter Level-1-Spielstand vorhanden');
          return true;
        }
        window.__noSave = true;
        localStorage.setItem(getSaveKey(), bak);
        location.reload();
      } catch (e) {
        toast('Wiederherstellung fehlgeschlagen');
      }
      return true;
    }

    // Folgende Befehle gelten in Level 2
    if (!isL2()) {
      sfx('deny');
      toast('Starte zuerst Level 2');
      return true;
    }
    const l2 = ensureL2State(S);

    if (cmd === 'oc100') { l2.oc += 100; toast('+100 Öko-Credits'); }
    else if (cmd === 'oc1000') { l2.oc += 1000; toast('+1.000 Öko-Credits'); }
    else if (cmd === 'oc10000') { l2.oc += 10000; toast('+10.000 Öko-Credits'); }
    else if (cmd === 'fill_silo') {
      l2.siloWater = W.siloSpec(l2).cap;
      for (let i = 0; i < STN.length; i++) {
        const ws = W.wellSpec(l2.wells[i] | 0);
        if (ws) l2.wellWater[i] = ws.cap;
      }
      l2.pistolWater = pistolStat(l2, 'tank');
      toast('Wassersilo, Brunnen & Pistole vollständig gefüllt');
    } else if (cmd === 'unlock_seeds') {
      l2.allSeedsUnlocked = true;
      for (const sd of CFG.SEEDS) l2.seeds[sd.id] = Math.max(l2.seeds[sd.id] | 0, sd.packSize * 2);
      UI.renderHotbar(l2);
      toast('Alle 11 Saatgutsorten freigeschaltet + Vorrat erhalten');
    } else if (cmd === 'unlock_veh') {
      l2.allVehUnlocked = true;
      for (const role in CFG.L2_VEH) l2.ownedVeh[role] = Math.max(l2.ownedVeh[role] | 0, 1);
      for (const role in CFG.L2_ROB) l2.ownedRob[role] = Math.max(l2.ownedRob[role] | 0, 1);
      l2.buildings.l2_driver = Math.max(l2.buildings.l2_driver | 0, 5);
      V.syncNewFleet(l2);
      toast('Alle Level-2-Fahrzeuge & -Roboter freigeschaltet');
    } else if (cmd === 'unlock_wells') {
      l2.allWellsUnlocked = true;
      for (let i = 0; i < STN.length; i++) {
        if ((l2.wells[i] | 0) < 1) l2.wells[i] = 1;
        l2.wellWater[i] = W.wellSpec(l2.wells[i]).cap;
      }
      l2.buildings.water_pipes = 1;
      W.rebuildStructures(l2);
      toast('Alle 12 Brunnen & Wasserleitungen freigeschaltet');
    } else if (cmd === 'convert_all') {
      const n = V.convertAllEligible(l2);
      toast(n > 0 ? n + ' Level-1-Einheiten umgebaut (ohne Duplikate)' : 'Keine weiteren umbaubaren Level-1-Einheiten vorhanden');
    } else if (cmd === 'noon') {
      l2.timeOfDay = 12.5;
      W.applyDayNight(l2, true);
      toast('Tageszeit auf Mittag (12:30) gesetzt');
    } else if (cmd === 'night') {
      l2.timeOfDay = 23.0;
      W.applyDayNight(l2, true);
      toast('Tageszeit auf Nacht (23:00) gesetzt – Wachstum pausiert');
    } else if (cmd === 'speed_grow') {
      growthSpeedMul = growthSpeedMul === 1 ? 10 : growthSpeedMul === 10 ? 30 : 1;
      toast('Pflanzenwachstum: ' + growthSpeedMul + '× Geschwindigkeit');
    } else if (cmd === 'grow_all') {
      W.growAllPlantsNow(l2);
      toast('Alle Pflanzen & Bäume vollständig ausgewachsen!');
    } else if (cmd === 'green25') {
      W.setGreenTarget(0.25, l2);
      toast('Landschaft zu 25 % begrünt');
    } else if (cmd === 'green50') {
      W.setGreenTarget(0.50, l2);
      toast('Landschaft zu 50 % begrünt');
    } else if (cmd === 'green100') {
      W.setGreenTarget(1.0, l2);
      toast('Landschaft zu 100 % begrünt!');
    } else if (cmd === 'complete_l2') {
      W.setGreenTarget(1.0, l2);
      l2.mission = CFG.MISSIONS.length;
      l2.completed = true;
      toast('Level 2 vollständig abgeschlossen!');
      sfx('big');
    } else if (cmd === 'reset_l2') {
      if (P.mode === 'drive') dismount();
      V.clearNewFleet();
      W.clearAllSoil();
      S.level2 = defaultL2State();
      growthSpeedMul = 1;
      activateLevel2Scene(false);
      toast('Level-2-Teststand zurückgesetzt');
    }
    setDirty(true);
    save();
    if (getMode() === 'shop') renderShop();
    if (getMode() === 'fleet') renderFleet();
    sfx('buy');
    return true;
  }

  /* ---- Tastatur, Maus, Flotten- & Karten-Events für Level 2 ---- */
  function handleKeyDown(e) {
    if (!isL2() || getMode() !== 'play') return false;
    const l2 = ensureL2State(getS());
    if (e.code === 'Digit1') { selectHotbarSlot(0); return true; }
    if (e.code === 'Digit2') { selectHotbarSlot(1); return true; }
    if (e.code === 'Digit3') { selectHotbarSlot(2); return true; }
    if (e.code === 'Digit4') { selectHotbarSlot(3); return true; }
    if (e.code === 'Digit5') { selectHotbarSlot(4); return true; }
    if (e.code === 'Digit6') { selectHotbarSlot(5); return true; }
    if (e.code === 'Digit7') { selectHotbarSlot(6); return true; }
    if (e.code === 'Digit8') { selectHotbarSlot(7); return true; }
    if (e.code === 'Digit9') { selectHotbarSlot(8); return true; }
    if (e.code === 'Digit0') { selectHotbarSlot(9); return true; }
    if (e.code === 'KeyR') {
      if (P.mode === 'drive' && P.veh && P.veh.l2Role) {
        // Saatgut für Saatfahrzeug / Baumpflanzmaschine durchschalten
        const isTree = P.veh.l2Role === 'tree_planter';
        const pool = CFG.SEEDS.filter(s => isTree ? s.isTree : !s.isTree);
        const curIdx = Math.max(0, pool.findIndex(s => s.id === l2.selectedSeed));
        const nxt = pool[(curIdx + 1) % pool.length];
        l2.selectedSeed = nxt.id;
        toast('Ausgewählt: ' + nxt.icon + ' ' + nxt.name);
        UI.renderHotbar(l2);
        return true;
      }
      quickSowAtAim();
      return true;
    }
    if (e.code === 'KeyF' && P.mode === 'drive' && P.veh && P.veh.l2Role) {
      P.veh.l2Work = !P.veh.l2Work;
      sfx('click');
      toast(CFG.L2_VEH[P.veh.l2Role].n + ': Arbeit ' + (P.veh.l2Work ? 'AN' : 'AUS'));
      return true;
    }
    return false;
  }

  function handleMouseDown(e) {
    if (!isL2() || getMode() !== 'play') return false;
    if (e.button === 2) {
      quickSowAtAim();
      return true;
    }
    if (e.button === 0 && P.mode === 'drive' && P.veh && P.veh.l2Role) {
      P.veh.l2Work = !P.veh.l2Work;
      sfx('click');
      toast(CFG.L2_VEH[P.veh.l2Role].n + ': Arbeit ' + (P.veh.l2Work ? 'AN' : 'AUS'));
      return true;
    }
    return false;
  }

  function handleFleetClick(e) {
    if (!isL2()) return false;
    const l2 = ensureL2State(getS());
    const b = e.target.closest('button');
    if (!b) return false;
    if (b.dataset.l2ws) {
      $('fleet').hidden = true;
      UI.setShopTab(3);
      openShop();
      return true;
    }
    if (b.dataset.l2va) {
      l2.cfg.va[b.dataset.l2va] = (l2.cfg.va[b.dataset.l2va] === false);
      setDirty(true);
      sfx('click');
      renderFleet();
      return true;
    }
    return false;
  }

  function handleFleetChange(e) {
    if (!isL2()) return false;
    const t = e.target;
    if (t.tagName !== 'SELECT') return false;
    const l2 = ensureL2State(getS());
    const v = +t.value;
    if (t.dataset.l2rz) {
      l2.cfg.rz[t.dataset.l2rz] = v;
      const r = V.activeRobots().find(q => q.id === t.dataset.l2rz);
      if (r) { r.l2State = 'find'; r.l2Wait = 0; }
      setDirty(true); sfx('click'); t.blur(); renderFleet();
      return true;
    }
    if (t.dataset.l2vz) {
      l2.cfg.vz[t.dataset.l2vz] = v;
      const q = V.activeVehicles().find(x => x.id === t.dataset.l2vz);
      if (q) { q.l2State = 'find'; q.l2Wait = 0; }
      setDirty(true); sfx('click'); t.blur(); renderFleet();
      return true;
    }
    return false;
  }

  function handleMapClick(e, zSel) {
    if (!isL2()) return false;
    const b = e.target.closest('button[data-l2mz]');
    if (!b) return false;
    const l2 = ensureL2State(getS());
    const m = b.dataset.l2mz;
    if (m === 'r' || m === 'a') {
      V.activeRobots().forEach(r => { l2.cfg.rz[r.id] = m === 'a' ? -1 : zSel; r.l2State = 'find'; r.l2Wait = 0; });
    }
    if (m === 'v' || m === 'a') {
      V.activeVehicles().forEach(v => { l2.cfg.vz[v.id] = m === 'a' ? -1 : zSel; v.l2State = 'find'; v.l2Wait = 0; });
    }
    setDirty(true);
    sfx('buy');
    toast(m === 'a' ? 'Alle L2-Geräte arbeiten wieder automatisch' : (m === 'r' ? 'L2-Roboter' : 'L2-Fahrer') + ' nach „' + G.ZN[zSel] + '“ geschickt');
    return true;
  }

  function handleTutButton(next) {
    if (!isL2()) return false;
    const l2 = ensureL2State(getS());
    if (next) {
      const st = CFG.L2_TUT[l2.tut];
      if (!st) return true;
      if (st.ok) { l2.tut++; sfx('click'); } else { l2.tut = -1; sfx('big'); }
      if (l2.tut >= CFG.L2_TUT.length) l2.tut = -1;
    } else {
      l2.tut = -1;
      sfx('click');
    }
    UI.showTutorial(l2);
    setDirty(true);
    return true;
  }

  // Rechtsklick-Kontextmenü auf Canvas unterdrücken (für schnelles Säen per Rechtsklick)
  $('gl').addEventListener('contextmenu', e => { if (isL2()) e.preventDefault(); });

  return {
    CFG, M, W, V, UI,
    defaultL2State, ensureL2State, isL2, isL1CompleteForQuest,
    activateLevel2Scene, startTransition,
    updateL2, offlineL2, beforeSave, afterSave,
    handleAdmin, handleKeyDown, handleMouseDown, handleShopClick,
    handleFleetClick, handleFleetChange, handleMapClick, handleTutButton,
    sellAllHarvest, useTapL2, selectHotbarSlot, toggleSowMode, quickSowAtAim,
    terrainColor: (k, r, g, b, sa) => W.terrainColor(k, r, g, b, sa),
    renderShop: (tab) => UI.renderShop(getS(), ensureL2State(getS()), tab),
    renderFleet: () => UI.renderFleet(ensureL2State(getS())),
    fillMapPixels: (mmI, mmX, row, n) => UI.fillMapPixels(mmI, mmX, row, n),
    drawMap: (cv, big, mmC, zSel) => UI.drawMap(cv, big, mmC, ensureL2State(getS()), zSel),
    mapInfoHtml: (zSel) => UI.mapInfoHtml(zSel),
    level1QuestHtml: () => UI.level1TransitionQuestHtml(isL1CompleteForQuest()),
    updateHud: () => {
      const l2 = ensureL2State(getS());
      UI.updateHud(l2, pistolStat(l2, 'tank'), G.T.hint, getMode());
    },
    getGrowthSpeed: () => growthSpeedMul,
    isTransitioning: () => !!transition
  };
};
