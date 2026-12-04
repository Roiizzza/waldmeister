"use strict";
const $ = (id) => document.getElementById(id),
  panel = $("panel"),
  hud = $("hud");
const zones = [
  "Scraplands",
  "Iron Factory",
  "Dead City",
  "Frozen Core",
  "Inferno Zone",
  "Omega Complex",
];
const colors = [0x243245, 0x16353b, 0x302a41, 0x1d3e51, 0x452a31, 0x222944];
const modes = [
  "Survival",
  "Elimination",
  "Extraction",
  "Convoy",
  "Siege",
  "Defense",
  "Hunt",
  "Endless",
];
const bosses = [
  "SCRAP KING",
  "IRON BEHEMOTH",
  "SKY DEVOURER",
  "FROST CORE",
  "CALDERA",
  "OMEGA PRIME",
];
const forms = ["Scrapper", "Hunter", "Destroyer", "Titan", "Overlord"];
const guns = [
  "MG",
  "Laser",
  "Raketenwerfer",
  "Plasma",
  "Flammenwerfer",
  "Railgun",
];
const fused = [
  "Minigun",
  "Schwerer Energielaser",
  "Suchraketenwerfer",
  "Ionenkanone",
  "Inferno-Kanone",
  "Titan Railgun",
];
const needs = [
  "MG ×3",
  "Laser ×3",
  "Zielcomputer",
  "EMP",
  "Treibstoffmodul",
  "Hochleistungsreaktor",
];
const parts = [
  "Chassis",
  "Antrieb",
  "Waffe",
  "Panzerung",
  "Reaktor",
  "Sensorik",
  "Spezialmodul",
];
const chips = [
  "Zielcomputer",
  "EMP",
  "Treibstoffmodul",
  "Hochleistungsreaktor",
];
const gunColor = [0xffd686, 0xff565a, 0xff9148, 0x66bfff, 0xff682f, 0x8affde];
const initial = {
  cleared: 0,
  scrap: 0,
  cores: 0,
  plans: 0,
  levels: Array(7).fill(0),
  gun: 0,
  owned: [1, 0, 0, 0, 0, 0],
  chips: [0, 0, 0, 0],
  fusion: Array(6).fill(false),
  science: 0,
  best: 0,
};
let save = structuredClone(initial);
try {
  Object.assign(save, JSON.parse(localStorage.getItem("mech-evolution-v1")));
} catch {}
const persist = () => {
  try {
    localStorage.setItem("mech-evolution-v1", JSON.stringify(save));
  } catch {}
};
let selected = Math.min(save.cleared, 35),
  screen = "home",
  r = null,
  hero,
  terrain,
  units = [],
  drops = [],
  effects = [],
  covers = [],
  goal,
  stick = null,
  tap = 0,
  keys = new Set(),
  last = 0,
  previewTime = 0;
const renderer = new THREE.WebGLRenderer({
  canvas: $("world"),
  antialias: true,
  powerPreference: "low-power",
});
renderer.setPixelRatio(options.quality ? Math.min(devicePixelRatio, 1.7) : 1);
renderer.outputEncoding = THREE.sRGBEncoding;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 0.92;
const scene = new THREE.Scene(),
  camera = new THREE.PerspectiveCamera(42, 1, 0.1, 180);
scene.add(new THREE.HemisphereLight(0xe4f3ff, 0x3e4659, 0.8));
const sun = new THREE.DirectionalLight(0xffe2ac, 1.12);
sun.position.set(-6, 13, 7);
scene.add(sun);
const cube = new THREE.BoxGeometry(),
  cylinder = new THREE.CylinderGeometry(0.5, 0.5, 1, 10),
  materials = new Map();
