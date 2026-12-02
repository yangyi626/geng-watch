/**
 * 《更》原创程序化声场。
 * All sound is synthesised locally with Web Audio. No recordings, network
 * requests, speech services or external audio assets are used.
 *
 * The sounds suggest material and rhythm, never the hidden threat value.
 * Human-like murmurs are intentionally non-verbal; the written clues carry
 * the accessible, authored meaning of a voice heard at a distance.
 */

const PAN = Object.freeze({ sea: 0, east: 0.82, west: -0.82, town: 0.14 });
const VALID_MODES = new Set(['menu', 'night', 'long-night', 'morning', 'ending']);
const clamp = (n, lo, hi) => Math.max(lo, Math.min(hi, Number(n) || 0));

function seededRandom(key) {
  let seed = 2166136261;
  for (const char of String(key)) {
    seed ^= char.charCodeAt(0);
    seed = Math.imul(seed, 16777619);
  }
  return () => {
    seed ^= seed << 13;
    seed ^= seed >>> 17;
    seed ^= seed << 5;
    return (seed >>> 0) / 4294967296;
  };
}

export class Soundscape {
  constructor({ ambience = true } = {}) {
    this.context = null;
    this.available = Boolean(globalThis.AudioContext || globalThis.webkitAudioContext);
    this.volume = 0.65;
    this.muted = false;
    this.paused = false;
    this.focus = null;
    this.mode = 'menu';
    this._groups = new Set();
    this._ambientNodes = [];
    this._ambientLayers = [];
    this._counter = 0;
    this._disposed = false;
    this._ready = false;
    this._ambienceEnabled = Boolean(ambience);
  }

  /** Must first be called from a user gesture. Audio failure is non-fatal. */
  async start() {
    if (this._disposed) return false;
    try {
      if (!this.context) {
        const AudioContextClass = globalThis.AudioContext || globalThis.webkitAudioContext;
        if (!AudioContextClass) {
          this.available = false;
          return false;
        }
        this.context = new AudioContextClass({ latencyHint: 'interactive' });
        this._buildGraph();
      }
      this.paused = false;
      // Always enqueue resume, even when state still says "running": an
      // earlier asynchronous suspend request may be waiting to complete.
      if (this.context.state !== 'closed') await this.context.resume();
      this.available = this.context.state === 'running';
      this._updateMaster();
      return this.available;
    } catch (error) {
      // The text clues and sound visualisation keep the entire game playable.
      this.available = false;
      this._ready = false;
      if (this.context && this.context.state !== 'closed') this.context.close().catch(() => {});
      this.context = null;
      this._ambientNodes.length = 0;
      this._ambientLayers.length = 0;
      return false;
    }
  }

  _buildGraph() {
    const ctx = this.context;
    this.mix = ctx.createGain();
    this.compressor = ctx.createDynamicsCompressor();
    this.compressor.threshold.value = -19;
    this.compressor.knee.value = 16;
    this.compressor.ratio.value = 5;
    this.compressor.attack.value = 0.004;
    this.compressor.release.value = 0.28;
    this.master = ctx.createGain();
    this.master.gain.value = this.muted ? 0 : this.volume;
    this.mix.connect(this.compressor);
    this.compressor.connect(this.master);
    this.master.connect(ctx.destination);
    this.noiseBuffer = this._makeNoise(4, false);
    this.pinkBuffer = this._makeNoise(12, true);
    if (this._ambienceEnabled) this._buildAmbience();
    this._updateAmbience(true);
    this._ready = true;
  }

