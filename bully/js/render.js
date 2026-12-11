// Bully – Darstellung mit three.js. Liest nur den Zustand der Simulation.
import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { RINK, DOTS, TEAMS, PHYS } from './config.js';

const { L, W, R, GOAL_X, GOAL_HW, GOAL_H, GOAL_D, BLUE } = RINK;

// Punkte entlang der abgerundeten Bande, um "off" nach außen versetzt, gleichmäßig verteilt
function rinkPath(off, step = 0.5) {
  const pts = [];
  const cs = [[L - R, W - R, 0], [-(L - R), W - R, Math.PI / 2], [-(L - R), -(W - R), Math.PI], [L - R, -(W - R), Math.PI * 1.5]];
  const rr = R + off;
  for (const [cx, cz, a0] of cs) {
    for (let i = 0; i <= 14; i++) {
      const a = a0 + (i / 14) * Math.PI / 2;
      pts.push([cx + Math.cos(a) * rr, cz + Math.sin(a) * rr]);
    }
  }
  pts.push(pts[0]);
  // gleichmäßig neu abtasten
  const out = [];
  let carry = 0;
  for (let i = 1; i < pts.length; i++) {
    const [x0, z0] = pts[i - 1], [x1, z1] = pts[i];
    const seg = Math.hypot(x1 - x0, z1 - z0);
    let d = carry;
    while (d <= seg) { const t = d / seg; out.push([x0 + (x1 - x0) * t, z0 + (z1 - z0) * t]); d += step; }
    carry = d - seg;
  }
  return out;
}

function polyPath(off) {
  const pts = [];
  const cs = [[L - R, W - R, 0], [-(L - R), W - R, Math.PI / 2], [-(L - R), -(W - R), Math.PI], [L - R, -(W - R), Math.PI * 1.5]];
  for (const [cx, cz, a0] of cs) for (let i = 0; i <= 12; i++) {
    const a = a0 + (i / 12) * Math.PI / 2;
    pts.push([cx + Math.cos(a) * (R + off), cz + Math.sin(a) * (R + off)]);
  }
  return pts;
}

// Streifen zwischen zwei versetzten Bahnen (für Bande, Glas, Tribünen)
function ringGeo(offA, yA, offB, yB) {
  const a = polyPath(offA), b = polyPath(offB);
  const pos = [], idx = [];
  const n = a.length;
  for (let i = 0; i < n; i++) {
    pos.push(a[i][0], yA, a[i][1], b[i][0], yB, b[i][1]);
  }
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n;
    idx.push(i * 2, j * 2, i * 2 + 1, j * 2, j * 2 + 1, i * 2 + 1);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setIndex(idx);
  g.computeVertexNormals();
  return g;
}

function iceTexture() {
  const cw = 2048, ch = Math.round(2048 * W / L);
  const c = document.createElement('canvas'); c.width = cw; c.height = ch;
  const g = c.getContext('2d');
  const sx = cw / (2 * L), sz = ch / (2 * W);
  const X = (x) => (x + L) * sx, Z = (z) => (z + W) * sz;
  g.fillStyle = '#eef5fa'; g.fillRect(0, 0, cw, ch);
  // Kratzer
  g.globalAlpha = 0.05; g.strokeStyle = '#7d9bb0'; g.lineWidth = 1;
  for (let i = 0; i < 1600; i++) {
    const x = Math.random() * cw, y = Math.random() * ch, a = Math.random() * Math.PI, l = 10 + Math.random() * 60;
    g.beginPath(); g.moveTo(x, y); g.lineTo(x + Math.cos(a) * l, y + Math.sin(a) * l); g.stroke();
  }
  g.globalAlpha = 1;
  const line = (x, w, col) => { g.fillStyle = col; g.fillRect(X(x - w / 2), 0, w * sx, ch); };
  line(0, 0.3, '#c8202a');
  g.fillStyle = '#eef5fa';
  for (let z = -W; z < W; z += 1.2) g.fillRect(X(-0.02), Z(z + 0.5), 0.04 * sx, 0.2 * sz); // Mittellinie mit Muster
  line(BLUE, 0.3, '#1d4fb0'); line(-BLUE, 0.3, '#1d4fb0');
  line(GOAL_X, 0.05, '#c8202a'); line(-GOAL_X, 0.05, '#c8202a');
  // Torräume
  for (const s of [1, -1]) {
    g.fillStyle = '#8fc6ef'; g.strokeStyle = '#c8202a'; g.lineWidth = 0.05 * sx;
    g.beginPath();
    g.ellipse(X(s * GOAL_X), Z(0), RINK.CREASE_R * sx, RINK.CREASE_R * sz, 0, s > 0 ? Math.PI / 2 : -Math.PI / 2, s > 0 ? Math.PI * 1.5 : Math.PI / 2);
    g.closePath(); g.fill(); g.stroke();
  }
  const circle = (x, z, r, col, w = 0.05) => { g.strokeStyle = col; g.lineWidth = w * sx; g.beginPath(); g.ellipse(X(x), Z(z), r * sx, r * sz, 0, 0, Math.PI * 2); g.stroke(); };
  const dot = (x, z, r, col) => { g.fillStyle = col; g.beginPath(); g.ellipse(X(x), Z(z), r * sx, r * sz, 0, 0, Math.PI * 2); g.fill(); };
  circle(0, 0, 4.57, '#1d4fb0'); dot(0, 0, 0.15, '#1d4fb0');
  for (const s of [1, -1]) for (const t of [1, -1]) {
    circle(s * DOTS.endX, t * DOTS.z, 4.57, '#c8202a');
    dot(s * DOTS.endX, t * DOTS.z, 0.3, '#c8202a');
    dot(s * DOTS.neutralX, t * DOTS.z, 0.3, '#c8202a');
  }
  // Mittellogo
  g.save(); g.translate(X(0), Z(0)); g.scale(sx / sz, 1);
  g.globalAlpha = 0.16; g.fillStyle = '#1f6fd6'; g.font = `900 ${Math.round(1.6 * sz)}px system-ui,sans-serif`;
  g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText('BULLY', 0, 0);
  g.restore();
  // Werbebanden-Logos aufs Eis (dezent)
  g.globalAlpha = 0.08; g.fillStyle = '#d63a2f'; g.font = `800 ${Math.round(1.1 * sz)}px system-ui,sans-serif`; g.textAlign = 'center';
  g.fillText('FROSTWERK', X(-14), Z(-8)); g.fillText('EISKALT', X(14), Z(8));
  g.globalAlpha = 1;
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}

