import { WatchScene } from './scene.js';
import { Soundscape } from './audio.js';
import { createRun, getNight, getDefense, resolveNight, applyMorningChoice, getEnding } from './game.js';
import { DIRECTIONS, RESIDENTS } from './content.js';
import { loadSettings, saveSettings, loadSession, saveSession, parseSession, getCollection, addEnding } from './storage.js';

const $ = id => document.getElementById(id);
const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const CN = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九'];
const dirName = id => DIRECTIONS.find(d => d.id === id)?.label || '远处';
const timeText = n => `${Math.floor(Math.max(0, n) / 60).toString().padStart(2, '0')}:${Math.floor(Math.max(0, n) % 60).toString().padStart(2, '0')}`;
const outcomeLabels = { quiet: '平安的一夜', 'false-alarm': '海上没有敌船', defended: '城门守住了', breach: '有人没有等到天明' };
const soundOnIcon = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" aria-hidden="true"><path d="m10 5-5 4H2v6h3l5 4V5ZM14 8a6 6 0 0 1 0 8M17 5a10 10 0 0 1 0 14"/></svg>';
const soundOffIcon = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" aria-hidden="true"><path d="m10 5-5 4H2v6h3l5 4V5ZM15 9l7 7m0-7-7 7"/></svg>';
const settings = loadSettings();
const sound = new Soundscape();
let saveFailureShown = false;
let toastTimer;
let dialogEpoch = 0;
let auditionSound = null;
let saved = loadSession();
const app = { state: null, phase: 'menu', night: null, report: null, elapsed: 0, longElapsed: 0, focus: null, speed: 1, fired: new Set(), heard: new Set(), focusTimes: {}, entries: [], paused: false, modal: null, captionKey: '', visualTime: 0, saveTimer: 0, ending: null, lastFocus: null, busy: false };
const scene = new WatchScene($('world'), { quality: settings.quality, reducedMotion: settings.reducedMotion, onError: () => {
  document.body.classList.add('scene-fallback');
  toast('已切换轻量画面。声音、字幕与九夜剧情仍可完整游玩。', 7000);
} });

