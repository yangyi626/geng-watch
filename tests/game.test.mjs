import test from 'node:test';
import assert from 'node:assert/strict';
import {
  createRun, getNight, getDefense, resolveNight, applyMorningChoice,
  getEnding, validateState, RESIDENTS, DIRECTIONS,
} from '../src/game.js';

const snapshot = value => JSON.parse(JSON.stringify(value));
function freezeDeep(value) {
  Object.freeze(value);
  for (const child of Object.values(value)) if (child && typeof child === 'object') freezeDeep(child);
  return value;
}
function play(seed, chooseAlarm, teach = false) {
  let state = createRun(seed);
  while (!state.finished) {
    let result = resolveNight(state, { alarm: chooseAlarm(getNight(state), state), night: state.night });
    if (teach && result.report.morning.choices.length) {
      result = applyMorningChoice(result.state, result.report, result.report.morning.choices[0].id);
    }
    state = result.state;
  }
  return state;
}

test('a new run is complete, serializable, and validates after a JSON round trip', () => {
  const state = createRun('  test-seed  ');
  assert.equal(state.seed, 'test-seed');
  assert.equal(state.night, 1);
  assert.equal(state.trust, 70);
  assert.equal(state.residents.length, 20);
  assert.equal(new Set(state.residents.map(person => person.id)).size, RESIDENTS.length);
  assert.ok(state.residents.every(person => person.alive));
  assert.ok(validateState(snapshot(state)));
  assert.equal(getEnding(state), null);
});

test('response tiers have exact boundaries, including silence at zero trust', () => {
  for (const [trust, expected] of [[0, 0], [1, 0.2], [39, 0.2], [40, 0.6], [69, 0.6], [70, 1], [100, 1]]) {
    assert.equal(getDefense(trust), expected, `trust ${trust}`);
  }
  assert.equal(getDefense(NaN), 0);
  assert.equal(getDefense(-1), 0);
});

test('four directions agree with the interface and spatial audio convention', () => {
  const west = DIRECTIONS.find(direction => direction.id === 'west');
  const east = DIRECTIONS.find(direction => direction.id === 'east');
  assert.equal(west.key, '1');
  assert.ok(west.pan < 0);
  assert.equal(east.key, '3');
  assert.ok(east.pan > 0);
});

test('seeded nights restore exactly and retain the authored nine-night threat skeleton', () => {
  const state = createRun('score');
  for (let number = 1; number <= 9; number++) {
    const night = getNight({ ...state, night: number });
    assert.deepEqual(night, getNight(snapshot({ ...state, night: number })));
    if (number < 9) assert.equal(night.threat, [0, 1, 0, 2, 0, 1, 3, 0][number - 1]);
    else assert.ok(night.threat >= 1 && night.threat <= 3);
    assert.ok(night.duration >= 60 && night.duration <= 120);
    assert.equal(new Set(night.clues.map(clue => clue.id)).size, night.clues.length);
    assert.ok(night.clues.every(clue => clue.at >= 0 && clue.at + clue.duration < night.duration));
    assert.ok(night.clues.every(clue => DIRECTIONS.some(direction => direction.id === clue.direction)));
    assert.ok(night.clues.every(clue => clue.vague && clue.clear && clue.intensity > 0 && clue.intensity <= 1));
    assert.ok(night.clues.some((clue, i, clues) => i > 0 && clue.at < clues[i - 1].at + clues[i - 1].duration));
  }
});

test('different seeds expose multiple sound variants and all three final threats', () => {
  const openings = new Set();
  const finalThreats = new Set();
  for (let i = 0; i < 80; i++) {
    const state = createRun(`variety-${i}`);
    openings.add(getNight(state).clues[0].clear);
    finalThreats.add(getNight({ ...state, night: 9 }).threat);
  }
  assert.ok(openings.size >= 2);
  assert.deepEqual([...finalThreats].sort(), [1, 2, 3]);
});

test('every sound category appears in both safe and dangerous scores', () => {
  const categories = new Map();
  for (let seed = 0; seed < 12; seed++) {
    const state = createRun(`kinds-${seed}`);
    for (let night = 1; night <= 9; night++) {
      const score = getNight({ ...state, night });
      for (const clue of score.clues) {
        if (!categories.has(clue.kind)) categories.set(clue.kind, new Set());
        categories.get(clue.kind).add(score.threat > 0);
      }
    }
  }
  assert.equal(categories.size, 9);
  for (const [kind, evidence] of categories) assert.equal(evidence.size, 2, `${kind} must not alone reveal safety or danger`);
});

