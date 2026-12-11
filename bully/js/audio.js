// Bully – alle Geräusche werden mit WebAudio erzeugt (keine Dateien nötig).
export class Sfx {
  constructor() { this.ctx = null; this.on = true; this.last = {}; }

  init() {
    if (this.ctx) { if (this.ctx.state === 'suspended') this.ctx.resume(); return; }
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    const c = this.ctx = new AC();
    this.master = c.createGain(); this.master.gain.value = this.on ? 0.8 : 0; this.master.connect(c.destination);
    const len = c.sampleRate * 2;
    this.noise = c.createBuffer(1, len, c.sampleRate);
    const d = this.noise.getChannelData(0);
    let b = 0;
    for (let i = 0; i < len; i++) { const w = Math.random() * 2 - 1; b = (b + 0.02 * w) / 1.02; d[i] = i % 2 ? w : b * 3.5; }
    // Publikum: dauerhaftes, gefiltertes Rauschen
    const src = c.createBufferSource(); src.buffer = this.noise; src.loop = true;
    const f = c.createBiquadFilter(); f.type = 'bandpass'; f.frequency.value = 700; f.Q.value = 0.5;
    this.crowdG = c.createGain(); this.crowdG.gain.value = 0.05;
    src.connect(f); f.connect(this.crowdG); this.crowdG.connect(this.master); src.start();
  }

  setOn(v) { this.on = v; if (this.master) this.master.gain.value = v ? 0.8 : 0; }

  crowd(level) {
    if (!this.ctx) return;
    this.crowdG.gain.setTargetAtTime(0.04 + level * 0.22, this.ctx.currentTime, 0.4);
  }

  throttle(k, ms) {
    const t = performance.now();
    if (this.last[k] && t - this.last[k] < ms) return true;
    this.last[k] = t; return false;
  }

  burst({ freq = 2000, q = 1, type = 'bandpass', dur = 0.08, vol = 0.5, attack = 0.002 }) {
    const c = this.ctx; if (!c) return;
    const s = c.createBufferSource(); s.buffer = this.noise;
    const f = c.createBiquadFilter(); f.type = type; f.frequency.value = freq; f.Q.value = q;
    const g = c.createGain(); const t = c.currentTime;
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vol, t + attack); g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    s.connect(f); f.connect(g); g.connect(this.master);
    s.start(t, Math.random() * 1.5); s.stop(t + dur + 0.05);
  }

  tone({ freq = 440, type = 'sine', dur = 0.2, vol = 0.3, slide = 0, delay = 0 }) {
    const c = this.ctx; if (!c) return;
    const o = c.createOscillator(); o.type = type; const t = c.currentTime + delay;
    o.frequency.setValueAtTime(freq, t); if (slide) o.frequency.exponentialRampToValueAtTime(freq * slide, t + dur);
    const g = c.createGain(); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vol, t + 0.01); g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    o.connect(g); g.connect(this.master); o.start(t); o.stop(t + dur + 0.05);
  }

  // Lautstärke nach Entfernung zur Kamera
  play(type, v = 1, near = 1) {
    if (!this.ctx || !this.on) return;
    const k = Math.max(0.15, near);
    switch (type) {
      case 'shot': this.burst({ freq: 1800, q: 0.8, dur: 0.09, vol: 0.5 * k * Math.min(1, v / 25 + 0.3) }); this.burst({ freq: 300, q: 1, dur: 0.06, vol: 0.4 * k }); break;
      case 'pass': this.burst({ freq: 1500, q: 1.2, dur: 0.06, vol: 0.28 * k }); break;
      case 'pickup': if (!this.throttle('pk', 120)) this.burst({ freq: 1100, q: 2, dur: 0.04, vol: 0.16 * k }); break;
      case 'board': if (!this.throttle('bd', 60)) { this.burst({ freq: 160, q: 0.7, type: 'lowpass', dur: 0.22, vol: Math.min(0.7, 0.12 + v * 0.05) * k }); } break;
      case 'glass': this.burst({ freq: 2600, q: 3, dur: 0.18, vol: 0.3 * k }); break;
      case 'post': this.tone({ freq: 1850, dur: 0.6, vol: 0.32 * k }); this.tone({ freq: 2770, dur: 0.4, vol: 0.12 * k }); break;
      case 'save': this.burst({ freq: 500, q: 0.8, type: 'lowpass', dur: 0.12, vol: 0.45 * k }); break;
      case 'check': this.burst({ freq: 120, q: 0.6, type: 'lowpass', dur: 0.3, vol: 0.7 * k }); this.burst({ freq: 900, q: 0.6, dur: 0.1, vol: 0.25 * k }); break;
      case 'scrape': if (!this.throttle('sc', 260)) this.burst({ freq: 5000, q: 0.6, type: 'highpass', dur: 0.25, vol: 0.09 * k, attack: 0.03 }); break;
      case 'poke': this.burst({ freq: 2200, q: 2, dur: 0.04, vol: 0.12 * k }); break;
      case 'whistle':
        for (let i = 0; i < 2; i++) this.tone({ freq: 2900 + i * 180, type: 'sine', dur: 0.55, vol: 0.12 });
        this.tone({ freq: 3080, type: 'square', dur: 0.5, vol: 0.02 });
        break;
      case 'horn':
        for (const f of [174, 220, 261]) this.tone({ freq: f, type: 'sawtooth', dur: 2.4, vol: 0.09 });
        break;
      case 'tick': this.tone({ freq: 880, dur: 0.06, vol: 0.08 }); break;
      case 'drop': this.burst({ freq: 900, q: 1.5, dur: 0.05, vol: 0.2 }); break;
    }
  }
}
