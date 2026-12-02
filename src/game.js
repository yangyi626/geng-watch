/**
 * Deterministic, serializable game rules. This module knows nothing about DOM,
 * Three.js, real time, or audio. The controller owns the single decision latch.
 */
import {
  DIRECTIONS, RESIDENTS, NIGHT_TITLES, NIGHT_OPENINGS, NIGHT_DURATIONS,
  SOUND_SCORES, MORNING_POOLS, STONE_EVENTS, ENDINGS,
} from './content.js';

export { DIRECTIONS, RESIDENTS, NIGHT_TITLES } from './content.js';
export const SAVE_VERSION = 1;
export const TOTAL_NIGHTS = 9;
const OUTCOMES = new Set(['quiet', 'false-alarm', 'defended', 'breach']);
const THREAT_SKELETON = [0, 1, 0, 2, 0, 1, 3, 0];
const BASE_LOSSES = [0, 1, 3, 5];
const copy = value => JSON.parse(JSON.stringify(value));
const clamp = (value, low, high) => Math.max(low, Math.min(high, value));

/** Stable 32-bit FNV-1a seed, followed by Mulberry32. No Math.random in rules. */
export function seededRandom(seed) {
  let value = 2166136261;
  for (const letter of String(seed)) {
    value ^= letter.charCodeAt(0);
    value = Math.imul(value, 16777619);
  }
  return () => {
    value += 0x6D2B79F5;
    let next = value;
    next = Math.imul(next ^ (next >>> 15), next | 1);
    next ^= next + Math.imul(next ^ (next >>> 7), next | 61);
    return ((next ^ (next >>> 14)) >>> 0) / 4294967296;
  };
}

export function createRun(seed = `watch-${Date.now().toString(36)}`) {
  const normalizedSeed = String(seed).trim().slice(0, 200) || 'geng';
  return {
    version: SAVE_VERSION,
    seed: normalizedSeed,
    night: 1,
    trust: 70,
    residents: RESIDENTS.map(person => ({ ...person, alive: true })),
    history: [],
    stoneProgress: 0,
    falseStreak: 0,
    finished: false,
    endReason: null,
  };
}

/** Fraction of the town that responds effectively to the drum. */
export function getDefense(trust) {
  if (!Number.isFinite(trust) || trust <= 0) return 0;
  if (trust >= 70) return 1;
  if (trust >= 40) return 0.6;
  return 0.2;
}

export function getNight(state) {
  if (state.finished) return null;
  const number = state.night;
  if (!Number.isInteger(number) || number < 1 || number > TOTAL_NIGHTS) {
    throw new RangeError('守更夜数无效。');
  }
  const random = seededRandom(`${state.seed}|night:${number}`);
  const variant = Math.floor(random() * SOUND_SCORES[number - 1].length);
  const duration = NIGHT_DURATIONS[number - 1];
  const threat = number === 9 ? 1 + Math.floor(random() * 3) : THREAT_SKELETON[number - 1];
  const clues = SOUND_SCORES[number - 1][variant].map((entry, index) => {
    const [percent, direction, kind, vague, clear, intensity, length] = entry;
    return {
      id: `n${number}-v${variant}-c${index}`,
      at: Math.max(2, Math.round((percent / 100) * duration + (random() - 0.5) * 2)),
      duration: length,
      direction, kind, vague, clear,
      intensity: Number(clamp(intensity + (random() - 0.5) * 0.06, 0.18, 0.88).toFixed(2)),
    };
  });
  // An identical neutral observation occurs in both safe and dangerous scores.
  // Even the presence of an apparently ordinary wave cannot prove safety.
  clues.push({
    id: `n${number}-ambient`, at: Math.round(duration * 0.36), duration: 8,
    direction: 'sea', kind: 'surf', vague: '潮声缓缓涌上来。',
    clear: '浪一层接着一层退下去，中间夹着细碎的沙声。', intensity: 0.28,
  });
  clues.sort((a, b) => a.at - b.at || a.id.localeCompare(b.id));
  const chen = state.residents.find(person => person.id === 'chen');
  let context = '';
  if (chen?.alive && number === 5) {
    context = state.trust >= 60
      ? '陈伯把一盏小灯留在城门下。「夜里冷。」他说完便走了。'
      : '陈伯在城门下站了一会儿。「人要做工，也要睡觉。」他的声音很轻。';
  }
  if (chen?.alive && number === 8) {
    context = state.trust >= 40
      ? '陈伯说：「有些夜，什么也不发生。也得有人守。」'
      : '陈伯看着磨损的鼓槌，没有抬头。「他们还会起来么？」';
  }
  return {
    number, title: NIGHT_TITLES[number - 1], opening: NIGHT_OPENINGS[number - 1],
    duration, threat, clues, context,
  };
}