test('resolution is immutable and advances exactly one decision', () => {
  const original = freezeDeep(createRun('immutable'));
  const night = getNight(original);
  const decision = freezeDeep({ alarm: false, night: 1, heard: [night.clues[0].id, night.clues[0].id, 'invented'] });
  const result = resolveNight(original, decision);
  assert.equal(original.night, 1);
  assert.equal(original.history.length, 0);
  assert.equal(result.state.night, 2);
  assert.equal(result.state.history.length, 1);
  assert.deepEqual(result.report.heard, [night.clues[0].id]);
  assert.deepEqual(resolveNight(original, decision), result);
  assert.throws(() => resolveNight(result.state, { alarm: true, night: 1 }), /已经记下/);
  assert.throws(() => resolveNight(original, {}), /必须明确/);
});

test('a quiet silence raises trust by two without losing a named resident', () => {
  const result = resolveNight(createRun('quiet'), { alarm: false });
  assert.equal(result.report.outcome, 'quiet');
  assert.equal(result.report.trustDelta, 2);
  assert.equal(result.report.lost.length, 0);
  assert.equal(result.report.saved.length, 20);
  assert.ok(validateState(result.state));
});

test('false alarms cost 8–12 trust and repeated false alarms escalate', () => {
  const state = createRun('false');
  const first = resolveNight(state, { alarm: true });
  const repeated = resolveNight({ ...state, falseStreak: 2 }, { alarm: true });
  assert.equal(first.report.outcome, 'false-alarm');
  assert.ok(first.report.trustDelta <= -8 && first.report.trustDelta >= -12);
  assert.equal(repeated.report.trustDelta, first.report.trustDelta - 8);
  assert.equal(first.state.falseStreak, 1);
});

test('a raid uses trust before the decision; a later +5 cannot retroactively improve defense', () => {
  const state = { ...createRun('threshold'), night: 2, trust: 65 };
  const result = resolveNight(state, { alarm: true });
  assert.equal(result.report.defense, 0.6);
  assert.equal(result.report.trustAfter, 70);
  assert.equal(result.report.lost.length, 1);
  assert.equal(result.report.outcome, 'breach');
  const protectedResult = resolveNight({ ...state, trust: 70 }, { alarm: true });
  assert.equal(protectedResult.report.defense, 1);
  assert.equal(protectedResult.report.lost.length, 0);
  assert.equal(protectedResult.report.outcome, 'defended');
});

test('missing a raid has concrete casualties and a trust consequence', () => {
  const result = resolveNight({ ...createRun('miss'), night: 4 }, { alarm: false });
  assert.equal(result.report.threat, 2);
  assert.equal(result.report.trustDelta, -16);
  assert.equal(result.report.lost.length, 3);
  assert.equal(result.report.lost[0].alive, false);
  assert.ok(result.report.lost.some(person => person.id === 'granny'));
  assert.ok(result.report.damage.some(description => description.includes('井边婆婆')));
  assert.ok(result.report.lost.every(person => person.name && person.street && person.lostOn === 4));
});

test('morning choices are pure, recorded, and cannot be applied twice or replaced', () => {
  const initial = resolveNight(createRun('stone'), { alarm: false });
  const before = snapshot(initial);
  const taught = applyMorningChoice(initial.state, initial.report, 'teach');
  assert.deepEqual(initial, before);
  assert.equal(taught.state.stoneProgress, 1);
  assert.equal(taught.report.morning.selectedChoiceId, 'teach');
  assert.ok(taught.report.morning.response);
  assert.equal(taught.state.history[0].morning.selectedChoiceId, 'teach');
  const repeated = applyMorningChoice(taught.state, taught.report, 'send-home');
  assert.deepEqual(repeated, taught);
  assert.ok(validateState(taught.state));
  assert.throws(() => applyMorningChoice(initial.state, initial.report, 'invented'), /没有这项/);
  const next = resolveNight(taught.state, { alarm: true });
  assert.throws(() => applyMorningChoice(next.state, taught.report, 'teach'), /刚刚过去/);
});

test('a nine-night careful run preserves everyone and concludes with 万家灯火', () => {
  const state = play('lights', night => night.threat > 0);
  assert.equal(state.night, 10);
  assert.equal(state.history.length, 9);
  assert.equal(state.trust, 100);
  assert.ok(state.residents.every(person => person.alive));
  assert.equal(getEnding(state).id, 'lights');
  assert.equal(getNight(state), null);
  assert.ok(validateState(state));
  assert.throws(() => resolveNight(state, { alarm: true }), /已经结束/);
});

