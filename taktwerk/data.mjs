export const SPAN = 28;
export const GAP = 5.4;
export const DISPATCH = SPAN * 4;

// 7 distinct First-Person industrial task kinds:
// bolt  (hold) — Impact wrench fastening bolts/nuts
// weld  (hold) — Arc/laser welding & soldering with sparks
// press (hold) — Hydraulic stamping/forging/compressing ram
// spray (hold) — Paint/primer/coating/thermal-paste spray gun
// fit   (drag) — Picking & fitting a custom 3D component into place
// wire  (drag) — Routing & plugging a live 3D cable/busbar/hose from A to B
// test  (timing) — Precision calibration/measurement in the green zone

const op = (name, kind, point, seconds, phase, from = null, part = null, color = null) => ({
  name, kind, point, seconds, phase, from, part, color
});
const bolt = (name, x, y, z, phase, sec = 1.2) => op(name, 'bolt', [x, y, z], sec, phase);
const weld = (name, x, y, z, phase, sec = 1.1) => op(name, 'weld', [x, y, z], sec, phase);
const press = (name, x, y, z, phase, sec = 1.35) => op(name, 'press', [x, y, z], sec, phase);
const spray = (name, x, y, z, phase, sec = 1.2, color = null) => op(name, 'spray', [x, y, z], sec, phase, null, null, color);
const fit = (name, point, phase, part = 'module', from = null, sec = 0.75) =>
  op(name, 'fit', point, sec, phase, from || [point[0] - 1.15, point[1] + 0.55, point[2] + 0.45], part);
const wire = (name, from, point, phase, color = 0xff7b22, sec = 0.75) =>
  op(name, 'wire', point, sec, phase, from, null, color);
const test = (name, point, phase, sec = 1.45) => op(name, 'test', point, sec, phase);

export const PAINTS = [
  { id: 'sage', name: 'Werksgrün', hex: '#73908d', num: 0x73908d, bonus: 0, cost: 0 },
  { id: 'post', name: 'Postgelb', hex: '#e2aa3b', num: 0xe2aa3b, bonus: 0.12, cost: 650 },
  { id: 'signal', name: 'Signalrot', hex: '#c84b3c', num: 0xc84b3c, bonus: 0.18, cost: 1400 },
  { id: 'cobalt', name: 'Industrieblau', hex: '#3e6f98', num: 0x3e6f98, bonus: 0.24, cost: 2800 },
  { id: 'graphite', name: 'Graphit-Metallic', hex: '#3f484b', num: 0x3f484b, bonus: 0.32, cost: 5200 },
  { id: 'pearl', name: 'Silber-Edition', hex: '#d4dad6', num: 0xd4dad6, bonus: 0.42, cost: 9500 }
];