function selectCasualties(state, number, count, alarm, random) {
  const ranked = state.residents.filter(person => person.alive).map(person => {
    let priority = random() * 10;
    // Key figures remain present long enough to become people, not random names.
    if (person.id === 'stone') priority += number < 7 ? 100 : 4;
    if (person.id === 'chen') priority += number < 8 ? 60 : 4;
    if (person.id === 'lin') priority += number < 6 ? 50 : 3;
    if (person.id === 'lin-cheng' && number < 4) priority += 50;
    if (person.id === 'granny') priority += number < 4 ? 50 : 2;
    if (person.id === 'granny' && number === 4 && !alarm) priority = -1;
    return { person, priority };
  }).sort((a, b) => a.priority - b.priority || a.person.id.localeCompare(b.person.id));
  return ranked.slice(0, count).map(entry => entry.person);
}

function chooseMorning(state, number, outcome, random) {
  const stone = state.residents.find(person => person.id === 'stone');
  const event = STONE_EVENTS[number];
  if (stone?.alive && event && state.stoneProgress === event.requires) {
    const result = copy(event);
    // The effect is kept in the authored event table, not in the saved/user-facing choice.
    delete result.advanceChoice;
    delete result.requires;
    result.selectedChoiceId = null;
    result.response = '';
    return result;
  }
  const aliveIds = new Set(state.residents.filter(person => person.alive).map(person => person.id));
  const candidates = MORNING_POOLS[outcome].filter(event => !event.actor || aliveIds.has(event.actor));
  const eventChoice = copy(candidates[Math.floor(random() * candidates.length)]);
  return { ...eventChoice, choices: [], selectedChoiceId: null, response: '' };
}

function composeAccount(night, alarm, defense, lost, state) {
  const n = night.number;
  if (!night.threat) {
    if (alarm) {
      return {
        heading: n === 3 ? '归来的，只是一条渔船。' : '人们起来了。海上没有敌人。',
        body: n === 3
          ? '林成的船在西埠泊下，船舱里只有鱼篓和湿透的被褥。林嫂一夜没有合眼。上墙的人，天亮后还要做工。'
          : '灯一盏盏亮过，又一盏盏灭下去。等到天亮，岸上没有陌生的脚印。有人从墙下走过，没有朝你抬头。',
      };
    }
    return {
      heading: n === 3 ? '船回来了。门也开了。' : '平常的早晨。',
      body: n === 3
        ? '林成的船在天亮前靠上西埠。林嫂把炉火重新生起来，船头那条红布晾在门边。'
        : n === 8
          ? '那几声你几乎敲鼓的响动，天亮后有了模样：一根断绳，一只空船，一群落在礁上的鸟。'
          : '海潮照常退下去，街巷照常醒来。没有人知道，你曾在黑暗里把那些声音辨认了多少遍。',
    };
  }
  if (lost.length === 0) {
    return {
      heading: '镇子醒了，像什么也没发生。',
      body: '鼓响以后，人们及时上了城墙。岸边留下一些陌生的脚印，随后又被潮水抹掉。每一扇门里的人，都还在。',
    };
  }
  if (!alarm) {
    return {
      heading: '有些门，天亮也没有打开。',
      body: '没有鼓声。最先传来的，是岸边的喊叫。等街坊推开门，火已经越过了窄巷。你记得自己听到过一些声音。',
    };
  }
  if (defense === 0) {
    return {
      heading: '鼓声没有换来脚步。',
      body: '你敲了鼓。石阶上却一直没有人。那声音在墙外传得很远，近处的门，仍旧关着。',
    };
  }
  return {
    heading: '鼓响过。人却没有来齐。',
    body: defense === 0.6
      ? '有人披衣上墙，也有人等着邻居先开门。等到援手赶来，靠海的街巷已经受了损。'
      : '只有很少的人带着灯上来。你敲出的每一声都很用力，回应却越来越远。',
  };
}