  _makeNoise(seconds, pink) {
    const ctx = this.context;
    const length = Math.ceil(ctx.sampleRate * seconds);
    const buffer = ctx.createBuffer(1, length, ctx.sampleRate);
    const samples = buffer.getChannelData(0);
    const random = seededRandom(pink ? 'geng-sea-wind-v1' : 'geng-materials-v1');
    let a = 0;
    let b = 0;
    let c = 0;
    for (let i = 0; i < length; i++) {
      const white = random() * 2 - 1;
      if (pink) {
        a = 0.99765 * a + white * 0.099046;
        b = 0.963 * b + white * 0.2965164;
        c = 0.57 * c + white * 1.0526913;
        samples[i] = (a + b + c + white * 0.1848) * 0.13;
      } else samples[i] = white * 0.58;
    }
    // Match the endpoints so the reusable buffers do not click when looping.
    const edge = Math.min(512, Math.floor(length / 10));
    for (let i = 0; i < edge; i++) {
      const blend = i / edge;
      samples[i] *= blend;
      samples[length - 1 - i] *= blend;
    }
    return buffer;
  }

  _buildAmbience() {
    const ctx = this.context;
    const now = ctx.currentTime;
    const layer = ({ frequency, q, gain, pan, rate, modulation, speed }) => {
      const source = ctx.createBufferSource();
      source.buffer = this.pinkBuffer;
      source.loop = true;
      source.playbackRate.value = rate;
      const filter = ctx.createBiquadFilter();
      filter.type = 'bandpass';
      filter.frequency.value = frequency;
      filter.Q.value = q;
      const swell = ctx.createGain();
      swell.gain.value = gain;
      const envelope = ctx.createGain();
      envelope.gain.value = 0;
      const panner = ctx.createStereoPanner();
      panner.pan.value = pan;
      const lfo = ctx.createOscillator();
      lfo.type = 'sine';
      lfo.frequency.value = speed;
      const depth = ctx.createGain();
      depth.gain.value = modulation;
      lfo.connect(depth).connect(swell.gain);
      source.connect(filter).connect(swell).connect(envelope).connect(panner).connect(this.mix);
      source.start(now, this._ambientLayers.length * 1.7);
      lfo.start(now);
      this._ambientNodes.push(source, filter, swell, envelope, panner, lfo, depth);
      this._ambientLayers.push({ envelope, frequency, gain });
    };

    // Incommensurate swell periods avoid a short, recognisable ambience loop.
    layer({ frequency: 240, q: 0.42, gain: 0.115, pan: -0.3, rate: 0.83, modulation: 0.052, speed: 0.073 });
    layer({ frequency: 710, q: 0.5, gain: 0.064, pan: 0.36, rate: 1.07, modulation: 0.03, speed: 0.119 });
    layer({ frequency: 1560, q: 0.55, gain: 0.021, pan: -0.08, rate: 0.73, modulation: 0.009, speed: 0.047 });

    // A tiny water clock behind the watchman. This is a looped synthesised
    // buffer, so suspending the context also freezes its timing exactly.
    const seconds = 13;
    const water = ctx.createBuffer(1, ctx.sampleRate * seconds, ctx.sampleRate);
    const data = water.getChannelData(0);
    for (const t of [0.6, 3.7, 6.9, 10.1]) {
      for (let i = 0; i < ctx.sampleRate * 0.1; i++) {
        const s = i / ctx.sampleRate;
        const index = Math.round(t * ctx.sampleRate) + i;
        if (index < data.length) {
          data[index] += Math.sin(2 * Math.PI * (1250 * s - 2100 * s * s)) * Math.exp(-s * 75) * 0.07;
        }
      }
    }
    const drip = ctx.createBufferSource();
    drip.buffer = water;
    drip.loop = true;
    const dripGain = ctx.createGain();
    dripGain.gain.value = 0;
    const dripPan = ctx.createStereoPanner();
    dripPan.pan.value = 0.24;
    drip.connect(dripGain).connect(dripPan).connect(this.mix);
    drip.start(now);
    this._ambientNodes.push(drip, dripGain, dripPan);
    this._dripGain = dripGain;
  }

  setVolume(value) {
    this.volume = clamp(value, 0, 1);
    this._updateMaster();
  }

  setMuted(value) {
    this.muted = Boolean(value);
    this._updateMaster();
  }

  _ramp(param, value, timeConstant = 0.06) {
    if (!this.context || !param) return;
    const now = this.context.currentTime;
    // Capture the currently rendered value before removing scheduled ramps.
    const current = param.value;
    param.cancelScheduledValues(now);
    param.setValueAtTime(current, now);
    param.setTargetAtTime(value, now, timeConstant);
  }

