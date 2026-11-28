import * as T from './vendor/three.js';
import { raster } from './raster.js';
import { SPAN, DISPATCH, HALLS, BUILDINGS, ALL_HALLS, PAINTS, VEHICLE_DRIVE_SPECS } from './data.mjs';

const clamp = T.MathUtils.clamp;
const damp = T.MathUtils.damp;

const EYE_HEIGHT = 1.68; // Real human First-Person eye height (1.80m engineer)
const CONVEYOR_TOP = 0.72; // Waist-height industrial roller conveyor
const PALLET_TOP = 0.82; // Workpiece origin resting on carrier pallet

const isSoftwareGl = (() => {
  try {
    const gl = document.createElement('canvas').getContext('webgl2');
    if (!gl) return true;
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    const param = ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER;
    const gpu = String(gl.getParameter(param) || '');
    gl.getExtension('WEBGL_lose_context')?.loseContext();
    return /SwiftShader|llvmpipe|softpipe|Software|Basic Render/i.test(gpu);
  } catch {
    return true;
  }
})();

const HALL_THEMES = {
  classic:   { bg: 0xcbd6ca, fog: 0xd4d8ce, wall: 0xd8d8c9, dado: 0x8da499, floor: 0x959f94, sun: 0xfff1da },
  cargo:     { bg: 0xd2d4c8, fog: 0xd6d7cb, wall: 0xd9d6c7, dado: 0x9a8c6c, floor: 0x909690, sun: 0xfff0d4 },
  hightech:  { bg: 0xc4d4dc, fog: 0xcad9e0, wall: 0xdce4e8, dado: 0x6c8c9c, floor: 0x8c979c, sun: 0xf4faff },
  heavy:     { bg: 0xc8c7c0, fog: 0xcccac2, wall: 0xcac8be, dado: 0x7c625a, floor: 0x858985, sun: 0xffebd2 },
  transit:   { bg: 0xc7d6ce, fog: 0xcfdcd4, wall: 0xdbe2dc, dado: 0x698f7c, floor: 0x909c95, sun: 0xf6fff7 },
  energy:    { bg: 0xd4d8cc, fog: 0xd8dccf, wall: 0xe0e2d6, dado: 0x9b8c59, floor: 0x969d94, sun: 0xfff6dc },
  foundry:   { bg: 0xc6bdb4, fog: 0xcbc2b8, wall: 0xc5bdb4, dado: 0x7c5746, floor: 0x7e807d, sun: 0xffe2c4 },
  paintshop: { bg: 0xdbe2e4, fog: 0xe2e8ea, wall: 0xeef1ee, dado: 0xa2b6bc, floor: 0xa7b0b2, sun: 0xffffff },
  timber:    { bg: 0xd6d5c7, fog: 0xdad9cc, wall: 0xe2ded0, dado: 0x8c9b84, floor: 0x979a8e, sun: 0xfff4df },
  lab:       { bg: 0xc9d7df, fog: 0xd2dfe6, wall: 0xe5ecef, dado: 0x6f8fa3, floor: 0x9ba6ac, sun: 0xf4fbff },
  rail:      { bg: 0xc7ccd0, fog: 0xcfd4d7, wall: 0xd2d6d6, dado: 0x6e7b82, floor: 0x868c8d, sun: 0xfaf5eb },
  cleanroom: { bg: 0xd0dfe4, fog: 0xd8e5e9, wall: 0xedf2f4, dado: 0x5c96ab, floor: 0xa3b0b5, sun: 0xf5fcff }
};