/**
 * Resolve exactly one night from an immutable input. The caller must latch its
 * decision and replace its state with the returned state; a resolved night can
 * never be resolved again through the returned state.
 */
export function resolveNight(input, decision = {}) {
  if (!input || input.finished || input.night > TOTAL_NIGHTS) throw new Error('这一轮守更已经结束。');
  if (typeof decision.alarm !== 'boolean') throw new TypeError('必须明确选择敲鼓或沉默。');
  if (decision.night !== undefined && decision.night !== input.night) throw new Error('这一夜的决断已经记下。');
  const state = copy(input);
  const night = getNight(state);
  const random = seededRandom(`${state.seed}|resolve:${night.number}`);
  const alarm = decision.alarm;
  const trustBefore = state.trust;
  const defense = alarm ? getDefense(trustBefore) : 0;
  let trustChange;
  if (night.threat === 0 && alarm) {
    trustChange = -(8 + Math.floor(random() * 5) + state.falseStreak * 4);
    state.falseStreak += 1;
  } else if (night.threat > 0 && alarm) {
    trustChange = trustBefore === 0 ? 0 : 5;
    state.falseStreak = 0;
  } else if (night.threat === 0) {
    trustChange = 2;
    state.falseStreak = 0;
  } else {
    // Omitted in the design's numeric table. A missed raid also costs trust,
    // so both warning and silence carry consistent social consequences.
    trustChange = -(12 + night.threat * 2);
  }
  state.trust = clamp(trustBefore + trustChange, 0, 100);
  const muteFinale = night.number === TOTAL_NIGHTS && trustBefore === 0 && night.threat > 0;
  const lossCount = muteFinale
    ? state.residents.filter(person => person.alive).length
    : Math.ceil(BASE_LOSSES[night.threat] * (1 - defense));
  const casualties = selectCasualties(state, night.number, lossCount, alarm, random);
  const lostIds = new Set(casualties.map(person => person.id));
  for (const person of state.residents) {
    if (lostIds.has(person.id)) {
      person.alive = false;
      person.lostOn = night.number;
    }
  }
  const lost = state.residents.filter(person => lostIds.has(person.id));
  const saved = state.residents.filter(person => person.alive);
  const outcome = night.threat === 0
    ? (alarm ? 'false-alarm' : 'quiet')
    : (lost.length ? 'breach' : 'defended');
  const account = composeAccount(night, alarm, defense, lost, state);
  const streets = [...new Set(lost.map(person => person.street))];
  const damage = streets.map(street => `${street}的屋门与沿街铺面受损。`);
  if (night.number === 4 && lost.length) {
    damage.unshift('古井巷：井边婆婆的屋顶塌了。那只盛水的碗，压在瓦下。');
  }
  const validClues = new Set(night.clues.map(clue => clue.id));
  const heard = [...new Set(Array.isArray(decision.heard) ? decision.heard : [])].filter(id => validClues.has(id));
  const report = {
    id: `night-${night.number}`,
    night: night.number,
    title: night.title,
    alarm,
    threat: night.threat,
    defense,
    trustBefore,
    trustAfter: state.trust,
    trustDelta: state.trust - trustBefore,
    outcome,
    ...account,
    lost: copy(lost),
    saved: copy(saved),
    damage,
    heard,
    memorial: lost.length ? '记住他们的名字。名单里的每一个人，昨天都还在街上。' : '',
    morning: chooseMorning(state, night.number, outcome, random),
  };
  state.history.push(copy(report));
  state.night = night.number + 1;
  const empty = saved.length < RESIDENTS.length / 2;
  state.finished = night.number === TOTAL_NIGHTS || empty;
  state.endReason = state.finished
    ? ((night.number === TOTAL_NIGHTS && state.trust === 0) ? 'mute' : empty ? 'empty' : 'complete')
    : null;
  return { state, report };
}