// ============================================================================
// 5 VEHICLE FACTORIES (1:1 REAL METRIC SCALE · UNIQUE TASKS PER HALL)
// Pallet surface sits at y = 0.82 m; eye height = 1.68 m
// ============================================================================
export const HALLS = [
  {
    id: 'kompakt',
    code: 'W1',
    name: 'Werk I · V8-Klassiker',
    vehicle: 'V8-Klassiker',
    short: 'V8-Klassiker',
    desc: 'Deine erste Werkhalle: klassischer V8-Pkw vom Motorblock bis zur Endabnahme.',
    unlockCost: 0,
    power: 1,
    requires: [],
    plotPos: [-22, 0, 14],
    plotRot: 0,
    accent: 0xe36a2c,
    interiorTheme: 'classic',
    defaultPaint: 'sage',
    specs: [
      {
        name: 'V8-Motorenbau', part: 'V8-Motor', open: 0, pay: 48, robot: 460,
        phases: ['Ventildeckel verschrauben', 'Zündkabel stecken', 'Öldruck prüfen'],
        ops: [
          bolt('Zylinderkopf VL', -0.78, 1.68, 0.46, 0, 1.15),
          bolt('Zylinderkopf VR', 0.78, 1.68, 0.46, 0, 1.15),
          bolt('Zylinderkopf HL', -0.78, 1.68, -0.36, 0, 1.15),
          bolt('Zylinderkopf HR', 0.78, 1.68, -0.36, 0, 1.15),
          wire('Zündverteiler', [-0.65, 1.72, 0.52], [0.58, 1.76, 0.35], 1, 0xd9483b),
          test('Öldruck prüfen', [0.1, 1.84, 0.12], 2)
        ]
      },
      {
        name: 'Fahrwerk & Achsen', part: 'Fahrmodul', open: 192, pay: 100, robot: 770,
        phases: ['Achsen einsetzen', 'Querlenker sichern', 'Spur vermessen'],
        ops: [
          fit('Vorderachse', [-1.35, 1.18, 0.15], 0, 'axle', [-2.25, 1.62, 0.78]),
          fit('Hinterachse', [1.35, 1.18, 0.15], 0, 'axle', [2.15, 1.62, 0.78]),
          bolt('Querlenker vorn', -1.25, 1.24, 0.68, 1),
          bolt('Querlenker hinten', 1.25, 1.24, 0.68, 1),
          test('Spur vermessen', [0, 1.32, 0.25], 2)
        ]
      },
      {
        name: 'Karosseriebau', part: 'Rohfahrzeug', open: 780, pay: 185, robot: 1300,
        phases: ['Rohkarosse aufsetzen', 'Schweller schweißen', 'Spaltmaß prüfen'],
        ops: [
          fit('Rohkarosse', [0.0, 1.48, 0.05], 0, 'body', [-1.25, 2.15, 0.55]),
          weld('Schweller vorn', -1.15, 1.22, 0.92, 1),
          weld('B-Säule', -0.05, 1.42, 0.92, 1),
          weld('Schweller hinten', 1.1, 1.22, 0.92, 1),
          test('Spaltmaß prüfen', [0.2, 1.56, 0.88], 2)
        ]
      },
      {
        name: 'Endmontage', part: 'V8-Klassiker', open: 2100, pay: 370, robot: 2200,
        phases: ['Radsatz montieren', 'Radnaben sichern', 'Licht- & Endabnahme'],
        ops: [
          fit('Vorderrad', [-1.35, 1.18, 0.95], 0, 'wheel', [-2.15, 1.55, 1.42]),
          fit('Hinterrad', [1.35, 1.18, 0.95], 0, 'wheel', [2.15, 1.55, 1.42]),
          bolt('Radnabe vorn', -1.35, 1.18, 1.06, 1),
          bolt('Radnabe hinten', 1.35, 1.18, 1.06, 1),
          test('Lichttest', [-2.08, 1.42, 0.58], 2),
          test('Endabnahme', [0.15, 2.08, 0.2], 2)
        ]
      }
    ]
  },
  {
    id: 'transporter',
    code: 'W2',
    name: 'Werk II · Lieferwagen',
    vehicle: 'Lieferwagen',
    short: 'Lieferwagen',
    desc: 'Nutzfahrzeuge für Stadtlogistik und Paketdienste mit Hochdach-Kastenaufbau.',
    unlockCost: 4200,
    power: 2,
    requires: [],
    plotPos: [22, 0, 14],
    plotRot: 0,
    accent: 0xe2aa3b,
    interiorTheme: 'cargo',
    defaultPaint: 'post',
    specs: [
      {
        name: 'Leiterrahmen-Schweißerei', part: 'Leiterrahmen', open: 0, pay: 155, robot: 1450,
        phases: ['Querträger einsetzen', 'Rahmennähte schweißen', 'Verwindung prüfen'],
        ops: [
          fit('Querträger Mitte', [0.0, 1.15, 0.1], 0, 'beam', [-1.2, 1.72, 0.72]),
          weld('Längsnaht vorn', -1.45, 1.16, 0.72, 1, 1.15),
          weld('Längsnaht Mitte', 0.0, 1.16, 0.72, 1, 1.15),
          weld('Längsnaht hinten', 1.45, 1.16, 0.72, 1, 1.15),
          test('Rahmen-Statik', [0.15, 1.36, 0.2], 2)
        ]
      },
      {
        name: 'Diesel & Kraftstoff', part: 'Transporter-Chassis', open: 950, pay: 310, robot: 2300,
        phases: ['Turbodiesel einheben', 'Motorlager sichern', 'Kraftstoffleitung legen', 'Kompression prüfen'],
        ops: [
          fit('Turbodiesel', [-1.2, 1.35, 0.05], 0, 'engine', [-2.1, 2.0, 0.72]),
          bolt('Motorlager links', -1.45, 1.32, 0.65, 1),
          bolt('Motorlager rechts', -0.75, 1.32, 0.65, 1),
          wire('Dieselleitung', [1.1, 1.24, 0.65], [-0.95, 1.42, 0.55], 2, 0x3b4846),
          test('Kompressionstest', [-1.15, 1.62, 0.3], 3)
        ]
      },
      {
        name: 'Kastenaufbau & Schiebetür', part: 'Kasten-Rohbau', open: 2600, pay: 560, robot: 3900,
        phases: ['Kasten & Schiebetür setzen', 'Dachholme schweißen', 'Laderaum versiegeln'],
        ops: [
          fit('Kastenaufbau', [0.25, 1.75, 0.05], 0, 'body', [-1.1, 2.45, 0.65]),
          fit('Schiebetür', [0.35, 1.65, 0.98], 0, 'door', [1.55, 1.95, 1.45]),
          weld('Dachholm vorn', -0.45, 2.25, 0.92, 1),
          weld('Dachholm hinten', 1.45, 2.25, 0.92, 1),
          spray('Unterbodenschutz', 0.35, 1.35, 0.98, 2, 1.3, 0x4b5552)
        ]
      },
      {
        name: 'Flotten-Auslieferung', part: 'Lieferwagen', open: 6200, pay: 1120, robot: 6600,
        phases: ['Lastreifen montieren', 'Zurrschienen & Sensorik', 'Flotten-TÜV'],
        ops: [
          fit('Lastreifen vorn', [-1.55, 1.22, 1.02], 0, 'wheel', [-2.35, 1.58, 1.48]),
          fit('Lastreifen hinten', [1.55, 1.22, 1.02], 0, 'wheel', [2.35, 1.58, 1.48]),
          bolt('Zurrschiene', 0.5, 1.55, 1.04, 1),
          wire('Rückfahr-Sensor', [2.25, 1.42, 0.85], [1.15, 1.82, 0.96], 1, 0xe2aa3b),
          test('Flotten-TÜV', [-1.6, 1.85, 0.62], 2)
        ]
      }
    ]
  },
  {
    id: 'elektro',
    code: 'W3',
    name: 'Werk III · E-Sportwagen',
    vehicle: 'E-Sportwagen',
    short: 'E-Sportwagen',
    desc: 'Hochvolt-Sportcoupé mit Skateboard-Akku, Carbon-Aero und Zentralverschluss.',
    unlockCost: 16500,
    power: 4,
    requires: ['batteriewerk'],
    plotPos: [-22, 0, -14],
    plotRot: 0,
    accent: 0x3b9ab2,
    interiorTheme: 'hightech',
    defaultPaint: 'cobalt',
    specs: [
      {
        name: 'Skateboard-Akku', part: 'HV-Plattform', open: 0, pay: 460, robot: 4200,
        phases: ['Akkublock einlegen', 'Hochvolt-Bus verkabeln', 'Isolationsprüfung'],
        ops: [
          fit('Unterboden-Akku', [0.0, 1.14, 0.0], 0, 'battery', [-1.35, 1.72, 0.72]),
          wire('HV-Pluskabel', [-1.25, 1.22, 0.65], [1.15, 1.24, 0.65], 1, 0xff6b1a),
          wire('HV-Steuerbus', [-0.95, 1.24, -0.35], [0.95, 1.24, 0.42], 1, 0x36c7eb),
          test('HV-Isolation', [0.0, 1.36, 0.35], 2)
        ]
      },
      {
        name: 'Dual-E-Antrieb', part: 'Sport-Chassis', open: 3400, pay: 880, robot: 6900,
        phases: ['E-Motoren einsetzen', 'Inverter anschließen', 'Antriebs-Prüfstand'],
        ops: [
          fit('Front-E-Motor', [-1.38, 1.22, 0.1], 0, 'emotor', [-2.2, 1.65, 0.72]),
          fit('Heck-E-Motor', [1.38, 1.22, 0.1], 0, 'emotor', [2.2, 1.65, 0.72]),
          wire('Inverter-Leitung', [0.05, 1.28, 0.58], [1.28, 1.32, 0.52], 1, 0xff6b1a),
          bolt('Drehmoment-Lager', 1.38, 1.26, 0.74, 1),
          test('Drehmoment-Test', [0.0, 1.42, 0.2], 2)
        ]
      },
      {
        name: 'Carbon-Aero & Laser', part: 'Sport-Rohbau', open: 8400, pay: 1580, robot: 11200,
        phases: ['Carbon-Hülle & Heckflügel', 'Laserschweißen', 'Aero-Klarlack'],
        ops: [
          fit('Carbon-Karosse', [0.0, 1.38, 0.0], 0, 'body', [-1.2, 2.05, 0.62]),
          fit('Carbon-Heckflügel', [1.95, 1.78, 0.0], 0, 'spoiler', [2.55, 2.25, 0.68]),
          weld('Lasernaht Dach', -0.45, 1.72, 0.76, 1, 1.0),
          weld('Lasernaht Heck', 0.85, 1.56, 0.82, 1, 1.0),
          spray('Nano-Klarlack', 0.1, 1.55, 0.92, 2, 1.25, 0x70c7e6)
        ]
      },
      {
        name: 'Renn-Abnahme', part: 'E-Sportwagen', open: 19500, pay: 3150, robot: 18500,
        phases: ['Sporträder aufstecken', 'Zentralverschluss', 'LED & Prüfstand'],
        ops: [
          fit('Sportrad vorn', [-1.42, 1.18, 0.98], 0, 'wheel', [-2.2, 1.52, 1.45]),
          fit('Sportrad hinten', [1.42, 1.18, 0.98], 0, 'wheel', [2.2, 1.52, 1.45]),
          bolt('Zentralmutter vorn', -1.42, 1.18, 1.09, 1, 1.05),
          bolt('Zentralmutter hinten', 1.42, 1.18, 1.09, 1, 1.05),
          test('LED-Matrix', [-2.18, 1.35, 0.48], 2),
          test('Leistungsprüfstand', [0.25, 1.92, 0.2], 2)
        ]
      }
    ]
  },
  {
    id: 'lkw',
    code: 'W4',
    name: 'Werk IV · Schwerlast-LKW',
    vehicle: 'Schwerlast-LKW',
    short: 'Schwerlast-LKW',
    desc: 'Dreiachsige Zugmaschinen mit genietetem Stahlrahmen, V12-Diesel und Druckluftbremse.',
    unlockCost: 58000,
    power: 7,
    requires: ['presswerk', 'logistik'],
    plotPos: [22, 0, -14],
    plotRot: 0,
    accent: 0xc84b3c,
    interiorTheme: 'heavy',
    defaultPaint: 'signal',
    specs: [
      {
        name: 'Rahmen-Nietpresse', part: 'Schwerlast-Rahmen', open: 0, pay: 1350, robot: 12000,
        phases: ['Rahmennieten pressen', 'Querträger schweißen', 'Statik prüfen'],
        ops: [
          press('Rahmenniete VL', -1.75, 1.24, 0.72, 0, 1.3),
          press('Rahmenniete Mitte', 0.0, 1.24, 0.72, 0, 1.3),
          press('Rahmenniete HL', 1.75, 1.24, 0.72, 0, 1.3),
          weld('Traverse vorn', -0.88, 1.26, 0.76, 1),
          weld('Traverse hinten', 0.88, 1.26, 0.76, 1),
          test('Rahmenstatik', [0.0, 1.44, 0.25], 2)
        ]
      },
      {
        name: 'V12 & Tandemachse', part: 'LKW-Fahrgestell', open: 12500, pay: 2550, robot: 19500,
        phases: ['V12 & Tandemachse setzen', 'Federböcke sichern', 'Druckluft verlegen'],
        ops: [
          fit('V12-Turbodiesel', [-1.55, 1.48, 0.05], 0, 'engine', [-2.45, 2.15, 0.78]),
          fit('Tandemachse', [1.35, 1.22, 0.15], 0, 'axle', [2.25, 1.65, 0.82]),
          bolt('Federbock vorn', -1.55, 1.28, 0.82, 1),
          bolt('Federbock hinten', 1.35, 1.28, 0.82, 1),
          wire('Druckluft-Kreis', [-1.15, 1.32, 0.84], [1.25, 1.32, 0.84], 2, 0xe4a743)
        ]
      },
      {
        name: 'Fahrerhaus & Auspuff', part: 'Zugmaschine', open: 29000, pay: 4700, robot: 32000,
        phases: ['Fahrerhaus & Chrom-Auspuff', 'Kabinenhalter schweißen', 'Schutzlack auftragen'],
        ops: [
          fit('Fahrerhaus', [-1.55, 1.98, 0.0], 0, 'body', [-2.45, 2.65, 0.75]),
          fit('Chrom-Auspuff', [-0.55, 2.05, 1.05], 0, 'exhaust', [0.45, 2.42, 1.45]),
          weld('Kabinenhalter', -0.95, 1.45, 0.98, 1),
          spray('Rostschutz-Finish', 0.85, 1.52, 0.95, 2, 1.35, 0xc84b3c)
        ]
      },
      {
        name: 'Schwerlast-Abnahme', part: 'Schwerlast-LKW', open: 64000, pay: 9100, robot: 54000,
        phases: ['Zwillingsräder & Sattelplatte', 'Radnaben anziehen', 'Druckluft- & Bremsprobe'],
        ops: [
          fit('Zwillingsrad', [1.45, 1.24, 1.12], 0, 'wheel', [2.35, 1.62, 1.55]),
          bolt('Sattelplatte', 1.1, 1.62, 0.55, 0),
          bolt('Radnabe vorn', -1.85, 1.24, 1.12, 1),
          bolt('Radnabe hinten', 1.45, 1.24, 1.22, 1),
          test('Druckluftbremse', [-2.45, 1.65, 0.62], 2),
          test('Schwerlast-TÜV', [-1.2, 2.55, 0.45], 2)
        ]
      }
    ]
  },
  {
    id: 'stadtbus',
    code: 'W5',
    name: 'Werk V · E-Stadtbus',
    vehicle: 'E-Stadtbus',
    short: 'E-Stadtbus',
    desc: 'Niederflur-Elektrobus mit Panoramaverglasung und Dach-Batteriepacks.',
    unlockCost: 195000,
    power: 11,
    requires: ['batteriewerk', 'logistik', 'akademie'],
    plotPos: [0, 0, -34],
    plotRot: 0,
    accent: 0x3b8c66,
    interiorTheme: 'transit',
    defaultPaint: 'pearl',
    specs: [
      {
        name: 'Niederflur-Plattform', part: 'Niederflur-Boden', open: 0, pay: 4100, robot: 34000,
        phases: ['Bodenbleche prägen', 'Portalachsen einsetzen', 'Niveauregelung testen'],
        ops: [
          press('Bodenplatte vorn', -1.45, 1.18, 0.42, 0, 1.3),
          press('Bodenplatte hinten', 1.45, 1.18, 0.42, 0, 1.3),
          fit('Portalachse vorn', [-1.85, 1.2, 0.15], 1, 'axle', [-2.65, 1.62, 0.85]),
          fit('Portalachse hinten', [1.85, 1.2, 0.15], 1, 'axle', [2.65, 1.62, 0.85]),
          test('Niveauregelung', [0.0, 1.36, 0.3], 2)
        ]
      },
      {
        name: 'Dach-Akkus & HV-Netz', part: 'Bus-Antriebsmodul', open: 42000, pay: 7600, robot: 56000,
        phases: ['Dach-Akkus aufsetzen', 'HV-Sammelschienen legen', 'Thermokreis prüfen'],
        ops: [
          fit('Dach-Akku vorn', [-0.95, 1.68, 0.05], 0, 'battery', [-1.95, 2.25, 0.72]),
          fit('Dach-Akku hinten', [0.95, 1.68, 0.05], 0, 'battery', [1.95, 2.25, 0.72]),
          wire('HV-Brücke', [-0.85, 1.76, 0.65], [0.85, 1.76, 0.65], 1, 0xff6b1a),
          wire('Kühl-Steuerung', [-1.35, 1.55, 0.78], [0.25, 1.72, 0.72], 1, 0x36c7eb),
          test('Thermomanagement', [0.0, 1.88, 0.25], 2)
        ]
      },
      {
        name: 'Panoramaglas & Türen', part: 'Bus-Aufbau', open: 95000, pay: 14200, robot: 92000,
        phases: ['Panoramakabine & Türen', 'Dachspriegel schweißen', 'Fenster versiegeln'],
        ops: [
          fit('Panoramakabine', [0.0, 1.88, 0.0], 0, 'body', [-1.25, 2.55, 0.72]),
          fit('Doppeltür', [-0.65, 1.62, 1.12], 0, 'door', [-1.75, 1.95, 1.55]),
          weld('Dachspriegel vorn', -1.25, 2.42, 1.05, 1),
          weld('Dachspriegel hinten', 1.25, 2.42, 1.05, 1),
          spray('Fugendichtung', 0.45, 1.85, 1.14, 2, 1.3, 0x33474b)
        ]
      },
      {
        name: 'ÖPNV-Zulassung', part: 'E-Stadtbus', open: 185000, pay: 27500, robot: 150000,
        phases: ['Bus-Räder & Zielanzeige', 'Radnaben & Sitze', 'Fahrgast- & ÖPNV-Test'],
        ops: [
          fit('Busrad vorn', [-1.85, 1.22, 1.12], 0, 'wheel', [-2.55, 1.58, 1.55]),
          wire('LED-Zielanzeige', [-2.45, 2.22, 0.75], [-1.35, 1.95, 0.98], 0, 0xffa63d),
          bolt('Sitzschienen', 0.2, 1.58, 1.12, 1),
          bolt('Radnabe hinten', 1.85, 1.22, 1.18, 1),
          test('Türsensorik', [-0.65, 1.82, 1.14], 2),
          test('ÖPNV-Zulassung', [0.35, 2.45, 0.35], 2)
        ]
      }
    ]
  }
];

