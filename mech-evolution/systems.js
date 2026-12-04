const options = Object.assign(
  {
    sound: true,
    vibrate: false,
    two: false,
    numbers: false,
    quality: true,
    fps: 60,
  },
  JSON.parse(localStorage.getItem("mech-evolution-options") || "{}"),
);
let audioCtx, engine, engineGain;
function audioReady() {
  if (!options.sound) return;
  try {
    audioCtx ||= new AudioContext();
    audioCtx.resume().catch(() => {});
    if (!engine) {
      engine = audioCtx.createOscillator();
      engineGain = audioCtx.createGain();
      engine.type = "triangle";
      engine.frequency.value = 44;
      engineGain.gain.value = 0;
      engine.connect(engineGain).connect(audioCtx.destination);
      engine.start();
    }
  } catch {}
}
function tone(hz, length = 0.1, type = "triangle", volume = 0.045) {
  if (!options.sound || !audioCtx || audioCtx.state !== "running") return;
  let osc = audioCtx.createOscillator(),
    gain = audioCtx.createGain(),
    t = audioCtx.currentTime;
  osc.type = type;
  osc.frequency.setValueAtTime(hz, t);
  osc.frequency.exponentialRampToValueAtTime(
    Math.max(28, hz * 0.34),
    t + length,
  );
  gain.gain.setValueAtTime(volume, t);
  gain.gain.exponentialRampToValueAtTime(0.001, t + length);
  osc.connect(gain).connect(audioCtx.destination);
  osc.start(t);
  osc.stop(t + length);
}
function settings() {
  screen = "options";
  page(
    "Optionen",
    '<div class="box list">' +
      [
        ["sound", "Ton"],
        ["vibrate", "Vibration"],
        ["two", "Zweihandmodus"],
        ["numbers", "Schadenszahlen"],
        ["quality", "Hohe Auflösung"],
        ["fps", "Bildrate"],
      ]
        .map(([key, title]) =>
          btn(
            title +
              " · " +
              (key === "fps" ? options.fps : options[key] ? "An" : "Aus"),
            "opt-" + key,
          ),
        )
        .join("") +
      "</div><p>Mit einem Daumen ziehen und zum Dash doppeltippen. Im Zweihandmodus steuerst du links und löst rechts den Impuls aus.</p>",
  );
}
function changeOption(key) {
  options[key] = key === "fps" ? (options.fps === 30 ? 60 : 30) : !options[key];
  localStorage.setItem("mech-evolution-options", JSON.stringify(options));
  renderer.setPixelRatio(options.quality ? Math.min(devicePixelRatio, 1.7) : 1);
  resize();
  settings();
}
function pulse() {
  if (screen !== "play" || r.energy < 50 || r.special > 0) return;
  r.energy -= 50;
  r.special = 8;
  tone(132, 0.5, "sawtooth");
  burst(hero.position, 0x68dcd6, 12);
  for (const u of units)
    if (dist(u.g.position, hero.position) < 9) {
      u.slow = 3;
      u.hp -= 20 + save.levels[6] * 4;
    }
}
function burst(p, color, count) {
  for (let i = 0; i < count; i++) {
    const a = (i / count) * Math.PI * 2,
      m = piece(terrain, p.x, 1, p.z, 0.23, 0.23, 0.55, color);
    effects.push({
      m,
      t: 0.36,
      v: new THREE.Vector3(Math.sin(a) * 9, 2, Math.cos(a) * 9),
    });
  }
}
function flair(g) {
  const lv = save.levels;
  for (let i = 0; i < 7; i++) {
    if (!lv[i] && !(i === 2 && save.gun)) continue;
    const pos = [
      [-0.55, 1.5, 0],
      [0.5, 0.55, -0.3],
      [1, 1.7, 0.9],
      [-0.9, 2.1, 0],
      [0, 2, -0.55],
      [0.38, 2.94, 0],
      [-1.2, 2, 0.15],
    ][i];
    piece(
      g,
      ...pos,
      0.33 + lv[i] * 0.05,
      0.38,
      i === 2 ? 0.75 : 0.4,
      i === 2 ? gunColor[save.gun] : 0x6ab8af,
    );
  }
}
function decorate(z) {
  for (let i = 0; i < 20; i++) {
    const a = i * 0.314,
      rad = 34 + (i % 3) * 2,
      x = Math.sin(a) * rad,
      y = Math.cos(a) * rad,
      h = 3 + ((i * 7) % 11);
    if (z === 0) {
      for (let j = 0; j < 3; j++)
        piece(
          terrain,
          x + j * 0.4,
          j + 0.5,
          y,
          4 - j,
          0.8,
          2,
          0x715448,
        ).rotation.y = i + j;
    } else if (z === 1) {
      piece(terrain, x, h / 2, y, 2, h, 2, 0x47535b, cylinder);
      piece(terrain, x, h - 0.4, y, 2.1, 0.5, 2.1, 0xdc9160, cylinder);
    } else if (z === 2) {
      piece(terrain, x, h / 2, y, 4, h, 4, 0x464859);
      for (let k = 1; k < h; k += 2)
        piece(terrain, x, k, y - 2.03, 2.4, 0.4, 0.06, 0xc0ad81);
    } else if (z === 3) {
      piece(terrain, x, h * 0.4, y, 1.6, h, 1.6, 0x9fe0e9).rotation.z = 0.32;
    } else if (z === 4) {
      piece(terrain, x, h * 0.3, y, 3, h * 0.6, 3, 0x4e3439, cylinder);
      piece(terrain, x, h * 0.6, y, 2.7, 0.18, 2.7, 0xff6530, cylinder);
    } else {
      piece(terrain, x, h / 2, y, 2.4, h, 2.4, 0x34394d);
      piece(terrain, x, h / 2, y - 1.22, 0.28, h, 0.12, 0x62e0ce);
    }
  }
}
function damageLabel(pos, amount) {
  if (!options.numbers) return;
  let n = document.createElement("span"),
    p = pos.clone().setY(2.6).project(camera);
  n.className = "damage";
  n.textContent = Math.round(amount);
  n.style.left = (p.x + 1) * 50 + "%";
  n.style.top = (1 - p.y) * 50 + "%";
  hud.append(n);
  setTimeout(() => n.remove(), 460);
}
function batchStatic(group) {
  const batches = new Map();
  for (const obj of [...group.children]) {
    if (!obj.isMesh) continue;
    const key = obj.material.uuid + obj.geometry.uuid;
    if (!batches.has(key)) batches.set(key, []);
    batches.get(key).push(obj);
  }
  for (const meshes of batches.values()) {
    if (meshes.length < 2) continue;
    const out = new THREE.InstancedMesh(
      meshes[0].geometry,
      meshes[0].material,
      meshes.length,
    );
    meshes.forEach((m, i) => {
      m.updateMatrix();
      out.setMatrixAt(i, m.matrix);
      group.remove(m);
    });
    out.frustumCulled = false;
    group.add(out);
  }
}
function hangarDeck() {
  piece(terrain, 0, 0.05, 0, 9, 0.16, 9, 0x293f4d, cylinder);
  for (let i = 0; i < 16; i++) {
    const a = (i * Math.PI) / 8;
    piece(
      terrain,
      Math.sin(a) * 4.1,
      0.15,
      Math.cos(a) * 4.1,
      0.55,
      0.09,
      0.19,
      0xf6af59,
    ).rotation.y = a;
  }
  for (const side of [-1, 1]) {
    piece(terrain, side * 5, 3, -4, 0.8, 6, 0.9, 0x374858);
    piece(terrain, side * 5, 3, -3.5, 0.14, 4, 0.09, 0x7ad6cd);
  }
  piece(terrain, 0, 6, -4, 10.8, 0.7, 1, 0x364651);
  piece(terrain, 0, 5.6, -4, 7, 0.14, 0.5, 0xffcb7d);
}