export function world(container) {
  const scene = new T.Scene();
  scene.background = new T.Color(0xcbd6ca);
  scene.fog = new T.FogExp2(0xd4d8ce, 0.011);

  let renderer;
  let useWebGL = true;
  try {
    renderer = new T.WebGLRenderer({ antialias: !isSoftwareGl, powerPreference: 'high-performance' });
    renderer.outputColorSpace = T.SRGBColorSpace;
    renderer.toneMapping = T.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.08;
  } catch {
    renderer = raster();
    useWebGL = false;
  }
  renderer.setPixelRatio(isSoftwareGl ? 1 : Math.min(devicePixelRatio, 1.75));
  if (useWebGL) {
    renderer.shadowMap.enabled = !isSoftwareGl;
    renderer.shadowMap.type = T.PCFSoftShadowMap;
    renderer.domElement.addEventListener('webglcontextlost', e => e.preventDefault());
    // Procedural Studio Environment Map for crisp metallic/chrome/automotive reflections
    try {
      const envScene = new T.Scene();
      envScene.background = new T.Color(0xbcc9c6);
      const eBox = new T.BoxGeometry(1, 1, 1);
      const addLightPanel = (col, x, y, z, w, h, d) => {
        const m = new T.Mesh(eBox, new T.MeshBasicMaterial({ color: col }));
        m.position.set(x, y, z);
        m.scale.set(w, h, d);
        envScene.add(m);
      };
      addLightPanel(0xffffff, 0, 8, 0, 14, 0.4, 14);
      addLightPanel(0xfff1d6, -9, 3, 6, 0.4, 6, 12);
      addLightPanel(0xd4ecff, 9, 4, -5, 0.4, 6, 12);
      addLightPanel(0x6d7570, 0, -6, 0, 20, 0.4, 20);
      const pmrem = new T.PMREMGenerator(renderer);
      scene.environment = pmrem.fromScene(envScene, 0.04).texture;
      pmrem.dispose();
      eBox.dispose();
    } catch {}
  }
  container.append(renderer.domElement);

  const cam = new T.PerspectiveCamera(65, 1, 0.08, 420);
  cam.rotation.order = 'YXZ';
  scene.add(cam);

  // Balanced 3-Point Warm/Cool Lighting Rig
  const sun = new T.DirectionalLight(0xfff1da, 2.2);
  sun.position.set(-28, 52, 24);
  sun.target.position.set(10, 0, 0);
  const hemi = new T.HemisphereLight(0xeef8ff, 0x867e6d, 1.65);
  const rim = new T.DirectionalLight(0xbcd8eb, 0.65);
  rim.position.set(45, 24, -32);
  scene.add(sun, sun.target, hemi, rim);

  if (useWebGL && !isSoftwareGl) {
    sun.castShadow = true;
    Object.assign(sun.shadow.camera, { left: -72, right: 72, top: 72, bottom: -72, near: 1, far: 180 });
    sun.shadow.mapSize.set(2048, 2048);
    sun.shadow.normalBias = 0.02;
    sun.shadow.bias = -0.0003;
  }

  // Palette & Shared Geometries
  const coal = 0x2b3534;
  const steel = 0x566765;
  const al = 0xa3b0a8;
  const silver = 0xc8d0c5;
  const orange = 0xe36a2c;
  const yellow = 0xe4a743;
  const green = 0x83998f;
  const wall = 0xd8d8c9;

  const geos = {
    box: new T.BoxGeometry(1, 1, 1),
    cyl: new T.CylinderGeometry(0.5, 0.5, 1, 18),
    bolt: new T.CylinderGeometry(0.5, 0.5, 1, 6),
    cone: new T.ConeGeometry(0.5, 1, 10)
  };
  const mats = new Map();
  function getMat(color, metal = 0, rough = null, emissive = 0, opacity = 1) {
    const r = rough !== null ? rough : (metal > 0.2 ? 0.34 : 0.78);
    const key = color + '/' + metal + '/' + r + '/' + emissive + '/' + opacity;
    let m = mats.get(key);
    if (!m) {
      m = new T.MeshStandardMaterial({
        color,
        metalness: metal,
        roughness: r,
        emissive: emissive ? new T.Color(emissive) : new T.Color(0x000000),
        emissiveIntensity: emissive ? 0.9 : 0,
        transparent: opacity < 1,
        opacity,
        depthWrite: opacity >= 1
      });
      mats.set(key, m);
    }
    return m;
  }

  const paintMats = Object.fromEntries(
    PAINTS.map(p => [
      p.id,
      new T.MeshStandardMaterial({ color: p.num, metalness: 0.42, roughness: 0.26 })
    ])
  );

  // Dynamic interior hall theme materials
  const hallFloorMat = new T.MeshStandardMaterial({ color: 0x959f94, metalness: 0.05, roughness: 0.86 });
  const hallWallMat = new T.MeshStandardMaterial({ color: 0xd8d8c9, metalness: 0.02, roughness: 0.82 });
  const hallDadoMat = new T.MeshStandardMaterial({ color: 0x8da499, metalness: 0.05, roughness: 0.75 });
  const hallAccentMat = new T.MeshStandardMaterial({ color: orange, metalness: 0.25, roughness: 0.42 });

  function grp(p = scene, x = 0, y = 0, z = 0) {
    const g = new T.Group();
    p.add(g);
    g.position.set(x, y, z);
    return g;
  }

  function createBatcher() {
    const batches = new Map();
    const tmpObj = new T.Object3D();
    function shape(p, type, color, x, y, z, w, h, d, rx = 0, ry = 0, rz = 0, metal = 0, rough = null, emissive = 0) {
      const m = getMat(color, metal, rough, emissive);
      const key = p.id + '/' + type + '/' + m.uuid;
      let set = batches.get(key);
      if (!set) {
        set = { p, g: geos[type], m, ls: [] };
        batches.set(key, set);
      }
      tmpObj.position.set(x, y, z);
      tmpObj.scale.set(w, h, d);
      tmpObj.rotation.set(rx, ry, rz);
      tmpObj.updateMatrix();
      set.ls.push(tmpObj.matrix.clone());
    }
    const box = (p, c, x, y, z, w, h, d, rx = 0, ry = 0, rz = 0, m = 0, r = null, em = 0) =>
      shape(p, 'box', c, x, y, z, w, h, d, rx, ry, rz, m, r, em);
    const cyl = (p, c, x, y, z, d, h, rx = 0, rz = 0, m = 0.27, type = 'cyl', r = null, em = 0) =>
      shape(p, type, c, x, y, z, d, h, d, rx, 0, rz, m, r, em);
    const cone = (p, c, x, y, z, d, h, m = 0) =>
      shape(p, 'cone', c, x, y, z, d, h, d, 0, 0, 0, m, 0.85, 0);
    function rod(p, c, a, b, d, m = 0.28) {
      const A = new T.Vector3(...a);
      const v = new T.Vector3(...b).sub(A);
      const mid = A.addScaledVector(v, 0.5);
      const rot = new T.Euler().setFromQuaternion(
        new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 1, 0), v.clone().normalize())
      );
      shape(p, 'cyl', c, mid.x, mid.y, mid.z, d, v.length(), d, rot.x, rot.y, rot.z, m);
    }
    function flush() {
      for (const { p, g, m, ls } of batches.values()) {
        const mesh = new T.InstancedMesh(g, m, ls.length);
        ls.forEach((mat, idx) => mesh.setMatrixAt(idx, mat));
        mesh.castShadow = true;
        mesh.receiveShadow = true;
        mesh.computeBoundingSphere();
        p.add(mesh);
      }
      batches.clear();
    }
    return { box, cyl, cone, rod, flush };
  }

  function makeMesh(p, type, mat, x, y, z, w, h, d, rx = 0, ry = 0, rz = 0) {
    const m = new T.Mesh(geos[type], mat);
    m.position.set(x, y, z);
    m.scale.set(w, h, d);
    m.rotation.set(rx, ry, rz);
    m.castShadow = true;
    m.receiveShadow = true;
    p.add(m);
    return m;
  }

  function makeSignTexture(txt, sub, w, h, bg = '#24312d', fg = '#fff4de', accent = null) {
    const c = document.createElement('canvas');
    c.width = 640;
    c.height = Math.max(100, Math.round(640 * h / w));
    const a = c.getContext('2d');
    a.fillStyle = bg;
    a.fillRect(0, 0, c.width, c.height);
    if (accent) {
      a.fillStyle = accent;
      a.fillRect(0, 0, 18, c.height);
    }
    a.fillStyle = fg;
    a.textBaseline = 'middle';
    a.font = 'bold ' + Math.round(c.height * (sub ? 0.46 : 0.60)) + 'px Arial, sans-serif';
    a.fillText(txt, accent ? 38 : 28, c.height * (sub ? 0.37 : 0.52), 575);
    if (sub) {
      a.font = 'bold ' + Math.round(c.height * 0.17) + 'px monospace';
      a.fillStyle = '#c8d6cd';
      a.fillText(sub, accent ? 40 : 30, c.height * 0.79, 565);
    }
    const map = new T.CanvasTexture(c);
    map.colorSpace = T.SRGBColorSpace;
    if (useWebGL && renderer.capabilities) {
      map.anisotropy = Math.min(8, renderer.capabilities.getMaxAnisotropy());
    }
    return map;
  }

  function addSign(p, txt, sub, x, y, z, w, h, bg = '#24312d', fg = '#fff4de', accent = null) {
    const map = makeSignTexture(txt, sub, w, h, bg, fg, accent);
    const mesh = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshBasicMaterial({ map }));
    mesh.position.set(x, y, z);
    p.add(mesh);
    return mesh;
  }

  // =========================================================================
  // 1. REAL-SCALE (1:1 METRIC) ASSEMBLY HALL INTERIOR (Mode: 'hall')
  // Floor y=0 | Conveyor top y=0.72 | Pallet top y=0.82 | Eye height y=1.68 | Ceiling y=8.8
  // =========================================================================
  const hallRoot = grp(scene);
  const hb = createBatcher();
  const hall = grp(hallRoot);

  // Dynamic themed Floor, Back Wall, Dado & Hall Accent Stripe
  makeMesh(hall, 'box', hallFloorMat, 52, -0.12, 0.5, 152, 0.24, 26);
  makeMesh(hall, 'box', hallWallMat, 52, 4.4, -8.2, 152, 8.8, 0.28);
  makeMesh(hall, 'box', hallDadoMat, 52, 1.15, -8.0, 152, 2.3, 0.16);
  makeMesh(hall, 'box', hallAccentMat, 52, 2.38, -7.94, 152, 0.24, 0.12);

  // Floor expansion grid & safety walkway lines
  for (let x = -22; x < 130; x += 4) {
    hb.box(hall, 0x7d867c, x, 0.006, 0.5, 0.025, 0.006, 25);
    for (const z of [-6, -2.5, 4.5, 8.5]) hb.box(hall, 0x808a80, x + 2, 0.006, z, 3.96, 0.006, 0.022);
  }
  // Safety yellow walkway lines beside the conveyor (walkway z = 1.65..5.6)
  for (const z of [-2.45, 1.72, 5.45]) hb.box(hall, z > 4.5 ? wall : yellow, 52, 0.012, z, 148, 0.012, 0.09);
  for (let x = -20; x < 126; x += 0.65) hb.box(hall, 0xd4a347, x, 0.014, 1.92, 0.18, 0.012, 0.34, 0, -0.45);

  // Roof deck, high steel columns (8.8 m!), clerestory windows, overhead bridge cranes
  hb.box(hall, 0xbec4b9, 52, 8.85, 0.5, 152, 0.2, 24);
  for (let x = -20; x < 130; x += 6) {
    // High industrial windows along back wall
    hb.box(hall, steel, x + 2.9, 5.5, -7.95, 5.6, 3.6, 0.16, 0, 0, 0, 0.35);
    for (const q of [1.45, 4.35]) {
      for (const h of [4.65, 6.35]) {
        hb.box(hall, h > 5.5 ? 0xe8f3ec : 0xc6dcd4, x + q, h, -7.82, 2.55, 1.48, 0.05, 0, 0, 0, 0.05, 0.2);
      }
    }
    // Heavy H-beam structural columns
    for (const z of [-7.35, 8.2]) {
      hb.box(hall, steel, x, 4.4, z, 0.30, 8.8, 0.38, 0, 0, 0, 0.4);
      hb.box(hall, coal, x, 4.4, z + 0.2, 0.42, 8.8, 0.06);
      hb.box(hall, yellow, x, 0.72, z, 0.48, 1.44, 0.48);
      hb.box(hall, coal, x, 0.24, z, 0.50, 0.16, 0.50);
    }
    // Overhead steel roof trusses at y = 8.0..8.7m
    hb.box(hall, steel, x, 8.05, 0.4, 0.22, 0.22, 16.0, 0, 0, 0, 0.38);
    hb.box(hall, steel, x, 8.68, 0.4, 0.18, 0.14, 16.0, 0, 0, 0, 0.38);
    for (let z = -7.0; z < 7.5; z += 1.6) hb.rod(hall, green, [x, 8.08, z], [x, 8.65, z + 0.9], 0.09);
    // High-bay LED strips
    for (const z of [-3.5, 3.5]) {
      hb.box(hall, steel, x + 2.8, 7.65, z, 3.6, 0.16, 0.38);
      hb.box(hall, 0xfffce8, x + 2.8, 7.55, z, 3.45, 0.05, 0.31, 0, 0, 0, 0, 0.35, 0xfff6cf);
    }
  }
  // Overhead industrial supply pipes & crane rails
  for (const z of [-6.35, -6.02, -5.68]) hb.rod(hall, z < -6.2 ? 0xa5754f : al, [-22, 6.8, z], [126, 6.8, z], 0.16);
  for (let x = -14; x < 128; x += 14) {
    hb.box(hall, orange, x, 6.95, 0.2, 0.48, 0.54, 14.8, 0, 0, 0, 0.25);
    hb.box(hall, yellow, x + 0.26, 6.72, 0.2, 0.08, 0.14, 14.6);
    hb.box(hall, coal, x, 6.48, -0.35, 0.92, 0.38, 0.96);
    for (const q of [-0.15, 0.15]) hb.rod(hall, coal, [x + q, 6.45, -0.35], [x + q, 5.75, -0.35], 0.04);
    hb.box(hall, yellow, x, 5.7, -0.35, 0.48, 0.18, 0.22);
  }
  // Real-scale back-wall tool lockers, shelving racks & workbenches (1:1 human height!)
  for (let x = -18; x < 126; x += 9) {
    // Tall industrial locker bank (2.1m high)
    for (let j = 0; j < 3; j++) {
      const xx = x + j * 0.94;
      hb.box(hall, j ? 0xa4b1a6 : green, xx, 1.06, -7.25, 0.90, 2.12, 0.78);
      hb.box(hall, coal, xx + 0.3, 1.0, -6.84, 0.038, 0.24, 0.038);
    }
    // Parts shelving rack
    for (const y of [0.24, 0.92, 1.62]) {
      hb.box(hall, orange, x + 4.8, y, -6.25, 3.2, 0.10, 1.05);
      for (let j = -1; j <= 1; j++) {
        hb.box(hall, j === 0 ? green : 0x708983, x + 4.8 + j * 0.95, y + 0.25, -6.25, 0.82, 0.40, 0.82);
        hb.box(hall, wall, x + 4.8 + j * 0.95, y + 0.26, -5.82, 0.30, 0.10, 0.015);
      }
    }
    for (const q of [-1.62, 1.62]) for (const z of [-6.8, -5.7]) hb.box(hall, steel, x + 4.8 + q, 1.08, z, 0.09, 2.16, 0.09);
    // Yellow safety guardrail (1.05m real waist height)
    for (const q of [0, 3.8]) hb.cyl(hall, yellow, x + q, 0.52, -3.7, 0.12, 1.05);
    for (const y of [0.52, 0.98]) hb.rod(hall, yellow, [x, y, -3.7], [x + 3.8, y, -3.7], 0.07);
  }

  // Real-scale Waist-Height Heavy Roller Conveyor (roller top y = 0.72 m, width 2.55 m)
  hb.box(hall, coal, 52, 0.56, 0, 140, 0.18, 2.58, 0, 0, 0, 0.38);
  for (let x = -22; x < 126; x += 0.34) {
    hb.cyl(hall, Math.round(x * 10) % 3 ? al : 0x94a49d, x, 0.65, 0, 0.14, 2.48, Math.PI / 2, 0, 0.52);
  }
  for (const z of [-1.32, 1.32]) {
    hb.box(hall, coal, 52, 0.58, z, 140, 0.28, 0.14);
    hb.box(hall, al, 52, 0.73, z, 140, 0.04, 0.16, 0, 0, 0, 0.45);
    hb.box(hall, orange, 52, 0.58, z + Math.sign(z) * 0.082, 140, 0.09, 0.025);
  }
  for (let x = -20; x < 126; x += 2.4) {
    for (const z of [-1.08, 1.08]) {
      hb.box(hall, steel, x, 0.29, z, 0.16, 0.56, 0.20, 0, 0, 0, 0.4);
      hb.box(hall, coal, x, 0.045, z, 0.36, 0.09, 0.36);
    }
    hb.box(hall, steel, x, 0.22, 0, 0.11, 0.11, 2.28);
  }

  // Real-scale Dispatch Gate (4.5 m tall × 4.6 m wide opening so trucks & buses roll cleanly outside!)
  for (const z of [-6.8, 6.8]) hb.box(hall, wall, DISPATCH - 3.2, 4.4, z, 0.32, 8.8, 8.8);
  hb.box(hall, wall, DISPATCH - 3.2, 6.8, 0, 0.32, 4.0, 4.9);
  for (const z of [-2.45, 2.45]) hb.box(hall, steel, DISPATCH - 0.5, 2.4, z, 5.4, 4.8, 0.18, 0, 0, 0, 0.4);
  hb.box(hall, steel, DISPATCH - 0.5, 4.82, 0, 5.4, 0.20, 5.1);
  // Outdoor apron visible through gate
  hb.box(hall, 0x6f7872, DISPATCH + 13, -0.1, 0, 28, 0.2, 18, 0, 0, 0, 0, 0.9);
  hb.box(hall, yellow, DISPATCH + 13, 0.02, -2.0, 26, 0.02, 0.14);
  hb.box(hall, yellow, DISPATCH + 13, 0.02, 2.0, 26, 0.02, 0.14);
  addSign(hall, 'VERSAND', 'AUSLIEFERUNGSTOR', DISPATCH - 2.2, 4.15, -3.1, 3.8, 0.88, '#1c2824', '#fff5dc', '#ff813e');

  for (let i = 1; i < 4; i++) {
    const xx = i * SPAN - 7.5;
    addSign(hall, 'PUFFER 0' + i, 'ERSATZTEIL-AUSGABE', xx, 2.65, -4.8, 3.2, 0.72);
    for (const side of [-1, 1]) hb.box(hall, yellow, xx + side * 1.45, 0.02, -4.9, 0.09, 0.02, 6.4);
  }

  // Walkable Exit Door to 3D Factory Campus (at left end of hall walkway, x = -7.8, z = 4.6)
  hb.box(hall, wall, -8.35, 4.4, 0.5, 0.3, 8.8, 18.0);
  hb.box(hall, coal, -8.15, 1.55, 4.6, 0.22, 3.1, 2.3);
  hb.box(hall, 0x2a6e4a, -8.08, 1.55, 4.6, 0.12, 2.7, 1.95, 0, 0, 0, 0.2, 0.45);
  hb.box(hall, silver, -8.0, 1.15, 5.25, 0.08, 0.26, 0.06, 0, 0, 0, 0.7);
  const exitDoorSign = addSign(hall, 'WERKSHOF', 'AUSGANG [E]', -7.96, 3.35, 4.6, 2.2, 0.62, '#1a3828', '#eafff0', '#3ad674');
  exitDoorSign.rotation.y = Math.PI / 2;

  // Dynamic Hall Header Sign & Station Signs + 3-Color Ampeln + Workbenches
  const hallHeaderSign = addSign(hall, 'WERK I · V8-KLASSIKER', 'TAKTWERK INDUSTRIESTADT', -0.5, 3.45, -7.75, 7.6, 1.15, '#1b2622', '#fff4de', '#ff813e');
  const stationSigns = [];
  const stationLamps = [];
  const faultRigs = [];
  const arms = [];
  const workers = [];

  for (let i = 0; i < 4; i++) {
    const x = i * SPAN;
    const p = grp(hall, x);

    // Overhead station gantry sign (hanging cleanly at 3.55 m — well above tall buses!)
    hb.box(p, steel, 2.65, 2.2, -2.55, 0.15, 4.4, 0.16, 0, 0, 0, 0.38);
    hb.box(p, coal, 1.65, 4.3, -2.55, 2.15, 0.12, 0.16);
    const stSign = addSign(p, '0' + (i + 1), HALLS[0].specs[i].name.toUpperCase(), 1.55, 3.72, -2.44, 2.15, 0.96);
    stationSigns.push(stSign);
    makeMesh(p, 'box', hallAccentMat, 0.46, 3.72, -2.40, 0.08, 0.96, 0.05);

    // Real-height Operator Control Console (1.42 m screen, eye-friendly!)
    hb.box(p, green, -2.65, 0.56, -2.15, 0.72, 1.12, 0.58);
    hb.box(p, coal, -2.65, 1.38, -2.1, 0.84, 0.54, 0.24);
    addSign(p, 'TW / 0' + (i + 1), 'TAKT-TERMINAL', -2.65, 1.39, -1.96, 0.68, 0.34, '#203732', '#9cd8a6');

    // Side Engineer Tool Cart (real 0.90 m waist height on walkway side, out of path)
    hb.box(p, 0xc84b3c, -3.55, 0.46, 4.65, 1.05, 0.82, 0.58, 0, 0, 0, 0.28);
    hb.box(p, coal, -3.55, 0.89, 4.65, 1.1, 0.06, 0.62);
    for (const dx of [-0.4, 0.4]) for (const dz of [-0.2, 0.2]) hb.cyl(p, coal, -3.55 + dx, 0.05, 4.65 + dz, 0.1, 0.06, Math.PI / 2);

    // Interactive 3-color Ampel (Green / Yellow / Red) at y = 1.85..2.20 m
    const lampMats = [
      new T.MeshStandardMaterial({ color: 0x3ba85f, emissive: 0x26b557, emissiveIntensity: 0.1, roughness: 0.3 }),
      new T.MeshStandardMaterial({ color: 0xe4a743, emissive: 0xf2a727, emissiveIntensity: 0.1, roughness: 0.3 }),
      new T.MeshStandardMaterial({ color: 0xd9483b, emissive: 0xef3e2c, emissiveIntensity: 0.1, roughness: 0.3 })
    ];
    hb.cyl(p, coal, -2.92, 1.72, -2.1, 0.06, 0.55);
    for (let j = 0; j < 3; j++) {
      const bulb = new T.Mesh(geos.cyl, lampMats[j]);
      bulb.position.set(-2.92, 1.94 + j * 0.115, -2.1);
      bulb.scale.set(0.12, 0.10, 0.12);
      p.add(bulb);
    }
    stationLamps.push(lampMats);

    // 3D Fault sparks & smoke puffs at Takt-Terminal / Robot (visible when s.fault is active)
    const fRig = grp(p, -2.55, 1.55, -1.92);
    const fSpark = grp(fRig);
    for (let k = 0; k < 8; k++) {
      const a = (k / 8) * Math.PI * 2;
      makeMesh(fSpark, 'box', getMat(k % 2 ? 0xff4526 : 0xffdf6b, 0, 0.3, 0xff5a1a), Math.cos(a) * 0.22, Math.sin(a) * 0.22, 0.08, 0.16, 0.04, 0.04, 0, 0, a);
    }
    const fSmoke = [];
    for (let k = 0; k < 3; k++) {
      const sm = makeMesh(fRig, 'box', getMat(0x4c5250, 0, 0.95, 0, 0.52), 0, 0.2 + k * 0.3, 0, 0.34, 0.34, 0.34);
      fSmoke.push(sm);
    }
    fRig.visible = false;
    faultRigs.push({ g: fRig, spark: fSpark, smoke: fSmoke });

    // Real-scale Heavy 6-Axis Industrial Robot Arm (KUKA/ABB proportions reaching across 2.5m conveyor)
    const arm = grp(hallRoot, x + 1.35, 0, -2.42);
    hb.box(arm, coal, 0, 0.11, 0, 1.24, 0.22, 1.24);
    hb.cyl(arm, orange, 0, 0.54, 0, 0.78, 0.72, 0, 0, 0.28);
    const swivel = grp(arm, 0, 0.94);
    hb.cyl(swivel, coal, 0, 0.04, 0, 0.68, 0.16);
    const shoulder = grp(swivel, 0, 0.14);
    const elbow = grp(shoulder, 0, 2.05);
    for (const [g, len, w] of [[shoulder, 2.05, 0.32], [elbow, 1.95, 0.24]]) {
      hb.box(g, orange, 0, len * 0.5, 0, w, len, w, 0, 0, 0, 0.28);
      hb.rod(g, al, [w * 0.65, 0.12, 0], [w * 0.65, len - 0.12, 0], 0.06);
      hb.cyl(g, coal, 0, 0, 0, 0.46, 0.44, 0, Math.PI / 2);
      hb.cyl(g, al, -0.24, 0, 0, 0.26, 0.05, 0, Math.PI / 2);
    }
    hb.cyl(elbow, coal, 0, 1.95, 0, 0.26, 0.18);
    for (const s of [-1, 1]) hb.box(elbow, steel, s * 0.095, 2.1, 0, 0.06, 0.24, 0.075);
    arms.push({ arm, swivel, shoulder, elbow });
    arm.visible = false;

    // Real 1.80 m Tall Worker Colleague (eye-to-eye scale reference!)
    const wg = grp(hallRoot, x - 0.62, 0, -1.92);
    for (const wx of [-0.15, 0.15]) {
      hb.box(wg, coal, wx, 0.44, 0, 0.21, 0.80, 0.24);
      hb.box(wg, steel, wx, 0.09, 0.05, 0.24, 0.18, 0.34);
    }
    hb.box(wg, 0x335859, 0, 1.12, 0, 0.56, 0.66, 0.31);
    hb.box(wg, yellow, 0, 1.12, 0.165, 0.54, 0.09, 0.035);
    hb.cyl(wg, 0xb98261, 0, 1.60, 0, 0.26, 0.28);
    hb.cyl(wg, yellow, 0, 1.77, 0, 0.34, 0.14);
    hb.box(wg, yellow, 0, 1.73, 0.10, 0.36, 0.05, 0.26);
    const hand = grp(wg, -0.24, 1.36, 0.05);
    hb.rod(hand, 0x335859, [0, 0, 0], [-0.14, -0.18, 0.22], 0.16);
    hb.rod(hand, 0xb98261, [-0.14, -0.18, 0.22], [0, -0.14, 0.45], 0.12);
    hb.rod(wg, 0x335859, [0.25, 1.36, 0], [0.40, 1.00, 0.14], 0.16);
    workers.push({ g: wg, hand });
  }

  // ---- All 7 Interactive 3D Task Tools & Effects ----
  // 1. Weld sparks
  const arc = grp(hallRoot);
  for (let k = 0; k < 12; k++) {
    const a = k * (Math.PI * 2 / 12);
    hb.rod(arc, k % 2 ? 0xffae43 : 0xfff8cc, [0, 0, 0], [Math.cos(a) * 0.22, 0.08 + (k % 3) * 0.10, Math.sin(a) * 0.20], 0.02);
  }
  arc.visible = false;

  // 2. Pneumatic Impact Wrench (bolt)
  const tool = grp(hallRoot);
  hb.cyl(tool, silver, 0, 0.09, 0, 0.065, 0.18, 0, 0, 0.55);
  hb.cyl(tool, coal, 0, 0.22, 0, 0.14, 0.13);
  hb.box(tool, orange, 0, 0.39, 0, 0.20, 0.28, 0.25);
  hb.box(tool, coal, 0, 0.39, 0.19, 0.14, 0.15, 0.21);
  hb.box(tool, steel, 0, 0.39, 0.31, 0.20, 0.20, 0.10);
  tool.visible = false;

  // 3. Hydraulic Press Head (press) — descends from overhead gantry onto part!
  const pressHead = grp(hallRoot);
  hb.cyl(pressHead, silver, 0, 1.15, 0, 0.24, 1.7, 0, 0, 0.72);
  hb.box(pressHead, coal, 0, 0.26, 0, 0.84, 0.24, 0.84, 0, 0, 0, 0.45);
  hb.box(pressHead, orange, 0, 0.46, 0, 0.68, 0.18, 0.68, 0, 0, 0, 0.3);
  hb.box(pressHead, yellow, 0, 0.12, 0, 0.78, 0.08, 0.78, 0, 0, 0, 0.2, 0.4, 0xe89c24);
  pressHead.visible = false;

  // 4. Paint / Coating Spray Gun + Translucent Mist Cone (spray)
  const sprayGun = grp(hallRoot);
  hb.box(sprayGun, silver, 0, 0.28, 0.32, 0.11, 0.16, 0.32, 0, 0, 0, 0.6);
  hb.cyl(sprayGun, 0xeaece6, 0, 0.45, 0.28, 0.14, 0.22);
  const sprayMistMat = new T.MeshStandardMaterial({
    color: 0x70c7e6, emissive: 0x4ca8c8, emissiveIntensity: 0.35, transparent: true, opacity: 0.38, depthWrite: false
  });
  const sprayMist = makeMesh(sprayGun, 'cone', sprayMistMat, 0, 0.22, 0.0, 0.56, 0.58, 0.56, Math.PI / 2, 0, 0);
  sprayGun.visible = false;

  // 5. Laser Inspection Scanner Cone (test)
  const scanBeam = grp(hallRoot);
  const scanMat = new T.MeshStandardMaterial({
    color: 0x4de686, emissive: 0x2fd46c, emissiveIntensity: 0.85, transparent: true, opacity: 0.32, depthWrite: false
  });
  makeMesh(scanBeam, 'cone', scanMat, 0, 0.35, 0, 0.62, 0.72, 0.62, Math.PI, 0, 0);
  scanBeam.visible = false;

  // 6. Live 3D Cable for active wire dragging (wire)
  const liveCableMat = new T.MeshStandardMaterial({ color: 0xff6b1a, metalness: 0.2, roughness: 0.4, emissive: 0xff5a00, emissiveIntensity: 0.25 });
  const liveCable = makeMesh(hallRoot, 'cyl', liveCableMat, 0, 0, 0, 0.06, 1, 0.06);
  liveCable.visible = false;

  const targetPool = grp(hallRoot);
  let targetGroups = [];
  let wireCables = [];
  let dragModels = [];

  hb.flush();

  // =========================================================================
  // 1B. FIRST-PERSON HELD TOOL RIG & DRIVING COCKPITS (attached to camera)
  // =========================================================================
  const fpRig = grp(cam, 0.34, -0.32, -0.56);
  // Engineer gloved forearm + hand
  makeMesh(fpRig, 'box', getMat(0x2c4246, 0.05, 0.85), 0.14, -0.18, 0.18, 0.11, 0.10, 0.34, 0.25, -0.2, 0);
  makeMesh(fpRig, 'box', getMat(0x252c2b, 0.08, 0.8), 0.04, -0.08, 0.03, 0.10, 0.09, 0.12);

  const fpTools = {};
  // 1. Schlagschrauber (Impact Wrench)
  const tWrench = grp(fpRig);
  makeMesh(tWrench, 'box', getMat(orange, 0.3, 0.4), 0, 0.03, -0.02, 0.08, 0.09, 0.20);
  makeMesh(tWrench, 'box', getMat(coal, 0.2, 0.7), 0, -0.06, 0.02, 0.055, 0.14, 0.06, 0.18, 0, 0);
  makeMesh(tWrench, 'cyl', getMat(silver, 0.75, 0.25), 0, 0.04, -0.15, 0.045, 0.12, 0.045, Math.PI / 2, 0, 0);
  fpTools.wrench = tWrench;

  // 2. Schweißbrenner (Welding Torch)
  const tWelder = grp(fpRig);
  makeMesh(tWelder, 'cyl', getMat(coal, 0.25, 0.65), 0, -0.03, 0.02, 0.055, 0.22, 0.055, 0.9, 0, 0);
  makeMesh(tWelder, 'cyl', getMat(0xc46d3b, 0.75, 0.28), 0, 0.06, -0.12, 0.032, 0.18, 0.032, 1.25, 0, 0);
  makeMesh(tWelder, 'cyl', getMat(0xffbe4f, 0.2, 0.2, 0xff8c1a), 0, 0.10, -0.22, 0.024, 0.05, 0.024, 1.25, 0, 0);
  fpTools.welder = tWelder;

  // 3. Lackierpistole (Spray Gun)
  const tSprayer = grp(fpRig);
  makeMesh(tSprayer, 'box', getMat(silver, 0.75, 0.24), 0, 0.02, -0.05, 0.045, 0.06, 0.22);
  makeMesh(tSprayer, 'box', getMat(coal, 0.2), 0, -0.06, 0.01, 0.042, 0.12, 0.055, 0.2, 0, 0);
  makeMesh(tSprayer, 'cyl', getMat(0xedeae0, 0.1, 0.45), 0, 0.10, -0.05, 0.085, 0.11, 0.085);
  fpTools.sprayer = tSprayer;

  // 4. Kabel- & Greifzange (Insulated Pliers)
  const tPliers = grp(fpRig);
  makeMesh(tPliers, 'box', getMat(yellow, 0.15, 0.55), -0.024, -0.02, 0.04, 0.026, 0.035, 0.18, 0.2, 0.14, 0);
  makeMesh(tPliers, 'box', getMat(yellow, 0.15, 0.55), 0.024, -0.02, 0.04, 0.026, 0.035, 0.18, 0.2, -0.14, 0);
  makeMesh(tPliers, 'box', getMat(silver, 0.72, 0.28), -0.015, 0.03, -0.10, 0.02, 0.028, 0.14, 0.1, -0.16, 0);
  makeMesh(tPliers, 'box', getMat(silver, 0.72, 0.28), 0.015, 0.03, -0.10, 0.02, 0.028, 0.14, 0.1, 0.16, 0);
  fpTools.pliers = tPliers;

  // 5. Prüf-Tablet (Diagnostic Tablet)
  const tTablet = grp(fpRig, -0.08, 0.02, 0.02);
  tTablet.rotation.set(-0.35, -0.25, 0);
  makeMesh(tTablet, 'box', getMat(coal, 0.2, 0.6), 0, 0, 0, 0.26, 0.18, 0.022);
  makeMesh(tTablet, 'box', getMat(0x285a47, 0.1, 0.2, 0x3ad674), 0, 0, 0.013, 0.22, 0.14, 0.005);
  fpTools.tablet = tTablet;

  let activeToolId = 'wrench';
  let toolSwapAnim = 0;
  function setTool(id) {
    if (!fpTools[id]) return;
    if (activeToolId !== id) {
      activeToolId = id;
      toolSwapAnim = 1;
    }
    for (const [k, m] of Object.entries(fpTools)) m.visible = k === activeToolId;
  }
  setTool('wrench');

  // Campus E-Karren Cockpit (visible when riding utility cart in 'campus' mode)
  const cartCockpit = grp(cam, 0, -0.42, -0.78);
  makeMesh(cartCockpit, 'box', getMat(orange, 0.25, 0.45), 0, -0.22, -0.35, 1.18, 0.28, 0.72);
  makeMesh(cartCockpit, 'box', getMat(coal, 0.3, 0.6), 0, -0.05, 0.02, 1.12, 0.16, 0.22);
  for (const sx of [-0.56, 0.56]) makeMesh(cartCockpit, 'cyl', getMat(coal, 0.4), sx, 0.38, -0.08, 0.04, 0.95, 0.04, 0.12, 0, 0);
  const cartWheel = grp(cartCockpit, 0, 0.02, 0.15);
  makeMesh(cartWheel, 'cyl', getMat(coal, 0.2, 0.7), 0, 0, 0, 0.32, 0.04, 0.32, Math.PI / 2, 0, 0);
  makeMesh(cartWheel, 'box', getMat(silver, 0.6), 0, 0, 0.015, 0.26, 0.04, 0.02);
  cartCockpit.visible = false;

  // Test-Track Vehicle Cockpit (visible in 'track' mode!)
  const carCockpit = grp(cam, 0, -0.38, -0.74);
  const carHoodMesh = makeMesh(carCockpit, 'box', paintMats.sage, 0, -0.22, -0.82, 1.56, 0.20, 1.38);
  makeMesh(carCockpit, 'box', getMat(0x1b2322, 0.2, 0.75), 0, -0.06, 0.04, 1.48, 0.24, 0.36);
  makeMesh(carCockpit, 'box', getMat(0x1f4e48, 0.1, 0.2, 0x3ad6f2), -0.26, 0.02, -0.04, 0.36, 0.10, 0.02);
  for (const sx of [-0.72, 0.72]) makeMesh(carCockpit, 'box', getMat(0x1f2726, 0.2), sx, 0.38, -0.10, 0.06, 0.88, 0.08, 0.28, 0, sx > 0 ? 0.12 : -0.12);
  makeMesh(carCockpit, 'box', getMat(0x1f2726, 0.2), 0, 0.76, -0.22, 1.46, 0.07, 0.12);
  const carWheel = grp(carCockpit, -0.26, -0.02, 0.20);
  makeMesh(carWheel, 'cyl', getMat(0x161b1b, 0.2, 0.65), 0, 0, 0, 0.34, 0.04, 0.34, Math.PI / 2, 0, 0);
  makeMesh(carWheel, 'box', getMat(silver, 0.7), 0, 0, 0.018, 0.28, 0.045, 0.02);
  makeMesh(carWheel, 'box', getMat(orange, 0.3), 0, 0.15, 0.02, 0.035, 0.045, 0.025);
  carCockpit.visible = false;

  // =========================================================================
  // BESPOKE 1:1 REAL-SCALE 3D WORKPIECE BUILDERS FOR ALL 12 HALLS
  // =========================================================================
  function tagPaint(mesh) {
    mesh.userData.paintable = true;
    return mesh;
  }

  function buildPalletBase(p, length = 4.6, width = 2.25) {
    // Carrier pallet sits on conveyor (y=0..0.10 -> top at local y=0.10 = world 0.82)
    makeMesh(p, 'box', getMat(0x6e695b, 0, 0.85), 0, 0.04, 0, length, 0.08, width);
    makeMesh(p, 'box', getMat(al, 0.38, 0.48), 0, 0.09, 0, length - 0.14, 0.03, width - 0.12);
    for (const z of [-width * 0.40, width * 0.40]) {
      makeMesh(p, 'box', getMat(coal, 0.25), 0, 0.12, z, length - 0.45, 0.06, 0.12);
    }
  }

  function buildWheelMesh(p, x, z, r = 0.38, w = 0.26) {
    makeMesh(p, 'cyl', getMat(0x1f2526, 0.05, 0.92), x, r, z, 2 * r, w, 2 * r, Math.PI / 2, 0, 0);
    makeMesh(p, 'cyl', getMat(steel, 0.55, 0.32), x, r, z + Math.sign(z || 1) * (w * 0.52), 1.38 * r, 0.045, 1.38 * r, Math.PI / 2, 0, 0);
    makeMesh(p, 'cyl', getMat(silver, 0.72, 0.22), x, r, z + Math.sign(z || 1) * (w * 0.58), 0.52 * r, 0.05, 0.52 * r, Math.PI / 2, 0, 0);
  }

  function buildRailWheelMesh(p, x, z, r = 0.40) {
    makeMesh(p, 'cyl', getMat(0x4b5558, 0.75, 0.32), x, r, z, 2 * r, 0.18, 2 * r, Math.PI / 2, 0, 0);
    makeMesh(p, 'cyl', getMat(silver, 0.82, 0.25), x, r, z - Math.sign(z || 1) * 0.09, 2.18 * r, 0.04, 2.18 * r, Math.PI / 2, 0, 0);
  }

  function buildVehicleBody(p, style, paintMat) {
    const glassMat = getMat(0x324b50, 0.35, 0.15);
    const lampMat = getMat(0xfff6d2, 0.1, 0.2, 0xffe49c);
    const tailMat = getMat(0xd94132, 0.1, 0.3, 0xb8291d);
    const darkMat = getMat(coal, 0.25, 0.65);

    if (style === 'transporter') {
      // Real 5.1m High-Roof Delivery Van (Sprinter-scale!)
      tagPaint(makeMesh(p, 'box', paintMat, 0.1, 0.56, 0, 4.95, 0.66, 1.98));
      tagPaint(makeMesh(p, 'box', paintMat, 0.72, 1.46, 0, 3.68, 1.24, 1.94));
      tagPaint(makeMesh(p, 'box', paintMat, -1.62, 1.06, 0, 1.25, 0.52, 1.88));
      makeMesh(p, 'box', glassMat, -1.35, 1.42, 0, 0.92, 0.62, 1.82);
      makeMesh(p, 'box', darkMat, 0.65, 2.12, 0, 3.2, 0.08, 1.68);
      for (const s of [-1, 1]) {
        makeMesh(p, 'box', lampMat, -2.38, 0.64, s * 0.68, 0.08, 0.22, 0.38);
        makeMesh(p, 'box', tailMat, 2.58, 0.72, s * 0.72, 0.06, 0.38, 0.24);
      }
      return;
    }
    if (style === 'elektro') {
      // Real 4.55m Sleek Low-Slung Electric Sports Coupe
      tagPaint(makeMesh(p, 'box', paintMat, 0, 0.42, 0, 4.52, 0.46, 1.96));
      tagPaint(makeMesh(p, 'box', paintMat, 0.16, 0.74, 0, 2.85, 0.28, 1.82));
      makeMesh(p, 'box', glassMat, 0.22, 1.02, 0, 2.08, 0.40, 1.56);
      tagPaint(makeMesh(p, 'box', paintMat, 0.28, 1.24, 0, 1.72, 0.09, 1.58));
      // Carbon rear spoiler & cyan HV side strip
      makeMesh(p, 'box', darkMat, 2.02, 0.96, 0, 0.34, 0.07, 1.86);
      for (const s of [-1, 1]) {
        makeMesh(p, 'box', darkMat, 1.96, 0.78, s * 0.58, 0.08, 0.32, 0.07);
        makeMesh(p, 'box', getMat(0x3ad6f2, 0.2, 0.2, 0x26b7d8), 0, 0.22, s * 0.99, 2.85, 0.06, 0.04);
      }
      makeMesh(p, 'box', lampMat, -2.27, 0.48, 0, 0.06, 0.11, 1.72);
      makeMesh(p, 'box', tailMat, 2.27, 0.56, 0, 0.06, 0.10, 1.72);
      return;
    }
    if (style === 'lkw') {
      // Imposing 5.7m 3-Axle Heavy Semi-Truck (towers above player eye height!)
      tagPaint(makeMesh(p, 'box', paintMat, -1.68, 1.38, 0, 1.95, 1.88, 2.22));
      makeMesh(p, 'box', glassMat, -1.84, 1.72, 0, 1.66, 0.68, 2.12);
      makeMesh(p, 'box', darkMat, -2.66, 0.88, 0, 0.08, 0.62, 1.82);
      // Flatbed / fifth-wheel deck & chrome stacks
      makeMesh(p, 'box', getMat(0x4f5a58, 0.45, 0.5), 0.95, 0.68, 0, 3.25, 0.28, 2.24);
      tagPaint(makeMesh(p, 'box', paintMat, 1.1, 1.08, 0, 2.85, 0.52, 2.16));
      for (const s of [-1, 1]) {
        makeMesh(p, 'cyl', getMat(silver, 0.82, 0.18), -0.58, 1.65, s * 1.12, 0.14, 1.85, 0.14);
        makeMesh(p, 'box', lampMat, -2.67, 0.62, s * 0.78, 0.07, 0.20, 0.36);
        makeMesh(p, 'box', tailMat, 2.58, 0.68, s * 0.82, 0.06, 0.24, 0.30);
      }
      return;
    }
    if (style === 'stadtbus') {
      // Imposing 6.2m Low-Floor Panoramic Electric City Bus
      tagPaint(makeMesh(p, 'box', paintMat, 0, 0.72, 0, 6.15, 0.84, 2.24));
      makeMesh(p, 'box', glassMat, 0, 1.56, 0, 6.02, 0.88, 2.20);
      tagPaint(makeMesh(p, 'box', paintMat, 0, 2.12, 0, 6.12, 0.26, 2.24));
      // Rooftop battery packs
      makeMesh(p, 'box', getMat(0xdce2de, 0.25, 0.42), -0.45, 2.38, 0, 3.2, 0.26, 1.58);
      makeMesh(p, 'box', getMat(0x3ad6f2, 0.2, 0.25, 0x22a8cc), -0.45, 2.40, 0, 2.85, 0.08, 1.64);
      // Destination LED header
      makeMesh(p, 'box', getMat(0xffa63d, 0.1, 0.3, 0xf28729), -3.08, 2.02, 0, 0.05, 0.22, 1.38);
      for (const s of [-1, 1]) {
        makeMesh(p, 'box', lampMat, -3.09, 0.62, s * 0.76, 0.06, 0.18, 0.36);
        makeMesh(p, 'box', tailMat, 3.09, 0.68, s * 0.76, 0.06, 0.28, 0.28);
      }
      return;
    }
    // Classic 4.35m V8-Klassiker Coupe/Sedan (& Lackiererei Showroom Coupe)
    tagPaint(makeMesh(p, 'box', paintMat, 0, 0.48, 0, 4.32, 0.56, 1.84));
    tagPaint(makeMesh(p, 'box', paintMat, 0.28, 0.88, 0, 2.42, 0.32, 1.76));
    makeMesh(p, 'box', glassMat, 0.26, 1.18, 0, 1.98, 0.48, 1.56);
    tagPaint(makeMesh(p, 'box', paintMat, 0.28, 1.46, 0, 2.12, 0.11, 1.66));
    if (style === 'lackiererei') {
      makeMesh(p, 'box', getMat(0xf5f2e6, 0.25, 0.2), 0, 0.78, 0, 4.28, 0.04, 0.42);
      makeMesh(p, 'box', getMat(0xf5f2e6, 0.25, 0.2), 0.28, 1.53, 0, 2.10, 0.035, 0.42);
      for (const s of [-1, 1]) makeMesh(p, 'box', getMat(silver, 0.85, 0.18), 0, 0.52, s * 0.93, 3.6, 0.06, 0.04);
    }
    for (const s of [-1, 1]) {
      makeMesh(p, 'box', lampMat, -2.17, 0.54, s * 0.62, 0.06, 0.20, 0.38);
      makeMesh(p, 'box', tailMat, 2.17, 0.56, s * 0.62, 0.06, 0.18, 0.34);
    }
  }

  function buildV8Engine(p, layers, colorHead = 0x627674) {
    makeMesh(p, 'box', getMat(coal, 0.35), 0, 0.18, 0, 2.15, 0.26, 0.96);
    makeMesh(p, 'box', getMat(steel, 0.5, 0.38), 0, 0.46, 0, 2.28, 0.42, 1.04);
    for (const s of [-1, 1]) {
      const bank = grp(p, 0, 0.40, s * 0.32);
      bank.rotation.x = s * 0.52;
      makeMesh(bank, 'box', getMat(0x889892, 0.4), 0, 0.26, 0, 2.18, 0.46, 0.48);
      makeMesh(bank, 'box', getMat(coal, 0.25), 0, 0.50, 0, 2.24, 0.12, 0.52);
      makeMesh(bank, 'box', getMat(colorHead, 0.4), 0, 0.62, 0, 2.12, 0.16, 0.48);
    }
    makeMesh(layers[0], 'box', getMat(steel, 0.5), 0, 0.94, 0, 1.85, 0.16, 0.44);
    makeMesh(layers[1], 'box', getMat(al, 0.6), 0, 1.06, 0, 1.72, 0.08, 0.36);
  }

  // ---- Bespoke 4-stage industrial templates (ZERO car axles in non-vehicle plants!) ----
  function createIndustrialStage(hallId, stage, piece, layers, paintMat) {
    const darkMat = getMat(coal, 0.3, 0.6);
    const steelMat = getMat(steel, 0.5, 0.36);
    const alMat = getMat(al, 0.55, 0.32);
    const silverMat = getMat(silver, 0.78, 0.22);
    const cyanMat = getMat(0x3ad6f2, 0.2, 0.22, 0x22b5dc);
    const copperMat = getMat(0xc46d3b, 0.7, 0.3);
    const solarMat = getMat(0x1f4b75, 0.6, 0.18);

    if (hallId === 'kraftwerk') {
      if (stage === 0) {
        makeMesh(piece, 'box', alMat, 0, 0.18, 0, 3.6, 0.16, 1.75);
        makeMesh(layers[0], 'box', solarMat, -0.88, 0.38, 0, 1.62, 0.12, 1.52);
        makeMesh(layers[1], 'box', solarMat, 0.88, 0.38, 0, 1.62, 0.12, 1.52);
        makeMesh(piece, 'box', getMat(0xe8b546, 0.6, 0.25), 0, 0.46, 0.65, 2.8, 0.04, 0.08);
      } else if (stage === 1) {
        makeMesh(piece, 'box', steelMat, 0, 0.22, 0, 3.2, 0.32, 1.65);
        makeMesh(layers[0], 'cyl', copperMat, -0.75, 0.68, 0, 0.82, 0.88, 0.82);
        makeMesh(layers[0], 'cyl', copperMat, 0.75, 0.68, 0, 0.82, 0.88, 0.82);
        makeMesh(layers[1], 'box', darkMat, 0, 1.05, 0, 2.6, 0.18, 1.15);
      } else if (stage === 2) {
        makeMesh(piece, 'box', steelMat, 0, 0.20, 0, 3.8, 0.24, 1.72);
        tagPaint(makeMesh(layers[0], 'box', paintMat, 0.15, 0.82, 0, 3.25, 1.02, 1.58));
        makeMesh(layers[0], 'cyl', silverMat, -1.65, 0.86, 0, 0.92, 0.56, 0.92, 0, 0, Math.PI / 2);
        makeMesh(layers[1], 'box', getMat(0xffcc4d, 0.2, 0.3, 0xe8a825), 0.15, 0.85, 0.82, 2.4, 0.16, 0.05);
      } else {
        makeMesh(piece, 'box', steelMat, 0, 0.18, 0, 4.0, 0.24, 1.78);
        tagPaint(makeMesh(piece, 'box', paintMat, 0, 0.78, 0, 3.45, 0.98, 1.62));
        makeMesh(piece, 'box', solarMat, 0, 1.44, 0, 3.15, 0.12, 1.48, 0.16, 0, 0);
        makeMesh(piece, 'cyl', silverMat, -1.85, 0.84, 0, 0.88, 0.48, 0.88, 0, 0, Math.PI / 2);
        makeMesh(layers[0], 'box', getMat(0xe8b546, 0.3, 0.3, 0xd49622), -0.6, 0.86, 0.84, 1.1, 0.42, 0.08);
        makeMesh(layers[1], 'box', cyanMat, 0.8, 0.86, 0.84, 1.1, 0.42, 0.08);
      }
      return;
    }

    if (hallId === 'presswerk') {
      if (stage === 0) {
        makeMesh(piece, 'box', darkMat, 0, 0.24, 0, 3.4, 0.36, 1.65);
        makeMesh(layers[0], 'box', getMat(0xff6b26, 0.25, 0.35, 0xd94810), 0, 0.58, 0, 2.45, 0.34, 1.12);
        makeMesh(layers[1], 'box', silverMat, 0, 0.84, 0, 2.65, 0.16, 1.25);
      } else if (stage === 1) {
        makeMesh(piece, 'box', steelMat, 0, 0.18, 0, 3.6, 0.22, 1.68);
        makeMesh(layers[0], 'box', getMat(0xff7830, 0.3, 0.35, 0xd44912), 0, 0.48, 0, 3.15, 0.32, 1.25);
        makeMesh(layers[1], 'cyl', silverMat, -0.85, 0.72, 0, 0.88, 1.38, 0.88, Math.PI / 2, 0, 0);
        makeMesh(layers[1], 'cyl', silverMat, 0.85, 0.72, 0, 0.88, 1.38, 0.88, Math.PI / 2, 0, 0);
      } else if (stage === 2) {
        makeMesh(piece, 'box', darkMat, 0, 0.20, 0, 4.0, 0.26, 1.78);
        makeMesh(layers[0], 'box', silverMat, 0, 0.54, 0, 3.65, 0.32, 1.56);
        makeMesh(layers[1], 'box', alMat, 0, 0.84, 0, 2.45, 0.38, 1.44);
      } else {
        makeMesh(piece, 'box', steelMat, 0, 0.20, 0, 4.1, 0.28, 1.78);
        makeMesh(piece, 'cyl', silverMat, -0.95, 0.82, 0, 1.04, 1.55, 1.04, Math.PI / 2, 0, 0);
        makeMesh(piece, 'cyl', silverMat, 0.95, 0.82, 0, 1.04, 1.55, 1.04, Math.PI / 2, 0, 0);
        makeMesh(layers[0], 'box', getMat(orange, 0.3, 0.35), 0, 0.56, 0, 3.85, 0.12, 1.68);
        makeMesh(layers[1], 'box', getMat(yellow, 0.3), 0, 1.36, 0, 2.2, 0.08, 0.26);
      }
      return;
    }

    if (hallId === 'lackiererei') {
      // Paintshop: Coupe body evolving from raw primer -> basecoat -> glossy stripes -> showroom finish!
      const primerMat = getMat(0xc7cec8, 0.08, 0.72);
      const bodyMat = stage === 0 ? primerMat : paintMat;
      makeMesh(piece, 'box', steelMat, 0, 0.14, 0, 3.8, 0.16, 1.55);
      buildVehicleBody(piece, stage >= 2 ? 'lackiererei' : 'kompakt', bodyMat);
      if (stage === 3) {
        for (const xx of [-1.35, 1.35]) {
          for (const s of [-1, 1]) buildWheelMesh(piece, xx, s * 0.94, 0.36);
        }
      }
      return;
    }

    if (hallId === 'wohnviertel') {
      const timberMat = getMat(0xa37c52, 0.05, 0.82);
      const plasterMat = getMat(0xebe5d7, 0.05, 0.80);
      const roofMat = getMat(0x8e4b35, 0.12, 0.72);
      const winMat = getMat(0xffe7ab, 0.15, 0.22, 0xe5b357);
      if (stage === 0) {
        makeMesh(piece, 'box', getMat(0x8a908a, 0, 0.88), 0, 0.18, 0, 4.1, 0.24, 1.85);
        makeMesh(layers[0], 'box', steelMat, 0, 0.36, 0, 3.9, 0.14, 1.68);
        for (const xx of [-1.6, 0, 1.6]) makeMesh(layers[1], 'box', timberMat, xx, 0.56, 0, 0.18, 0.38, 1.65);
      } else if (stage === 1) {
        makeMesh(piece, 'box', getMat(0x8a908a, 0, 0.88), 0, 0.16, 0, 4.1, 0.22, 1.85);
        makeMesh(layers[0], 'box', timberMat, -0.95, 0.85, 0, 1.88, 1.15, 1.68);
        makeMesh(layers[1], 'box', plasterMat, 0.95, 0.85, 0, 1.88, 1.15, 1.68);
      } else if (stage === 2) {
        makeMesh(piece, 'box', plasterMat, 0, 0.76, 0, 4.1, 1.32, 1.82);
        makeMesh(layers[0], 'box', winMat, -0.65, 0.82, 0.93, 1.45, 0.62, 0.06);
        makeMesh(layers[1], 'box', roofMat, 0, 1.56, 0, 4.32, 0.30, 1.98);
        makeMesh(layers[1], 'box', solarMat, 0, 1.74, 0, 2.55, 0.07, 1.15);
      } else {
        tagPaint(makeMesh(piece, 'box', paintMat, 0, 0.76, 0, 4.15, 1.34, 1.84));
        makeMesh(piece, 'box', roofMat, 0, 1.58, 0, 4.38, 0.32, 2.02);
        makeMesh(piece, 'box', solarMat, 0, 1.78, 0, 2.65, 0.08, 1.22);
        makeMesh(piece, 'box', winMat, -0.95, 0.84, 0.94, 1.18, 0.64, 0.06);
        makeMesh(piece, 'box', winMat, 0.95, 0.84, 0.94, 1.18, 0.64, 0.06);
      }
      return;
    }

    if (hallId === 'akademie') {
      const pcbMat = getMat(0x1f6246, 0.3, 0.45);
      if (stage === 0) {
        makeMesh(piece, 'box', darkMat, 0, 0.16, 0, 3.2, 0.18, 1.65);
        makeMesh(piece, 'box', pcbMat, 0, 0.30, 0, 2.95, 0.09, 1.48);
        makeMesh(layers[0], 'box', darkMat, 0, 0.48, 0, 0.92, 0.24, 0.92);
        makeMesh(layers[0], 'box', silverMat, 0, 0.64, 0, 0.78, 0.09, 0.78);
        makeMesh(layers[1], 'box', cyanMat, -0.85, 0.42, 0.35, 0.55, 0.12, 0.32);
      } else if (stage === 1) {
        makeMesh(piece, 'box', steelMat, 0, 0.28, 0, 3.2, 0.42, 1.62);
        makeMesh(layers[0], 'cyl', darkMat, 0, 0.82, 0, 0.76, 0.64, 0.76);
        makeMesh(layers[0], 'cyl', cyanMat, 0, 0.92, 0, 0.80, 0.18, 0.80);
        makeMesh(layers[1], 'box', silverMat, -1.05, 0.62, 0.45, 0.62, 0.28, 0.42);
      } else if (stage === 2) {
        makeMesh(piece, 'box', darkMat, 0, 0.18, 0, 3.4, 0.22, 1.66);
        tagPaint(makeMesh(layers[0], 'box', paintMat, 0, 0.78, 0, 3.15, 1.02, 1.54));
        makeMesh(layers[1], 'box', cyanMat, -0.45, 0.86, 0.79, 1.45, 0.52, 0.05);
      } else {
        tagPaint(makeMesh(piece, 'box', paintMat, 0, 0.72, 0, 3.3, 1.12, 1.58));
        makeMesh(piece, 'box', darkMat, 0, 1.38, 0, 2.75, 0.24, 1.28);
        makeMesh(piece, 'box', cyanMat, -0.55, 0.86, 0.81, 1.52, 0.56, 0.05);
        makeMesh(layers[0], 'cyl', getMat(orange, 0.3), 0.95, 1.68, 0, 0.42, 0.58, 0.42);
        makeMesh(layers[0], 'box', silverMat, 0.95, 2.02, 0, 0.22, 0.48, 0.22);
      }
      return;
    }

    if (hallId === 'logistik') {
      const woodMat = getMat(0x88623d, 0.05, 0.88);
      if (stage === 0) {
        makeMesh(piece, 'box', woodMat, 0, 0.18, 0, 4.2, 0.24, 1.88);
        makeMesh(layers[0], 'box', steelMat, 0, 0.36, 0, 4.0, 0.14, 1.72);
        for (const xx of [-1.45, 1.45]) makeMesh(layers[1], 'box', getMat(yellow, 0.25), xx, 0.46, 0.78, 0.42, 0.16, 0.18);
      } else if (stage === 1) {
        makeMesh(piece, 'box', darkMat, 0, 0.44, 0, 4.45, 0.24, 1.68);
        for (const xx of [-1.45, 1.45]) {
          const target = layers[xx < 0 ? 0 : 1];
          makeMesh(target, 'cyl', steelMat, xx, 0.40, 0, 0.18, 1.86, 0.18, Math.PI / 2, 0, 0);
          for (const s of [-1, 1]) buildRailWheelMesh(target, xx, s * 0.88, 0.40);
        }
      } else {
        makeMesh(piece, 'box', darkMat, 0, 0.42, 0, 4.7, 0.24, 1.82);
        for (const xx of [-1.55, 1.55]) {
          makeMesh(piece, 'cyl', steelMat, xx, 0.38, 0, 0.18, 1.86, 0.18, Math.PI / 2, 0, 0);
          for (const s of [-1, 1]) buildRailWheelMesh(piece, xx, s * 0.88, 0.38);
        }
        const contHost = stage === 2 ? layers[0] : piece;
        tagPaint(makeMesh(contHost, 'box', paintMat, 0, 1.24, 0, 4.45, 1.44, 1.92));
        for (const rx of [-1.6, -0.8, 0, 0.8, 1.6]) {
          makeMesh(contHost, 'box', darkMat, rx, 1.24, 0.97, 0.14, 1.38, 0.05);
          makeMesh(contHost, 'box', darkMat, rx, 1.24, -0.97, 0.14, 1.38, 0.05);
        }
        makeMesh(contHost, 'box', getMat(yellow, 0.2), 0, 0.58, 0, 4.52, 0.14, 1.98);
        if (stage === 3) {
          makeMesh(layers[0], 'box', steelMat, -2.42, 0.48, 0, 0.45, 0.28, 0.56);
        }
      }
      return;
    }

    if (hallId === 'batteriewerk') {
      if (stage === 0) {
        makeMesh(piece, 'box', darkMat, 0, 0.16, 0, 3.6, 0.18, 1.75);
        makeMesh(layers[0], 'box', getMat(0x2d434c, 0.4, 0.35), -0.88, 0.48, 0, 1.52, 0.48, 1.45);
        makeMesh(layers[0], 'box', cyanMat, -0.88, 0.74, 0, 1.32, 0.06, 1.22);
        makeMesh(layers[1], 'box', getMat(0x2d434c, 0.4, 0.35), 0.88, 0.48, 0, 1.52, 0.48, 1.45);
        makeMesh(layers[1], 'box', cyanMat, 0.88, 0.74, 0, 1.32, 0.06, 1.22);
      } else if (stage === 1) {
        makeMesh(piece, 'box', steelMat, 0, 0.18, 0, 3.85, 0.20, 1.82);
        makeMesh(layers[0], 'box', alMat, 0, 0.36, 0, 3.55, 0.14, 1.62);
        makeMesh(layers[1], 'box', getMat(0x58c7e0, 0.25, 0.28), 0, 0.46, 0, 3.25, 0.06, 1.42);
      } else if (stage === 2) {
        makeMesh(piece, 'box', darkMat, 0, 0.44, 0, 4.0, 0.68, 1.84);
        for (const cx of [-1.2, -0.4, 0.4, 1.2]) {
          makeMesh(piece, 'box', cyanMat, cx, 0.82, 0, 0.56, 0.14, 1.48);
        }
        makeMesh(layers[0], 'box', getMat(orange, 0.3, 0.35), 0, 0.52, 0.94, 3.5, 0.14, 0.06);
      } else {
        makeMesh(piece, 'box', darkMat, 0, 0.48, 0, 4.1, 0.76, 1.88);
        for (const cx of [-1.25, -0.42, 0.42, 1.25]) {
          makeMesh(piece, 'box', cyanMat, cx, 0.90, 0, 0.58, 0.14, 1.52);
        }
        makeMesh(piece, 'box', getMat(orange, 0.3), 0, 0.52, 0.96, 3.7, 0.14, 0.06);
        makeMesh(layers[0], 'box', silverMat, 0, 1.06, 0.15, 1.25, 0.26, 0.88);
        makeMesh(layers[0], 'box', cyanMat, 0, 1.12, 0.61, 0.85, 0.12, 0.04);
      }
    }
  }

  function createHallTemplates(hallId) {
    const isVehicle = HALLS.some(h => h.id === hallId);
    const paintMat = paintMats.sage;
    const palLen = hallId === 'stadtbus' ? 6.35 : hallId === 'lkw' ? 5.95 : hallId === 'transporter' ? 5.25 : 4.65;
    const stages = [];

    for (let i = 0; i < 4; i++) {
      const pallet = new T.Group();
      buildPalletBase(pallet, palLen, hallId === 'lkw' || hallId === 'stadtbus' ? 2.38 : 2.18);
      const piece = grp(pallet, 0, 0.10);
      const layers = [grp(piece), grp(piece)];

      if (!isVehicle) {
        createIndustrialStage(hallId, i, piece, layers, paintMat);
      } else {
        // Real 1:1 Vehicle Hall Stages
        if (i === 0) {
          if (hallId === 'kompakt') {
            buildV8Engine(piece, layers, 0x627674);
          } else if (hallId === 'transporter') {
            // Ladder frame rails
            for (const z of [-0.68, 0.68]) makeMesh(piece, 'box', getMat(steel, 0.5), 0, 0.24, z, 4.4, 0.20, 0.18);
            for (const xx of [-1.8, 1.8]) makeMesh(piece, 'box', getMat(coal, 0.4), xx, 0.24, 0, 0.22, 0.18, 1.52);
            makeMesh(layers[0], 'box', getMat(orange, 0.3), 0, 0.26, 0, 0.28, 0.20, 1.54);
          } else if (hallId === 'elektro') {
            // Flat EV Skateboard platform + glowing cyan battery pack
            makeMesh(piece, 'box', getMat(steel, 0.5), 0, 0.16, 0, 4.15, 0.16, 1.74);
            makeMesh(layers[0], 'box', getMat(0x28363c, 0.45), 0, 0.30, 0, 3.15, 0.20, 1.48);
            makeMesh(layers[0], 'box', getMat(0x3ad6f2, 0.2, 0.2, 0x22b5dc), 0, 0.42, 0, 2.75, 0.05, 1.18);
          } else if (hallId === 'lkw') {
            // Massive steel semi-truck C-channel frame
            for (const z of [-0.76, 0.76]) makeMesh(piece, 'box', getMat(0x3f4948, 0.55), 0, 0.30, z, 5.2, 0.32, 0.22);
            for (const xx of [-2.1, -0.7, 0.7, 2.1]) makeMesh(piece, 'box', getMat(coal, 0.4), xx, 0.30, 0, 0.26, 0.26, 1.72);
          } else if (hallId === 'stadtbus') {
            // Low-floor bus deck & portal axles
            makeMesh(piece, 'box', getMat(steel, 0.45), 0, 0.18, 0, 5.65, 0.20, 2.02);
            for (const xx of [-1.85, 1.85]) {
              const ax = layers[xx < 0 ? 0 : 1];
              makeMesh(ax, 'cyl', getMat(al, 0.5), xx, 0.36, 0, 0.20, 2.08, 0.20, Math.PI / 2, 0, 0);
            }
          }
        } else {
          const chLen = hallId === 'stadtbus' ? 5.6 : hallId === 'lkw' ? 5.2 : hallId === 'transporter' ? 4.5 : 3.9;
          const axX = hallId === 'stadtbus' ? [-1.85, 1.85] : hallId === 'lkw' ? [-1.85, 1.45] : hallId === 'transporter' ? [-1.55, 1.55] : [-1.35, 1.35];
          const wr = hallId === 'lkw' ? 0.46 : hallId === 'stadtbus' ? 0.44 : hallId === 'transporter' ? 0.40 : 0.37;
          const halfW = hallId === 'lkw' || hallId === 'stadtbus' ? 1.06 : 0.92;

          makeMesh(piece, 'box', getMat(steel, 0.45), 0, 0.28, 0, chLen, 0.22, 0.82);
          for (const offset of [-0.56, 0.56]) makeMesh(piece, 'box', getMat(coal, 0.25), 0, 0.32, offset, chLen + 0.16, 0.16, 0.14);

          if (i === 1 && (hallId === 'transporter' || hallId === 'lkw')) {
            // Engine dropped into front chassis on station 2!
            const eng = grp(layers[0], -1.35, 0.36, 0);
            eng.scale.setScalar(0.68);
            buildV8Engine(eng, [grp(eng), grp(eng)], 0x993e2e);
          } else if (i === 1 && hallId === 'stadtbus') {
            makeMesh(layers[0], 'box', getMat(0xdce2de, 0.3), -0.95, 0.72, 0, 1.55, 0.34, 1.45);
            makeMesh(layers[1], 'box', getMat(0xdce2de, 0.3), 0.95, 0.72, 0, 1.55, 0.34, 1.45);
          }

          for (const xx of axX) {
            const axle = (i === 1 && (hallId === 'kompakt' || hallId === 'elektro')) ? layers[xx < 0 ? 0 : 1] : piece;
            makeMesh(axle, 'cyl', getMat(al, 0.5), xx, 0.38, 0, 0.18, halfW * 2, 0.18, Math.PI / 2, 0, 0);
            for (const side of [-1, 1]) {
              makeMesh(axle, 'cyl', getMat(al, 0.5), xx, 0.38, side * (halfW - 0.12), 0.46, 0.11, 0.46, Math.PI / 2, 0, 0);
              if (i === 3) buildWheelMesh(layers[xx < 0 ? 0 : 1], xx, side * (halfW + 0.04), wr, hallId === 'lkw' ? 0.34 : 0.28);
            }
          }
          if (hallId === 'lkw') {
            makeMesh(piece, 'cyl', getMat(al, 0.5), 0.55, 0.38, 0, 0.18, halfW * 2, 0.18, Math.PI / 2, 0, 0);
            if (i === 3) {
              for (const side of [-1, 1]) buildWheelMesh(layers[1], 0.55, side * (halfW + 0.04), wr, 0.34);
            }
          }
          if (i >= 2) buildVehicleBody(i === 2 ? layers[0] : piece, hallId, paintMat);
        }
      }
      stages.push({ pallet, piece });
    }
    return stages;
  }

  const hallTemplates = Object.fromEntries(ALL_HALLS.map(h => [h.id, createHallTemplates(h.id)]));

  function buildDragPart(partType, hallId, paintId) {
    const g = new T.Group();
    const paintMat = paintMats[paintId] || paintMats.sage;
    const alMat = getMat(al, 0.55, 0.32);
    const steelMat = getMat(steel, 0.5, 0.35);
    const silverMat = getMat(silver, 0.78, 0.22);
    const darkMat = getMat(coal, 0.3, 0.55);
    const cyanMat = getMat(0x3ad6f2, 0.2, 0.2, 0x22b5dc);

    switch (partType) {
      case 'axle':
        makeMesh(g, 'cyl', alMat, 0, 0, 0, 0.18, 1.95, 0.18, Math.PI / 2);
        for (const z of [-0.82, 0.82]) makeMesh(g, 'cyl', steelMat, 0, 0, z, 0.44, 0.16, 0.44, Math.PI / 2);
        break;
      case 'wheel':
        buildWheelMesh(g, 0, 0, hallId === 'lkw' ? 0.45 : 0.38, 0.30);
        break;
      case 'body':
        buildVehicleBody(g, hallId, paintMat);
        g.scale.setScalar(0.88);
        break;
      case 'engine':
        buildV8Engine(g, [grp(g), grp(g)], 0x993e2e);
        g.scale.setScalar(0.58);
        break;
      case 'emotor':
        makeMesh(g, 'cyl', alMat, 0, 0, 0, 0.52, 0.88, 0.52, 0, 0, Math.PI / 2);
        makeMesh(g, 'box', getMat(orange, 0.3), 0, 0.28, 0, 0.52, 0.18, 0.42);
        break;
      case 'door':
        tagPaint(makeMesh(g, 'box', paintMat, 0, 0, 0, 1.25, 1.35, 0.10));
        makeMesh(g, 'box', getMat(0x324b50, 0.3, 0.15), 0, 0.34, 0, 1.05, 0.52, 0.12);
        break;
      case 'spoiler':
        makeMesh(g, 'box', darkMat, 0, 0.14, 0, 0.36, 0.08, 1.82);
        for (const z of [-0.55, 0.55]) makeMesh(g, 'box', darkMat, 0, -0.04, z, 0.10, 0.32, 0.08);
        break;
      case 'exhaust':
        makeMesh(g, 'cyl', silverMat, 0, 0, 0, 0.16, 1.65, 0.16);
        break;
      case 'battery':
        makeMesh(g, 'box', darkMat, 0, 0, 0, 1.45, 0.38, 1.12);
        makeMesh(g, 'box', cyanMat, 0, 0.21, 0, 1.22, 0.06, 0.88);
        break;
      case 'solar':
        makeMesh(g, 'box', silverMat, 0, 0, 0, 1.58, 0.08, 1.38);
        makeMesh(g, 'box', getMat(0x1f4b75, 0.6, 0.18), 0, 0.05, 0, 1.46, 0.04, 1.26);
        break;
      case 'coil':
        makeMesh(g, 'cyl', getMat(0xc46d3b, 0.72, 0.28), 0, 0, 0, 0.84, 0.92, 0.84);
        break;
      case 'nacelle':
        tagPaint(makeMesh(g, 'box', paintMat, 0, 0, 0, 2.4, 0.88, 1.28));
        makeMesh(g, 'cyl', silverMat, -1.32, 0, 0, 0.76, 0.44, 0.76, 0, 0, Math.PI / 2);
        break;
      case 'billet':
        makeMesh(g, 'box', getMat(0xff6b26, 0.25, 0.35, 0xd94810), 0, 0, 0, 2.2, 0.34, 0.92);
        break;
      case 'steel_sheet':
        makeMesh(g, 'box', silverMat, 0, 0, 0, 2.6, 0.12, 1.45);
        break;
      case 'paint_can':
        makeMesh(g, 'cyl', paintMat, 0, 0, 0, 0.46, 0.62, 0.46);
        makeMesh(g, 'cyl', silverMat, 0, 0.33, 0, 0.48, 0.06, 0.48);
        break;
      case 'stripe':
        makeMesh(g, 'box', getMat(0xf5f2e6, 0.2, 0.2), 0, 0, 0, 2.6, 0.05, 0.44);
        break;
      case 'chrome_trim':
        makeMesh(g, 'box', silverMat, 0, 0, 0, 2.6, 0.08, 0.12);
        break;
      case 'wall':
        makeMesh(g, 'box', getMat(0xebe5d7, 0.05, 0.8), 0, 0, 0, 1.75, 1.18, 0.22);
        break;
      case 'window':
        makeMesh(g, 'box', getMat(0x88623d, 0.05, 0.8), 0, 0, 0, 1.48, 0.72, 0.12);
        makeMesh(g, 'box', getMat(0xffe7ab, 0.15, 0.2, 0xe5b357), 0, 0, 0.02, 1.32, 0.56, 0.12);
        break;
      case 'roof':
        makeMesh(g, 'box', getMat(0x8e4b35, 0.1, 0.75), 0, 0, 0, 3.2, 0.28, 1.75);
        makeMesh(g, 'box', getMat(0x1f4b75, 0.6, 0.2), 0, 0.17, 0, 2.1, 0.06, 1.05);
        break;
      case 'pcb':
        makeMesh(g, 'box', getMat(0x1f6246, 0.3, 0.4), 0, 0, 0, 1.15, 0.12, 0.95);
        makeMesh(g, 'box', darkMat, 0, 0.12, 0, 0.55, 0.14, 0.55);
        break;
      case 'lidar':
        makeMesh(g, 'cyl', darkMat, 0, 0, 0, 0.66, 0.58, 0.66);
        makeMesh(g, 'cyl', cyanMat, 0, 0.08, 0, 0.70, 0.16, 0.70);
        break;
      case 'rack':
        tagPaint(makeMesh(g, 'box', paintMat, 0, 0, 0, 2.2, 0.95, 1.25));
        makeMesh(g, 'box', cyanMat, -0.35, 0.1, 0.64, 1.1, 0.42, 0.04);
        break;
      case 'bogie':
        makeMesh(g, 'cyl', steelMat, 0, 0, 0, 0.18, 1.86, 0.18, Math.PI / 2);
        for (const s of [-1, 1]) buildRailWheelMesh(g, 0, s * 0.88, 0.38);
        break;
      case 'container':
        tagPaint(makeMesh(g, 'box', paintMat, 0, 0, 0, 3.4, 1.28, 1.62));
        makeMesh(g, 'box', getMat(yellow, 0.2), 0, -0.58, 0, 3.45, 0.12, 1.66);
        break;
      case 'coupler':
        makeMesh(g, 'box', steelMat, 0, 0, 0, 0.62, 0.32, 0.52);
        makeMesh(g, 'cyl', darkMat, -0.32, 0, 0, 0.28, 0.28, 0.28, 0, 0, Math.PI / 2);
        break;
      case 'cooling_plate':
        makeMesh(g, 'box', alMat, 0, 0, 0, 2.95, 0.14, 1.45);
        makeMesh(g, 'box', cyanMat, 0, 0.08, 0, 2.55, 0.04, 1.15);
        break;
      case 'bms':
        makeMesh(g, 'box', silverMat, 0, 0, 0, 1.15, 0.26, 0.82);
        makeMesh(g, 'box', cyanMat, 0, 0.04, 0.42, 0.78, 0.10, 0.04);
        break;
      default: // 'beam' / generic structural module
        makeMesh(g, 'box', steelMat, 0, 0, 0, 1.85, 0.24, 0.44);
        makeMesh(g, 'box', getMat(orange, 0.3), 0, 0.14, 0, 1.65, 0.06, 0.28);
        break;
    }
    return g;
  }

  function applyPaint(obj, paintId) {
    const mat = paintMats[paintId] || paintMats.sage;
    obj.traverse(c => {
      if (c.isMesh && c.userData.paintable) c.material = mat;
    });
  }

  function positionRodMesh(mesh, ax, ay, az, bx, by, bz) {
    _a3.set(ax, ay, az);
    _b3.set(bx, by, bz);
    _d3.subVectors(_b3, _a3);
    const len = _d3.length();
    if (len < 0.001) {
      mesh.visible = false;
      return;
    }
    mesh.visible = true;
    mesh.position.copy(_a3).addScaledVector(_d3, 0.5);
    mesh.scale.set(0.055, len, 0.055);
    _q3.setFromUnitVectors(_up, _d3.divideScalar(len));
    mesh.quaternion.copy(_q3);
  }

  let currentHallId = null;
  const partCache = new Map();
  const exitCache = new Map();

  function clearPartCaches() {
    for (const o of partCache.values()) hallRoot.remove(o.g);
    partCache.clear();
    for (const o of exitCache.values()) hallRoot.remove(o.g);
    exitCache.clear();
  }

  function syncHallAssets(hallDef) {
    if (currentHallId === hallDef.id) return;
    currentHallId = hallDef.id;
    clearPartCaches();

    // Apply per-hall interior atmosphere & accent stripe!
    const theme = HALL_THEMES[hallDef.interiorTheme] || HALL_THEMES.classic;
    hallFloorMat.color.setHex(theme.floor);
    hallWallMat.color.setHex(theme.wall);
    hallDadoMat.color.setHex(theme.dado);
    hallAccentMat.color.setHex(hallDef.accent);
    if (viewMode === 'hall') {
      scene.background.setHex(theme.bg);
      scene.fog.color.setHex(theme.fog);
      sun.color.setHex(theme.sun);
    }

    // Update Hall Header & Station Signs
    hallHeaderSign.material.map.dispose();
    hallHeaderSign.material.map = makeSignTexture(
      hallDef.name.toUpperCase(),
      'TAKTWERK KONZERN · ' + hallDef.vehicle.toUpperCase(),
      7.6, 1.15, '#1b2622', '#fff4de', '#' + hallDef.accent.toString(16).padStart(6, '0')
    );
    hallHeaderSign.material.needsUpdate = true;

    hallDef.specs.forEach((sp, i) => {
      stationSigns[i].material.map.dispose();
      stationSigns[i].material.map = makeSignTexture('0' + (i + 1), sp.name.toUpperCase(), 2.15, 0.96);
      stationSigns[i].material.needsUpdate = true;
    });

    // Rebuild per-op 3D target markers, installed wire cables, and per-op bespoke drag models!
    targetPool.clear();
    targetGroups = hallDef.specs.map((d, i) => d.ops.map(o => {
      const g = grp(targetPool, i * SPAN + o.point[0], o.point[1], o.point[2]);
      if (o.kind === 'bolt') {
        makeMesh(g, 'cyl', getMat(coal, 0.25), 0, -0.035, 0, 0.22, 0.055, 0.22);
        makeMesh(g, 'bolt', getMat(0xcf9d51, 0.65, 0.3), 0, 0.035, 0, 0.185, 0.11, 0.185);
        makeMesh(g, 'box', getMat(coal), 0, 0.092, 0, 0.10, 0.01, 0.028);
      } else if (o.kind === 'weld') {
        makeMesh(g, 'cyl', getMat(0xd58552, 0.35, 0.38, 0x803d14), 0, 0, 0, 0.13, 0.075, 0.13, Math.PI / 2);
      } else if (o.kind === 'press') {
        makeMesh(g, 'box', getMat(0xe4a743, 0.4, 0.35, 0x995812), 0, 0.02, 0, 0.42, 0.05, 0.42);
      } else if (o.kind === 'spray') {
        makeMesh(g, 'box', getMat(o.color || hallDef.accent, 0.3, 0.3, 0, 0.65), 0, 0, 0.04, 0.56, 0.34, 0.05);
      } else if (o.kind === 'wire') {
        // Destination connector socket
        makeMesh(g, 'cyl', getMat(o.color || orange, 0.3, 0.35, o.color || orange), 0, 0, 0, 0.15, 0.12, 0.15, Math.PI / 2);
      }
      g.visible = false;
      return g;
    }));

    wireCables = hallDef.specs.map((d, i) => d.ops.map(o => {
      if (o.kind !== 'wire') return null;
      const cable = makeMesh(targetPool, 'cyl', getMat(o.color || orange, 0.25, 0.4), 0, 0, 0, 0.055, 1, 0.055);
      positionRodMesh(
        cable,
        i * SPAN + o.from[0], o.from[1], o.from[2],
        i * SPAN + o.point[0], o.point[1], o.point[2]
      );
      cable.visible = false;
      return cable;
    }));

    dragModels = hallDef.specs.map(d => d.ops.map(o => {
      if (o.kind !== 'fit') return null;
      const g = buildDragPart(o.part, hallDef.id, hallDef.defaultPaint);
      targetPool.add(g);
      g.visible = false;
      return g;
    }));
  }

  // =========================================================================
  // 2. UPGRADED 3D INDUSTRIAL CITY CAMPUS (Mode: 'city')
  // =========================================================================
  const cityRoot = grp(scene);
  cityRoot.visible = false;
  const cb = createBatcher();

  // Expansive meadow terrain & rolling distant perimeter hills
  cb.box(cityRoot, 0x8ea386, 0, -0.35, 0, 480, 0.7, 480, 0, 0, 0, 0, 0.95);
  const hills = [
    [-125, -85, 78, 12, 54], [35, -108, 110, 16, 62], [140, -72, 84, 14, 58],
    [-145, 22, 66, 11, 74], [148, 24, 72, 13, 68]
  ];
  for (const [hx, hz, hw, hh, hd] of hills) {
    cb.box(cityRoot, 0x7d9478, hx, hh * 0.42, hz, hw, hh, hd, 0, 0.12, 0, 0, 0.96);
    cb.box(cityRoot, 0x71896d, hx + 6, hh * 0.78, hz - 4, hw * 0.62, hh * 0.65, hd * 0.62, 0, -0.1, 0, 0, 0.96);
  }

  // Concrete industrial campus plate
  cb.box(cityRoot, 0xadb3ab, 0, 0.02, -4, 128, 0.08, 90, 0, 0, 0, 0, 0.92);

  // River/canal along south side + quay walls + bridge
  cb.box(cityRoot, 0x427486, 0, -0.02, 56, 380, 0.14, 17, 0, 0, 0, 0.28, 0.16);
  cb.box(cityRoot, 0x7b857b, 0, 0.08, 47.0, 380, 0.28, 1.3);
  cb.box(cityRoot, 0x7b857b, 0, 0.08, 65.0, 380, 0.28, 1.3);
  cb.box(cityRoot, 0x48504f, 0, 0.18, 56, 10.2, 0.32, 21);
  for (const s of [-5.0, 5.0]) cb.box(cityRoot, silver, s, 0.72, 56, 0.30, 0.80, 21, 0, 0, 0, 0.45);

  // Campus Main Entrance Gate & Guardhouse at South Boulevard (z = 42)
  cb.box(cityRoot, coal, -6.5, 2.2, 42, 2.8, 3.8, 3.6);
  cb.box(cityRoot, 0x6cb8d2, -5.05, 2.3, 42, 0.14, 1.4, 2.4, 0, 0, 0, 0.3, 0.2);
  cb.box(cityRoot, steel, -5.5, 4.6, 42, 0.55, 9.2, 0.55, 0, 0, 0, 0.4);
  cb.box(cityRoot, steel, 5.5, 4.6, 42, 0.55, 9.2, 0.55, 0, 0, 0, 0.4);
  cb.box(cityRoot, coal, 0, 8.8, 42, 12.2, 1.4, 0.8);
  addSign(cityRoot, 'TAKTWERK KONZERN', 'INDUSTRIE-CAMPUS', 0, 8.8, 42.45, 11.4, 1.25, '#192420', '#fff4dc', '#e36a2c');

  // Central Corporate HQ Plaza & Showroom Roundabout (x = 0, z = 0)
  cb.cyl(cityRoot, 0x8d968d, 0, 0.10, 0, 8.8, 0.14);
  cb.cyl(cityRoot, 0x5c8566, 0, 0.20, 0, 5.8, 0.14);
  cb.box(cityRoot, 0xd8dfd8, 0, 1.15, 0, 1.8, 1.8, 1.8, 0, Math.PI / 4, 0, 0.35, 0.3);
  cb.box(cityRoot, orange, 0, 2.35, 0, 1.1, 1.1, 1.1, 0, 0, 0, 0.3, 0.35);
  // Corporate flagpoles near gate
  for (const fx of [-9.5, 9.5]) {
    cb.cyl(cityRoot, silver, fx, 4.2, 36.5, 0.14, 8.4, 0, 0, 0.65);
    cb.box(cityRoot, orange, fx + 0.95, 7.6, 36.5, 1.8, 0.95, 0.06);
  }

  // Delivery Parking Lot (Auslieferungsplatz, east of main gate: x = 22..48, z = 31..41)
  cb.box(cityRoot, 0x4b5352, 35, 0.07, 36, 26, 0.04, 11.5, 0, 0, 0, 0, 0.9);
  for (let px = 24; px <= 46; px += 3.1) {
    cb.box(cityRoot, 0xede6cf, px, 0.10, 33.4, 0.10, 0.015, 3.8);
    cb.box(cityRoot, 0xede6cf, px, 0.10, 38.6, 0.10, 0.015, 3.8);
  }
  addSign(cityRoot, 'AUSLIEFERUNG', 'FERTIGFAHRZEUGE', 35, 2.3, 30.2, 8.2, 1.4, '#1b2622', '#fff4dc', '#3ba85f');

  // Multi-lane industrial road grid connecting all 12 plots
  const roadColor = 0x3b4342;
  for (const z of [0, 28, -24]) {
    cb.box(cityRoot, roadColor, 0, 0.075, z, 120, 0.04, 6.2, 0, 0, 0, 0, 0.88);
    for (let x = -54; x <= 54; x += 5) cb.box(cityRoot, 0xede6cf, x, 0.10, z, 2.2, 0.015, 0.16);
  }
  for (const x of [-56, -11, 11, 56]) {
    cb.box(cityRoot, roadColor, x, 0.072, 2, 6.2, 0.04, 58, 0, 0, 0, 0, 0.88);
    for (let z = -22; z <= 26; z += 5) cb.box(cityRoot, 0xede6cf, x, 0.098, z, 0.16, 0.015, 2.2);
  }
  cb.box(cityRoot, roadColor, 0, 0.075, 38, 6.8, 0.04, 20);

  // Northern railway corridor
  cb.box(cityRoot, 0x6f685e, 0, 0.08, -48, 340, 0.12, 5.2);
  for (const z of [-49.1, -46.9]) cb.box(cityRoot, silver, 0, 0.18, z, 340, 0.09, 0.14, 0, 0, 0, 0.65);
  for (let x = -150; x <= 150; x += 1.6) cb.box(cityRoot, 0x4b3c31, x, 0.13, -48, 0.26, 0.07, 3.0);

  // Perimeter trees
  for (let i = 0; i < 72; i++) {
    const ang = (i / 72) * Math.PI * 2;
    const rad = 78 + (i % 5) * 9;
    const tx = Math.cos(ang) * rad * 1.25;
    const tz = Math.sin(ang) * rad * 0.92;
    if (Math.abs(tx) < 12 && tz > 30) continue;
    if (tz > 44 && tz < 67) continue;
    if (tz < -43 && tz > -53) continue;
    const sc = 0.85 + (i % 4) * 0.24;
    cb.cyl(cityRoot, 0x664d3b, tx, 1.3 * sc, tz, 0.55 * sc, 2.6 * sc, 0, 0, 0);
    cb.cone(cityRoot, 0x4c6e55, tx, 3.8 * sc, tz, 3.1 * sc, 3.6 * sc);
    cb.cone(cityRoot, 0x5c7f62, tx, 5.2 * sc, tz, 2.3 * sc, 2.8 * sc);
  }
  // Streetlights along main boulevard
  for (let x = -48; x <= 48; x += 16) {
    cb.cyl(cityRoot, coal, x, 2.6, 3.6, 0.16, 5.2);
    cb.box(cityRoot, 0xfff3c4, x, 5.2, 2.9, 0.45, 0.14, 1.1, 0, 0, 0, 0, 0.3, 0xffe49a);
  }

  cb.flush();

  // Elevated Supply-Chain Pipe/Conveyor Bridges (appear when linked plants are built!)
  function createSupplyBridge(x1, z1, x2, z2, accentColor) {
    const g = grp(cityRoot);
    const mx = (x1 + x2) * 0.5;
    const mz = (z1 + z2) * 0.5;
    const len = Math.hypot(x2 - x1, z2 - z1);
    const ang = Math.atan2(x2 - x1, z2 - z1);
    const span = grp(g, mx, 5.2, mz);
    span.rotation.y = ang;
    makeMesh(span, 'box', getMat(steel, 0.5), 0, 0, 0, 1.4, 1.1, len);
    makeMesh(span, 'box', getMat(accentColor, 0.3), 0, 0.62, 0, 1.5, 0.16, len);
    for (const s of [-0.35, 0.35]) {
      makeMesh(span, 'box', getMat(coal, 0.3), 0, -2.6, len * s, 0.5, 5.2, 0.5);
    }
    g.visible = false;
    return g;
  }
  const bridgePressToW1 = createSupplyBridge(-35, 14, -30, 14, 0xc85c32);
  const bridgeBattToW2 = createSupplyBridge(35, 14, 30, 14, 0x2e88a6);
  const bridgePowerToW3 = createSupplyBridge(-35, -14, -30, -14, 0xe4a743);

  // Delivery Parking Lot Cars (visually fills up to 16 cars as vehicles ship!)
  const lotCars = [];
  for (let k = 0; k < 16; k++) {
    const row = Math.floor(k / 8);
    const col = k % 8;
    const g = grp(cityRoot, 25.5 + col * 3.1, 0.12, row === 0 ? 33.4 : 38.6);
    g.rotation.y = Math.PI / 2;
    const body = makeMesh(g, 'box', paintMats.sage, 0, 0.42, 0, 2.4, 0.58, 1.25);
    makeMesh(g, 'box', getMat(0x3a5256, 0.25, 0.2), 0.1, 0.84, 0, 1.35, 0.42, 1.08);
    g.visible = false;
    lotCars.push({ g, body });
  }

  // Animated Cargo Barge on South Canal
  const barge = grp(cityRoot, -95, 0.16, 56);
  makeMesh(barge, 'box', getMat(0x3c4b4e, 0.4), 0, 0.45, 0, 16.5, 1.1, 4.4);
  makeMesh(barge, 'box', getMat(0xe5e6dc, 0.1), -6.5, 1.55, 0, 2.6, 1.6, 3.4);
  const bargeCols = [0xc84b3c, 0x3e6f98, 0xe2aa3b, 0x4b7f66];
  for (let c = 0; c < 4; c++) {
    makeMesh(barge, 'box', getMat(bargeCols[c], 0.25), -2.2 + c * 2.7, 1.45, 0, 2.4, 1.3, 3.2);
  }

  // Animated City Props: Wind Turbines, Freight Train, Plots & Traffic
  const windRotors = [];
  const cityPlots = new Map();
  const plotHitboxes = [];

  const selectFrame = grp(cityRoot);
  selectFrame.visible = false;
  const selMat = new T.MeshStandardMaterial({ color: 0xff813e, emissive: 0xff6a1a, emissiveIntensity: 0.7, roughness: 0.3 });
  for (const z of [-8.8, 8.8]) makeMesh(selectFrame, 'box', selMat, 0, 0.22, z, 18.2, 0.22, 0.42);
  for (const x of [-9.0, 9.0]) makeMesh(selectFrame, 'box', selMat, x, 0.22, 0, 0.42, 0.22, 17.8);

  function createPlotPad(title, sub, accentHex) {
    const pad = new T.Group();
    makeMesh(pad, 'box', getMat(0x9ea59d, 0, 0.92), 0, 0.09, 0, 17.2, 0.12, 16.4);
    makeMesh(pad, 'box', getMat(0x889189, 0, 0.9), 0, 0.16, 0, 15.6, 0.04, 14.8);
    for (const sx of [-7.8, 7.8]) {
      for (const sz of [-7.4, 7.4]) {
        makeMesh(pad, 'cyl', getMat(orange, 0.2), sx, 0.85, sz, 0.35, 1.5, 0.35);
      }
    }
    const board = addSign(pad, title, sub, 0, 2.6, 0, 10.5, 2.6, '#1c2622', '#f5f4ea', accentHex);
    board.rotation.x = -0.35;
    return pad;
  }

  function addRoofStatusBar(g, y = 9.6, z = 5.2) {
    const mat = new T.MeshStandardMaterial({ color: 0xe4a743, emissive: 0xe4a743, emissiveIntensity: 0.55, roughness: 0.3 });
    const bar = makeMesh(g, 'box', mat, 0, y, z, 8.4, 0.28, 0.28);
    return mat;
  }

  function buildCityHallMesh(def) {
    const g = new T.Group();
    makeMesh(g, 'box', getMat(0x879088, 0, 0.9), 0, 0.12, 0, 17.6, 0.22, 16.6);
    makeMesh(g, 'box', getMat(0xd6d7cb, 0.05, 0.78), 0, 3.1, -0.8, 15.4, 5.8, 12.2);
    makeMesh(g, 'box', getMat(def.accent, 0.2, 0.45), 0, 5.4, 5.36, 15.5, 0.65, 0.14);
    for (let k = -2; k <= 2; k++) {
      makeMesh(g, 'box', getMat(steel, 0.4, 0.45), k * 2.9, 6.65, -0.8, 2.4, 1.2, 11.8, 0, 0, 0.24);
      makeMesh(g, 'box', getMat(0xd8eef2, 0.15, 0.2, 0x99d0e0), k * 2.9 + 0.9, 6.72, -0.8, 0.32, 0.8, 11.4);
    }
    for (const dx of [-4.2, 0, 4.2]) {
      makeMesh(g, 'box', getMat(coal, 0.3), dx, 1.8, 5.35, 2.6, 3.2, 0.18);
      makeMesh(g, 'box', getMat(yellow, 0.1), dx, 3.5, 5.42, 2.8, 0.18, 0.12);
    }
    for (const vx of [-5, 5]) makeMesh(g, 'cyl', getMat(al, 0.45), vx, 7.6, -4.5, 0.95, 2.4, 0.95);
    const roofSign = addSign(g, def.code + ' · ' + def.short.toUpperCase(), 'FAHRZEUGWERK', 0, 8.2, 5.2, 11.5, 2.2, '#18231f', '#fff4dc', '#' + def.accent.toString(16).padStart(6, '0'));
    roofSign.rotation.x = -0.22;
    const statusMat = addRoofStatusBar(g, 9.5, 5.1);
    return { g, statusMat };
  }

  function buildCitySupportMesh(def) {
    const g = new T.Group();
    makeMesh(g, 'box', getMat(0x8a928a, 0, 0.9), 0, 0.12, 0, 17.6, 0.22, 16.6);
    const id = def.id;

    if (id === 'kraftwerk') {
      makeMesh(g, 'box', getMat(0xc8cdc2, 0.1, 0.75), -4.2, 2.4, -2.5, 6.8, 4.4, 6.2);
      makeMesh(g, 'box', getMat(yellow, 0.2), -4.2, 4.3, 0.65, 6.9, 0.45, 0.12);
      for (let r = 0; r < 3; r++) {
        for (let c = 0; c < 3; c++) {
          makeMesh(g, 'box', getMat(0x24496e, 0.55, 0.22), -5.2 + c * 3.0, 0.9, 2.6 + r * 2.1, 2.5, 0.12, 1.55, 0.38, 0, 0);
        }
      }
      for (const [tx, tz] of [[4.2, -3.5], [5.4, 3.2]]) {
        makeMesh(g, 'cyl', getMat(0xeef1ec, 0.2, 0.45), tx, 6.4, tz, 0.62, 12.6, 0.62);
        makeMesh(g, 'box', getMat(0xd5dcd7, 0.3), tx, 12.7, tz + 0.3, 0.9, 0.9, 1.7);
        const hub = grp(g, tx, 12.7, tz + 1.25);
        for (let b = 0; b < 3; b++) {
          const blade = grp(hub);
          blade.rotation.z = (b * Math.PI * 2) / 3;
          makeMesh(blade, 'box', getMat(0xf5f6f0, 0.15, 0.35), 0, 2.2, 0, 0.32, 4.4, 0.09);
        }
        windRotors.push(hub);
      }
    } else if (id === 'presswerk') {
      makeMesh(g, 'box', getMat(0x4a5554, 0.45, 0.55), -1, 3.6, -1.2, 13.6, 7.0, 10.6);
      makeMesh(g, 'box', getMat(orange, 0.2), -1, 6.7, 4.15, 13.7, 0.5, 0.14);
      makeMesh(g, 'box', getMat(0xff7b2c, 0.1, 0.3, 0xff5a12), -3.5, 1.8, 4.16, 3.6, 2.2, 0.15);
      for (const sx of [4.8, 6.8]) {
        makeMesh(g, 'cyl', getMat(0x3a4242, 0.45), sx, 6.2, -4.4, 1.35, 12.2, 1.35);
        makeMesh(g, 'cyl', getMat(orange, 0.1), sx, 10.5, -4.4, 1.4, 1.1, 1.4);
      }
      for (let k = 0; k < 4; k++) {
        makeMesh(g, 'cyl', getMat(silver, 0.72, 0.28), -4.5 + k * 2.2, 1.0, 6.0, 1.4, 1.4, 1.4, 0, 0, Math.PI / 2);
      }
    } else if (id === 'lackiererei') {
      makeMesh(g, 'box', getMat(0xf0f1ea, 0.1, 0.55), 0, 3.0, -0.6, 14.6, 5.6, 11.4);
      const stripeCols = [0x73908d, 0xe2aa3b, 0xc84b3c, 0x3e6f98];
      stripeCols.forEach((sc, idx) => {
        makeMesh(g, 'box', getMat(sc, 0.35, 0.3), -4.5 + idx * 3.0, 4.8, 5.16, 2.7, 0.9, 0.14);
      });
      for (const sx of [-4.2, 0, 4.2]) {
        makeMesh(g, 'cyl', getMat(al, 0.5, 0.35), sx, 6.9, -2.5, 1.9, 2.4, 1.9);
      }
    } else if (id === 'batteriewerk') {
      makeMesh(g, 'box', getMat(0x2c3b42, 0.4, 0.4), 0, 3.5, -0.5, 15.2, 6.6, 11.8);
      makeMesh(g, 'box', getMat(0x6bbcd4, 0.3, 0.2), 0, 3.5, 5.45, 13.4, 3.6, 0.14);
      makeMesh(g, 'box', getMat(0x3ad6f2, 0.2, 0.2, 0x22b5dc), 0, 6.6, 5.46, 15.3, 0.36, 0.16);
      for (let k = -2; k <= 2; k++) {
        makeMesh(g, 'box', getMat(silver, 0.5), k * 2.8, 7.4, -1.5, 1.8, 1.2, 6.2);
      }
    } else if (id === 'logistik') {
      makeMesh(g, 'box', getMat(0x637178, 0.35), -3.8, 2.6, 1.4, 8.2, 4.8, 8.6);
      for (const sx of [2.0, 6.8]) {
        makeMesh(g, 'box', getMat(yellow, 0.25), sx, 4.4, -2.5, 0.55, 8.4, 0.55);
        makeMesh(g, 'box', getMat(yellow, 0.25), sx, 4.4, 4.5, 0.55, 8.4, 0.55);
      }
      makeMesh(g, 'box', getMat(orange, 0.25), 4.4, 8.4, 1.0, 5.6, 0.75, 8.2);
      const cCols = [0xc84b3c, 0x3e6f98, 0xe2aa3b, 0x4b7f66];
      for (let k = 0; k < 4; k++) {
        makeMesh(g, 'box', getMat(cCols[k], 0.2), 4.4, 1.05 + (k % 2) * 1.8, -1.0 + Math.floor(k / 2) * 3.4, 2.2, 1.75, 2.8);
      }
    } else if (id === 'akademie') {
      makeMesh(g, 'box', getMat(0xe5e6dc, 0.1, 0.65), 0, 2.2, 0, 14.2, 4.2, 10.6);
      makeMesh(g, 'box', getMat(0x3a6478, 0.3, 0.22), 0, 2.3, 5.36, 10.8, 2.4, 0.15);
      makeMesh(g, 'box', getMat(0xd4d9d1, 0.1, 0.6), -2.2, 5.6, -1.2, 8.6, 3.2, 7.2);
      makeMesh(g, 'cyl', getMat(silver, 0.6), 4.2, 6.0, -2.2, 0.22, 3.6, 0.22);
      makeMesh(g, 'cone', getMat(0xf2f4ee, 0.2), 4.2, 7.8, -2.2, 2.4, 0.9);
    } else if (id === 'wohnviertel') {
      const blocks = [
        [-4.5, -3.2, 5.6, 5.4, 5.2, 0xe7dfd1],
        [4.2, -3.0, 5.6, 6.8, 5.2, 0xd7cbb8],
        [-4.4, 3.8, 5.4, 4.6, 4.8, 0xd8dfd3],
        [4.3, 3.8, 5.6, 5.8, 4.8, 0xe4d5c3]
      ];
      blocks.forEach(([bx, bz, bw, bh, bd, col], idx) => {
        const blk = grp(g, bx, 0, bz);
        blk.userData.minLv = idx < 2 ? 1 : idx;
        makeMesh(blk, 'box', getMat(col, 0.05, 0.8), 0, bh * 0.5, 0, bw, bh, bd);
        makeMesh(blk, 'box', getMat(0x8c4e38, 0.1, 0.75), 0, bh + 0.25, 0, bw + 0.3, 0.5, bd + 0.3);
        for (let wy = 1.4; wy < bh - 0.5; wy += 1.6) {
          makeMesh(blk, 'box', getMat(0xffeab8, 0.1, 0.25, 0xe5b864), 0, wy, bd * 0.5 + 0.05, bw * 0.72, 0.65, 0.05);
        }
      });
      makeMesh(g, 'cyl', getMat(0x664d3b), 0, 1.1, 0.4, 0.45, 2.2, 0.45);
      makeMesh(g, 'cone', getMat(0x4c7854), 0, 3.1, 0.4, 2.8, 3.2);
    }

    const bSign = addSign(g, def.short.toUpperCase(), def.category.toUpperCase(), 0, 8.2, 6.6, 9.6, 2.0, '#18231f', '#fff4dc', '#' + def.accent.toString(16).padStart(6, '0'));
    bSign.rotation.x = -0.22;
    const statusMat = addRoofStatusBar(g, 9.4, 6.5);
    return { g, statusMat };
  }

  for (const h of HALLS) {
    const root = grp(cityRoot, h.plotPos[0], 0, h.plotPos[2]);
    const pad = createPlotPad(h.code + ' · ' + h.short.toUpperCase(), 'FAHRZEUGWERK', '#' + h.accent.toString(16).padStart(6, '0'));
    const { g: built, statusMat } = buildCityHallMesh(h);
    root.add(pad, built);
    const hit = new T.Mesh(geos.box, new T.MeshBasicMaterial({ visible: false }));
    hit.position.set(0, 4.2, 0);
    hit.scale.set(17.6, 8.4, 16.6);
    hit.userData = { plotType: 'hall', plotId: h.id };
    root.add(hit);
    plotHitboxes.push(hit);
    cityPlots.set('hall:' + h.id, { type: 'hall', id: h.id, root, pad, built, statusMat, pos: h.plotPos });
  }

  for (const b of BUILDINGS) {
    const root = grp(cityRoot, b.plotPos[0], 0, b.plotPos[2]);
    const pad = createPlotPad(b.short.toUpperCase(), b.category.toUpperCase(), '#' + b.accent.toString(16).padStart(6, '0'));
    const { g: built, statusMat } = buildCitySupportMesh(b);
    root.add(pad, built);
    const hit = new T.Mesh(geos.box, new T.MeshBasicMaterial({ visible: false }));
    hit.position.set(0, 4.2, 0);
    hit.scale.set(17.6, 8.4, 16.6);
    hit.userData = { plotType: 'building', plotId: b.id };
    root.add(hit);
    plotHitboxes.push(hit);
    cityPlots.set('building:' + b.id, { type: 'building', id: b.id, root, pad, built, statusMat, pos: b.plotPos });
  }

  // Freight Train on Northern Railway
  const train = grp(cityRoot, -90, 0.25, -48);
  makeMesh(train, 'box', getMat(orange, 0.35), 0, 1.4, 0, 7.2, 2.4, 2.5);
  makeMesh(train, 'box', getMat(coal, 0.3), -2.4, 2.65, 0, 2.1, 0.6, 2.3);
  for (let w = 1; w <= 5; w++) {
    makeMesh(train, 'box', getMat(w % 2 ? 0x3e6f98 : 0x5c6e78, 0.3), -w * 8.4, 1.35, 0, 7.6, 2.2, 2.4);
  }
  train.visible = false;

  // Living City Road Traffic Loop
  const trafficWaypoints = [
    [-56, 28], [56, 28], [56, 0], [-11, 0], [-11, -24], [56, -24], [56, 28], [-56, 28], [-56, -24], [11, -24], [11, 0], [-56, 0]
  ];
  const trafficActors = [];
  for (let i = 0; i < 16; i++) {
    const g = grp(cityRoot, 0, 0.12, 0);
    const body = makeMesh(g, 'box', getMat(0x73908d, 0.38, 0.28), 0, 0.58, 0, 2.8, 0.72, 1.35);
    const cabin = makeMesh(g, 'box', getMat(0x3a5256, 0.25, 0.2), 0.1, 1.12, 0, 1.5, 0.48, 1.2);
    makeMesh(g, 'box', getMat(0xfff4c2, 0.1, 0.2, 0xffe296), -1.42, 0.55, 0, 0.06, 0.2, 1.05);
    g.visible = false;
    trafficActors.push({
      g, body, cabin,
      seg: i % (trafficWaypoints.length - 1),
      t: (i * 0.27) % 1,
      speed: 0.16 + (i % 4) * 0.035
    });
  }

  // ---- Konzernzentrale & Showroom Building on West Campus Plaza (-35, 0, 36) ----
  const hqExt = grp(cityRoot, -35, 0, 36);
  makeMesh(hqExt, 'box', getMat(0x88928a, 0, 0.9), 0, 0.12, 0, 22, 0.22, 14);
  makeMesh(hqExt, 'box', getMat(0xeef2ee, 0.08, 0.55), 0, 4.4, -0.8, 19.5, 8.4, 11.2);
  makeMesh(hqExt, 'box', getMat(0x4b879e, 0.35, 0.16, 0x1a3846), 0, 2.2, 4.86, 15.8, 3.8, 0.18);
  makeMesh(hqExt, 'box', getMat(0x4b879e, 0.35, 0.16), 0, 6.2, 4.86, 16.4, 2.6, 0.16);
  makeMesh(hqExt, 'box', getMat(orange, 0.25), 0, 8.65, 4.92, 19.6, 0.45, 0.25);
  addSign(hqExt, 'TAKTWERK HQ', 'KONZERNZENTRALE & SHOWROOM', 0, 9.8, 4.8, 13.5, 2.1, '#18231f', '#fff4dc', '#e36a2c');
  const hqHit = new T.Mesh(geos.box, new T.MeshBasicMaterial({ visible: false }));
  hqHit.position.set(0, 4.5, 0);
  hqHit.scale.set(20, 9, 13);
  hqHit.userData = { plotType: 'hq', plotId: 'hq' };
  hqExt.add(hqHit);
  plotHitboxes.push(hqHit);

  // ---- Proving Ground Test Track (East Campus: x = 70..124, z = -34..34) ----
  const trackGroup = grp(cityRoot);
  // Asphalt oval with straightaways & curves
  makeMesh(trackGroup, 'box', getMat(0x363d3d, 0, 0.88), 75, 0.06, 0, 11.5, 0.08, 64);
  makeMesh(trackGroup, 'box', getMat(0x363d3d, 0, 0.88), 119, 0.06, 0, 11.5, 0.08, 64);
  makeMesh(trackGroup, 'box', getMat(0x363d3d, 0, 0.88), 97, 0.06, -29, 54, 0.08, 11.5);
  makeMesh(trackGroup, 'box', getMat(0x363d3d, 0, 0.88), 97, 0.06, 29, 54, 0.08, 11.5);
  // Green infield & red/white FIA corner curbs
  makeMesh(trackGroup, 'box', getMat(0x698866, 0, 0.94), 97, 0.08, 0, 32, 0.08, 46);
  for (let k = -26; k <= 26; k += 4) {
    const col = Math.abs(k) % 8 === 0 ? 0xd9483b : 0xf2f0e6;
    makeMesh(trackGroup, 'box', getMat(col, 0.05), 80.9, 0.11, k, 0.6, 0.08, 2.6);
    makeMesh(trackGroup, 'box', getMat(col, 0.05), 113.1, 0.11, k, 0.6, 0.08, 2.6);
  }
  // Start/Finish Gantry Arch at (75, 0, 16)
  for (const sx of [68.8, 81.2]) makeMesh(trackGroup, 'box', getMat(coal, 0.35), sx, 3.0, 16, 0.6, 6.0, 0.6);
  makeMesh(trackGroup, 'box', getMat(coal, 0.3), 75, 5.8, 16, 13.2, 1.3, 0.7);
  addSign(trackGroup, 'TESTSTRECKE', 'PROBEFAHRT & ZERTIFIZIERUNG', 75, 5.8, 16.4, 12.2, 1.15, '#192420', '#fff4dc', '#46c774');
  // Slalom cones on East Straight (x = 119)
  for (let z = -18; z <= 18; z += 9) {
    makeMesh(trackGroup, 'cone', getMat(orange, 0.1), 119 + (z % 18 === 0 ? -1.4 : 1.4), 0.45, z, 0.55, 0.9, 0.55);
  }
  const trackHit = new T.Mesh(geos.box, new T.MeshBasicMaterial({ visible: false }));
  trackHit.position.set(75, 3, 16);
  trackHit.scale.set(14, 7, 14);
  trackHit.userData = { plotType: 'track', plotId: 'track' };
  trackGroup.add(trackHit);
  plotHitboxes.push(trackHit);

  // 8 Illuminated Test Track Checkpoint Gates
  const trackCheckpoints = [
    { x: 75,  z: 0,   ry: 0, label: 'Start-Sprint' },
    { x: 75,  z: -24, ry: 0, label: 'Nord-Kurve' },
    { x: 97,  z: -29, ry: Math.PI / 2, label: 'Nord-Gerade' },
    { x: 119, z: -18, ry: 0, label: 'Slalom-Einfahrt' },
    { x: 119, z: 0,   ry: 0, label: 'Highspeed-Slalom' },
    { x: 119, z: 22,  ry: 0, label: 'Süd-Kurve' },
    { x: 97,  z: 29,  ry: Math.PI / 2, label: 'Brems-Sektor' },
    { x: 75,  z: 16,  ry: 0, label: 'Ziel-Durchfahrt' }
  ];
  const cpMeshes = trackCheckpoints.map(cp => {
    const g = grp(trackGroup, cp.x, 0, cp.z);
    g.rotation.y = cp.ry;
    const mat = new T.MeshStandardMaterial({ color: 0x3ad674, emissive: 0x26b85c, emissiveIntensity: 0.75, transparent: true, opacity: 0.42, depthWrite: false });
    makeMesh(g, 'box', mat, 0, 2.2, 0, 10.6, 4.2, 0.35);
    g.visible = false;
    return { g, mat };
  });

  // ---- Physical Supply-Chain Delivery Trucks on Campus Roads ----
  const supplyRoutes = [
    { item: 'steel',   producer: 'presswerk',    color: 0xff6b26, pts: [[-44, 14], [-56, 14], [-56, 28], [-22, 28], [-22, 14], [-22, 28], [-56, 28], [-56, 14]] },
    { item: 'battery', producer: 'batteriewerk', color: 0x34d4f2, pts: [[44, 14], [56, 14], [56, 0], [22, 0], [22, 14], [22, 0], [56, 0], [56, 14]] },
    { item: 'paint',   producer: 'lackiererei',  color: 0xe49d35, pts: [[0, 14], [0, 28], [-22, 28], [22, 28], [0, 28]] },
    { item: 'chips',   producer: 'akademie',     color: 0x4ba6e0, pts: [[0, -14], [0, -24], [-22, -24], [22, -24], [0, -24]] }
  ];
  const supplyTrucks = supplyRoutes.map((rt, idx) => {
    const g = grp(cityRoot, rt.pts[0][0], 0.14, rt.pts[0][1]);
    makeMesh(g, 'box', getMat(0xeaece4, 0.25, 0.4), -1.65, 0.95, 0, 1.5, 1.5, 1.8);
    makeMesh(g, 'box', getMat(0x3a5256, 0.3, 0.2), -2.36, 1.18, 0, 0.12, 0.62, 1.58);
    makeMesh(g, 'box', getMat(coal, 0.3), 0.75, 0.48, 0, 3.6, 0.32, 1.86);
    // Visible glowing/colored cargo crates on flatbed!
    makeMesh(g, 'box', getMat(rt.color, 0.35, 0.35, rt.color), 0.75, 1.12, 0, 3.1, 1.05, 1.56);
    g.visible = false;
    return { g, rt, seg: 0, t: (idx * 0.22) % 1 };
  });

  // =========================================================================
  // 2B. FIRST-PERSON EXECUTIVE HQ & SHOWROOM INTERIOR (Mode: 'hq')
  // =========================================================================
  const hqRoot = grp(scene);
  hqRoot.visible = false;
  // Bright architectural terrazzo floor, ceiling & panoramic glass walls
  makeMesh(hqRoot, 'box', getMat(0xdcdad2, 0.1, 0.45), 0, -0.1, 0, 30, 0.2, 24);
  makeMesh(hqRoot, 'box', getMat(0xf0efe9, 0.05, 0.7), 0, 5.4, 0, 30, 0.2, 24);
  makeMesh(hqRoot, 'box', getMat(0xe5e6de, 0.05, 0.75), 0, 2.7, -11.8, 30, 5.4, 0.3);
  for (const sx of [-14.8, 14.8]) makeMesh(hqRoot, 'box', getMat(0xc5dce2, 0.25, 0.15, 0, 0.48), sx, 2.7, 0, 0.2, 5.4, 24);
  makeMesh(hqRoot, 'box', getMat(0xc5dce2, 0.25, 0.15, 0, 0.45), 0, 2.7, 11.8, 30, 5.4, 0.2);
  // Warm architectural lighting strips
  for (const lz of [-4.2, 3.2]) makeMesh(hqRoot, 'box', getMat(0xfffbe8, 0, 0.2, 0xfff3c8), 0, 5.25, lz, 20, 0.08, 0.45);
  addSign(hqRoot, 'TAKTWERK KONZERNZENTRALE', 'SHOWROOM & MODELL-ENTWICKLUNG', 0, 4.15, -11.55, 11.5, 1.35, '#192420', '#fff4dc', '#e36a2c');

  // 3 Illuminated Rotating Showroom Turntables
  const showroomTables = [-7.4, 0, 7.4].map((tx, idx) => {
    const base = grp(hqRoot, tx, 0, idx === 1 ? -4.2 : -3.4);
    makeMesh(base, 'cyl', getMat(0x283330, 0.35, 0.4), 0, 0.12, 0, 5.8, 0.24, 5.8);
    makeMesh(base, 'cyl', getMat(idx === 1 ? orange : 0x54c4dc, 0.2, 0.25, idx === 1 ? orange : 0x2a95b2), 0, 0.25, 0, 5.5, 0.04, 5.5);
    const spin = grp(base, 0, 0.28, 0);
    return { base, spin, builtKey: '' };
  });

  // Executive Boardroom & Configurator Terminal Desk (x = 0, z = 4.6)
  makeMesh(hqRoot, 'box', getMat(0x5d4634, 0.15, 0.55), 0, 0.78, 4.6, 4.8, 0.12, 1.75);
  for (const lx of [-2.1, 2.1]) makeMesh(hqRoot, 'box', getMat(coal, 0.4), lx, 0.39, 4.6, 0.18, 0.76, 1.45);
  makeMesh(hqRoot, 'box', getMat(coal, 0.3), -0.7, 1.18, 4.45, 1.35, 0.72, 0.08);
  makeMesh(hqRoot, 'box', getMat(coal, 0.3), 0.75, 1.18, 4.45, 1.35, 0.72, 0.08);
  const hqTermSign = addSign(hqRoot, 'KONZERN-TERMINAL', 'MODELL & FINANZEN [E]', 0, 1.18, 4.52, 2.75, 0.68, '#19322c', '#9ef0c0', '#e36a2c');
  hqTermSign.rotation.y = 0;

  // HQ Exit Door to Campus (x = 0, z = 11.4)
  makeMesh(hqRoot, 'box', getMat(0x265e41, 0.2), 0, 1.5, 11.55, 2.8, 3.0, 0.18);
  const hqExitSign = addSign(hqRoot, 'WERKSHOF', 'AUSGANG [E]', 0, 3.35, 11.42, 2.8, 0.62, '#1a3828', '#eafff0', '#3ad674');
  hqExitSign.rotation.y = Math.PI;

  // =========================================================================
  // 3. CAMERA, 5 INTERACTIVE MODES & PHYSICS
  // =========================================================================
  let viewMode = 'hall'; // 'hall' | 'city' | 'campus' | 'hq' | 'track'
  let yaw = 0;
  let pitch = 0;
  let joy = [0, 0];
  let walkPhase = 0;
  let bobAmount = 0;
  const keys = new Set();

  // Walkable Campus + Drivable E-Karren State
  const campusState = {
    x: 0, z: 34, yaw: 0, pitch: -0.04,
    inCart: false, speed: 0, steer: 0
  };

  // HQ Interior Walk State
  const hqState = { x: 0, z: 8.6, yaw: 0, pitch: -0.03 };

  // Test Track Driving Physics State
  const trackState = {
    hallId: 'kompakt',
    x: 75, z: 12, heading: 0, speed: 0, steer: 0,
    cpIndex: 0, lapTime: 0, topKmh: 0, running: false
  };

  const cityCam = {
    tx: 0, tz: 4,
    txGoal: 0, tzGoal: 4,
    dist: 70, distGoal: 70,
    angle: 0.48, angleGoal: 0.48,
    elev: 0.66, elevGoal: 0.66
  };

  // Pre-allocated math helpers (zero GC inside render loop)
  const _v3 = new T.Vector3();
  const _a3 = new T.Vector3();
  const _b3 = new T.Vector3();
  const _d3 = new T.Vector3();
  const _q3 = new T.Quaternion();
  const _up = new T.Vector3(0, 1, 0);
  const _ray = new T.Raycaster();
  const _mouse = new T.Vector2();

  function setMode(mode) {
    if (viewMode === mode) return;
    viewMode = mode;
    hallRoot.visible = mode === 'hall';
    cityRoot.visible = mode === 'city' || mode === 'campus' || mode === 'track';
    hqRoot.visible = mode === 'hq';
    fpRig.visible = mode === 'hall';
    cartCockpit.visible = mode === 'campus' && campusState.inCart;
    carCockpit.visible = mode === 'track';
    selectFrame.visible = mode === 'city' ? selectFrame.visible : false;

    if (mode === 'city') {
      scene.background.setHex(0xc4d8d4);
      scene.fog.color.setHex(0xc4d8d4);
      scene.fog.density = 0.0034;
      sun.color.setHex(0xfff1da);
      cam.fov = 46;
      cam.updateProjectionMatrix();
    } else if (mode === 'campus' || mode === 'track') {
      scene.background.setHex(0xc4dce0);
      scene.fog.color.setHex(0xc9dee0);
      scene.fog.density = 0.0042;
      sun.color.setHex(0xfff5e0);
      cam.fov = mode === 'track' ? 72 : 66;
      cam.updateProjectionMatrix();
    } else if (mode === 'hq') {
      scene.background.setHex(0xdce6e8);
      scene.fog.color.setHex(0xdce6e8);
      scene.fog.density = 0.006;
      sun.color.setHex(0xfff9ee);
      cam.fov = 65;
      cam.updateProjectionMatrix();
    } else {
      const def = ALL_HALLS.find(h => h.id === currentHallId) || HALLS[0];
      const theme = HALL_THEMES[def.interiorTheme] || HALL_THEMES.classic;
      scene.background.setHex(theme.bg);
      scene.fog.color.setHex(theme.fog);
      scene.fog.density = 0.011;
      sun.color.setHex(theme.sun);
      cam.fov = 65;
      cam.updateProjectionMatrix();
    }
  }

  function visit(i) {
    setMode('hall');
    const narrow = innerWidth / innerHeight < 1;
    // True 1:1 human eye height (1.68 m) standing right beside the assembly line!
    cam.position.set(i * SPAN - (narrow ? 0.45 : 0.95), EYE_HEIGHT, narrow ? 3.95 : 3.25);
    _v3.set(i * SPAN, 1.42, 0).sub(cam.position);
    yaw = Math.atan2(-_v3.x, -_v3.z);
    pitch = Math.atan2(_v3.y, Math.hypot(_v3.x, _v3.z));
    cam.rotation.set(pitch, yaw, 0, 'YXZ');
  }

  function enterCampus(fromId = null) {
    if (fromId === 'hq') {
      campusState.x = -35;
      campusState.z = 44.5;
      campusState.yaw = 0;
    } else if (fromId === 'track') {
      campusState.x = 64;
      campusState.z = 16;
      campusState.yaw = Math.PI / 2;
    } else if (fromId) {
      const def = ALL_HALLS.find(h => h.id === fromId);
      if (def) {
        campusState.x = def.plotPos[0];
        campusState.z = def.plotPos[2] + 10.2;
        campusState.yaw = Math.PI;
      }
    }
    campusState.pitch = -0.04;
    campusState.speed = 0;
    setMode('campus');
  }

  function toggleCart() {
    if (viewMode !== 'campus') return false;
    campusState.inCart = !campusState.inCart;
    campusState.speed = 0;
    campusState.steer = 0;
    cartCockpit.visible = campusState.inCart;
    return campusState.inCart;
  }

  function enterHq() {
    hqState.x = 0;
    hqState.z = 8.6;
    hqState.yaw = 0;
    hqState.pitch = -0.04;
    setMode('hq');
  }

  function enterTrack(hallId = 'kompakt', paintId = 'sage') {
    trackState.hallId = VEHICLE_DRIVE_SPECS[hallId] ? hallId : 'kompakt';
    trackState.x = 75;
    trackState.z = 12;
    trackState.heading = 0; // faces -Z (north straightaway!)
    trackState.speed = 0;
    trackState.steer = 0;
    trackState.cpIndex = 0;
    trackState.lapTime = 0;
    trackState.topKmh = 0;
    trackState.running = true;
    carHoodMesh.material = paintMats[paintId] || paintMats.sage;
    setMode('track');
  }

  function focusCityPlot(key) {
    const plot = cityPlots.get(key);
    if (!plot) return;
    cityCam.txGoal = plot.pos[0];
    cityCam.tzGoal = plot.pos[2];
    cityCam.distGoal = clamp(cityCam.distGoal, 32, 54);
    selectFrame.visible = true;
    selectFrame.position.set(plot.pos[0], 0, plot.pos[2]);
  }

  function clearCitySelection() {
    selectFrame.visible = false;
  }

  function resetCityCamera() {
    cityCam.txGoal = 0;
    cityCam.tzGoal = 4;
    cityCam.distGoal = 76;
    cityCam.angleGoal = 0.48;
    cityCam.elevGoal = 0.66;
  }

  function zoomCity(delta) {
    cityCam.distGoal = clamp(cityCam.distGoal + delta, 24, 130);
  }

  function panCity(dx, dy) {
    const scale = cityCam.dist * 0.0022;
    const ca = Math.cos(cityCam.angle);
    const sa = Math.sin(cityCam.angle);
    cityCam.txGoal = clamp(cityCam.txGoal - (dx * ca + dy * sa) * scale, -66, 66);
    cityCam.tzGoal = clamp(cityCam.tzGoal - (-dx * sa + dy * ca) * scale, -54, 48);
  }

  function rotateCity(dx) {
    cityCam.angleGoal -= dx * 0.0055;
  }

  function pickCityPlot(clientX, clientY) {
    if (viewMode !== 'city') return null;
    const rect = renderer.domElement.getBoundingClientRect();
    _mouse.x = ((clientX - rect.left) / rect.width) * 2 - 1;
    _mouse.y = -((clientY - rect.top) / rect.height) * 2 + 1;
    _ray.setFromCamera(_mouse, cam);
    const hits = _ray.intersectObjects(plotHitboxes, false);
    if (!hits.length) return null;
    const u = hits[0].object.userData;
    return { type: u.plotType, id: u.plotId, key: u.plotType + ':' + u.plotId };
  }

  function resize() {
    renderer.setSize(container.clientWidth, container.clientHeight);
    cam.aspect = container.clientWidth / Math.max(1, container.clientHeight);
    cam.updateProjectionMatrix();
  }
  resize();
  window.addEventListener('resize', resize);
  visit(0);

  // ---- Display Part helper (Hall interior) ----
  function displayPart(p, hallSim, templates, sale = false) {
    const stage = Math.min(p.at, 3);
    const prev = Math.max(0, p.at - 1);
    const atDock = !sale && p.at < 4 && Math.abs(p.x - p.at * SPAN) < 0.01;
    const buildHere = atDock && (stage === 0 || p.work.some(Boolean) || hallSim.stations[stage].run);
    const model = buildHere ? stage : prev;
    const final = p.at === 4 || (!buildHere && p.at > 0);
    const key = (sale ? 'S' : 'P') + p.id;
    let obj = partCache.get(key);
    if (!obj || obj.model !== model) {
      if (obj) hallRoot.remove(obj.g);
      const g = templates[model].pallet.clone(true);
      g.visible = true;
      hallRoot.add(g);
      obj = { g, model, piece: g.children[g.children.length - 1], seen: true, paint: '' };
      partCache.set(key, obj);
    }
    if (obj.paint !== hallSim.paint) {
      applyPaint(obj.g, hallSim.paint);
      obj.paint = hallSim.paint;
    }
    obj.seen = true;
    obj.g.position.set(p.x, CONVEYOR_TOP, sale ? p.z : 0);
    const layers = obj.piece.children.slice(0, 2);
    const doneCount = p.work.filter(v => v >= 1).length;
    const totalOps = Math.max(1, hallSim.specs[model]?.ops.length || 4);
    layers.forEach((l, j) => {
      if (final) {
        l.visible = true;
      } else {
        const threshold = j === 0 ? 1 : Math.max(2, Math.ceil(totalOps * 0.45));
        l.visible = doneCount >= threshold;
      }
    });
  }

  function updateCityWorldProps(dt, citySim) {
    // Sync plot visibility & automation/fault beacons
    for (const h of citySim.vehicleHalls) {
      const plot = cityPlots.get('hall:' + h.id);
      if (plot) {
        plot.built.visible = h.unlocked;
        plot.pad.visible = !h.unlocked;
        if (h.unlocked) {
          const hasFault = h.stations.some(s => s.fault);
          const allAuto = h.stations.every(s => s.open && s.robot && s.auto);
          const col = hasFault ? 0xe03d31 : allAuto ? 0x35b864 : 0xe4a743;
          plot.statusMat.color.setHex(col);
          plot.statusMat.emissive.setHex(col);
        }
      }
    }
    for (const b of BUILDINGS) {
      const lv = citySim.buildings[b.id] || 0;
      const plot = cityPlots.get('building:' + b.id);
      if (plot) {
        plot.built.visible = lv > 0;
        plot.pad.visible = lv === 0;
        if (lv > 0) {
          const h = citySim.hallMap[b.id];
          const hasFault = h && h.stations.some(s => s.fault);
          const allAuto = h && h.stations.every(s => s.open && s.robot && s.auto);
          const col = hasFault ? 0xe03d31 : allAuto ? 0x35b864 : 0xe4a743;
          plot.statusMat.color.setHex(col);
          plot.statusMat.emissive.setHex(col);
        }
        if (b.id === 'wohnviertel' && lv > 0) {
          plot.built.children.forEach(ch => {
            if (ch.userData.minLv) ch.visible = lv >= ch.userData.minLv;
          });
        }
      }
    }

    bridgePressToW1.visible = (citySim.buildings.presswerk || 0) > 0;
    bridgeBattToW2.visible = (citySim.buildings.batteriewerk || 0) > 0 && citySim.hallMap.transporter.unlocked;
    bridgePowerToW3.visible = (citySim.buildings.kraftwerk || 0) > 0 && citySim.hallMap.elektro.unlocked;

    const openHalls = citySim.vehicleHalls.filter(h => h.unlocked);
    const parkedCount = Math.min(lotCars.length, Math.floor(citySim.totalShipped()));
    lotCars.forEach((lc, idx) => {
      lc.g.visible = idx < parkedCount;
      if (lc.g.visible) {
        const src = openHalls[idx % openHalls.length];
        lc.body.material = paintMats[src.paint] || paintMats.sage;
      }
    });

    if (citySim.buildings.kraftwerk > 0) {
      const rotSpd = dt * (1.2 + citySim.buildings.kraftwerk * 0.35);
      for (const hub of windRotors) hub.rotation.z -= rotSpd;
    }

    train.visible = citySim.buildings.logistik > 0;
    if (train.visible) train.position.x = -130 + ((animTime * 12) % 290);
    barge.position.x = -125 + ((animTime * 4.2) % 260);

    // Physical Supply-Chain Delivery Trucks
    for (const tr of supplyTrucks) {
      const built = (citySim.buildings[tr.rt.producer] || 0) > 0;
      tr.g.visible = built;
      if (!built) continue;
      tr.t += dt * 0.14;
      if (tr.t >= 1) {
        tr.t -= 1;
        tr.seg = (tr.seg + 1) % (tr.rt.pts.length - 1);
      }
      const a = tr.rt.pts[tr.seg];
      const b = tr.rt.pts[tr.seg + 1];
      const x = a[0] + (b[0] - a[0]) * tr.t;
      const z = a[1] + (b[1] - a[1]) * tr.t;
      tr.g.position.set(x, 0.14, z);
      tr.g.rotation.y = Math.atan2(-(b[1] - a[1]), b[0] - a[0]) + Math.PI;
    }

    // Living road traffic
    const activeTraffic = Math.min(trafficActors.length, 3 + openHalls.length * 2 + Math.min(5, Math.floor(citySim.totalShipped() / 4)));
    trafficActors.forEach((tr, idx) => {
      if (idx >= activeTraffic) {
        tr.g.visible = false;
        return;
      }
      const hallSource = openHalls[idx % openHalls.length];
      tr.g.visible = true;
      tr.body.material = paintMats[hallSource.paint] || paintMats.sage;
      const isHeavy = hallSource.id === 'lkw' || hallSource.id === 'stadtbus';
      tr.g.scale.set(isHeavy ? 1.42 : hallSource.id === 'transporter' ? 1.18 : 1, hallSource.id === 'transporter' || isHeavy ? 1.32 : 1, isHeavy ? 1.15 : 1);

      tr.t += dt * tr.speed;
      if (tr.t >= 1) {
        tr.t -= 1;
        tr.seg = (tr.seg + 1) % (trafficWaypoints.length - 1);
      }
      const a = trafficWaypoints[tr.seg];
      const b = trafficWaypoints[tr.seg + 1];
      const x = a[0] + (b[0] - a[0]) * tr.t;
      const z = a[1] + (b[1] - a[1]) * tr.t;
      const dx = b[0] - a[0];
      const dz = b[1] - a[1];
      const len = Math.hypot(dx, dz) || 1;
      const nx = -dz / len;
      const nz = dx / len;
      tr.g.position.set(x + nx * 1.25, 0.12, z + nz * 1.25);
      tr.g.rotation.y = Math.atan2(-dz, dx) + Math.PI;
    });
  }

  function syncShowroomModels(citySim) {
    const unlockedV = citySim.vehicleHalls.filter(h => h.unlocked);
    const picks = [
      unlockedV[1] || unlockedV[0],
      citySim.hallMap[citySim.customModel.baseHall] || unlockedV[0],
      unlockedV[2] || unlockedV[0]
    ];
    showroomTables.forEach((tb, idx) => {
      const h = picks[idx];
      const paint = idx === 1 ? citySim.customModel.paint : h.paint;
      const key = h.id + ':' + paint;
      if (tb.builtKey !== key) {
        tb.builtKey = key;
        while (tb.spin.children.length) tb.spin.remove(tb.spin.children[0]);
        if (!hallTemplates[h.id]) hallTemplates[h.id] = createHallTemplates(h.id);
        const clone = hallTemplates[h.id][3].piece.clone(true);
        applyPaint(clone, paint);
        clone.scale.setScalar(h.id === 'stadtbus' || h.id === 'lkw' ? 0.68 : 0.86);
        clone.visible = true;
        tb.spin.add(clone);
      }
    });
  }

  let animTime = 0;

  function render(dt, citySim, playing, drag, trackCallbacks = null) {
    animTime += dt;
    const hallSim = citySim.activeHall;

    if (viewMode === 'hall') {
      syncHallAssets(hallSim.def);
      const templates = hallTemplates[hallSim.id];

      const f = Number(keys.has('KeyW') || keys.has('ArrowUp')) - Number(keys.has('KeyS') || keys.has('ArrowDown')) - joy[1];
      const r = Number(keys.has('KeyD') || keys.has('ArrowRight')) - Number(keys.has('KeyA') || keys.has('ArrowLeft')) + joy[0];
      const moving = playing && (Math.abs(f) > 0.05 || Math.abs(r) > 0.05);
      const sprint = keys.has('ShiftLeft') || keys.has('ShiftRight');
      const speed = (5.2 + citySim.player.pace * 0.9) * (sprint ? 1.58 : 1);
      const stepLen = playing ? Math.min(dt, 0.08) * speed / Math.max(1, Math.hypot(f, r)) : 0;

      cam.position.x = clamp(cam.position.x + (-Math.sin(yaw) * f + Math.cos(yaw) * r) * stepLen, -7.4, DISPATCH + 1.5);
      cam.position.z = clamp(cam.position.z + (-Math.cos(yaw) * f - Math.sin(yaw) * r) * stepLen, 1.85, 7.6);

      if (moving) walkPhase += dt * (sprint ? 12.5 : 8.8);
      bobAmount = damp(bobAmount, moving ? 0.028 : 0, 10, dt);
      cam.position.y = EYE_HEIGHT + Math.sin(walkPhase) * bobAmount;
      cam.rotation.set(pitch, yaw, 0, 'YXZ');

      // Animate First-Person Held Tool in lower right
      const playerBusy = hallSim.stations.some(s => s.run?.who === 'player');
      toolSwapAnim = Math.max(0, toolSwapAnim - dt * 5.2);
      const swayX = Math.cos(walkPhase * 0.5) * bobAmount * 0.85;
      const swayY = Math.abs(Math.sin(walkPhase * 0.5)) * bobAmount * 0.9 + Math.sin(animTime * 2.1) * 0.005;
      const kick = playerBusy ? Math.sin(animTime * 34) * 0.014 : 0;
      fpRig.position.set(0.34 + swayX, -0.32 - swayY - toolSwapAnim * 0.16 + kick * 0.5, -0.56 + kick);
      fpRig.rotation.set(playerBusy ? 0.12 : 0, 0, playerBusy ? Math.sin(animTime * 28) * 0.06 : 0);
      cam.updateMatrixWorld();

      for (const o of partCache.values()) o.seen = false;
      for (const p of hallSim.parts) displayPart(p, hallSim, templates, false);
      for (const p of hallSim.sales) displayPart(p, hallSim, templates, true);
      for (const [id, o] of partCache) {
        if (!o.seen) {
          hallRoot.remove(o.g);
          partCache.delete(id);
        }
      }

      for (const o of exitCache.values()) o.seen = false;
      for (const ex of hallSim.exits) {
        let o = exitCache.get(ex.id);
        if (!o) {
          const g = templates[3].piece.clone(true);
          applyPaint(g, ex.paint);
          g.visible = true;
          hallRoot.add(g);
          o = { g, seen: true };
          exitCache.set(ex.id, o);
        }
        o.seen = true;
        o.g.position.set(ex.x, 0.05, 0);
      }
      for (const [id, o] of exitCache) {
        if (!o.seen) {
          hallRoot.remove(o.g);
          exitCache.delete(id);
        }
      }

      tool.visible = false;
      arc.visible = false;
      pressHead.visible = false;
      sprayGun.visible = false;
      scanBeam.visible = false;
      liveCable.visible = false;

      hallSim.stations.forEach((s, i) => {
        const p = hallSim.dock(i);
        const run = s.run;
        const arm = arms[i];
        const worker = workers[i];
        const ops = hallSim.specs[i].ops;
        const op = run && ops[run.j];
        const progress = run ? (p ? p.work[run.j] : 0) : 0;
        const reach = run ? Math.min(1, Math.sin(Math.PI * progress) * 4) : 0;

        // Traffic light Ampel + 3D Fault sparks/smoke
        const st = hallSim.status(i);
        const lm = stationLamps[i];
        lm[0].emissiveIntensity = st === 'running' ? 1.5 : 0.05;
        lm[1].emissiveIntensity = (st === 'waiting' || st === 'starved' || st === 'idle' || st === 'recording') ? 1.4 : 0.05;
        lm[2].emissiveIntensity = (st === 'blocked' || st === 'fault') ? (st === 'fault' ? 1.2 + Math.abs(Math.sin(animTime * 8)) : 1.7) : 0.05;

        const fr = faultRigs[i];
        fr.g.visible = !!s.fault;
        if (s.fault) {
          fr.spark.rotation.z = animTime * 14;
          fr.spark.scale.setScalar(0.75 + Math.abs(Math.sin(animTime * 18)) * 0.55);
          fr.smoke.forEach((sm, k) => {
            const ph = (animTime * 0.9 + k * 0.33) % 1;
            sm.position.set(Math.sin(animTime * 2 + k) * 0.14, 0.25 + ph * 1.15, Math.cos(animTime * 2 + k) * 0.1);
            sm.scale.setScalar(0.24 + ph * 0.42);
          });
        }

        arm.arm.visible = s.robot;
        worker.g.visible = !!s.staff;
        worker.hand.rotation.x = run?.who === 'worker' ? -0.55 + 0.28 * Math.sin(progress * 12) : 0;

        if (s.robot) {
          const t = run?.who === 'robot' ? reach : 0;
          const pt = op?.point || [0, 1.5, 0];
          const tx = T.MathUtils.lerp(-0.4, pt[0] - 1.35, t);
          const tz = T.MathUtils.lerp(0.65, pt[2] + 2.42, t);
          const ty = T.MathUtils.lerp(1.85, pt[1] - 0.94, t);
          const h = Math.hypot(tx, tz);
          const L = clamp(Math.hypot(h, ty), 0.15, 3.99);
          arm.swivel.rotation.y = Math.atan2(tx, tz);
          arm.shoulder.rotation.x = Math.atan2(h, ty) - Math.acos(clamp((L * L + 2.05 ** 2 - 1.95 ** 2) / (2 * L * 2.05), -1, 1));
          arm.elbow.rotation.x = Math.PI - Math.acos(clamp((2.05 ** 2 + 1.95 ** 2 - L * L) / (2 * 2.05 * 1.95), -1, 1));
        }

        const avail = p ? hallSim.available(i, p) : [];
        ops.forEach((o, j) => {
          const g = targetGroups[i][j];
          if (g) {
            const show = !!p && !s.fault && (o.kind === 'bolt' || o.kind === 'weld' || o.kind === 'press' || o.kind === 'spray' || o.kind === 'wire') &&
              (avail.includes(j) || p.work[j] > 0);
            g.visible = show;
            if (show && o.kind === 'bolt') {
              g.position.y = o.point[1] - 0.06 * p.work[j];
              g.rotation.y = p.work[j] * Math.PI * 5;
            }
          }
          const cable = wireCables[i][j];
          if (cable) cable.visible = !!p && p.work[j] >= 1;
          const dModel = dragModels[i][j];
          if (dModel) {
            const isThisFit = !!run && run.j === j && o.kind === 'fit';
            dModel.visible = isThisFit;
            if (isThisFit) {
              applyPaint(dModel, hallSim.paint);
              const a = o.from;
              const b = o.point;
              const t = run.who === 'player' && drag ? (drag.fraction || 0) : progress;
              dModel.position.set(
                i * SPAN + a[0] + (b[0] - a[0]) * t,
                a[1] + (b[1] - a[1]) * t,
                a[2] + (b[2] - a[2]) * t
              );
            }
          }
        });

        if (run && op) {
          const wx = i * SPAN + op.point[0];
          const wy = op.point[1];
          const wz = op.point[2];

          if (op.kind === 'bolt' && run.who !== 'robot') {
            tool.visible = true;
            tool.position.set(wx, wy + 0.11 - 0.06 * progress, wz);
            tool.rotation.set(0.21, Math.sin(progress * 36) * 0.08, -0.3);
          } else if (op.kind === 'weld') {
            arc.visible = true;
            arc.position.set(wx, wy, wz);
            arc.rotation.y = progress * 38;
            arc.scale.setScalar(0.65 + 0.55 * Math.abs(Math.sin(progress * 32)));
            if (run.who !== 'robot') {
              tool.visible = true;
              tool.position.set(wx + 0.12, wy + 0.16, wz + 0.16);
              tool.rotation.set(-0.35, 0.25, 0.25);
            }
          } else if (op.kind === 'press') {
            pressHead.visible = true;
            const stroke = Math.sin(Math.min(1, progress) * Math.PI * 0.5);
            pressHead.position.set(wx, wy + 0.95 - stroke * 0.85, wz);
          } else if (op.kind === 'spray') {
            sprayGun.visible = true;
            const sweep = Math.sin(animTime * 11) * 0.28;
            const paintObj = PAINTS.find(x => x.id === hallSim.paint);
            sprayMistMat.color.setHex(op.color || paintObj?.num || hallSim.def.accent);
            sprayMistMat.emissive.setHex(op.color || paintObj?.num || hallSim.def.accent);
            sprayGun.position.set(wx + sweep, wy + 0.04, wz + 0.42);
            sprayGun.rotation.set(0, sweep * 0.5, 0);
          } else if (op.kind === 'wire') {
            const a = op.from;
            const b = op.point;
            const t = run.who === 'player' && drag ? (drag.fraction || 0) : progress;
            liveCableMat.color.setHex(op.color || orange);
            liveCableMat.emissive.setHex(op.color || orange);
            positionRodMesh(
              liveCable,
              i * SPAN + a[0], a[1], a[2],
              i * SPAN + a[0] + (b[0] - a[0]) * t,
              a[1] + (b[1] - a[1]) * t,
              a[2] + (b[2] - a[2]) * t
            );
          } else if (op.kind === 'test') {
            scanBeam.visible = true;
            scanBeam.position.set(wx, wy + 0.15, wz);
            scanBeam.rotation.y = animTime * 4;
          }
        }
      });

      renderer.render(scene, cam);
      return;
    }

    if (viewMode === 'hq') {
      syncShowroomModels(citySim);
      showroomTables.forEach((tb, idx) => { tb.spin.rotation.y = animTime * (idx === 1 ? 0.42 : 0.28); });

      const f = Number(keys.has('KeyW') || keys.has('ArrowUp')) - Number(keys.has('KeyS') || keys.has('ArrowDown')) - joy[1];
      const r = Number(keys.has('KeyD') || keys.has('ArrowRight')) - Number(keys.has('KeyA') || keys.has('ArrowLeft')) + joy[0];
      const moving = playing && (Math.abs(f) > 0.05 || Math.abs(r) > 0.05);
      const stepLen = playing ? Math.min(dt, 0.08) * 5.4 / Math.max(1, Math.hypot(f, r)) : 0;
      hqState.x = clamp(hqState.x + (-Math.sin(hqState.yaw) * f + Math.cos(hqState.yaw) * r) * stepLen, -13.2, 13.2);
      hqState.z = clamp(hqState.z + (-Math.cos(hqState.yaw) * f - Math.sin(hqState.yaw) * r) * stepLen, -9.8, 10.6);
      if (moving) walkPhase += dt * 8.6;
      bobAmount = damp(bobAmount, moving ? 0.024 : 0, 10, dt);
      cam.position.set(hqState.x, EYE_HEIGHT + Math.sin(walkPhase) * bobAmount, hqState.z);
      cam.rotation.set(hqState.pitch, hqState.yaw, 0, 'YXZ');
      cam.updateMatrixWorld();
      renderer.render(scene, cam);
      return;
    }

    // Shared animated campus world (for 'city', 'campus', and 'track')
    updateCityWorldProps(dt, citySim);
    cpMeshes.forEach((cp, idx) => {
      cp.g.visible = viewMode === 'track';
      if (viewMode === 'track') {
        const isNext = idx === trackState.cpIndex;
        cp.mat.color.setHex(isNext ? 0x46e67d : 0x548a94);
        cp.mat.emissive.setHex(isNext ? 0x2fd66a : 0x264c56);
        cp.mat.opacity = isNext ? 0.56 : 0.16;
      }
    });

    if (viewMode === 'campus') {
      const f = Number(keys.has('KeyW') || keys.has('ArrowUp')) - Number(keys.has('KeyS') || keys.has('ArrowDown')) - joy[1];
      const r = Number(keys.has('KeyD') || keys.has('ArrowRight')) - Number(keys.has('KeyA') || keys.has('ArrowLeft')) + joy[0];

      if (campusState.inCart) {
        if (playing) {
          const targetSpd = f > 0.05 ? 16.5 : f < -0.05 ? -6.5 : 0;
          campusState.speed = damp(campusState.speed, targetSpd, f ? 3.5 : 5.5, dt);
          campusState.steer = damp(campusState.steer, -r * 0.65, 8, dt);
          if (Math.abs(campusState.speed) > 0.2) {
            campusState.yaw += campusState.steer * dt * 2.1 * Math.sign(campusState.speed);
          }
          campusState.x = clamp(campusState.x - Math.sin(campusState.yaw) * campusState.speed * dt, -68, 126);
          campusState.z = clamp(campusState.z - Math.cos(campusState.yaw) * campusState.speed * dt, -43, 46);
        }
        cartCockpit.visible = true;
        cartWheel.rotation.z = campusState.steer * 1.4;
        cam.position.set(campusState.x, 1.52 + Math.sin(animTime * 22) * Math.min(0.01, Math.abs(campusState.speed) * 0.0007), campusState.z);
        cam.rotation.set(clamp(campusState.pitch, -0.45, 0.35), campusState.yaw, 0, 'YXZ');
      } else {
        cartCockpit.visible = false;
        const moving = playing && (Math.abs(f) > 0.05 || Math.abs(r) > 0.05);
        const sprint = keys.has('ShiftLeft') || keys.has('ShiftRight');
        const speed = (6.4 + citySim.player.pace * 1.0) * (sprint ? 1.65 : 1);
        const stepLen = playing ? Math.min(dt, 0.08) * speed / Math.max(1, Math.hypot(f, r)) : 0;
        campusState.x = clamp(campusState.x + (-Math.sin(campusState.yaw) * f + Math.cos(campusState.yaw) * r) * stepLen, -68, 126);
        campusState.z = clamp(campusState.z + (-Math.cos(campusState.yaw) * f - Math.sin(campusState.yaw) * r) * stepLen, -43, 46);
        if (moving) walkPhase += dt * (sprint ? 13 : 9.2);
        bobAmount = damp(bobAmount, moving ? 0.03 : 0, 10, dt);
        cam.position.set(campusState.x, EYE_HEIGHT + Math.sin(walkPhase) * bobAmount, campusState.z);
        cam.rotation.set(campusState.pitch, campusState.yaw, 0, 'YXZ');
      }
      cam.updateMatrixWorld();
      renderer.render(scene, cam);
      return;
    }

    if (viewMode === 'track') {
      const spec = VEHICLE_DRIVE_SPECS[trackState.hallId] || VEHICLE_DRIVE_SPECS.kompakt;
      const customBonus = citySim.customModel.baseHall === trackState.hallId ? 18 : 0;
      const maxMs = (spec.maxKmh + customBonus) / 3.6;

      if (playing) {
        const throttle = Number(keys.has('KeyW') || keys.has('ArrowUp')) - Number(keys.has('KeyS') || keys.has('ArrowDown')) - joy[1];
        const steerIn = Number(keys.has('KeyA') || keys.has('ArrowLeft')) - Number(keys.has('KeyD') || keys.has('ArrowRight')) - joy[0];
        const brake = keys.has('Space');

        if (throttle > 0.05) {
          trackState.speed = Math.min(maxMs, trackState.speed + spec.accel * dt * throttle);
        } else if (throttle < -0.05) {
          trackState.speed = Math.max(-10, trackState.speed + spec.accel * 1.35 * dt * throttle);
        } else {
          trackState.speed = damp(trackState.speed, 0, 1.4, dt);
        }
        if (brake) trackState.speed = damp(trackState.speed, 0, 6.2, dt);

        trackState.steer = damp(trackState.steer, steerIn, 9, dt);
        const turnScale = Math.min(1, Math.abs(trackState.speed) / 6.5) * (1 - Math.min(0.45, Math.abs(trackState.speed) / (maxMs * 1.4)));
        if (Math.abs(trackState.speed) > 0.25) {
          trackState.heading += trackState.steer * spec.turn * turnScale * dt * Math.sign(trackState.speed);
        }

        const nx = clamp(trackState.x - Math.sin(trackState.heading) * trackState.speed * dt, 66, 128);
        const nz = clamp(trackState.z - Math.cos(trackState.heading) * trackState.speed * dt, -38, 38);
        // Mild grass slowdown if cutting infield
        const onGrass = nx > 81.5 && nx < 112.5 && Math.abs(nz) < 22.5;
        if (onGrass && Math.abs(trackState.speed) > 14) trackState.speed = damp(trackState.speed, 12, 3.2, dt);
        trackState.x = nx;
        trackState.z = nz;

        if (trackState.running) {
          trackState.lapTime += dt;
          const kmh = Math.abs(trackState.speed) * 3.6;
          if (kmh > trackState.topKmh) trackState.topKmh = kmh;
          const cp = trackCheckpoints[trackState.cpIndex];
          if (Math.hypot(trackState.x - cp.x, trackState.z - cp.z) < 7.8) {
            trackState.cpIndex++;
            if (trackCallbacks?.onCheckpoint) trackCallbacks.onCheckpoint(trackState.cpIndex, trackCheckpoints.length, cp.label);
            if (trackState.cpIndex >= trackCheckpoints.length) {
              const lapSec = trackState.lapTime;
              const top = trackState.topKmh;
              trackState.cpIndex = 0;
              trackState.lapTime = 0;
              trackState.topKmh = 0;
              if (trackCallbacks?.onLapComplete) trackCallbacks.onLapComplete(trackState.hallId, lapSec, top);
            }
          }
        }
      }

      carWheel.rotation.z = trackState.steer * 1.45;
      const rumble = Math.sin(animTime * 28) * Math.min(0.012, Math.abs(trackState.speed) * 0.0003);
      cam.position.set(trackState.x, 1.38 + rumble, trackState.z);
      cam.rotation.set(-0.04, trackState.heading, -trackState.steer * 0.025, 'YXZ');
      cam.updateMatrixWorld();
      renderer.render(scene, cam);
      return;
    }

    // ---- AERIAL CITY MAP MODE ----
    const panSpd = playing ? Math.min(dt, 0.08) * (cityCam.dist * 0.72) : 0;
    const kf = Number(keys.has('KeyW') || keys.has('ArrowUp')) - Number(keys.has('KeyS') || keys.has('ArrowDown')) - joy[1];
    const kr = Number(keys.has('KeyD') || keys.has('ArrowRight')) - Number(keys.has('KeyA') || keys.has('ArrowLeft')) + joy[0];
    if (kf || kr) {
      const ca = Math.cos(cityCam.angle);
      const sa = Math.sin(cityCam.angle);
      cityCam.txGoal = clamp(cityCam.txGoal + (kr * ca - kf * sa) * panSpd, -68, 118);
      cityCam.tzGoal = clamp(cityCam.tzGoal + (-kr * sa - kf * ca) * panSpd, -54, 48);
    }
    if (keys.has('KeyQ')) cityCam.angleGoal += dt * 1.4;
    if (keys.has('KeyE')) cityCam.angleGoal -= dt * 1.4;

    cityCam.tx = damp(cityCam.tx, cityCam.txGoal, 8, dt);
    cityCam.tz = damp(cityCam.tz, cityCam.tzGoal, 8, dt);
    cityCam.dist = damp(cityCam.dist, cityCam.distGoal, 8, dt);
    cityCam.angle = damp(cityCam.angle, cityCam.angleGoal, 8, dt);
    cityCam.elev = damp(cityCam.elev, cityCam.elevGoal, 8, dt);

    const horiz = cityCam.dist * Math.cos(cityCam.elev);
    cam.position.set(
      cityCam.tx + Math.sin(cityCam.angle) * horiz,
      cityCam.dist * Math.sin(cityCam.elev),
      cityCam.tz + Math.cos(cityCam.angle) * horiz
    );
    cam.lookAt(cityCam.tx, 1.5, cityCam.tz);
    cam.updateMatrixWorld();
    renderer.render(scene, cam);
  }

  function getPrompt(citySim) {
    if (viewMode === 'hall') {
      if (citySim.cityUnlocked && Math.hypot(cam.position.x - (-7.2), cam.position.z - 4.6) < 3.6) {
        return { kind: 'toCampus', label: 'Werkshof-Tor', action: 'Aufs 3D-Werksgelände gehen' };
      }
      return null;
    }
    if (viewMode === 'hq') {
      if (Math.hypot(hqState.x, hqState.z - 4.8) < 3.6) {
        return { kind: 'hqTerminal', label: 'Konzern-Terminal', action: 'Modell-Konfigurator & Finanzen öffnen' };
      }
      if (Math.hypot(hqState.x, hqState.z - 10.6) < 2.6) {
        return { kind: 'toCampus', id: 'hq', label: 'Showroom-Ausgang', action: 'Zurück aufs Werksgelände' };
      }
      return null;
    }
    if (viewMode === 'campus') {
      let best = null;
      let bestD = 11.5;
      for (const h of citySim.halls) {
        if (!h.unlocked) continue;
        const dx = campusState.x - h.def.plotPos[0];
        const dz = campusState.z - (h.def.plotPos[2] + 8.5);
        const d = Math.hypot(dx, dz);
        if (d < bestD) {
          bestD = d;
          best = { kind: 'enterHall', id: h.id, label: h.def.code + ' · ' + h.def.short, action: 'Werkhalle betreten' };
        }
      }
      const dHq = Math.hypot(campusState.x - (-35), campusState.z - 43.2);
      if (dHq < bestD) {
        bestD = dHq;
        best = { kind: 'enterHq', label: 'Taktwerk HQ & Showroom', action: 'Konzernzentrale betreten' };
      }
      const dTr = Math.hypot(campusState.x - 75, campusState.z - 16);
      if (dTr < 13.5 && dTr < bestD) {
        best = { kind: 'enterTrack', label: 'Probefahrt-Teststrecke', action: 'Cockpit-Probefahrt starten' };
      }
      return best;
    }
    return null;
  }

  function project(i, point) {
    _v3.set(i * SPAN + point[0], point[1], point[2]).project(cam);
    return {
      x: (_v3.x + 1) * container.clientWidth / 2,
      y: (1 - _v3.y) * container.clientHeight / 2,
      visible: _v3.z > 0 && _v3.z < 1 && Math.abs(_v3.x) < 1 && Math.abs(_v3.y) < 1
    };
  }

  return {
    canvas: renderer.domElement,
    keys,
    setMode,
    getMode: () => viewMode,
    visit,
    enterCampus,
    toggleCart,
    isInCart: () => campusState.inCart,
    enterHq,
    enterTrack,
    getTrackState: () => ({
      hallId: trackState.hallId,
      kmh: Math.round(Math.abs(trackState.speed) * 3.6),
      speedNorm: Math.min(1, Math.abs(trackState.speed) / 55),
      cpIndex: trackState.cpIndex,
      cpTotal: trackCheckpoints.length,
      cpLabel: trackCheckpoints[trackState.cpIndex]?.label || '',
      lapTime: trackState.lapTime,
      topKmh: Math.round(trackState.topKmh)
    }),
    setTool,
    getTool: () => activeToolId,
    getPrompt,
    focusCityPlot,
    clearCitySelection,
    resetCityCamera,
    zoomCity,
    panCity,
    rotateCity,
    pickCityPlot,
    render,
    project,
    look(dx, dy) {
      if (viewMode === 'campus') {
        campusState.yaw -= dx * 0.004;
        campusState.pitch = clamp(campusState.pitch - dy * 0.0032, -0.85, 0.72);
      } else if (viewMode === 'hq') {
        hqState.yaw -= dx * 0.004;
        hqState.pitch = clamp(hqState.pitch - dy * 0.0032, -0.85, 0.72);
      } else {
        yaw -= dx * 0.004;
        pitch = clamp(pitch - dy * 0.0032, -1.25, 1.04);
      }
    },
    joystick(x, y) {
      joy = [x, y];
    },
    nearest: () => clamp(Math.round(cam.position.x / SPAN), 0, 3),
    far: i => Math.hypot(cam.position.x - i * SPAN, cam.position.z) > 6.2
  };
}
