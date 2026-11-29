'use strict';
/* ===== Wüstensauger – Level 2: Parkplatz, Umbau (ohne Duplikate), L2-Fahrzeuge & L2-Roboter ===== */
window.createL2Vehicles = function (G, M, W) {
  const {
    THREE, scene, VEH, ROB, VSP, RSP, P, K, SILO, STN,
    gh, solidPush, roadMul, roadWp, clamp, TAU,
    burst, sfx, toast, fmt, eng, hum, noGo, HALF
  } = G;
  const CFG = window.L2CFG;

  // Separate Listen für neu gekaufte L2-Fahrzeuge & L2-Roboter (umgebaute L1-Einheiten bleiben in VEH/ROB ohne Duplikat!)
  const NEW_VEH = [];
  const NEW_ROB = [];

  // Erweiterter Parkplatz (kollisionsfreie Reihen)
  function parkSlot(idx) {
    const col = idx % 7;
    const row = (idx / 7) | 0;
    return {
      x: -36 - col * 9.2,
      z: -24 + row * 11.5
    };
  }

  // Roboter-Parkbucht südlich des Parkplatzes
  function robotBaySlot(idx) {
    const col = idx % 9;
    const row = (idx / 9) | 0;
    return {
      x: -80 + col * 3.0,
      z: 19 + row * 3.2
    };
  }

  // Alle im Level 2 aktiven (umgebauten oder neu gekauften) Fahrzeuge & Roboter
  function activeVehicles() {
    const out = [];
    for (const v of VEH) if (v.l2Role) out.push(v);
    for (const v of NEW_VEH) out.push(v);
    return out;
  }

  function activeRobots() {
    const out = [];
    for (const r of ROB) if (r.l2Role) out.push(r);
    for (const r of NEW_ROB) out.push(r);
    return out;
  }

  function l2VehCap(v, l2) {
    const sp = CFG.L2_VEH[v.l2Role];
    if (!sp) return 100;
    return Math.round(sp.cap * (1 + 0.25 * (l2.buildings.l2_veh_up | 0)));
  }

  function l2VehPower(v, l2) {
    const sp = CFG.L2_VEH[v.l2Role];
    if (!sp) return 1;
    return sp.pw * (1 + 0.3 * (l2.buildings.l2_veh_up | 0));
  }

  function l2VehRad(v, l2) {
    const sp = CFG.L2_VEH[v.l2Role];
    if (!sp) return 4;
    return sp.r * (1 + 0.1 * (l2.buildings.l2_veh_up | 0));
  }

  function l2RobCap(r, l2) {
    const sp = CFG.L2_ROB[r.l2Role];
    if (!sp) return 80;
    return Math.round(sp.cap * (1 + 0.28 * (l2.buildings.l2_rob_up | 0)));
  }

  function l2RobSpd(r, l2) {
    const sp = CFG.L2_ROB[r.l2Role];
    if (!sp) return 4;
    return sp.sp * (1 + 0.15 * (l2.buildings.l2_rob_up | 0));
  }

  function l2RobPow(r, l2) {
    const sp = CFG.L2_ROB[r.l2Role];
    if (!sp) return 1;
    return sp.pw * (1 + 0.32 * (l2.buildings.l2_rob_up | 0));
  }

  function initL2VehFields(v, role, l2) {
    v.l2Role = role;
    v.l2Old = false;
    v.l2Work = false;
    v.l2Tank = l2VehCap(v, l2) * 0.6;
    v.l2Cargo = {};
    v.l2Bat = 1;
    v.l2State = 'find';
    v.l2Tx = v.x;
    v.l2Tz = v.z;
    v.l2Wait = 0;
    v.l2Stuck = 0;
    v.l2Sw = 0;
    v.l2Lx = v.x;
    v.l2Lz = v.z;
    v.l2Done = 0;
    v.l2Chg = false;
    v.l2SeedId = role === 'tree_planter' ? 8 : 1;
    v.ai = false;
    v.suck = false;
    v.v = 0;
  }

  function initL2RobFields(r, role, l2) {
    r.l2Role = role;
    r.l2Old = false;
    r.l2Tank = l2RobCap(r, l2);
    r.l2Cargo = {};
    r.l2Bat = 1;
    r.l2State = 'find';
    r.l2Tx = r.x;
    r.l2Tz = r.z;
    r.l2Wait = 0;
    r.l2T = 0;
    r.l2Done = 0;
    r.l2Chg = false;
    r.l2SeedId = role === 'l2_tree_bot' ? 8 : 1;
  }

  /* ---- Beim Übergang in Level 2: Alle L1-Fahrzeuge & -Roboter sauber abstellen ---- */
  function parkAllLevel1Fleet(l2) {
    let pIdx = 0;
    for (const v of VEH) {
      if (v.kind === 'adm') continue;
      const pos = parkSlot(pIdx++);
      v.x = pos.x;
      v.z = pos.z;
      v.y = gh(pos.x, pos.z);
      v.yaw = Math.PI;
      v.v = 0;
      v.suck = false;
      v.ai = false;
      v.cl = 0;
      v.m.position.set(v.x, v.y, v.z);
      v.m.rotation.set(0, v.yaw, 0, 'YXZ');
      const convRole = l2.convertedVeh && l2.convertedVeh[v.id];
      if (convRole) {
        applyVehicleMeshSwap(v, convRole, l2);
      } else {
        v.l2Role = null;
        v.l2Old = true;
      }
    }

    let rIdx = 0;
    for (const r of ROB) {
      const pos = robotBaySlot(rIdx++);
      r.x = pos.x;
      r.z = pos.z;
      r.y = gh(pos.x, pos.z);
      r.m.position.set(r.x, r.y, r.z);
      r.m.rotation.y = Math.PI;
      const convRole = l2.convertedRob && l2.convertedRob[r.id];
      if (convRole) {
        applyRobotMeshSwap(r, convRole, l2);
      } else {
        r.l2Role = null;
        r.l2Old = true;
      }
    }
    syncNewFleet(l2);
  }

  function applyVehicleMeshSwap(v, role, l2) {
    if (v.m) scene.remove(v.m);
    const nm = M.modelL2Vehicle(role);
    nm.position.set(v.x, gh(v.x, v.z), v.z);
    nm.rotation.set(0, v.yaw, 0, 'YXZ');
    scene.add(nm);
    v.m = nm;
    initL2VehFields(v, role, l2);
  }

  function applyRobotMeshSwap(r, role, l2) {
    if (r.m) scene.remove(r.m);
    const nm = M.modelL2Robot(role);
    nm.position.set(r.x, gh(r.x, r.z), r.z);
    scene.add(nm);
    r.m = nm;
    initL2RobFields(r, role, l2);
  }

  /* ---- Umbau eines bestehenden Level-1-Fahrzeugs (in-place, kein Duplikat) ---- */
  function convertVehicle(vehId, l2, free) {
    const v = VEH.find(q => q.id === vehId);
    if (!v || v.l2Role) return false;
    const rule = CFG.CONVERT_VEH[v.kind];
    if (!rule) return false;
    if (!free && l2.oc < rule.cost) {
      sfx('deny');
      toast('Zu wenig Öko-Credits (' + fmt(rule.cost) + ' OC nötig)');
      return false;
    }
    if (!free) l2.oc -= rule.cost;
    l2.convertedVeh[v.id] = rule.role;
    l2.st.converted = (l2.st.converted || 0) + 1;
    applyVehicleMeshSwap(v, rule.role, l2);
    // Kurz vor der Werkstatt abstellen falls frei, sonst am Stellplatz
    sfx('buy');
    toast(VSP[v.kind].n + ' umgebaut zu: ' + rule.name);
    return true;
  }

  /* ---- Umbau eines bestehenden Level-1-Roboters (in-place, kein Duplikat) ---- */
  function convertRobot(robId, l2, free) {
    const r = ROB.find(q => q.id === robId);
    if (!r || r.l2Role) return false;
    const rule = CFG.CONVERT_ROB[r.kind];
    if (!rule) return false;
    if (!free && l2.oc < rule.cost) {
      sfx('deny');
      toast('Zu wenig Öko-Credits (' + fmt(rule.cost) + ' OC nötig)');
      return false;
    }
    if (!free) l2.oc -= rule.cost;
    l2.convertedRob[r.id] = rule.role;
    l2.st.convertedRob = (l2.st.convertedRob || 0) + 1;
    applyRobotMeshSwap(r, rule.role, l2);
    sfx('buy');
    toast('Roboter umgebaut zu: ' + rule.name);
    return true;
  }

  /* ---- Neu gekaufte Level-2-Fahrzeuge & -Roboter synchronisieren ---- */
  function syncNewFleet(l2) {
    const baseVehSlots = VEH.filter(q => q.kind !== 'adm').length;
    for (const role in CFG.L2_VEH) {
      const want = l2.ownedVeh[role] | 0;
      let have = NEW_VEH.filter(v => v.l2Role === role).length;
      while (have < want) {
        const slot = parkSlot(baseVehSlots + NEW_VEH.length);
        const m = M.modelL2Vehicle(role);
        const y = gh(slot.x, slot.z);
        m.position.set(slot.x, y, slot.z);
        m.rotation.y = Math.PI;
        scene.add(m);
        const v = {
          id: 'l2v_' + role + '_' + (have + 1),
          kind: role,
          isL2New: true,
          m,
          x: slot.x,
          z: slot.z,
          y,
          yaw: Math.PI,
          v: 0,
          st: 0
        };
        initL2VehFields(v, role, l2);
        NEW_VEH.push(v);
        have++;
      }
    }

    const baseRobSlots = ROB.length;
    for (const role in CFG.L2_ROB) {
      const want = l2.ownedRob[role] | 0;
      let have = NEW_ROB.filter(r => r.l2Role === role).length;
      while (have < want) {
        const slot = robotBaySlot(baseRobSlots + NEW_ROB.length);
        const m = M.modelL2Robot(role);
        const y = gh(slot.x, slot.z);
        m.position.set(slot.x, y, slot.z);
        scene.add(m);
        const r = {
          id: 'l2r_' + role + '_' + (have + 1),
          kind: role,
          isL2New: true,
          m,
          x: slot.x,
          z: slot.z,
          y,
          ph: 0
        };
        initL2RobFields(r, role, l2);
        NEW_ROB.push(r);
        have++;
      }
    }
  }

  function setNewFleetVisible(vis) {
    for (const v of NEW_VEH) if (v.m) v.m.visible = vis;
    for (const r of NEW_ROB) if (r.m) r.m.visible = vis;
  }

  function clearNewFleet() {
    for (const v of NEW_VEH) if (v.m) scene.remove(v.m);
    for (const r of NEW_ROB) if (r.m) scene.remove(r.m);
    NEW_VEH.length = 0;
    NEW_ROB.length = 0;
  }

  /* ---- Bewegung für Level-2-Fahrzeuge ---- */
  function moveL2Veh(v, dt, f, s) {
    const sp = CFG.L2_VEH[v.l2Role] || { sp: 9, len: 6, w: 2.8 };
    const vmax = sp.sp * (v.l2Work ? 0.88 : 1.15) * roadMul(v) * (v.l2Bat > 0.05 ? 1 : 0.35);
    const tgt = f * vmax * (f < 0 ? 0.5 : 1);
    v.v += (tgt - v.v) * Math.min(1, dt * (f ? 1.8 : 2.6));
    v.st = (v.st || 0) + (clamp(s, -1, 1) - (v.st || 0)) * Math.min(1, dt * 7);
    v.yaw -= v.st * dt * (0.95 + 0.035 * Math.abs(v.v)) * (v.v >= 0 ? 1 : -1) * clamp(Math.abs(v.v) / 3, 0, 1);
    const fx = -Math.sin(v.yaw), fz = -Math.cos(v.yaw);
    v.x = clamp(v.x + fx * v.v * dt, -HALF + 6, HALF - 6);
    v.z = clamp(v.z + fz * v.v * dt, -HALF + 6, HALF - 6);
    solidPush(v, sp.w * 0.58);
    const gf = gh(v.x + fx * sp.len * 0.4, v.z + fz * sp.len * 0.4);
    const gb = gh(v.x - fx * sp.len * 0.4, v.z - fz * sp.len * 0.4);
    v.y = (gf + gb) * 0.5;
    v.m.position.set(v.x, v.y, v.z);
    v.m.rotation.set(Math.atan2(gf - gb, sp.len * 0.8) * 0.7, v.yaw, v.st * Math.abs(v.v) * 0.006, 'YXZ');

    const U = v.m.userData;
    if (U.wheels) {
      const da = -v.v * dt / (U.wr || 0.6);
      for (const w of U.wheels) w.rotation.x += da;
      for (const w of U.fw) w.rotation.y = -v.st * 0.45;
    }
    if (U.brush) U.brush.rotation.x += dt * (v.l2Work ? 10 : 1.5);
    if (U.beacon) U.beacon.visible = !v.l2Work || (performance.now() * 0.003 % 1) < 0.55;
  }

  /* ---- Arbeitsaktion eines Level-2-Fahrzeugs (Spieler oder KI) ---- */
  function vehWorkStep(v, dt, l2) {
    const sp = CFG.L2_VEH[v.l2Role];
    if (!sp) return;
    const fx = -Math.sin(v.yaw), fz = -Math.cos(v.yaw);
    const nx = v.x + fx * sp.nz, nz = v.z + fz * sp.nz;
    const cap = l2VehCap(v, l2);

    // 1. Wasser nachfüllen an Wassersilo / Brunnen
    if (sp.mode === 'water' || sp.mode === 'tanker') {
      const ns = W.nearestWaterSource(l2, v.x, v.z);
      if (ns.d < ns.src.r + 5 && v.l2Tank < cap - 0.5) {
        const want = Math.min(cap - v.l2Tank, (sp.mode === 'tanker' ? 350 : 160) * dt);
        const got = W.takeWaterFrom(l2, ns.src, want);
        if (got > 0) {
          v.l2Tank += got;
          if (v === P.veh && Math.random() < dt * 4) W.spawnSpray(ns.src.x, gh(ns.src.x, ns.src.z) + 1.5, ns.src.z, 0, 2, 0, 0x55ccff, 1);
        }
      }
    }

    // 2. Erntefahrzeug lädt automatisch am Erntelager ab
    if (sp.mode === 'harvest') {
      if (Math.hypot(v.x - CFG.HARVEST_DEPOT.x, v.z - CFG.HARVEST_DEPOT.z) < 13) {
        const room = W.harvestCap(l2) - W.totalHarvestIn(l2.harvest);
        if (room > 0) {
          for (const k in v.l2Cargo) {
            const amt = v.l2Cargo[k] | 0;
            if (amt <= 0) continue;
            const mv = Math.min(amt, room);
            l2.harvest[k] = (l2.harvest[k] || 0) + mv;
            v.l2Cargo[k] -= mv;
            v.l2Done += mv;
          }
        }
      }
    }

    // 3. Batterie laden (Solar tagsüber bevorzugt!)
    const dayOn = W.isDaylight(l2);
    const nearYard = Math.hypot(v.x, v.z) < 42 || W.nearestWaterSource(l2, v.x, v.z).d < 14;
    if (Math.abs(v.v) > 0.4 || v.l2Work) {
      const akkuMul = 1 + 0.35 * (l2.buildings.l2_akku | 0);
      v.l2Bat = Math.max(0, v.l2Bat - dt / (480 * akkuMul));
    }
    if (v.l2Bat < 0.99 && nearYard && Math.abs(v.v) < 2.5) {
      const rate = dayOn ? (0.045 + (l2.buildings.l2_solar | 0) * 0.01) : 0.008;
      v.l2Bat = Math.min(1, v.l2Bat + rate * dt);
      v.l2Chg = true;
    } else {
      v.l2Chg = false;
    }

    // 4. Aktive Arbeit
    if (!v.l2Work) return;
    if (sp.mode === 'water') {
      const use = (4.5 + sp.r * 0.65) * dt;
      if (v.l2Tank >= use) {
        v.l2Tank -= use;
        const c = W.waterArea(nx, nz, l2VehRad(v, l2), l2VehPower(v, l2) * dt * 2.2, l2);
        v.l2Done += c;
        if (Math.random() < dt * 24 && Math.hypot(P.x - v.x, P.z - v.z) < 95) {
          const sx = (Math.random() - 0.5) * sp.r * 0.8;
          const rx = -fz, rz = fx;
          W.spawnSpray(nx + rx * sx, v.y + 1.1, nz + rz * sx, fx * 2, 1.5, fz * 2, 0x5ccfff, 2);
        }
      } else if (v === P.veh && !v._emptyToast) {
        v._emptyToast = true;
        toast('Wassertank leer – am Wassersilo oder Brunnen nachfüllen');
        setTimeout(() => { v._emptyToast = false; }, 2600);
      }
    } else if (sp.mode === 'seed') {
      v._seedTick = (v._seedTick || 0) + dt;
      if (v._seedTick >= 0.28) {
        v._seedTick = 0;
        const sid = v === P.veh ? (l2.selectedSeed >= 1 && l2.selectedSeed <= 7 ? l2.selectedSeed : 1) : (v.l2SeedId || 1);
        const placed = W.sowArea(nx, nz, l2VehRad(v, l2), sid, l2, 8);
        if (placed > 0) {
          v.l2Done += placed;
          if (Math.hypot(P.x - v.x, P.z - v.z) < 80) burst(nx, v.y + 0.5, nz, 3, 0x78d968, 2.2, 1.8);
        }
      }
    } else if (sp.mode === 'tree') {
      v._treeTick = (v._treeTick || 0) + dt;
      if (v._treeTick >= 0.6) {
        v._treeTick = 0;
        const sid = v === P.veh ? (l2.selectedSeed >= 8 ? l2.selectedSeed : 8) : (v.l2SeedId >= 8 ? v.l2SeedId : 8);
        const placed = W.sowArea(nx, nz, 4.0, sid, l2, 1);
        if (placed > 0) {
          v.l2Done += placed;
          burst(nx, v.y + 0.8, nz, 6, 0x4db856, 2.4, 2.6);
          if (v === P.veh) sfx('click');
        }
      }
    } else if (sp.mode === 'harvest') {
      v._harvTick = (v._harvTick || 0) + dt;
      if (v._harvTick >= 0.25) {
        v._harvTick = 0;
        const got = W.harvestArea(nx, nz, l2VehRad(v, l2), l2, v.l2Cargo, cap);
        if (got > 0) {
          v.l2Done += got;
          burst(nx, v.y + 0.7, nz, 4, 0xf2c95c, 2.2, 2.0);
          if (v === P.veh) sfx('coin');
        }
      }
    }
  }

  /* ---- Spieler fährt ein Level-2-Fahrzeug ---- */
  function driveStep(dt, l2, jx, jy) {
    const v = P.veh;
    if (!v || !v.l2Role) return;
    const f = (K.KeyW || K.ArrowUp ? 1 : 0) - (K.KeyS || K.ArrowDown ? 1 : 0) - jy;
    const s = (K.KeyD || K.ArrowRight ? 1 : 0) - (K.KeyA || K.ArrowLeft ? 1 : 0) + jx;
    moveL2Veh(v, dt, f, s);
    P.x = v.x;
    P.z = v.z;
    P.y = v.y;
    vehWorkStep(v, dt, l2);
    eng(0.06 + 0.03 * Math.min(1, Math.abs(v.v) / 8), Math.abs(v.v));
  }

  /* ---- KI-Steuerung für L2-Fahrer & L2-Roboter ---- */
  function steerTo(v, tx0, tz0, dt) {
    const wp = roadWp(v, tx0, tz0);
    const dx = wp[0] - v.x, dz = wp[1] - v.z;
    let diff = Math.atan2(-dx, -dz) - v.yaw;
    diff = Math.atan2(Math.sin(diff), Math.cos(diff));
    const s = -clamp(diff * 2, -1, 1);
    const ad = Math.abs(diff);
    const f = ad > 1.2 ? 0.25 : ad > 0.6 ? 0.65 : 1;
    return { f, s, d: Math.hypot(tx0 - v.x, tz0 - v.z) };
  }

  function updateAllFleet(dt, l2) {
    const vehs = activeVehicles();
    const robs = activeRobots();

    // Reservierte Ziele gegen Clustering sammeln
    const reserved = [];
    for (const v of vehs) if (v.ai && v.l2State === 'work') reserved.push({ x: v.l2Tx, z: v.l2Tz });
    for (const r of robs) if (r.l2State === 'work') reserved.push({ x: r.l2Tx, z: r.l2Tz });

    // Fahrer-Zuteilung für Level-2-Fahrzeuge
    let freeDrivers = l2.buildings.l2_driver | 0;
    for (const v of vehs) {
      const sp = CFG.L2_VEH[v.l2Role];
      if (!sp) continue;
      if (v === P.veh && P.mode === 'drive') {
        v.ai = false;
        const dv = v.m.userData.drv;
        if (dv) dv.visible = true;
        continue;
      }
      const autoOn = l2.cfg.va[v.id] !== false;
      const isTanker = sp.mode === 'tanker';
      const wantAI = isTanker || (freeDrivers > 0 && autoOn);
      if (!isTanker && wantAI) freeDrivers--;
      v.ai = wantAI;
      const dv = v.m.userData.drv;
      if (dv) dv.visible = v.ai;

      if (!v.ai) {
        v.l2Work = false;
        moveL2Veh(v, dt, 0, 0);
        vehWorkStep(v, dt, l2);
        continue;
      }

      // KI-Logik je Fahrzeugtyp
      const cap = l2VehCap(v, l2);
      const zone = l2.cfg.vz[v.id] !== undefined ? l2.cfg.vz[v.id] : -1;
      let f = 0, s = 0;

      if (v.l2Wait > 0) {
        v.l2Wait -= dt;
        v.l2Work = false;
      } else if (sp.mode === 'tanker') {
        // Wassertransporter: holt Wasser vom Silo und beliefert leere Fahrzeuge oder trockene Brunnen
        if (v.l2Tank < cap * 0.25 && v.l2State !== 'refill') {
          v.l2State = 'refill';
        }
        if (v.l2State === 'refill') {
          const st = steerTo(v, SILO.x - 4, SILO.z + 6, dt);
          f = st.d < 9 ? 0 : st.f; s = st.s;
          if (v.l2Tank >= cap * 0.88 || l2.siloWater < 20) v.l2State = 'find';
        } else if (v.l2State === 'find') {
          let target = null, bestD = 1e9;
          for (const q of vehs) {
            if (q === v || CFG.L2_VEH[q.l2Role]?.mode !== 'water') continue;
            if (q.l2Tank < l2VehCap(q, l2) * 0.45) {
              const d = Math.hypot(q.x - v.x, q.z - v.z);
              if (d < bestD) { bestD = d; target = q; }
            }
          }
          if (target) {
            v._tgt = target;
            v.l2State = 'deliver';
          } else {
            v.l2Wait = 2.0;
          }
        } else if (v.l2State === 'deliver') {
          const t = v._tgt;
          if (!t || t.l2Tank >= l2VehCap(t, l2) * 0.92 || v.l2Tank < 10) {
            v.l2State = 'find';
          } else {
            const st = steerTo(v, t.x, t.z, dt);
            f = st.d < 8 ? 0 : st.f; s = st.s;
            if (st.d < 9) {
              const mv = Math.min(v.l2Tank, l2VehCap(t, l2) - t.l2Tank, 300 * dt);
              v.l2Tank -= mv;
              t.l2Tank += mv;
              v.l2Done += mv;
              if (Math.random() < dt * 8) W.spawnSpray((v.x + t.x) / 2, v.y + 1.4, (v.z + t.z) / 2, 0, 1.5, 0, 0x5ccfff, 1);
            }
          }
        }
      } else {
        // Bewässerungs-, Saat-, Baum- & Erntefahrzeuge
        const needWater = sp.mode === 'water' && v.l2Tank < cap * 0.12;
        const fullHarvest = sp.mode === 'harvest' && W.totalHarvestIn(v.l2Cargo) >= cap * 0.85;
        const lowBat = v.l2Bat < 0.16;

        if ((needWater || lowBat) && v.l2State !== 'refill') v.l2State = 'refill';
        if (fullHarvest && v.l2State !== 'unload') v.l2State = 'unload';

        if (v.l2State === 'refill') {
          v.l2Work = false;
          const ns = W.nearestWaterSource(l2, v.x, v.z);
          const st = steerTo(v, ns.src.x, ns.src.z + 5, dt);
          f = st.d < ns.src.r + 2 ? 0 : st.f; s = st.s;
          if ((!needWater || v.l2Tank >= cap * 0.9) && v.l2Bat >= 0.85) {
            v.l2State = 'find';
          }
        } else if (v.l2State === 'unload') {
          v.l2Work = false;
          const st = steerTo(v, CFG.HARVEST_DEPOT.x, CFG.HARVEST_DEPOT.z - 5, dt);
          f = st.d < 9 ? 0 : st.f; s = st.s;
          if (W.totalHarvestIn(v.l2Cargo) <= 0) v.l2State = 'find';
        } else if (v.l2State === 'find') {
          v.l2Work = false;
          const spot = W.findWorkCell(sp.mode, v.x, v.z, zone, reserved);
          if (spot) {
            v.l2Tx = spot.x;
            v.l2Tz = spot.z;
            v.l2State = 'work';
            reserved.push({ x: spot.x, z: spot.z });
          } else {
            v.l2Wait = 2.5;
          }
        } else if (v.l2State === 'work') {
          const st = steerTo(v, v.l2Tx, v.l2Tz, dt);
          f = st.f; s = st.s;
          v.l2Work = st.d < 16;
          if (st.d < 4.5) v.l2State = 'find';
        }
      }

      moveL2Veh(v, dt, f, s);
      noGo(v);
      vehWorkStep(v, dt, l2);
    }

    // Level-2-Roboter aktualisieren
    const dayOn = W.isDaylight(l2);
    for (const r of robs) {
      const sp = CFG.L2_ROB[r.l2Role];
      if (!sp) continue;
      const cap = l2RobCap(r, l2);
      const speed = l2RobSpd(r, l2) * (r.l2Bat > 0.05 ? 1 : 0.35);
      const pow = l2RobPow(r, l2);
      const zone = l2.cfg.rz[r.id] !== undefined ? l2.cfg.rz[r.id] : -1;
      const akkuMul = 1 + 0.35 * (l2.buildings.l2_akku | 0);
      r.l2Chg = false;

      const moveRob = (tx, tz, spd) => {
        const dx = tx - r.x, dz = tz - r.z, d = Math.hypot(dx, dz);
        if (d < 0.8) return true;
        const step = Math.min(d, spd * dt);
        r.x = clamp(r.x + (dx / d) * step, -HALF + 4, HALF - 4);
        r.z = clamp(r.z + (dz / d) * step, -HALF + 4, HALF - 4);
        r.m.rotation.y = Math.atan2(-dx, -dz);
        r.ph += dt * spd;
        return d - step < 0.9;
      };

      if (r.l2State === 'go' || r.l2State === 'work') {
        r.l2Bat = Math.max(0, r.l2Bat - dt / (260 * akkuMul));
      }

      const needsWater = (sp.role === 'water' || sp.role === 'garden') && r.l2Tank < cap * 0.14;
      const fullHarv = (sp.role === 'harvest' || sp.role === 'garden') && W.totalHarvestIn(r.l2Cargo) >= cap * 0.8;
      const lowBat = r.l2Bat < 0.15;

      if ((needsWater || lowBat) && r.l2State !== 'refill') {
        r.l2State = 'refill';
        r.l2T = 0;
      } else if (fullHarv && r.l2State !== 'unload') {
        r.l2State = 'unload';
        r.l2T = 0;
      }

      if (r.l2Wait > 0) {
        r.l2Wait -= dt;
      } else if (r.l2State === 'refill') {
        const ns = W.nearestWaterSource(l2, r.x, r.z);
        if (moveRob(ns.src.x, ns.src.z + 4.5, speed * 1.15)) {
          if (sp.role === 'water' || sp.role === 'garden') {
            const got = W.takeWaterFrom(l2, ns.src, Math.min(cap - r.l2Tank, 70 * dt));
            r.l2Tank += got;
          }
          const chgRate = dayOn ? (0.08 + (l2.buildings.l2_solar | 0) * 0.015) : 0.015;
          r.l2Bat = Math.min(1, r.l2Bat + chgRate * dt);
          r.l2Chg = r.l2Bat < 0.99;
          const waterOk = !(sp.role === 'water' || sp.role === 'garden') || r.l2Tank >= cap * 0.92;
          if (waterOk && r.l2Bat >= 0.92) r.l2State = 'find';
        }
      } else if (r.l2State === 'unload') {
        if (moveRob(CFG.HARVEST_DEPOT.x, CFG.HARVEST_DEPOT.z - 5, speed * 1.15)) {
          const room = W.harvestCap(l2) - W.totalHarvestIn(l2.harvest);
          for (const k in r.l2Cargo) {
            const amt = r.l2Cargo[k] | 0;
            if (amt <= 0) continue;
            const mv = Math.min(amt, room);
            if (mv > 0) {
              l2.harvest[k] = (l2.harvest[k] || 0) + mv;
              r.l2Cargo[k] -= mv;
              r.l2Done += mv;
            }
          }
          r.l2State = 'find';
        }
      } else if (r.l2State === 'find') {
        if (sp.role === 'transport') {
          // Transportroboter bringt Saatgut / entleert Ernteroboter
          let tgt = null;
          for (const q of robs) {
            if (q !== r && W.totalHarvestIn(q.l2Cargo) >= 8) { tgt = q; break; }
          }
          if (tgt) {
            r._tgt = tgt;
            r.l2Tx = tgt.x; r.l2Tz = tgt.z;
            r.l2State = 'work';
          } else {
            r.l2Wait = 2.0;
          }
        } else {
          const spot = W.findWorkCell(sp.role, r.x, r.z, zone, reserved);
          if (spot) {
            r.l2Tx = spot.x;
            r.l2Tz = spot.z;
            r.l2State = 'go';
            r.l2T = 0;
            reserved.push({ x: spot.x, z: spot.z });
          } else {
            r.l2Wait = 3.0;
          }
        }
      } else if (r.l2State === 'go') {
        r.l2T += dt;
        if (moveRob(r.l2Tx, r.l2Tz, speed) || r.l2T > 45) {
          r.l2State = 'work';
          r.l2T = 0;
        }
      } else if (r.l2State === 'work') {
        r.l2T += dt;
        if (sp.role === 'water' || (sp.role === 'garden' && r.l2Tank > 10)) {
          const use = 3.2 * dt;
          if (r.l2Tank >= use) {
            r.l2Tank -= use;
            const c = W.waterArea(r.x, r.z, sp.r, pow * dt * 2.5, l2);
            r.l2Done += c;
            if (Math.random() < dt * 10 && Math.hypot(P.x - r.x, P.z - r.z) < 75) {
              W.spawnSpray(r.x, r.y + 0.6, r.z, (Math.random() - 0.5) * 3, 1.5, (Math.random() - 0.5) * 3, 0x62d4ff, 1);
            }
          }
        }
        if (sp.role === 'seed' || sp.role === 'garden') {
          if (r.l2T < 0.3) {
            const placed = W.sowArea(r.x, r.z, sp.r, r.l2SeedId || 1, l2, 4);
            if (placed > 0) r.l2Done += placed;
          }
        }
        if (sp.role === 'tree') {
          if (r.l2T < 0.3) {
            const placed = W.sowArea(r.x, r.z, sp.r, r.l2SeedId >= 8 ? r.l2SeedId : 8, l2, 1);
            if (placed > 0) r.l2Done += placed;
          }
        }
        if (sp.role === 'harvest' || sp.role === 'garden') {
          const got = W.harvestArea(r.x, r.z, sp.r, l2, r.l2Cargo, cap);
          if (got > 0) r.l2Done += got;
        }
        if (sp.role === 'transport' && r._tgt) {
          if (moveRob(r._tgt.x, r._tgt.z, speed)) {
            for (const k in r._tgt.l2Cargo) {
              const mv = r._tgt.l2Cargo[k] | 0;
              if (mv > 0) { r.l2Cargo[k] = (r.l2Cargo[k] || 0) + mv; r._tgt.l2Cargo[k] = 0; }
            }
            r._tgt = null;
            r.l2State = 'unload';
          }
        } else if (r.l2T > 3.2) {
          r.l2State = 'find';
        }
      }

      if (!sp.flying) solidPush(r, 0.75);
      noGo(r);
      const ty = gh(r.x, r.z) + (sp.flying ? (r.l2State === 'work' ? 2.2 : 3.6 + Math.sin(performance.now() * 0.003 + r.ph) * 0.25) : 0);
      r.y += (ty - r.y) * Math.min(1, dt * (sp.flying ? 3.5 : 10));
      r.m.position.set(r.x, r.y, r.z);
      const U = r.m.userData;
      if (U.props) for (const b of U.props) b.rotation.y += dt * 38;
      if (U.led) U.led.material.color.setHex(r.l2Chg ? 0x4aa8ff : r.l2State === 'work' ? 0x55ff90 : r.l2State === 'refill' ? 0x45c4ff : 0xffd24a);
    }
  }

  function nearestDriveableL2Veh() {
    let best = null, bd = 6.2;
    for (const v of activeVehicles()) {
      if (CFG.L2_VEH[v.l2Role]?.mode === 'tanker') continue;
      const d = Math.hypot(P.x - v.x, P.z - v.z);
      if (d < bd) { bd = d; best = v; }
    }
    return best;
  }

  function nearestOldParkedVeh() {
    let best = null, bd = 5.5;
    for (const v of VEH) {
      if (!v.l2Old) continue;
      const d = Math.hypot(P.x - v.x, P.z - v.z);
      if (d < bd) { bd = d; best = v; }
    }
    return best;
  }

  function convertAllEligible(l2) {
    let count = 0;
    for (const v of VEH) {
      if (v.l2Old && CFG.CONVERT_VEH[v.kind]) {
        if (convertVehicle(v.id, l2, true)) count++;
      }
    }
    for (const r of ROB) {
      if (r.l2Old && CFG.CONVERT_ROB[r.kind]) {
        if (convertRobot(r.id, l2, true)) count++;
      }
    }
    return count;
  }

  return {
    NEW_VEH, NEW_ROB,
    parkSlot, robotBaySlot,
    activeVehicles, activeRobots,
    l2VehCap, l2VehPower, l2VehRad, l2RobCap, l2RobSpd, l2RobPow,
    parkAllLevel1Fleet, convertVehicle, convertRobot, convertAllEligible,
    syncNewFleet, setNewFleetVisible, clearNewFleet,
    driveStep, updateAllFleet, nearestDriveableL2Veh, nearestOldParkedVeh
  };
};