// ============================================================================
// 7 ENTERABLE INDUSTRIAL PLANTS (UNIQUE NON-CAR PRODUCTS & BESPOKE TASKS!)
// ============================================================================
export const BUILDINGS = [
  {
    id: 'kraftwerk',
    code: 'E1',
    name: 'Energie- & Solarwerk',
    short: 'Kraftwerk',
    vehicle: 'Energie-Modul',
    category: 'Energie-Anlage',
    desc: 'Fertige Solar- & Turbinenmodule am eigenen Band und liefere Strom (+8 MW/Stufe) für dein gesamtes Industriegelände.',
    baseCost: 1600,
    mult: 2.25,
    max: 5,
    power: 0,
    plotPos: [-44, 0, -14],
    accent: 0xe4a743,
    interiorTheme: 'energy',
    defaultPaint: 'post',
    effect: lv => '+' + (lv * 8) + ' MW Netz · ×' + (1 + (lv - 1) * 0.35).toFixed(2).replace('.', ',') + ' Band-Erlös',
    specs: [
      {
        name: 'Photovoltaik-Zellen', part: 'Solar-Modul', open: 0, pay: 110, robot: 1100,
        phases: ['Solarzellen auflegen', 'Zellstrings verkabeln', 'Wirkungsgrad messen'],
        ops: [
          fit('Solar-Panel links', [-0.85, 1.28, 0.05], 0, 'solar', [-1.85, 1.82, 0.72]),
          fit('Solar-Panel rechts', [0.85, 1.28, 0.05], 0, 'solar', [1.85, 1.82, 0.72]),
          wire('String-Plus', [-1.25, 1.36, 0.65], [1.25, 1.36, 0.65], 1, 0xe8b546),
          wire('String-Minus', [-1.25, 1.36, -0.45], [1.25, 1.36, -0.45], 1, 0x246b9e),
          test('Wirkungsgrad', [0.0, 1.52, 0.15], 2)
        ]
      },
      {
        name: 'Hochspannungs-Trafo', part: 'Trafo-Einheit', open: 680, pay: 225, robot: 1750,
        phases: ['Kupferspulen setzen', 'Kernbleche verpressen', 'Isolierharz sprühen', 'Spannungstest'],
        ops: [
          fit('Kupferspule', [0.0, 1.42, 0.0], 0, 'coil', [-1.25, 2.02, 0.72]),
          press('Trafo-Kern links', -0.95, 1.48, 0.45, 1, 1.25),
          press('Trafo-Kern rechts', 0.95, 1.48, 0.45, 1, 1.25),
          spray('Isolierharz', 0.0, 1.55, 0.68, 2, 1.2, 0xd49635),
          test('Spannungsprüfung', [0.0, 1.75, 0.2], 3)
        ]
      },
      {
        name: 'Turbinen-Gondel', part: 'Generator-Gondel', open: 1850, pay: 410, robot: 2900,
        phases: ['Gondel & Nabe setzen', 'Gehäuse schweißen', 'Wetterschutz lackieren'],
        ops: [
          fit('Turbinen-Gondel', [0.0, 1.62, 0.0], 0, 'nacelle', [-1.35, 2.28, 0.68]),
          weld('Flanschnaht vorn', -1.15, 1.55, 0.82, 1),
          weld('Flanschnaht Mitte', 0.0, 1.55, 0.82, 1),
          weld('Flanschnaht hinten', 1.15, 1.55, 0.82, 1),
          spray('Wetterschutz', 0.0, 1.78, 0.86, 2, 1.25, 0xeef1ec)
        ]
      },
      {
        name: 'Netzeinspeisung', part: 'Energie-Modul', open: 4400, pay: 820, robot: 4900,
        phases: ['Leistungsschalter verkabeln', 'Erdung verschrauben', 'Netz-Synchronisation'],
        ops: [
          wire('Phase L1–L3', [-1.25, 1.62, 0.78], [0.25, 1.85, 0.72], 0, 0xe4a743),
          wire('Wechselrichter-Bus', [0.35, 1.62, 0.78], [1.45, 1.85, 0.72], 0, 0x36c7eb),
          bolt('Erdung links', -1.25, 1.28, 0.86, 1),
          bolt('Erdung rechts', 1.25, 1.28, 0.86, 1),
          test('Frequenz 50 Hz', [-0.85, 1.98, 0.65], 2),
          test('Netzeinspeisung', [0.85, 1.98, 0.65], 2)
        ]
      }
    ]
  },
  {
    id: 'presswerk',
    code: 'P1',
    name: 'Presswerk & Gießerei',
    short: 'Presswerk',
    vehicle: 'Stahl-Baugruppe',
    category: 'Zuliefer-Werk',
    desc: 'Gieße Blöcke, walze Stahlcoils und presse Karosserieteile am eigenen Band (+15 % Bandtempo, +12 % Wert/Stufe).',
    baseCost: 2200,
    mult: 2.3,
    max: 5,
    power: 1.5,
    plotPos: [-44, 0, 14],
    accent: 0xc85c32,
    interiorTheme: 'foundry',
    defaultPaint: 'graphite',
    effect: lv => '+' + (lv * 12) + ' % Wert · +' + (lv * 15) + ' % Band · ×' + (1 + (lv - 1) * 0.35).toFixed(2).replace('.', ',') + ' Band-Erlös',
    specs: [
      {
        name: 'Alu-Gießform', part: 'Alu-Gussblock', open: 0, pay: 140, robot: 1350,
        phases: ['Gussform verpressen', 'Formklammern sichern', 'Ultraschall-Gefüge'],
        ops: [
          press('Formdruck links', -0.95, 1.48, 0.35, 0, 1.3),
          press('Formdruck rechts', 0.95, 1.48, 0.35, 0, 1.3),
          bolt('Formklammer VL', -1.15, 1.38, 0.72, 1),
          bolt('Formklammer VR', 1.15, 1.38, 0.72, 1),
          test('Ultraschall-Test', [0.0, 1.65, 0.25], 2)
        ]
      },
      {
        name: 'Heiß-Walzstraße', part: 'Stahl-Coil', open: 850, pay: 280, robot: 2100,
        phases: ['Glühblock einlegen', 'Walzstiche pressen', 'Blechstärke prüfen'],
        ops: [
          fit('Glühblock', [0.0, 1.32, 0.0], 0, 'billet', [-1.45, 1.88, 0.72]),
          press('Vorstich', -1.05, 1.44, 0.42, 1, 1.25),
          press('Mittelstich', 0.0, 1.44, 0.42, 1, 1.25),
          press('Feinstich', 1.05, 1.44, 0.42, 1, 1.25),
          test('Laser-Blechstärke', [0.0, 1.66, 0.45], 2)
        ]
      },
      {
        name: 'Tiefzieh-Presse', part: 'Press-Karosserieteil', open: 2300, pay: 520, robot: 3500,
        phases: ['Blechplatine einlegen', 'Tiefzieh-Hübe pressen', 'Kanten schweißen', '3D-Laser-Scan'],
        ops: [
          fit('Blechplatine', [0.0, 1.36, 0.0], 0, 'steel_sheet', [-1.35, 1.98, 0.72]),
          press('Tiefzug vorn', -0.85, 1.52, 0.38, 1, 1.35),
          press('Tiefzug hinten', 0.85, 1.52, 0.38, 1, 1.35),
          weld('Verstärkungsnaht', 0.0, 1.46, 0.82, 2),
          test('3D-Laser-Scan', [0.25, 1.72, 0.55], 3)
        ]
      },
      {
        name: 'Verzinkung & Bündel', part: 'Stahl-Baugruppe', open: 5400, pay: 1020, robot: 5900,
        phases: ['Zinkbad aufsprühen', 'Stahlbänder pressen', 'Härtetest & Freigabe'],
        ops: [
          spray('Zinkschicht links', -0.95, 1.55, 0.75, 0, 1.2, 0xbec8c4),
          spray('Zinkschicht rechts', 0.95, 1.55, 0.75, 0, 1.2, 0xbec8c4),
          press('Bündelpresse', 0.0, 1.62, 0.42, 1, 1.3),
          bolt('Spannband', 0.85, 1.42, 0.88, 1),
          test('Härtetest', [-0.75, 1.72, 0.55], 2),
          test('Werksfreigabe', [0.75, 1.72, 0.55], 2)
        ]
      }
    ]
  },
  {
    id: 'lackiererei',
    code: 'L1',
    name: 'Lackiererei & Autohaus',
    short: 'Lackiererei',
    vehicle: 'Veredeltes Fahrzeug',
    category: 'Veredelung',
    desc: 'Grundiere, lackiere und veredele Karosserien an deiner Lackierstraße. Schaltet Lackfarben frei (+18 % Lack-Erlös/Stufe).',
    baseCost: 3400,
    mult: 2.35,
    max: 5,
    power: 1.5,
    plotPos: [0, 0, 14],
    accent: 0xd97d36,
    interiorTheme: 'paintshop',
    defaultPaint: 'signal',
    effect: lv => '+' + (lv * 18) + ' % Lack-Erlös · Farbwahl · ×' + (1 + (lv - 1) * 0.35).toFixed(2).replace('.', ',') + ' Band-Erlös',
    specs: [
      {
        name: 'KTL-Grundierung', part: 'KTL-Karosse', open: 0, pay: 195, robot: 1850,
        phases: ['Grundierung sprühen', 'Kanten versiegeln', 'Schichtdicke prüfen'],
        ops: [
          spray('Grundierung Front', -1.2, 1.42, 0.84, 0, 1.15, 0xc7cec8),
          spray('Grundierung Dach', 0.0, 1.82, 0.55, 0, 1.15, 0xc7cec8),
          spray('Grundierung Heck', 1.2, 1.42, 0.84, 0, 1.15, 0xc7cec8),
          test('Schichtdicke µm', [0.0, 1.92, 0.45], 1)
        ]
      },
      {
        name: 'Basislack-Kabine', part: 'Basislack-Karosse', open: 1200, pay: 380, robot: 2850,
        phases: ['Farbkartusche einsetzen', 'Basislack sprühen', 'Farbspektrum prüfen'],
        ops: [
          fit('Farbkartusche', [-1.55, 1.38, 0.72], 0, 'paint_can', [-2.35, 1.78, 1.22]),
          spray('Basislack vorn', -1.05, 1.45, 0.88, 1, 1.2),
          spray('Basislack Seite', 0.05, 1.52, 0.92, 1, 1.2),
          spray('Basislack hinten', 1.15, 1.45, 0.88, 1, 1.2),
          test('Farbspektrum', [0.0, 1.78, 0.75], 2)
        ]
      },
      {
        name: 'Klarlack & Design', part: 'Glanz-Karosse', open: 3200, pay: 710, robot: 4800,
        phases: ['Design-Streifen auflegen', 'Klarlack sprühen', 'Glanzgrad messen'],
        ops: [
          fit('Rennstreifen', [0.0, 1.88, 0.15], 0, 'stripe', [-1.15, 2.38, 0.75]),
          spray('Klarlack 1', -0.85, 1.62, 0.85, 1, 1.25, 0xeef8ff),
          spray('Klarlack 2', 0.85, 1.62, 0.85, 1, 1.25, 0xeef8ff),
          test('Glanzgrad-Sensor', [0.0, 1.95, 0.55], 2)
        ]
      },
      {
        name: 'Showroom-Finish', part: 'Veredeltes Fahrzeug', open: 7600, pay: 1420, robot: 8100,
        phases: ['Chromleisten montieren', 'Felgenschlösser anziehen', 'Lichttunnel-Abnahme'],
        ops: [
          fit('Chromleiste', [0.0, 1.42, 0.96], 0, 'chrome_trim', [-1.25, 1.88, 1.42]),
          bolt('Felgenschloss vorn', -1.35, 1.18, 1.05, 1),
          bolt('Felgenschloss hinten', 1.35, 1.18, 1.05, 1),
          test('Lichttunnel', [-1.25, 1.72, 0.72], 2),
          test('Showroom-Übergabe', [0.65, 1.95, 0.45], 2)
        ]
      }
    ]
  },
  {
    id: 'wohnviertel',
    code: 'S1',
    name: 'Werkssiedlung & Modulbau',
    short: 'Siedlung',
    vehicle: 'Wohn- & Gewerbemodul',
    category: 'Stadtbau-Werk',
    desc: 'Fertige Fertighaus- und Gewerbemodule am eigenen Band. Bringt Einwohner und senkt Ausbaukosten (-5 %/Stufe).',
    baseCost: 4800,
    mult: 2.4,
    max: 5,
    power: 1.5,
    plotPos: [-44, 0, -34],
    accent: 0x6c9a7a,
    interiorTheme: 'timber',
    defaultPaint: 'pearl',
    effect: lv => (lv * 120) + ' Einw. · -' + (lv * 5) + ' % Kosten · ×' + (1 + (lv - 1) * 0.35).toFixed(2).replace('.', ',') + ' Band-Erlös',
    specs: [
      {
        name: 'Stahl-Fundament', part: 'Haus-Fundament', open: 0, pay: 265, robot: 2500,
        phases: ['Stahlträger einlegen', 'Bodenanker pressen & sichern', 'Statik prüfen'],
        ops: [
          fit('Stahlträger', [0.0, 1.18, 0.1], 0, 'beam', [-1.35, 1.75, 0.78]),
          press('Bodenanker links', -1.25, 1.24, 0.58, 1, 1.2),
          press('Bodenanker rechts', 1.25, 1.24, 0.58, 1, 1.2),
          bolt('Eckwinkel', 0.0, 1.24, 0.78, 1),
          test('Statik-Prüfung', [0.0, 1.45, 0.25], 2)
        ]
      },
      {
        name: 'Wand- & Dämmmodule', part: 'Dämm-Rahmen', open: 1650, pay: 520, robot: 3900,
        phases: ['Fertigwände setzen', 'Dämmschaum sprühen', 'Wärmebild-Test'],
        ops: [
          fit('Frontwand', [-0.95, 1.62, 0.65], 0, 'wall', [-2.05, 2.05, 1.22]),
          fit('Seitenwand', [0.95, 1.62, 0.65], 0, 'wall', [2.05, 2.05, 1.22]),
          spray('Fassaden-Dämmung', 0.0, 1.65, 0.92, 1, 1.35, 0xe8dfd0),
          test('Wärmebild-Scan', [0.0, 1.85, 0.75], 2)
        ]
      },
      {
        name: 'Fenster & Solardach', part: 'Rohbau-Haus', open: 4400, pay: 960, robot: 6500,
        phases: ['Fensterfront & Dach setzen', 'Dachsparren sichern', 'Regendichtheit'],
        ops: [
          fit('Fensterfront', [-0.45, 1.62, 0.96], 0, 'window', [-1.65, 1.98, 1.42]),
          fit('Solardach', [0.0, 2.28, 0.0], 0, 'roof', [1.35, 2.75, 0.65]),
          bolt('Sparren links', -1.25, 2.15, 0.92, 1),
          bolt('Sparren rechts', 1.25, 2.15, 0.92, 1),
          test('Regentest', [0.25, 2.25, 0.65], 2)
        ]
      },
      {
        name: 'Haus-Elektrik & Übergabe', part: 'Wohn- & Gewerbemodul', open: 10200, pay: 1920, robot: 11200,
        phases: ['Stromkreise verkabeln', 'Innenputz sprühen', 'Bauabnahme'],
        ops: [
          wire('Licht-Kreis', [-1.15, 1.68, 0.96], [0.15, 1.95, 0.96], 0, 0x3b8c66),
          wire('Solar-Speicher', [0.25, 2.18, 0.85], [1.25, 1.48, 0.96], 0, 0xe4a743),
          spray('Fassaden-Finish', 0.0, 1.65, 1.02, 1, 1.3, 0xf2ece0),
          test('Elektro-Check', [-0.95, 1.68, 0.98], 2),
          test('Bauabnahme', [0.85, 1.95, 0.88], 2)
        ]
      }
    ]
  },
  {
    id: 'akademie',
    code: 'A1',
    name: 'Ingenieurbüro & Akademie',
    short: 'Akademie',
    vehicle: 'Roboter-Steuereinheit',
    category: 'Forschungswerk',
    desc: 'Montiere Roboter-Steuerungen, LiDAR-Sensoren & Prototypen am Laborband (+15 % Roboter-Tempo/Stufe & Forschung).',
    baseCost: 6200,
    mult: 2.45,
    max: 5,
    power: 2,
    plotPos: [0, 0, -14],
    accent: 0x4b7f98,
    interiorTheme: 'lab',
    defaultPaint: 'cobalt',
    effect: lv => '+' + (lv * 15) + ' % Roboter-Tempo · ×' + (1 + (lv - 1) * 0.35).toFixed(2).replace('.', ',') + ' Band-Erlös',
    specs: [
      {
        name: 'Rechen-Platine', part: 'Rechen-Kern', open: 0, pay: 350, robot: 3300,
        phases: ['CPU-Kern einsetzen', 'Datenbus verkabeln & löten', 'Takt-Diagnose'],
        ops: [
          fit('CPU-Modul', [0.0, 1.32, 0.05], 0, 'pcb', [-1.15, 1.82, 0.68]),
          wire('Datenbus A', [-0.95, 1.38, 0.55], [0.05, 1.42, 0.35], 1, 0x36c7eb),
          weld('Lötbrücke 1', 0.65, 1.36, 0.48, 1, 1.0),
          weld('Lötbrücke 2', 1.15, 1.36, 0.48, 1, 1.0),
          test('Takt-Diagnose', [0.0, 1.56, 0.25], 2)
        ]
      },
      {
        name: 'Optik & LiDAR-Rack', part: 'Sensor-Rack', open: 2200, pay: 690, robot: 5200,
        phases: ['LiDAR-Kopf einsetzen', 'Optik verkabeln & justieren', 'Kalibrieren'],
        ops: [
          fit('LiDAR-Turm', [0.0, 1.62, 0.0], 0, 'lidar', [-1.25, 2.15, 0.72]),
          wire('Glasfaser-Link', [-1.05, 1.45, 0.62], [0.0, 1.65, 0.48], 1, 0x48e0ff),
          bolt('Justierschraube L', -0.85, 1.42, 0.72, 1),
          bolt('Justierschraube R', 0.85, 1.42, 0.72, 1),
          test('Optik-Kalibrierung', [0.0, 1.85, 0.35], 2)
        ]
      },
      {
        name: 'Steuerschrank-Bau', part: 'Steuerschrank', open: 5800, pay: 1280, robot: 8600,
        phases: ['Gehäuse führen', 'Schirmung löten', 'Schutzlack sprühen', 'Dauerlast-Test'],
        ops: [
          fit('Rack-Gehäuse', [0.0, 1.62, 0.0], 0, 'rack', [-1.35, 2.22, 0.72]),
          weld('EMV-Schirmung L', -0.95, 1.52, 0.76, 1),
          weld('EMV-Schirmung R', 0.95, 1.52, 0.76, 1),
          spray('Antistatik-Lack', 0.0, 1.68, 0.82, 2, 1.2, 0x4b7f98),
          test('Dauerlast-Test', [0.25, 1.85, 0.65], 3)
        ]
      },
      {
        name: 'Servo-Prüfstand', part: 'Roboter-Steuereinheit', open: 13500, pay: 2550, robot: 14800,
        phases: ['Servo-Antrieb setzen', 'Steuerkabel stecken', 'Software & CE-Zertifikat'],
        ops: [
          fit('Servo-Achse', [0.95, 1.65, 0.15], 0, 'emotor', [1.95, 2.15, 0.78]),
          wire('CAN-Bus', [-1.1, 1.55, 0.78], [0.85, 1.68, 0.62], 1, 0xe36a2c),
          wire('Not-Aus-Kreis', [-0.95, 1.32, 0.78], [0.65, 1.32, 0.78], 1, 0xd9483b),
          test('Firmware-Check', [-0.65, 1.82, 0.76], 2),
          test('CE-Zertifikat', [0.85, 2.02, 0.45], 2)
        ]
      }
    ]
  },
  {
    id: 'logistik',
    code: 'G1',
    name: 'Spedition & Güterbahnhof',
    short: 'Bahnhof',
    vehicle: 'Güter-Container',
    category: 'Logistik-Terminal',
    desc: 'Baue Drehgestelle & Fracht-Container am Verladeband. Bringt Güterzug-Anschluss und +20 %/Stufe Versandprämie.',
    baseCost: 8500,
    mult: 2.5,
    max: 5,
    power: 2.5,
    plotPos: [44, 0, -14],
    accent: 0x5c6e78,
    interiorTheme: 'rail',
    defaultPaint: 'signal',
    effect: lv => '+' + (lv * 20) + ' % Versand · ×' + (1 + (lv - 1) * 0.35).toFixed(2).replace('.', ',') + ' Band-Erlös',
    specs: [
      {
        name: 'Schwerlast-Palette', part: 'Fracht-Plattform', open: 0, pay: 490, robot: 4600,
        phases: ['Stahlkufen einlegen', 'Zurrösen verpressen', 'Traglast-Waage'],
        ops: [
          fit('Stahlkufe', [0.0, 1.16, 0.1], 0, 'beam', [-1.45, 1.72, 0.78]),
          press('Zurröse links', -1.25, 1.24, 0.72, 1, 1.2),
          press('Zurröse rechts', 1.25, 1.24, 0.72, 1, 1.2),
          bolt('Spannbolzen', 0.0, 1.24, 0.78, 1),
          test('Traglast-Waage', [0.0, 1.44, 0.25], 2)
        ]
      },
      {
        name: 'Waggon-Drehgestell', part: 'Schienen-Drehgestell', open: 3100, pay: 960, robot: 7200,
        phases: ['Schienenachsen setzen', 'Puffer & Bremsleitung', 'Spurmaß prüfen'],
        ops: [
          fit('Radsatz vorn', [-1.45, 1.2, 0.1], 0, 'bogie', [-2.35, 1.65, 0.85]),
          fit('Radsatz hinten', [1.45, 1.2, 0.1], 0, 'bogie', [2.35, 1.65, 0.85]),
          bolt('Puffer vorn', -2.05, 1.32, 0.65, 1),
          wire('Zug-Bremsleitung', [-1.75, 1.28, 0.76], [1.75, 1.28, 0.76], 1, 0xe4a743),
          test('Spurmaß 1435 mm', [0.0, 1.42, 0.3], 2)
        ]
      },
      {
        name: 'Container-Bau', part: 'Fracht-Container', open: 8200, pay: 1780, robot: 12000,
        phases: ['Container aufsetzen', 'Eckbeschläge schweißen', 'Seewasser-Lack', 'Zoll-Scan'],
        ops: [
          fit('ISO-Container', [0.0, 1.85, 0.0], 0, 'container', [-1.45, 2.55, 0.72]),
          weld('Eckbeschlag VL', -1.85, 1.45, 0.96, 1),
          weld('Eckbeschlag VR', 1.85, 1.45, 0.96, 1),
          spray('Seewasser-Schutz', 0.0, 1.85, 1.02, 2, 1.35, 0xc84b3c),
          test('Zoll-Röntgen', [0.25, 2.05, 0.85], 3)
        ]
      },
      {
        name: 'Zug-Abfertigung', part: 'Güter-Container', open: 18500, pay: 3550, robot: 20500,
        phases: ['Zugkupplung montieren', 'Sicherung verschrauben', 'Brems- & Gleisfreigabe'],
        ops: [
          fit('Schwerlast-Kupplung', [-2.15, 1.32, 0.25], 0, 'coupler', [-2.85, 1.75, 0.98]),
          bolt('Kupplungsbolzen', -2.05, 1.35, 0.72, 1),
          bolt('Container-Lock', 1.75, 1.32, 0.98, 1),
          test('Bremsprobe', [-1.45, 1.72, 0.88], 2),
          test('Gleisfreigabe', [0.65, 2.38, 0.55], 2)
        ]
      }
    ]
  },
  {
    id: 'batteriewerk',
    code: 'B1',
    name: 'Batterie- & Elektronikwerk',
    short: 'Batteriewerk',
    vehicle: 'Hochvolt-Speicherpack',
    category: 'Hightech-Werk',
    desc: 'Fertige Hochvolt-Akkupacks am Reinraumband. Voraussetzung für E-Sportwagen & E-Stadtbus (+16 %/Stufe auf alle Werke).',
    baseCost: 11500,
    mult: 2.55,
    max: 5,
    power: 3,
    plotPos: [44, 0, 14],
    accent: 0x2e88a6,
    interiorTheme: 'cleanroom',
    defaultPaint: 'graphite',
    effect: lv => '+' + (lv * 16) + ' % Hightech · ×' + (1 + (lv - 1) * 0.35).toFixed(2).replace('.', ',') + ' Band-Erlös',
    specs: [
      {
        name: 'Lithium-Zellstapel', part: 'Lithium-Zellblock', open: 0, pay: 690, robot: 6400,
        phases: ['Zellblöcke einsetzen', 'Stapel verpressen', 'Zell-Balancing'],
        ops: [
          fit('Zellblock A', [-0.88, 1.28, 0.05], 0, 'battery', [-1.85, 1.82, 0.72]),
          fit('Zellblock B', [0.88, 1.28, 0.05], 0, 'battery', [1.85, 1.82, 0.72]),
          press('Zellpresse links', -0.88, 1.46, 0.42, 1, 1.25),
          press('Zellpresse rechts', 0.88, 1.46, 0.42, 1, 1.25),
          test('Zell-Balancing', [0.0, 1.62, 0.25], 2)
        ]
      },
      {
        name: 'Kühlplattform', part: 'Akku-Träger', open: 4400, pay: 1350, robot: 10200,
        phases: ['Kühlplatte einlegen', 'Wärmeleitpaste sprühen', 'Flansche sichern', 'Druckprüfung'],
        ops: [
          fit('Kühlplatte', [0.0, 1.26, 0.0], 0, 'cooling_plate', [-1.35, 1.85, 0.72]),
          spray('Wärmeleitpaste', 0.0, 1.38, 0.55, 1, 1.25, 0x58c7e0),
          bolt('Kühlflansch L', -1.25, 1.32, 0.72, 2),
          bolt('Kühlflansch R', 1.25, 1.32, 0.72, 2),
          test('Dichtheitsdruck', [0.0, 1.54, 0.35], 3)
        ]
      },
      {
        name: 'Hochvolt-Verschaltung', part: 'HV-Akku-Pack', open: 11500, pay: 2480, robot: 16800,
        phases: ['HV-Stromschienen legen', 'Gehäuse laserschweißen', 'HV-Isolation prüfen'],
        ops: [
          wire('HV-Schiene 1', [-1.35, 1.48, 0.65], [-0.1, 1.48, 0.65], 0, 0xff6b1a),
          wire('HV-Schiene 2', [0.1, 1.48, 0.65], [1.35, 1.48, 0.65], 0, 0xff6b1a),
          weld('Lasernaht vorn', -0.75, 1.56, 0.86, 1, 1.05),
          weld('Lasernaht hinten', 0.75, 1.56, 0.86, 1, 1.05),
          test('800V-Isolation', [0.0, 1.72, 0.45], 2)
        ]
      },
      {
        name: 'BMS & Kapazitätstest', part: 'Hochvolt-Speicherpack', open: 26000, pay: 4950, robot: 28500,
        phases: ['BMS-Steuergerät setzen', 'HV-Stecker verbinden', 'Thermo- & Kapazitätstest'],
        ops: [
          fit('BMS-Einheit', [0.0, 1.64, 0.15], 0, 'bms', [-1.25, 2.15, 0.82]),
          wire('HV-Hauptstecker', [-1.35, 1.52, 0.86], [-0.2, 1.66, 0.68], 1, 0xff6b1a),
          wire('Sensor-Kabel', [1.35, 1.52, 0.86], [0.2, 1.66, 0.68], 1, 0x36c7eb),
          test('Thermotest', [-0.85, 1.82, 0.65], 2),
          test('Kapazitätstest', [0.85, 1.82, 0.65], 2)
        ]
      }
    ]
  }
];

