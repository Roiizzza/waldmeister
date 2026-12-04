// Fixed north keeps thumb movement aligned with the battlefield.
const focus = new THREE.Vector3();
const lookPoint = new THREE.Vector3();
function followMech(dt, moving, snap = false) {
  const pos = hero.position,
    lead = moving ? 2.3 : 0;
  lookPoint.set(pos.x + r.dirX * lead, 0.65, pos.z + r.dirZ * lead - 1.6);
  if (snap) focus.copy(lookPoint);
  else focus.lerp(lookPoint, 1 - Math.exp(-dt * 5.5));
  // Cap the portrait distance so the mech stays readable on narrow displays.
  const base = Math.max(16, 11.6 / camera.aspect);
  const desired = base * (options.wide ? 1.32 : 1);
  r.viewHeight = snap
    ? desired
    : (r.viewHeight || desired) +
      (desired - (r.viewHeight || desired)) * (1 - Math.exp(-dt * 5));
  const height = r.viewHeight;
  camera.position.set(focus.x, height, focus.z + height * 0.78);
  camera.lookAt(focus);
  camera.updateMatrixWorld();
}
const ringShape = new THREE.RingGeometry(0.87, 1, 32);
const signalMaterials = new Map();
function groundSignal(parent, color, radius) {
  if (!signalMaterials.has(color))
    signalMaterials.set(
      color,
      new THREE.MeshBasicMaterial({
        color,
        toneMapped: false,
        depthWrite: false,
      }),
    );
  const signal = new THREE.Mesh(ringShape, signalMaterials.get(color));
  signal.rotation.x = -Math.PI / 2;
  signal.position.y = 0.065;
  signal.scale.setScalar(radius);
  parent.add(signal);
  return signal;
}
function tacticalDeck(z) {
  const accents = [0xff922c, 0x10baa9, 0xc17bfd, 0x47c8ff, 0xff5436, 0x8284ff];
  for (let i = -26; i <= 26; i += 4) {
    for (const lane of [-7, 7]) {
      piece(terrain, lane, 0.032, i, 0.11, 0.025, 1.35, 0x45596b);
      piece(terrain, i, 0.032, lane, 1.35, 0.025, 0.11, 0x45596b);
    }
    for (const side of [-1, 1])
      piece(terrain, i, 0.04, side * 28, 1.4, 0.03, 0.19, accents[z]);
  }
  for (let ix = -2; ix <= 2; ix++)
    for (let iz = -2; iz <= 2; iz++) {
      const x = ix * 11 + 3,
        zp = iz * 11 - 3;
      piece(terrain, x, 0.025, zp, 2.1, 0.035, 1.4, 0x101a27);
      for (let i = 0; i < 6; i++)
        piece(
          terrain,
          x - 0.8 + i * 0.32,
          0.055,
          zp,
          0.12,
          0.02,
          1.12,
          0x435063,
        );
      for (const side of [-1, 1])
        piece(terrain, x + side * 1.12, 0.06, zp, 0.07, 0.02, 0.72, accents[z]);
    }
  for (const c of covers) {
    for (const side of [-1, 1]) {
      piece(terrain, c.x + side * 1.26, 2.2, c.y, 0.19, 0.09, 2.4, accents[z]);
      piece(terrain, c.x + side * 1.55, 0.18, c.y, 0.39, 0.35, 3.8, 0x111f31);
    }
  }
}
function enemyBody(kind) {
  if (kind === 1 || kind === 4) {
    const g = mech(kind === 4 ? 3 : 1, true);
    for (const s of [-1, 1])
      piece(g, s * 0.85, 2.45, 0.05, 0.95, 0.4, 1.05, 0xca254e).rotation.z =
        s * 0.2;
    return g;
  }
  const g = new THREE.Group(),
    paint = kind === 2 ? 0xdf2162 : 0xb42e47;
  piece(g, 0, 1.13, 0, 1.38, 0.68, 1.3, paint);
  piece(g, 0, 1.31, 0.68, 0.82, 0.16, 0.12, 0xffbd3d);
  if (kind === 2) {
    for (const s of [-1, 1]) {
      piece(g, s * 0.94, 1.3, -0.08, 0.82, 0.16, 1.4, 0x98304b).rotation.z =
        s * 0.24;
      piece(g, s * 1.1, 1.1, 0, 0.49, 0.5, 0.49, 0x332333, cylinder);
    }
  } else {
    for (const s of [-1, 1]) {
      piece(g, s * 0.68, 0.48, 0, 0.54, 0.56, 1.75, 0x292d42);
      piece(g, s * 0.68, 0.78, 0, 0.56, 0.14, 1.55, paint);
    }
    piece(g, 0, 1.68, 0.22, 0.52, 0.45, kind === 3 ? 2.2 : 1, 0xe94058);
  }
  batchStatic(g);
  return g;
}
function radar() {
  const cv = $("radar"),
    c = cv.getContext("2d");
  c.clearRect(0, 0, 120, 120);
  c.fillStyle = "#091020";
  c.beginPath();
  c.arc(60, 60, 58, 0, Math.PI * 2);
  c.fill();
  c.strokeStyle = "#345062";
  for (const radius of [28, 56]) {
    c.beginPath();
    c.arc(60, 60, radius, 0, Math.PI * 2);
    c.stroke();
  }
  const mark = (pos, color, size) => {
    const dx = pos.x - hero.position.x,
      dz = pos.z - hero.position.z,
      k = Math.min(2.2, 54 / (Math.hypot(dx, dz) || 1));
    c.fillStyle = color;
    c.fillRect(60 + dx * k - size / 2, 60 + dz * k - size / 2, size, size);
  };
  units.forEach((u) =>
    mark(
      u.g.position,
      u.kind === 4 ? "#ffbd3d" : "#ff456d",
      u.kind === 4 ? 9 : 5,
    ),
  );
  if (goal.visible) mark(goal.position, "#ffc465", 7);
  if (r.cell) mark(r.cell.g.position, "#ffbd23", 8);
  mark(hero.position, "#59ffec", 7);
}
function combatFeedback(msg) {
  $("event").textContent = msg;
  r.notice = 1.6;
}
function fieldReactor(dt) {
  r.overdrive = Math.max(0, r.overdrive - dt);
  if (!r.cell && r.t >= r.nextCell) {
    const choices = [
      [-8, -5],
      [8, 5],
      [-5, 8],
      [5, -8],
    ];
    const [dx, dz] = choices[r.cellIndex++ % choices.length];
    const g = new THREE.Group();
    g.position.set(
      clamp(hero.position.x + dx, -26, 26),
      0,
      clamp(hero.position.z + dz, -26, 26),
    );
    if (
      covers.some((c) => Math.hypot(g.position.x - c.x, g.position.z - c.y) < 3)
    )
      g.position.set(0, 0, 0);
    groundSignal(g, 0xffbf29, 1.3);
    const core = piece(g, 0, 1.1, 0, 0.82, 0.82, 0.82, 0xfa9b00);
    core.rotation.z = Math.PI / 4;
    terrain.add(g);
    r.cell = { g, core, until: r.t + 16 };
    combatFeedback("Reaktorzelle im Feld");
  }
  if (!r.cell) return;
  const { g, core, until } = r.cell;
  core.rotation.y += dt * 2;
  core.position.y = 1.1 + Math.sin(r.t * 4) * 0.17;
  const collected = dist(hero.position, g.position) < 1.9;
  if (collected || r.t >= until) {
    if (collected) {
      r.overdrive = 8;
      r.hot = false;
      r.heat = 0;
      r.energy = 100;
      burst(g.position, 0xffb025, 10);
      combatFeedback("Overdrive · Schnellfeuer");
      tone(660, 0.25);
    }
    terrain.remove(g);
    r.cell = null;
    r.nextCell = r.t + 28;
  }
}
