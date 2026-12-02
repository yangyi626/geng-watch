/** DOM integration tests. These do NOT render pixels or verify audible output. */
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { JSDOM, VirtualConsole } from 'jsdom';
import { build } from 'esbuild';
import { fileURLToPath } from 'node:url';
import { getNight, createRun, resolveNight, applyMorningChoice, validateState } from '../src/game.js';
import { validateSession, SAVE_KEY } from '../src/storage.js';
import { MockAudioContext, audioMetrics, flushAudioTransitions } from './helpers/mock-audio.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const markup = (await readFile(new URL('../index.html', import.meta.url), 'utf8')).replace('<script type="module" src="./src/main.js"></script>', '');
const releaseMarkup = await readFile(new URL('../Play.html', import.meta.url), 'utf8');
const bundle = (await build({ absWorkingDir: root, entryPoints: ['src/main.js'], bundle: true, write: false, format: 'iife', target: 'es2020' })).outputFiles[0].text;

async function settle() { for (let i = 0; i < 8; i++) { await flushAudioTransitions(); await new Promise(resolve => setImmediate(resolve)); } }
function make({ save, audio = true, storageDenied = false, release = false } = {}) {
  MockAudioContext.reset();
  let clock = 0, frames = [];
  const errors = [];
  const vc = new VirtualConsole();
  vc.on('jsdomError', e => errors.push(e));
  const dom = new JSDOM(release ? releaseMarkup : markup, {
    url: release ? 'file:///geng-watch/Play.html' : 'https://geng.local/', runScripts: 'dangerously', pretendToBeVisual: true, virtualConsole: vc,
    beforeParse(window) {
      window.HTMLCanvasElement.prototype.getContext = () => null; // Deliberate WebGL fallback coverage.
      window.HTMLDialogElement.prototype.showModal = function () { this.open = true; };
      window.HTMLDialogElement.prototype.close = function () { this.open = false; };
      window.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {} });
      Object.defineProperty(window.performance, 'now', { value: () => clock });
      window.requestAnimationFrame = callback => { frames.push(callback); return frames.length; };
      window.cancelAnimationFrame = () => {};
      window.URL.createObjectURL = () => 'blob:test'; window.URL.revokeObjectURL = () => {};
      if (audio) window.AudioContext = MockAudioContext;
      if (save) window.localStorage.setItem(SAVE_KEY, save);
      if (storageDenied) Object.defineProperty(window, 'localStorage', { get() { throw new Error('storage denied'); } });
      window.addEventListener('error', event => errors.push(event.error || event.message));
    },
  });
  if (!release) dom.window.eval(bundle);
  const doc = dom.window.document;
  return {
    dom, doc, errors,
    get phase() { return doc.body.dataset.phase; },
    get saved() { return JSON.parse(dom.window.localStorage.getItem(SAVE_KEY)); },
    async click(selector) {
      const element = doc.querySelector(selector);
      assert(element, `Missing UI control ${selector}`); assert(!element.disabled, `Disabled UI control ${selector}`);
      element.click(); await settle();
    },
    async advance(seconds) {
      for (let i = 0; i < Math.ceil(seconds * 20); i++) {
        clock += 50;
        for (const context of MockAudioContext.instances) context.advance(.05);
        const callbacks = frames; frames = []; for (const callback of callbacks) callback(clock);
      }
      await settle();
    },
    async close() { for (const context of MockAudioContext.instances) await context.close(); dom.window.close(); assert.deepEqual(errors, [], 'No uncaught DOM/controller errors'); },
  };
}
async function begin(h) { await h.click('#begin-button'); assert.equal(h.phase, 'intro'); await h.click('[data-action="start-night"]'); assert.equal(h.phase, 'night'); }
async function finishNight(h, alarm) {
  if (alarm) await h.click('#drum-button');
  else { await h.click('#silence-button'); await h.click('[data-action="confirm-silence"]'); }
  assert.equal(h.phase, 'long-night');
  await h.advance(1.6); await h.click('#long-skip'); assert.equal(h.phase, 'morning');
}
async function choose(h, advance = true) {
  const options = [...h.doc.querySelectorAll('#morning-choices button')];
  if (options.length) await h.click(`#morning-choices button:${advance ? 'first' : 'last'}-child`);
}

test('boot, clear listening, keyboard, pause, resume and speed maintain a playable clock', async () => {
  const h = make();
  try {
    assert.equal(h.phase, 'menu'); assert(h.doc.body.classList.contains('scene-fallback'));
    await begin(h);
    const clue = getNight(h.saved.state).clues[0];
    await h.advance(clue.at + .1);
    assert(h.doc.querySelector('#heard-count').textContent.includes('1 则'));
    await h.click(`[data-direction="${clue.direction}"]`); await h.advance(1);
    assert.equal(h.doc.querySelector('#caption-text').textContent, clue.clear);
    await h.click('[data-action="pause"][class="icon-button"]');
    const remaining = h.doc.querySelector('#time-remaining').textContent;
    const mainContext = MockAudioContext.instances[0]; const before = mainContext.currentTime;
    await h.advance(8); assert.equal(h.doc.querySelector('#time-remaining').textContent, remaining); assert.equal(mainContext.currentTime, before);
    await h.click('[data-action="close"]'); await h.advance(1.1); assert.notEqual(h.doc.querySelector('#time-remaining').textContent, remaining);
    h.doc.dispatchEvent(new h.dom.window.KeyboardEvent('keydown', { key: 'd', bubbles: true }));
    assert.equal(h.doc.querySelector('[data-direction="east"]').getAttribute('aria-pressed'), 'true');
    await h.click('[data-action="speed"]'); assert.equal(h.doc.querySelector('#speed-value').textContent, '2');
    await h.click('[data-action="speed"]'); assert.equal(h.doc.querySelector('#speed-value').textContent, '4');
    await h.click('[data-action="speed"]'); assert.equal(h.doc.querySelector('#speed-value').textContent, '1');
  } finally { await h.close(); }
});