function piece(group, x, y, z, w, h, d, color, geo = cube) {
  if (!materials.has(color))
    materials.set(
      color,
      new THREE.MeshStandardMaterial({
        color: new THREE.Color(color).convertSRGBToLinear(),
        roughness: 0.72,
        metalness: 0.27,
      }),
    );
  const m = new THREE.Mesh(geo, materials.get(color));
  m.scale.set(w, h, d);
  m.position.set(x, y, z);
  group.add(m);
  return m;
}
function mech(stage, enemy = false) {
  const g = new THREE.Group(),
    paint = enemy ? 0xef224a : 0x00bd9b,
    dark = 0x152436,
    trim = enemy ? 0xff7357 : 0x91f5e1;
  g.userData.legs = [];
  for (const s of [-1, 1]) {
    const leg = new THREE.Group();
    leg.position.x = s * 0.47;
    g.add(leg);
    g.userData.legs.push(leg);
    piece(leg, 0, 0.24, 0.13, 0.62, 0.44, 1, dark);
    piece(leg, 0, 0.74, 0, 0.36, 0.78, 0.49, 0x617079);
    piece(leg, 0, 1, 0.19, 0.54, 0.42, 0.48, paint);
    piece(g, s * 0.96, 1.94, 0.04, 0.5, 0.75, 0.66, paint);
    piece(g, s * 0.98, 1.65, 0.43, 0.3, 0.3, 1.1, dark);
    if (stage > 0) piece(g, s * 1.04, 2.38, 0, 0.78, 0.3, 0.9, paint);
    if (stage > 1) piece(g, s * 0.67, 2.64, -0.25, 0.4, 0.5, 0.95, dark);
    if (stage > 2) piece(g, s * 1.03, 1.75, 0.65, 0.56, 0.52, 1.15, 0x52626b);
    if (stage > 3)
      piece(g, s * 0.94, 2.82, -0.38, 0.35, 0.98, 0.46, trim).rotation.z =
        -s * 0.32;
  }
  for (const side of [-1, 1]) {
    piece(g, side * 0.57, 1.97, 0.49, 0.18, 0.52, 0.11, dark).rotation.z =
      side * 0.19;
    piece(g, side * 0.94, 2.25, 0.36, 0.48, 0.12, 0.08, 0xf8cf73);
    const joint = piece(
      g,
      side * 0.77,
      1.83,
      0.08,
      0.42,
      0.34,
      0.42,
      0x536874,
      cylinder,
    );
    joint.rotation.z = Math.PI / 2;
    piece(g, side * 0.98, 1.65, 0.99, 0.36, 0.34, 0.13, 0x657481);
    piece(g, side * 0.98, 1.66, 1.065, 0.19, 0.16, 0.03, 0x111f2a);
    piece(g, side * 0.37, 2.47, -0.39, 0.31, 0.51, 0.28, 0x344452, cylinder);
  }
  for (let i = 0; i < 4; i++)
    piece(g, -0.27 + i * 0.18, 1.78, 0.5, 0.1, 0.15, 0.06, 0x21333c);
  piece(g, 0, 1.39, 0, 1.12, 0.51, 0.73, dark);
  piece(g, 0, 1.96, 0, 1.44, 0.88, 0.94, paint);
  piece(g, 0, 2.05, 0.51, 0.89, 0.28, 0.09, dark);
  piece(g, 0, 2.08, 0.57, 0.65, 0.09, 0.04, trim);
  piece(g, 0, 2.58, -0.06, 0.72, 0.44, 0.63, dark);
  piece(g, 0, 2.6, 0.27, 0.54, 0.11, 0.08, trim);
  piece(g, -0.24, 2.9, -0.15, 0.06, 0.47, 0.06, 0x85969a);
  g.scale.setScalar(1 + stage * 0.09);
  batchStatic(g);
  return g;
}
function clearWorld() {
  if (terrain) {
    terrain.traverse((o) => {
      if (o.isInstancedMesh) o.dispose?.();
    });
    scene.remove(terrain);
  }
  terrain = new THREE.Group();
  scene.add(terrain);
  units = [];
  drops = [];
  effects = [];
  covers = [];
  goal = null;
}
function arena(z) {
  clearWorld();
  scene.background = new THREE.Color(0x040914);
  scene.fog = new THREE.FogExp2(scene.background, 0.008);
  piece(terrain, 0, -0.35, 0, 63, 0.7, 63, colors[z]);
  for (let i = -30; i <= 30; i += 5) {
    piece(terrain, i, 0.012, 0, 0.045, 0.02, 62, 0x314453);
    piece(terrain, 0, 0.012, i, 62, 0.02, 0.045, 0x314453);
  }
  for (let i = 0; i < 24; i++) {
    let a = (i * Math.PI) / 12;
    let x = Math.sin(a) * 31,
      y = Math.cos(a) * 31;
    piece(terrain, x, 2, y, 3, 4 + (i % 4), 3, 0x40505a);
    piece(terrain, x, 4 + (i % 4) / 2, y, 3.2, 0.22, 3.2, 0xe5a951);
  }
  for (let i = 0; i < 7; i++) {
    const a = i * 0.898 + z * 0.13,
      x = 15 * Math.sin(a),
      y = 15 * Math.cos(a);
    covers.push({ x, y });
    piece(terrain, x, 1, y, 3.2, 2, 3.2, 0x455466);
    piece(terrain, x, 2.04, y, 3.3, 0.16, 3.3, colors[z]);
    for (const s of [-1, 1])
      piece(terrain, x + s, 1, y + 1.62, 0.22, 1.76, 0.08, 0xffad48);
  }
  tacticalDeck(z);
  decorate(z);
  batchStatic(terrain);
  hero = mech(0);
  flair(hero);
  groundSignal(hero, 0x21e6cd, 1.38);
  terrain.add(hero);
}
function resize() {
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(innerWidth, innerHeight, false);
}
addEventListener("resize", resize);
resize();
function hangar() {
  arena(Math.floor(selected / 6));
  hangarDeck();
  hero.scale.setScalar(1.7);
  hero.rotation.y = -0.45;
  screen = "home";
  home();
}
const btn = (label, action, disabled = false, cls = "") =>
  '<button class="' +
  cls +
  '" data-act="' +
  action +
  '" ' +
  (disabled ? "disabled" : "") +
  ">" +
  label +
  "</button>";
function page(title, body) {
  panel.hidden = false;
  hud.hidden = true;
  panel.innerHTML =
    "<article><small>MECH EVOLUTION / HANGAR</small><h2>" +
    title +
    "</h2>" +
    body +
    '<div class="row">' +
    btn("Zurück", "home") +
    "</div></article>";
  panel.scrollTop = 0;
}
const modeAt = (n) =>
  n === 36 ? 7 : n % 6 === 5 ? 6 : (Math.floor(n / 6) + (n % 6)) % 6;
const wallet = () =>
  save.scrap +
  " Schrott · " +
  save.cores +
  " Kerne · " +
  save.plans +
  " Baupläne";
