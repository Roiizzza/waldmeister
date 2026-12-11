// Bully – Eingaben: Maus + Tastatur (Pointer Lock) und Touch (virtueller Stick + Knöpfe).
const KEYMAP = {
  KeyW: 'fwd', ArrowUp: 'fwd', KeyS: 'back', ArrowDown: 'back', KeyA: 'left', ArrowLeft: 'left', KeyD: 'right', ArrowRight: 'right',
  ShiftLeft: 'sprint', ShiftRight: 'sprint', Space: 'check', KeyE: 'pass', KeyQ: 'call', KeyF: 'shoot', KeyV: 'view', KeyP: 'pause', Escape: 'pause', KeyC: 'call',
};

export class Input {
  constructor(canvas) {
    this.canvas = canvas;
    this.held = new Set(); this.downs = new Set(); this.ups = new Set();
    this.dx = 0; this.dy = 0;
    this.stick = { x: 0, y: 0 };
    this.touch = window.matchMedia('(pointer: coarse)').matches;
    this.locked = false;
    this.enabled = false;

    addEventListener('keydown', (e) => {
      const a = KEYMAP[e.code];
      if (!a) return;
      if (this.enabled && (e.code === 'Space' || e.code.startsWith('Arrow'))) e.preventDefault();
      if (e.repeat) return;
      this.press(a);
    });
    addEventListener('keyup', (e) => { const a = KEYMAP[e.code]; if (a) this.release(a); });
    addEventListener('blur', () => { for (const a of [...this.held]) this.release(a); });

    canvas.addEventListener('mousedown', (e) => {
      if (this.touch || e.pointerType === 'touch') return;
      if (!this.locked && this.enabled) { this.lock(); return; }
      if (e.button === 0) this.press('shoot');
      if (e.button === 2) this.press('pass');
    });
    addEventListener('mouseup', (e) => {
      if (e.button === 0) this.release('shoot');
      if (e.button === 2) this.release('pass');
    });
    canvas.addEventListener('contextmenu', (e) => e.preventDefault());
    addEventListener('mousemove', (e) => {
      if (!this.locked) return;
      this.dx += e.movementX; this.dy += e.movementY;
    });
    document.addEventListener('pointerlockchange', () => {
      this.locked = document.pointerLockElement === canvas;
      if (!this.locked && this.onUnlock) this.onUnlock();
    });
    this.setupTouch();
  }

  lock() {
    if (this.touch) return;
    const p = this.canvas.requestPointerLock && this.canvas.requestPointerLock({ unadjustedMovement: true });
    if (p && p.catch) p.catch(() => this.canvas.requestPointerLock());
  }
  unlock() { if (document.pointerLockElement) document.exitPointerLock(); }

  press(a) { if (!this.held.has(a)) { this.held.add(a); this.downs.add(a); } }
  release(a) { if (this.held.has(a)) { this.held.delete(a); this.ups.add(a); } }
  hold(a) { return this.held.has(a); }
  down(a) { return this.downs.has(a); }
  up(a) { return this.ups.has(a); }
  endFrame() { this.downs.clear(); this.ups.clear(); this.dx = 0; this.dy = 0; }

  moveVec() {
    let x = (this.hold('right') ? 1 : 0) - (this.hold('left') ? 1 : 0);
    let y = (this.hold('fwd') ? 1 : 0) - (this.hold('back') ? 1 : 0);
    if (this.stick.x || this.stick.y) { x = this.stick.x; y = this.stick.y; }
    const l = Math.hypot(x, y);
    if (l > 1) { x /= l; y /= l; }
    return { x, y };
  }

  setupTouch() {
    const ui = document.getElementById('touch');
    if (!ui) return;
    const zone = document.getElementById('stickZone'), knob = document.getElementById('knob'), base = document.getElementById('stickBase');
    const look = document.getElementById('lookZone');
    let sid = null, ox = 0, oy = 0, lid = null, lx = 0, ly = 0;
    const R = 62;
    zone.addEventListener('pointerdown', (e) => {
      this.touch = true;
      sid = e.pointerId; ox = e.clientX; oy = e.clientY;
      base.style.left = ox + 'px'; base.style.top = oy + 'px'; base.classList.add('on');
      zone.setPointerCapture(e.pointerId);
    });
    zone.addEventListener('pointermove', (e) => {
      if (e.pointerId !== sid) return;
      let dx = e.clientX - ox, dy = e.clientY - oy;
      const l = Math.hypot(dx, dy);
      if (l > R) { dx = dx / l * R; dy = dy / l * R; }
      knob.style.transform = `translate(${dx}px,${dy}px)`;
      this.stick.x = dx / R; this.stick.y = -dy / R;
      const sl = Math.hypot(this.stick.x, this.stick.y);
      if (sl > 0.97) this.press('sprint'); else this.release('sprint');
    });
    const endStick = (e) => {
      if (e.pointerId !== sid) return;
      sid = null; this.stick.x = this.stick.y = 0; knob.style.transform = ''; base.classList.remove('on');
      this.release('sprint');
    };
    zone.addEventListener('pointerup', endStick); zone.addEventListener('pointercancel', endStick);
    look.addEventListener('pointerdown', (e) => { lid = e.pointerId; lx = e.clientX; ly = e.clientY; look.setPointerCapture(e.pointerId); });
    look.addEventListener('pointermove', (e) => {
      if (e.pointerId !== lid) return;
      this.dx += (e.clientX - lx) * 2.2; this.dy += (e.clientY - ly) * 2.2;
      lx = e.clientX; ly = e.clientY;
    });
    const endLook = (e) => { if (e.pointerId === lid) lid = null; };
    look.addEventListener('pointerup', endLook); look.addEventListener('pointercancel', endLook);
    for (const b of ui.querySelectorAll('[data-act]')) {
      const a = b.dataset.act;
      b.addEventListener('pointerdown', (e) => { e.preventDefault(); e.stopPropagation(); b.setPointerCapture(e.pointerId); b.classList.add('on'); this.press(a); });
      const up = (e) => { e.preventDefault(); b.classList.remove('on'); this.release(a); };
      b.addEventListener('pointerup', up); b.addEventListener('pointercancel', up);
    }
  }
}