function netTexture() {
  const c = document.createElement('canvas'); c.width = c.height = 128;
  const g = c.getContext('2d');
  g.strokeStyle = 'rgba(255,255,255,0.9)'; g.lineWidth = 3;
  for (let i = 0; i <= 128; i += 16) { g.beginPath(); g.moveTo(i, 0); g.lineTo(i, 128); g.stroke(); g.beginPath(); g.moveTo(0, i); g.lineTo(128, i); g.stroke(); }
  const t = new THREE.CanvasTexture(c);
  t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(4, 4);
  return t;
}

function adTexture() {
  const c = document.createElement('canvas'); c.width = 2048; c.height = 64;
  const g = c.getContext('2d');
  const ads = [['BULLY', '#1f6fd6'], ['FROSTWERK', '#d63a2f'], ['EISKALT', '#0b8f6a'], ['PUCKJAGD', '#f2b13a'], ['SPIELWIESE', '#7a3fd6'], ['KUFENHAUS', '#1b1b1f']];
  g.fillStyle = '#ffffff'; g.fillRect(0, 0, 2048, 64);
  let x = 0, i = 0;
  while (x < 2048) {
    const [t, col] = ads[i++ % ads.length];
    g.fillStyle = col; g.font = '900 40px system-ui,sans-serif'; g.textBaseline = 'middle';
    g.fillText(t, x + 30, 34);
    x += 340;
  }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.wrapS = THREE.RepeatWrapping; t.repeat.set(6, 1);
  return t;
}

function crowdColors() {
  return [0x1f6fd6, 0x1f6fd6, 0xd63a2f, 0xf2f4f7, 0x2b2b33, 0x3a4a63, 0x8a6b4f, 0x5a7d3a, 0xe6c84c, 0x1b1b1f, 0x6a3a7a];
}

// ---------- Spielerfiguren ----------
function box(w, h, d, mat) { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat); m.castShadow = true; return m; }

