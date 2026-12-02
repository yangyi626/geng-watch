import test from 'node:test';
import assert from 'node:assert/strict';
import { createRun, getNight, resolveNight, applyMorningChoice } from '../src/game.js';
import { validateSession, parseSession, saveSession, loadSession, loadSettings, saveSettings, getCollection, addEnding } from '../src/storage.js';

const store = new Map();
globalThis.localStorage = { getItem: key => store.get(key) ?? null, setItem: (key, value) => store.set(key, String(value)) };
globalThis.matchMedia = () => ({ matches: false });
const wrap = (state, phase = 'intro', report = null) => ({ format: 'geng-watch', version: 1, state, phase, report, elapsed: 0, longElapsed: 0, focus: null, speed: 1, entries: [], fired: [], heard: [] });

test('every playable phase survives persistence, including unresolved morning choice', () => {
  const state = createRun('storage-test');
  const initial = wrap(state);
  assert.equal(saveSession(initial), true);
  assert.deepEqual(loadSession(), initial);
  const night = { ...initial, phase: 'night', elapsed: 22, focus: 'west', speed: 4 };
  const c = getNight(state).clues[0];
  night.entries = [{ ...c, clarified: true }]; night.heard = [c.id]; night.fired = [c.id];
  assert.deepEqual(parseSession(JSON.stringify(night)), night);
  let resolved = resolveNight(state, { alarm: false });
  for (const phase of ['long-night', 'morning']) assert.ok(validateSession(wrap(resolved.state, phase, resolved.report)));
  resolved = applyMorningChoice(resolved.state, resolved.report, resolved.report.morning.choices[0].id);
  const morning = wrap(resolved.state, 'morning', resolved.report);
  assert.ok(saveSession(morning));
  assert.deepEqual(loadSession(), morning);
});

test('corrupt / stale / oversized imported sessions are rejected before rendering', () => {
  const result = resolveNight(createRun('storage-reject'), { alarm: false });
  const normal = wrap(result.state, 'morning', result.report);
  const mutations = [
    s => { s.report.morning.choices = 'broken'; },
    s => { s.report.trustBefore = '<img src=x onerror=alert(1)>'; },
    s => { s.focus = 'unknown'; },
    s => { s.speed = 999; },
    s => { s.elapsed = -1; },
    s => { s.longElapsed = Infinity; },
    s => { s.phase = 'ending'; },
    s => { s.version = 500; },
    s => { s.entries = [{ id: 'x', direction: 'bad', vague: '', clear: '', at: 5, clarified: false }]; },
    s => { s.entries = Array(51).fill({ id: 'x', direction: 'sea', vague: '', clear: '', at: 5, clarified: false }); },
    s => { s.fired = [42]; },
  ];
  for (const mutate of mutations) { const damaged = structuredClone(normal); mutate(damaged); assert.equal(validateSession(damaged), false); }
  let later = applyMorningChoice(result.state, result.report, result.report.morning.choices[0].id);
  later = resolveNight(later.state, { alarm: true });
  assert.equal(validateSession(wrap(later.state, 'morning', result.report)), false);
  assert.throws(() => parseSession('{broken'), /JSON/);
  assert.throws(() => parseSession('x'.repeat(1024 * 1024 + 1)), /大小/);
});

test('storage denial is recoverable and settings/endings are sanitized and local', () => {
  saveSettings({ volume: 900, quality: 'low', muted: true, waves: true, largeText: false, reducedMotion: false });
  assert.equal(loadSettings().volume, 1);
  addEnding({ id: 'lights', title: '万家灯火' }, 'a'); addEnding({ id: 'lights', title: '万家灯火' }, 'b');
  assert.equal(getCollection().filter(e => e.id === 'lights').length, 1);
  const original = globalThis.localStorage;
  globalThis.localStorage = { getItem() { throw new Error('denied'); }, setItem() { throw new Error('denied'); } };
  assert.equal(loadSession(), null); assert.equal(saveSession(wrap(createRun('denied'))), false);
  assert.equal(loadSettings().volume, .65);
  globalThis.localStorage = original;
});