function toast(text, duration = 3500) { clearTimeout(toastTimer); $('toast').textContent = text; $('toast').hidden = false; toastTimer = setTimeout(() => { $('toast').hidden = true; }, duration); }
function applySettings() {
  sound.setVolume(settings.volume); sound.setMuted(settings.muted);
  scene.setQuality(settings.quality); scene.setReducedMotion(settings.reducedMotion);
  document.body.classList.toggle('no-waves', !settings.waves);
  document.body.classList.toggle('large-text', settings.largeText);
  document.body.classList.toggle('reduced-motion', settings.reducedMotion);
  document.querySelectorAll('.audio-toggle').forEach(b => { b.innerHTML = settings.muted ? soundOffIcon : soundOnIcon; b.setAttribute('aria-label', settings.muted ? '开启声音' : '关闭声音'); b.setAttribute('aria-pressed', String(settings.muted)); });
  saveSettings(settings);
}
async function enableAudio() {
  const ok = await sound.start();
  sound.setVolume(settings.volume); sound.setMuted(settings.muted);
  if (!ok) toast('浏览器未开启声音。你仍可以通过方向与字幕完成守夜。', 6000);
}
function showScreen(phase) {
  app.phase = phase; document.body.dataset.phase = phase;
  const screenIds = { menu: 'menu-screen', intro: 'intro-screen', night: 'game-screen', 'long-night': 'long-screen', morning: 'morning-screen', ending: 'ending-screen' };
  for (const id of Object.values(screenIds)) $(id).hidden = id !== screenIds[phase];
  const target = $(screenIds[phase]); target.scrollTop = 0;
  const focusTarget = target.querySelector('h2') || target;
  focusTarget.setAttribute('tabindex', '-1'); focusTarget.focus({ preventScroll: true });
  const mode = phase === 'intro' ? 'night' : phase;
  scene.setMode(mode); sound.setMode(mode);
  if (phase !== 'menu') persist();
}
function snapshot() {
  return { format: 'geng-watch', version: 1, savedAt: new Date().toISOString(), state: app.state, phase: app.phase, report: app.report, elapsed: app.elapsed, longElapsed: app.longElapsed, focus: app.focus, speed: app.speed, entries: app.entries, fired: [...app.fired], heard: [...app.heard] };
}
function persist() {
  if (!app.state || app.phase === 'menu') return;
  const value = snapshot();
  if (saveSession(value)) saved = value;
  else if (!saveFailureShown) { saveFailureShown = true; toast('此浏览器不能保存进度。可在暂停菜单中导出存档。', 6000); }
}
function syncMenu() {
  $('continue-button').hidden = !saved;
  $('continue-night').textContent = saved ? (saved.state.finished ? '查看终章' : `第${CN[Math.min(saved.state.night, 9)]}夜`) : '';
  $('begin-button').innerHTML = saved ? '重新守更 <span>新的一局</span>' : '提灯上墙 <span>开始九夜</span>';
}
async function menu() { persist(); await closeDialog(false); app.paused = false; scene.setFocus(null); sound.setFocus(null); showScreen('menu'); syncMenu(); await sound.resume(); }
function seed() {
  const bytes = new Uint32Array(2);
  if (globalThis.crypto?.getRandomValues) crypto.getRandomValues(bytes); else { bytes[0] = Date.now(); bytes[1] = Math.random() * 1e9; }
  return `${bytes[0].toString(36)}-${bytes[1].toString(36)}`;
}
async function newRun(customSeed = '') {
  if (app.busy) return;
  app.busy = true;
  try {
  await closeDialog(false); await enableAudio();
  app.state = createRun(customSeed.trim().slice(0, 80) || seed());
  app.report = null; app.ending = null; app.paused = false; app.speed = 1;
  prepareNight();
  } finally { app.busy = false; }
}
function prepareNight() {
  app.night = getNight(app.state); app.elapsed = 0; app.longElapsed = 0; app.focus = null;
  app.fired = new Set(); app.heard = new Set(); app.entries = []; app.focusTimes = {}; app.captionKey = ''; app.report = null;
  scene.setNight(app.night.number); scene.setFocus(null); sound.setFocus(null);
  scene.setLanterns(app.state.residents.filter(r => r.alive).length / app.state.residents.length);
  $('intro-kicker').textContent = `第${CN[app.night.number]}夜 · 九夜中的一更`;
  $('intro-title').textContent = app.night.title;
  $('intro-text').textContent = app.night.opening;
  $('intro-context').textContent = Array.isArray(app.night.context) ? app.night.context.join('\n') : (app.night.context || '');
  showScreen('intro');
}
async function startNight() {
  if (app.busy || app.phase !== 'intro') return;
  app.busy = true;
  try { await enableAudio(); app.paused = false; showScreen('night'); renderHUD(); updateNight(0); }
  finally { app.busy = false; }
}
async function restore(value = saved) {
  if (!value || app.busy) return;
  app.busy = true;
  try {
  await closeDialog(false); await enableAudio();
  app.state = value.state; app.report = value.report; app.elapsed = value.elapsed; app.longElapsed = value.longElapsed; app.focus = value.focus; app.speed = value.speed;
  app.entries = value.entries; app.fired = new Set(value.fired); app.heard = new Set(value.heard); app.focusTimes = {}; app.captionKey = ''; app.paused = false;
  scene.setLanterns(app.state.residents.filter(r => r.alive).length / app.state.residents.length);
  if (['intro', 'night'].includes(value.phase)) {
    app.night = getNight(app.state); scene.setNight(app.night.number);
    if (value.phase === 'intro') { prepareNight(); return; }
    showScreen('night'); scene.setFocus(app.focus); sound.setFocus(app.focus); renderHUD();
    for (const cue of app.night.clues.filter(c => c.at <= app.elapsed && c.at + c.duration > app.elapsed)) sound.playCue({ ...cue, duration: (cue.at + cue.duration - app.elapsed) / app.speed });
    updateNight(0);
  } else if (value.phase === 'morning') renderMorning();
  else if (value.phase === 'ending') renderEnding();
  else { showScreen('long-night'); prepareLongLines(); if (app.report.threat > 0) sound.playBattle(app.report.defense, app.report.threat); }
  } finally { app.busy = false; }
}
function renderHUD() {
  $('night-kicker').textContent = `第${CN[app.night.number]}夜 · 九夜守望`;
  $('night-title').textContent = app.night.title;
  $('trust-value').textContent = app.state.trust;
  $('trust-caption').textContent = trustCaption(app.state.trust);
  $('night-progress').innerHTML = Array.from({ length: 9 }, (_, i) => `<span class="${i + 1 === app.night.number ? 'current' : i + 1 < app.night.number ? 'done' : ''} ${app.state.history[i]?.lost?.length ? 'loss' : ''}" title="第${CN[i + 1]}夜" aria-label="第${CN[i + 1]}夜${i + 1 === app.night.number ? '，当前' : ''}"></span>`).join('');
  $('direction-controls').innerHTML = ['west', 'sea', 'east', 'town'].map(id => {
    const d = DIRECTIONS.find(item => item.id === id);
    const keys = { west: 'A / 1', sea: 'W / 2', east: 'D / 3', town: 'S / 4' };
    return `<button class="direction-button ${app.focus === id ? 'active' : ''}" data-action="focus" data-direction="${id}" aria-pressed="${app.focus === id}"><strong>${esc(d.label)}</strong><small>${keys[id]}</small><i class="direction-sound" aria-hidden="true"></i></button>`;
  }).join('');
  $('speed-value').textContent = app.speed; updateFocusLabels();
}
function trustCaption(trust) { return trust === 0 ? '无人应鼓' : trust >= 70 ? '闻鼓即起' : trust >= 40 ? '半信半疑' : '应者寥寥'; }
function updateFocusLabels() {
  $('focus-label').textContent = app.focus ? `正听 · ${dirName(app.focus)}` : '凝神何处';
  $('focus-hint').textContent = app.focus ? `凝神${dirName(app.focus)}。其余方向，渐渐远了。` : '听清这一边，另一边便远了。';
  document.querySelectorAll('.direction-button').forEach(b => { const active = b.dataset.direction === app.focus; b.classList.toggle('active', active); b.setAttribute('aria-pressed', String(active)); });
}
function setFocus(direction) {
  if (app.phase !== 'night' || app.paused) return;
  app.focus = direction; scene.setFocus(direction); sound.setFocus(direction); updateFocusLabels(); app.captionKey = ''; persist();
}
function setSpeed() {
  if (app.phase !== 'night' || app.paused) return;
  app.speed = app.speed === 4 ? 1 : app.speed * 2;
  $('speed-value').textContent = app.speed;
  sound.stopCues();
  for (const cue of app.night.clues.filter(c => c.at <= app.elapsed && c.at + c.duration > app.elapsed)) {
    sound.playCue({ ...cue, duration: Math.max(.3, (cue.at + cue.duration - app.elapsed) / app.speed) });
  }
  persist();
}
function updateNight(dt) {
  const active = app.night.clues.filter(c => c.at <= app.elapsed && c.at + c.duration > app.elapsed);
  for (const cue of app.night.clues) {
    if (cue.at <= app.elapsed && !app.fired.has(cue.id)) {
      app.fired.add(cue.id); app.entries.push({ ...cue, clarified: false });
      sound.playCue({ ...cue, duration: Math.max(.3, (cue.at + cue.duration - app.elapsed) / app.speed) });
      if (settings.waves) scene.pulse(cue.direction, cue.intensity);
    }
  }
  for (const cue of active) {
    if (app.focus === cue.direction) {
      app.focusTimes[cue.id] = (app.focusTimes[cue.id] || 0) + dt;
      if (app.focusTimes[cue.id] >= .85 && !app.heard.has(cue.id)) {
        app.heard.add(cue.id); const entry = app.entries.find(e => e.id === cue.id); if (entry) entry.clarified = true;
      }
    }
  }
  const focused = active.filter(c => c.direction === app.focus);
  const current = (focused.length ? focused : active).at(-1);
  const clarified = current && app.heard.has(current.id);
  const quietKey = Math.floor(app.elapsed / 17) % 4;
  const key = current ? `${current.id}:${!!clarified}` : `quiet:${quietKey}`;
  if (key !== app.captionKey) {
    app.captionKey = key;
    $('live-caption').classList.toggle('clear', !!clarified);
    $('live-caption').classList.remove('new-cue'); void $('live-caption').offsetWidth; $('live-caption').classList.add('new-cue');
    if (current) {
      $('caption-location').textContent = `${dirName(current.direction)} · ${current.intensity > .7 ? '近一些的声音' : current.intensity < .4 ? '远而轻的声音' : '隔着海雾'}`;
      $('caption-text').textContent = clarified ? current.clear : current.vague;
      $('caption-status').textContent = clarified ? '你记下了这一声。但一声，还不是答案。' : app.focus === current.direction ? '凝神片刻，辨认声音……' : `转向${dirName(current.direction)}，也许能听清。`;
    } else {
      const quiet = ['先听一听。每一种声音，都可能有另一种来处。', '风吹过城墙。你身后的人，正在睡。', '海面暂时静下来。你还不能知道这意味着什么。', '鼓槌在手里。你再听了一会儿。'];
      $('caption-location').textContent = '潮声未歇'; $('caption-text').textContent = quiet[quietKey];
      $('caption-status').textContent = app.focus ? `正在聆听${dirName(app.focus)}` : '选择一个方向，凝神细听';
    }
  }
  document.querySelectorAll('.direction-button').forEach(b => b.classList.toggle('sounding', settings.waves && active.some(c => c.direction === b.dataset.direction)));
  $('sound-rings').classList.toggle('active', active.length > 0 && settings.waves);
  $('heard-count').textContent = app.entries.length ? `${app.entries.length} 则听闻 · ${app.heard.size} 则辨清` : '尚无听闻';
  const remaining = Math.max(0, app.night.duration - app.elapsed);
  $('time-remaining').textContent = timeText(Math.ceil(remaining));
  const percentage = Math.min(100, app.elapsed / app.night.duration * 100);
  $('time-fill').style.width = `${percentage}%`; $('time-progress').setAttribute('aria-valuenow', Math.round(percentage));
  $('watch-period').textContent = ['初更', '二更', '三更', '四更', '五更'][Math.min(4, Math.floor(percentage / 20))];
  if (app.elapsed >= app.night.duration) decide(false);
}
function decide(alarm) {
  if (app.phase !== 'night' || app.paused) return;
  const result = resolveNight(app.state, { alarm, heard: [...app.heard] });
  app.state = result.state; app.report = result.report; app.longElapsed = 0;
  showScreen('long-night'); prepareLongLines();
  if (alarm) { sound.drum(); scene.strikeDrum(); }
  if (app.report.threat > 0) sound.playBattle(app.report.defense, app.report.threat);
  persist();
}
function longLines() {
  const r = app.report;
  if (!r) return ['……'];
  if (r.outcome === 'false-alarm') return ['鼓声越过了屋脊。', '脚步聚在墙下。有人问：在哪里？', '海风没有回答。'];
  if (r.outcome === 'quiet') return ['你没有举起鼓槌。', '更漏滴尽。远处的潮，退下去了。', '一扇窗里，亮起了做早饭的火。'];
  if (r.outcome === 'defended') return ['鼓声越过了屋脊。', '门闩、奔跑、铁器。黑暗里，有人接住了这一声。', '天色快亮时，城墙重新安静下来。'];
  if (r.alarm) return ['你敲响了鼓。', r.defense === 0 ? '鼓声很响。巷子里，没有脚步。' : '有人起来了。还有许多门，始终关着。', '有人喊了一个名字。后来的声音，你没有听清。'];
  return ['这一夜，你没有敲鼓。', '海上那片声音，走进了城里。', '天快亮了。有人在叫另一个人的名字。'];
}
function prepareLongLines() {
  $('long-kicker').textContent = app.report.alarm ? '一声鼓 · 此夜已定' : '沉默 · 也是决断';
  $('long-line').textContent = longLines()[Math.min(2, Math.floor(app.longElapsed / 3.8))];
  $('long-skip').hidden = app.longElapsed < 1.4;
}
function renderMorning() {
  const r = app.report;
  showScreen('morning'); sound.dawn();
  scene.setLanterns(app.state.residents.filter(p => p.alive).length / app.state.residents.length);
  $('morning-kicker').textContent = `第${CN[r.night]}夜之后`;
  $('report-outcome').textContent = outcomeLabels[r.outcome] || '天光落在城墙上';
  $('report-heading').textContent = r.heading; $('report-body').textContent = r.body;
  const losses = r.lost.map(p => `<p class="lost-name">${esc(p.name)}<span>${esc(p.street)} · ${esc(p.role)}</span></p>`).join('');
  const safe = r.lost.length ? '' : `<p class="safe-name">今晨，没有新的名字被划去。</p>`;
  $('report-people').innerHTML = losses + safe + (r.damage || []).map(d => `<p class="damage-line">${esc(d)}</p>`).join('');
  const delta = r.trustDelta ?? (r.trustAfter - r.trustBefore);
  $('report-trust').innerHTML = `<span>乡里信任 <strong>${r.trustBefore} → ${r.trustAfter}</strong></span><span class="${delta < 0 ? 'negative' : ''}">${delta >= 0 ? '+' : ''}${delta}</span><span>${esc(trustCaption(r.trustAfter))}</span>`;
  $('morning-story').textContent = r.morning.text;
  renderMorningChoices();
  $('next-night-button').innerHTML = app.state.finished ? '走到故事尽头 <span>终章</span>' : `再上一更 <span>第${CN[app.state.night]}夜</span>`;
  persist();
}
function renderMorningChoices() {
  const m = app.report.morning;
  const selected = m.selectedChoiceId || m.choiceId;
  const options = m.choices || [];
  $('morning-choices').innerHTML = options.map(c => `<button class="choice-button ${selected === c.id ? 'selected' : ''}" data-action="morning-choice" data-choice="${esc(c.id)}" ${selected ? 'disabled' : ''}>${esc(c.label)}</button>`).join('');
  $('morning-response').textContent = m.response || '';
  $('morning-response').hidden = !m.response;
  $('next-night-button').disabled = options.length > 0 && !selected;
  $('next-night-button').title = options.length > 0 && !selected ? '先回应眼前的人，再去下一夜。' : '';
}
function morningChoice(choiceId) {
  if (app.phase !== 'morning') return;
  const result = applyMorningChoice(app.state, app.report, choiceId);
  app.state = result.state; app.report = result.report; renderMorningChoices(); persist();
}
function nextNight() {
  if (app.phase !== 'morning' || app.paused || $('next-night-button').disabled) return;
  if (app.state.finished) renderEnding(); else prepareNight();
}
function renderEnding() {
  const ending = getEnding(app.state);
  if (!ending) return;
  app.ending = ending; addEnding(ending, app.state.seed);
  showScreen('ending');
  $('ending-kicker').textContent = app.state.history.length < 9 ? `第${CN[app.state.history.length]}夜 · 更声已远` : '九夜已尽 · 守望未止';
  $('ending-title').textContent = ending.title; $('ending-subtitle').textContent = ending.subtitle;
  $('ending-prose').innerHTML = ending.paragraphs.map(p => `<p>${esc(p)}</p>`).join('');
  $('ending-legacy').innerHTML = (ending.legacy || []).map((p, i) => `<p style="--i:${i}">${esc(p)}</p>`).join('');
  const living = app.state.residents.filter(p => p.alive);
  $('ending-summary').textContent = `守过 ${app.state.history.length} 夜 · ${living.length} 个名字仍有人应 · 乡里信任 ${app.state.trust}。这一更已记在「已历之更」。`;
  scene.setLanterns(living.length / app.state.residents.length); persist();
}

