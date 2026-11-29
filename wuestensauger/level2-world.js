'use strict';
/* ===== Wüstensauger – Level 2: Boden, Begrünung, Pflanzen, Bäume, Wasser, Tag/Nacht ===== */
window.createL2World = function (G, M) {
  const {
    THREE, scene, sun, hemi, skyG, SKY, sunOffset,
    NS, NV, CS, HALF, D, BH, HH, RP, FLATS, NOSAND, STN, SILO, DEPOT, DEALER,
    PYR, MUS, OASIS, HQ, solids, bld, BELTS,
    gh, bhAt, roadAt, zoneOf, zoneK, markDirty, refreshTerrain,
    vnoise, clamp, lerp, TAU, burst, glint, sfx, toast, fmt, P
  } = G;
  const CFG = window.L2CFG;
  const N = NV * NV;

  // TypedArrays für Boden- & Pflanzenzustand
  const plantable = new Uint8Array(N);
  const soilWet = new Uint8Array(N);      // 0..255 Feuchtigkeit
  const soilGreen = new Uint8Array(N);    // 0..255 Grundbegrünung (255 = dauerhaft grün)
  const soilSeeded = new Uint8Array(N);   // 0/1 Gras gesät
  const soilCrop = new Uint8Array(N);     // 0 = keine Nutzpflanze, 2..7 = Feldpflanze
  const soilGrowth = new Uint8Array(N);   // 0..255 Wachstumsfortschritt (255 = erntereif)
  const soilRewarded = new Uint8Array(N); // 0/1 einmalige Begrünungs-Prämie gezahlt

  const zoneTotal = new Int32Array(9);
  const zoneGreen = new Int32Array(9);
  let totalPlantable = 1;
  let totalGreen = 0;

  // 3D-Gruppen & InstancedMeshes
  const l2Group = new THREE.Group();
  l2Group.visible = false;
  scene.add(l2Group);

  let waterSiloMesh = null;
  let workshopMesh = null;
  let harvestDepotMesh = null;
  let seedShedMesh = null;
  let wellsGroup = null;
  let pipesGroup = null;
  let sprinklersGroup = null;
  let greenhousesGroup = null;
  let yardExtGroup = null;
  const wellMeshes = new Array(STN.length).fill(null);

  // InstancedMeshes für Bäume, Feldpflanzen & Grasbüschel
  const MAX_TREES = 2400;
  const MAX_CROPS = 4200;
  const MAX_GRASS = 3200;
  const treeGeos = M.createTreeGeometries();
  const trunkIM = new THREE.InstancedMesh(treeGeos.trunk, new THREE.MeshStandardMaterial({ color: 0x6e4f34, roughness: 0.92 }), MAX_TREES);
  const broadleafIM = new THREE.InstancedMesh(treeGeos.broadleafCrown, new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.85 }), MAX_TREES);
  const coniferIM = new THREE.InstancedMesh(treeGeos.coniferCrown, new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.86 }), MAX_TREES);
  const palmIM = new THREE.InstancedMesh(treeGeos.palmCrown, new THREE.MeshStandardMaterial({ color: 0x4b8f42, roughness: 0.82 }), MAX_TREES);
  const appleIM = new THREE.InstancedMesh(treeGeos.fruitCluster, new THREE.MeshStandardMaterial({ color: 0xe6392e, roughness: 0.45 }), MAX_TREES);

  const cropIM = new THREE.InstancedMesh(M.createCropGeometry(), new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.8 }), MAX_CROPS);
  const grassIM = new THREE.InstancedMesh(M.createGrassTuftGeometry(), new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.88 }), MAX_GRASS);

  [trunkIM, broadleafIM, coniferIM, palmIM, appleIM, cropIM, grassIM].forEach(im => {
    im.count = 0;
    im.frustumCulled = false;
    im.castShadow = false;
    im.receiveShadow = true;
    l2Group.add(im);
  });
  trunkIM.castShadow = true;
  broadleafIM.castShadow = true;
  coniferIM.castShadow = true;

  // Wasserstrahl-Partikelpool (separat für klares blaues Sprühwasser)
  const WN = 180;
  const wPos = new Float32Array(WN * 3);
  const wVel = new Float32Array(WN * 3);
  const wCol = new Float32Array(WN * 3);
  const wLife = new Float32Array(WN);
  let wNext = 0;
  for (let i = 0; i < WN; i++) wPos[i * 3 + 1] = -999;
  const wGeo = new THREE.BufferGeometry();
  wGeo.setAttribute('position', new THREE.BufferAttribute(wPos, 3));
  wGeo.setAttribute('color', new THREE.BufferAttribute(wCol, 3));
  const wPts = new THREE.Points(wGeo, new THREE.PointsMaterial({ size: 0.42, vertexColors: true, transparent: true, opacity: 0.88, depthWrite: false }));
  wPts.frustumCulled = false;
  l2Group.add(wPts);

  function spawnSpray(x, y, z, vx, vy, vz, colorHex, n) {
    const c = new THREE.Color(colorHex || 0x55ccff);
    for (let k = 0; k < (n || 2); k++) {
      const i = wNext;
      wNext = (wNext + 1) % WN;
      wPos[i * 3] = x + (Math.random() - 0.5) * 0.25;
      wPos[i * 3 + 1] = y + (Math.random() - 0.5) * 0.15;
      wPos[i * 3 + 2] = z + (Math.random() - 0.5) * 0.25;
      wVel[i * 3] = vx + (Math.random() - 0.5) * 1.6;
      wVel[i * 3 + 1] = vy + Math.random() * 0.9;
      wVel[i * 3 + 2] = vz + (Math.random() - 0.5) * 1.6;
      const f = 0.85 + Math.random() * 0.3;
      wCol[i * 3] = c.r * f;
      wCol[i * 3 + 1] = c.g * f;
      wCol[i * 3 + 2] = c.b * f;
      wLife[i] = 0.35 + Math.random() * 0.35;
    }
  }

  function updateSprayParticles(dt) {
    let any = false;
    for (let i = 0; i < WN; i++) {
      if (wLife[i] <= 0) {
        if (wPos[i * 3 + 1] > -900) {
          wPos[i * 3 + 1] = -999;
          any = true;
        }
        continue;
      }
      wLife[i] -= dt;
      wVel[i * 3 + 1] -= 13.5 * dt;
      wPos[i * 3] += wVel[i * 3] * dt;
      wPos[i * 3 + 1] += wVel[i * 3 + 1] * dt;
      wPos[i * 3 + 2] += wVel[i * 3 + 2] * dt;
      any = true;
    }
    if (any) {
      wGeo.attributes.position.needsUpdate = true;
      wGeo.attributes.color.needsUpdate = true;
    }
  }

  /* ---- Bepflanzbarkeits-Maske deterministisch berechnen ---- */
  function buildPlantableMask() {
    plantable.fill(0);
    zoneTotal.fill(0);
    totalPlantable = 0;

    for (let j = 0; j < NV; j++) {
      const z = j * CS - HALF;
      for (let i = 0; i < NV; i++) {
        const x = i * CS - HALF;
        const k = i + j * NV;
        // Weltrand
        if (i < 4 || i > NS - 4 || j < 4 || j > NS - 4) continue;
        // Betriebshof-Mitte & Erweiterung (Werkstatt, Erntelager, Saatgutlager, Parkplatz, Roboter-Bucht)
        if (Math.hypot(x, z) < 38) continue;
        if (x > -104 && x < -26 && z > -36 && z < 36) continue;
        if (Math.hypot(x - CFG.WORKSHOP.x, z - CFG.WORKSHOP.z) < 12) continue;
        if (Math.hypot(x - CFG.HARVEST_DEPOT.x, z - CFG.HARVEST_DEPOT.z) < 11) continue;
        if (Math.hypot(x - CFG.SEED_SHED.x, z - CFG.SEED_SHED.z) < 8) continue;
        // Solarfeld, Museum, Straßenmeisterei, Pyramide, Oasenwasser
        if (Math.hypot(x - 76, z - 64) < 23) continue;
        if (Math.hypot(x - MUS.x, z - MUS.z) < 30) continue;
        if (Math.hypot(x - HQ.x, z - HQ.z) < 24) continue;
        if (Math.abs(x - PYR.x) < 58 && Math.abs(z - PYR.z) < 58) continue;
        if (Math.hypot(x - OASIS.x, z - OASIS.z) < 9.5) continue;
        // Felsen / Ruine / Wrack / Obelisk
        let blocked = false;
        for (let q = 0; q < NOSAND.length; q++) {
          if (Math.hypot(x - NOSAND[q].x, z - NOSAND[q].z) < NOSAND[q].r + 1.5) { blocked = true; break; }
        }
        if (blocked) continue;
        // Außenlager / Brunnen-Plattform
        for (let q = 0; q < STN.length; q++) {
          if (Math.hypot(x - STN[q].x, z - STN[q].z) < 7.5) { blocked = true; break; }
        }
        if (blocked) continue;
        // Fertige Straßen bleiben befahrbar und frei von Pflanzen
        if (roadAt(x, z)) continue;

        plantable[k] = 1;
        zoneTotal[zoneK(k)]++;
        totalPlantable++;
      }
    }
    if (totalPlantable < 1) totalPlantable = 1;
    recountGreen();
  }

  function recountGreen() {
    zoneGreen.fill(0);
    totalGreen = 0;
    for (let k = 0; k < N; k++) {
      if (!plantable[k]) continue;
      if (soilGreen[k] >= 250) {
        zoneGreen[zoneK(k)]++;
        totalGreen++;
      }
    }
  }

  const greenPct = () => totalPlantable > 0 ? clamp(totalGreen / totalPlantable, 0, 1) : 0;
  const zoneGreenPct = z => zoneTotal[z] > 0 ? clamp(zoneGreen[z] / zoneTotal[z], 0, 1) : 1;

  function cellAt(x, z) {
    const i = clamp(Math.round((x + HALF) / CS), 0, NS);
    const j = clamp(Math.round((z + HALF) / CS), 0, NS);
    return { i, j, k: i + j * NV };
  }

  /* ---- Terrain-Farbe in Level 2 (hook in refreshTerrain) ---- */
  function terrainColor(k, br, bg, bb, sandT) {
    const wet = soilWet[k] / 255;
    const grn = soilGreen[k] / 255;
    const crop = soilCrop[k];
    const grow = soilGrowth[k] / 255;
    let r = br, g = bg, b = bb;

    // Feuchte Erde (dunkelbraun-feucht)
    if (wet > 0.02) {
      const wf = clamp(wet * 0.9, 0, 0.85);
      r = lerp(r, 0.28, wf * (1 - grn * 0.65));
      g = lerp(g, 0.21, wf * (1 - grn * 0.65));
      b = lerp(b, 0.15, wf * (1 - grn * 0.65));
    }

    // Begrünung: von zartem Keimgrün zu sattem Wiesengrün mit organischer Variation
    if (grn > 0.01) {
      const ix = k % NV, iz = (k / NV) | 0;
      const v = 0.88 + 0.24 * vnoise(ix * 0.11, iz * 0.11);
      const sproutR = 0.44 * v, sproutG = 0.54 * v, sproutB = 0.22 * v;
      const lushR = 0.20 * v, lushG = 0.50 * v, lushB = 0.17 * v;
      const tr = lerp(sproutR, lushR, grn);
      const tg = lerp(sproutG, lushG, grn);
      const tb = lerp(sproutB, lushB, grn);
      const gf = clamp(grn * 1.12, 0, 1);
      r = lerp(r, tr, gf);
      g = lerp(g, tg, gf);
      b = lerp(b, tb, gf);
      // Feuchtes Gras wirkt tiefer/satter
      if (wet > 0.15) {
        r *= 1 - wet * 0.12;
        g *= 1 - wet * 0.05;
        b *= 1 - wet * 0.10;
      }
    }

    // Gesäte Gras-Sprenkel oder Nutzpflanzen-Beetfarbe
    if (soilSeeded[k] && grn < 0.4) {
      r = lerp(r, 0.34, 0.25);
      g = lerp(g, 0.45, 0.25);
      b = lerp(b, 0.18, 0.25);
    }
    if (crop >= 2) {
      const sd = CFG.SEED_BY_ID[crop];
      if (sd) {
        // Ackerboden unter Nutzpflanzen + leichter Farbakzent bei Reife
        r = lerp(r, 0.26, 0.35 * (1 - grow * 0.5));
        g = lerp(g, 0.20, 0.35 * (1 - grow * 0.5));
        b = lerp(b, 0.13, 0.35 * (1 - grow * 0.5));
        if (grow > 0.5) {
          const cr = ((sd.color >> 16) & 255) / 255;
          const cg = ((sd.color >> 8) & 255) / 255;
          const cb = (sd.color & 255) / 255;
          const cf = (grow - 0.5) * 0.55;
          r = lerp(r, cr, cf);
          g = lerp(g, cg, cf);
          b = lerp(b, cb, cf);
        }
      }
    }

    // Risse ausblenden, sobald Boden feucht oder begrünt ist
    const saOut = Math.max(sandT, clamp(wet * 0.8 + grn * 1.2 + (crop ? 0.6 : 0), 0, 1));
    return [r, g, b, saOut];
  }

  /* ---- Bewässern, Säen, Pflanzen & Ernten ---- */
  function waterArea(x, z, radius, power, l2) {
    const r = Math.max(radius, CS * 0.85);
    const i0 = Math.max(0, Math.floor((x - r + HALF) / CS));
    const i1 = Math.min(NS, Math.ceil((x + r + HALF) / CS));
    const j0 = Math.max(0, Math.floor((z - r + HALF) / CS));
    const j1 = Math.min(NS, Math.ceil((z + r + HALF) / CS));
    let affected = 0;
    for (let j = j0; j <= j1; j++) {
      for (let i = i0; i <= i1; i++) {
        const k = i + j * NV;
        if (!plantable[k]) continue;
        const dd = Math.hypot(i * CS - HALF - x, j * CS - HALF - z);
        if (dd > r) continue;
        const fall = 1 - (dd / r) * 0.45;
        const prev = soilWet[k];
        const add = Math.round(clamp(power * fall * 95, 4, 255));
        const nxt = Math.min(255, prev + add);
        if (nxt > prev) {
          soilWet[k] = nxt;
          if (prev < 40 && nxt >= 40) affected++;
        }
      }
    }
    if (affected > 0 && l2) l2.st.watered += affected;
    markDirty(i0, i1, j0, j1);
    return affected;
  }

  function sowArea(x, z, radius, seedId, l2, maxCount) {
    const sd = CFG.SEED_BY_ID[seedId];
    if (!sd || !l2) return 0;
    let stock = l2.seeds[seedId] | 0;
    if (stock <= 0) return 0;

    // Baum-Pflanzung (separates persistentes Objekt mit Mindestabstand)
    if (sd.isTree) {
      const c = cellAt(x, z);
      if (!plantable[c.k]) return 0;
      // Mindestabstand zu anderen Bäumen: 6.5 m
      for (let t = 0; t < l2.trees.length; t++) {
        const tr = l2.trees[t];
        if (Math.hypot(tr.x - x, tr.z - z) < 6.5) return 0;
      }
      if (l2.trees.length >= MAX_TREES) return 0;
      l2.seeds[seedId] = stock - 1;
      const id = 't' + (++l2.treeSeq);
      l2.trees.push({
        id,
        x: Math.round(x * 10) / 10,
        z: Math.round(z * 10) / 10,
        species: sd.species,
        seedId,
        stage: 0,
        growth: 0,
        size: 0.35,
        trunkRadius: 0.12,
        status: 'growing',
        fruitReady: false,
        fruitTimer: 0
      });
      // Boden am Stamm leicht anfeuchten/markieren
      if (soilWet[c.k] < 60) soilWet[c.k] = 60;
      l2.st.seeded++;
      treesDirty = true;
      markDirty(Math.max(0, c.i - 1), Math.min(NS, c.i + 1), Math.max(0, c.j - 1), Math.min(NS, c.j + 1));
      return 1;
    }

    const r = Math.max(radius, CS * 0.75);
    const i0 = Math.max(0, Math.floor((x - r + HALF) / CS));
    const i1 = Math.min(NS, Math.ceil((x + r + HALF) / CS));
    const j0 = Math.max(0, Math.floor((z - r + HALF) / CS));
    const j1 = Math.min(NS, Math.ceil((z + r + HALF) / CS));
    let placed = 0;
    const lim = Math.min(stock, maxCount || 24);

    for (let j = j0; j <= j1 && placed < lim; j++) {
      for (let i = i0; i <= i1 && placed < lim; i++) {
        const k = i + j * NV;
        if (!plantable[k]) continue;
        if (Math.hypot(i * CS - HALF - x, j * CS - HALF - z) > r) continue;
        if (seedId === 1) {
          // Gras
          if (soilSeeded[k] || soilGreen[k] >= 250) continue;
          soilSeeded[k] = 1;
          placed++;
        } else {
          // Nutzpflanze (2..7)
          if (soilCrop[k] !== 0) continue;
          soilCrop[k] = seedId;
          soilGrowth[k] = 8;
          placed++;
        }
      }
    }
    if (placed > 0) {
      l2.seeds[seedId] = stock - placed;
      l2.st.seeded += placed;
      cropsDirty = true;
      markDirty(i0, i1, j0, j1);
    }
    return placed;
  }

  function harvestArea(x, z, radius, l2, targetBag, maxCap) {
    if (!l2) return 0;
    const bag = targetBag || l2.harvest;
    const cap = maxCap || harvestCap(l2);
    let curTotal = totalHarvestIn(bag);
    if (curTotal >= cap) return 0;

    let harvested = 0;
    // 1. Reife Feldpflanzen
    const r = Math.max(radius, CS * 1.1);
    const i0 = Math.max(0, Math.floor((x - r + HALF) / CS));
    const i1 = Math.min(NS, Math.ceil((x + r + HALF) / CS));
    const j0 = Math.max(0, Math.floor((z - r + HALF) / CS));
    const j1 = Math.min(NS, Math.ceil((z + r + HALF) / CS));
    let anyField = false;

    for (let j = j0; j <= j1 && curTotal < cap; j++) {
      for (let i = i0; i <= i1 && curTotal < cap; i++) {
        const k = i + j * NV;
        const cid = soilCrop[k];
        if (cid < 2 || soilGrowth[k] < 250) continue;
        if (Math.hypot(i * CS - HALF - x, j * CS - HALF - z) > r) continue;
        const sd = CFG.SEED_BY_ID[cid];
        if (!sd) continue;
        bag[cid] = (bag[cid] || 0) + 1;
        curTotal++;
        harvested++;
        anyField = true;
        if (sd.recurring) {
          soilGrowth[k] = 120; // wächst schneller nach
        } else {
          soilCrop[k] = 0;
          soilGrowth[k] = 0;
          // Geerntetes Feld bleibt begrünt
          if (soilGreen[k] < 160) soilGreen[k] = 160;
        }
      }
    }
    if (anyField) {
      cropsDirty = true;
      markDirty(i0, i1, j0, j1);
    }

    // 2. Reife Apfelbäume im Umkreis
    for (let t = 0; t < l2.trees.length && curTotal < cap; t++) {
      const tr = l2.trees[t];
      if (tr.species !== 'apple' || !tr.fruitReady) continue;
      if (Math.hypot(tr.x - x, tr.z - z) > radius + 3.5) continue;
      const yieldAmt = Math.min(3, cap - curTotal);
      bag[8] = (bag[8] || 0) + yieldAmt;
      curTotal += yieldAmt;
      harvested += yieldAmt;
      tr.fruitReady = false;
      tr.fruitTimer = 0;
      treesDirty = true;
    }

    if (harvested > 0) l2.st.harvested += harvested;
    return harvested;
  }

  function totalHarvestIn(obj) {
    let s = 0;
    for (const k in obj) s += obj[k] | 0;
    return s;
  }

  function harvestValueOf(obj) {
    let v = 0;
    for (const k in obj) {
      const sd = CFG.SEED_BY_ID[+k];
      if (sd) v += (obj[k] | 0) * sd.sellOC;
    }
    return v;
  }

  function harvestCap(l2) {
    const lv = clamp(l2.buildings.harvest_store | 0, 0, CFG.BUILDINGS.harvest_store.cap.length - 1);
    return CFG.BUILDINGS.harvest_store.cap[lv];
  }

  function siloSpec(l2) {
    return CFG.WATER_SILO[clamp(l2.siloLv | 0, 0, CFG.WATER_SILO.length - 1)];
  }

  function wellSpec(tier) {
    if (tier <= 0) return null;
    return CFG.WELL_TIERS[clamp(tier - 1, 0, CFG.WELL_TIERS.length - 1)];
  }

  /* ---- Wasserquellen-Abfrage & echter Wasserverbrauch ---- */
  function waterSources(l2) {
    const list = [{ id: 'silo', x: SILO.x, z: SILO.z, r: 11, name: 'Wassersilo', isSilo: true }];
    for (let i = 0; i < STN.length; i++) {
      if ((l2.wells[i] | 0) > 0) {
        list.push({ id: 'well' + i, idx: i, x: STN[i].x, z: STN[i].z, r: 9.5, name: 'Brunnen ' + (i + 1), isSilo: false });
      }
    }
    return list;
  }

  function nearestWaterSource(l2, x, z) {
    const list = waterSources(l2);
    let best = list[0], bd = 1e9;
    for (const s of list) {
      const d = Math.hypot(s.x - x, s.z - z);
      if (d < bd) { bd = d; best = s; }
    }
    return { src: best, d: bd };
  }

  function takeWaterFrom(l2, src, amount) {
    if (amount <= 0) return 0;
    if (src.isSilo) {
      const take = Math.min(l2.siloWater, amount);
      l2.siloWater -= take;
      return take;
    }
    let avail = l2.wellWater[src.idx] || 0;
    let take = Math.min(avail, amount);
    l2.wellWater[src.idx] = avail - take;
    // Mit Wasserleitungen kann ein leerer Brunnen Wasser aus dem Hauptsilo nachziehen
    if (take < amount && (l2.buildings.water_pipes | 0) > 0 && l2.siloWater > 0) {
      const extra = Math.min(l2.siloWater, amount - take);
      l2.siloWater -= extra;
      take += extra;
    }
    return take;
  }

  /* ---- Tag/Nacht-Zyklus (nur Level 2) ---- */
  const skyTopDay = new THREE.Color(0x23689c);
  const skyMidDay = new THREE.Color(0x78b9d6);
  const skyHorDay = new THREE.Color(0xd2e4dc);
  const skyTopDusk = new THREE.Color(0x2d2b54);
  const skyMidDusk = new THREE.Color(0xb85e4c);
  const skyHorDusk = new THREE.Color(0xf0a668);
  const skyTopNight = new THREE.Color(0x060b18);
  const skyMidNight = new THREE.Color(0x101c34);
  const skyHorNight = new THREE.Color(0x1a2844);
  const _cTop = new THREE.Color(), _cMid = new THREE.Color(), _cHor = new THREE.Color(), _cTmp = new THREE.Color();
  let lastSkyUpdate = -999;

  function isDaylight(l2) {
    const h = l2.timeOfDay;
    return h >= CFG.DAY_START_HOUR && h < CFG.DAY_END_HOUR;
  }

  function formatTime(h) {
    const hh = Math.floor(h) % 24;
    const mm = Math.floor((h - Math.floor(h)) * 60);
    return String(hh).padStart(2, '0') + ':' + String(mm).padStart(2, '0');
  }

  function applyDayNight(l2, force) {
    const h = l2.timeOfDay;
    if (!force && Math.abs(h - lastSkyUpdate) < 0.015) return;
    lastSkyUpdate = h;

    // Sonnenhöhe: 06:00 Aufgang (0), 13:00 Zenit (1), 20:00 Untergang (0)
    const dayProg = clamp((h - 6) / 14, 0, 1);
    const elev = Math.sin(dayProg * Math.PI);
    const dayOn = h >= 6 && h < 20;
    const duskAmt = dayOn
      ? clamp(1 - Math.abs(elev - 0.14) / 0.24, 0, 1) * (elev < 0.36 ? 1 : 0)
      : (h >= 20 && h < 21.2 ? clamp(1 - (h - 20) / 1.2, 0, 1) : h >= 4.8 && h < 6 ? clamp((h - 4.8) / 1.2, 0, 1) : 0);
    const dayFactor = dayOn ? clamp(elev * 3.2, 0, 1) : 0;

    _cTop.copy(skyTopNight).lerp(skyTopDay, dayFactor).lerp(skyTopDusk, duskAmt * 0.75);
    _cMid.copy(skyMidNight).lerp(skyMidDay, dayFactor).lerp(skyMidDusk, duskAmt * 0.85);
    _cHor.copy(skyHorNight).lerp(skyHorDay, dayFactor).lerp(skyHorDusk, duskAmt * 0.9);

    // Himmel-Kuppel aktualisieren
    const skyMesh = skyG.children[0];
    if (skyMesh && skyMesh.geometry && skyMesh.geometry.attributes.color) {
      const pos = skyMesh.geometry.attributes.position;
      const col = skyMesh.geometry.attributes.color;
      for (let i = 0; i < pos.count; i++) {
        const y = pos.getY(i) / 700;
        if (y < 0.02) _cTmp.copy(_cHor);
        else if (y < 0.22) _cTmp.copy(_cHor).lerp(_cMid, (y - 0.02) / 0.2);
        else _cTmp.copy(_cMid).lerp(_cTop, Math.min(1, (y - 0.22) / 0.6));
        col.setXYZ(i, _cTmp.r, _cTmp.g, _cTmp.b);
      }
      col.needsUpdate = true;
    }

    // Sonnen-Sprite & Richtungslicht
    const az = (dayProg - 0.5) * Math.PI * 1.15;
    const sunElev = dayOn ? Math.max(0.08, elev * 1.2) : 0.45;
    sunOffset.set(-Math.sin(az) * 115, sunElev * 105, Math.cos(az) * 95);

    const sunSprite = skyG.children[1];
    if (sunSprite) {
      sunSprite.position.copy(sunOffset).normalize().multiplyScalar(640);
      sunSprite.visible = dayOn;
    }

    if (dayOn) {
      sun.color.setHex(duskAmt > 0.3 ? 0xffb878 : 0xfff0d2);
      sun.intensity = lerp(0.55, 2.05, dayFactor);
    } else {
      // Mondlicht (sanftes kühles Blau, sodass Spieler nachts gut navigieren kann)
      sun.color.setHex(0x88a8e0);
      sun.intensity = 0.48;
    }

    if (hemi) {
      hemi.color.copy(_cMid).lerp(new THREE.Color(0xffffff), 0.25);
      hemi.groundColor.setHex(dayOn ? 0x56694a : 0x1a2634);
      hemi.intensity = dayOn ? lerp(0.32, 0.58, dayFactor) : 0.34;
    }

    if (!P.inP) {
      scene.background.copy(_cHor);
      scene.fog.color.copy(_cHor);
      scene.fog.near = dayOn ? 170 : 120;
      scene.fog.far = dayOn ? 840 : 620;
    }
  }

  function restoreLevel1Atmosphere() {
    lastSkyUpdate = -999;
    sunOffset.set(-90, 65, 70);
    sun.color.setHex(0xffdfad);
    sun.intensity = 2.0;
    if (hemi) {
      hemi.color.setHex(0xbddded);
      hemi.groundColor.setHex(0x80634b);
      hemi.intensity = 0.48;
    }
    const skyMesh = skyG.children[0];
    if (skyMesh && skyMesh.geometry && skyMesh.geometry.attributes.color) {
      const pos = skyMesh.geometry.attributes.position;
      const col = skyMesh.geometry.attributes.color;
      const top = new THREE.Color(0x27638e), mid = new THREE.Color(0x88b9c9), hor = new THREE.Color(SKY);
      for (let i = 0; i < pos.count; i++) {
        const y = pos.getY(i) / 700;
        if (y < 0.02) _cTmp.copy(hor);
        else if (y < 0.22) _cTmp.copy(hor).lerp(mid, (y - 0.02) / 0.2);
        else _cTmp.copy(mid).lerp(top, Math.min(1, (y - 0.22) / 0.6));
        col.setXYZ(i, _cTmp.r, _cTmp.g, _cTmp.b);
      }
      col.needsUpdate = true;
    }
    const sunSprite = skyG.children[1];
    if (sunSprite) {
      sunSprite.position.set(-90, 65, 70).normalize().multiplyScalar(640);
      sunSprite.visible = true;
    }
    scene.background.setHex(SKY);
    scene.fog.color.setHex(SKY);
    scene.fog.near = 160;
    scene.fog.far = 820;
  }

  /* ---- Gebäude, Brunnen, Leitungen, Sprenger, Gewächshäuser aufbauen ---- */
  function removeSolidPrefix(prefix) {
    for (let i = solids.length - 1; i >= 0; i--) {
      if (solids[i].id && solids[i].id.startsWith(prefix)) solids.splice(i, 1);
    }
  }

  function rebuildStructures(l2) {
    // 1. Erweiterten Betriebshof & Parkplatz-Bodenbelag (Werkstatt, Roboter-Bucht, Erntelager)
    if (!yardExtGroup) {
      yardExtGroup = new THREE.Group();
      const po = { polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 };
      // Erweiterter Fahrzeugparkplatz nach Westen
      const extPark = new THREE.Mesh(
        new THREE.PlaneGeometry(34, 52),
        new THREE.MeshLambertMaterial(Object.assign({ color: 0x7c786e }, po))
      );
      extPark.rotation.x = -Math.PI / 2;
      extPark.position.set(-90, 0.025, -4);
      yardExtGroup.add(extPark);
      // Roboter-Parkbucht südlich des Parkplatzes
      const robPad = new THREE.Mesh(
        new THREE.PlaneGeometry(30, 18),
        new THREE.MeshLambertMaterial(Object.assign({ color: 0x5c6b68 }, po))
      );
      robPad.rotation.x = -Math.PI / 2;
      robPad.position.set(-68, 0.03, 25);
      yardExtGroup.add(robPad);
      const rsg = G.sign('ROBOTER-PARKBUCHT', 5.2, 1.0, '#17322e', '#86f2ab');
      rsg.position.set(-68, 3.6, 16);
      yardExtGroup.add(rsg);
      G.cy(yardExtGroup, 0.08, 0.1, 3.4, 0x3a3f46, -68, 1.7, 16, 8);
      l2Group.add(yardExtGroup);
    }

    // 2. Wassersilo (ersetzt optisch das Hauptsilo in Level 2)
    if (waterSiloMesh) l2Group.remove(waterSiloMesh);
    waterSiloMesh = M.modelWaterSilo(l2.siloLv);
    waterSiloMesh.position.set(SILO.x, 0, SILO.z);
    waterSiloMesh.rotation.y = Math.atan2(-SILO.x, -SILO.z);
    l2Group.add(waterSiloMesh);
    if (bld.silo) bld.silo.visible = false;

    // 3. Werkstatt + Mechaniker
    if (!workshopMesh) {
      workshopMesh = M.modelWorkshop();
      workshopMesh.position.set(CFG.WORKSHOP.x, 0, CFG.WORKSHOP.z);
      workshopMesh.rotation.y = Math.PI;
      l2Group.add(workshopMesh);
      removeSolidPrefix('l2_ws');
      solids.push({ id: 'l2_ws', x: CFG.WORKSHOP.x, z: CFG.WORKSHOP.z + 1.2, hx: 8.2, hz: 4.8 });
    }

    // 4. Erntelager & Verkaufsstation
    if (!harvestDepotMesh) {
      harvestDepotMesh = M.modelHarvestDepot();
      harvestDepotMesh.position.set(CFG.HARVEST_DEPOT.x, 0, CFG.HARVEST_DEPOT.z);
      harvestDepotMesh.rotation.y = Math.PI;
      l2Group.add(harvestDepotMesh);
      removeSolidPrefix('l2_hd');
      solids.push({ id: 'l2_hd', x: CFG.HARVEST_DEPOT.x, z: CFG.HARVEST_DEPOT.z + 0.8, hx: 6.2, hz: 4.2 });
    }

    // 5. Saatgutlager (sichtbar ab Kauf)
    if (seedShedMesh) { l2Group.remove(seedShedMesh); seedShedMesh = null; removeSolidPrefix('l2_ss'); }
    if ((l2.buildings.seed_store | 0) > 0) {
      seedShedMesh = M.modelSeedShed();
      seedShedMesh.position.set(CFG.SEED_SHED.x, 0, CFG.SEED_SHED.z);
      seedShedMesh.rotation.y = Math.PI;
      l2Group.add(seedShedMesh);
      solids.push({ id: 'l2_ss', x: CFG.SEED_SHED.x, z: CFG.SEED_SHED.z, hx: 3.8, hz: 2.8 });
    }

    // 6. Brunnen an Außenlagern
    if (wellsGroup) l2Group.remove(wellsGroup);
    wellsGroup = new THREE.Group();
    removeSolidPrefix('l2_well');
    for (let i = 0; i < STN.length; i++) {
      wellMeshes[i] = null;
      const tier = l2.wells[i] | 0;
      const q = STN[i];
      const y = gh(q.x, q.z);
      if (tier > 0) {
        const wm = M.modelWell(tier);
        wm.position.set(q.x, y, q.z);
        wellsGroup.add(wm);
        wellMeshes[i] = wm;
        solids.push({ id: 'l2_well' + i, x: q.x, z: q.z, hx: 3.2, hz: 3.2 });
      } else {
        // Dezente Markierung für noch nicht zum Brunnen aufgerüstetes Außenlager
        const beacon = new THREE.Mesh(
          new THREE.CylinderGeometry(0.22, 0.22, 10, 8),
          new THREE.MeshBasicMaterial({ color: 0x45c4ff, transparent: true, opacity: 0.32 })
        );
        beacon.position.set(q.x, y + 5, q.z);
        wellsGroup.add(beacon);
      }
    }
    l2Group.add(wellsGroup);

    // 7. Wasserleitungen zwischen Wassersilo & aktiven Brunnen
    if (pipesGroup) l2Group.remove(pipesGroup);
    pipesGroup = new THREE.Group();
    if ((l2.buildings.water_pipes | 0) > 0) {
      const pipeMat = G.MT(0x2f9ae0, { roughness: 0.45, metalness: 0.4 });
      for (let i = 0; i < STN.length; i++) {
        if ((l2.wells[i] | 0) <= 0) continue;
        const q = STN[i];
        const p0 = new THREE.Vector3(SILO.x, 0.6, SILO.z);
        const p1 = new THREE.Vector3(q.x, gh(q.x, q.z) + 0.6, q.z);
        const len = p0.distanceTo(p1);
        const seg = new THREE.Mesh(new THREE.CylinderGeometry(0.2, 0.2, len, 6), pipeMat);
        seg.position.copy(p0).lerp(p1, 0.5);
        seg.position.y = Math.max(seg.position.y, gh(seg.position.x, seg.position.z) + 0.45);
        seg.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), p1.clone().sub(p0).normalize());
        pipesGroup.add(seg);
      }
    }
    l2Group.add(pipesGroup);

    // 8. Rasensprenger & Auto-Bewässerungsstationen
    if (sprinklersGroup) l2Group.remove(sprinklersGroup);
    sprinklersGroup = new THREE.Group();
    for (const sp of l2.sprinklers) {
      const m = sp.type === 'irrig_stat' ? M.modelIrrigationStation() : M.modelSprinkler(sp.type === 'sprinkler_l');
      m.position.set(sp.x, gh(sp.x, sp.z), sp.z);
      sp._mesh = m;
      sprinklersGroup.add(m);
    }
    l2Group.add(sprinklersGroup);

    // 9. Gewächshäuser
    if (greenhousesGroup) l2Group.remove(greenhousesGroup);
    greenhousesGroup = new THREE.Group();
    removeSolidPrefix('l2_gh');
    const nGh = l2.buildings.greenhouse | 0;
    for (let i = 0; i < nGh; i++) {
      const gx = 48 + (i % 2) * 14;
      const gz = -28 - Math.floor(i / 2) * 18;
      const gm = M.modelGreenhouse();
      gm.position.set(gx, gh(gx, gz), gz);
      greenhousesGroup.add(gm);
      solids.push({ id: 'l2_gh' + i, x: gx, z: gz, hx: 4.8, hz: 7.2 });
    }
    l2Group.add(greenhousesGroup);

    // Alte Level-1-Fließbänder und Stationen in Level 2 ausblenden
    for (const b of BELTS) if (b.m) b.m.visible = false;
  }

  /* ---- InstancedMesh-Updates für Bäume, Nutzpflanzen & Gras ---- */
  const _mat = new THREE.Matrix4();
  const _pos = new THREE.Vector3();
  const _quat = new THREE.Quaternion();
  const _scl = new THREE.Vector3();
  const _col = new THREE.Color();
  let treesDirty = true;
  let cropsDirty = true;
  let grassDirty = true;
  let foliageClock = 0;

  function syncTreeInstances(l2) {
    treesDirty = false;
    let nt = 0, nb = 0, nc = 0, np = 0, na = 0;
    for (let idx = 0; idx < l2.trees.length && nt < MAX_TREES; idx++) {
      const tr = l2.trees[idx];
      const y = gh(tr.x, tr.z);
      const sc = clamp(tr.size, 0.25, 2.2);
      const h = (tr.species === 'conifer' ? 4.2 : tr.species === 'palm' ? 5.2 : 3.2) * sc;
      const r = Math.max(0.28, tr.trunkRadius * 2.1 * sc);
      _quat.setFromEuler(new THREE.Euler(0, (idx * 1.618) % TAU, 0));

      // Stamm
      _pos.set(tr.x, y - 0.1, tr.z);
      _scl.set(r, h, r);
      _mat.compose(_pos, _quat, _scl);
      trunkIM.setMatrixAt(nt++, _mat);

      // Krone nach Art
      if (tr.species === 'conifer') {
        _pos.set(tr.x, y + h * 0.42, tr.z);
        _scl.set(sc * 1.45, sc * 2.15, sc * 1.45);
        _mat.compose(_pos, _quat, _scl);
        coniferIM.setMatrixAt(nc, _mat);
        coniferIM.setColorAt(nc, _col.setHex(0x27623d));
        nc++;
      } else if (tr.species === 'palm') {
        _pos.set(tr.x, y + h - 0.2, tr.z);
        _scl.set(sc * 1.9, sc * 1.1, sc * 1.9);
        _mat.compose(_pos, _quat, _scl);
        palmIM.setMatrixAt(np++, _mat);
      } else {
        // Apfelbaum & Laubbaum
        _pos.set(tr.x, y + h + sc * 0.55, tr.z);
        const cr = tr.species === 'apple' ? sc * 1.55 : sc * 2.05;
        _scl.set(cr, cr * 0.9, cr);
        _mat.compose(_pos, _quat, _scl);
        broadleafIM.setMatrixAt(nb, _mat);
        broadleafIM.setColorAt(nb, _col.setHex(tr.species === 'apple' ? 0x45943c : 0x357d3b));
        nb++;

        // Sichtbare rote Äpfel wenn erntereif
        if (tr.species === 'apple' && tr.fruitReady && na + 3 < MAX_TREES) {
          for (let f = 0; f < 3; f++) {
            const ang = f / 3 * TAU + idx;
            _pos.set(tr.x + Math.cos(ang) * cr * 0.65, y + h + sc * 0.35, tr.z + Math.sin(ang) * cr * 0.65);
            _scl.setScalar(sc * 1.15);
            _mat.compose(_pos, _quat, _scl);
            appleIM.setMatrixAt(na++, _mat);
          }
        }
      }
    }
    trunkIM.count = nt;
    broadleafIM.count = nb;
    coniferIM.count = nc;
    palmIM.count = np;
    appleIM.count = na;
    trunkIM.instanceMatrix.needsUpdate = true;
    broadleafIM.instanceMatrix.needsUpdate = true;
    if (broadleafIM.instanceColor) broadleafIM.instanceColor.needsUpdate = true;
    coniferIM.instanceMatrix.needsUpdate = true;
    if (coniferIM.instanceColor) coniferIM.instanceColor.needsUpdate = true;
    palmIM.instanceMatrix.needsUpdate = true;
    appleIM.instanceMatrix.needsUpdate = true;
  }

  function syncCropAndGrassInstances() {
    cropsDirty = false;
    grassDirty = false;
    const pi = clamp(Math.round((P.x + HALF) / CS), 0, NS);
    const pj = clamp(Math.round((P.z + HALF) / CS), 0, NS);
    const radC = 72; // ~220 m Sichtweite um den Spieler für dichte Pflanzen
    const i0 = Math.max(0, pi - radC), i1 = Math.min(NS, pi + radC);
    const j0 = Math.max(0, pj - radC), j1 = Math.min(NS, pj + radC);

    let nc = 0, ng = 0;
    for (let j = j0; j <= j1; j++) {
      for (let i = i0; i <= i1; i++) {
        const k = i + j * NV;
        const cid = soilCrop[k];
        if (cid >= 2 && nc < MAX_CROPS) {
          const sd = CFG.SEED_BY_ID[cid];
          if (sd) {
            const g = soilGrowth[k] / 255;
            const wx = i * CS - HALF, wz = j * CS - HALF, wy = HH[k];
            const hSc = 0.25 + g * (cid === 4 ? 1.55 : cid === 7 ? 0.95 : 1.15);
            const wSc = 0.45 + g * (cid === 7 ? 1.45 : 0.85);
            _pos.set(wx, wy - 0.04, wz);
            _quat.setFromEuler(new THREE.Euler(0, ((i * 37 + j * 91) % 314) * 0.02, 0));
            _scl.set(wSc, hSc, wSc);
            _mat.compose(_pos, _quat, _scl);
            cropIM.setMatrixAt(nc, _mat);
            // Reife Pflanzen leuchten in Frucht-/Blütenfarbe
            _col.setHex(g >= 0.96 ? sd.color : g > 0.45 ? sd.accent : 0x5aa84c);
            cropIM.setColorAt(nc, _col);
            nc++;
          }
        } else if (soilGreen[k] >= 120 && ng < MAX_GRASS && ((i * 7 + j * 13) % 5 === 0)) {
          const g = soilGreen[k] / 255;
          const wx = i * CS - HALF + (((i * 19) % 7) - 3) * 0.22;
          const wz = j * CS - HALF + (((j * 23) % 7) - 3) * 0.22;
          const wy = HH[k];
          _pos.set(wx, wy - 0.05, wz);
          _quat.setFromEuler(new THREE.Euler(0, ((i * 17 + j * 29) % 628) * 0.01, 0));
          _scl.set(0.6 + g * 0.7, 0.45 + g * 0.95, 0.6 + g * 0.7);
          _mat.compose(_pos, _quat, _scl);
          grassIM.setMatrixAt(ng, _mat);
          _col.setHex((i + j) % 2 ? 0x3f9c46 : 0x52b04d);
          grassIM.setColorAt(ng, _col);
          ng++;
        }
      }
    }
    cropIM.count = nc;
    grassIM.count = ng;
    cropIM.instanceMatrix.needsUpdate = true;
    if (cropIM.instanceColor) cropIM.instanceColor.needsUpdate = true;
    grassIM.instanceMatrix.needsUpdate = true;
    if (grassIM.instanceColor) grassIM.instanceColor.needsUpdate = true;
  }

  /* ---- Haupt-Simulationstritt für Boden, Pflanzen, Bäume, Wasser, Sprenger ---- */
  let simSlice = 0;
  let simAcc = 0;
  let spAcc = 0;
  let ghAcc = 0;
  let autoSellAcc = 0;
  let lastPlayerCellX = 0, lastPlayerCellZ = 0;
  const NUM_SLICES = 8;

  function stepWorld(dt, l2, speedMul) {
    // 1. Tageszeit & Atmosphäre
    l2.timeOfDay = (l2.timeOfDay + (dt * 24) / CFG.DAY_CYCLE_SEC) % 24;
    const dayOn = isDaylight(l2);
    applyDayNight(l2, false);

    // 2. Wassersilo & Brunnen pumpen automatisch
    const ss = siloSpec(l2);
    l2.siloWater = Math.min(ss.cap, l2.siloWater + ss.rate * dt);
    if (waterSiloMesh && waterSiloMesh.userData.fill) {
      const fi = waterSiloMesh.userData.fill;
      const fr = Math.max(0.03, clamp(l2.siloWater / ss.cap, 0, 1)) * fi.h;
      fi.m.scale.y = fr;
      fi.m.position.y = fi.y0 + fr / 2;
    }

    for (let i = 0; i < STN.length; i++) {
      const tier = l2.wells[i] | 0;
      if (tier <= 0) continue;
      const ws = wellSpec(tier);
      l2.wellWater[i] = Math.min(ws.cap, (l2.wellWater[i] || 0) + ws.rate * dt);
      const wm = wellMeshes[i];
      if (wm && wm.userData.fill) {
        const fi = wm.userData.fill;
        const fr = Math.max(0.03, clamp(l2.wellWater[i] / ws.cap, 0, 1)) * fi.h;
        fi.m.scale.y = fr;
        fi.m.position.y = fi.y0 + fr / 2;
      }
    }

    // 3. Rasensprenger & Auto-Bewässerungsstationen
    spAcc += dt;
    for (const sp of l2.sprinklers) {
      if (sp._mesh && sp._mesh.userData.arm) {
        sp._mesh.userData.arm.rotation.y += dt * (sp.active ? 2.6 : 0.2);
      }
      if (sp.active && Math.random() < dt * 7 && Math.hypot(P.x - sp.x, P.z - sp.z) < 70) {
        const ang = Math.random() * TAU;
        const rad = sp.type === 'irrig_stat' ? 9 : sp.type === 'sprinkler_l' ? 6 : 3.5;
        spawnSpray(sp.x, gh(sp.x, sp.z) + 1.5, sp.z, Math.cos(ang) * rad, 3.5, Math.sin(ang) * rad, 0x6cd8ff, 1);
      }
    }
    if (spAcc >= 1.2) {
      const stepDt = spAcc;
      spAcc = 0;
      for (const sp of l2.sprinklers) {
        const cfg = CFG.BUILDINGS[sp.type];
        if (!cfg) continue;
        const need = cfg.waterRate * stepDt;
        const ns = nearestWaterSource(l2, sp.x, sp.z);
        const maxDist = (l2.buildings.water_pipes | 0) > 0 ? 900 : 110;
        if (ns.d <= maxDist) {
          const got = takeWaterFrom(l2, ns.src, need);
          sp.active = got >= need * 0.25;
          if (sp.active) {
            waterArea(sp.x, sp.z, cfg.r, 0.55 * (got / need), l2);
          }
        } else {
          sp.active = false;
        }
      }
    }

    // 4. Gewächshäuser produzieren auch nachts (brauchen etwas Silo-Wasser)
    const nGh = l2.buildings.greenhouse | 0;
    if (nGh > 0) {
      ghAcc += dt * nGh * CFG.BUILDINGS.greenhouse.prodRate * (speedMul || 1);
      if (ghAcc >= 1) {
        const qty = Math.floor(ghAcc);
        ghAcc -= qty;
        const cap = harvestCap(l2);
        const cur = totalHarvestIn(l2.harvest);
        if (cur < cap && l2.siloWater >= qty * 4) {
          l2.siloWater -= qty * 4;
          // Produziert höchste freigeschaltete Feldpflanze (2..7)
          const pct = greenPct() * 100;
          let bestId = 2;
          for (const s of CFG.SEEDS) {
            if (!s.isTree && s.id >= 2 && (pct >= s.unlockPct || l2.allSeedsUnlocked)) bestId = s.id;
          }
          const add = Math.min(qty, cap - cur);
          l2.harvest[bestId] = (l2.harvest[bestId] || 0) + add;
          l2.st.harvested += add;
        }
      }
    }

    // 5. Automatische Verkaufsstation
    if ((l2.buildings.auto_sell | 0) > 0) {
      autoSellAcc += dt;
      if (autoSellAcc >= 12) {
        autoSellAcc = 0;
        const val = harvestValueOf(l2.harvest);
        if (val > 0) {
          l2.oc += val;
          l2.st.soldOC += val;
          l2.harvest = {};
          toast('Auto-Verkauf: +' + fmt(val) + ' OC');
        }
      }
    }

    // 6. Boden- & Pflanzen-Simulation (gestaffelt in 8 Slices für stabile 60 FPS)
    simAcc += dt;
    if (simAcc >= 0.25) {
      const sliceDt = simAcc * NUM_SLICES; // effektive verstrichene Zeit für diesen Slice
      simAcc = 0;
      const j0 = Math.floor((simSlice * NV) / NUM_SLICES);
      const j1 = Math.floor(((simSlice + 1) * NV) / NUM_SLICES);
      simSlice = (simSlice + 1) % NUM_SLICES;

      const gMul = speedMul || 1;
      const evapDay = dayOn ? 2.1 : 0.75; // langsames Austrocknen, nachts schwächer
      let dirtyMinI = NS, dirtyMaxI = 0, dirtyMinJ = NS, dirtyMaxJ = 0, anyDirty = false;
      let newGreenRewards = 0;

      for (let j = j0; j < j1; j++) {
        for (let i = 0; i < NV; i++) {
          const k = i + j * NV;
          if (!plantable[k]) continue;
          let wet = soilWet[k];
          let grn = soilGreen[k];
          const cid = soilCrop[k];
          if (wet === 0 && grn === 0 && cid === 0) continue;

          let changed = false;

          // Wachstum NUR bei Tageslicht + Feuchtigkeit
          if (dayOn && wet > 18) {
            // Grundbegrünung (schneller wenn Gras gesät)
            if (grn < 255) {
              const rate = soilSeeded[k] ? (255 / 20) : (255 / 55); // Gras ~20s, reines Wasser ~55s
              const add = Math.max(1, Math.round(rate * sliceDt * gMul * (0.5 + wet / 255 * 0.7)));
              const ng = Math.min(255, grn + add);
              if (ng !== grn) {
                if (grn < 250 && ng >= 250) {
                  zoneGreen[zoneK(k)]++;
                  totalGreen++;
                  l2.st.greenCells++;
                  if (!soilRewarded[k]) {
                    soilRewarded[k] = 1;
                    newGreenRewards++;
                  }
                }
                soilGreen[k] = ng;
                grn = ng;
                changed = true;
              }
            }

            // Nutzpflanze wächst bei Tageslicht
            if (cid >= 2 && soilGrowth[k] < 255) {
              const sd = CFG.SEED_BY_ID[cid];
              if (sd && wet >= sd.waterNeed * 180) {
                const add = Math.max(1, Math.round((255 / sd.growthSec) * sliceDt * gMul));
                const ng = Math.min(255, soilGrowth[k] + add);
                if (ng !== soilGrowth[k]) {
                  soilGrowth[k] = ng;
                  cropsDirty = true;
                  changed = true;
                }
              }
            }
          }

          // Langsame Verdunstung (auf dauerhaftem Grün langsamer)
          if (wet > 0) {
            const ev = Math.max(1, Math.round(evapDay * (grn >= 250 ? 0.55 : 1.0) * sliceDt));
            const nw = Math.max(0, wet - ev);
            if (nw !== wet) {
              soilWet[k] = nw;
              changed = true;
            }
          }

          if (changed) {
            anyDirty = true;
            if (i < dirtyMinI) dirtyMinI = i;
            if (i > dirtyMaxI) dirtyMaxI = i;
            if (j < dirtyMinJ) dirtyMinJ = j;
            if (j > dirtyMaxJ) dirtyMaxJ = j;
          }
        }
      }

      // Einmalige Begrünungs-Prämie (1 OC pro 12 neu dauerhaft begrünter Zellen)
      if (newGreenRewards > 0) {
        l2.greenRewardAcc = (l2.greenRewardAcc || 0) + newGreenRewards;
        const payout = Math.floor(l2.greenRewardAcc / 12);
        if (payout > 0) {
          l2.greenRewardAcc -= payout * 12;
          l2.oc += payout;
          l2.st.greenOC = (l2.st.greenOC || 0) + payout;
        }
        grassDirty = true;
      }

      if (anyDirty) {
        markDirty(dirtyMinI, dirtyMaxI, dirtyMinJ, dirtyMaxJ);
      }

      // Bäume simulieren (wachsen bei Tageslicht, spenden Begrünung & Früchte)
      if (l2.trees.length > 0 && dayOn) {
        const treeDt = 0.25 * gMul;
        let tChanged = false;
        for (let t = 0; t < l2.trees.length; t++) {
          const tr = l2.trees[t];
          const sd = CFG.SEED_BY_ID[tr.seedId] || CFG.SEED_BY_KEY[tr.species];
          if (!sd) continue;
          const c = cellAt(tr.x, tr.z);
          const moist = soilWet[c.k] > 15 || soilGreen[c.k] >= 200 || tr.stage >= 1;
          if (tr.growth < 1 && moist) {
            tr.growth = Math.min(1, tr.growth + (treeDt / sd.growthSec) * (soilWet[c.k] > 40 ? 1.35 : 0.7));
            const nStage = tr.growth >= 0.99 ? 3 : tr.growth >= 0.6 ? 2 : tr.growth >= 0.25 ? 1 : 0;
            const nSize = 0.35 + tr.growth * 1.15;
            if (nStage !== tr.stage || Math.abs(nSize - tr.size) > 0.06) {
              tr.stage = nStage;
              tr.size = Math.round(nSize * 100) / 100;
              tr.trunkRadius = Math.round((0.12 + tr.growth * 0.24) * 100) / 100;
              tr.status = tr.stage >= 3 ? 'mature' : 'growing';
              tChanged = true;
            }
          }
          // Ausgewachsene Apfelbäume bilden wiederkehrend Früchte
          if (tr.species === 'apple' && tr.stage >= 3 && !tr.fruitReady) {
            tr.fruitTimer = (tr.fruitTimer || 0) + treeDt;
            if (tr.fruitTimer >= 90) {
              tr.fruitReady = true;
              tChanged = true;
            }
          }
          // Ausgewachsene Bäume halten Umgebung feucht & grün
          if (tr.stage >= 2 && Math.random() < 0.04) {
            if (soilWet[c.k] < 90) soilWet[c.k] = 90;
            if (soilGreen[c.k] < 255) {
              if (soilGreen[c.k] < 250) { zoneGreen[zoneK(c.k)]++; totalGreen++; }
              soilGreen[c.k] = 255;
              markDirty(Math.max(0, c.i - 1), Math.min(NS, c.i + 1), Math.max(0, c.j - 1), Math.min(NS, c.j + 1));
            }
          }
        }
        if (tChanged) treesDirty = true;
      }
    }

    // 7. InstancedMeshes bei Bedarf oder Spielerbewegung aktualisieren
    foliageClock += dt;
    if (treesDirty) syncTreeInstances(l2);
    if (foliageClock >= 0.5) {
      foliageClock = 0;
      const moved = Math.hypot(P.x - lastPlayerCellX, P.z - lastPlayerCellZ) > 16;
      if (cropsDirty || grassDirty || moved) {
        lastPlayerCellX = P.x;
        lastPlayerCellZ = P.z;
        syncCropAndGrassInstances();
      }
    }

    // 8. Wasser-Partikel
    updateSprayParticles(dt);

    // Mechaniker sanft animieren
    if (workshopMesh && workshopMesh.userData.mech) {
      workshopMesh.userData.mech.rotation.y = Math.sin(performance.now() * 0.0012) * 0.35;
    }
  }

  /* ---- Admin-Helfer: Landschaft zu X % begrünen / alle Pflanzen reifen ---- */
  function setGreenTarget(targetPct, l2) {
    const goal = Math.floor(totalPlantable * clamp(targetPct, 0, 1));
    if (totalGreen >= goal && targetPct < 1) return;
    // Deterministisch von innen nach außen begrünen (schöner visueller Effekt)
    const rings = [];
    for (let k = 0; k < N; k++) {
      if (!plantable[k]) continue;
      if (targetPct >= 0.999) {
        if (soilGreen[k] < 250) { zoneGreen[zoneK(k)]++; totalGreen++; }
        soilGreen[k] = 255;
        soilWet[k] = Math.max(soilWet[k], 140);
        soilRewarded[k] = 1;
      } else if (soilGreen[k] < 250) {
        const x = (k % NV) * CS - HALF, z = ((k / NV) | 0) * CS - HALF;
        rings.push([x * x + z * z, k]);
      }
    }
    if (targetPct < 0.999) {
      rings.sort((a, b) => a[0] - b[0]);
      const need = goal - totalGreen;
      for (let i = 0; i < need && i < rings.length; i++) {
        const k = rings[i][1];
        soilGreen[k] = 255;
        soilWet[k] = Math.max(soilWet[k], 120);
        soilRewarded[k] = 1;
        zoneGreen[zoneK(k)]++;
        totalGreen++;
      }
    }
    if (l2) l2.st.greenCells = Math.max(l2.st.greenCells, totalGreen);
    grassDirty = true;
    markDirty(0, NS, 0, NS);
    refreshTerrain(true);
  }

  function growAllPlantsNow(l2) {
    for (let k = 0; k < N; k++) {
      if (!plantable[k]) continue;
      if (soilSeeded[k] && soilGreen[k] < 255) {
        if (soilGreen[k] < 250) { zoneGreen[zoneK(k)]++; totalGreen++; }
        soilGreen[k] = 255;
      }
      if (soilCrop[k] >= 2) {
        soilGrowth[k] = 255;
      }
    }
    for (const tr of l2.trees) {
      tr.growth = 1;
      tr.stage = 3;
      tr.size = 1.5;
      tr.trunkRadius = 0.36;
      tr.status = 'mature';
      if (tr.species === 'apple') tr.fruitReady = true;
    }
    treesDirty = true;
    cropsDirty = true;
    grassDirty = true;
    markDirty(0, NS, 0, NS);
    refreshTerrain(true);
  }

  function clearAllSoil() {
    soilWet.fill(0);
    soilGreen.fill(0);
    soilSeeded.fill(0);
    soilCrop.fill(0);
    soilGrowth.fill(0);
    soilRewarded.fill(0);
    recountGreen();
    treesDirty = true;
    cropsDirty = true;
    grassDirty = true;
    markDirty(0, NS, 0, NS);
  }

  /* ---- Kompakte RLE + Base64 Serialisierung für Spielstände ---- */
  function encRLE(arr, shift) {
    // quantisiert optional mit shift (0..4) und RLE-kodiert als [count, val] Paare
    const out = [];
    let i = 0;
    while (i < arr.length) {
      const v = shift ? (arr[i] >> shift) : arr[i];
      let cnt = 1;
      while (i + cnt < arr.length && cnt < 255 && (shift ? (arr[i + cnt] >> shift) : arr[i + cnt]) === v) cnt++;
      out.push(cnt, v);
      i += cnt;
    }
    let s = '';
    const C = 8192;
    for (let p = 0; p < out.length; p += C) {
      s += String.fromCharCode.apply(null, out.slice(p, p + C));
    }
    return btoa(s);
  }

  function decRLE(str, arr, shift) {
    arr.fill(0);
    if (!str || typeof str !== 'string') return;
    try {
      const b = atob(str);
      let k = 0;
      for (let p = 0; p + 1 < b.length && k < arr.length; p += 2) {
        const cnt = b.charCodeAt(p);
        let val = b.charCodeAt(p + 1);
        if (shift) val = val >= (255 >> shift) ? 255 : (val << shift);
        for (let q = 0; q < cnt && k < arr.length; q++) arr[k++] = val;
      }
    } catch (e) {}
  }

  function encodeGrid() {
    return {
      w: encRLE(soilWet, 3),
      g: encRLE(soilGreen, 3),
      s: encRLE(soilSeeded, 0),
      c: encRLE(soilCrop, 0),
      r: encRLE(soilGrowth, 3),
      rw: encRLE(soilRewarded, 0)
    };
  }

  function decodeGrid(enc) {
    clearAllSoil();
    if (!enc) return;
    decRLE(enc.w, soilWet, 3);
    decRLE(enc.g, soilGreen, 3);
    decRLE(enc.s, soilSeeded, 0);
    decRLE(enc.c, soilCrop, 0);
    decRLE(enc.r, soilGrowth, 3);
    decRLE(enc.rw, soilRewarded, 0);
    recountGreen();
    treesDirty = true;
    cropsDirty = true;
    grassDirty = true;
    markDirty(0, NS, 0, NS);
  }

  function setVisible(vis) {
    l2Group.visible = vis;
    if (bld.silo) bld.silo.visible = !vis;
    for (const b of BELTS) if (b.m) b.m.visible = !vis;
  }

  // Suche nach passendem Ziel für L2-Roboter & KI-Fahrzeuge (Anti-Clustering über Reserveliste)
  function findWorkCell(role, x, z, zone, reserved) {
    const step = 3; // grobes Raster für blitzschnelle Suche
    let bestK = -1, bestScore = 1e18;
    const zMinI = zone >= 0 ? Math.floor((zone % 3) * NV / 3) : 4;
    const zMaxI = zone >= 0 ? Math.floor(((zone % 3) + 1) * NV / 3) : NS - 4;
    const zMinJ = zone >= 0 ? Math.floor(((zone / 3) | 0) * NV / 3) : 4;
    const zMaxJ = zone >= 0 ? Math.floor((((zone / 3) | 0) + 1) * NV / 3) : NS - 4;

    // Stichproben-Scan über 120 zufällige Kandidaten + lokales Umfeld
    const pi = clamp(Math.round((x + HALF) / CS), zMinI, zMaxI);
    const pj = clamp(Math.round((z + HALF) / CS), zMinJ, zMaxJ);

    const testCell = (i, j) => {
      if (i < zMinI || i >= zMaxI || j < zMinJ || j >= zMaxJ) return;
      const k = i + j * NV;
      if (!plantable[k]) return;
      let ok = false;
      if (role === 'water') {
        ok = (soilCrop[k] >= 2 && soilWet[k] < 140) || (soilGreen[k] < 250 && soilWet[k] < 110);
      } else if (role === 'seed') {
        ok = soilGreen[k] < 250 && !soilSeeded[k] && soilCrop[k] === 0;
      } else if (role === 'harvest') {
        ok = soilCrop[k] >= 2 && soilGrowth[k] >= 250;
      } else if (role === 'garden') {
        ok = (soilCrop[k] >= 2 && soilGrowth[k] >= 250) || (soilGreen[k] < 250 && soilWet[k] < 120) || (soilGreen[k] < 250 && !soilSeeded[k]);
      } else if (role === 'tree') {
        ok = soilGreen[k] >= 120 && soilCrop[k] === 0;
      }
      if (!ok) return;
      const wx = i * CS - HALF, wz = j * CS - HALF;
      let d = Math.hypot(wx - x, wz - z);
      // Anti-Clustering: Strafe für Zellen nahe reservierter Ziele
      if (reserved) {
        for (let r = 0; r < reserved.length; r++) {
          if (Math.hypot(reserved[r].x - wx, reserved[r].z - wz) < 22) d += 120;
        }
      }
      // Priorität für trockene Nutzpflanzen beim Bewässern
      if (role === 'water' && soilCrop[k] >= 2) d *= 0.45;
      if (d < bestScore) { bestScore = d; bestK = k; }
    };

    // Lokales Umfeld (schnell)
    for (let dj = -18; dj <= 18; dj += step) {
      for (let di = -18; di <= 18; di += step) {
        testCell(pi + di, pj + dj);
      }
    }
    // Weite Stichprobe in der Zone / Welt
    if (bestK < 0) {
      for (let n = 0; n < 220; n++) {
        const i = zMinI + ((Math.random() * (zMaxI - zMinI)) | 0);
        const j = zMinJ + ((Math.random() * (zMaxJ - zMinJ)) | 0);
        testCell(i, j);
      }
    }
    if (bestK < 0) return null;
    return {
      k: bestK,
      x: (bestK % NV) * CS - HALF,
      z: ((bestK / NV) | 0) * CS - HALF
    };
  }

  return {
    plantable, soilWet, soilGreen, soilSeeded, soilCrop, soilGrowth, soilRewarded,
    zoneTotal, zoneGreen,
    buildPlantableMask, recountGreen, greenPct, zoneGreenPct, cellAt,
    terrainColor, waterArea, sowArea, harvestArea,
    totalHarvestIn, harvestValueOf, harvestCap, siloSpec, wellSpec,
    waterSources, nearestWaterSource, takeWaterFrom,
    isDaylight, formatTime, applyDayNight, restoreLevel1Atmosphere,
    rebuildStructures, syncTreeInstances, syncCropAndGrassInstances,
    stepWorld, spawnSpray, setGreenTarget, growAllPlantsNow, clearAllSoil,
    encodeGrid, decodeGrid, setVisible, findWorkCell,
    markTreesDirty: () => { treesDirty = true; },
    markCropsDirty: () => { cropsDirty = true; grassDirty = true; }
  };
};
