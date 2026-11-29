'use strict';
/* ===== Wüstensauger – Level 2: Wiederbegrünung (Konfiguration & Balance) ===== */
window.L2CFG = (function () {
  const EXCHANGE_RATE = 5000;      // 5.000 € = 1 Öko-Credit
  const EXCHANGE_MAX_OC = 250;     // Maximal 250 OC durch einmaligen Umtausch
  const START_OC = 100;            // Startkapital in Level 2
  const DAY_CYCLE_SEC = 1800;      // 30 Minuten Echtzeit = 24 Spielstunden
  const DAY_START_HOUR = 6;        // Tageslicht ab 06:00
  const DAY_END_HOUR = 20;         // Nacht ab 20:00
  const INITIAL_HOUR = 8.0;        // Startzeit 08:00 morgens
  const BACKUP_KEY = 'wuestensauger3_l1_backup';

  // Neue Gebäude-Positionen am erweiterten Betriebshof (kollisionsfrei zu Hof, Museum, HQ)
  const WORKSHOP = { x: -38, z: 26 };
  const HARVEST_DEPOT = { x: 22, z: 26 };
  const SEED_SHED = { x: -16, z: 26 };

  // Wassersilo: 7 Ausbaustufen (Liter, Liter/s, Kosten OC)
  const WATER_SILO = [
    { name: 'Wassersilo Stufe 1', cap: 500, rate: 5, cost: 0 },
    { name: 'Wassersilo Stufe 2', cap: 1500, rate: 15, cost: 150 },
    { name: 'Wassersilo Stufe 3', cap: 5000, rate: 40, cost: 500 },
    { name: 'Wassersilo Stufe 4', cap: 15000, rate: 100, cost: 1500 },
    { name: 'Wassersilo Stufe 5', cap: 50000, rate: 250, cost: 5000 },
    { name: 'Wassersilo Stufe 6', cap: 150000, rate: 600, cost: 15000 },
    { name: 'Wassersilo Stufe 7', cap: 500000, rate: 1500, cost: 50000 }
  ];

  // Brunnen-Ausbaustufen an Außenlagern (0 = noch kein Brunnen, 1..5 = Stufen)
  const WELL_TIERS = [
    { name: 'Basis-Brunnen', cap: 800, rate: 6, cost: 90 },
    { name: 'Tiefbrunnen', cap: 2400, rate: 16, cost: 260 },
    { name: 'Pumpbrunnen', cap: 6500, rate: 38, cost: 750 },
    { name: 'Industriebrunnen', cap: 18000, rate: 90, cost: 2200 },
    { name: 'Artesischer Großbrunnen', cap: 50000, rate: 220, cost: 6500 }
  ];

  // Wasserpistole: 6 Upgrade-Zweige (je 5 Stufen: 0..4)
  const PISTOL = {
    tank: {
      name: ['Wassertank 60 L', 'Drucktank 120 L', 'Rucksacktank 240 L', 'Doppeltank 450 L', 'Hydro-Tank 900 L'],
      val: [60, 120, 240, 450, 900],
      cost: [0, 35, 110, 340, 1000]
    },
    range: {
      name: ['Reichweite 8 m', 'Reichweite 11 m', 'Reichweite 14 m', 'Reichweite 18 m', 'Reichweite 23 m'],
      val: [8, 11, 14, 18, 23],
      cost: [0, 30, 95, 280, 820]
    },
    width: {
      name: ['Strahl 2,4 m', 'Breitdüse 3,4 m', 'Fächerdüse 4,6 m', 'Regendüse 6,0 m', 'Hydro-Fächer 7,8 m'],
      val: [2.4, 3.4, 4.6, 6.0, 7.8],
      cost: [0, 40, 130, 380, 1100]
    },
    power: {
      name: ['Druck 100 %', 'Druck 145 %', 'Druck 200 %', 'Druck 280 %', 'Hochdruck 380 %'],
      val: [1.0, 1.45, 2.0, 2.8, 3.8],
      cost: [0, 45, 150, 420, 1250]
    },
    eff: {
      name: ['Standard-Ventil', 'Sparventil 1', 'Sparventil 2', 'Öko-Zerstäuber', 'Nebel-Ventil'],
      val: [1.0, 0.85, 0.72, 0.58, 0.45], // Verbrauchsfaktor (kleiner = besser)
      cost: [0, 40, 120, 350, 950]
    },
    refill: {
      name: ['Füllrate 20 L/s', 'Füllrate 45 L/s', 'Füllrate 95 L/s', 'Füllrate 190 L/s', 'Schnellkupplung 400 L/s'],
      val: [20, 45, 95, 190, 400],
      cost: [0, 25, 85, 260, 750]
    }
  };

  // 11 Saatgutsorten (id 1..11 entsprechen direkt soilCrop-Werten)
  const SEEDS = [
    { id: 1, key: 'grass', name: 'Gras', icon: '🌱', cat: 'rasen', unlockPct: 0, packCost: 12, packSize: 30, growthSec: 20, waterNeed: 0.22, sellOC: 0, recurring: false, isTree: false, color: 0x4ca64c, accent: 0x72c868, desc: 'Festigt dauerhafte Grünflächen schnell.' },
    { id: 2, key: 'flower', name: 'Blumen', icon: '🌼', cat: 'feld', unlockPct: 1, packCost: 16, packSize: 16, growthSec: 45, waterNeed: 0.32, sellOC: 3, recurring: false, isTree: false, color: 0xf4c542, accent: 0xe86ca8, desc: 'Blühen schnell und bringen frühe Öko-Credits.' },
    { id: 3, key: 'carrot', name: 'Karotten', icon: '🥕', cat: 'feld', unlockPct: 5, packCost: 22, packSize: 16, growthSec: 60, waterNeed: 0.38, sellOC: 5, recurring: false, isTree: false, color: 0xf07828, accent: 0x4c9e42, desc: 'Zuverlässiges Wurzelgemüse für konstantes Einkommen.' },
    { id: 4, key: 'wheat', name: 'Weizen', icon: '🌾', cat: 'feld', unlockPct: 10, packCost: 26, packSize: 18, growthSec: 90, waterNeed: 0.35, sellOC: 6, recurring: false, isTree: false, color: 0xe6c15a, accent: 0xd4a43a, desc: 'Große goldene Felder mit starkem Flächenertrag.' },
    { id: 5, key: 'tomato', name: 'Tomaten', icon: '🍅', cat: 'feld', unlockPct: 15, packCost: 34, packSize: 12, growthSec: 120, waterNeed: 0.45, sellOC: 8, recurring: true, isTree: false, color: 0xd93829, accent: 0x3b8a3e, desc: 'Trägt nach der ersten Reife immer wieder neue Früchte.' },
    { id: 6, key: 'strawberry', name: 'Erdbeeren', icon: '🍓', cat: 'feld', unlockPct: 25, packCost: 46, packSize: 12, growthSec: 150, waterNeed: 0.48, sellOC: 12, recurring: true, isTree: false, color: 0xe83b4a, accent: 0x439c48, desc: 'Wertvolle Beeren mit wiederkehrender Ernte.' },
    { id: 7, key: 'melon', name: 'Melonen', icon: '🍈', cat: 'feld', unlockPct: 35, packCost: 68, packSize: 10, growthSec: 180, waterNeed: 0.56, sellOC: 25, recurring: false, isTree: false, color: 0x3c9142, accent: 0x9cd972, desc: 'Hoher Wasserbedarf, aber starker Verkaufspreis.' },
    { id: 8, key: 'apple', name: 'Apfelbäume', icon: '🍎', cat: 'baum', unlockPct: 45, packCost: 90, packSize: 5, growthSec: 180, waterNeed: 0.42, sellOC: 15, recurring: true, isTree: true, species: 'apple', color: 0x428c3a, accent: 0xd93829, desc: 'Dauerhafter Obstbaum mit wiederkehrender Apfelernte.' },
    { id: 9, key: 'palm', name: 'Palmen', icon: '🌴', cat: 'baum', unlockPct: 55, packCost: 80, packSize: 5, growthSec: 240, waterNeed: 0.30, sellOC: 0, recurring: false, isTree: true, species: 'palm', color: 0x4d8c42, accent: 0x785636, desc: 'Hitzeresistente Palme, begrünt ihr Umfeld automatisch.' },
    { id: 10, key: 'broadleaf', name: 'Laubbäume', icon: '🌳', cat: 'baum', unlockPct: 65, packCost: 110, packSize: 5, growthSec: 360, waterNeed: 0.36, sellOC: 0, recurring: false, isTree: true, species: 'broadleaf', color: 0x377e39, accent: 0x6b4b2e, desc: 'Großer Schattenbaum – hält Feuchtigkeit im Boden.' },
    { id: 11, key: 'conifer', name: 'Nadelbäume', icon: '🌲', cat: 'baum', unlockPct: 75, packCost: 120, packSize: 5, growthSec: 480, waterNeed: 0.32, sellOC: 0, recurring: false, isTree: true, species: 'conifer', color: 0x265e3b, accent: 0x5c3e26, desc: 'Robuster Waldbaum für weite, langlebige Wälder.' }
  ];

  const SEED_BY_ID = {};
  const SEED_BY_KEY = {};
  SEEDS.forEach(s => { SEED_BY_ID[s.id] = s; SEED_BY_KEY[s.key] = s; });

  // Umbau-Zuordnung: Bestehende Level-1-Fahrzeuge & -Roboter -> Level-2-Rolle (kein Duplizieren!)
  const CONVERT_VEH = {
    sweep:   { role: 'spray_buggy',    name: 'Sprühbuggy',              cost: 80,   desc: 'Umbau der Kehrmaschine zum wendigen Sprühbuggy.' },
    truck:   { role: 'water_truck',    name: 'Bewässerungswagen',       cost: 220,  desc: 'Umbau des Reinigungswagens zum Bewässerungswagen.' },
    mega:    { role: 'mega_irrigator', name: 'Mega-Bewässerungsfahrzeug', cost: 680, desc: 'Umbau des Mega-Saugwagens zum Großflächen-Bewässerer.' },
    crawler: { role: 'seeder_veh',     name: 'Saatfahrzeug',            cost: 520,  desc: 'Umbau der Dünenraupe zur breiten Saatmaschine.' },
    tanker:  { role: 'water_tanker',   name: 'Wassertransporter',       cost: 340,  desc: 'Umbau des Tankwagens zum mobilen Wassertransporter.' }
  };

  const CONVERT_ROB = {
    robo:  { role: 'l2_water_bot',   name: 'Bewässerungsroboter', cost: 45,  desc: 'Rüstet Saugroboter auf automatische Bewässerung um.' },
    robo2: { role: 'l2_garden_bot',  name: 'Gartenroboter',       cost: 180, desc: 'Rüstet Wüstenwalze zum vielseitigen Gartenroboter um.' },
    drone: { role: 'l2_water_drone', name: 'Bewässerungsdrohne',  cost: 140, desc: 'Rüstet Saugdrohne zur fliegenden Bewässerungsdrohne um.' }
  };

  // Level-2-Fahrzeugtypen (sowohl aus Umbau als auch als Neukauf im Shop)
  const L2_VEH = {
    spray_buggy:    { n: 'Sprühbuggy',                mode: 'water',   cap: 420,  r: 5.5,  pw: 1.5, sp: 10.5, len: 4.4, w: 2.4, nz: 3.4, cost: [180, 320, 540],    unlockPct: 0 },
    water_truck:    { n: 'Bewässerungswagen',         mode: 'water',   cap: 1500, r: 8.5,  pw: 2.6, sp: 9.8,  len: 6.4, w: 2.8, nz: 5.0, cost: [620, 1050, 1700],  unlockPct: 10 },
    mega_irrigator: { n: 'Mega-Bewässerungsfahrzeug', mode: 'water',   cap: 4800, r: 13.5, pw: 4.4, sp: 9.2,  len: 8.4, w: 3.6, nz: 6.8, cost: [2200, 3800, 6200], unlockPct: 30 },
    seeder_veh:     { n: 'Saatfahrzeug',              mode: 'seed',    cap: 160,  r: 7.0,  pw: 1.8, sp: 8.8,  len: 7.4, w: 3.4, nz: 5.2, cost: [950, 1650],        unlockPct: 15 },
    tree_planter:   { n: 'Baumpflanzmaschine',        mode: 'tree',    cap: 60,   r: 6.0,  pw: 1.2, sp: 8.4,  len: 7.0, w: 3.2, nz: 4.8, cost: [1850, 3200],       unlockPct: 45 },
    harvester:      { n: 'Erntefahrzeug',             mode: 'harvest', cap: 240,  r: 6.5,  pw: 2.2, sp: 8.6,  len: 7.2, w: 3.4, nz: 5.0, cost: [1100, 1950],       unlockPct: 20 },
    water_tanker:   { n: 'Wassertransporter',         mode: 'tanker',  cap: 6000, r: 0,    pw: 0,   sp: 10.2, len: 6.4, w: 2.8, nz: 4.0, cost: [1400, 2400, 4000], unlockPct: 25 }
  };

  // Level-2-Robotertypen
  const L2_ROB = {
    l2_water_bot:   { n: 'Bewässerungsroboter',  role: 'water',   cap: 140, r: 4.2, pw: 1.2, sp: 4.4, cost: [110, 180, 290, 460, 720, 1100], unlockPct: 5 },
    l2_seed_bot:    { n: 'Saatroboter',          role: 'seed',    cap: 40,  r: 3.5, pw: 1.0, sp: 4.2, cost: [190, 320, 520, 820],            unlockPct: 10 },
    l2_harvest_bot: { n: 'Ernteroboter',         role: 'harvest', cap: 45,  r: 3.8, pw: 1.2, sp: 4.5, cost: [260, 440, 720, 1150],           unlockPct: 20 },
    l2_garden_bot:  { n: 'Gartenroboter',        role: 'garden',  cap: 320, r: 5.5, pw: 1.9, sp: 5.2, cost: [520, 880, 1450, 2300],          unlockPct: 30 },
    l2_water_drone: { n: 'Bewässerungsdrohne',   role: 'water',   cap: 110, r: 4.0, pw: 1.5, sp: 11.0, cost: [420, 700, 1150, 1850],         unlockPct: 35, flying: true },
    l2_trans_bot:   { n: 'Transportroboter',     role: 'transport', cap: 90, r: 0,  pw: 0,   sp: 6.2, cost: [380, 650, 1100],                unlockPct: 40 },
    l2_tree_bot:    { n: 'Baumpflanzroboter',    role: 'tree',    cap: 18,  r: 4.5, pw: 1.0, sp: 4.3, cost: [680, 1150, 1900],               unlockPct: 50 }
  };

  // Stationäre Automatisierung & Landwirtschafts-Anlagen
  const BUILDINGS = {
    sprinkler_s: { n: 'Kleiner Rasensprenger', r: 15, waterRate: 1.2, maxCount: 24, cost: i => Math.round(75 * Math.pow(1.22, i)), unlockPct: 10 },
    sprinkler_l: { n: 'Großer Rasensprenger',  r: 28, waterRate: 3.2, maxCount: 16, cost: i => Math.round(280 * Math.pow(1.26, i)), unlockPct: 30 },
    irrig_stat:  { n: 'Auto-Bewässerungsstation', r: 48, waterRate: 7.5, maxCount: 8, cost: i => Math.round(1200 * Math.pow(1.38, i)), unlockPct: 50 },
    water_pipes: { n: 'Wasserleitungen',       maxCount: 1, cost: () => 450, unlockPct: 20 },
    seed_store:  { n: 'Saatgutlager',          maxCount: 4, cap: [150, 450, 1200, 3500], cost: i => [180, 520, 1400, 3600][i], unlockPct: 15 },
    harvest_store: { n: 'Erntelager-Ausbau',   maxCount: 5, cap: [200, 600, 1800, 5000, 15000], cost: i => [0, 160, 480, 1400, 4000][i], unlockPct: 0 },
    auto_sell:   { n: 'Automatische Verkaufsstation', maxCount: 1, cost: () => 850, unlockPct: 25 },
    greenhouse:  { n: 'Gewächshaus',           maxCount: 4, prodRate: 0.25, cost: i => [650, 1400, 2800, 5200][i], unlockPct: 40 },
    l2_driver:   { n: 'Level-2-Fahrer',        maxCount: 10, cost: i => Math.round(240 * Math.pow(1.45, i)), unlockPct: 10 },
    l2_solar:    { n: 'Solar-Ausbau (Hof)',    maxCount: 8, cost: i => Math.round(160 * Math.pow(1.35, i)), unlockPct: 5 },
    l2_akku:     { n: 'Öko-Akku-Upgrade',      maxCount: 4, cost: i => [220, 650, 1800, 4500][i], unlockPct: 15 },
    l2_veh_up:   { n: 'Hydro-Tuning (Fahrzeuge)', maxCount: 5, cost: i => [320, 850, 2100, 5000, 11000][i], unlockPct: 15 },
    l2_rob_up:   { n: 'Garten-KI-Chip (Roboter)', maxCount: 5, cost: i => [280, 750, 1900, 4600, 10000][i], unlockPct: 15 }
  };

  // Freischalt-Meilensteine (0 % bis 100 %)
  const MILESTONES = [
    { pct: 0,   label: 'Wasserpistole, Wassersilo, Gras-Saatgut & Werkstatt' },
    { pct: 1,   label: 'Blumen freigeschaltet' },
    { pct: 5,   label: 'Karotten & Bewässerungsroboter freigeschaltet' },
    { pct: 10,  label: 'Weizen, Bewässerungswagen, Rasensprenger & Saatroboter' },
    { pct: 15,  label: 'Tomaten, Saatfahrzeug & Saatgutlager' },
    { pct: 20,  label: 'Erntefahrzeug, Ernteroboter & Wasserleitungen' },
    { pct: 25,  label: 'Erdbeeren, Wassertransporter & Auto-Verkauf' },
    { pct: 30,  label: 'Mega-Bewässerungsfahrzeug, Großer Sprenger & Gartenroboter' },
    { pct: 35,  label: 'Melonen & Bewässerungsdrohne' },
    { pct: 40,  label: 'Gewächshäuser & Transportroboter' },
    { pct: 45,  label: 'Apfelbäume & Baumpflanzmaschine' },
    { pct: 50,  label: 'Auto-Bewässerungsstationen & Baumpflanzroboter' },
    { pct: 55,  label: 'Palmen freigeschaltet' },
    { pct: 65,  label: 'Laubbäume freigeschaltet' },
    { pct: 75,  label: 'Nadelbäume freigeschaltet' },
    { pct: 80,  label: 'Grüne Oase – Endspurt zur vollständigen Wiederbegrünung' },
    { pct: 100, label: 'Level 2 abgeschlossen – Die Wüste lebt!' }
  ];

  // 18 Hauptmissionen in Level 2
  const MISSIONS = [
    { id: 0,  t: 'Erste Bewässerung', d: 'Befeuchte 10 Bodenfelder mit der Wasserpistole.', rw: 25, ok: l2 => l2.st.watered >= 10 },
    { id: 1,  t: 'Wassertank nachfüllen', d: 'Fülle deine Wasserpistole am Wassersilo wieder auf.', rw: 25, ok: l2 => l2.st.refills >= 1 },
    { id: 2,  t: 'Erstes Gras säen', d: 'Säe Gras-Saatgut auf feuchtem Boden (10 Felder).', rw: 35, ok: l2 => l2.st.seeded >= 10 },
    { id: 3,  t: 'Erstes dauerhaftes Grün', d: 'Lass 15 Felder bei Tageslicht dauerhaft ergrünen.', rw: 50, ok: l2 => l2.st.greenCells >= 15 },
    { id: 4,  t: 'Währungsumtausch prüfen', d: 'Besuche den Händler oder tausche Altguthaben in Öko-Credits.', rw: 40, ok: l2 => l2.exchanged || l2.st.shopVisits >= 1 },
    { id: 5,  t: '1 % der Landschaft begrünt', d: 'Erreiche 1 % Begrünung und schalte Blumen frei.', rw: 80, ok: (l2, p) => p >= 0.01 },
    { id: 6,  t: 'Erste Ernte einfahren', d: 'Ernte 5 reife Blumen oder Nutzpflanzen.', rw: 90, ok: l2 => l2.st.harvested >= 5 },
    { id: 7,  t: 'Ernte verkaufen', d: 'Verkaufe deine Ernte am Erntelager oder beim Händler.', rw: 100, ok: l2 => l2.st.soldOC >= 10 },
    { id: 8,  t: 'Werkstatt-Umbau oder Fuhrpark', d: 'Baue ein altes Fahrzeug um oder kaufe ein Level-2-Fahrzeug.', rw: 160, ok: l2 => l2.st.converted >= 1 || l2.st.l2VehBought >= 1 },
    { id: 9,  t: 'Wassersilo ausbauen', d: 'Baue das Wassersilo mindestens auf Stufe 2 aus.', rw: 180, ok: l2 => l2.siloLv >= 1 },
    { id: 10, t: 'Erster Brunnen', d: 'Rüste ein Außenlager zu einem Brunnen auf.', rw: 240, ok: l2 => l2.wells.some(w => w > 0) },
    { id: 11, t: 'Erste Automatisierung', d: 'Stelle einen Rasensprenger oder Level-2-Roboter in Dienst.', rw: 280, ok: l2 => l2.sprinklers.length >= 1 || l2.st.l2RobBought >= 1 || l2.st.convertedRob >= 1 },
    { id: 12, t: '10 % der Landschaft begrünt', d: 'Verwandle 10 % der ehemaligen Wüste in grünes Land.', rw: 450, ok: (l2, p) => p >= 0.10 },
    { id: 13, t: '25 % der Landschaft begrünt', d: 'Ein Viertel der Welt ist wieder lebendig.', rw: 900, ok: (l2, p) => p >= 0.25 },
    { id: 14, t: 'Erste Bäume pflanzen', d: 'Pflanze mindestens 10 Bäume in der Welt.', rw: 1200, ok: l2 => l2.trees.length >= 10 },
    { id: 15, t: '50 % der Landschaft begrünt', d: 'Die Hälfte der Welt blüht wieder auf.', rw: 2500, ok: (l2, p) => p >= 0.50 },
    { id: 16, t: '75 % der Landschaft begrünt', d: 'Drei Viertel der Karte sind begrünt.', rw: 6000, ok: (l2, p) => p >= 0.75 },
    { id: 17, t: 'Die Wüste lebt!', d: 'Begrüne die Landschaft vollständig (98 %+) und schließe Level 2 ab.', rw: 20000, ok: (l2, p) => p >= 0.98 || l2.completed }
  ];

  // Level-2-Tutorial (startet direkt nach dem Übergang)
  const L2_TUT = [
    { t: 'Willkommen in Level 2: Wiederbegrünung', d: 'Deine Wasserpistole ersetzt den Handsauger. Halte die Aktionstaste (Maus links / F), um den trockenen Boden zu bewässern.', ok: l2 => l2.st.watered >= 6, bar: l2 => l2.st.watered / 6 },
    { t: 'Wasser nachfüllen', d: 'Geh zum blauen Wassersilo (Kompass „W“) – dort füllt sich dein Tank aus dem gespeicherten Wasservorrat automatisch nach.', ok: l2 => l2.st.refills >= 1 },
    { t: 'Gras-Saatgut säen', d: 'Wähle Gras in der Saatgut-Leiste (Taste 2 oder Klick) und säe mit Rechtsklick, Taste R oder im Sä-Modus auf feuchten Boden.', ok: l2 => l2.st.seeded >= 6, bar: l2 => l2.st.seeded / 6 },
    { t: 'Wachstum bei Tageslicht', d: 'Bewässertes Gras wächst bei Tageslicht (06:00–20:00) zu dauerhaftem Grün heran. Warte kurz oder bewässere weiter.', ok: l2 => l2.st.greenCells >= 6, bar: l2 => l2.st.greenCells / 6 },
    { t: 'Händler & Werkstatt', d: 'Beim Händler (E) kannst du einmalig dein Euro-Altguthaben in Öko-Credits tauschen, Saatgut kaufen und neue Technik freischalten. In der Werkstatt baust du alte Fahrzeuge um.', ok: l2 => l2.st.shopVisits >= 1 },
    { t: 'Auf zur grünen Welt!', d: 'Erweitere Wassersilo und Brunnen, pflanze Nutzpflanzen und Bäume, verkaufe Ernten und automatisiere mit Sprengern, Fahrzeugen und Robotern. Ziel: 100 % Begrünung!', ok: null }
  ];

  // 9 Level-2-Shop-Tabs
  const SHOP_TABS = [
    ['🔫', 'Wasserpistole'],
    ['💧', 'Wasseranlagen'],
    ['🚜', 'Fahrzeuge'],
    ['🔧', 'Werkstatt'],
    ['🌱', 'Saatgut'],
    ['🌾', 'Landwirtschaft'],
    ['🤖', 'Roboter'],
    ['⚡', 'Energie'],
    ['⚙️', 'Automatisierung']
  ];

  return {
    EXCHANGE_RATE, EXCHANGE_MAX_OC, START_OC,
    DAY_CYCLE_SEC, DAY_START_HOUR, DAY_END_HOUR, INITIAL_HOUR, BACKUP_KEY,
    WORKSHOP, HARVEST_DEPOT, SEED_SHED,
    WATER_SILO, WELL_TIERS, PISTOL, SEEDS, SEED_BY_ID, SEED_BY_KEY,
    CONVERT_VEH, CONVERT_ROB, L2_VEH, L2_ROB, BUILDINGS,
    MILESTONES, MISSIONS, L2_TUT, SHOP_TABS
  };
})();