function home() {
  screen = "home";
  hud.hidden = true;
  panel.hidden = false;
  panel.innerHTML =
    '<article class="home"><small>MECH-WERK / ' +
    String(Math.min(save.cleared + 1, 36)).padStart(2, "0") +
    '</small><h1>Mech<span>Evolution</span></h1><div class="box"><label>' +
    zones[Math.floor(selected / 6)] +
    "</label><p>Auftrag " +
    (selected + 1) +
    " · " +
    modes[modeAt(selected)] +
    "</p>" +
    btn("Einsatz starten", "start", false, "primary") +
    '<p class="hint">Ziehen zum Laufen · Doppeltippen zum Dash<br>PC: WASD · Leertaste · E für Impuls</p>' +
    '</div><div class="row">' +
    btn("Missionen", "map") +
    btn("Werkstatt", "shop") +
    btn("Inventar", "inventory") +
    btn("Forschung", "lab") +
    btn("Optionen", "options") +
    '</div><a href="../">← Spielwiese</a></article>';
}
function menu(which) {
  screen = which;
  let body = "<p>" + wallet() + "</p>";
  if (which === "map") {
    body = "";
    zones.forEach((v, z) => {
      body +=
        '<div class="box"><label>' +
        v +
        '</label><div class="list">' +
        Array.from({ length: 6 }, (_, i) => {
          const n = z * 6 + i;
          return btn(
            (n < save.cleared ? "✓ " : "") + (n + 1) + " · " + modes[modeAt(n)],
            "mission" + n,
            n > save.cleared,
          );
        }).join("") +
        "</div></div>";
    });
    body += btn("Endless · Rekord " + save.best, "endless", save.cleared < 1);
  }
  if (which === "shop")
    parts.forEach((p, i) => {
      const lv = save.levels[i],
        cost = (lv + 1) * 12;
      body +=
        '<div class="box"><label>' +
        p +
        " · Stufe " +
        lv +
        "</label><p>" +
        [
          "Mehr Strukturpunkte",
          "Höhere Laufgeschwindigkeit",
          "Höherer Trefferschaden",
          "Reduziert eingehenden Schaden",
          "Schnellere Energieladung",
          "Größere Zielreichweite",
          "Stärkerer Dash-Impuls",
        ][i] +
        "</p>" +
        btn(
          lv === 8 ? "Maximal" : cost + " Schrott · Aufwerten",
          "upgrade" + i,
          lv >= 8 || save.scrap < cost,
        ) +
        "</div>";
    });
  if (which === "inventory") {
    if (save.trophies)
      body +=
        '<div class="box"><label>Boss-Bauteile</label><p>' +
        bosses
          .filter((v, i) => save.trophies & (1 << i))
          .map((v) => v + " · Reaktorkern")
          .join("<br>") +
        "</p>+2 Struktur pro Kern</div>";
    guns.forEach((g, i) => {
      const ready = i < 2 ? save.owned[i] >= 3 : save.chips[i - 2] > 0;
      body +=
        '<div class="box"><label>' +
        (save.fusion[i] ? fused[i] : g) +
        "</label><p>Bestand " +
        save.owned[i] +
        " · Fusion mit " +
        needs[i] +
        '</p><div class="row">' +
        btn(
          save.gun === i ? "Ausgerüstet" : "Ausrüsten",
          "equip" + i,
          !save.owned[i] || save.gun === i,
        ) +
        btn(
          save.fusion[i] ? "Fusion aktiv" : "Fusionieren",
          "fuse" + i,
          !ready || !save.owned[i] || save.fusion[i],
        ) +
        btn("Fertigen · 1 Plan", "craft" + i, save.plans < 1) +
        "</div></div>";
    });
    body +=
      "<p>" +
      chips.map((c, i) => c + " ×" + save.chips[i]).join(" · ") +
      "</p>";
  }
  if (which === "lab")
    body +=
      '<div class="box"><label>Feldtechnik · Stufe ' +
      save.science +
      "</label><p>Jede Stufe erhöht die Selbstreparatur und den Schaden aller Waffen.</p>" +
      btn(
        save.science === 10
          ? "Maximal"
          : "Erforschen · " + (save.science + 1) + " Kerne",
        "research",
        save.science >= 10 || save.cores <= save.science,
      ) +
      "</div>";
  page(
    {
      map: "Missionen",
      shop: "Werkstatt",
      inventory: "Inventar",
      lab: "Forschung",
    }[which],
    body,
  );
}
const clamp = (v, l, h) => Math.max(l, Math.min(h, v)),
  dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const timeText = (s) =>
  Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0");
