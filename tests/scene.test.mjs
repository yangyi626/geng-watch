import test from 'node:test';
import assert from 'node:assert/strict';
import { WatchScene } from '../src/scene.js';

// These are failure-path tests, not a replacement for real WebGL/browser QA.
// They exercise the actual Three.js renderer constructor with an unavailable
// context, so partial construction follows the same path as a blocked GPU.
function eventSurface() {
  const listeners = new Map();
  return {
    addEventListener(type, listener) {
      if (typeof listener !== 'function') return;
      if (!listeners.has(type)) listeners.set(type, new Set());
      listeners.get(type).add(listener);
    },
    removeEventListener(type, listener) { listeners.get(type)?.delete(listener); },
    listenerCount() { return [...listeners.values()].reduce((sum, set) => sum + set.size, 0); },
  };
}

function unavailableEnvironment(t, getContext = () => null) {
  const previousWindow = Object.getOwnPropertyDescriptor(globalThis, 'window');
  const windowSurface = { ...eventSurface(), innerWidth: 960, innerHeight: 640, devicePixelRatio: 1 };
  Object.defineProperty(globalThis, 'window', { configurable: true, writable: true, value: windowSurface });
  t.after(() => {
    if (previousWindow) Object.defineProperty(globalThis, 'window', previousWindow);
    else delete globalThis.window;
  });
  // Three logs the expected context-creation failure before handing it back.
  t.mock.method(console, 'error', () => {});
  const canvas = {
    ...eventSurface(), width: 960, height: 640, style: {}, getContext,
    setAttribute() {}, getBoundingClientRect: () => ({ width: 960, height: 640 }),
  };
  return { canvas, windowSurface };
}

function continueWithoutRendering(scene) {
  scene.setQuality('low');
  scene.setReducedMotion(true);
  scene.setNight(4);
  scene.setLanterns(.5);
  scene.setMode('night');
  for (const direction of ['sea', 'east', 'west', 'town', null]) scene.setFocus(direction);
  scene.pulse('sea', .8);
  scene.update(.016, 1);
  scene.setMode('long-night');
  scene.strikeDrum();
  scene.update(.016, 2);
  scene.setMode('morning');
  scene.resize();
  scene.setMode('ending');
  scene.setMode('menu');
  scene.setQuality('high');
  scene.setReducedMotion(false);
  scene.update(0, 3);
}

test('no WebGL context leaves every game-facing scene operation usable', async t => {
  const { canvas } = unavailableEnvironment(t);
  const errors = [];
  const scene = new WatchScene(canvas, { onError: error => errors.push(error) });

  assert.equal(scene.available, false);
  assert.equal(errors.length, 1);
  assert.ok(errors[0] instanceof Error);
  assert.doesNotThrow(() => continueWithoutRendering(scene));
  await Promise.resolve(); // Allow the documented deferred cleanup to run.
  assert.doesNotThrow(() => continueWithoutRendering(scene));
  assert.equal(errors.length, 1, 'ordinary game actions must not repeat the error notification');
});

test('a browser-denied context reports the original failure once and removes partial listeners', async t => {
  const denied = new Error('The browser denied access to its graphics context');
  const { canvas, windowSurface } = unavailableEnvironment(t, () => { throw denied; });
  const errors = [];
  const scene = new WatchScene(canvas, { quality: 'low', reducedMotion: true, onError: error => errors.push(error) });

  assert.equal(scene.available, false);
  assert.deepEqual(errors, [denied]);
  assert.doesNotThrow(() => continueWithoutRendering(scene));
  await Promise.resolve();
  assert.equal(canvas.listenerCount(), 0, 'failed construction must not retain canvas listeners');
  assert.equal(windowSurface.listenerCount(), 0);
  assert.deepEqual(errors, [denied]);
});

test('manual disposal before queued failure cleanup is idempotent across repeated attempts', async t => {
  const { canvas, windowSurface } = unavailableEnvironment(t);
  let failureCount = 0;
  const scenes = [];

  for (let attempt = 0; attempt < 4; attempt++) {
    const scene = new WatchScene(canvas, { onError: () => { failureCount++; } });
    scenes.push(scene);
    assert.doesNotThrow(() => { scene.dispose(); scene.dispose(); });
  }
  await Promise.resolve();
  for (const scene of scenes) {
    assert.equal(scene.available, false);
    assert.doesNotThrow(() => { scene.dispose(); continueWithoutRendering(scene); scene.dispose(); });
  }
  assert.equal(failureCount, scenes.length, 'each failed attempt should notify exactly once');
  assert.equal(canvas.listenerCount(), 0, 'repeated failures must not accumulate listeners');
  assert.equal(windowSurface.listenerCount(), 0);
});
