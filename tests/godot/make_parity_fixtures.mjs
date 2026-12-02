// Use the preserved Three.js rules as the migration oracle. Fixtures stay outside Git.
import { createWriteStream } from 'node:fs';
import { once } from 'node:events';
import { createRun, getNight, resolveNight, applyMorningChoice, getEnding } from '../../src/game.js';
import { STONE_EVENTS } from '../../src/content.js';

const output = createWriteStream(process.argv[2] || '/tmp/geng-parity.jsonl');
const routes = Array.from({ length: 512 }, (_, mask) => ({ seed: 'native-parity', mask, inherit: false }));
for (const seed of ['守望·更', '潮🌊灯🏮', 'watch-2026', '0', 'a'.repeat(210), ' edge seed ', 'é\n海', 'north|night:9']) {
  for (const mask of [0, 511, 82, 338, 170, 293]) {
    routes.push({ seed, mask, inherit: false }, { seed, mask, inherit: true });
  }
}
const endings = new Set();
for (const route of routes) {
  let state = createRun(route.seed);
  const initial = structuredClone(state), steps = [];
  while (!state.finished) {
    const night = getNight(state);
    const alarm = !!(route.mask & (1 << (night.number - 1)));
    const heard = night.clues.filter((_, i) => (i + night.number) % 2).map(c => c.id);
    let result = resolveNight(state, { alarm, heard });
    const resolved = structuredClone(result);
    let choice = null;
    if (result.report.morning.choices.length) {
      const advance = STONE_EVENTS[night.number]?.advanceChoice;
      choice = route.inherit ? advance : result.report.morning.choices.find(c => c.id !== advance).id;
      result = applyMorningChoice(result.state, result.report, choice);
    }
    steps.push({ night, alarm, heard, resolved, choice, after: result });
    state = result.state;
  }
  const ending = getEnding(state);
  endings.add(ending.id);
  if (!output.write(JSON.stringify({ route, initial, steps, ending }) + '\n')) await once(output, 'drain');
}
output.end();
await once(output, 'finish');
console.log(JSON.stringify({ routes: routes.length, endings: [...endings] }));