function start(n) {
  audioReady();
  const z = n === 36 ? 5 : Math.floor(n / 6),
    mode = modeAt(n),
    limit = 300 + z * 48;
  arena(z);
  const max =
    100 +
    save.levels[0] * 15 +
    2 * bosses.filter((v, i) => save.trophies & (1 << i)).length;
  r = {
    n,
    z,
    mode,
    limit,
    turrets: 0,
    t: 0,
    hp: max,
    max,
    energy: 100,
    heat: 0,
    hot: false,
    stage: 0,
    special: 0,
    xp: 0,
    cell: null,
    cellIndex: 0,
    nextCell: 10,
    overdrive: 0,
    kills: 0,
    chain: 0,
    lastKill: -10,
    notice: 0,
    scrap: 0,
    parts: [],
    spawn: 0,
    fire: 0,
    dash: 0,
    inv: 0,
    rep: 0,
    arm: 100,
    legs: 100,
    obj: 0,
    asset: 100,
    boss: false,
    bossDead: false,
    dirX: 0,
    dirZ: 1,
  };
  goal = new THREE.Group();
  terrain.add(goal);
  if ([2, 3, 4, 5].includes(mode)) {
    piece(goal, 0, 0.25, 0, 2.4, 0.48, 2.4, 0x293d49);
    piece(
      goal,
      0,
      1.05,
      0,
      1.3,
      1.6,
      1.3,
      mode === 4 ? 0xb94f49 : 0x50cbbb,
      cylinder,
    );
    piece(goal, 0, 2, 0, 1.68, 0.22, 1.68, 0xffd996);
    goal.position.set(mode === 3 ? -21 : 6, 0, mode === 3 ? -20 : 6);
  } else goal.visible = false;
  screen = "play";
  panel.hidden = true;
  hud.hidden = false;
  keys.clear();
  release();
  $("hud").style.setProperty("--hit", "0");
  $("view").setAttribute("aria-pressed", String(!!options.wide));
  followMech(0, false, true);
  spawn(false, 8, Math.PI);
  spawn(false, 10, Math.PI + 0.48);
  $("event").textContent = "";
  updateHud();
}
function spawn(
  boss = false,
  distance = 20,
  angle = Math.random() * Math.PI * 2,
) {
  const kind = boss ? 4 : Math.floor(Math.random() * (r.t > 45 ? 4 : 3)),
    g = enemyBody(kind),
    a = angle;
  const size = boss ? 2.1 : kind === 2 ? 0.66 : kind === 1 ? 1.12 : 0.84;
  g.scale.setScalar(size);
  g.position.set(
    clamp(hero.position.x + Math.sin(a) * distance, -29, 29),
    0,
    clamp(hero.position.z + Math.cos(a) * distance, -29, 29),
  );
  terrain.add(g);
  groundSignal(g, 0xe43a59, 1.25);
  if (boss) {
    g.userData.weak = piece(g, 0, 1.85, -0.54, 0.8, 0.55, 0.15, 0x65ffe3);
    piece(g, 0, 3.2, 0, 1.4, 0.22, 0.7, 0xc59b53);
  }
  let hp = (boss ? 235 : kind === 1 ? 26 : 14) * (1 + r.z * 0.26 + r.t / 1500);
  units.push({
    g,
    kind,
    hp,
    max: hp,
    cd: 1,
    slow: 0,
    phase: 0,
    warning: 0,
    aim: null,
  });
}
function beam(a, b, color, width = 0.09) {
  const v = b.clone().sub(a);
  const m = piece(terrain, 0, 0, 0, width, width, v.length(), color);
  if (!signalMaterials.has(color))
    signalMaterials.set(
      color,
      new THREE.MeshBasicMaterial({ color, toneMapped: false }),
    );
  m.material = signalMaterials.get(color);
  m.position.copy(a).addScaledVector(v, 0.5);
  m.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), v.normalize());
  effects.push({ m, t: 0.13 });
}
function hit(amount) {
  if (r.inv > 0) return;
  tone(220, 0.055, "square", 0.02);
  if (options.vibrate) navigator.vibrate?.(16);
  amount *= 1 / (1 + save.levels[3] * 0.1);
  r.hp -= amount;
  $("hud").style.setProperty("--hit", ".4");
  r.hitFlash = 0.28;
  r.rep = 4;
  if (Math.random() < 0.5) r.arm = Math.max(0, r.arm - amount * 0.6);
  else r.legs = Math.max(0, r.legs - amount * 0.6);
}
function blocked(a, b) {
  const dx = b.x - a.x,
    dz = b.z - a.z,
    len = dx * dx + dz * dz;
  return covers.some((c) => {
    const t = clamp(((c.x - a.x) * dx + (c.y - a.z) * dz) / (len || 1), 0, 1);
    return Math.hypot(a.x + t * dx - c.x, a.z + t * dz - c.y) < 1.65;
  });
}
function move(p, dx, dz) {
  for (const [axis, val] of [
    ["x", dx],
    ["z", dz],
  ]) {
    const old = p[axis];
    p[axis] = clamp(old + val, -29, 29);
    if (
      covers.some(
        (c) => Math.abs(p.x - c.x) < 2.05 && Math.abs(p.z - c.y) < 2.05,
      )
    )
      p[axis] = old;
  }
}
function dash() {
  if (screen !== "play" || r.dash > 0 || r.energy < 24) return;
  r.energy -= 24;
  r.inv = 0.65;
  r.dash = 3;
  let old = hero.position.clone();
  for (let i = 0; i < 10; i++)
    move(hero.position, r.dirX * 0.45, r.dirZ * 0.45);
  beam(old, hero.position, 0x8ffbd9, 0.4);
  units.forEach((u) => {
    const dx = hero.position.x - old.x,
      dz = hero.position.z - old.z;
    const pos = u.g.position;
    const along = clamp(
      ((pos.x - old.x) * dx + (pos.z - old.z) * dz) / (dx * dx + dz * dz || 1),
      0,
      1,
    );
    if (
      Math.hypot(pos.x - old.x - dx * along, pos.z - old.z - dz * along) < 2.8
    ) {
      u.hp -= 18 + save.levels[6] * 4;
      u.slow = 1.5;
      burst(pos, 0xff7842, 4);
    }
  });
}
function kill(u) {
  terrain.remove(u.g);
  r.chain = r.t - r.lastKill < 4 ? r.chain + 1 : 1;
  r.lastKill = r.t;
  if (r.chain === 3) {
    r.energy = Math.min(100, r.energy + 25);
    r.heat = Math.max(0, r.heat - 35);
    combatFeedback("Dreifachabschuss · Reaktor gekühlt");
  }
  r.kills++;
  burst(u.g.position, 0xffac53, 5);
  if (u.kind === 4) {
    r.bossDead = true;
    r.parts.push(6 + (r.z % 4));
    save.trophies = (save.trophies || 0) | (1 << r.z);
  }
  const m = piece(
    terrain,
    u.g.position.x,
    0.5,
    u.g.position.z,
    0.48,
    0.48,
    0.48,
    u.kind === 4 ? 0xffba54 : 0x70e2d0,
  );
  drops.push({ m, value: u.kind === 4 ? 12 : 1 });
  if (drops.length > 100) {
    terrain.remove(drops.shift().m);
  }
}
function evolve() {
  const s = [0, 5, 14, 30, 55].filter((v) => r.xp >= v).length - 1;
  if (s <= r.stage) return;
  const old = hero;
  hero = mech(s);
  flair(hero);
  groundSignal(hero, 0x21e6cd, 1.38);
  hero.position.copy(old.position);
  hero.rotation.copy(old.rotation);
  terrain.remove(old);
  terrain.add(hero);
  r.stage = s;
  combatFeedback("Evolution · " + forms[s]);
  burst(hero.position, 0x39f6d4, 12);
  r.hp = Math.min(r.max, r.hp + 18);
  r.arm = Math.min(100, r.arm + 15);
  r.legs = Math.min(100, r.legs + 15);
}
function finish(win) {
  screen = "result";
  release();
  let cores = win ? 1 + r.z : 0,
    plans = win ? 1 : 0;
  save.scrap += r.scrap;
  save.cores += cores;
  save.plans += plans;
  if (r.n === 36) save.best = Math.max(save.best, r.kills);
  else if (win && save.cleared === r.n) save.cleared++;
  r.parts.forEach((v) => {
    if (v < 6) save.owned[v]++;
    else save.chips[v - 6]++;
  });
  persist();
  page(
    win ? (r.n === 35 ? "Omega besiegt" : "Auftrag erfüllt") : "Mech geborgen",
    '<div class="box"><label>' +
      forms[r.stage] +
      " · " +
      timeText(r.t) +
      "</label><p>" +
      r.kills +
      " Abschüsse · " +
      r.scrap +
      " Schrott · " +
      cores +
      " Kerne · " +
      plans +
      " Baupläne</p><p>" +
      r.parts.map((v) => (v < 6 ? guns[v] : chips[v - 6])).join(" · ") +
      "</p>" +
      btn("Zum Hangar", "home", false, "primary") +
      "</div>",
  );
}
function updateHud() {
  radar();
  const m = r.mode;
  $("special").textContent =
    r.special > 0 ? Math.ceil(r.special) + " s" : "Impuls";
  const progress = [
    "Überlebe " + timeText(r.limit),
    "Abschüsse " + r.kills + "/" + (94 + r.z * 13),
    "Bergung " + Math.floor(r.obj) + "/100 · am Sender bleiben",
    "Konvoi " + Math.floor(r.obj) + "% · Eskorte " + Math.ceil(r.asset) + "%",
    "Turm " +
      (r.turrets + 1) +
      "/3 · " +
      Math.max(0, 100 - Math.floor(r.obj)) +
      "%",
    "Relais schützen · " + Math.ceil(r.asset) + "%",
    "Jagd · " + (r.boss ? bosses[r.z] : "Boss bei " + timeText(r.limit)),
    "Endlos · " + r.kills + " Abschüsse",
  ];
  $("loot").textContent = "⬡ " + r.scrap;
  $("clock").textContent = timeText(r.t);
  const travel = goal.visible ? dist(hero.position, goal.position) : 0;
  const angle = Math.atan2(
    goal.position.x - hero.position.x,
    hero.position.z - goal.position.z,
  );
  const marker = ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"][
    (Math.round(angle / (Math.PI / 4)) + 8) % 8
  ];
  $("objective").textContent =
    progress[m] +
    (r.overdrive > 0
      ? " · Overdrive " + Math.ceil(r.overdrive) + " s"
      : r.cell
        ? " · ◆ Zelle " +
          Math.ceil(dist(hero.position, r.cell.g.position)) +
          " m"
        : "") +
    (travel > 5 ? " · " + marker + " " + Math.round(travel) + " m" : "");
  $("xp").max = [5, 14, 30, 55, 100][r.stage];
  $("xp").value = r.xp;
  $("structure").innerHTML =
    forms[r.stage] +
    " · Hülle " +
    Math.max(0, Math.ceil((r.hp / r.max) * 100)) +
    "%<br>Hitze " +
    Math.ceil(r.heat) +
    "% · Energie " +
    Math.floor(r.energy) +
    "%";
  $("dash").textContent = r.dash > 0 ? r.dash.toFixed(1) + " s" : "Dash";
  const p = hero.position.clone();
  p.y += 3.8;
  p.project(camera);
  $("health").style.cssText =
    "left:calc(" +
    (p.x + 1) * 50 +
    "% - 20px);top:" +
    (1 - p.y) * 50 +
    "%;background:linear-gradient(to right,#71e6a9 " +
    (r.hp / r.max) * 100 +
    "%,#382d30 0)";
}
function step(dt) {
  if (r.hitFlash > 0) {
    r.hitFlash -= dt;
    if (r.hitFlash <= 0) $("hud").style.setProperty("--hit", "0");
  }
  if (r.notice > 0) {
    r.notice -= dt;
    if (r.notice <= 0) $("event").textContent = "";
  }
  const p = hero.position,
    m = r.mode;
  r.special = Math.max(0, r.special - dt);
  hero.rotation.x *= Math.exp(-dt * 12);
  hero.userData.legs[0].visible = r.legs > 0;
  r.t += dt;
  r.spawn -= dt;
  r.fire -= dt;
  r.dash = Math.max(0, r.dash - dt);
  r.inv -= dt;
  r.rep -= dt;
  r.energy = Math.min(100, r.energy + dt * (6 + save.levels[4]));
  r.heat = Math.max(0, r.heat - dt * 14);
  if (r.heat < 32) r.hot = false;
  if (r.rep < 0) {
    r.hp = Math.min(r.max, r.hp + dt * (0.45 + save.science * 0.14));
    r.arm = Math.min(100, r.arm + dt);
    r.legs = Math.min(100, r.legs + dt);
  }
  let dx =
      (stick?.dx || 0) +
      Number(keys.has("d") || keys.has("arrowright")) -
      Number(keys.has("a") || keys.has("arrowleft")),
    dz =
      (stick?.dz || 0) +
      Number(keys.has("s") || keys.has("arrowdown")) -
      Number(keys.has("w") || keys.has("arrowup"));
  let len = Math.hypot(dx, dz);
  if (len > 0.05) {
    dx /= Math.max(1, len);
    dz /= Math.max(1, len);
    r.dirX = dx / Math.hypot(dx, dz);
    r.dirZ = dz / Math.hypot(dx, dz);
    const speed =
      (5.4 + save.levels[1] * 0.32) * (0.64 + (0.36 * r.legs) / 100);
    move(p, dx * dt * speed, dz * dt * speed);
    hero.userData.legs.forEach(
      (v, i) => (v.rotation.x = Math.sin(r.t * 11 + i * Math.PI) * 0.38),
    );
  }
  fieldReactor(dt);
  if (r.spawn <= 0 && units.length < 24) {
    spawn();
    r.spawn = Math.max(0.85, 3.8 - r.z * 0.19 - r.t * 0.004);
  }
  if (
    (m === 6 && r.t >= r.limit && !r.boss) ||
    (m === 7 && r.t >= 180 * (1 + (r.bossCount || 0)))
  ) {
    spawn(true);
    r.boss = true;
    r.bossCount = (r.bossCount || 0) + 1;
  }
  if (m === 3 && dist(p, goal.position) < 7 && r.obj < 100) {
    r.obj = Math.min(100, r.obj + dt / 3);
    goal.position.set(-21 + r.obj * 0.42, 0, -20 + r.obj * 0.4);
  }
  if (m === 2 && dist(p, goal.position) < 4) r.obj += dt / 3;
  const gun = save.gun,
    enhanced = save.fusion[gun],
    range = [12, 15, 17, 13, 7, 21][gun] + save.levels[5] * 0.8;
  let target = null,
    nearest = range;
  for (const u of units) {
    const pos = u.g.position;
    if (u.burn > 0) {
      u.hp -= dt * (enhanced ? 10 : 4);
      u.burn -= dt;
    }
    u.slow -= dt;
    u.cd -= dt;
    const defend =
        [3, 5].includes(m) && dist(pos, goal.position) < dist(pos, p),
      dest = defend ? goal.position : p;
    const d = dist(pos, dest);
    let x = (dest.x - pos.x) / (d || 1),
      z = (dest.z - pos.z) / (d || 1);
    pos.y = u.kind === 2 ? 0.55 + Math.sin(r.t * 3) * 0.18 : 0;
    u.g.rotation.y = Math.atan2(x, z);
    const ranged = u.kind === 3 || u.kind === 4;
    const phase = u.hp < u.max * 0.5 ? 1 : 0;
    if (u.kind === 4 && phase > u.phase) {
      u.phase = phase;
      burst(pos, 0xffae45, 12);
      for (let i = 0; i < 2 + (r.z % 3); i++) spawn();
      u.g.userData.weak.scale.x = 1.5;
    }
    if (u.kind === 4) {
      u.g.userData.weak.material =
        materials.get(u.warning > 0 ? 0xff7357 : 0x65ffe3) ||
        u.g.userData.weak.material;
      if (r.z === 2) pos.y = 1.8 + Math.sin(r.t * 2) * 0.7;
      if (r.z === 3 && d < 5) r.energy = Math.max(0, r.energy - dt * 3);
      if (r.z === 4 && d < 4) hit(dt * 3);
      if (r.z === 5 && phase && u.cd > 1.8) move(pos, -z * dt * 2, x * dt * 2);
    }
    if (d > (ranged ? 7 : 1.55) || blocked(pos, dest)) {
      const speed =
        dt *
        [2.1, 1.3, 3.1, 1.7, 1.8 + phase][u.kind] *
        (u.slow > 0 ? 0.48 : 1);
      const before = pos.clone();
      move(pos, x * speed, z * speed);
      if (dist(before, pos) < speed * 0.4) move(pos, -z * speed, x * speed);
    }
    if (u.warning > 0) {
      u.warning -= dt;
      if (u.warning <= 0) {
        beam(pos.clone().setY(1.7), u.aim, 0xff7965, 0.25);
        if (dist(dest, u.aim) < 2.1 && !blocked(pos, dest)) {
          if (defend) r.asset -= 2.2;
          else hit(6 + r.z);
        }
      }
    } else if (u.cd <= 0 && d < (ranged ? 13 : 2.1) && !blocked(pos, dest)) {
      if (ranged) {
        u.aim = dest.clone().setY(1);
        u.warning = 0.85;
        beam(pos.clone().setY(1.7), u.aim, 0xff3654, 0.07);
        effects[effects.length - 1].t = u.warning;
      } else if (defend) r.asset -= 1.4;
      else hit(u.kind === 1 ? 5 : 2.8);
      u.cd = ranged ? 2.9 - phase : 1.5;
    }
    const away = dist(pos, p);
    if (
      u.hp > 0 &&
      away < nearest &&
      ((enhanced && gun === 2) || !blocked(pos, p))
    ) {
      target = u;
      nearest = away;
    }
  }
  const siege =
    m === 4 &&
    nearest > 8 &&
    dist(p, goal.position) < range &&
    !blocked(p, goal.position);
  if ((target || siege) && r.fire <= 0 && !r.hot && r.arm > 0) {
    const dest = siege ? goal.position : target.g.position;
    hero.rotation.y = Math.atan2(dest.x - p.x, dest.z - p.z);
    const dmg =
      [6, 11, 21, 12, 4, 33][gun] *
      (1 + r.stage * 0.2 + save.levels[2] * 0.12 + save.science * 0.08) *
      (enhanced ? 1.65 : 1) *
      (0.68 + (0.32 * r.arm) / 100);
    beam(
      p.clone().setY(1.9),
      dest.clone().setY(1.3),
      gunColor[gun],
      gun === 5 ? 0.27 : 0.12,
    );
    if (siege) r.obj += Math.min(0.2, dmg * 0.017);
    else {
      const rear =
        target.kind === 4 &&
        Math.cos(target.g.rotation.y) * (p.z - dest.z) +
          Math.sin(target.g.rotation.y) * (p.x - dest.x) <
          0;
      const actual =
        dmg *
        (rear || (target.warning > 0 && target.kind === 4) ? 1.8 : 1) *
        (gun === 1 && target.kind === 1 ? 1.25 : 1);
      target.hp -= actual;
      damageLabel(dest, actual);
      if (gun === 4) target.burn = 2;
      if (gun === 3) {
        target.slow = 1.6;
        if (enhanced)
          for (const other of units) {
            if (other !== target && dist(other.g.position, dest) < 4) {
              beam(
                dest.clone().setY(1.4),
                other.g.position.clone().setY(1.4),
                0x8cddff,
              );
              other.hp -= dmg * 0.65;
              other.slow = 1;
            }
          }
      }
      if (enhanced && gun === 5)
        for (const other of units) {
          if (
            other !== target &&
            dist(other.g.position, p) < range &&
            Math.abs(
              (other.g.position.x - p.x) * (dest.z - p.z) -
                (other.g.position.z - p.z) * (dest.x - p.x),
            ) /
              (nearest || 1) <
              1.4
          )
            other.hp -= dmg;
        }
      if (gun === 2 || gun === 4)
        units.forEach((u) => {
          if (u !== target && dist(u.g.position, dest) < 3.5)
            u.hp -= dmg * 0.55;
        });
    }
    hero.rotation.x = -0.07;
    tone(
      [150, 820, 85, 420, 112, 65][gun],
      0.09,
      gun === 1 ? "sine" : "sawtooth",
      0.025,
    );
    r.fire =
      [0.25, 0.48, 0.94, 0.52, 0.15, 1.3][gun] *
      (enhanced && gun === 0 ? 0.63 : 1) *
      (r.overdrive > 0 ? 0.55 : 1);
    r.heat = Math.min(100, r.heat + (r.overdrive > 0 ? 0 : r.fire * 17));
    if (r.heat >= 99) r.hot = true;
  }
  for (let i = units.length - 1; i >= 0; i--)
    if (units[i].hp <= 0) {
      kill(units[i]);
      units.splice(i, 1);
    }
  for (let i = drops.length - 1; i >= 0; i--) {
    const drop = drops[i],
      pos = drop.m.position;
    pos.y = 0.65 + Math.sin(r.t * 4) * 0.16;
    drop.m.rotation.y += dt * 2;
    const d = dist(pos, p);
    if (d < 5) {
      pos.x += (p.x - pos.x) * Math.min(1, dt * 4);
      pos.z += (p.z - pos.z) * Math.min(1, dt * 4);
    }
    if (d < 0.95) {
      r.scrap += drop.value;
      r.xp += drop.value;
      if (Math.floor(r.xp / 8) > Math.floor((r.xp - drop.value) / 8))
        r.parts.push(Math.floor(Math.random() * 10));
      terrain.remove(drop.m);
      drops.splice(i, 1);
      evolve();
    }
  }
  for (let i = effects.length - 1; i >= 0; i--) {
    if (effects[i].v) effects[i].m.position.addScaledVector(effects[i].v, dt);
    effects[i].t -= dt;
    if (effects[i].t <= 0) {
      terrain.remove(effects[i].m);
      effects.splice(i, 1);
    }
  }
  if (m === 4 && r.obj >= 100 && r.turrets < 2) {
    r.turrets++;
    r.obj = 0;
    burst(goal.position, 0xff784d, 10);
    goal.position.set(r.turrets === 1 ? -9 : 9, 0, r.turrets === 1 ? 8 : -10);
  }
  if (r.hp <= 0 || r.asset <= 0) return finish(false);
  if (
    [
      r.t >= r.limit,
      r.kills >= 94 + r.z * 13,
      r.obj >= 100,
      r.obj >= 100,
      r.obj >= 100,
      r.t >= r.limit,
      r.bossDead,
      false,
    ][m]
  )
    return finish(true);
  followMech(dt, len > 0.05);
  updateHud();
}
function pause() {
  if (screen !== "play") return;
  screen = "pause";
  release();
  keys.clear();
  page(
    "Einsatz pausiert",
    '<div class="box"><p>Ziehen zum Laufen. Doppeltippen oder Dash zum Ausweichen. Am PC mit WASD und Leertaste spielen.</p>' +
      btn("Weiterspielen", "resume", false, "primary") +
      "</div>",
  );
  panel.querySelector("[data-act=home]").textContent = "Einsatz abbrechen";
}
function release() {
  stick = null;
  $("stick").style.display = "none";
}
panel.onclick = (e) => {
  const b = e.target.closest("button");
  if (!b || b.disabled) return;
  const a = b.dataset.act;
  if (a === "options") return settings();
  if (a.startsWith("opt-")) return changeOption(a.slice(4));
  const i = Number(a.match(/\d+$/)?.[0]);
  if (a === "home") {
    if (screen === "pause") return finish(false);
    if (screen === "result") selected = Math.min(save.cleared, 35);
    return hangar();
  }
  if (a === "resume") {
    panel.hidden = true;
    hud.hidden = false;
    screen = "play";
    return;
  }
  if (a === "start" || a === "endless")
    return start(a === "start" ? selected : 36);
  if (a.startsWith("mission")) {
    selected = i;
    return hangar();
  }
  if (["shop", "map", "inventory", "lab"].includes(a)) return menu(a);
  if (a.startsWith("upgrade")) {
    save.scrap -= (save.levels[i] + 1) * 12;
    save.levels[i]++;
  }
  if (a.startsWith("equip")) save.gun = i;
  if (a.startsWith("craft")) {
    save.plans--;
    save.owned[i]++;
  }
  if (a.startsWith("fuse")) {
    if (i < 2) save.owned[i] -= 2;
    else save.chips[i - 2]--;
    save.fusion[i] = true;
  }
  if (a === "research") {
    save.cores -= save.science + 1;
    save.science++;
  }
  tone(620, 0.16);
  persist();
  menu(screen);
};
$("special").onclick = pulse;
$("pause").onclick = pause;
$("dash").onclick = dash;
hud.onpointerdown = (e) => {
  if (
    e.target.closest("button") ||
    stick ||
    (options.two && e.clientX > innerWidth * 0.58)
  )
    return;
  hud.setPointerCapture(e.pointerId);
  stick = { id: e.pointerId, x: e.clientX, y: e.clientY, dx: 0, dz: 0 };
  Object.assign($("stick").style, {
    display: "block",
    left: e.clientX + "px",
    top: e.clientY + "px",
  });
};
hud.onpointermove = (e) => {
  if (stick?.id !== e.pointerId) return;
  stick.dx = clamp((e.clientX - stick.x) / 35, -1, 1);
  stick.dz = clamp((e.clientY - stick.y) / 35, -1, 1);
};
hud.onpointerup = (e) => {
  if (stick?.id !== e.pointerId) return;
  if (Math.hypot(e.clientX - stick.x, e.clientY - stick.y) < 9) {
    if (performance.now() - tap < 300) dash();
    tap = performance.now();
  }
  release();
};
hud.onpointercancel = release;
addEventListener("keydown", (e) => {
  if (screen !== "play") return;
  keys.add(e.key.toLowerCase());
  if (e.code === "Space") {
    e.preventDefault();
    dash();
  }
  if (e.key.toLowerCase() === "e") pulse();
  if (e.key === "Escape") pause();
});
addEventListener("keyup", (e) => keys.delete(e.key.toLowerCase()));
addEventListener("blur", pause);
document.addEventListener("visibilitychange", () => {
  if (document.hidden) pause();
});
function frame(now) {
  requestAnimationFrame(frame);
  if (now - last < 1000 / options.fps - 0.7) return;
  if (engineGain)
    engineGain.gain.value = options.sound && screen === "play" ? 0.012 : 0;
  const dt = Math.min(0.05, (now - last) / 1000);
  last = now;
  if (screen === "play") step(dt);
  else if (
    ["home", "map", "inventory", "shop", "lab", "options"].includes(screen)
  ) {
    previewTime += dt;
    hero.rotation.y = -0.5 + Math.sin(previewTime * 0.5) * 0.24;
    const mobile = innerWidth < 600;
    camera.position.set(6, mobile ? 6 : 5, 10);
    camera.lookAt(mobile ? 0 : -3, mobile ? 0.4 : 2, 0);
  }
  renderer.render(scene, camera);
}
hangar();
requestAnimationFrame(frame);
if ("serviceWorker" in navigator)
  navigator.serviceWorker.register("./sw.js").catch(() => {});

$("view").onclick = () => {
  options.wide = !options.wide;
  localStorage.setItem("mech-evolution-options", JSON.stringify(options));
  $("view").setAttribute("aria-pressed", String(options.wide));
  combatFeedback(options.wide ? "Kamera · Übersicht" : "Kamera · Nahansicht");
};