  _updateMaster() {
    if (this.master) this._ramp(this.master.gain, this.muted ? 0 : this.volume, 0.025);
  }

  setFocus(direction) {
    this.focus = Object.hasOwn(PAN, direction) ? direction : null;
    for (const group of this._groups) this._applyFocus(group);
    this._updateAmbience();
  }

  setMode(mode) {
    if (!VALID_MODES.has(mode) || this.mode === mode) return;
    this.mode = mode;
    for (const group of [...this._groups]) {
      if (group.tag === 'cue' || mode === 'menu' || (group.tag === 'battle' && mode !== 'long-night')) {
        this._stopGroup(group);
      }
    }
    this._updateAmbience();
  }

  /** Stop only clue voices, e.g. before rescheduling an active fast-forward. */
  stopCues() {
    for (const group of [...this._groups]) {
      if (group.tag === 'cue') this._stopGroup(group);
    }
  }

  _updateAmbience(immediate = false) {
    if (!this.context) return;
    const levels = {
      menu: [0.62, 0.55, 0.75, 0.3],
      night: [1, 1, 1, 0.64],
      'long-night': [0.72, 0.63, 0.56, 0.15],
      morning: [0.5, 0.52, 0.25, 0.18],
      ending: [0.37, 0.36, 0.22, 0.2],
    }[this.mode];
    const focusDuck = this.focus && this.mode === 'night' ? 0.66 : 1;
    for (let i = 0; i < this._ambientLayers.length; i++) {
      const param = this._ambientLayers[i].envelope.gain;
      if (immediate) param.setTargetAtTime(levels[i] * focusDuck, this.context.currentTime, 0.65);
      else this._ramp(param, levels[i] * focusDuck, 0.55);
    }
    this._ramp(this._dripGain?.gain, levels[3], 0.5);
  }

  _canPlay() {
    return Boolean(this._ready && this.context && this.context.state === 'running' && !this.paused && !this._disposed);
  }

  _group(direction, duration, intensity = 1, tag = 'cue', key = '') {
    const ctx = this.context;
    const input = ctx.createGain();
    const filter = ctx.createBiquadFilter();
    filter.type = 'lowpass';
    filter.Q.value = 0.58;
    const output = ctx.createGain();
    const panner = ctx.createStereoPanner();
    panner.pan.value = PAN[direction] ?? 0;
    input.connect(filter).connect(output).connect(panner).connect(this.mix);
    const group = {
      input, filter, output, panner, direction, tag,
      intensity: clamp(intensity, 0.08, 1),
      start: ctx.currentTime + 0.012,
      end: ctx.currentTime + 0.012 + duration,
      nodes: [input, filter, output, panner],
      sources: new Set(),
      sealed: false,
      stopping: false,
      random: seededRandom(key || `effect-${this._counter++}`),
    };
    this._groups.add(group);
    this._applyFocus(group, true);
    return group;
  }

  _applyFocus(group, immediate = false) {
    if (group.stopping) return;
    let gain = 0.72;
    let frequency = 2100;
    if (group.tag !== 'cue') {
      gain = 0.9;
      frequency = 6500;
    } else if (this.focus) {
      const focused = this.focus === group.direction;
      gain = focused ? 1 : 0.2;
      frequency = focused ? 6200 : 520;
    }
    gain *= group.intensity;
    if (immediate) {
      group.output.gain.value = gain;
      group.filter.frequency.value = frequency;
    } else {
      this._ramp(group.output.gain, gain, 0.09);
      this._ramp(group.filter.frequency, frequency, 0.12);
    }
  }

  _watchSource(source, group) {
    group.sources.add(source);
    group.nodes.push(source);
    source.onended = () => {
      group.sources.delete(source);
      try { source.disconnect(); } catch (_) { /* Already disposed. */ }
      if (group.sealed && !group.sources.size) this._destroyGroup(group);
    };
  }