export const ALL_HALLS = [...HALLS, ...BUILDINGS];

export const RESEARCH = [
  {
    id: 'blueprints',
    name: 'Takt-Vorlagen (Blaupausen)',
    desc: 'Übertrage ein aufgenommenes Roboter-Tempo per Klick auf Stationen in anderen Werkhallen.',
    cost: 3200,
    requires: 'akademie'
  },
  {
    id: 'laserGauge',
    name: 'Präzisions-Sensorik',
    desc: 'Verbreitert das grüne Prüffenster deutlich und verdoppelt den Präzisions-Bonus bei genauen Messungen.',
    cost: 4800,
    requires: 'akademie'
  },
  {
    id: 'multiGripper',
    name: 'Mehrfach-Greifer',
    desc: 'Alle Industrieroboter in deiner gesamten Stadt arbeiten 28 % schneller.',
    cost: 12000,
    requires: 'akademie'
  },
  {
    id: 'syncDrive',
    name: 'Synchron-Fördernetz',
    desc: 'Erhöht die Förderbandgeschwindigkeit in allen Hallen um 30 % und gibt +1 Pufferplatz überall.',
    cost: 22000,
    requires: 'presswerk'
  },
  {
    id: 'railLink',
    name: 'Schwerlast-Gleisanschluss',
    desc: 'Steigert den Verkaufserlös aller ausgelieferten Produkte um 30 %.',
    cost: 48000,
    requires: 'logistik'
  },
  {
    id: 'smartCity',
    name: 'Autonome Industriestadt',
    desc: 'Vernetzt alle Werke, reduziert den Stromverbrauch um 25 % und erhöht den Gesamtumsatz um 35 %.',
    cost: 140000,
    requires: 'batteriewerk'
  }
];

