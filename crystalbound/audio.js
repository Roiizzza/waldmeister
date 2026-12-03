/* Web Audio Engine: Prozedurale Zonen-Tempelmusik + mehrschichtige Soundeffekte (separat regelbar). */
(function (G) {
  let ac = null;
  let sfxMuted = false;
  let musicMuted = false;
  let currentZone = 'stone';
  let musicTimer = null;
  let stepIdx = 0;
  let musicActive = false;

  const ZONES = {
    stone:   { tempo: 620, bass: [146.83, 110.00, 130.81, 110.00], notes: [293.66, 349.23, 392.00, 440.00, 523.25, 587.33], wave: 'triangle', vol: 0.028 },
    vault:   { tempo: 560, bass: [146.83, 130.81, 116.54, 110.00], notes: [293.66, 349.23, 440.00, 466.16, 523.25, 587.33], wave: 'triangle', vol: 0.028 },
    ice:     { tempo: 660, bass: [220.00, 164.81, 196.00, 164.81], notes: [440.00, 523.25, 659.25, 739.99, 880.00, 987.77], wave: 'sine', vol: 0.024 },
    water:   { tempo: 640, bass: [196.00, 146.83, 164.81, 146.83], notes: [392.00, 440.00, 493.88, 587.33, 659.25, 783.99], wave: 'sine', vol: 0.025 },
    color:   { tempo: 520, bass: [164.81, 146.83, 130.81, 146.83], notes: [329.63, 392.00, 440.00, 493.88, 587.33, 659.25], wave: 'triangle', vol: 0.026 },
    ruin:    { tempo: 540, bass: [164.81, 130.81, 123.47, 146.83], notes: [329.63, 392.00, 440.00, 493.88, 587.33, 659.25], wave: 'triangle', vol: 0.025 },
    barrier: { tempo: 480, bass: [130.81, 146.83, 164.81, 146.83], notes: [329.63, 392.00, 493.88, 523.25, 659.25, 783.99], wave: 'triangle', vol: 0.026 },
    wind:    { tempo: 500, bass: [196.00, 174.61, 164.81, 146.83], notes: [392.00, 440.00, 523.25, 587.33, 659.25, 783.99], wave: 'sine', vol: 0.025 },
    lava:    { tempo: 440, bass: [110.00, 116.54, 130.81, 110.00], notes: [220.00, 261.63, 293.66, 329.63, 392.00, 440.00], wave: 'triangle', vol: 0.027 },
    portal:  { tempo: 580, bass: [164.81, 196.00, 220.00, 146.83], notes: [493.88, 587.33, 659.25, 739.99, 880.00, 987.77], wave: 'sine', vol: 0.024 },
    citadel: { tempo: 460, bass: [130.81, 146.83, 196.00, 164.81], notes: [523.25, 587.33, 659.25, 783.99, 987.77, 1046.5], wave: 'triangle', vol: 0.026 },
    shrine:  { tempo: 600, bass: [130.81, 164.81, 196.00, 146.83], notes: [523.25, 659.25, 783.99, 987.77, 1046.5, 1174.7], wave: 'sine', vol: 0.026 },
    boss:    { tempo: 270, bass: [73.42, 73.42, 87.31, 82.41],     notes: [293.66, 311.13, 349.23, 440.00, 466.16, 587.33], wave: 'sawtooth', vol: 0.022 }
  };

  function ensure() {
    try {
      ac = ac || new (window.AudioContext || window.webkitAudioContext)();
      if (ac.state === 'suspended') ac.resume();
      return ac;
    } catch (e) { return null; }
  }

  function tone(freq, dur, type = 'triangle', vol = 0.05, delay = 0, slideTo = null, lowpass = 0) {
    if (sfxMuted) return;
    const ctx = ensure();
    if (!ctx) return;
    try {
      const t = ctx.currentTime + delay;
      const o = ctx.createOscillator();
      const g = ctx.createGain();
      o.type = type;
      o.frequency.setValueAtTime(freq, t);
      if (slideTo) o.frequency.exponentialRampToValueAtTime(slideTo, t + dur);
      g.gain.setValueAtTime(0.0001, t);
      g.gain.linearRampToValueAtTime(vol, t + Math.min(0.015, dur * 0.25));
      g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      if (lowpass > 0) {
        const f = ctx.createBiquadFilter();
        f.type = 'lowpass';
        f.frequency.value = lowpass;
        o.connect(f); f.connect(g);
      } else {
        o.connect(g);
      }
      g.connect(ctx.destination);
      o.start(t);
      o.stop(t + dur + 0.03);
    } catch (e) {}
  }

  function musicNote(freq, dur, wave, vol, cutoff = 1100) {
    if (musicMuted || !ac || ac.state !== 'running') return;
    try {
      const t = ac.currentTime;
      const o = ac.createOscillator();
      const f = ac.createBiquadFilter();
      const g = ac.createGain();
      o.type = wave;
      o.frequency.setValueAtTime(freq, t);
      f.type = 'lowpass';
      f.frequency.setValueAtTime(cutoff, t);
      g.gain.setValueAtTime(0.0001, t);
      g.gain.linearRampToValueAtTime(vol, t + 0.06);
      g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      o.connect(f); f.connect(g); g.connect(ac.destination);
      o.start(t);
      o.stop(t + dur + 0.04);
    } catch (e) {}
  }

  function noiseBurst(dur, vol = 0.04, filterFreq = 900, delay = 0) {
    if (sfxMuted) return;
    const ctx = ensure();
    if (!ctx) return;
    try {
      const sr = ctx.sampleRate;
      const len = Math.max(1, Math.floor(sr * dur));
      const buf = ctx.createBuffer(1, len, sr);
      const data = buf.getChannelData(0);
      for (let i = 0; i < len; i++) data[i] = (Math.random() * 2 - 1) * (1 - i / len);
      const srcN = ctx.createBufferSource();
      srcN.buffer = buf;
      const flt = ctx.createBiquadFilter();
      flt.type = 'bandpass';
      flt.frequency.value = filterFreq;
      const g = ctx.createGain();
      const t = ctx.currentTime + delay;
      g.gain.setValueAtTime(vol, t);
      g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
      srcN.connect(flt); flt.connect(g); g.connect(ctx.destination);
      srcN.start(t);
    } catch (e) {}
  }

  const buzz = ms => { try { !sfxMuted && navigator.vibrate && navigator.vibrate(ms); } catch (e) {} };

  const SFX = {
    push: () => { noiseBurst(0.11, 0.045, 320); tone(105, 0.12, 'sawtooth', 0.035, 0, 82); buzz(8); },
    slide: () => { tone(520, 0.16, 'sine', 0.03, 0, 780); noiseBurst(0.14, 0.025, 1800); buzz(10); },
    ice: () => { tone(660, 0.12, 'sine', 0.02, 0, 880); },
    splash: () => { noiseBurst(0.22, 0.07, 700); tone(340, 0.14, 'sine', 0.055, 0, 140); tone(220, 0.18, 'sine', 0.04, 0.08, 120); buzz(22); },
    gate: () => { noiseBurst(0.24, 0.04, 220); tone(330, 0.18, 'triangle', 0.06, 0); tone(440, 0.18, 'triangle', 0.06, 0.11); tone(659, 0.32, 'triangle', 0.07, 0.22); buzz([25, 35, 50]); },
    key: () => { tone(880, 0.12, 'triangle', 0.06, 0); tone(1175, 0.14, 'triangle', 0.06, 0.08); tone(1760, 0.28, 'sine', 0.065, 0.16); buzz(28); },
    relic: () => { [587, 740, 880, 1175].forEach((f, i) => tone(f, 0.26, 'sine', 0.06, i * 0.08)); buzz([20, 30, 45]); },
    bonus_clear: () => { [523, 659, 784, 1047, 1318].forEach((f, i) => tone(f, 0.32, 'triangle', 0.065, i * 0.09)); buzz([30, 40, 60]); },
    bonus_locked: () => { tone(180, 0.14, 'triangle', 0.045, 0, 130); buzz(25); },
    door: () => { tone(240, 0.18, 'triangle', 0.06, 0, 180); tone(360, 0.22, 'triangle', 0.05, 0.12); buzz(20); },
    locked: () => { tone(135, 0.12, 'square', 0.045, 0); tone(110, 0.16, 'square', 0.04, 0.1); buzz(35); },
    stuck: () => { tone(95, 0.08, 'triangle', 0.03, 0); },
    blocked_switch: () => { tone(160, 0.14, 'sawtooth', 0.05, 0, 110); buzz(40); },
    ding: () => { tone(740, 0.22, 'sine', 0.065, 0); tone(1110, 0.18, 'sine', 0.035, 0.05); buzz(14); },
    buzz: () => { tone(110, 0.3, 'sawtooth', 0.055, 0, 75); buzz(75); },
    slash: () => { noiseBurst(0.08, 0.045, 2200); tone(540, 0.08, 'sawtooth', 0.035, 0, 260); },
    kill: () => { tone(240, 0.14, 'square', 0.05, 0, 95); tone(420, 0.18, 'triangle', 0.04, 0.07, 620); buzz(25); },
    hit: () => { tone(120, 0.28, 'sawtooth', 0.075, 0, 65); noiseBurst(0.18, 0.05, 420); buzz(110); },
    sword: () => { tone(523, 0.12, 'triangle', 0.06, 0); tone(659, 0.12, 'triangle', 0.06, 0.08); tone(1047, 0.28, 'triangle', 0.065, 0.16); buzz(25); },
    gem: () => { tone(988, 0.12, 'sine', 0.06, 0); tone(1318, 0.24, 'triangle', 0.065, 0.08); buzz(18); },
    crumble: () => { noiseBurst(0.14, 0.04, 480); tone(150, 0.12, 'sawtooth', 0.03, 0, 80); },
    switch: () => { tone(480, 0.1, 'triangle', 0.06, 0, 720); tone(720, 0.14, 'sine', 0.045, 0.06); buzz(16); },
    mirror: () => { tone(820, 0.1, 'sine', 0.05, 0, 1240); tone(1240, 0.12, 'triangle', 0.035, 0.04); buzz(10); },
    teleport: () => { tone(420, 0.18, 'sine', 0.055, 0, 960); tone(640, 0.22, 'triangle', 0.04, 0.06, 1280); buzz(18); },
    arrow: () => { noiseBurst(0.09, 0.03, 1900); tone(460, 0.11, 'sine', 0.038, 0, 740); buzz(8); },
    arrow_block: () => { tone(130, 0.09, 'triangle', 0.04, 0, 95); buzz(15); },
    bomb_pick: () => { tone(660, 0.11, 'triangle', 0.055, 0); tone(990, 0.18, 'sine', 0.055, 0.07); buzz(18); },
    bomb: () => { noiseBurst(0.32, 0.11, 260); tone(135, 0.28, 'sawtooth', 0.085, 0, 42); tone(90, 0.34, 'triangle', 0.07, 0.04, 34); buzz([35, 25, 65]); },
    need_bomb: () => { tone(165, 0.1, 'square', 0.04, 0, 125); tone(130, 0.12, 'square', 0.035, 0.09, 100); buzz(30); },
    level_clear: () => { [523, 659, 784, 1047].forEach((f, i) => tone(f, 0.24, 'triangle', 0.06, i * 0.08)); buzz([20, 25, 45]); },
    level_locked: () => { tone(140, 0.11, 'square', 0.04, 0, 110); buzz(22); },
    read: () => { tone(440, 0.12, 'sine', 0.045, 0); tone(554, 0.16, 'sine', 0.04, 0.07); },
    boss_warn: () => { tone(260, 0.16, 'triangle', 0.045, 0, 340); },
    boss_strike: () => { noiseBurst(0.16, 0.055, 520); tone(140, 0.2, 'sawtooth', 0.055, 0, 70); buzz(35); },
    boss_shield_break: () => { noiseBurst(0.18, 0.06, 2400); tone(1047, 0.16, 'sine', 0.065, 0, 523); tone(1568, 0.22, 'triangle', 0.05, 0.06); buzz([20, 20, 40]); },
    boss_shield_up: () => { tone(320, 0.2, 'triangle', 0.045, 0, 580); },
    boss_immune: () => { tone(190, 0.1, 'square', 0.04, 0, 160); buzz(20); },
    boss_hit: () => { tone(180, 0.22, 'sawtooth', 0.07, 0, 85); tone(523, 0.2, 'triangle', 0.055, 0.08, 784); buzz([35, 30, 50]); },
    boss_defeat: () => {
      noiseBurst(0.4, 0.07, 900);
      [392, 494, 587, 784, 988, 1175].forEach((f, i) => tone(f, 0.36, 'triangle', 0.065, i * 0.09));
      buzz([40, 40, 60, 40, 90]);
    },
    crystal: () => {
      [523, 659, 784, 1047, 1318, 1568].forEach((f, i) => {
        tone(f, 0.38, 'triangle', 0.07, i * 0.11);
        tone(f * 2, 0.24, 'sine', 0.025, i * 0.11 + 0.03);
      });
      buzz([40, 50, 80]);
    }
  };

  /* ---------- Prozedurale Zonen-Musik ---------- */
  const MELODY_PATTERN = [0, 2, 4, 3, 5, 4, 2, 1, 0, 3, 5, 4, 2, 3, 1, -1];
  const BOSS_PATTERN   = [0, 0, 3, 1, 0, 4, 3, 2, 0, 0, 5, 3, 4, 2, 1, 0];

  function scheduleMusicTick() {
    clearTimeout(musicTimer);
    if (!musicActive || musicMuted || document.hidden) return;
    const z = ZONES[currentZone] || ZONES.stone;
    const pat = currentZone === 'boss' ? BOSS_PATTERN : MELODY_PATTERN;
    const idx = stepIdx % pat.length;
    const notePos = pat[idx];

    if (idx % 4 === 0) {
      const bFreq = z.bass[(stepIdx >> 2) % z.bass.length];
      musicNote(bFreq, (z.tempo * 3.8) / 1000, currentZone === 'boss' ? 'sawtooth' : 'sine', z.vol * 0.85, currentZone === 'boss' ? 420 : 520);
    }
    if (notePos >= 0) {
      const nFreq = z.notes[notePos % z.notes.length];
      const dur = currentZone === 'boss' ? 0.22 : (z.tempo * 1.45) / 1000;
      musicNote(nFreq, dur, z.wave, z.vol, currentZone === 'boss' ? 980 : 1400);
    }
    stepIdx++;
    musicTimer = setTimeout(scheduleMusicTick, z.tempo);
  }

  function startMusic() {
    musicActive = true;
    if (!musicMuted) {
      ensure();
      clearTimeout(musicTimer);
      musicTimer = setTimeout(scheduleMusicTick, 160);
    }
  }

  function stopMusic() {
    musicActive = false;
    clearTimeout(musicTimer);
  }

  function setZone(zone) {
    const next = ZONES[zone] ? zone : 'stone';
    if (next === currentZone) return;
    currentZone = next;
    stepIdx = 0;
    if (musicActive && !musicMuted) {
      clearTimeout(musicTimer);
      musicTimer = setTimeout(scheduleMusicTick, 120);
    }
  }

  document.addEventListener('visibilitychange', () => {
    if (document.hidden) clearTimeout(musicTimer);
    else if (musicActive && !musicMuted) scheduleMusicTick();
  });

  G.Sound = {
    ensure,
    tone,
    play: name => { if (SFX[name]) SFX[name](); },
    startMusic,
    stopMusic,
    setZone,
    setSfxMuted: v => { sfxMuted = !!v; },
    setMusicMuted: v => {
      musicMuted = !!v;
      if (musicMuted) clearTimeout(musicTimer);
      else if (musicActive) { ensure(); scheduleMusicTick(); }
    },
    isSfxMuted: () => sfxMuted,
    isMusicMuted: () => musicMuted
  };
})(typeof window !== 'undefined' ? window : globalThis);
