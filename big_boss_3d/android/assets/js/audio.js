// Zero-dependency procedural Web Audio + optional Speech Synthesis sound engine (v2.0)

class SoundEngine {
  constructor() {
    this.ctx = null;
    this.muted = false;
    this.voiceEnabled = true;
    this.master = null;
    this.noiseBuffer = null;
  }

  unlock() {
    if (!this.ctx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return;
      this.ctx = new AC();
      this.master = this.ctx.createGain();
      this.master.gain.value = this.muted ? 0 : 0.45;
      this.master.connect(this.ctx.destination);

      const sr = this.ctx.sampleRate;
      this.noiseBuffer = this.ctx.createBuffer(1, sr * 1.5, sr);
      const data = this.noiseBuffer.getChannelData(0);
      for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1;
    }
    if (this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
  }

  setMuted(m) {
    this.muted = !!m;
    if (this.master && this.ctx) {
      this.master.gain.setTargetAtTime(this.muted ? 0 : 0.45, this.ctx.currentTime, 0.02);
    }
    if (this.muted && 'speechSynthesis' in window) window.speechSynthesis.cancel();
  }

  playShot(distanceFactor = 1, weaponId = 'm416') {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const isSniper = weaponId === 'awm' || weaponId === 'flare';
    const isShotgun = weaponId === 's12k';
    const vol = Math.max(0.05, Math.min(1, distanceFactor)) * (isSniper ? 0.72 : isShotgun ? 0.62 : 0.38);

    // Body punch
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = isSniper ? 'sawtooth' : 'triangle';
    osc.frequency.setValueAtTime(isSniper ? 145 : isShotgun ? 165 : 230, now);
    osc.frequency.exponentialRampToValueAtTime(isSniper ? 28 : 42, now + (isSniper ? 0.24 : 0.1));
    g.gain.setValueAtTime(vol, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + (isSniper ? 0.28 : 0.12));
    osc.connect(g).connect(this.master);
    osc.start(now);
    osc.stop(now + (isSniper ? 0.3 : 0.14));

    // Supersonic crack + tail
    if (this.noiseBuffer) {
      const src = this.ctx.createBufferSource();
      src.buffer = this.noiseBuffer;
      const filter = this.ctx.createBiquadFilter();
      filter.type = 'bandpass';
      filter.frequency.setValueAtTime(isSniper ? 720 : isShotgun ? 1100 : 1850, now);
      filter.Q.value = isSniper ? 0.75 : 1.05;
      const ng = this.ctx.createGain();
      ng.gain.setValueAtTime(vol * 0.95, now);
      ng.gain.exponentialRampToValueAtTime(0.001, now + (isSniper ? 0.42 : isShotgun ? 0.24 : 0.09));
      src.connect(filter).connect(ng).connect(this.master);
      src.start(now);
      src.stop(now + (isSniper ? 0.46 : isShotgun ? 0.26 : 0.12));
    }
  }

  playExplosion(distanceFactor = 1) {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const vol = Math.max(0.15, Math.min(1, distanceFactor)) * 0.78;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(115, now);
    osc.frequency.exponentialRampToValueAtTime(22, now + 0.55);
    g.gain.setValueAtTime(vol, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.6);
    osc.connect(g).connect(this.master);
    osc.start(now);
    osc.stop(now + 0.62);

    if (this.noiseBuffer) {
      const src = this.ctx.createBufferSource();
      src.buffer = this.noiseBuffer;
      const lp = this.ctx.createBiquadFilter();
      lp.type = 'lowpass';
      lp.frequency.setValueAtTime(1400, now);
      lp.frequency.exponentialRampToValueAtTime(140, now + 0.75);
      const ng = this.ctx.createGain();
      ng.gain.setValueAtTime(vol * 0.85, now);
      ng.gain.exponentialRampToValueAtTime(0.001, now + 0.8);
      src.connect(lp).connect(ng).connect(this.master);
      src.start(now);
      src.stop(now + 0.85);
    }
  }

  playReload(done = false) {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = 'square';
    osc.frequency.setValueAtTime(done ? 920 : 520, now);
    osc.frequency.exponentialRampToValueAtTime(done ? 1320 : 340, now + 0.055);
    g.gain.setValueAtTime(0.14, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.07);
    osc.connect(g).connect(this.master);
    osc.start(now);
    osc.stop(now + 0.08);
  }

  playHit(kill = false, headshot = false) {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = kill ? 'sawtooth' : headshot ? 'triangle' : 'sine';
    osc.frequency.setValueAtTime(headshot ? 1950 : kill ? 720 : 1200, now);
    osc.frequency.exponentialRampToValueAtTime(headshot ? 1100 : kill ? 160 : 520, now + (kill ? 0.2 : 0.07));
    g.gain.setValueAtTime(kill ? 0.36 : headshot ? 0.34 : 0.22, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + (kill ? 0.22 : 0.09));
    osc.connect(g).connect(this.master);
    osc.start(now);
    osc.stop(now + 0.24);
  }

  playPower(kind = 'default') {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = kind === 'emp' || kind === 'bass' ? 'sawtooth' : 'sine';
    osc.frequency.setValueAtTime(kind === 'bass' ? 140 : kind === 'emp' ? 420 : 210, now);
    osc.frequency.exponentialRampToValueAtTime(kind === 'bass' ? 34 : kind === 'emp' ? 62 : 760, now + 0.34);
    g.gain.setValueAtTime(0.36, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.42);
    osc.connect(g).connect(this.master);
    osc.start(now);
    osc.stop(now + 0.44);
  }

  playEmote() {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    [392, 494, 587, 784].forEach((freq, i) => {
      const osc = this.ctx.createOscillator();
      const g = this.ctx.createGain();
      osc.type = 'triangle';
      const t = now + i * 0.065;
      osc.frequency.setValueAtTime(freq, t);
      g.gain.setValueAtTime(0.18, t);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.16);
      osc.connect(g).connect(this.master);
      osc.start(t);
      osc.stop(t + 0.18);
    });
  }