export const PERSONAL = {
  pace: ['Laufschuhe', 'Schneller durch die Werkhalle', 65],
  skill: ['Werkzeugführung', 'Mehr Tempo bei Handarbeit', 85],
  bonus: ['Meisterbrief', 'Höhere Prämie für eigene Montage', 150]
};

export const STATION_UP = {
  tool: ['Werkzeug', 'Schneller bearbeiten', 1.7, 6],
  quality: ['Qualität', 'Höhere Stückprämie', 2.2, 6],
  belt: ['Bandantrieb', 'Schneller transportieren', 1.65, 5],
  buffer: ['Staustrecke', 'Ein zusätzlicher Pufferplatz', 1.45, 3],
  staff: ['Handwerker', 'Hilft nach deinem ersten Handgriff', 3.1, 4]
};

export const CITY_TIERS = [
  { minScore: 0, name: 'Einzelwerkstatt', desc: 'Ein erstes Fahrzeug am Band' },
  { minScore: 3, name: 'Autowerk', desc: 'Mehrere Stationen & erste Zulieferer' },
  { minScore: 8, name: 'Gewerbepark', desc: 'Vernetzte Hallen & eigene Flotten' },
  { minScore: 16, name: 'Industriekomplex', desc: 'Mehrere Fahrzeugklassen & Bahnanbindung' },
  { minScore: 26, name: 'Industriestadt', desc: 'Voll ausgebaute Automobil-Metropole' }
];