function makePlayer(s, quality) {
  const T = TEAMS[s.team];
  const jersey = new THREE.MeshStandardMaterial({ color: T.color, roughness: 0.7 });
  const trim = new THREE.MeshStandardMaterial({ color: T.color2, roughness: 0.7 });
  const dark = new THREE.MeshStandardMaterial({ color: 0x15171c, roughness: 0.6 });
  const skin = new THREE.MeshStandardMaterial({ color: 0xe0b392, roughness: 0.8 });
  const white = new THREE.MeshStandardMaterial({ color: 0xf2f2f2, roughness: 0.6 });
  const root = new THREE.Group();
  const body = new THREE.Group(); root.add(body);
  const G = s.isG;
  const legs = [];
  for (const side of [-1, 1]) {
    const hip = new THREE.Group(); hip.position.set(0, 0.92, side * 0.13);
    const leg = box(G ? 0.3 : 0.17, 0.82, G ? 0.32 : 0.19, G ? white : dark); leg.position.y = -0.42; hip.add(leg);
    if (G) { const pad = box(0.12, 0.8, 0.3, trim); pad.position.set(0.15, -0.42, 0); hip.add(pad); }
    const skate = box(0.34, 0.1, 0.12, dark); skate.position.set(0.06, -0.86, 0); hip.add(skate);
    const blade = box(0.38, 0.03, 0.02, new THREE.MeshStandardMaterial({ color: 0xcfd6dd, metalness: 0.9, roughness: 0.2 }));
    blade.position.set(0.06, -0.93, 0); hip.add(blade);
    body.add(hip); legs.push(hip);
  }
  const pants = box(0.34, 0.32, 0.46, dark); pants.position.y = 0.98; body.add(pants);
  const torso = new THREE.Group(); torso.position.y = 1.12; body.add(torso);
  const chest = box(G ? 0.42 : 0.32, 0.5, G ? 0.62 : 0.5, jersey); chest.position.y = 0.25; torso.add(chest);
  const stripe = box(G ? 0.43 : 0.33, 0.08, G ? 0.63 : 0.51, trim); stripe.position.y = 0.08; torso.add(stripe);
  const shoulders = box(G ? 0.44 : 0.36, 0.16, G ? 0.74 : 0.62, jersey); shoulders.position.y = 0.48; torso.add(shoulders);
  // Rückennummer
  const nc = document.createElement('canvas'); nc.width = 64; nc.height = 64;
  const ng = nc.getContext('2d'); ng.fillStyle = '#' + T.color2.toString(16).padStart(6, '0');
  ng.font = '900 44px system-ui,sans-serif'; ng.textAlign = 'center'; ng.textBaseline = 'middle'; ng.fillText(String(s.num), 32, 34);
  const nt = new THREE.CanvasTexture(nc); nt.colorSpace = THREE.SRGBColorSpace;
  const num = new THREE.Mesh(new THREE.PlaneGeometry(0.3, 0.3), new THREE.MeshBasicMaterial({ map: nt, transparent: true }));
  num.position.set(-(G ? 0.215 : 0.165), 0.28, 0); num.rotation.y = -Math.PI / 2; torso.add(num);
  const head = new THREE.Group(); head.position.y = 1.72; body.add(head);
  const helmet = new THREE.Mesh(new THREE.SphereGeometry(0.15, quality ? 14 : 8, quality ? 10 : 6), G ? white : jersey); helmet.castShadow = true; head.add(helmet);
  const face = new THREE.Mesh(new THREE.SphereGeometry(0.11, 10, 8), G ? dark : skin); face.position.set(0.07, -0.04, 0); head.add(face);
  if (G) { const cage = box(0.04, 0.2, 0.22, dark); cage.position.set(0.15, -0.02, 0); head.add(cage); }
  // Arme
  const arms = [];
  for (const side of [-1, 1]) {
    const sh = new THREE.Group(); sh.position.set(0, 1.58, side * 0.3);
    const arm = box(0.12, 0.5, 0.12, jersey); arm.position.y = -0.25; sh.add(arm);
    const glove = box(0.14, 0.14, 0.14, G ? (side < 0 ? trim : white) : dark); glove.position.y = -0.52; sh.add(glove);
    if (G && side < 0) { glove.scale.set(1.8, 1.8, 1.8); }
    if (G && side > 0) { const blk = box(0.05, 0.35, 0.25, white); blk.position.set(0.08, -0.5, 0); sh.add(blk); }
    body.add(sh); arms.push(sh);
  }
  // Schläger in Weltkoordinaten
  const stick = new THREE.Group();
  const stMat = new THREE.MeshStandardMaterial({ color: G ? 0xe8e1d0 : 0x26282d, roughness: 0.5 });
  const shaft = box(0.035, 0.035, 1, stMat); shaft.position.z = 0.5; // entlang +z, Ursprung oben
  const shaftG = new THREE.Group(); shaftG.add(shaft);
  const bladeM = box(G ? 0.5 : 0.36, G ? 0.12 : 0.07, 0.02, new THREE.MeshStandardMaterial({ color: 0x15171c, roughness: 0.5 }));
  stick.add(shaftG); stick.add(bladeM);
  // Markierung über dem eigenen Mitspieler
  return { root, body, legs, arms, torso, head, stick, shaftG, bladeM, chest, pants };
}

export class Renderer {
  constructor(canvas, settings) {
    this.settings = settings;
    const hq = settings.quality === 'hoch';
    this.hq = hq;
    const r = this.r = new THREE.WebGLRenderer({ canvas, antialias: hq, powerPreference: 'high-performance' });
    r.setPixelRatio(Math.min(window.devicePixelRatio, hq ? 2 : 1));
    r.shadowMap.enabled = hq;
    r.shadowMap.type = THREE.PCFSoftShadowMap;
    r.toneMapping = THREE.ACESFilmicToneMapping;
    r.toneMappingExposure = 1.05;
    const scene = this.scene = new THREE.Scene();
    scene.background = new THREE.Color(0x0a0d14);
    scene.fog = new THREE.Fog(0x0a0d14, 45, 110);
    const pm = new THREE.PMREMGenerator(r);
    scene.environment = pm.fromScene(new RoomEnvironment(), 0.04).texture;
    this.cam = new THREE.PerspectiveCamera(78, 1, 0.05, 300);
    this.buildArena();
    this.players = new Map();
    this.particles();
    this.yaw = 0; this.pitch = -0.5; this.view = 'fp';
    this.shake = 0;
    this.resize();
  }