  playVictory() {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    [523.25, 659.25, 783.99, 1046.5].forEach((f, i) => {
      const osc = this.ctx.createOscillator();
      const g = this.ctx.createGain();
      osc.type = 'triangle';
      const t = now + i * 0.11;
      osc.frequency.setValueAtTime(f, t);
      g.gain.setValueAtTime(0.24, t);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.5);
      osc.connect(g).connect(this.master);
      osc.start(t);
      osc.stop(t + 0.52);
    });
  }

  playPickup() {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    [523.25, 659.25, 880].forEach((f, i) => {
      const osc = this.ctx.createOscillator();
      const g = this.ctx.createGain();
      osc.type = 'sine';
      const t = now + i * 0.055;
      osc.frequency.setValueAtTime(f, t);
      g.gain.setValueAtTime(0.16, t);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.14);
      osc.connect(g).connect(this.master);
      osc.start(t);
      osc.stop(t + 0.15);
    });
  }

  playFootstep() {
    if (this.muted || !this.ctx || !this.noiseBuffer) return;
    const now = this.ctx.currentTime;
    const src = this.ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const filter = this.ctx.createBiquadFilter();
    filter.type = 'lowpass';
    filter.frequency.value = 340 + Math.random() * 140;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.06, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.055);
    src.connect(filter).connect(g).connect(this.master);
    src.start(now);
    src.stop(now + 0.06);
  }

  playCountdown(go = false) {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = 'square';
    osc.frequency.setValueAtTime(go ? 880 : 440, now);
    g.gain.setValueAtTime(go ? 0.18 : 0.11, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + (go ? 0.35 : 0.16));
    osc.connect(g).connect(this.master);
    osc.start(now);
    osc.stop(now + 0.38);
  }

  playKo() {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    [330, 262, 196].forEach((f, i) => {
      const osc = this.ctx.createOscillator();
      const g = this.ctx.createGain();
      osc.type = 'sawtooth';
      const t = now + i * 0.09;
      osc.frequency.setValueAtTime(f, t);
      g.gain.setValueAtTime(0.16, t);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.22);
      osc.connect(g).connect(this.master);
      osc.start(t);
      osc.stop(t + 0.25);
    });
  }

  speakDialogue(line, characterId) {
    if (this.muted || !this.voiceEnabled || !line) return;
    if (!('speechSynthesis' in window)) return;
    try {
      window.speechSynthesis.cancel();
      const u = new SpeechSynthesisUtterance(line);
      u.rate = characterId === 'sana' || characterId === 'abdu' ? 1.15 : characterId === 'sid' ? 0.94 : 1.03;
      u.pitch = characterId === 'sana' || characterId === 'hina' ? 1.18 : characterId === 'abdu' ? 1.32 : 0.92;
      u.volume = 0.78;
      u.lang = 'en-IN';
      window.speechSynthesis.speak(u);
    } catch {
      // ignore speech errors in headless browsers
    }
  }
}

export const sound = new SoundEngine();