// ---- 6. First-Person Held Tools ----
export const TOOLS = [
  { id: 'wrench',  key: '1', name: 'Schlagschrauber', short: 'Schrauber', kinds: ['bolt', 'repair'], color: '#e36a2c' },
  { id: 'welder',  key: '2', name: 'Schweißbrenner',  short: 'Brenner',   kinds: ['weld', 'press'],  color: '#f2a727' },
  { id: 'sprayer', key: '3', name: 'Lackierpistole',  short: 'Pistole',   kinds: ['spray'],          color: '#c96ef0' },
  { id: 'pliers',  key: '4', name: 'Kabel- & Greifzange', short: 'Zange', kinds: ['wire', 'fit'],    color: '#54c4dc' },
  { id: 'tablet',  key: '5', name: 'Prüf-Tablet',     short: 'Tablet',    kinds: ['test'],           color: '#46c774' }
];

// ---- 2. Physical Supply Chain Goods ----
export const SUPPLY_ITEMS = [
  { id: 'steel',   name: 'Stahl & Bleche',  short: 'Stahl',  producer: 'presswerk',    batchCost: 420,  batchQty: 12, color: '#c85c32' },
  { id: 'paint',   name: 'Lack-Chargen',    short: 'Lack',   producer: 'lackiererei',  batchCost: 540,  batchQty: 12, color: '#d97d36' },
  { id: 'battery', name: 'HV-Akkupacks',    short: 'Akku',   producer: 'batteriewerk', batchCost: 980,  batchQty: 8,  color: '#34b4d8' },
  { id: 'chips',   name: 'Steuergeräte',    short: 'Chips',  producer: 'akademie',     batchCost: 760,  batchQty: 10, color: '#4b8fb0' }
];