test('all three stone scenes, in order, unlock 传灯; incomplete teaching does not', () => {
  const complete = play('legacy', night => night.threat > 0, true);
  assert.equal(complete.stoneProgress, 3);
  assert.equal(getEnding(complete).id, 'legacy');
  assert.ok(getEnding(complete).legacy.length >= 4);
  assert.ok(validateState(complete));
  const incomplete = play('legacy', night => night.threat > 0, false);
  assert.equal(incomplete.stoneProgress, 0);
  assert.equal(getEnding(incomplete).id, 'lights');
  const deadStone = snapshot(complete);
  deadStone.residents.find(person => person.id === 'stone').alive = false;
  assert.notEqual(getEnding(deadStone).id, 'legacy');
});

test('trust zero means no response on the final night, even when the drum is struck', () => {
  const state = { ...createRun('mute'), night: 9, trust: 0 };
  const result = resolveNight(state, { alarm: true });
  assert.equal(result.report.defense, 0);
  assert.equal(result.state.trust, 0);
  assert.equal(result.report.saved.length, 0);
  assert.equal(result.report.lost.length, 20);
  assert.equal(getEnding(result.state).id, 'mute');
});

test('loss of more than half the town ends the run with 空巷', () => {
  const state = play('coverage', () => false);
  assert.ok(state.residents.filter(person => person.alive).length < 10);
  assert.equal(getEnding(state).id, 'empty');
  assert.ok(validateState(state));
});

test('all 512 decisions are finite, validate, and make four ordinary conclusions naturally reachable', () => {
  const endings = new Set();
  for (let route = 0; route < 512; route++) {
    const state = play('coverage', night => Boolean(route & (1 << (night.number - 1))));
    assert.ok(state.history.length <= 9);
    assert.ok(state.trust >= 0 && state.trust <= 100);
    assert.ok(validateState(snapshot(state)), `invalid route ${route}`);
    const lossIds = state.history.flatMap(report => report.lost.map(person => person.id));
    assert.equal(new Set(lossIds).size, lossIds.length, `duplicate casualty on route ${route}`);
    endings.add(getEnding(state).id);
  }
  assert.deepEqual([...endings].sort(), ['empty', 'lights', 'mute', 'unfinished']);
});

test('save validation rejects malformed, incompatible, and internally inconsistent data', () => {
  assert.equal(validateState(null), false);
  assert.equal(validateState('save'), false);
  const state = createRun('validation');
  const corruptions = [
    { ...state, version: 99 }, { ...state, trust: NaN }, { ...state, trust: 101 },
    { ...state, night: 10 }, { ...state, residents: [] },
    { ...state, residents: state.residents.map(() => state.residents[0]) },
    { ...state, stoneProgress: 3 }, { ...state, finished: true },
    { ...state, seed: '' }, { ...state, falseStreak: -1 },
  ];
  for (const corrupt of corruptions) assert.equal(validateState(corrupt), false);
  const resolved = resolveNight(state, { alarm: false }).state;
  const fabricatedDeath = snapshot(resolved);
  fabricatedDeath.residents[0].alive = false;
  assert.equal(validateState(fabricatedDeath), false);
  const badHistory = snapshot(resolved);
  badHistory.history[0].trustBefore = 50;
  assert.equal(validateState(badHistory), false);
});

test('malformed report and morning structures cannot reach the renderer through a valid save', () => {
  const resolved = resolveNight(createRun('bad-morning'), { alarm: false }).state;
  const mutations = [
    report => { report.morning.choices = 'not an array'; },
    report => { report.morning.choices = [null]; },
    report => { report.morning.selectedChoiceId = 'missing'; },
    report => { report.morning.response = 'unearned response'; },
    report => { report.morning.text = null; },
    report => { report.saved[0] = null; },
    report => { report.saved[1] = report.saved[0]; },
    report => { report.saved[0].alive = false; },
    report => { report.damage = ['safe', null]; },
    report => { report.heard = [null]; },
    report => { report.defense = 0.3; },
  ];
  for (const mutate of mutations) {
    const damaged = snapshot(resolved);
    mutate(damaged.history[0]);
    assert.equal(validateState(damaged), false);
  }
  assert.ok(validateState(resolved));
});
