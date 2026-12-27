// Zero-dependency procedural Web Audio + optional Speech Synthesis sound engine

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
      this.master.gain.value = this.muted ? 0 : 0.42;
      this.master.connect(this.ctx.destination);

      // Build reusable noise buffer
      const sr = this.ctx.sampleRate;
      this.noiseBuffer = this.ctx.createBuffer(1, sr * 1.2, sr);
      const data = this.noiseBuffer.getChannelData(0);
      for (let i = 0; i < data.length; i++) {
        data[i] = Math.random() * 2 - 1;
      }
    }
    if (this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
  }

  setMuted(m) {
    this.muted = !!m;
    if (this.master && this.ctx) {
      this.master.gain.setTargetAtTime(this.muted ? 0 : 0.42, this.ctx.currentTime, 0.02);
    }
    if (this.muted && 'speechSynthesis' in window) {
      window.speechSynthesis.cancel();
    }
  }

  playShot(distanceFactor = 1, heavy = false) {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const vol = Math.max(0.05, Math.min(1, distanceFactor)) * (heavy ? 0.52 : 0.36);

    // Punchy low thump
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(heavy ? 185 : 240, now);
    osc.frequency.exponentialRampToValueAtTime(42, now + 0.09);
    g.gain.setValueAtTime(vol, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.11);
    osc.connect(g).connect(this.master);
    osc.start(now);
    osc.stop(now + 0.12);

    // Crisp transient crack
    if (this.noiseBuffer) {
      const src = this.ctx.createBufferSource();
      src.buffer = this.noiseBuffer;
      const filter = this.ctx.createBiquadFilter();
      filter.type = 'bandpass';
      filter.frequency.setValueAtTime(heavy ? 950 : 1700, now);
      filter.Q.value = 1.1;
      const ng = this.ctx.createGain();
      ng.gain.setValueAtTime(vol * 0.85, now);
      ng.gain.exponentialRampToValueAtTime(0.001, now + (heavy ? 0.14 : 0.08));
      src.connect(filter).connect(ng).connect(this.master);
      src.start(now);
      src.stop(now + 0.16);
    }
  }

  playHit(kill = false) {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = kill ? 'sawtooth' : 'sine';
    osc.frequency.setValueAtTime(kill ? 680 : 1200, now);
    osc.frequency.exponentialRampToValueAtTime(kill ? 140 : 480, now + (kill ? 0.18 : 0.06));
    g.gain.setValueAtTime(kill ? 0.35 : 0.22, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + (kill ? 0.2 : 0.07));
    osc.connect(g).connect(this.master);
    osc.start(now);
    osc.stop(now + 0.22);
  }

  playPower(kind = 'default') {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    osc.type = kind === 'emp' ? 'sawtooth' : 'sine';
    osc.frequency.setValueAtTime(kind === 'emp' ? 420 : 210, now);
    osc.frequency.exponentialRampToValueAtTime(kind === 'emp' ? 62 : 760, now + 0.28);
    g.gain.setValueAtTime(0.32, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.36);
    osc.connect(g).connect(this.master);
    osc.start(now);
    osc.stop(now + 0.38);

    if (this.noiseBuffer) {
      const src = this.ctx.createBufferSource();
      src.buffer = this.noiseBuffer;
      const filter = this.ctx.createBiquadFilter();
      filter.type = 'lowpass';
      filter.frequency.setValueAtTime(1600, now);
      filter.frequency.exponentialRampToValueAtTime(220, now + 0.35);
      const ng = this.ctx.createGain();
      ng.gain.setValueAtTime(0.28, now);
      ng.gain.exponentialRampToValueAtTime(0.001, now + 0.35);
      src.connect(filter).connect(ng).connect(this.master);
      src.start(now);
      src.stop(now + 0.38);
    }
  }

  playEmote() {
    if (this.muted || !this.ctx) return;
    const now = this.ctx.currentTime;
    const notes = [392, 494, 587, 784];
    notes.forEach((freq, i) => {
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
    g.gain.setValueAtTime(0.065, now);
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
      u.rate = characterId === 'sana' ? 1.12 : characterId === 'sid' ? 0.94 : 1.03;
      u.pitch = characterId === 'sana' || characterId === 'hina' ? 1.18 : 0.92;
      u.volume = 0.75;
      u.lang = 'en-IN';
      window.speechSynthesis.speak(u);
    } catch {
      // ignore speech errors in headless/sandbox browsers
    }
  }
}

export const sound = new SoundEngine();