export const SUPPLY_CONSUMERS = {
  kompakt:     { steel: 1, paint: 1 },
  transporter: { steel: 2, paint: 1 },
  elektro:     { steel: 1, battery: 1, chips: 1 },
  lkw:         { steel: 3, chips: 1 },
  stadtbus:    { steel: 2, battery: 2, chips: 1 }
};

// ---- 5. Maintenance & Shop-Floor Faults ----
export const FAULT_TYPES = [
  { id: 'calibration', name: 'Roboter-Kalibrierung', desc: 'Greifachse leicht versetzt — am Schaltschrank neu kalibrieren.' },
  { id: 'breaker',     name: 'Sicherung ausgelöst',  desc: 'Lastspitze am Takt-Terminal — Hauptschalter zurücksetzen.' },
  { id: 'jam',         name: 'Förderband-Klemmer',   desc: 'Trägerpalette verkantet — Führung freigeben.' },
  { id: 'overheat',    name: 'Werkzeug überhitzt',   desc: 'Kühlkreislauf entlüften und Spindel neu starten.' }
];

// ---- 3. Executive HQ Custom Model Configurator & Finance ----
export const CUSTOM_DRIVES = [
  { id: 'v8',      name: 'V8-Saugmotor',      power: '320 PS', range: '680 km', valMult: 1.00, speedBonus: 0,  electric: false },
  { id: 'hybrid',  name: 'Turbo-Hybrid',      power: '410 PS', range: '890 km', valMult: 1.14, speedBonus: 18, electric: false },
  { id: 'dualev',  name: 'Dual-Motor E-Drive',power: '540 PS', range: '640 km', valMult: 1.24, speedBonus: 36, electric: true },
  { id: 'h2',      name: 'Wasserstoff-Zelle', power: '480 PS', range: '960 km', valMult: 1.32, speedBonus: 24, electric: true }
];

