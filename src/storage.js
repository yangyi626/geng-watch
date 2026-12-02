/** Versioned, defensive, local-only persistence. No analytics, cookies, or servers. */
import { validateState } from './game.js';
export const SAVE_KEY = 'geng.watch.save.v1';
const SETTINGS_KEY = 'geng.watch.settings.v1';
const ENDINGS_KEY = 'geng.watch.endings.v1';
export const DEFAULT_SETTINGS = Object.freeze({ volume: 0.65, muted: false, waves: true, largeText: false, reducedMotion: false, quality: 'high' });
function read(key) { try { return JSON.parse(localStorage.getItem(key)); } catch { return null; } }
function write(key, value) { try { localStorage.setItem(key, JSON.stringify(value)); return true; } catch { return false; } }
export function loadSettings() {
  const raw = read(SETTINGS_KEY) || {};
  const settings = { ...DEFAULT_SETTINGS };
  for (const key of ['muted', 'waves', 'largeText', 'reducedMotion']) if (typeof raw[key] === 'boolean') settings[key] = raw[key];
  if (Number.isFinite(raw.volume)) settings.volume = Math.max(0, Math.min(1, raw.volume));
  if (raw.quality === 'low') settings.quality = 'low';
  if (!read(SETTINGS_KEY) && typeof matchMedia === 'function') settings.reducedMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;
  return settings;
}
export function saveSettings(settings) { return write(SETTINGS_KEY, settings); }
export function validateSession(value) {
  if (!value || value.format !== 'geng-watch' || value.version !== 1 || !validateState(value.state)) return false;
  if (!['intro', 'night', 'long-night', 'morning', 'ending'].includes(value.phase)) return false;
  if (!Number.isFinite(value.elapsed) || value.elapsed < 0 || value.elapsed > 150) return false;
  if (!Number.isFinite(value.longElapsed) || value.longElapsed < 0 || value.longElapsed > 100) return false;
  if (![null, 'sea', 'west', 'east', 'town'].includes(value.focus)) return false;
  if (![1, 2, 4].includes(value.speed)) return false;
  if (!Array.isArray(value.entries) || value.entries.length > 50) return false;
  if (value.entries.some(e => !e || typeof e.id !== 'string' || e.id.length > 100 || typeof e.vague !== 'string' || e.vague.length > 1000 || typeof e.clear !== 'string' || e.clear.length > 1000 || !['sea', 'west', 'east', 'town'].includes(e.direction) || !Number.isFinite(e.at) || e.at < 0 || e.at > 150 || typeof e.clarified !== 'boolean')) return false;
  if (!Array.isArray(value.fired) || !value.fired.every(id => typeof id === 'string') || value.fired.length > 50) return false;
  if (!Array.isArray(value.heard) || !value.heard.every(id => typeof id === 'string') || value.heard.length > 50) return false;
  if (['morning', 'long-night'].includes(value.phase)) {
    const r = value.report;
    if (!r || !Number.isInteger(r.night) || typeof r.heading !== 'string' || typeof r.body !== 'string' || !r.morning || typeof r.morning.text !== 'string' || !Array.isArray(r.lost) || !Array.isArray(r.saved) || !Array.isArray(r.damage)) return false;
    if (JSON.stringify(value.state.history.at(-1)) !== JSON.stringify(r)) return false;
    if (!Array.isArray(r.morning.choices)) return false;
  }
  if (value.phase === 'ending' && !value.state.finished) return false;
  if (['intro', 'night'].includes(value.phase) && value.state.finished) return false;
  return true;
}
export function loadSession() { const value = read(SAVE_KEY); return validateSession(value) ? value : null; }
export function saveSession(value) { return validateSession(value) && write(SAVE_KEY, value); }
export function parseSession(text) {
  if (typeof text !== 'string' || text.length > 1024 * 1024) throw new Error('存档大小不正确。');
  let value;
  try { value = JSON.parse(text); } catch { throw new Error('这不是有效的 JSON 存档。'); }
  if (!validateSession(value)) throw new Error('存档格式或版本不匹配，请选择《更》导出的存档。');
  return value;
}
export function getCollection() {
  const raw = read(ENDINGS_KEY);
  return Array.isArray(raw) ? raw.filter(e => e && typeof e.id === 'string' && typeof e.title === 'string').slice(0, 20) : [];
}
export function addEnding(ending, seed) {
  const collection = getCollection();
  if (!collection.some(e => e.id === ending.id)) collection.push({ id: ending.id, title: ending.title, seed, when: new Date().toISOString() });
  write(ENDINGS_KEY, collection);
}
