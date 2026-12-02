/**
 * A deterministic Web Audio scheduling mock, not an audio renderer.
 * Transitions are asynchronous on purpose: it exposes suspend/resume races.
 * Nothing in this helper demonstrates real-browser sound or audible quality.
 */
import assert from 'node:assert/strict';

export const audioMetrics = {
  parameterOperations: 0,
  parameters: [],
  sources: [],
  transitions: [],
  buffers: [],
};

export function resetAudioMetrics() {
  audioMetrics.parameterOperations = 0;
  for (const key of ['parameters', 'sources', 'transitions', 'buffers']) audioMetrics[key].length = 0;
}

function finite(value, label) {
  assert(Number.isFinite(value), `${label} must be finite, received ${value}`);
}

export class MockAudioParam {
  constructor(value = 0, name = '') {
    this._value = value;
    this.name = name;
    this.events = [];
  }

  get value() { return this._value; }
  set value(value) { finite(value, this.name || 'AudioParam'); this._value = value; }

  _record(method, value, time, constant) {
    finite(time, 'AudioParam time');
    assert(time >= 0, 'AudioParam time must be nonnegative');
    if (value !== undefined) finite(value, 'AudioParam value');
    const event = { method, value, time, ...(constant === undefined ? {} : { constant }), parameter: this.name };
    this.events.push(event);
    audioMetrics.parameters.push(event);
    audioMetrics.parameterOperations++;
    if (value !== undefined) this.value = value;
    return this;
  }

  cancelScheduledValues(time) { return this._record('cancelScheduledValues', undefined, time); }
  setValueAtTime(value, time) { return this._record('setValueAtTime', value, time); }
  linearRampToValueAtTime(value, time) { return this._record('linearRampToValueAtTime', value, time); }
  exponentialRampToValueAtTime(value, time) {
    assert(value > 0, 'Exponential ramp target must be positive');
    return this._record('exponentialRampToValueAtTime', value, time);
  }
  setTargetAtTime(value, time, constant) {
    finite(constant, 'Time constant');
    assert(constant > 0, 'Time constant must be positive');
    return this._record('setTargetAtTime', value, time, constant);
  }
}

export class MockAudioNode {
  constructor(context, kind = 'node') {
    this.context = context;
    this.kind = kind;
    this.connections = [];
    this.disconnected = false;
  }
  connect(node) {
    assert(node, 'A connection requires a destination');
    this.connections.push(node);
    return node;
  }
  disconnect() { this.connections.length = 0; this.disconnected = true; }
}

class MockScheduledSource extends MockAudioNode {
  constructor(context, kind) {
    super(context, kind);
    this.frequency = new MockAudioParam(440, 'frequency');
    this.playbackRate = new MockAudioParam(1, 'playbackRate');
    this.startedAt = null;
    this.stoppedAt = Infinity;
    this.ended = false;
    this.onended = null;
    this.loop = false;
    this.buffer = null;
    audioMetrics.sources.push(this);
    context.sources.push(this);
  }
  start(time = 0, offset = 0) {
    finite(time, 'Source start'); finite(offset, 'Buffer offset');
    assert(time >= 0 && offset >= 0, 'Source timing must be nonnegative');
    assert(this.startedAt === null, 'A source must only start once');
    this.startedAt = time;
    this.offset = offset;
  }
  stop(time = 0) {
    finite(time, 'Source stop');
    assert(time >= 0, 'Source stop must be nonnegative');
    this.stoppedAt = time;
    if (time <= this.context.currentTime) this._end();
  }
  _end() {
    if (this.ended) return;
    this.ended = true;
    this.onended?.();
  }
}

/**
 * API for controller tests:
 *   globalThis.AudioContext = MockAudioContext;
 *   MockAudioContext.instances.at(-1) -> last constructed context.
 *   context.advance(seconds) -> advance only while running; fire ended sources.
 *   await flushAudioTransitions() -> settle queued resume/suspend/close calls.
 *   MockAudioContext.reset() -> clear the registry and counters between tests.
 */
export class MockAudioContext {
  static instances = [];

  static reset() { this.instances.length = 0; resetAudioMetrics(); }

  constructor() {
    this.currentTime = 0;
    this.sampleRate = 8000;
    this.state = 'suspended';
    this.destination = new MockAudioNode(this, 'destination');
    this.sources = [];
    this.nodes = [];
    this.buffers = [];
    this._transitionTail = Promise.resolve();
    MockAudioContext.instances.push(this);
  }

  _node(kind, parameters = {}) {
    const node = new MockAudioNode(this, kind);
    for (const [name, value] of Object.entries(parameters)) node[name] = new MockAudioParam(value, name);
    this.nodes.push(node);
    return node;
  }
  createGain() { return this._node('gain', { gain: 1 }); }
  createBiquadFilter() { return this._node('filter', { frequency: 350, Q: 1, gain: 0, detune: 0 }); }
  createStereoPanner() { return this._node('panner', { pan: 0 }); }
  createDynamicsCompressor() { return this._node('compressor', { threshold: -24, knee: 30, ratio: 12, attack: 0.003, release: 0.25 }); }
  createOscillator() { return new MockScheduledSource(this, 'oscillator'); }
  createBufferSource() { return new MockScheduledSource(this, 'buffer-source'); }

  createBuffer(numberOfChannels, length, sampleRate = this.sampleRate) {
    assert(Number.isInteger(numberOfChannels) && numberOfChannels > 0);
    assert(Number.isFinite(length) && length > 0);
    assert(sampleRate > 0);
    const channels = Array.from({ length: numberOfChannels }, () => new Float32Array(length));
    const buffer = {
      numberOfChannels, length: Math.floor(length), sampleRate,
      duration: Math.floor(length) / sampleRate,
      getChannelData(channel) { assert(channel >= 0 && channel < channels.length); return channels[channel]; },
    };
    this.buffers.push(buffer);
    audioMetrics.buffers.push(buffer);
    return buffer;
  }

  _transition(target) {
    const operation = this._transitionTail.then(() => {
      if (this.state === 'closed' && target !== 'closed') throw new Error('AudioContext is closed');
      audioMetrics.transitions.push({ context: this, from: this.state, to: target });
      this.state = target;
      if (target === 'closed') for (const source of this.sources) source._end();
    });
    this._transitionTail = operation.catch(() => {});
    return operation;
  }
  resume() { return this._transition('running'); }
  suspend() { return this._transition('suspended'); }
  close() { return this._transition('closed'); }

  advance(seconds) {
    finite(seconds, 'Advance duration'); assert(seconds >= 0);
    if (this.state !== 'running') return;
    this.currentTime += seconds;
    for (const source of this.sources) {
      if (!source.ended && source.stoppedAt <= this.currentTime) source._end();
    }
  }
}

export async function flushAudioTransitions() {
  // More than one pass also settles operations enqueued by a continuation.
  for (let i = 0; i < 3; i++) {
    await Promise.all(MockAudioContext.instances.map(context => context._transitionTail));
    await Promise.resolve();
  }
}