test('one alarm only, mandatory morning choice, and reload preserve the same progress', async () => {
  const h = make(); let save;
  try {
    await begin(h);
    await h.click('#drum-button'); await h.click('#drum-button');
    assert.equal(h.saved.state.history.length, 1); assert.equal(h.saved.state.history[0].alarm, true);
    await h.advance(1.6); await h.click('#long-skip');
    assert.equal(h.doc.querySelector('#next-night-button').disabled, true);
    await choose(h); assert.equal(h.doc.querySelector('#next-night-button').disabled, false);
    assert.equal(h.saved.state.stoneProgress, 1);
    save = h.dom.window.localStorage.getItem(SAVE_KEY); assert(validateSession(JSON.parse(save)));
  } finally { await h.close(); }
  const resumed = make({ save });
  try {
    assert.equal(resumed.doc.querySelector('#continue-button').hidden, false);
    await resumed.click('#continue-button'); assert.equal(resumed.phase, 'morning');
    assert.equal(resumed.doc.querySelector('#next-night-button').disabled, false);
    assert.equal(resumed.saved.state.stoneProgress, 1);
    await resumed.click('#next-night-button'); assert.equal(resumed.phase, 'intro');
    assert(resumed.doc.querySelector('#intro-kicker').textContent.includes('第二夜'));
  } finally { await resumed.close(); }
});

test('silence confirmation resumes audio before enemy battle and audition leaves main time frozen', async () => {
  const h = make();
  try {
    await begin(h); await finishNight(h, false); await choose(h); await h.click('#next-night-button'); await h.click('[data-action="start-night"]');
    const mainContext = MockAudioContext.instances[0];
    await h.click('[data-action="pause"][class="icon-button"]'); await h.click('#overlay [data-action="settings"]');
    const pausedAt = mainContext.currentTime;
    await h.click('[data-action="test-sound"]');
    assert.equal(MockAudioContext.instances.length, 2);
    assert.equal(mainContext.state, 'suspended'); await h.advance(2); assert.equal(mainContext.currentTime, pausedAt);
    await h.click('[data-action="close"]'); assert.equal(mainContext.state, 'running');
    await h.click('#silence-button');
    const before = audioMetrics.sources.length;
    await h.click('[data-action="confirm-silence"]');
    assert.equal(h.phase, 'long-night'); assert.equal(mainContext.state, 'running');
    assert(audioMetrics.sources.length > before, 'The no-alarm enemy battle must actually schedule sound');
  } finally { await h.close(); }
});

test('nine nights, three teaching choices, ending, collection, and replay work end to end', async () => {
  const h = make();
  try {
    await h.click('#begin-button');
    for (let n = 1; n <= 9; n++) {
      await h.click('[data-action="start-night"]');
      await finishNight(h, [2, 4, 6, 7, 9].includes(n));
      await choose(h);
      assert.equal(h.saved.state.history.length, n); assert(validateState(h.saved.state));
      await h.click('#next-night-button');
      assert.equal(h.phase, n === 9 ? 'ending' : 'intro');
    }
    assert.equal(h.doc.querySelector('#ending-title').textContent, '传灯');
    assert.equal(h.saved.state.residents.filter(p => p.alive).length, 20);
    await h.click('#ending-screen [data-action="menu"]'); await h.click('[data-action="collection"]');
    assert(h.doc.querySelector('#overlay-content').textContent.includes('传灯'));
    await h.click('[data-action="close"]'); await h.click('#begin-button');
    assert.equal(h.phase, 'intro'); assert.equal(h.saved.state.history.length, 0);
  } finally { await h.close(); }
});

test('automatic dawn resolves silence and missing audio / localStorage still allow a complete night', async () => {
  const h = make({ audio: false, storageDenied: true });
  try {
    await begin(h); await h.advance(71);
    assert.equal(h.phase, 'long-night'); await h.advance(12.1); assert.equal(h.phase, 'morning');
    assert(h.doc.querySelector('#report-trust').textContent.includes('72'));
    await choose(h); await h.click('#next-night-button'); assert.equal(h.phase, 'intro');
  } finally { await h.close(); }
});

test('a corrupt session never exposes a continue button or renders untrusted report markup', async () => {
  const r = resolveNight(createRun('bad-import'), { alarm: false });
  const invalid = { format: 'geng-watch', version: 1, state: r.state, phase: 'morning', report: structuredClone(r.report), elapsed: 0, longElapsed: 0, focus: null, speed: 1, entries: [], fired: [], heard: [] };
  invalid.report.trustBefore = '<img src=x onerror=alert(1)>';
  const h = make({ save: JSON.stringify(invalid) });
  try { assert.equal(h.doc.querySelector('#continue-button').hidden, true); assert.equal(h.doc.querySelectorAll('#app img').length, 0); await begin(h); }
  finally { await h.close(); }
});

test('the actual minified offline HTML boots from a file URL and completes a night without module loading', async () => {
  const h = make({ release: true });
  try {
    assert.equal(h.phase, 'menu');
    assert.equal(h.doc.querySelectorAll('script[src],link[rel="stylesheet"]').length, 0);
    await begin(h); await finishNight(h, false); await choose(h);
    await h.click('#next-night-button'); assert.equal(h.phase, 'intro');
    assert(h.doc.querySelector('#intro-kicker').textContent.includes('第二夜'));
  } finally { await h.close(); }
});