/** Morning choices are idempotent and can only apply to the most recent report. */
export function applyMorningChoice(input, suppliedReport, choiceId) {
  const state = copy(input);
  const index = state.history.length - 1;
  const report = state.history[index];
  if (!report || report.id !== suppliedReport?.id || report.night !== suppliedReport?.night) {
    throw new Error('只能回应刚刚过去的这个早晨。');
  }
  const choice = report.morning.choices?.find(item => item.id === choiceId);
  if (!choice) throw new RangeError('这个早晨没有这项回应。');
  if (report.morning.selectedChoiceId) return { state, report: copy(report) };
  report.morning.selectedChoiceId = choice.id;
  report.morning.response = choice.response;
  const authored = STONE_EVENTS[report.night];
  const stoneAlive = state.residents.some(person => person.id === 'stone' && person.alive);
  if (authored && authored.id === report.morning.id && authored.advanceChoice === choice.id
      && state.stoneProgress === authored.requires && stoneAlive) {
    state.stoneProgress = authored.stage;
  }
  return { state, report: copy(report) };
}

export function getEnding(state) {
  if (!state.finished) return null;
  const living = state.residents.filter(person => person.alive).length;
  let id;
  if (state.endReason === 'mute' || (state.night === 10 && state.trust === 0)) id = 'mute';
  else if (living < RESIDENTS.length / 2) id = 'empty';
  else if (state.night === 10 && state.stoneProgress === 3
    && state.residents.some(person => person.id === 'stone' && person.alive)) id = 'legacy';
  else if (state.trust >= 50 && living / RESIDENTS.length >= 0.8) id = 'lights';
  else id = 'unfinished';
  return {
    ...copy(ENDINGS[id]),
    nights: state.history.length,
    living,
    total: RESIDENTS.length,
    trust: state.trust,
  };
}