// Dialogs are real modal surfaces: the clock and all sound schedules pause together.
function openDialog(kind, options = {}) {
  dialogEpoch++;
  if (!app.modal) app.lastFocus = document.activeElement;
  app.modal = kind; app.paused = true; sound.pause(); persist();
  const dialog = $('overlay');
  $('dialog-kicker').textContent = '更 · 守夜手记';
  const set = (title, html) => { $('overlay-title').textContent = title; $('overlay-content').innerHTML = html; };
  if (kind === 'pause') set('暂歇一更', `<p>海风会等你。进度已自动记下。</p><div class="dialog-actions"><button class="primary-button" data-action="close">继续守望 <span>Esc</span></button></div><div class="pause-links"><h3>守夜手记</h3><div class="dialog-actions"><button class="text-button" data-action="guide">如何守夜</button><button class="text-button" data-action="settings">声音与画面</button><button class="text-button" data-action="ledger">人名册</button><button class="text-button" data-action="journal">听闻札记</button></div><h3>这一局</h3><p class="dialog-note">海声编号：${esc(app.state?.seed || '')}</p><div class="dialog-actions"><button class="text-button" data-action="export-save">导出存档</button><button class="text-button" data-action="import-save">导入存档</button><button class="text-button" data-action="menu">保存并返回主菜单</button></div></div>`);
  if (kind === 'guide') set('如何守夜', `<div class="guide-grid"><div class="guide-item"><h3>听</h3><p>四个方向会陆续传来声音。选择一处，凝神片刻，字幕与声音就会更清楚。别处的声音也会变远。</p></div><div class="guide-item"><h3>辨</h3><p>橹声、铁器、呼名都有另一种解释。把几则听闻放在一起，别只凭一声下判断。</p></div><div class="guide-item"><h3>断</h3><p>每夜只能击鼓一次，立即结束聆听。也可以等到天亮，或选择「守至天明」跳过余下时间。</p></div><div class="guide-item"><h3>守</h3><p>空敲会消耗信任。信任越少，应鼓的人越少。清晨，读一读眼前人的话，再决定如何回应。</p></div></div><h3>信任与应鼓</h3><p>70–100：全镇响应 · 防御 100%<br>40–69：部分响应 · 防御 60%<br>1–39：应者寥寥 · 防御 20%<br>0：无人响应</p><div class="guide-keyboard"><span><kbd>A / 1</kbd> 西埠</span><span><kbd>W / 2</kbd> 海面</span><span><kbd>D / 3</kbd> 东礁</span><span><kbd>S / 4</kbd> 城里</span><span><kbd>0</kbd> 听四方</span><span><kbd>Space</kbd> 击鼓</span><span><kbd>J</kbd> 听闻札记</span><span><kbd>L</kbd> 人名册</span><span><kbd>F</kbd> 1 / 2 / 4 倍速</span><span><kbd>Esc</kbd> 暂停</span><span><kbd>M</kbd> 静音</span><span><kbd>Tab</kbd> 切换按钮</span></div><p class="dialog-note">点开札记、设置或离开页面时，时间与声音会暂停。字幕始终保留；不戴耳机也可以完整游玩。聚焦按钮时，空格用于操作该按钮。</p><div class="dialog-actions"><button class="primary-button" data-action="close">我知道了 <span>听海</span></button></div>`);
  if (kind === 'settings') set('声音与画面', `<div class="setting-row"><label for="volume-setting">声音大小<small>建议用舒适的音量辨听细节</small></label><div class="setting-volume"><input id="volume-setting" data-setting="volume" type="range" min="0" max="100" value="${Math.round(settings.volume * 100)}"><output id="volume-output">${Math.round(settings.volume * 100)}%</output></div></div><div class="setting-row"><label for="mute-setting">静音<small>声音线索仍以字幕呈现</small></label><input id="mute-setting" data-setting="muted" type="checkbox" ${settings.muted ? 'checked' : ''}></div><div class="setting-row"><label for="wave-setting">方向声纹<small>标示哪里有声音，不揭示真伪</small></label><input id="wave-setting" data-setting="waves" type="checkbox" ${settings.waves ? 'checked' : ''}></div><div class="setting-row"><label for="text-setting">放大叙事文字</label><input id="text-setting" data-setting="largeText" type="checkbox" ${settings.largeText ? 'checked' : ''}></div><div class="setting-row"><label for="motion-setting">减少动态效果<small>减缓海面与烛火，关闭界面动画</small></label><input id="motion-setting" data-setting="reducedMotion" type="checkbox" ${settings.reducedMotion ? 'checked' : ''}></div><div class="setting-row"><label for="quality-setting">画面细节<small>低画质降低渲染负担</small></label><select id="quality-setting" data-setting="quality"><option value="high" ${settings.quality === 'high' ? 'selected' : ''}>完整</option><option value="low" ${settings.quality === 'low' ? 'selected' : ''}>轻量</option></select></div><div class="dialog-actions"><button class="text-button" data-action="test-sound" >试听鼓声</button><button class="primary-button" data-action="close">记下设置 <span>完成</span></button></div><p class="dialog-note">所有声音均为本地合成，不需要联网。初次开启需点击界面。</p>`);
  if (kind === 'ledger') {
    const residents = app.state?.residents || RESIDENTS.map(r => ({ ...r, alive: true }));
    const history = app.state?.history || [];
    set('这些人的名字', `<p>你守的不是一串数字。是井边的水、码头的归船，是明早还会有人应的名字。</p><div class="ledger-overview"><span>乡里信任 ${app.state?.trust ?? 70}</span><span>${residents.filter(r => r.alive).length} 个名字仍有人应</span></div><div class="residents-list">${residents.map(r => `<div class="resident ${r.alive ? '' : 'lost'}"><strong>${esc(r.name)}</strong><small>${esc(r.street)} · ${esc(r.role)}</small><span>${r.alive ? '尚在' : '不再应声'}</span></div>`).join('')}</div><h3>九夜更录</h3>${history.length ? history.map(r => `<div class="history-item"><h3>第${CN[r.night]}夜 · ${esc(r.heading)}</h3><p>${r.alarm ? '你敲了鼓' : '你保持沉默'} · 信任 ${r.trustBefore} → ${r.trustAfter}${r.lost?.length ? `<br>再未应声：${r.lost.map(p => esc(p.name)).join('、')}` : ''}</p></div>`).join('') : '<p>今夜还未过去。</p>'}<div class="dialog-actions"><button class="primary-button" data-action="close">合上人名册</button></div>`);
  }
  if (kind === 'journal') set('听闻札记', `<p>能写下来的，是你听见的。未曾听清的，仍留在雾里。</p>${app.entries.length ? [...app.entries].reverse().map(e => `<div class="journal-entry"><span>${dirName(e.direction)} · 入夜 ${timeText(e.at)}</span><p>${esc(e.clarified ? e.clear : e.vague)}</p><small>${e.clarified ? '曾凝神辨听' : '未及听清'}</small></div>`).join('') : '<h3>一页空白</h3><p>声音出现后，会记在这里。</p>'}<div class="dialog-actions"><button class="primary-button" data-action="close">继续听海</button></div>`);
  if (kind === 'silence') set('让这一夜过去？', `<p>你将收起鼓槌，跳过余下的聆听。此夜不再敲鼓，直接等到天明。</p><p>你也可以回到墙上，再听一会儿。</p><div class="dialog-actions"><button class="text-button" data-action="close">再听一会儿</button><button class="primary-button" data-action="confirm-silence">今夜不敲 <span>守至天明</span></button></div>`);
  if (kind === 'new') set(saved && !saved.state.finished ? '重新守这九夜？' : '再听一次海', `<p>${saved && !saved.state.finished ? '新的九夜会覆盖当前自动存档。若想留下这次守望，可以先导出存档。' : '每次上墙，声音的来处与细节会有所不同。'}</p><label for="seed-input" class="dialog-note">海声编号（选填；相同编号复现相同线索）</label><input id="seed-input" class="seed-input" maxlength="80" placeholder="留空，听一场新的海风" autocomplete="off"><div class="dialog-actions">${saved ? '<button class="text-button" data-action="export-save">先导出存档</button>' : ''}<button class="text-button" data-action="close">暂且不去</button><button class="primary-button" data-action="confirm-new">提灯上墙 <span>开始</span></button></div>`);
  if (kind === 'collection') {
    const collection = getCollection();
    const titles = ['万家灯火', '传灯', '空巷', '哑鼓', '长夜未尽'];
    set('已历之更', `<p>同一面鼓，也有不同的回声。只在走到终章后，才留下这一页。</p>${titles.map(title => { const item = collection.find(e => e.title === title); return `<div class="collection-item ${item ? '' : 'locked'}"><strong>${item ? esc(title) : '尚未抵达'}</strong><span>${item ? `这一更，已被记住。<br>海声编号 ${esc(item.seed)}` : '故事仍在别的一夜里。'}</span></div>`; }).join('')}<div class="dialog-actions"><button class="text-button" data-action="import-save">导入存档</button><button class="text-button" data-action="seed-game">用编号开始</button><button class="primary-button" data-action="close">合上更录</button></div>`);
  }
  if (kind === 'import') set('接续一场守望', `<p>选择曾从《更》中导出的 JSON 存档。导入会替换本机当前自动进度。</p><input id="import-file" class="file-picker" type="file" accept=".json,application/json"><p id="import-feedback" class="dialog-note">存档只在你的浏览器中读取。</p><div class="dialog-actions"><button class="text-button" data-action="close">返回</button></div>`);
  if (kind === 'about') set('更 · 创作与文化', `<div class="about-mark"><span>更</span><div>望秦社 · 守望<small>THE NIGHT WATCH / THREE.JS EDITION</small></div></div><p>你守了九夜。你唯一的武器是一面鼓，你唯一的敌人，是不确定。</p><p>本作依照《更》设计定稿创作，以有限的信息、一次判断和具体的名字，讲述守夜的人如何被记住。</p><h3>文化所本</h3><p>民间信俗（汤和信俗）于 2008 年列入第二批国家级非物质文化遗产名录，申报地为浙江省温州市龙湾区。相关仪式寄托对海防先辈的追念。</p><p>阿更、石头、九夜故事和鼓点的传承均为虚构。终章是对守望与传承的艺术联想，不是汤和生平或信俗起源的历史复原。</p><p><a href="https://www.ihchina.cn/project_details/15146" target="_blank" rel="noopener noreferrer">中国非物质文化遗产网 · 汤和信俗</a></p><h3>制作说明</h3><p>Three.js 三维场景，Web Audio 程序化声音。视觉、音色与界面均由代码生成；远人声为非语言合成，准确含义由字幕表达。</p><p>OpenAI ChatGPT 协助完成代码、叙事扩写、音效合成逻辑与测试。工程含完整源码、AGPL-3.0 代码许可、CC BY 4.0 原创素材许可及第三方声明和详细 AI 使用说明。</p><p class="dialog-note">v1.0.0 · 浏览器本地游戏 · 无账号、无遥测<br>手机、键盘与静音模式均可完成全部剧情。</p><div class="dialog-actions"><button class="primary-button" data-action="close">回到海边</button></div>`);
  if (!dialog.open) dialog.showModal();
  dialog.scrollTop = 0;
  $('overlay-title').setAttribute('tabindex', '-1'); $('overlay-title').focus({ preventScroll: true });
}
async function closeDialog(resume = true) {
  const epoch = ++dialogEpoch;
  auditionSound?.dispose(); auditionSound = null;
  if ($('overlay').open) $('overlay').close();
  app.modal = null;
  if (resume) await sound.resume();
  if (epoch !== dialogEpoch || app.modal) return;
  app.paused = false;
  if (resume) app.lastFocus?.focus?.({ preventScroll: true });
}
function download(name, text, type = 'text/plain;charset=utf-8') {
  const url = URL.createObjectURL(new Blob([text], { type })); const a = document.createElement('a'); a.href = url; a.download = name;
  document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(url), 1500);
}
function exportSave() {
  const value = app.phase === 'menu' ? saved : snapshot();
  if (!value) { toast('还没有可导出的守夜进度。'); return; }
  download(`geng-save-${value.state.seed.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 30)}.json`, JSON.stringify(value, null, 2), 'application/json');
  toast('存档已交给浏览器下载。');
}
function exportRecord() {
  if (!app.state) return;
  const end = getEnding(app.state);
  const lines = ['《更》· 我的九夜更录', `海声编号：${app.state.seed}`, `终章：${end?.title || '仍在守更'}`, '', ...(end?.paragraphs || []), '', ...app.state.history.flatMap(r => [`第${CN[r.night]}夜 · ${r.heading}`, r.body, `决断：${r.alarm ? '击鼓' : '沉默'}；信任 ${r.trustBefore} → ${r.trustAfter}`, r.lost.length ? `再未应声：${r.lost.map(p => p.name).join('、')}` : '今晨，没有名字被划去。', r.morning.text, r.morning.response || '', '']), '人名册', ...app.state.residents.map(p => `${p.name} · ${p.street} · ${p.alive ? '尚在' : '不再应声'}`), '', '人物及九夜剧情为艺术创作，不宣称史实重演。'];
  download('更_九夜更录.txt', lines.join('\n')); toast('更录已交给浏览器下载。');
}