export const CUSTOM_TRIMS = [
  { id: 'serie',  name: 'Serie',  desc: 'Solide Großserie',      valMult: 1.00, taktMult: 1.00 },
  { id: 'sport',  name: 'Sport',  desc: 'Carbon & Sportfahrwerk', valMult: 1.15, taktMult: 0.96 },
  { id: 'luxus',  name: 'Luxus',  desc: 'Leder & Panoramadach',   valMult: 1.26, taktMult: 0.92 },
  { id: 'flotte', name: 'Flotte', desc: 'Gewerbe-Volumenpaket',   valMult: 0.96, taktMult: 1.14 }
];

export const PRICE_STRATEGIES = [
  { id: 'volume',   name: 'Volumen',     desc: '+15 % Takt · -8 % Marge',  valMult: 0.92, taktMult: 1.15 },
  { id: 'balanced', name: 'Ausgewogen',  desc: 'Optimales Verhältnis',      valMult: 1.05, taktMult: 1.02 },
  { id: 'premium',  name: 'Premium',     desc: '+22 % Marge · -8 % Takt',  valMult: 1.22, taktMult: 0.92 }
];

export const LOAN_OFFERS = [
  { id: 'small',  name: 'Werkstatt-Kredit', amount: 25000,  repay: 28500,  rate: '14 % Zins · Rückzahlung automatisch (20 % je Auslieferung)' },
  { id: 'medium', name: 'Industrie-Kredit', amount: 100000, repay: 116000, rate: '16 % Zins · Rückzahlung automatisch (20 % je Auslieferung)' },
  { id: 'large',  name: 'Konzern-Anleihe',  amount: 300000, repay: 354000, rate: '18 % Zins · Rückzahlung automatisch (20 % je Auslieferung)' }
];

// ---- 4. Test Track Vehicle Driving Physics ----
export const VEHICLE_DRIVE_SPECS = {
  kompakt:     { label: 'V8-Klassiker',    maxKmh: 178, accel: 16.5, turn: 2.25, electric: false },
  transporter: { label: 'E-Lieferwagen',   maxKmh: 138, accel: 12.5, turn: 1.85, electric: true },
  elektro:     { label: 'E-Sportwagen',    maxKmh: 226, accel: 24.0, turn: 2.55, electric: true },
  lkw:         { label: 'Schwerlast-LKW',  maxKmh: 108, accel: 9.2,  turn: 1.42, electric: false },
  stadtbus:    { label: 'E-Stadtbus',      maxKmh: 96,  accel: 8.8,  turn: 1.32, electric: true }
};