  _seal(group) {
    group.sealed = true;
    if (!group.sources.size) this._destroyGroup(group);
  }

  _destroyGroup(group) {
    this._groups.delete(group);
    for (const node of group.nodes) {
      try { node.disconnect(); } catch (_) { /* Idempotent teardown. */ }
    }
    group.nodes.length = 0;
  }

  _stopGroup(group) {
    if (group.stopping) return;
    group.stopping = true;
    const stop = this.context.currentTime + 0.07;
    this._ramp(group.output.gain, 0, 0.012);
    for (const source of group.sources) {
      try { source.stop(stop); } catch (_) { /* Already ended. */ }
    }
  }

  _envelope(group, time, duration, gain, attack = 0.012) {
    const ctx = this.context;
    const start = Math.max(ctx.currentTime + 0.003, time);
    const length = Math.min(duration, group.end - start);
    if (length <= 0.016) return null;
    const envelope = ctx.createGain();
    const peak = clamp(gain, 0, 0.9);
    const rise = Math.min(attack, length * 0.3);
    const release = Math.min(length * 0.4, 0.3);
    envelope.gain.setValueAtTime(0, start);
    envelope.gain.linearRampToValueAtTime(peak, start + rise);
    envelope.gain.exponentialRampToValueAtTime(Math.max(0.0001, peak * 0.25), start + Math.max(rise, length - release));
    envelope.gain.linearRampToValueAtTime(0, start + length);
    envelope.connect(group.input);
    group.nodes.push(envelope);
    return { node: envelope, start, length };
  }

  _tone(group, time, duration, frequency, gain, { end = frequency, type = 'sine', attack = 0.008 } = {}) {
    const env = this._envelope(group, time, duration, gain, attack);
    if (!env) return;
    const source = this.context.createOscillator();
    source.type = type;
    source.frequency.setValueAtTime(Math.max(25, frequency), env.start);
    if (end !== frequency) source.frequency.exponentialRampToValueAtTime(Math.max(25, end), env.start + env.length);
    source.connect(env.node);
    this._watchSource(source, group);
    source.start(env.start);
    source.stop(env.start + env.length + 0.004);
  }

  _noise(group, time, duration, frequency, gain, { q = 0.8, type = 'bandpass', attack = 0.018, rate = 1 } = {}) {
    const env = this._envelope(group, time, duration, gain, attack);
    if (!env) return;
    const source = this.context.createBufferSource();
    source.buffer = this.noiseBuffer;
    source.loop = true;
    source.playbackRate.value = rate;
    const filter = this.context.createBiquadFilter();
    filter.type = type;
    filter.frequency.value = frequency;
    filter.Q.value = q;
    source.connect(filter).connect(env.node);
    group.nodes.push(filter);
    this._watchSource(source, group);
    source.start(env.start, group.random() * 3);
    source.stop(env.start + env.length + 0.004);
  }