document.addEventListener('click', async event => {
  const button = event.target.closest('[data-action]'); if (!button || button.disabled) return;
  const action = button.dataset.action;
  switch (action) {
    case 'new': if (saved && !saved.state.finished) openDialog('new'); else await newRun(); break;
    case 'seed-game': openDialog('new'); break;
    case 'confirm-new': await newRun($('seed-input')?.value || ''); break;
    case 'continue': await restore(); break;
    case 'start-night': await startNight(); break;
    case 'focus': setFocus(button.dataset.direction); break;
    case 'unfocus': setFocus(null); break;
    case 'drum': decide(true); break;
    case 'silence': if (app.phase === 'night') openDialog('silence'); break;
    case 'confirm-silence': if (app.modal === 'silence') { await closeDialog(); decide(false); } break;
    case 'skip-long': if (app.phase === 'long-night' && !app.paused && app.longElapsed >= 1.4) renderMorning(); break;
    case 'morning-choice': morningChoice(button.dataset.choice); break;
    case 'next-night': nextNight(); break;
    case 'speed': setSpeed(); break;
    case 'mute': settings.muted = !settings.muted; applySettings(); if (!settings.muted) await enableAudio(); toast(settings.muted ? '声音已关闭，字幕仍会记录海声。' : '声音已开启。'); break;
    case 'pause': openDialog('pause'); break;
    case 'settings': case 'guide': case 'ledger': case 'journal': case 'about': case 'collection': openDialog(action); break;
    case 'close': await closeDialog(); break;
    case 'menu': await menu(); break;
    case 'export-save': exportSave(); break;
    case 'export-record': exportRecord(); break;
    case 'import-save': openDialog('import'); break;
    case 'test-sound':
      if (settings.muted) { toast('请先取消静音，再试听鼓声。'); break; }
      auditionSound?.dispose();
      auditionSound = new Soundscape({ ambience: false });
      { const sample = auditionSound; sample.setVolume(settings.volume); if (await sample.start()) sample.drum();
        setTimeout(() => { sample.dispose(); if (auditionSound === sample) auditionSound = null; }, 4000); }
      break;
  }
});
document.addEventListener('input', event => {
  const key = event.target.dataset.setting; if (!key) return;
  if (key === 'volume') { settings.volume = Number(event.target.value) / 100; $('volume-output').textContent = `${event.target.value}%`; }
  else if (key === 'quality') settings.quality = event.target.value;
  else settings[key] = event.target.checked;
  applySettings();
});
document.addEventListener('change', async event => {
  if (event.target.id !== 'import-file') return;
  const file = event.target.files[0]; if (!file) return;
  try {
    if (file.size > 1024 * 1024) throw new Error('存档文件过大，请选择本游戏导出的 JSON。');
    const value = parseSession(await file.text());
    if (!saveSession(value)) throw new Error('此浏览器无法写入存档。请允许本地存储后重试。');
    saved = value; await restore(value); toast('已接续这场守望。');
  } catch (error) { $('import-feedback').textContent = error.message; }
});
$('overlay').addEventListener('cancel', event => { event.preventDefault(); closeDialog(); });
document.addEventListener('keydown', event => {
  if (event.repeat || event.ctrlKey || event.metaKey || event.altKey) return;
  const typing = /^(INPUT|TEXTAREA|SELECT)$/.test(event.target.tagName);
  if (event.key === 'Escape') { event.preventDefault(); if (app.modal) closeDialog(); else if (app.phase !== 'menu') openDialog('pause'); return; }
  if (typing || app.modal) return;
  const k = event.key.toLowerCase();
  if (k === 'm') { settings.muted = !settings.muted; applySettings(); return; }
  if (k === 'j' && app.state) { openDialog('journal'); return; }
  if (k === 'l' && app.state) { openDialog('ledger'); return; }
  if (app.phase !== 'night') return;
  const directions = { a: 'west', '1': 'west', w: 'sea', '2': 'sea', d: 'east', '3': 'east', s: 'town', '4': 'town', '0': null };
  if (Object.hasOwn(directions, k)) { event.preventDefault(); setFocus(directions[k]); }
  if (event.code === 'Space' && event.target.tagName !== 'BUTTON') { event.preventDefault(); decide(true); }
  if (k === 'f') setSpeed();
});
document.addEventListener('visibilitychange', () => {
  if (document.hidden && ['night', 'long-night'].includes(app.phase) && !app.modal) openDialog('pause');
});
window.addEventListener('pagehide', () => persist());

let lastFrame = performance.now();
function frame(now) {
  const dt = Math.min((now - lastFrame) / 1000, .1); lastFrame = now;
  if (!app.paused && !document.hidden) {
    app.visualTime += dt;
    if (app.phase === 'night') { app.elapsed += dt * app.speed; updateNight(dt); }
    else if (app.phase === 'long-night') { app.longElapsed += dt; prepareLongLines(); if (app.longElapsed >= 12) renderMorning(); }
    if (app.state && app.phase !== 'menu') { app.saveTimer += dt; if (app.saveTimer > 3) { persist(); app.saveTimer = 0; } }
  }
  scene.update(app.paused ? 0 : dt, app.visualTime);
  requestAnimationFrame(frame);
}
applySettings(); syncMenu(); scene.setMode('menu');
requestAnimationFrame(frame);
$('load-message').classList.add('loaded');
setTimeout(() => $('load-message').hidden = true, 700);