  buildArena() {
    const S = this.scene, hq = this.hq;
    S.add(new THREE.HemisphereLight(0xdfe8ff, 0x1a1f2a, 0.55));
    const sun = new THREE.DirectionalLight(0xffffff, 1.6);
    sun.position.set(6, 30, 10);
    if (hq) {
      sun.castShadow = true;
      sun.shadow.mapSize.set(2048, 2048);
      const sc = sun.shadow.camera; sc.left = -33; sc.right = 33; sc.top = 16; sc.bottom = -16; sc.near = 5; sc.far = 60;
      sun.shadow.bias = -0.0005;
    }
    S.add(sun);
    for (const x of [-18, 0, 18]) {
      const p = new THREE.PointLight(0xfff4e0, 60, 40, 1.6); p.position.set(x, 14, 0); S.add(p);
    }

    // Eis
    const shape = new THREE.Shape();
    const pp = polyPath(0);
    shape.moveTo(pp[0][0], -pp[0][1]);
    for (const p of pp) shape.lineTo(p[0], -p[1]);
    const ig = new THREE.ShapeGeometry(shape, 24);
    ig.rotateX(-Math.PI / 2);
    const pa = ig.attributes.position, uv = ig.attributes.uv;
    for (let i = 0; i < pa.count; i++) uv.setXY(i, (pa.getX(i) + L) / (2 * L), 1 - (pa.getZ(i) + W) / (2 * W));
    const ice = new THREE.Mesh(ig, new THREE.MeshStandardMaterial({ map: iceTexture(), roughness: 0.12, metalness: 0.0, envMapIntensity: 0.55 }));
    ice.receiveShadow = true;
    S.add(ice);

    // Bande
    const kick = new THREE.MeshStandardMaterial({ color: 0xf2c230, roughness: 0.6, side: THREE.DoubleSide });
    const board = new THREE.MeshStandardMaterial({ map: adTexture(), roughness: 0.5, side: THREE.DoubleSide });
    const cap = new THREE.MeshStandardMaterial({ color: 0x1f6fd6, roughness: 0.4, side: THREE.DoubleSide });
    const add = (g, m, sh) => { const me = new THREE.Mesh(g, m); me.receiveShadow = sh; S.add(me); return me; };
    add(ringGeo(0, 0, 0, 0.2), kick, true);
    const bg = ringGeo(0, 0.2, 0, RINK.BOARD_H - 0.06);
    // UVs für Werbung entlang der Bande
    const bp = bg.attributes.position, buv = [];
    let acc = 0;
    for (let i = 0; i < bp.count; i += 2) {
      if (i > 0) acc += Math.hypot(bp.getX(i) - bp.getX(i - 2), bp.getZ(i) - bp.getZ(i - 2));
      buv.push(acc / 30, 0, acc / 30, 1);
    }
    bg.setAttribute('uv', new THREE.Float32BufferAttribute(buv, 2));
    add(bg, board, true);
    add(ringGeo(0, RINK.BOARD_H - 0.06, 0.18, RINK.BOARD_H - 0.06), cap, false);
    add(ringGeo(0.18, RINK.BOARD_H - 0.06, 0.18, 0), new THREE.MeshStandardMaterial({ color: 0x1a2030, side: THREE.DoubleSide }), false);
    const glass = new THREE.MeshPhysicalMaterial({ color: 0xcfe6ff, transparent: true, opacity: 0.1, roughness: 0.05, metalness: 0, side: THREE.DoubleSide, depthWrite: false });
    add(ringGeo(0.05, RINK.BOARD_H, 0.05, RINK.BOARD_H + RINK.GLASS_H), glass, false);
    // Glas-Pfosten
    const postM = new THREE.MeshStandardMaterial({ color: 0xbfc8d4, metalness: 0.6, roughness: 0.3 });
    const gp = polyPath(0.06);
    for (let i = 0; i < gp.length; i += 2) {
      const m = new THREE.Mesh(new THREE.BoxGeometry(0.05, RINK.GLASS_H, 0.05), postM);
      m.position.set(gp[i][0], RINK.BOARD_H + RINK.GLASS_H / 2, gp[i][1]); S.add(m);
    }

    // Boden außen
    const floor = new THREE.Mesh(new THREE.PlaneGeometry(160, 120), new THREE.MeshStandardMaterial({ color: 0x151a24, roughness: 0.9 }));
    floor.rotation.x = -Math.PI / 2; floor.position.y = -0.02; S.add(floor);

    // Tribünen + Publikum
    const rows = hq ? 14 : 9;
    const standM = new THREE.MeshStandardMaterial({ color: 0x272e3d, roughness: 0.9, side: THREE.DoubleSide });
    const riserM = new THREE.MeshStandardMaterial({ color: 0x1b2130, roughness: 0.9, side: THREE.DoubleSide });
    const crowdPts = [];
    for (let k = 0; k < rows; k++) {
      const o0 = 2.4 + k * 0.95, h = 1.6 + k * 0.55;
      add(ringGeo(o0, h, o0 + 0.95, h), standM, false);
      add(ringGeo(o0, h - 0.55, o0, h), riserM, false);
      const path = rinkPath(o0 + 0.45, 0.62);
      for (const p of path) if (Math.random() < 0.86) crowdPts.push([p[0], h, p[1]]);
    }
    add(ringGeo(2.4, 1.05, 2.4, 1.6), riserM, false);
    add(ringGeo(0.2, 1.05, 2.4, 1.05), standM, false);
    const cols = crowdColors();
    const bodyG = new THREE.BoxGeometry(0.42, 0.62, 0.42), headG = new THREE.SphereGeometry(0.13, 6, 5);
    const bodyI = new THREE.InstancedMesh(bodyG, new THREE.MeshStandardMaterial({ roughness: 0.9 }), crowdPts.length);
    const headI = new THREE.InstancedMesh(headG, new THREE.MeshStandardMaterial({ color: 0xd7ad8e, roughness: 0.9 }), crowdPts.length);
    const m4 = new THREE.Matrix4(), col = new THREE.Color();
    crowdPts.forEach((p, i) => {
      const jx = (Math.random() - 0.5) * 0.12;
      m4.makeTranslation(p[0] + jx, p[1] + 0.31, p[2]); bodyI.setMatrixAt(i, m4);
      bodyI.setColorAt(i, col.setHex(cols[(Math.random() * cols.length) | 0]).multiplyScalar(0.7 + Math.random() * 0.4));
      m4.makeTranslation(p[0] + jx, p[1] + 0.75, p[2]); headI.setMatrixAt(i, m4);
    });
    this.crowd = { bodyI, headI, pts: crowdPts, base: crowdPts.map((p) => p[1]), phase: crowdPts.map(() => Math.random() * 6.28), excite: 0 };
    S.add(bodyI); S.add(headI);

    // Dach mit Lichtbalken
    const roof = new THREE.Mesh(new THREE.PlaneGeometry(120, 90), new THREE.MeshStandardMaterial({ color: 0x07090e, side: THREE.DoubleSide }));
    roof.rotation.x = Math.PI / 2; roof.position.y = 18; S.add(roof);
    const lampM = new THREE.MeshBasicMaterial({ color: 0xfff6e0 });
    for (const x of [-24, -12, 0, 12, 24]) for (const z of [-7, 7]) {
      const l = new THREE.Mesh(new THREE.BoxGeometry(5, 0.2, 0.7), lampM); l.position.set(x, 17.5, z); S.add(l);
    }
    // Banner unter dem Dach
    for (const [x, c] of [[-26, 0x1f6fd6], [26, 0xd63a2f], [-20, 0xf2b13a], [20, 0xf2f4f7]]) {
      const b = new THREE.Mesh(new THREE.PlaneGeometry(2.2, 4), new THREE.MeshStandardMaterial({ color: c, side: THREE.DoubleSide }));
      b.position.set(x, 14.5, 17); S.add(b);
    }

    // Tore
    for (const side of [1, -1]) this.buildGoal(side);

    // Videowürfel
    const jc = document.createElement('canvas'); jc.width = 512; jc.height = 256;
    this.jumboCtx = jc.getContext('2d');
    this.jumboTex = new THREE.CanvasTexture(jc); this.jumboTex.colorSpace = THREE.SRGBColorSpace;
    const jm = new THREE.MeshBasicMaterial({ map: this.jumboTex });
    const dm = new THREE.MeshStandardMaterial({ color: 0x111319 });
    const jumbo = new THREE.Mesh(new THREE.BoxGeometry(5.2, 2.6, 5.2), [jm, jm, dm, dm, jm, jm]);
    jumbo.position.set(0, 12.5, 0); S.add(jumbo);
    this.jumboKey = '';

    // Puck
    const puckG = new THREE.CylinderGeometry(0.058, 0.058, 0.032, 20);
    this.puck = new THREE.Mesh(puckG, new THREE.MeshStandardMaterial({ color: 0x0b0b0d, roughness: 0.35 }));
    this.puck.castShadow = true;
    S.add(this.puck);
    const mc = document.createElement('canvas'); mc.width = mc.height = 64;
    const mg = mc.getContext('2d');
    mg.fillStyle = '#ffd34d'; mg.strokeStyle = '#1b1b1f'; mg.lineWidth = 5;
    mg.beginPath(); mg.moveTo(12, 14); mg.lineTo(52, 14); mg.lineTo(32, 50); mg.closePath(); mg.stroke(); mg.fill();
    this.marker = new THREE.Sprite(new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(mc), depthTest: false, transparent: true }));
    this.marker.renderOrder = 10;
    S.add(this.marker);
  }

  buildGoal(side) {
    const S = this.scene;
    const red = new THREE.MeshStandardMaterial({ color: 0xd0202a, roughness: 0.35, metalness: 0.3 });
    const g = new THREE.Group();
    const r = 0.03;
    const post = (h) => new THREE.Mesh(new THREE.CylinderGeometry(r, r, h, 10), red);
    for (const z of [-GOAL_HW, GOAL_HW]) { const p = post(GOAL_H); p.position.set(0, GOAL_H / 2, z); p.castShadow = true; g.add(p); }
    const bar = post(GOAL_HW * 2); bar.rotation.x = Math.PI / 2; bar.position.set(0, GOAL_H, 0); g.add(bar);
    const base = new THREE.Mesh(new THREE.TorusGeometry(GOAL_HW, 0.02, 6, 24, Math.PI), new THREE.MeshStandardMaterial({ color: 0xf2f2f2 }));
    base.rotation.x = -Math.PI / 2; base.rotation.z = -Math.PI / 2; base.scale.set(1, GOAL_D / GOAL_HW, 1); base.position.y = 0.02; g.add(base);
    const netM = new THREE.MeshStandardMaterial({ map: netTexture(), transparent: true, opacity: 0.85, side: THREE.DoubleSide, depthWrite: false, alphaTest: 0.05 });
    const back = new THREE.Mesh(new THREE.PlaneGeometry(GOAL_HW * 2, GOAL_H), netM);
    back.rotation.y = Math.PI / 2; back.position.set(GOAL_D, GOAL_H / 2, 0); g.add(back);
    for (const z of [-GOAL_HW, GOAL_HW]) {
      const sd = new THREE.Mesh(new THREE.PlaneGeometry(GOAL_D, GOAL_H), netM);
      sd.position.set(GOAL_D / 2, GOAL_H / 2, z); g.add(sd);
    }
    const top = new THREE.Mesh(new THREE.PlaneGeometry(GOAL_D, GOAL_HW * 2), netM);
    top.rotation.x = -Math.PI / 2; top.position.set(GOAL_D / 2, GOAL_H, 0); g.add(top);
    // Torlampe
    const lamp = new THREE.Mesh(new THREE.SphereGeometry(0.25, 12, 8), new THREE.MeshBasicMaterial({ color: 0x501010 }));
    lamp.position.set(GOAL_D + 2.4, RINK.BOARD_H + RINK.GLASS_H + 0.5, 0); g.add(lamp);
    g.position.set(side * GOAL_X, 0, 0);
    if (side < 0) g.rotation.y = Math.PI;
    S.add(g);
    (this.lamps ||= {})[side] = lamp;
  }

  particles() {
    const N = 300;
    this.pN = N; this.pI = 0;
    this.pPos = new Float32Array(N * 3); this.pVel = new Float32Array(N * 3); this.pLife = new Float32Array(N);
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(this.pPos, 3));
    this.pts = new THREE.Points(g, new THREE.PointsMaterial({ color: 0xeaf6ff, size: 0.06, transparent: true, opacity: 0.9, depthWrite: false }));
    this.pts.frustumCulled = false;
    this.scene.add(this.pts);
    for (let i = 0; i < N; i++) this.pPos[i * 3 + 1] = -10;
  }

  spray(x, z, vx, vz, n = 10, up = 1.2) {
    for (let k = 0; k < n; k++) {
      const i = this.pI = (this.pI + 1) % this.pN;
      this.pPos[i * 3] = x + (Math.random() - 0.5) * 0.3; this.pPos[i * 3 + 1] = 0.03; this.pPos[i * 3 + 2] = z + (Math.random() - 0.5) * 0.3;
      this.pVel[i * 3] = vx * (0.3 + Math.random() * 0.5) + (Math.random() - 0.5) * 1.5;
      this.pVel[i * 3 + 1] = Math.random() * up + 0.3;
      this.pVel[i * 3 + 2] = vz * (0.3 + Math.random() * 0.5) + (Math.random() - 0.5) * 1.5;
      this.pLife[i] = 0.5 + Math.random() * 0.4;
    }
  }

  updateParticles(dt) {
    for (let i = 0; i < this.pN; i++) {
      if (this.pLife[i] <= 0) continue;
      this.pLife[i] -= dt;
      this.pVel[i * 3 + 1] -= 6 * dt;
      this.pPos[i * 3] += this.pVel[i * 3] * dt; this.pPos[i * 3 + 1] += this.pVel[i * 3 + 1] * dt; this.pPos[i * 3 + 2] += this.pVel[i * 3 + 2] * dt;
      if (this.pPos[i * 3 + 1] < 0.01) { this.pPos[i * 3 + 1] = 0.01; this.pVel[i * 3] *= 0.8; this.pVel[i * 3 + 2] *= 0.8; }
      if (this.pLife[i] <= 0) this.pPos[i * 3 + 1] = -10;
    }
    this.pts.geometry.attributes.position.needsUpdate = true;
  }

  setMatch(m) {
    for (const p of this.players.values()) { this.scene.remove(p.root); this.scene.remove(p.stick); }
    this.players.clear();
    this.m = m;
    for (const s of m.skaters) {
      const p = makePlayer(s, this.hq);
      this.scene.add(p.root); this.scene.add(p.stick);
      this.players.set(s, p);
    }
  }

  resize() {
    const w = window.innerWidth, h = window.innerHeight;
    this.r.setSize(w, h, false);
    this.cam.aspect = w / h;
    this.cam.fov = w / h < 1 ? 92 : 78;
    this.cam.updateProjectionMatrix();
  }

  updateJumbo(m) {
    const mm = Math.floor(m.clock / 60), ss = Math.floor(m.clock % 60);
    const per = m.ot ? 'VERL.' : m.period + '. DRITTEL';
    const key = `${m.score[0]}:${m.score[1]} ${mm}:${ss} ${per} ${m.phase}`;
    if (key === this.jumboKey) return;
    this.jumboKey = key;
    const g = this.jumboCtx;
    g.fillStyle = '#05070b'; g.fillRect(0, 0, 512, 256);
    g.textAlign = 'center'; g.textBaseline = 'middle';
    if (m.phase === 'goal' && Math.floor(m.phaseT * 3) % 2 === 0) {
      g.fillStyle = m.lastGoal && m.lastGoal.team === 0 ? TEAMS[0].css : TEAMS[1].css;
      g.font = '900 120px system-ui,sans-serif'; g.fillText('TOR!', 256, 128);
    } else {
      g.font = '800 44px system-ui,sans-serif';
      g.fillStyle = TEAMS[0].css; g.fillText(TEAMS[0].short, 100, 60);
      g.fillStyle = TEAMS[1].css; g.fillText(TEAMS[1].short, 412, 60);
      g.fillStyle = '#ffd34d'; g.font = '900 110px system-ui,sans-serif';
      g.fillText(`${m.score[0]}  ${m.score[1]}`, 256, 140);
      g.font = '700 36px ui-monospace,monospace'; g.fillStyle = '#e8eef7';
      g.fillText(`${mm}:${String(ss).padStart(2, '0')}  ${per}`, 256, 220);
    }
    this.jumboTex.needsUpdate = true;
  }

  render(m, dt, alpha = 1) {
    const hs = m.humanSk;
    const tp = this.view === 'tp' || !hs;
    for (const [s, p] of this.players) {
      const own = s === hs && !tp;
      p.root.position.set(s.pos.x, 0, s.pos.z);
      p.root.rotation.y = -s.face;
      const spd = Math.hypot(s.vel.x, s.vel.z);
      const lean = s.isG ? (s.butterfly ? 0.25 : 0.32) : Math.min(0.45, 0.12 + spd * 0.035);
      p.body.rotation.z = -lean;
      p.body.position.y = 0;
      if (s.stun > 0) { p.body.rotation.z = -1.35; p.body.position.y = -0.35; }
      if (s.isG && (s.butterfly || s.diveT > 0)) {
        p.body.position.y = -0.38;
        p.legs[0].rotation.x = 1.2; p.legs[1].rotation.x = -1.2;
        if (s.diveT > 0) { p.root.rotation.x = s.diveDir * 0.9 * Math.sign(Math.cos(s.face)); }
      } else {
        p.root.rotation.x = 0;
        const sw = Math.sin(s.stride * 2.1) * Math.min(0.55, spd * 0.07);
        p.legs[0].rotation.set(0, 0, sw); p.legs[1].rotation.set(0, 0, -sw);
        p.legs[0].rotation.x = -0.12 - Math.abs(sw) * 0.3; p.legs[1].rotation.x = 0.12 + Math.abs(sw) * 0.3;
      }
      p.arms[0].rotation.z = 0.9; p.arms[1].rotation.z = 0.7;
      p.arms[0].rotation.x = 0.25; p.arms[1].rotation.x = -0.15;
      p.torso.visible = p.head.visible = !own;
      p.arms[0].visible = p.arms[1].visible = !own;
      p.pants.visible = !own;
      p.legs[0].visible = p.legs[1].visible = !own;
      // Schläger
      const b = s.blade();
      const f = { x: Math.cos(s.face), z: Math.sin(s.face) };
      const rt = { x: -f.z, z: f.x };
      let bx = b.x, bz = b.z, by = 0.04;
      if (s.isG) { by = s.butterfly ? 0.06 : 0.06; }
      if (s.stun > 0) { bx = s.pos.x + f.x * 0.8 + rt.x * 0.6; bz = s.pos.z + f.z * 0.8 + rt.z * 0.6; }
      const hand = own
        ? new THREE.Vector3(s.pos.x + f.x * 0.25 + rt.x * 0.28, 1.0, s.pos.z + f.z * 0.25 + rt.z * 0.28)
        : new THREE.Vector3(s.pos.x + f.x * 0.25 + rt.x * 0.22, s.isG ? (s.butterfly ? 0.55 : 0.85) : 1.12 - lean * 0.6, s.pos.z + f.z * 0.25 + rt.z * 0.22);
      const bl = new THREE.Vector3(bx, by, bz);
      p.stick.position.copy(hand);
      const d = bl.clone().sub(hand);
      const len = d.length();
      p.shaftG.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), d.clone().normalize());
      p.shaftG.scale.set(1, 1, len);
      p.bladeM.position.copy(d);
      p.bladeM.rotation.set(0, -s.face, 0);
    }
    // Puck
    const P = m.puck;
    this.puck.position.set(P.pos.x, P.pos.y + 0.016, P.pos.z);
    const cp = this.cam.position;
    const pd = Math.hypot(P.pos.x - cp.x, P.pos.z - cp.z);
    this.marker.visible = this.settings.marker && pd > 9 && !(hs && P.owner === hs) && m.phase !== 'goal';
    if (this.marker.visible) {
      const sc = 0.025 * pd;
      this.marker.scale.set(sc, sc, sc);
      this.marker.position.set(P.pos.x, P.pos.y + 0.35 + sc * 0.6, P.pos.z);
    }
    // Torlampen
    for (const side of [1, -1]) {
      const on = m.phase === 'goal' && m.puck.inNet === side && Math.floor(m.phaseT * 4) % 2 === 0;
      this.lamps[side].material.color.setHex(on ? 0xff2a2a : 0x501010);
    }
    // Publikum
    const C = this.crowd;
    C.excite = Math.max(0, C.excite - dt * 0.35);
    if (C.excite > 0.02 || !C.calm) {
      const m4 = new THREE.Matrix4(), t = performance.now() / 1000;
      for (let i = 0; i < C.pts.length; i++) {
        const p = C.pts[i];
        const j = Math.max(0, Math.sin(t * 9 + C.phase[i])) * 0.22 * C.excite;
        m4.makeTranslation(p[0], C.base[i] + 0.31 + j, p[2]); C.bodyI.setMatrixAt(i, m4);
        m4.makeTranslation(p[0], C.base[i] + 0.75 + j, p[2]); C.headI.setMatrixAt(i, m4);
      }
      C.bodyI.instanceMatrix.needsUpdate = true; C.headI.instanceMatrix.needsUpdate = true;
      C.calm = C.excite <= 0.02;
    }
    this.updateParticles(dt);
    this.updateJumbo(m);
    this.updateCamera(m, dt);
    this.r.render(this.scene, this.cam);
  }

  updateCamera(m, dt) {
    const hs = m.humanSk, cam = this.cam;
    this.shake = Math.max(0, this.shake - dt * 2.5);
    const sh = this.shake * this.shake;
    if (!hs) {
      // Menü-Hintergrund: langsame Fahrt um das Feld
      const t = performance.now() / 1000 * 0.05;
      cam.position.set(Math.cos(t) * 30, 11, Math.sin(t) * 20);
      cam.lookAt(m.puck.pos.x * 0.3, 0, m.puck.pos.z * 0.3);
      return;
    }
    if (m.phase === 'goal' && m.phaseT > 0.6) {
      // Torjubel: Blick aufs Tor
      const side = m.puck.inNet || 1;
      const a = m.phaseT * 0.25;
      cam.position.set(side * (GOAL_X - 6 - Math.cos(a)), 2.6, Math.sin(a) * 4);
      cam.lookAt(side * GOAL_X, 0.6, 0);
      return;
    }
    const f = { x: Math.cos(this.yaw), z: Math.sin(this.yaw) };
    if (this.view === 'tp') {
      cam.position.set(hs.pos.x - f.x * 4.2, 2.7, hs.pos.z - f.z * 4.2);
      const c = new THREE.Vector3(hs.pos.x + f.x * 4, 0.6 + Math.sin(this.pitch + 0.42) * 6, hs.pos.z + f.z * 4);
      cam.lookAt(c);
      return;
    }
    const spd = Math.hypot(hs.vel.x, hs.vel.z);
    const bob = hs.isG ? 0 : Math.sin(hs.stride * 2.1) * Math.min(0.035, spd * 0.004);
    let eyeY = hs.isG ? (hs.butterfly ? 1.0 : 1.38) : 1.62;
    if (hs.stun > 0) eyeY = 0.6;
    cam.position.set(hs.pos.x + f.x * 0.12, eyeY + bob, hs.pos.z + f.z * 0.12);
    const cp = Math.cos(this.pitch);
    cam.lookAt(cam.position.x + f.x * cp + (Math.random() - 0.5) * sh * 0.04, cam.position.y + Math.sin(this.pitch) + (Math.random() - 0.5) * sh * 0.04, cam.position.z + f.z * cp);
    const fovT = (window.innerWidth / window.innerHeight < 1 ? 92 : 78) + (hs.input.sprint && spd > 8 ? 5 : 0);
    if (Math.abs(cam.fov - fovT) > 0.1) { cam.fov += (fovT - cam.fov) * Math.min(1, dt * 4); cam.updateProjectionMatrix(); }
  }

  // Zielpunkt des Fadenkreuzes: Schnitt mit der Torebene oder mit dem Eis
  aimPoint(hs) {
    const cam = this.cam;
    const dir = new THREE.Vector3(); cam.getWorldDirection(dir);
    const o = cam.position;
    const gx = hs.dir * GOAL_X;
    let t = Infinity;
    if (Math.abs(dir.x) > 1e-4) { const tg = (gx - o.x) / dir.x; if (tg > 0) t = tg; }
    if (dir.y < -1e-4) { const ti = -o.y / dir.y; if (ti < t) t = ti; }
    if (!isFinite(t)) t = 40;
    t = Math.min(t, 45);
    return { x: o.x + dir.x * t, y: Math.max(0.02, o.y + dir.y * t), z: o.z + dir.z * t, dir };
  }
}

export { PHYS };