/** Reject malformed, incompatible, or internally inconsistent local saves. */
export function validateState(state) {
  try {
    if (!state || typeof state !== 'object' || state.version !== SAVE_VERSION) return false;
    if (typeof state.seed !== 'string' || !state.seed.length || state.seed.length > 200) return false;
    if (!Number.isInteger(state.night) || state.night < 1 || state.night > 10) return false;
    if (!Number.isInteger(state.trust) || state.trust < 0 || state.trust > 100) return false;
    if (!Number.isInteger(state.stoneProgress) || state.stoneProgress < 0 || state.stoneProgress > 3) return false;
    if (!Number.isInteger(state.falseStreak) || state.falseStreak < 0 || state.falseStreak > 9) return false;
    if (typeof state.finished !== 'boolean') return false;
    if (!Array.isArray(state.residents) || state.residents.length !== RESIDENTS.length) return false;
    const expectedIds = new Set(RESIDENTS.map(person => person.id));
    for (const person of state.residents) {
      if (!person || !expectedIds.delete(person.id) || typeof person.alive !== 'boolean') return false;
      if (typeof person.name !== 'string' || typeof person.street !== 'string' || typeof person.role !== 'string') return false;
    }
    if (expectedIds.size) return false;
    if (!Array.isArray(state.history) || state.history.length > 9 || state.history.length !== state.night - 1) return false;
    if (state.night === 10 && !state.finished) return false;
    const deadIds = new Set();
    const knownIds = new Set(RESIDENTS.map(person => person.id));
    const validPerson = person => person && knownIds.has(person.id)
      && typeof person.name === 'string' && typeof person.street === 'string'
      && typeof person.role === 'string' && typeof person.alive === 'boolean';
    let previousTrust = 70;
    let learned = 0;
    for (let i = 0; i < state.history.length; i++) {
      const report = state.history[i];
      if (!report || report.night !== i + 1 || report.id !== `night-${i + 1}`) return false;
      if (!OUTCOMES.has(report.outcome) || typeof report.alarm !== 'boolean') return false;
      if (typeof report.heading !== 'string' || typeof report.body !== 'string') return false;
      if (!Number.isInteger(report.threat) || report.threat < 0 || report.threat > 3) return false;
      if (report.defense !== (report.alarm ? getDefense(report.trustBefore) : 0)) return false;
      if (report.trustBefore !== previousTrust || !Number.isInteger(report.trustAfter)
        || report.trustAfter < 0 || report.trustAfter > 100) return false;
      if (report.trustDelta !== report.trustAfter - report.trustBefore) return false;
      previousTrust = report.trustAfter;
      if (!Array.isArray(report.lost) || !Array.isArray(report.saved) || !report.morning) return false;
      if (!Array.isArray(report.damage) || report.damage.some(line => typeof line !== 'string')) return false;
      if (!Array.isArray(report.heard) || report.heard.some(id => typeof id !== 'string')) return false;
      for (const person of report.lost) {
        if (!validPerson(person) || person.alive || deadIds.has(person.id)) return false;
        deadIds.add(person.id);
      }
      const savedIds = new Set();
      for (const person of report.saved) {
        if (!validPerson(person) || !person.alive || deadIds.has(person.id) || savedIds.has(person.id)) return false;
        savedIds.add(person.id);
      }
      if (savedIds.size + deadIds.size !== RESIDENTS.length) return false;
      const morning = report.morning;
      if (typeof morning.id !== 'string' || typeof morning.text !== 'string' || typeof morning.response !== 'string') return false;
      if (!Array.isArray(morning.choices) || morning.choices.length > 2) return false;
      const choiceIds = new Set();
      for (const choice of morning.choices) {
        if (!choice || typeof choice.id !== 'string' || typeof choice.label !== 'string'
          || typeof choice.response !== 'string' || choiceIds.has(choice.id)) return false;
        choiceIds.add(choice.id);
      }
      if (morning.selectedChoiceId !== null && !choiceIds.has(morning.selectedChoiceId)) return false;
      if (morning.selectedChoiceId === null && morning.response !== '') return false;
      if (morning.selectedChoiceId !== null
        && morning.response !== morning.choices.find(choice => choice.id === morning.selectedChoiceId).response) return false;
      const event = STONE_EVENTS[report.night];
      if (event && report.morning.id === event.id && report.morning.selectedChoiceId === event.advanceChoice
        && learned === event.requires) learned = event.stage;
    }
    if (previousTrust !== state.trust || learned !== state.stoneProgress) return false;
    for (const person of state.residents) {
      if (person.alive === deadIds.has(person.id)) return false;
    }
    const living = state.residents.length - deadIds.size;
    if (state.finished !== (state.night === 10 || living < RESIDENTS.length / 2)) return false;
    const reason = state.finished
      ? ((state.night === 10 && state.trust === 0) ? 'mute' : living < RESIDENTS.length / 2 ? 'empty' : 'complete')
      : null;
    if (state.endReason !== reason) return false;
    return true;
  } catch {
    return false;
  }
}