  /** Play a clue without access to the game's hidden threat or outcome. */
  playCue(cue = {}) {
    if (!this._canPlay()) return false;
    const duration = clamp(cue.duration ?? 5, 0.3, 24);
    const direction = Object.hasOwn(PAN, cue.direction) ? cue.direction : 'sea';
    const group = this._group(direction, duration, cue.intensity ?? 0.65, 'cue', cue.id || cue.kind);
    const t = group.start;
    const repeat = (interval, callback, offset = 0) => {
      for (let s = offset; s < duration - 0.12; s += interval) callback(t + s, s);
    };

    switch (cue.kind) {
      case 'oar':
        repeat(1.38, (time) => {
          this._noise(group, time, 0.54, 530, 0.35, { q: 0.42, attack: 0.09 });
          this._noise(group, time + 0.22, 0.3, 1250, 0.15, { q: 0.55, attack: 0.035 });
          this._tone(group, time + 0.08, 0.16, 155, 0.12, { end: 88, type: 'triangle' });
          this._tone(group, time + 0.36, 0.23, 245, 0.018, { end: 176 });
        });
        break;
      case 'metal':
        repeat(1.9, (time) => {
          this._tone(group, time, 0.66, 1480, 0.14);
          this._tone(group, time + 0.007, 0.38, 2253, 0.065);
          this._tone(group, time, 0.22, 3560, 0.03);
          this._noise(group, time, 0.055, 2400, 0.18, { q: 0.45, attack: 0.003 });
          this._tone(group, time + 0.48, 0.32, 1810, 0.05);
        }, 0.12);
        break;
      case 'whisper':
        repeat(1.55, (time) => {
          for (let j = 0; j < 3; j++) {
            const at = time + j * 0.23;
            this._noise(group, at, 0.34, 780 + group.random() * 680, 0.2, { q: 1.35, attack: 0.055 });
            this._noise(group, at + 0.02, 0.28, 2200, 0.045, { q: 2.1, attack: 0.04 });
          }
        });
        break;
      case 'bird':
        repeat(2.1, (time) => {
          const high = 1210 + group.random() * 230;
          this._tone(group, time, 0.33, 790, 0.085, { end: high, attack: 0.04 });
          this._tone(group, time + 0.28, 0.43, high, 0.07, { end: 680, attack: 0.025 });
          this._noise(group, time + 0.12, 0.45, 1560, 0.065, { q: 1.3, attack: 0.045 });
          this._tone(group, time + 0.88, 0.27, 1010, 0.035, { end: 720 });
        }, 0.08);
        break;
      case 'dog':
        repeat(2.5, (time) => {
          for (const offset of [0, 0.34]) {
            this._tone(group, time + offset, 0.19, 185, 0.17, { end: 87, type: 'triangle' });
            this._noise(group, time + offset, 0.17, 440, 0.33, { q: 0.6, attack: 0.009 });
            this._tone(group, time + offset + 0.013, 0.15, 320, 0.04, { end: 190 });
          }
        });
        break;
      case 'voice':
        repeat(2.3, (time) => {
          const pitch = 150 + group.random() * 45;
          this._tone(group, time, 0.85, pitch, 0.04, { end: pitch * 0.86, type: 'triangle', attack: 0.18 });
          this._tone(group, time + 0.1, 0.6, pitch * 2, 0.035, { end: pitch * 1.8, attack: 0.12 });
          this._noise(group, time, 0.76, 650, 0.15, { q: 2.4, attack: 0.16 });
          this._noise(group, time + 0.18, 0.62, 1180, 0.09, { q: 2.9, attack: 0.11 });
        }, 0.15);
        break;
      case 'bell':
        repeat(3.3, (time) => {
          this._tone(group, time, 2.1, 520, 0.13);
          this._tone(group, time, 1.6, 1044, 0.052);
          this._tone(group, time + 0.005, 1.1, 1490, 0.026);
          this._noise(group, time, 0.045, 920, 0.08, { attack: 0.003 });
        });
        break;
      case 'steps':
        repeat(0.65, (time, s) => {
          const weight = Math.floor(s / 0.65) % 2 === 0 ? 1 : 0.74;
          this._noise(group, time, 0.19, 290, 0.27 * weight, { q: 0.5, attack: 0.007 });
          this._tone(group, time, 0.14, 100, 0.13 * weight, { end: 57 });
          this._noise(group, time + 0.08, 0.22, 1500, 0.09 * weight, { q: 0.7, attack: 0.03 });
        });
        break;
      case 'surf':
      default:
        repeat(2.8, (time) => {
          this._noise(group, time, 2.45, 430, 0.29, { q: 0.35, attack: 0.55, rate: 0.8 });
          this._noise(group, time + 0.6, 1.6, 1300, 0.11, { q: 0.42, attack: 0.35 });
        });
        break;
    }
    this._seal(group);
    return true;
  }

  _drumHit(group, time, strength = 1) {
    // Drum skin fundamental + two inharmonic modes + a short wooden beater.
    this._tone(group, time, 1.55, 117, 0.55 * strength, { end: 48 });
    this._tone(group, time + 0.003, 0.83, 184, 0.12 * strength, { end: 124 });
    this._tone(group, time, 0.34, 292, 0.043 * strength, { end: 212 });
    this._noise(group, time, 0.14, 710, 0.31 * strength, { q: 0.45, attack: 0.002 });
    this._noise(group, time + 0.03, 0.6, 130, 0.16 * strength, { q: 0.6, attack: 0.02 });
  }

