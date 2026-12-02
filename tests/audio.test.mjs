import test, { beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { Soundscape } from '../src/audio.js';
import { MockAudioContext, audioMetrics, flushAudioTransitions } from './helpers/mock-audio.mjs';

const originalContext = globalThis.AudioContext;
const originalWebkitContext = globalThis.webkitAudioContext;
let scenes = [];

beforeEach(() => {
  MockAudioContext.reset();
  globalThis.AudioContext = MockAudioContext;
  delete globalThis.webkitAudioContext;
  scenes = [];
});

afterEach(async () => {
  for (const scene of scenes) scene.dispose();
  await flushAudioTransitions();
  if (originalContext === undefined) delete globalThis.AudioContext;
  else globalThis.AudioContext = originalContext;
  if (originalWebkitContext === undefined) delete globalThis.webkitAudioContext;
  else globalThis.webkitAudioContext = originalWebkitContext;
});

function create(options) {
  const scene = new Soundscape(options);
  scenes.push(scene);
  return scene;
}

test('all nine timbres schedule finite parameters at both duration boundaries and all directions', async () => {
  const sound = create();
  assert.equal(await sound.start(), true);
  const kinds = ['surf', 'oar', 'metal', 'whisper', 'bird', 'dog', 'voice', 'bell', 'steps'];
  for (const kind of kinds) for (const direction of ['sea', 'east', 'west', 'town']) {
    for (const duration of [0.3, 24]) {
      assert.equal(sound.playCue({ id: `${kind}-${direction}-${duration}`, kind, direction, duration, intensity: 0.8 }), true);
    }
  }
  assert.equal(sound._groups.size, 72);
  assert(audioMetrics.parameterOperations > 10000);
  assert(audioMetrics.sources.every(source => source.startedAt !== null));
  for (const buffer of audioMetrics.buffers) {
    assert(buffer.getChannelData(0).every(Number.isFinite), 'Generated buffer must contain only finite samples');
  }
  sound.context.advance(26);
  assert.equal(sound._groups.size, 0, 'All timed clue groups must release their nodes');
});

test('volume clamps, mute and focus affect currently active cue groups', async () => {
  const sound = create();
  await sound.start();
  sound.playCue({ id: 'active', kind: 'oar', direction: 'sea', duration: 5, intensity: 1 });
  const group = [...sound._groups][0];
  assert.equal(group.output.gain.value, 0.72);
  sound.setFocus('sea');
  assert.equal(group.output.gain.value, 1);
  assert.equal(group.filter.frequency.value, 6200);
  sound.setFocus('west');
  assert.equal(group.output.gain.value, 0.2);
  assert.equal(group.filter.frequency.value, 520);
  sound.setFocus(null);
  assert.equal(group.output.gain.value, 0.72);
  sound.setVolume(2);
  assert.equal(sound.volume, 1);
  sound.setMuted(true);
  assert.equal(sound.master.gain.value, 0);
  sound.setMuted(false);
  assert.equal(sound.master.gain.value, 1);
  sound.setVolume(-1);
  assert.equal(sound.volume, 0);
  assert.equal(sound.master.gain.value, 0);
});

test('resume and start serialize after a pending suspend, even before state changes', async () => {
  const sound = create();
  await sound.start();
  const pause = sound.pause();
  assert.equal(sound.context.state, 'running', 'The mock must expose the asynchronous transition window');
  const resume = sound.resume();
  await Promise.all([pause, resume]);
  assert.equal(sound.context.state, 'running');
  assert.equal(sound.paused, false);
  const secondPause = sound.pause();
  const restart = sound.start();
  await Promise.all([secondPause, restart]);
  assert.equal(sound.context.state, 'running');
  assert.deepEqual(audioMetrics.transitions.slice(-2).map(t => t.to), ['suspended', 'running']);
});

test('pause also serializes after pending resume and freezes context time', async () => {
  const sound = create();
  await sound.start();
  await sound.pause();
  const resume = sound.resume();
  assert.equal(sound.context.state, 'suspended');
  const pause = sound.pause();
  await Promise.all([resume, pause]);
  assert.equal(sound.context.state, 'suspended');
  assert.equal(sound.paused, true);
  sound.context.advance(10);
  assert.equal(sound.context.currentTime, 0);
  assert.equal(sound.playCue({ kind: 'bell' }), false);
  await sound.resume();
  sound.context.advance(1);
  assert.equal(sound.context.currentTime, 1);
});

test('phase transitions fade old clues, preserve the alarm, and clear a departing battle', async () => {
  const sound = create();
  await sound.start();
  sound.setMode('night');
  sound.playCue({ id: 'old-cue', kind: 'metal', direction: 'west', duration: 8 });
  sound.drum();
  const cue = [...sound._groups].find(group => group.tag === 'cue');
  const drum = [...sound._groups].find(group => group.tag === 'effect');
  sound.setMode('long-night');
  assert.equal(cue.stopping, true);
  assert.equal(drum.stopping, false);
  sound.context.advance(0.08);
  assert.equal(sound._groups.has(cue), false);
  assert.equal(sound.playBattle(0.6, 3), true);
  const battle = [...sound._groups].find(group => group.tag === 'battle');
  sound.setMode('morning');
  assert.equal(battle.stopping, true);
  assert.equal(sound.dawn(), true);
  sound.context.advance(10);
  assert.equal(sound._groups.size, 0);
});

test('stopCues cancels clue schedules without cancelling drum or ambience', async () => {
  const sound = create();
  await sound.start();
  sound.playCue({ id: 'speed-change', kind: 'voice', duration: 10 });
  sound.drum();
  const drum = [...sound._groups].find(group => group.tag === 'effect');
  sound.stopCues();
  sound.context.advance(0.08);
  assert.equal([...sound._groups].some(group => group.tag === 'cue'), false);
  assert.equal(sound._groups.has(drum), true);
  assert(sound._ambientNodes.length > 0);
});

test('an isolated drum preview can omit ambience and does not resume the main context', async () => {
  const main = create();
  await main.start();
  await main.pause();
  const preview = create({ ambience: false });
  await preview.start();
  assert.equal(preview._ambientNodes.length, 0);
  assert.equal(preview.drum(), true);
  assert.equal(main.context.state, 'suspended');
  preview.context.advance(4);
  assert.equal(preview._groups.size, 0);
});

test('missing Web Audio or failed initialization degrades to silence without throwing', async () => {
  delete globalThis.AudioContext;
  const unsupported = create();
  assert.equal(await unsupported.start(), false);
  assert.equal(unsupported.available, false);
  assert.equal(unsupported.playCue({ kind: 'surf' }), false);
  assert.equal(unsupported.drum(), false);
  assert.equal(unsupported.playBattle(), false);
  assert.equal(unsupported.dawn(), false);
  unsupported.setVolume(0.5); unsupported.setFocus('sea'); unsupported.setMode('night');
  await unsupported.pause();
  assert.equal(await unsupported.resume(), false);
  globalThis.AudioContext = class { constructor() { throw new Error('Audio unavailable'); } };
  const failed = create();
  assert.equal(await failed.start(), false);
  assert.equal(failed.context, null);
});

test('dispose releases scheduled groups and ambient nodes and forbids restart', async () => {
  const sound = create();
  await sound.start();
  sound.drum(); sound.playBattle(1, 1);
  const context = sound.context;
  sound.dispose();
  await flushAudioTransitions();
  assert.equal(context.state, 'closed');
  assert.equal(sound._groups.size, 0);
  assert.equal(sound._ambientNodes.length, 0);
  assert.equal(sound.context, null);
  assert.equal(sound.available, false);
  assert.equal(await sound.start(), false);
  assert.equal(sound.drum(), false);
  assert.doesNotThrow(() => sound.dispose());
});
