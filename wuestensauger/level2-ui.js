'use strict';
/* ===== Wüstensauger – Level 2: Shop (9 Tabs), Werkstatt, Umtausch, HUD, Hotbar, Karte, Flotte, Tutorial ===== */
window.createL2UI = function (G, M, W, V) {
  const {
    $, VEH, ROB, VSP, RN, ZN, STN, SILO, DEALER, PYR, MUS, HQ, RPTS,
    NS, NV, CS, HALF, P, fmt, clamp, lerp, TAU, sfx, toast, save, thumb
  } = G;
  const CFG = window.L2CFG;

  let l2ShopTab = 0;
  let hotbarEl = null;
  let timeChipEl = null;
  let sowBtnEl = null;
  let l1HelpHTML = null;

  function ensureDomElements(onSelectSlot, onToggleSowMode) {
    if (!timeChipEl) {
      const stat = document.querySelector('.stat');
      if (stat) {
        timeChipEl = document.createElement('div');
        timeChipEl.className = 'chip l2-time-chip';
        timeChipEl.id = 'l2TimeChip';
        timeChipEl.hidden = true;
        timeChipEl.innerHTML = '<span class="l2-sun" id="l2SunIc">☀️</span><b id="l2Clock" style="font-size:16px">08:00</b><small id="l2DayLabel">Tag</small><span class="l2-mode-pill" id="l2ModePill">Wasser</span>';
        stat.insertBefore(timeChipEl, stat.children[3] || null);
      }
    }
    if (!hotbarEl) {
      hotbarEl = document.createElement('div');
      hotbarEl.className = 'l2-hotbar';
      hotbarEl.id = 'l2Hotbar';
      hotbarEl.hidden = true;
      $('hud').appendChild(hotbarEl);
      hotbarEl.addEventListener('click', e => {
        const b = e.target.closest('button[data-slot]');
        if (!b) return;
        onSelectSlot(+b.dataset.slot);
      });
    }
    if (!sowBtnEl) {
      sowBtnEl = document.createElement('button');
      sowBtnEl.type = 'button';
      sowBtnEl.id = 'bSow';
      sowBtnEl.className = 'touch btn';
      sowBtnEl.textContent = 'Säen';
      sowBtnEl.hidden = true;
      document.body.appendChild(sowBtnEl);
      sowBtnEl.addEventListener('pointerdown', e => {
        e.preventDefault();
        onToggleSowMode();
      });
    }
    const helpCard = $('help')?.querySelector('.card');
    if (helpCard && !l1HelpHTML) l1HelpHTML = helpCard.innerHTML;
  }

  /* ---- Hotbar rendern (Wasserpistole + 11 Saatgutsorten) ---- */
  function renderHotbar(l2) {
    if (!hotbarEl) return;
    const pct = W.greenPct() * 100;
    const isWater = l2.toolMode === 'water';
    let html = '<button type="button" class="l2-seed-slot water-slot' + (isWater ? ' on' : '') + '" data-slot="0">' +
      '<i class="l2-k">1</i><span class="l2-ic">🔫</span><span class="l2-nm">Wasser</span><span class="l2-cnt">' + Math.round(l2.pistolWater) + 'L</span></button>';
    CFG.SEEDS.forEach((s, idx) => {
      const unlocked = pct >= s.unlockPct || l2.allSeedsUnlocked;
      const cnt = l2.seeds[s.id] | 0;
      const on = !isWater && l2.selectedSeed === s.id;
      const keyLabel = idx < 8 ? String(idx + 2) : idx === 8 ? '0' : '';
      html += '<button type="button" class="l2-seed-slot' + (on ? ' on' : '') + (!unlocked ? ' locked' : '') + '" data-slot="' + s.id + '" title="' + s.name + (unlocked ? ' (' + cnt + ' Stück)' : ' – ab ' + s.unlockPct + ' % Begrünung') + '">' +
        (keyLabel ? '<i class="l2-k">' + keyLabel + '</i>' : '') +
        '<span class="l2-ic">' + s.icon + '</span>' +
        '<span class="l2-nm">' + s.name + '</span>' +
        '<span class="l2-cnt">' + (unlocked ? cnt : s.unlockPct + '%') + '</span></button>';
    });
    hotbarEl.innerHTML = html;
  }

  /* ---- Level-1-Händler-Auftrag für Übergang zu Level 2 ---- */
  function level1TransitionQuestHtml(canStart) {
    if (!canStart) return '';
    return '<div class="l2-quest-box">' +
      '<h3>🌱 Neuer Auftrag: Die Wiederbegrünung</h3>' +
      '<p>„Du hast die Geheimnisse dieser Wüste entdeckt und die Landschaft freigelegt. Jetzt beginnt deine nächste Aufgabe. Verwandle dieses trockene Land in eine lebendige, grüne Welt.“</p>' +
      '<button type="button" class="pri" data-l2start="1">Auftrag annehmen &amp; Level 2 starten</button>' +
      '</div>';
  }

  /* ---- Einmaliger Euro -> Öko-Credits Umtausch ---- */
  function exchangeHtml(S, l2) {
    const eur = Math.floor(S.money || 0);
    if (l2.exchanged) {
      return '<div class="l2-exchange"><div><h4>Altguthaben-Umtausch erledigt ✓</h4><small>Verbleibendes Level-1-Altguthaben: ' + fmt(eur) + ' € (archiviert)</small></div><span class="l2-badge">Abgeschlossen</span></div>';
    }
    const maxBuyable = Math.min(CFG.EXCHANGE_MAX_OC, Math.floor(eur / CFG.EXCHANGE_RATE));
    const costEur = maxBuyable * CFG.EXCHANGE_RATE;
    return '<div class="l2-exchange">' +
      '<div><h4>Einmaliger Währungsumtausch (€ → Öko-Credits)</h4>' +
      '<small>Kurs: 5.000 € = 1 OC · Max. 250 OC · Dein Altguthaben: ' + fmt(eur) + ' €' +
      (maxBuyable > 0 ? ' → Vorschau: +' + fmt(maxBuyable) + ' OC (für ' + fmt(costEur) + ' €, Rest ' + fmt(eur - costEur) + ' € bleibt erhalten)' : ' (mind. 5.000 € benötigt)') +
      '</small></div>' +
      '<button type="button" class="pri" data-l2ex="1"' + (maxBuyable <= 0 ? ' disabled' : '') + '>Einmalig tauschen (+' + fmt(maxBuyable) + ' OC)</button>' +
      '</div>';
  }

  /* ---- Level-2-Shop (9 Tabs) ---- */
  function renderShop(S, l2, tabOverride) {
    if (tabOverride !== undefined && tabOverride !== null) l2ShopTab = tabOverride;
    const h2 = $('shop').querySelector('.shHead h2');
    if (h2) h2.textContent = 'Öko-Handel & Werkstatt';
    $('shMoney').textContent = fmt(l2.oc) + ' OC';

    // Obere Verkaufszeile für Ernte umfunktionieren
    const sr = $('shop').querySelector('.sellrow');
    if (sr) {
      const hCount = W.totalHarvestIn(l2.harvest);
      const hVal = W.harvestValueOf(l2.harvest);
      const ss = W.siloSpec(l2);
      $('tileC').hidden = false;
      $('tileK').hidden = false;
      $('imgRaw').style.display = 'none';
      $('imgCut').style.display = 'none';
      $('imgCraft').style.display = 'none';
      $('sRaw').textContent = fmt(hCount) + ' / ' + fmt(W.harvestCap(l2));
      $('sRawV').textContent = 'Erntelager (≈ ' + fmt(hVal) + ' OC)';
      $('sCut').textContent = fmt(l2.siloWater) + ' / ' + fmt(ss.cap) + ' L';
      $('sCutV').textContent = 'Wassersilo (+' + ss.rate + ' L/s)';
      $('sCraft').textContent = (W.greenPct() * 100).toFixed(1).replace('.', ',') + ' %';
      $('sCraftV').textContent = 'Landschaft begrünt · ' + l2.trees.length + ' Bäume';
      const sb = $('sellBtn');
      sb.disabled = hVal <= 0;
      sb.textContent = hVal > 0 ? 'Ernte verkaufen · +' + fmt(hVal) + ' OC' : 'Keine Ernte im Lager';
    }

    // 9 Tabs rendern
    $('tabs').innerHTML = CFG.SHOP_TABS.map((t, i) =>
      '<button type="button" data-t="' + i + '" class="' + (i === l2ShopTab ? 'on' : '') + '"><span class="ti">' + t[0] + '</span><span>' + t[1] + '</span></button>'
    ).join('');

    const pct = W.greenPct() * 100;
    let body = exchangeHtml(S, l2);

    if (l2ShopTab === 0) {
      // Tab 0: Wasserpistole (6 Upgrades)
      body += '<div class="tiles">' + Object.keys(CFG.PISTOL).map(key => {
        const track = CFG.PISTOL[key];
        const cur = l2.pistol[key] | 0;
        const nxt = cur + 1;
        const has = nxt < track.name.length;
        const di = has ? nxt : cur;
        const cost = has ? track.cost[nxt] : 0;
        const pips = '<div class="pips">' + track.name.map((_, i) => '<i class="' + (i <= cur ? 'on' : '') + '"></i>').join('') + '</div>';
        const btn = !has
          ? '<button class="pri" disabled>Max</button>'
          : '<button class="pri" data-l2buy="pistol:' + key + '"' + (l2.oc < cost ? ' disabled' : '') + '>' + fmt(cost) + ' OC</button>';
        return '<div class="it"><img alt="" src="' + (thumb('l2p_' + key + di, () => M.modelWaterPistol(di)) || '') + '"><span class="lv">' + (cur + 1) + ' / ' + track.name.length + '</span><div><h3>' + track.name[di] + '</h3>' + pips + '<div class="chips"><span class="ch">Aktuell: ' + track.name[cur] + '</span></div></div>' + btn + '</div>';
      }).join('') + '</div>';
    } else if (l2ShopTab === 1) {
      // Tab 1: Wasseranlagen (Wassersilo 7 Stufen, Brunnen an Außenlagern, Wasserleitungen)
      const sCur = l2.siloLv | 0;
      const sNxt = sCur + 1;
      const sHas = sNxt < CFG.WATER_SILO.length;
      const sDi = sHas ? sNxt : sCur;
      const sSpec = CFG.WATER_SILO[sDi];
      const sNow = CFG.WATER_SILO[sCur];
      const pipesOwned = (l2.buildings.water_pipes | 0) > 0;
      const pipesLock = pct < CFG.BUILDINGS.water_pipes.unlockPct && !l2.allWellsUnlocked;
      body += '<div class="tiles">';
      body += '<div class="it"><img alt="" src="' + (thumb('l2silo_' + sDi, () => M.modelWaterSilo(sDi)) || '') + '"><span class="lv">' + (sCur + 1) + ' / ' + CFG.WATER_SILO.length + '</span><div><h3>' + sSpec.name + '</h3>' +
        '<div class="chips"><span class="ch">Tank ' + fmt(sSpec.cap) + ' L</span><span class="ch n">Pumpe +' + fmt(sSpec.rate) + ' L/s</span></div>' +
        '<small class="now">Jetzt: ' + fmt(sNow.cap) + ' L · +' + fmt(sNow.rate) + ' L/s</small></div>' +
        (sHas ? '<button class="pri" data-l2buy="silo"' + (l2.oc < sSpec.cost ? ' disabled' : '') + '>' + fmt(sSpec.cost) + ' OC</button>' : '<button class="pri" disabled>Max</button>') + '</div>';

      body += '<div class="it' + (pipesLock ? ' lock' : '') + '"><div class="bd">🔗</div><div><h3>Wasserleitungen</h3>' +
        '<div class="chips"><span class="ch">Verbindet Wassersilo mit allen Brunnen &amp; Sprengern</span>' +
        (pipesLock ? '<span class="ch w">Ab ' + CFG.BUILDINGS.water_pipes.unlockPct + ' % Begrünung</span>' : '') + '</div></div>' +
        (pipesOwned ? '<button class="pri" disabled>✓ Gebaut</button>' : pipesLock ? '<button class="pri" disabled>—</button>' : '<button class="pri" data-l2buy="bld:water_pipes"' + (l2.oc < 450 ? ' disabled' : '') + '>450 OC</button>') + '</div>';

      for (let i = 0; i < STN.length; i++) {
        const tier = l2.wells[i] | 0;
        const hasNxt = tier < CFG.WELL_TIERS.length;
        const spec = CFG.WELL_TIERS[hasNxt ? tier : tier - 1];
        const curSpec = tier > 0 ? CFG.WELL_TIERS[tier - 1] : null;
        const dist = Math.round(Math.hypot(STN[i].x, STN[i].z));
        body += '<div class="it"><img alt="" src="' + (thumb('l2well_' + Math.max(1, tier + 1), () => M.modelWell(Math.max(1, tier + 1))) || '') + '"><span class="lv">' + tier + ' / ' + CFG.WELL_TIERS.length + '</span><div>' +
          '<h3>Brunnen ' + (i + 1) + ' · ' + spec.name + '</h3>' +
          '<div class="chips"><span class="ch">Tank ' + fmt(spec.cap) + ' L</span><span class="ch n">+' + fmt(spec.rate) + ' L/s · ' + dist + ' m</span></div>' +
          (curSpec ? '<small class="now">Vorrat: ' + fmt(l2.wellWater[i] || 0) + ' / ' + fmt(curSpec.cap) + ' L</small>' : '<small class="now">Außenlager zum Brunnen ausbauen</small>') +
          '</div>' +
          (hasNxt ? '<button class="pri" data-l2buy="well:' + i + '"' + (l2.oc < spec.cost ? ' disabled' : '') + '>' + fmt(spec.cost) + ' OC</button>' : '<button class="pri" disabled>Max</button>') +
          '</div>';
      }
      body += '</div>';
    } else if (l2ShopTab === 2) {
      // Tab 2: Level-2-Fahrzeuge + Fahrer + Hydro-Tuning
      body += '<div class="tiles">';
      for (const role in CFG.L2_VEH) {
        const sp = CFG.L2_VEH[role];
        const owned = l2.ownedVeh[role] | 0;
        const has = owned < sp.cost.length;
        const cost = has ? sp.cost[owned] : 0;
        const locked = pct < sp.unlockPct && !l2.allVehUnlocked;
        const modeTxt = { water: 'Bewässerung', seed: 'Saatmaschine', tree: 'Baumpflanzung', harvest: 'Ernte', tanker: 'Wassertransport' }[sp.mode];
        body += '<div class="it' + (locked ? ' lock' : '') + '"><img alt="" src="' + (thumb('l2v_' + role, () => M.modelL2Vehicle(role)) || '') + '"><span class="lv">' + owned + ' / ' + sp.cost.length + '</span><div>' +
          '<h3>' + sp.n + '</h3><div class="chips"><span class="ch">' + modeTxt + '</span><span class="ch n">Kapazität ' + fmt(sp.cap) + '</span>' +
          (locked ? '<span class="ch w">Ab ' + sp.unlockPct + ' % Begrünung</span>' : '') + '</div></div>' +
          (!has ? '<button class="pri" disabled>Max</button>' : locked ? '<button class="pri" disabled>—</button>' : '<button class="pri" data-l2buy="veh:' + role + '"' + (l2.oc < cost ? ' disabled' : '') + '>' + fmt(cost) + ' OC</button>') +
          '</div>';
      }
      // Fahrer & Hydro-Tuning
      for (const bKey of ['l2_driver', 'l2_veh_up']) {
        const bc = CFG.BUILDINGS[bKey];
        const cur = l2.buildings[bKey] | 0;
        const has = cur < bc.maxCount;
        const cost = has ? bc.cost(cur) : 0;
        const locked = pct < bc.unlockPct && !l2.allVehUnlocked;
        body += '<div class="it' + (locked ? ' lock' : '') + '"><div class="bd">' + (bKey === 'l2_driver' ? '👷' : '⚙️') + '</div><span class="lv">' + cur + ' / ' + bc.maxCount + '</span><div><h3>' + bc.n + '</h3>' +
          '<div class="chips"><span class="ch">' + (bKey === 'l2_driver' ? 'Fährt freie L2-Fahrzeuge automatisch' : 'Tank +25 %, Leistung +30 %, Breite +10 %') + '</span>' +
          (locked ? '<span class="ch w">Ab ' + bc.unlockPct + ' % Begrünung</span>' : '') + '</div></div>' +
          (!has ? '<button class="pri" disabled>Max</button>' : locked ? '<button class="pri" disabled>—</button>' : '<button class="pri" data-l2buy="bld:' + bKey + '"' + (l2.oc < cost ? ' disabled' : '') + '>' + fmt(cost) + ' OC</button>') +
          '</div>';
      }
      body += '</div>';
    } else if (l2ShopTab === 3) {
      // Tab 3: Werkstatt (Umbau bestehender L1-Fahrzeuge & -Roboter ohne Duplikate!)
      const convV = VEH.filter(v => v.kind !== 'adm' && v.l2Old && CFG.CONVERT_VEH[v.kind]);
      const doneV = VEH.filter(v => v.kind !== 'adm' && v.l2Role);
      const keepV = VEH.filter(v => v.kind !== 'adm' && v.l2Old && !CFG.CONVERT_VEH[v.kind]);
      const convR = ROB.filter(r => r.l2Old && CFG.CONVERT_ROB[r.kind]);
      const doneR = ROB.filter(r => r.l2Role);

      body += '<div class="fh">Mechaniker-Werkstatt · Bestehende Level-1-Flotte umbauen</div>';
      if (!convV.length && !convR.length) {
        body += '<p class="tiny" style="text-align:left">Keine umbaubaren Level-1-Fahrzeuge oder -Roboter mehr auf dem Parkplatz.' + (doneV.length + doneR.length > 0 ? ' (' + (doneV.length + doneR.length) + ' bereits umgebaut ✓)' : ' Neue Fahrzeuge gibt es im Tab „Fahrzeuge“.') + '</p>';
      }
      convV.forEach(v => {
        const rule = CFG.CONVERT_VEH[v.kind];
        const nm = VSP[v.kind].n + (v.id !== v.kind ? ' ' + v.id.slice(v.kind.length) : '');
        body += '<div class="fr"><div><h4>' + nm + ' → ' + rule.name + '</h4><small>' + rule.desc + ' (Behält Fahrzeug-ID, kein Duplikat)</small></div>' +
          '<div class="bt"><button type="button" class="pri" data-l2conv="v:' + v.id + '"' + (l2.oc < rule.cost ? ' disabled' : '') + '>Umbauen · ' + fmt(rule.cost) + ' OC</button></div></div>';
      });
      convR.forEach(r => {
        const rule = CFG.CONVERT_ROB[r.kind];
        body += '<div class="fr"><div><h4>' + RN[r.kind] + ' ' + (+r.id.slice(r.kind.length) + 1) + ' → ' + rule.name + '</h4><small>' + rule.desc + '</small></div>' +
          '<div class="bt"><button type="button" class="pri" data-l2conv="r:' + r.id + '"' + (l2.oc < rule.cost ? ' disabled' : '') + '>Umbauen · ' + fmt(rule.cost) + ' OC</button></div></div>';
      });
      if (doneV.length || doneR.length) {
        body += '<div class="fh">Bereits umgebaut (' + (doneV.length + doneR.length) + ')</div>';
        doneV.forEach(v => {
          body += '<div class="fr"><div><h4>' + CFG.L2_VEH[v.l2Role].n + ' <span class="l2-badge">Umgebaut aus ' + VSP[v.kind].n + '</span></h4><small>Fahrbereit · E zum Einsteigen</small></div></div>';
        });
        doneR.forEach(r => {
          body += '<div class="fr"><div><h4>' + CFG.L2_ROB[r.l2Role].n + ' <span class="l2-badge">Umgebaut aus ' + RN[r.kind] + '</span></h4><small>Automatisch im Einsatz</small></div></div>';
        });
      }
      if (keepV.length) {
        body += '<div class="fh">Geparkte Level-1-Spezialfahrzeuge (nicht umbaubar)</div>';
        keepV.forEach(v => {
          body += '<div class="fr"><div><h4>' + VSP[v.kind].n + ' <span class="l2-badge warn">Geparkt (Altbestand)</span></h4><small>Bleibt sicher auf dem Betriebshof abgestellt.</small></div></div>';
        });
      }
    } else if (l2ShopTab === 4) {
      // Tab 4: Saatgut (11 Sorten)
      body += '<div class="tiles">';
      CFG.SEEDS.forEach(s => {
        const unlocked = pct >= s.unlockPct || l2.allSeedsUnlocked;
        const have = l2.seeds[s.id] | 0;
        const c5 = s.packCost * 4; // leichter Mengenrabatt für 5er-Paket
        body += '<div class="it' + (!unlocked ? ' lock' : '') + '"><div class="bd">' + s.icon + '</div><span class="lv">Vorrat: ' + fmt(have) + '</span><div>' +
          '<h3>' + s.name + '</h3>' +
          '<div class="chips"><span class="ch">Wächst in ' + s.growthSec + ' s</span>' +
          (s.sellOC > 0 ? '<span class="ch">Verkauf ' + s.sellOC + ' OC' + (s.recurring ? ' ♻' : '') + '</span>' : '<span class="ch n">Landschafts-Pflanze</span>') +
          (!unlocked ? '<span class="ch w">Ab ' + s.unlockPct + ' % Begrünung</span>' : '') +
          '</div><small class="now">' + s.desc + '</small></div>' +
          (!unlocked
            ? '<button class="pri" disabled>Gesperrt</button>'
            : '<div style="display:flex;gap:6px"><button class="pri" style="flex:1" data-l2buy="seed:' + s.id + ':1"' + (l2.oc < s.packCost ? ' disabled' : '') + '>+' + s.packSize + ' · ' + fmt(s.packCost) + ' OC</button>' +
              '<button class="sec" data-l2buy="seed:' + s.id + ':5"' + (l2.oc < c5 ? ' disabled' : '') + '>×5 · ' + fmt(c5) + ' OC</button></div>') +
          '</div>';
      });
      body += '</div>';
    } else if (l2ShopTab === 5) {
      // Tab 5: Landwirtschaft (Erntelager, Verkauf, Saatgutlager, Gewächshäuser, Auto-Verkauf)
      body += '<div class="fh">Ernte im Lager (' + fmt(W.totalHarvestIn(l2.harvest)) + ' / ' + fmt(W.harvestCap(l2)) + ')</div>';
      let anyH = false;
      for (const s of CFG.SEEDS) {
        const cnt = l2.harvest[s.id] | 0;
        if (cnt <= 0) continue;
        anyH = true;
        body += '<div class="fr"><div><h4>' + s.icon + ' ' + s.name + ' · ' + fmt(cnt) + ' Stück</h4><small>Stückpreis ' + s.sellOC + ' OC · Gesamtwert ' + fmt(cnt * s.sellOC) + ' OC</small></div>' +
          '<div class="bt"><button type="button" class="pri" data-l2sell="' + s.id + '">Verkaufen (+' + fmt(cnt * s.sellOC) + ' OC)</button></div></div>';
      }
      if (!anyH) body += '<p class="tiny" style="text-align:left">Noch keine Ernte im Lager. Säe Blumen, Gemüse oder Apfelbäume und ernte sie mit E oder Erntefahrzeugen.</p>';

      body += '<div class="fh">Landwirtschafts-Gebäude</div><div class="tiles">';
      for (const bKey of ['harvest_store', 'seed_store', 'greenhouse', 'auto_sell']) {
        const bc = CFG.BUILDINGS[bKey];
        const cur = l2.buildings[bKey] | 0;
        const maxN = bKey === 'harvest_store' ? bc.cap.length - 1 : bc.maxCount;
        const has = cur < maxN;
        const nxtIdx = bKey === 'harvest_store' ? cur + 1 : cur;
        const cost = has ? bc.cost(nxtIdx) : 0;
        const locked = pct < bc.unlockPct;
        const desc = bKey === 'harvest_store' ? 'Erhöht Erntelager auf ' + fmt(bc.cap[Math.min(bc.cap.length - 1, cur + 1)]) + ' Stück'
          : bKey === 'seed_store' ? 'Versorgt Saatroboter & Saatfahrzeuge am Hof'
          : bKey === 'greenhouse' ? 'Produziert rund um die Uhr Ernte (auch nachts!)'
          : 'Verkauft eingelagerte Ernte automatisch alle 12 s';
        body += '<div class="it' + (locked ? ' lock' : '') + '"><div class="bd">' + (bKey === 'greenhouse' ? '🏡' : bKey === 'auto_sell' ? '💰' : '📦') + '</div><span class="lv">' + cur + ' / ' + maxN + '</span><div><h3>' + bc.n + '</h3><div class="chips"><span class="ch">' + desc + '</span>' +
          (locked ? '<span class="ch w">Ab ' + bc.unlockPct + ' % Begrünung</span>' : '') + '</div></div>' +
          (!has ? '<button class="pri" disabled>Max</button>' : locked ? '<button class="pri" disabled>—</button>' : '<button class="pri" data-l2buy="bld:' + bKey + '"' + (l2.oc < cost ? ' disabled' : '') + '>' + fmt(cost) + ' OC</button>') +
          '</div>';
      }
      body += '</div>';
    } else if (l2ShopTab === 6) {
      // Tab 6: Roboter (7 Typen + Garten-KI-Chip)
      body += '<div class="tiles">';
      for (const role in CFG.L2_ROB) {
        const sp = CFG.L2_ROB[role];
        const owned = l2.ownedRob[role] | 0;
        const has = owned < sp.cost.length;
        const cost = has ? sp.cost[owned] : 0;
        const locked = pct < sp.unlockPct && !l2.allVehUnlocked;
        const roleTxt = { water: 'Bewässert automatisch', seed: 'Sät Gras & Saatgut', harvest: 'Erntet reife Felder', garden: 'Bewässert, sät & erntet', transport: 'Leert Ernteroboter', tree: 'Pflanzt Bäume' }[sp.role];
        body += '<div class="it' + (locked ? ' lock' : '') + '"><img alt="" src="' + (thumb('l2r_' + role, () => M.modelL2Robot(role)) || '') + '"><span class="lv">' + owned + ' / ' + sp.cost.length + '</span><div>' +
          '<h3>' + sp.n + '</h3><div class="chips"><span class="ch">' + roleTxt + '</span><span class="ch n">Kapazität ' + fmt(sp.cap) + '</span>' +
          (locked ? '<span class="ch w">Ab ' + sp.unlockPct + ' % Begrünung</span>' : '') + '</div></div>' +
          (!has ? '<button class="pri" disabled>Max</button>' : locked ? '<button class="pri" disabled>—</button>' : '<button class="pri" data-l2buy="rob:' + role + '"' + (l2.oc < cost ? ' disabled' : '') + '>' + fmt(cost) + ' OC</button>') +
          '</div>';
      }
      const rc = CFG.BUILDINGS.l2_rob_up;
      const rCur = l2.buildings.l2_rob_up | 0;
      const rHas = rCur < rc.maxCount;
      const rCost = rHas ? rc.cost(rCur) : 0;
      const rLock = pct < rc.unlockPct && !l2.allVehUnlocked;
      body += '<div class="it' + (rLock ? ' lock' : '') + '"><div class="bd">🧠</div><span class="lv">' + rCur + ' / ' + rc.maxCount + '</span><div><h3>' + rc.n + '</h3><div class="chips"><span class="ch">Roboter-Leistung +32 %, Tempo +15 %, Tank +28 %</span></div></div>' +
        (!rHas ? '<button class="pri" disabled>Max</button>' : rLock ? '<button class="pri" disabled>—</button>' : '<button class="pri" data-l2buy="bld:l2_rob_up"' + (l2.oc < rCost ? ' disabled' : '') + '>' + fmt(rCost) + ' OC</button>') + '</div>';
      body += '</div>';
    } else if (l2ShopTab === 7) {
      // Tab 7: Energie (Solar tagsüber, Akku-Upgrades)
      const dayOn = W.isDaylight(l2);
      body += '<div class="fr"><div><h4>Solar-Status: ' + (dayOn ? '☀️ Aktiv (Tageslicht 06:00–20:00)' : '🌙 Nachtmodus (Solar ruht)') + '</h4><small>Solaranlagen laden L2-Fahrzeuge und Roboter tagsüber besonders schnell. Nachts läuft Notladung stark gedrosselt.</small></div></div>';
      body += '<div class="tiles">';
      for (const bKey of ['l2_solar', 'l2_akku']) {
        const bc = CFG.BUILDINGS[bKey];
        const cur = l2.buildings[bKey] | 0;
        const has = cur < bc.maxCount;
        const cost = has ? bc.cost(cur) : 0;
        const locked = pct < bc.unlockPct;
        body += '<div class="it' + (locked ? ' lock' : '') + '"><div class="bd">' + (bKey === 'l2_solar' ? '☀️' : '🔋') + '</div><span class="lv">' + cur + ' / ' + bc.maxCount + '</span><div><h3>' + bc.n + '</h3>' +
          '<div class="chips"><span class="ch">' + (bKey === 'l2_solar' ? 'Beschleunigt Solarladung am Hof & an Brunnen' : 'Erhöht Akkulaufzeit aller L2-Geräte um +35 %') + '</span>' +
          (locked ? '<span class="ch w">Ab ' + bc.unlockPct + ' % Begrünung</span>' : '') + '</div></div>' +
          (!has ? '<button class="pri" disabled>Max</button>' : locked ? '<button class="pri" disabled>—</button>' : '<button class="pri" data-l2buy="bld:' + bKey + '"' + (l2.oc < cost ? ' disabled' : '') + '>' + fmt(cost) + ' OC</button>') + '</div>';
      }
      body += '</div>';
    } else if (l2ShopTab === 8) {
      // Tab 8: Automatisierung (Sprenger & Bewässerungsstationen + Meilensteine)
      body += '<p class="tiny" style="text-align:left;margin-bottom:8px">Rasensprenger &amp; Bewässerungsstationen werden beim Kauf direkt in deiner Nähe auf freiem Feld aufgestellt und nutzen echtes Wasser aus Silo/Brunnen.</p><div class="tiles">';
      for (const spKey of ['sprinkler_s', 'sprinkler_l', 'irrig_stat']) {
        const bc = CFG.BUILDINGS[spKey];
        const cur = l2.sprinklers.filter(x => x.type === spKey).length;
        const has = cur < bc.maxCount;
        const cost = has ? bc.cost(cur) : 0;
        const locked = pct < bc.unlockPct && !l2.allVehUnlocked;
        body += '<div class="it' + (locked ? ' lock' : '') + '"><img alt="" src="' + (thumb('l2sp_' + spKey, () => spKey === 'irrig_stat' ? M.modelIrrigationStation() : M.modelSprinkler(spKey === 'sprinkler_l')) || '') + '"><span class="lv">' + cur + ' / ' + bc.maxCount + '</span><div>' +
          '<h3>' + bc.n + '</h3><div class="chips"><span class="ch">Radius ' + bc.r + ' m</span><span class="ch n">' + bc.waterRate + ' L/s Verbrauch</span>' +
          (locked ? '<span class="ch w">Ab ' + bc.unlockPct + ' % Begrünung</span>' : '') + '</div></div>' +
          (!has ? '<button class="pri" disabled>Max</button>' : locked ? '<button class="pri" disabled>—</button>' : '<button class="pri" data-l2buy="sp:' + spKey + '"' + (l2.oc < cost ? ' disabled' : '') + '>Aufstellen · ' + fmt(cost) + ' OC</button>') + '</div>';
      }
      body += '</div>';
      body += '<div class="fh">Fortschritts-Meilensteine (' + pct.toFixed(1).replace('.', ',') + ' % begrünt)</div>';
      body += CFG.MILESTONES.map(ms => '<div class="fr"><div><h4>' + (pct >= ms.pct ? '✓ ' : '') + ms.pct + ' % · ' + ms.label + '</h4></div></div>').join('');
    }

    $('items').innerHTML = body;
    $('foot').textContent = 'Pflanzen & Gras wachsen bei Tageslicht (06:00–20:00) mit Wasser. Alle 18 Missionen bringen zusätzliche Öko-Credits.';
  }

  /* ---- Level-2-Flottenmenü ---- */
  function renderFleet(l2) {
    const a = document.activeElement;
    if (a && a.tagName === 'SELECT' && $('fleetB').contains(a)) return;
    const h2 = $('fleet').querySelector('h2');
    if (h2) h2.textContent = 'Level 2: Öko-Flotte & Anlagen';

    const vehs = V.activeVehicles();
    const robs = V.activeRobots();
    const oldVehCount = VEH.filter(v => v.kind !== 'adm' && v.l2Old).length;
    const oldRobCount = ROB.filter(r => r.l2Old).length;
    const bar = (n, c) => '<div class="ob"><i style="width:' + Math.round(clamp(n / Math.max(1, c), 0, 1) * 100) + '%"></i></div>';
    const zsel = (attr, id, cur) => '<select ' + attr + '="' + id + '"><option value="-1"' + (cur < 0 ? ' selected' : '') + '>Automatisch</option>' +
      ZN.map((n, z) => '<option value="' + z + '"' + (cur === z ? ' selected' : '') + '>' + n + '</option>').join('') + '</select>';

    let h = '<div class="fh">Wasserversorgung &amp; Betriebshof</div>';
    const ss = W.siloSpec(l2);
    h += '<div class="fr"><div><h4>Wassersilo · ' + ss.name + '</h4><small>Vorrat ' + fmt(l2.siloWater) + ' / ' + fmt(ss.cap) + ' L · +' + ss.rate + ' L/s · ' + l2.wells.filter(w => w > 0).length + ' aktive Brunnen · ' + l2.sprinklers.length + ' Sprenger</small></div>' + bar(l2.siloWater, ss.cap) + '</div>';
    if (oldVehCount > 0 || oldRobCount > 0) {
      h += '<div class="fr"><div><h4>Geparkte Level-1-Flotte: ' + oldVehCount + ' Fahrzeuge, ' + oldRobCount + ' Roboter</h4><small>Besuche die Werkstatt beim Mechaniker oder den Shop-Tab „Werkstatt“ zum Umbau.</small></div><div class="bt"><button type="button" data-l2ws="1">Werkstatt öffnen</button></div></div>';
    }

    h += '<div class="fh">Aktive Level-2-Fahrzeuge (' + vehs.length + ') · ' + (l2.buildings.l2_driver | 0) + ' Fahrer</div>';
    if (!vehs.length) h += '<p class="tiny">Noch keine Level-2-Fahrzeuge aktiv. Baue ein altes Fahrzeug in der Werkstatt um oder kaufe eines im Shop.</p>';
    vehs.forEach(v => {
      const sp = CFG.L2_VEH[v.l2Role];
      const cap = V.l2VehCap(v, l2);
      const you = v === P.veh && P.mode === 'drive';
      const auto = l2.cfg.va[v.id] !== false;
      const curLoad = sp.mode === 'harvest' ? W.totalHarvestIn(v.l2Cargo) : v.l2Tank;
      const st = you ? 'Du fährst (' + (v.l2Work ? 'Arbeit AN' : 'Arbeit AUS') + ')'
        : v.ai ? 'Fahrer: ' + ({ find: 'Sucht Fläche', work: 'Arbeitet', refill: 'Füllt Wasser / lädt', unload: 'Lädt Ernte ab', deliver: 'Liefert Wasser' }[v.l2State] || 'Unterwegs')
        : 'Parkt (kein Fahrer zugewiesen)';
      h += '<div class="fr"><div><h4>' + sp.n + '</h4><small>' + st + ' · Akku ' + Math.round(v.l2Bat * 100) + ' % · Leistung: ' + fmt(v.l2Done) + '</small></div>' +
        '<div class="bt">' + (sp.mode !== 'tanker' ? '<button type="button" data-l2va="' + v.id + '">Fahrer: ' + (auto ? 'an' : 'aus') + '</button>' + zsel('data-l2vz', v.id, l2.cfg.vz[v.id] ?? -1) : '') + '</div>' +
        bar(curLoad, cap) + '</div>';
    });

    h += '<div class="fh">Aktive Level-2-Roboter (' + robs.length + ')</div>';
    if (!robs.length) h += '<p class="tiny">Noch keine Level-2-Roboter aktiv.</p>';
    robs.forEach(r => {
      const sp = CFG.L2_ROB[r.l2Role];
      const cap = V.l2RobCap(r, l2);
      const curLoad = sp.role === 'harvest' || sp.role === 'transport' ? W.totalHarvestIn(r.l2Cargo) : r.l2Tank;
      const st = r.l2Chg ? 'Lädt Akku' : ({ find: 'Sucht Fläche', go: 'Fährt zum Einsatzort', work: 'Arbeitet', refill: 'Holt Wasser / lädt', unload: 'Bringt Ernte ins Lager' }[r.l2State] || 'Aktiv');
      h += '<div class="fr"><div><h4>' + sp.n + '</h4><small>' + st + ' · Akku ' + Math.round(r.l2Bat * 100) + ' % · erledigt: ' + fmt(r.l2Done) + '</small></div>' +
        '<div class="bt">' + zsel('data-l2rz', r.id, l2.cfg.rz[r.id] ?? -1) + '</div>' +
        bar(curLoad, cap) + '</div>';
    });

    $('fleetB').innerHTML = h;
  }

  /* ---- Level-2-Karte & Minikarte ---- */
  function fillMapPixels(mmI, mmX, pyStart, count) {
    const MST = NS / 104;
    const d = mmI.data;
    for (let q = 0; q < count; q++) {
      const py = (pyStart + q) % 104;
      for (let px = 0; px < 104; px++) {
        const k = ((px * MST) | 0) + ((py * MST) | 0) * NV;
        const o = (px + py * 104) * 4;
        if (!W.plantable[k]) {
          d[o] = 112; d[o + 1] = 104; d[o + 2] = 92; d[o + 3] = 255;
          continue;
        }
        const wet = W.soilWet[k] / 255;
        const grn = W.soilGreen[k] / 255;
        const cid = W.soilCrop[k];
        let r = 158, g = 118, b = 84;
        if (wet > 0.05) {
          r = lerp(r, 78, wet * 0.8);
          g = lerp(g, 56, wet * 0.8);
          b = lerp(b, 40, wet * 0.8);
        }
        if (grn > 0.04) {
          r = lerp(r, 56, grn);
          g = lerp(g, 168, grn);
          b = lerp(b, 62, grn);
        }
        if (cid >= 2) {
          const sd = CFG.SEED_BY_ID[cid];
          if (sd) {
            r = (sd.color >> 16) & 255;
            g = (sd.color >> 8) & 255;
            b = sd.color & 255;
          }
        }
        d[o] = r; d[o + 1] = g; d[o + 2] = b; d[o + 3] = 255;
      }
    }
    mmX.putImageData(mmI, 0, 0);
  }

  function drawMap(cv, big, mmC, l2, zSel) {
    const x = cv.getContext('2d'), Ww = cv.width;
    const u = Ww / 120 * (big ? 1 : 1.5);
    const sc = big ? Ww / (2 * HALF) : Ww / 620;
    const MW = 2 * HALF * sc;
    const X = v => (v + HALF) * sc;

    x.imageSmoothingEnabled = true;
    x.save();
    if (!big) {
      x.beginPath(); x.rect(0, 0, Ww, Ww); x.clip();
      x.fillStyle = '#1d2b24'; x.fillRect(0, 0, Ww, Ww);
      x.translate(Ww / 2, Ww / 2); x.rotate(P.yaw); x.translate(-Ww / 2, -Ww / 2);
      x.translate(Ww / 2 - X(P.x), Ww / 2 - X(P.z));
    }
    x.drawImage(mmC, 0, 0, MW, MW);

    // Gebietsraster
    x.strokeStyle = 'rgba(0,0,0,0.35)';
    x.lineWidth = 1;
    x.beginPath();
    for (let q = 1; q < 3; q++) {
      x.moveTo(MW * q / 3, 0); x.lineTo(MW * q / 3, MW);
      x.moveTo(0, MW * q / 3); x.lineTo(MW, MW * q / 3);
    }
    x.stroke();

    if (big) {
      for (let z = 0; z < 9; z++) {
        const zx = (z % 3) * Ww / 3, zy = ((z / 3) | 0) * Ww / 3;
        const p = W.zoneGreenPct(z);
        if (p >= 0.98) { x.fillStyle = 'rgba(80,230,130,0.16)'; x.fillRect(zx, zy, Ww / 3, Ww / 3); }
        if (z === zSel) { x.strokeStyle = '#7ef0a6'; x.lineWidth = 4; x.strokeRect(zx + 2, zy + 2, Ww / 3 - 4, Ww / 3 - 4); }
        x.font = 'bold ' + Math.round(Ww / 34) + 'px sans-serif';
        x.textAlign = 'center';
        x.lineWidth = 3;
        x.strokeStyle = 'rgba(0,0,0,0.72)';
        x.fillStyle = '#fff';
        x.strokeText(ZN[z], zx + Ww / 6, zy + Ww / 22);
        x.fillText(ZN[z], zx + Ww / 6, zy + Ww / 22);
        const pctTxt = Math.round(p * 100) + ' % grün' + (p >= 0.98 ? ' ✓' : '');
        x.strokeText(pctTxt, zx + Ww / 6, zy + Ww / 22 + Ww / 30);
        x.fillText(pctTxt, zx + Ww / 6, zy + Ww / 22 + Ww / 30);
      }
    }

    // Straßen
    if (RPTS.length) {
      x.strokeStyle = '#aab0b8'; x.lineWidth = 1.3 * u; x.lineJoin = 'round';
      for (const Q of RPTS) {
        if (Q.length < 2) continue;
        x.beginPath(); x.moveTo(X(Q[0].x), X(Q[0].z));
        for (let q = 1; q < Q.length; q++) x.lineTo(X(Q[q].x), X(Q[q].z));
        x.stroke();
      }
    }

    // Wasserleitungen
    if ((l2.buildings.water_pipes | 0) > 0) {
      x.strokeStyle = 'rgba(72,184,240,0.75)'; x.lineWidth = 1.1 * u;
      for (let i = 0; i < STN.length; i++) {
        if ((l2.wells[i] | 0) <= 0) continue;
        x.beginPath(); x.moveTo(X(SILO.x), X(SILO.z)); x.lineTo(X(STN[i].x), X(STN[i].z)); x.stroke();
      }
    }

    // Bäume (dunkelgrüne Punkte)
    x.fillStyle = '#1e5c2b';
    for (let i = 0; i < l2.trees.length; i++) {
      const tr = l2.trees[i];
      x.fillRect(X(tr.x) - 1.2 * u, X(tr.z) - 1.2 * u, 2.4 * u, 2.4 * u);
    }

    // Sprenger
    x.strokeStyle = 'rgba(100,220,255,0.85)'; x.lineWidth = 1.0 * u;
    for (const sp of l2.sprinklers) {
      const rad = (CFG.BUILDINGS[sp.type]?.r || 15) * sc;
      x.beginPath(); x.arc(X(sp.x), X(sp.z), Math.max(2 * u, rad), 0, TAU); x.stroke();
    }

    // Brunnen & Wassersilo
    STN.forEach((q, i) => {
      const on = (l2.wells[i] | 0) > 0;
      x.fillStyle = on ? '#45c4ff' : 'rgba(200,220,235,0.45)';
      x.strokeStyle = '#0e324a';
      x.lineWidth = 1.2 * u;
      if (on) { x.fillRect(X(q.x) - 3 * u, X(q.z) - 3 * u, 6 * u, 6 * u); x.strokeRect(X(q.x) - 3 * u, X(q.z) - 3 * u, 6 * u, 6 * u); }
      else { x.strokeRect(X(q.x) - 2.2 * u, X(q.z) - 2.2 * u, 4.4 * u, 4.4 * u); }
    });
    x.fillStyle = '#45c4ff'; x.fillRect(X(SILO.x) - 3.6 * u, X(SILO.z) - 3.6 * u, 7.2 * u, 7.2 * u);
    x.fillStyle = '#7ef0a6'; x.beginPath(); x.arc(X(DEALER.x), X(DEALER.z), 2.8 * u, 0, TAU); x.fill();
    x.fillStyle = '#f4c542'; x.fillRect(X(CFG.HARVEST_DEPOT.x) - 2.6 * u, X(CFG.HARVEST_DEPOT.z) - 2.6 * u, 5.2 * u, 5.2 * u);
    x.fillStyle = '#e08a3c'; x.fillRect(X(CFG.WORKSHOP.x) - 2.6 * u, X(CFG.WORKSHOP.z) - 2.6 * u, 5.2 * u, 5.2 * u);

    // Pyramide
    x.fillStyle = '#f2c14e'; x.strokeStyle = '#000'; x.lineWidth = 0.8 * u;
    x.beginPath(); x.moveTo(X(PYR.x), X(PYR.z) - 5 * u); x.lineTo(X(PYR.x) + 5 * u, X(PYR.z) + 4 * u); x.lineTo(X(PYR.x) - 5 * u, X(PYR.z) + 4 * u); x.closePath(); x.fill(); x.stroke();

    // Aktive L2-Roboter & -Fahrzeuge
    x.fillStyle = '#7ef0a6';
    for (const r of V.activeRobots()) { x.beginPath(); x.arc(X(r.x), X(r.z), 2.0 * u, 0, TAU); x.fill(); }
    for (const v of V.activeVehicles()) {
      x.fillStyle = CFG.L2_VEH[v.l2Role]?.mode === 'tanker' ? '#45c4ff' : '#ff9b38';
      x.beginPath(); x.arc(X(v.x), X(v.z), 2.8 * u, 0, TAU); x.fill();
      x.strokeStyle = '#000'; x.lineWidth = 0.6 * u; x.stroke();
    }
    x.restore();

    // Spieler-Pfeil
    x.save(); x.fillStyle = '#fff'; x.strokeStyle = '#000'; x.lineWidth = u;
    if (big) { x.translate(X(P.x), X(P.z)); x.rotate(-P.yaw); } else x.translate(Ww / 2, Ww / 2);
    x.beginPath(); x.moveTo(0, -6 * u); x.lineTo(4 * u, 5 * u); x.lineTo(0, 2.5 * u); x.lineTo(-4 * u, 5 * u); x.closePath(); x.fill(); x.stroke(); x.restore();

    if (!big) {
      const a = P.yaw, nx = Ww / 2 + Ww * 0.4 * Math.sin(a), ny = Ww / 2 - Ww * 0.4 * Math.cos(a);
      x.fillStyle = '#ff6a5a'; x.strokeStyle = '#000'; x.lineWidth = 3;
      x.font = 'bold ' + Math.round(Ww / 8) + 'px sans-serif'; x.textAlign = 'center'; x.textBaseline = 'middle';
      x.strokeText('N', nx, ny); x.fillText('N', nx, ny);
    } else {
      x.fillStyle = '#ff6a5a'; x.strokeStyle = '#000'; x.lineWidth = 3;
      x.font = 'bold ' + Math.round(Ww / 22) + 'px sans-serif'; x.textAlign = 'center'; x.textBaseline = 'middle';
      x.strokeText('N ↑', Ww - Ww / 18, Ww / 24); x.fillText('N ↑', Ww - Ww / 18, Ww / 24);
    }
  }

  function mapInfoHtml(zSel) {
    if (zSel < 0) {
      return '<p class="tiny" style="text-align:left">Tippe ein Gebiet an. Blau: Wassersilo &amp; Brunnen · Grün: Begrünte Fläche &amp; Händler · Orange: Werkstatt &amp; Fahrzeuge · Gelb: Erntelager · Dunkelgrün: Bäume · Helle Kreise: Rasensprenger.</p>';
    }
    return '<b>' + ZN[zSel] + '</b> · ' + Math.round(W.zoneGreenPct(zSel) * 100) + ' % begrünt' +
      '<div class="bt"><button type="button" data-l2mz="r">Alle L2-Roboter hierher</button><button type="button" data-l2mz="v">Alle L2-Fahrer hierher</button><button type="button" data-l2mz="a">Alle automatisch</button></div>';
  }

  /* ---- Kompass in Level 2 ---- */
  function drawCompass(cmpC, cmpX, l2) {
    const Ww = cmpC.width, H = cmpC.height, x = cmpX;
    const hd = ((-P.yaw * 180 / Math.PI) % 360 + 360) % 360, span = 130, px = Ww / span;
    const CL = { 0: 'N', 45: 'NO', 90: 'O', 135: 'SO', 180: 'S', 225: 'SW', 270: 'W', 315: 'NW' };
    x.clearRect(0, 0, Ww, H);
    x.fillStyle = 'rgba(14,24,22,0.68)';
    x.beginPath(); x.roundRect ? x.roundRect(0, 0, Ww, H, 10) : x.rect(0, 0, Ww, H); x.fill();
    x.textAlign = 'center'; x.textBaseline = 'middle';
    for (let a = Math.floor((hd - span / 2) / 5) * 5; a <= hd + span / 2 + 5; a += 5) {
      const xx = Ww / 2 + (a - hd) * px, an = ((a % 360) + 360) % 360;
      if (an % 45 === 0) { x.font = 'bold 20px sans-serif'; x.fillStyle = an === 0 ? '#ff6a5a' : '#fff'; x.fillText(CL[an], xx, 15); }
      else if (an % 15 === 0) { x.fillStyle = 'rgba(255,255,255,0.7)'; x.fillRect(xx - 1, 6, 2, 10); }
      else { x.fillStyle = 'rgba(255,255,255,0.35)'; x.fillRect(xx - 0.5, 9, 1, 5); }
    }
    const mk = (tx, tz, col, ch) => {
      const b = Math.atan2(tx - P.x, -(tz - P.z)) * 180 / Math.PI;
      let rel = ((b - hd + 540) % 360) - 180, cl = false;
      if (Math.abs(rel) > span / 2 - 4) { rel = Math.sign(rel) * (span / 2 - 4); cl = true; }
      const xx = Ww / 2 + rel * px;
      x.fillStyle = col; x.globalAlpha = cl ? 0.6 : 1;
      x.beginPath(); x.arc(xx, H - 10, 7, 0, TAU); x.fill();
      x.globalAlpha = 1; x.fillStyle = '#0b1c14'; x.font = 'bold 11px sans-serif'; x.fillText(ch, xx, H - 9.5);
    };
    mk(SILO.x, SILO.z, '#45c4ff', 'W');
    mk(DEALER.x, DEALER.z, '#7ef0a6', 'H');
    mk(CFG.WORKSHOP.x, CFG.WORKSHOP.z, '#f0a650', 'U');
    mk(CFG.HARVEST_DEPOT.x, CFG.HARVEST_DEPOT.z, '#f4d36c', 'E');
    // Nächster aktiver Brunnen
    let bi = -1, bd = 1e9;
    for (let i = 0; i < STN.length; i++) {
      if ((l2.wells[i] | 0) <= 0) continue;
      const d = Math.hypot(P.x - STN[i].x, P.z - STN[i].z);
      if (d < bd) { bd = d; bi = i; }
    }
    if (bi >= 0) mk(STN[bi].x, STN[bi].z, '#7ce0ff', 'B');
    x.fillStyle = '#7ef0a6'; x.beginPath(); x.moveTo(Ww / 2 - 7, H - 1); x.lineTo(Ww / 2 + 7, H - 1); x.lineTo(Ww / 2, H - 9); x.fill();
  }

  /* ---- HUD-Update für Level 2 ---- */
  function updateHud(l2, pistolCap, hintText, mode) {
    const ss = W.siloSpec(l2);
    const dayOn = W.isDaylight(l2);
    const pct = W.greenPct() * 100;
    const isD = P.mode === 'drive' && P.veh && P.veh.l2Role;

    $('money').textContent = fmt(l2.oc) + ' OC';
    $('store').textContent = fmt(l2.siloWater) + ' / ' + fmt(ss.cap) + ' L';
    const priceChip = $('price');
    if (priceChip) {
      priceChip.textContent = fmt(W.totalHarvestIn(l2.harvest)) + ' / ' + fmt(W.harvestCap(l2));
      if (priceChip.nextElementSibling) priceChip.nextElementSibling.textContent = 'Ernte';
    }

    if (timeChipEl) {
      timeChipEl.hidden = false;
      timeChipEl.classList.toggle('night', !dayOn);
      $('l2SunIc').textContent = dayOn ? '☀️' : '🌙';
      $('l2Clock').textContent = W.formatTime(l2.timeOfDay);
      $('l2DayLabel').textContent = dayOn ? 'Tag · Wachstum' : 'Nacht · Ruhe';
      const pill = $('l2ModePill');
      pill.textContent = l2.toolMode === 'sow' ? 'Säen' : 'Wasser';
      pill.classList.toggle('sow', l2.toolMode === 'sow');
    }

    const mpct = $('mpct');
    mpct.textContent = pct.toFixed(pct < 10 ? 1 : 0).replace('.', ',') + ' %';
    if (mpct.nextElementSibling) mpct.nextElementSibling.textContent = 'Begrünt';

    // Aktuelle Mission
    const m = CFG.MISSIONS[l2.mission | 0];
    $('goal').textContent = m ? m.t + ' · +' + fmt(m.rw) + ' OC' : (l2.completed ? 'Level 2 abgeschlossen ✓' : 'Alle Missionen erfüllt');

    // Tank- & Werkzeug-Balken unten
    if (isD) {
      const v = P.veh;
      const sp = CFG.L2_VEH[v.l2Role];
      const cap = V.l2VehCap(v, l2);
      const val = sp.mode === 'harvest' ? W.totalHarvestIn(v.l2Cargo) : v.l2Tank;
      $('lload').textContent = fmt(val) + ' / ' + fmt(cap) + (sp.mode === 'harvest' ? '' : ' L');
      $('gaugef').style.width = Math.round(clamp(val / Math.max(1, cap), 0, 1) * 100) + '%';
      $('gauge').classList.remove('l2-sow');
      $('gauge').classList.toggle('full', val <= 0.5 && sp.mode === 'water');
      $('gaugeT').textContent = sp.n + ' · ' + (v.l2Work ? 'AN' : 'AUS') + ' · Akku ' + Math.round(v.l2Bat * 100) + ' % · ' + fmt(val) + ' / ' + fmt(cap);
      $('bAct').textContent = v.l2Work ? 'Arbeit AN' : 'Arbeit AUS';
    } else if (l2.toolMode === 'sow') {
      const sd = CFG.SEED_BY_ID[l2.selectedSeed] || CFG.SEEDS[0];
      const cnt = l2.seeds[sd.id] | 0;
      $('lload').textContent = fmt(l2.pistolWater) + ' / ' + fmt(pistolCap) + ' L';
      $('gaugef').style.width = cnt > 0 ? '100%' : '0%';
      $('gauge').classList.add('l2-sow');
      $('gauge').classList.toggle('full', cnt <= 0);
      $('gaugeT').textContent = sd.icon + ' ' + sd.name + ' · Vorrat ' + fmt(cnt) + ' · Linksklick / R säen · Taste 1: Wasser';
      $('bAct').textContent = 'Säen';
    } else {
      $('lload').textContent = fmt(l2.pistolWater) + ' / ' + fmt(pistolCap) + ' L';
      $('gaugef').style.width = Math.round(clamp(l2.pistolWater / Math.max(1, pistolCap), 0, 1) * 100) + '%';
      $('gauge').classList.remove('l2-sow');
      $('gauge').classList.toggle('full', l2.pistolWater <= 0.5);
      $('gaugeT').textContent = 'Wasserpistole · ' + fmt(l2.pistolWater) + ' / ' + fmt(pistolCap) + ' L · Rechtsklick / R: Säen';
      $('bAct').textContent = 'Sprühen';
    }

    const dx = DEALER.x - P.x, dz = DEALER.z - P.z;
    $('shopd').textContent = Math.round(Math.hypot(dx, dz)) + ' m';
    $('arrow').style.transform = 'rotate(' + (Math.atan2(dx, -dz) + P.yaw) + 'rad)';

    const hi = $('hint');
    hi.textContent = hintText || '';
    hi.classList.toggle('on', !!hintText && mode === 'play');

    // Hotbar-Bestand alle paar Updates aktuell halten
    if (hotbarEl && !hotbarEl.hidden) renderHotbar(l2);
  }

  /* ---- Level-2-Tutorial ---- */
  function showTutorial(l2) {
    const el = $('tut');
    if (l2.tut === null || l2.tut < 0 || l2.tut >= CFG.L2_TUT.length) {
      el.hidden = true;
      document.body.classList.remove('tutOn');
      return;
    }
    const st = CFG.L2_TUT[l2.tut];
    el.hidden = false;
    document.body.classList.add('tutOn');
    $('tutN').textContent = 'Level 2 · Einführung';
    $('tutS').textContent = (l2.tut + 1) + ' / ' + CFG.L2_TUT.length;
    $('tutT').textContent = st.t;
    $('tutD').textContent = st.d;
    $('tutB').style.display = st.bar ? '' : 'none';
    if (st.bar) $('tutB').firstElementChild.style.width = Math.round(clamp(st.bar(l2), 0, 1) * 100) + '%';
    $('tutNext').textContent = st.ok ? 'Schritt überspringen' : 'Verstanden!';
    $('tutEnd').style.display = st.ok ? '' : 'none';
  }

  function applyHelpContent(isLevel2) {
    const card = $('help')?.querySelector('.card');
    if (!card || !l1HelpHTML) return;
    if (!isLevel2) {
      card.innerHTML = l1HelpHTML;
      $('helpX').addEventListener('click', () => { $('help').hidden = true; G.setMode('play'); });
      return;
    }
    card.innerHTML = '<button class="x" id="helpX2" type="button" aria-label="Schließen">✕</button>' +
      '<h2>Level 2: Wiederbegrünung</h2><ul>' +
      '<li><b>Wasserpistole (Linksklick / F):</b> Befeuchtet trockenen Boden. Nachfüllen erfolgt automatisch am blauen Wassersilo oder an ausgebauten Brunnen (verbraucht echtes gespeichertes Wasser).</li>' +
      '<li><b>Saatgut-Leiste (Tasten 1–9, 0 oder Klick):</b> Taste 1 wählt die Wasserpistole, Tasten 2–0 wählen Gras, Blumen, Gemüse und Bäume. Mit Rechtsklick, Taste R oder im Sä-Modus säst du frei auf bepflanzbarem Boden.</li>' +
      '<li><b>Tag/Nacht-Zyklus:</b> Ein Tag dauert 30 Minuten. Pflanzen und Gras wachsen nur bei Tageslicht (06:00–20:00) und mit Feuchtigkeit. Auch Solaranlagen arbeiten tagsüber am effektivsten.</li>' +
      '<li><b>Dauerhafte Begrünung:</b> Vollständig begrüntes Land bleibt dauerhaft grün und schaltet neue Pflanzen, Fahrzeuge, Bäume und Automatisierung frei.</li>' +
      '<li><b>Werkstatt &amp; Umbau (E beim Mechaniker oder Shop → Werkstatt):</b> Bestehende Level-1-Fahrzeuge und -Roboter parken auf dem Betriebshof und lassen sich ohne Duplikate zu Level-2-Geräten umbauen.</li>' +
      '<li><b>Ernte &amp; Öko-Credits:</b> Reife Blumen, Gemüse und Äpfel mit E ernten (oder per Erntefahrzeug/Roboter) und am Erntelager oder beim Händler in Öko-Credits (OC) verkaufen.</li>' +
      '<li><b>Flotte (G) &amp; Karte (K):</b> Weise Level-2-Fahrern und -Robotern Gebiete zu und behalte Wasser, Begrünung, Bäume und Sprenger im Blick.</li>' +
      '</ul>';
    $('helpX2').addEventListener('click', () => { $('help').hidden = true; G.setMode('play'); });
  }

  function setLevel2UiActive(active) {
    document.body.classList.toggle('level2', active);
    if (hotbarEl) hotbarEl.hidden = !active;
    if (timeChipEl) timeChipEl.hidden = !active;
    if (sowBtnEl) sowBtnEl.hidden = !active;
    applyHelpContent(active);
    if (!active) {
      // Level-1-Texte wiederherstellen
      const h2 = $('shop').querySelector('.shHead h2');
      if (h2) h2.textContent = 'Sandhandel Salim';
      const fh2 = $('fleet').querySelector('h2');
      if (fh2) fh2.textContent = 'Flotte und Lager';
      const mpct = $('mpct');
      if (mpct && mpct.nextElementSibling) mpct.nextElementSibling.textContent = 'Wüste sauber';
      const pr = $('price');
      if (pr && pr.nextElementSibling) pr.nextElementSibling.textContent = 'Preis';
      $('imgRaw').style.display = '';
      $('imgCut').style.display = '';
      $('imgCraft').style.display = '';
      $('gauge').classList.remove('l2-sow');
    }
  }

  return {
    ensureDomElements,
    renderHotbar,
    level1TransitionQuestHtml,
    renderShop,
    renderFleet,
    fillMapPixels,
    drawMap,
    mapInfoHtml,
    drawCompass,
    updateHud,
    showTutorial,
    setLevel2UiActive,
    getShopTab: () => l2ShopTab,
    setShopTab: t => { l2ShopTab = t; }
  };
};
