class_name WatchStore
extends RefCounted
## Local, atomic persistence. Corrupt primary saves fall back to the previous write.

const SAVE = "user://watch-save.json"
const SETTINGS = "user://watch-settings.json"
const COLLECTION = "user://watch-endings.json"
const LIMIT = 1048576
const DEFAULTS = {"volume": .8, "ambience": .65, "effects": 1.0, "music": .4,
	"dialogue": .85,
	"doze": false,
	"sound_captions": true,
	"mute": false, "waves": true, "large_text": false, "reduced_motion": false,
	"low_quality": false, "tutorial_seen": false, "subtitles":true, "pure_audio":false,
	"opening_hint_seen":false, "refused_first":false, "refused_return_pending":false}
static var last_error = ""

static func read_json(path: String):
	if not FileAccess.file_exists(path): return null
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > LIMIT: return null
	var parser = JSON.new()
	# A corrupt primary is an expected recovery case, not an engine error.
	if parser.parse(file.get_as_text()) != OK: return null
	return parser.data

static func atomic_json(path: String, value) -> bool:
	last_error = ""
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		last_error = "无法写入本地存档；本次游玩仍可继续。"
		return false
	file.store_string(JSON.stringify(value))
	file.flush()
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	var err = DirAccess.rename_absolute(path + ".tmp", path)
	if err != OK: last_error = "存档写入失败，请导出备份。"
	return err == OK

static func settings() -> Dictionary:
	var result = DEFAULTS.duplicate()
	# Web starts with a lighter scene; an explicit saved choice takes priority.
	result.low_quality = OS.has_feature("web")
	var input = read_json(SETTINGS)
	if not input is Dictionary: return result
	for key in DEFAULTS:
		if not input.has(key): continue
		if DEFAULTS[key] is bool:
			if input[key] is bool: result[key] = input[key]
		elif (input[key] is float or input[key] is int) and is_finite(input[key]):
			result[key] = clampf(input[key], 0, 1)
	return result

static func validate_session(data) -> bool:
	if not data is Dictionary or data.get("format") != "geng-godot" or data.get("version") != 1: return false
	if not WatchRules.validate_state(data.get("state")): return false
	var s = data.get("session")
	if s is Dictionary and s.get("phase") == "opening": return WatchOpening.valid_save(data)
	if not s is Dictionary or s.get("phase", "") not in ["night", "long", "dawn", "ending"]: return false
	if not s.has("focus") or s.focus not in ["", "west", "east", "sea", "town"]: return false
	if not s.get("alarm") is bool or not s.get("heard") is Array: return false
	for key in ["elapsed", "phase_time"]:
		if not (s.get(key) is float or s.get(key) is int) or not is_finite(s[key]) or s[key] < 0 or s[key] > 3600: return false
	var observed = s.get("observations", {})
	var times = s.get("focus_times", {})
	if not observed is Dictionary or not times is Dictionary: return false
	if s.phase == "ending": return data.state.finished and not WatchRules.has_pending_choice(data.state)
	var nstate = data.state
	if s.phase == "dawn":
		if data.state.history.is_empty() or s.phase_time > 27: return false
		var r = data.state.history[-1]
		nstate = WatchRules.before_last_night(data.state)
		if s.alarm != r.alarm: return false
	else:
		if data.state.finished or WatchRules.has_pending_choice(data.state): return false
		if s.phase == "night" and (s.alarm or s.phase_time != 0): return false
		if s.phase == "long" and s.phase_time > 8: return false
	var n = WatchRules.night(nstate)
	if not s.focus.is_empty() and s.focus not in n.get("directions", ["west", "sea", "east", "town"]): return false
	if s.elapsed > n.duration: return false
	if s.phase == "long" and not s.alarm and s.elapsed != n.duration: return false
	var ids = n.clues.filter(func(c): return c.at <= s.elapsed).map(func(c): return c.id)
	var seen = []
	for id in s.heard:
		if not id is String or id not in ids or id in seen: return false
		seen.append(id)
	for id in observed:
		if id not in seen or not observed[id] is bool: return false
	for id in times:
		var t = times[id]
		if id not in seen or not (t is float or t is int) or not is_finite(t) or t < 0 or t > .85: return false
	return true

static func envelope(state: Dictionary, session: Dictionary) -> Dictionary:
	return {"format": "geng-godot", "version": 1, "state": state.duplicate(true), "session": session.duplicate(true)}

static func load_run() -> Dictionary:
	for path in [SAVE, SAVE + ".bak"]:
		var data = read_json(path)
		if validate_session(data): return data
	return {}

static func collect(id: String):
	var ids = read_json(COLLECTION)
	if not ids is Array: ids = []
	if id not in ids: ids.append(id)
	atomic_json(COLLECTION, ids)