  drum() {
    if (!this._canPlay()) return false;
    const group = this._group(null, 3.4, 1, 'effect', 'watch-drum');
    this._drumHit(group, group.start, 1);
    this._drumHit(group, group.start + 0.51, 0.65);
    this._drumHit(group, group.start + 1.22, 0.84);
    this._seal(group);
    return true;
  }

  /** An offscreen battle: no spatial or timbral cue reveals unseen enemies. */
  playBattle(defense = 0.6, threat = 1) {
    if (!this._canPlay()) return false;
    const strength = clamp(threat, 1, 3);
    const protection = clamp(defense, 0, 1);
    const duration = 7 + strength * 0.7;
    const group = this._group(null, duration, 0.85, 'battle', `battle-${strength}-${protection}`);
    const t = group.start;
    for (let i = 0; i < 8 + strength * 3; i++) {
      const time = t + 0.25 + group.random() * (duration - 1.4);
      const gain = 0.055 + group.random() * 0.065;
      this._tone(group, time, 0.45, 740 + group.random() * 900, gain);
      this._noise(group, time, 0.16, 1500, gain * 1.9, { q: 0.8, attack: 0.006 });
      this._noise(group, time + 0.12, 0.65, 570, gain * 1.4, { q: 1.8, attack: 0.12 });
      if (i % 3 === 0) this._tone(group, time, 0.72, 140 + group.random() * 50, 0.025, { end: 95, type: 'triangle', attack: 0.14 });
    }
    if (protection > 0) {
      for (let i = 0; i < 3; i++) this._drumHit(group, t + 0.5 + i * 2.15, 0.24 + protection * 0.11);
    }
    this._noise(group, t + 0.1, duration - 0.25, 270, 0.13, { q: 0.38, attack: 0.65 });
    this._seal(group);
    return true;
  }

  /** A restrained morning sound, deliberately not a victory fanfare. */
  dawn() {
    if (!this._canPlay()) return false;
    const group = this._group('east', 4.5, 0.38, 'effect', 'morning-air');
    for (const [offset, frequency] of [[0.15, 1380], [0.44, 1630], [2.1, 1240]]) {
      this._tone(group, group.start + offset, 0.2, frequency, 0.075, { end: frequency * 0.78, attack: 0.025 });
    }
    this._noise(group, group.start, 3.8, 980, 0.055, { q: 0.4, attack: 0.9 });
    this._seal(group);
    return true;
  }

  pause() {
    this.paused = true;
    // A resume can still be queued while public state says "suspended".
    if (this.context && this.context.state !== 'closed') return this.context.suspend().catch(() => {});
    return Promise.resolve();
  }

  async resume() {
    if (!this.context || this._disposed) return false;
    this.paused = false;
    try {
      // Serialize against a just-requested suspend instead of trusting its
      // not-yet-updated public state.
      if (this.context.state !== 'closed') await this.context.resume();
      this.available = this.context.state === 'running';
      return this.available;
    } catch (_) {
      this.available = false;
      return false;
    }
  }

  dispose() {
    this._disposed = true;
    this.paused = true;
    for (const group of [...this._groups]) {
      for (const source of group.sources) {
        source.onended = null;
        try { source.stop(); } catch (_) { /* Already stopped. */ }
      }
      this._destroyGroup(group);
    }
    for (const node of this._ambientNodes) {
      try { node.stop?.(); } catch (_) { /* Non-source node or already stopped. */ }
      try { node.disconnect(); } catch (_) { /* Already disconnected. */ }
    }
    this._ambientNodes.length = 0;
    this._ambientLayers.length = 0;
    if (this.context && this.context.state !== 'closed') this.context.close().catch(() => {});
    this.context = null;
    this.available = false;
    this._ready = false;
  }
}
