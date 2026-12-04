class_name WatchRules
extends RefCounted
## The original seeded rules, ported to native GDScript. No scene or audio dependency.

const TOTAL_NIGHTS = 9
const SKELETON = [0, 1, 0, 2, 0, 1, 3, 0]
const LOSSES = [0, 1, 3, 5]
static var _story: Dictionary = {}
static var _curve: Dictionary = {}

class Seeded:
	extends RefCounted
	var value: int = 2166136261
	func _init(seed_text: String):
		# JavaScript iterates code points, then charCodeAt(0): first UTF-16 unit.
		for c in seed_text:
			var code = c.unicode_at(0)
			if code > 65535:
				code = 0xd800 + ((code - 65536) >> 10)
			value = ((value ^ code) * 16777619) & 0xffffffff
	func next() -> float:
		value = (value + 0x6d2b79f5) & 0xffffffff
		var n = value
		n = ((n ^ (n >> 15)) * (n | 1)) & 0xffffffff
		n = n ^ ((n + (((n ^ (n >> 7)) * (n | 61)) & 0xffffffff)) & 0xffffffff)
		return float((n ^ (n >> 14)) & 0xffffffff) / 4294967296.0

static func story() -> Dictionary:
	if _story.is_empty():
		_story = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	return _story

static func create_run(seed_text: String = "", rules_version: int = 2) -> Dictionary:
	if rules_version not in [1, 2, 3]: return {}
	if seed_text.strip_edges().is_empty():
		seed_text = "watch-%d-%d" % [Time.get_unix_time_from_system(), Time.get_ticks_msec()]
	var people = story().RESIDENTS.duplicate(true)
	for person in people:
		person.alive = true
	var run = {"version": rules_version, "seed": seed_text.strip_edges().left(200), "night": 1,
		"trust": 70, "residents": people, "history": [], "stoneProgress": 0,
		"falseStreak": 0, "finished": false, "endReason": null}
	if rules_version == 3: run.stoneClosed = false
	return run

static func defense(trust_value) -> float:
	if trust_value <= 0: return 0.0
	if trust_value >= 70: return 1.0
	if trust_value >= 40: return 0.6
	return 0.2

static func alive(state: Dictionary) -> Array:
	return state.residents.filter(func(p): return p.alive)

static func person_alive(state: Dictionary, id: String) -> bool:
	return state.residents.any(func(p): return p.id == id and p.alive)

static func night(state: Dictionary) -> Dictionary:
	if state.finished: return {}
	if state.version == 3 and state.night == 1:
		var clues = []
		for row in [[0,"bird","seabird_flock"],[20,"oar","oar_single"],[40,"dog","dog_bark"],[55,"oar","oar_single"]]:
			clues.append({"id":"lesson-%d" % clues.size(),"at":row[0],"duration":3,"direction":"sea","kind":row[1],"sample":row[2],"vague":"海面传来一阵声音。","clear":"海鸟。" if row[1] == "bird" else ("木橹划水。" if row[1] == "oar" else "犬吠。"),"intensity":.6})
		return {"number":1,"title":"初更","opening":"陈伯站在窗边，与你一同听着。","duration":90,"threat":0,"clues":clues,"directions":["sea"],"context":""}
	if state.version >= 2: return _progression_night(state)
	return _legacy_night(state)

static func finale_threat(state: Dictionary) -> int:
	# A full town with strong trust earns a manageable final watch. Earlier
	# losses still count, even when trust has subsequently recovered.
	if state.trust >= 70 and alive(state).size() == story().RESIDENTS.size(): return 2
	return 3 if state.trust >= 40 else 1

static func _progression_night(state: Dictionary) -> Dictionary:
	if _curve.is_empty():
		_curve = JSON.parse_string(FileAccess.get_file_as_string("res://data/night_curve.json"))
	var n = int(state.night)
	var authored = _curve.nights[n - 1]
	var threat = finale_threat(state) if n == 9 else int(authored.threat)
	var scores = _curve.final_scores[str(threat)] if n == 9 else authored.scores
	var rng = Seeded.new("%s|curve:%d" % [state.seed, n])
	var variant = int(floor(rng.next() * scores.size()))
	var duration = int(authored.duration)
	var clues = []
	for i in range(scores[variant].size()):
		var e = scores[variant][i]
		clues.append({"id": "n%d-v%d-c%d" % [n, variant, i],
			"at": maxi(2, int(floor(e[0] / 100.0 * duration + (rng.next() - 0.5) * 1.0 + 0.5))),
			"duration": e[6], "direction": e[1], "kind": e[2],
			"vague": e[3], "clear": e[4], "intensity": snappedf(clampf(e[5] + (rng.next() - 0.5) * 0.04, 0.18, 0.88), 0.01),
			"sample": e[7] if e.size() > 7 else e[2]})
	clues.sort_custom(func(a, b): return a.at < b.at if a.at != b.at else a.id < b.id)
	var context = _night_context(state, n)
	if n == 7 or n == 9:
		var response = "街坊还愿意应鼓而起。" if state.trust >= 70 else ("有人会起身，也有人会等别人先开门。" if state.trust >= 40 else "愿意应鼓的人，已经很少了。")
		context = "你身后还有%d位街坊。%s" % [alive(state).size(), response]
	return {"number": n, "title": authored.title, "opening": authored.opening,
		"duration": duration, "threat": threat, "clues": clues, "context": context,
		"directions": authored.directions, "lesson": authored.lesson}

static func _night_context(state: Dictionary, n: int) -> String:
	if not person_alive(state, "chen"): return ""
	if n == 5:
		return "陈伯把一盏小灯留在城门下。「夜里冷。」他说完便走了。" if state.trust >= 60 else "陈伯在城门下站了一会儿。「人要做工，也要睡觉。」他的声音很轻。"
	if n == 8:
		return "陈伯说：「有些夜，什么也不发生。也得有人守。」" if state.trust >= 40 else "陈伯看着磨损的鼓槌，没有抬头。「他们还会起来么？」"
	return ""

static func _legacy_night(state: Dictionary) -> Dictionary:
	var n = int(state.night)
	var data = story()
	var rng = Seeded.new("%s|night:%d" % [state.seed, n])
	var variant = int(floor(rng.next() * data.SOUND_SCORES[n - 1].size()))
	var duration = int(data.NIGHT_DURATIONS[n - 1])
	var threat = 1 + int(floor(rng.next() * 3)) if n == 9 else SKELETON[n - 1]
	var clues = []
	for i in range(data.SOUND_SCORES[n - 1][variant].size()):
		var e = data.SOUND_SCORES[n - 1][variant][i]
		clues.append({"id": "n%d-v%d-c%d" % [n, variant, i],
			"at": maxi(2, int(floor(e[0] / 100.0 * duration + (rng.next() - 0.5) * 2.0 + 0.5))),
			"duration": e[6], "direction": e[1], "kind": e[2], "vague": e[3],
			"clear": e[4], "intensity": snappedf(clampf(e[5] + (rng.next() - 0.5) * 0.06, 0.18, 0.88), 0.01)})
	clues.append({"id": "n%d-ambient" % n, "at": int(floor(duration * 0.36 + 0.5)), "duration": 8,
		"direction": "sea", "kind": "surf", "vague": "潮声缓缓涌上来。",
		"clear": "浪一层接着一层退下去，中间夹着细碎的沙声。", "intensity": 0.28})
	clues.sort_custom(func(a, b): return a.at < b.at if a.at != b.at else a.id < b.id)
	var context = ""
	if person_alive(state, "chen"):
		if n == 5:
			context = "陈伯把一盏小灯留在城门下。「夜里冷。」他说完便走了。" if state.trust >= 60 else "陈伯在城门下站了一会儿。「人要做工，也要睡觉。」他的声音很轻。"
		if n == 8:
			context = "陈伯说：「有些夜，什么也不发生。也得有人守。」" if state.trust >= 40 else "陈伯看着磨损的鼓槌，没有抬头。「他们还会起来么？」"
	return {"number": n, "title": data.NIGHT_TITLES[n - 1], "opening": data.NIGHT_OPENINGS[n - 1],
		"duration": duration, "threat": threat, "clues": clues, "context": context}

static func _casualties(state, n: int, count: int, alarm: bool, rng: Seeded) -> Array:
	var ranked = []
	for p in alive(state):
		var priority = rng.next() * 10
		match p.id:
			"stone": priority += 100 if n < 7 else 4
			"chen": priority += 60 if n < 8 else 4
			"lin": priority += 50 if n < 6 else 3
			"lin-cheng": priority += 50 if n < 4 else 0
			"granny":
				priority += 50 if n < 4 else 2
				if n == 4 and not alarm: priority = -1
		ranked.append({"person": p, "priority": priority})
	ranked.sort_custom(func(a, b): return a.priority < b.priority if a.priority != b.priority else a.person.id < b.person.id)
	return ranked.slice(0, count).map(func(e): return e.person)

static func _morning(state, n: int, outcome: String, rng: Seeded) -> Dictionary:
	var event = story().STONE_EVENTS.get(str(n), {})
	if person_alive(state, "stone") and not state.get("stoneClosed", false) and not event.is_empty() and state.stoneProgress == event.requires:
		var result = event.duplicate(true)
		result.erase("advanceChoice")
		result.erase("requires")
		result.selectedChoiceId = null
		result.response = ""
		if state.version == 3 and n == 1:
			result.text = "一个少年躲在鼓楼柱后，手指在衣角上敲着什么。\n你回头，他急忙把手藏到背后。"
			result.choices[0].label = "让他敲一下鼓沿"
			result.choices[1].label = "让他先回家睡觉"
		return result
	var candidates = story().MORNING_POOLS[outcome].filter(func(e): return not e.has("actor") or person_alive(state, e.actor))
	var picked = candidates[int(floor(rng.next() * candidates.size()))].duplicate(true)
	picked.merge({"choices": [], "selectedChoiceId": null, "response": ""}, true)
	return picked

static func _account(night_data, alarm: bool, defend: float, lost: Array, living: int = 20) -> Dictionary:
	var n = int(night_data.number)
	if night_data.threat == 0:
		if alarm:
			return {"heading": "归来的，只是一条渔船。" if n == 3 else "人们起来了。海上没有敌人。",
				"body": "林成的船在西埠泊下，船舱里只有鱼篓和湿透的被褥。林嫂一夜没有合眼。上墙的人，天亮后还要做工。" if n == 3 else "灯一盏盏亮过，又一盏盏灭下去。等到天亮，岸上没有陌生的脚印。有人从墙下走过，没有朝你抬头。"}
		return {"heading": "船回来了。门也开了。" if n == 3 else "平常的早晨。",
			"body": "林成的船在天亮前靠上西埠。林嫂把炉火重新生起来，船头那条红布晾在门边。" if n == 3 else ("那几声你几乎敲鼓的响动，天亮后有了模样：一根断绳，一只空船，一群落在礁上的鸟。" if n == 8 else "海潮照常退下去，街巷照常醒来。没有人知道，你曾在黑暗里把那些声音辨认了多少遍。")}
	if lost.is_empty():
		var ending_line = "每一扇门里的人，都还在。" if living == 20 else "昨夜没有再失去谁。留下来的人，又开始了平常的一天。"
		return {"heading": "镇子醒了，像什么也没发生。", "body": "鼓响以后，人们及时上了城墙。岸边留下一些陌生的脚印，随后又被潮水抹掉。" + ending_line}
	if not alarm:
		return {"heading": "有些门，天亮也没有打开。", "body": "没有鼓声。最先传来的，是岸边的喊叫。等街坊推开门，火已经越过了窄巷。你记得自己听到过一些声音。"}
	if defend == 0:
		return {"heading": "鼓声没有换来脚步。", "body": "你敲了鼓。石阶上却一直没有人。那声音在墙外传得很远，近处的门，仍旧关着。"}
	return {"heading": "鼓响过。人却没有来齐。", "body": "有人披衣上墙，也有人等着邻居先开门。等到援手赶来，靠海的街巷已经受了损。" if defend == 0.6 else "只有很少的人带着灯上来。你敲出的每一声都很用力，回应却越来越远。"}

static func resolve(input: Dictionary, alarm: bool, heard: Array = []) -> Dictionary:
	if input.is_empty() or input.finished or input.night > TOTAL_NIGHTS: return {}
	# A pending inheritance response must be acknowledged before the next night.
	if has_pending_choice(input): return {}
	var state = input.duplicate(true)
	var ndata = night(state)
	var rng = Seeded.new("%s|resolve:%d" % [state.seed, ndata.number])
	var before = int(state.trust)
	var defend = defense(before) if alarm else 0.0
	var change = 0
	if ndata.threat == 0 and alarm:
		change = -(8 + int(floor(rng.next() * 5)) + int(state.falseStreak) * 4)
		if state.version == 3 and ndata.number == 1: change = -3
		state.falseStreak += 1
	elif ndata.threat > 0 and alarm:
		change = 0 if before == 0 else 5
		state.falseStreak = 0
	elif ndata.threat == 0:
		change = 2
		state.falseStreak = 0
	else:
		change = -(12 + int(ndata.threat) * 2)
	state.trust = clampi(before + change, 0, 100)
	var finale = ndata.number == TOTAL_NIGHTS and before == 0 and ndata.threat > 0
	var count = alive(state).size() if finale else int(ceil(LOSSES[int(ndata.threat)] * (1.0 - defend)))
	var casualties = _casualties(state, int(ndata.number), count, alarm, rng)
	var ids = casualties.map(func(p): return p.id)
	for p in state.residents:
		if p.id in ids:
			p.alive = false
			p.lostOn = ndata.number
	var lost = state.residents.filter(func(p): return p.id in ids)
	var saved = alive(state)
	var outcome = ("false-alarm" if alarm else "quiet") if ndata.threat == 0 else ("breach" if not lost.is_empty() else "defended")
	var account = _account(ndata, alarm, defend, lost, saved.size() if state.version >= 2 else 20)
	if state.version == 2 and ndata.number == 1 and not alarm:
		account = {"heading": "今晚平安，你守住了这一更。", "body": "那些响动是海鸟和浪声。你没有急着敲鼓，街坊安稳地睡到天亮。下一夜，留意水声之间的节拍。"}
	if state.version == 3 and ndata.number == 1:
		account = {"heading":"你敲了鼓。今夜平安。" if alarm else "你没有敲鼓。今夜平安。","body":"镇上有人被惊醒，少睡了半夜。" if alarm else ""}
	var damage = []
	for p in lost:
		var line = "%s的屋门与沿街铺面受损。" % p.street
		if line not in damage: damage.append(line)
	if ndata.number == 4 and not lost.is_empty():
		damage.push_front("古井巷：井边婆婆的屋顶塌了。那只盛水的碗，压在瓦下。")
	var valid = ndata.clues.map(func(c): return c.id)
	var observed = []
	for id in heard:
		if id in valid and id not in observed: observed.append(id)
	var report = {"id": "night-%d" % ndata.number, "night": ndata.number, "title": ndata.title,
		"alarm": alarm, "threat": ndata.threat, "defense": defend, "trustBefore": before,
		"trustAfter": state.trust, "trustDelta": state.trust - before, "outcome": outcome,
		"heading": account.heading, "body": account.body, "lost": lost.duplicate(true),
		"saved": saved.duplicate(true), "damage": damage, "heard": observed,
		"memorial": "记住他们的名字。名单里的每一个人，昨天都还在街上。" if not lost.is_empty() else "",
		"morning": _morning(state, int(ndata.number), outcome, rng)}
	state.history.append(report.duplicate(true))
	state.night = ndata.number + 1
	var empty = saved.size() < 10
	state.finished = ndata.number == TOTAL_NIGHTS or empty
	state.endReason = ("mute" if ndata.number == TOTAL_NIGHTS and state.trust == 0 else ("empty" if empty else "complete")) if state.finished else null
	return {"state": state, "report": report}

static func has_pending_choice(state: Dictionary) -> bool:
	if state.get("history", []).is_empty(): return false
	var morning = state.history[-1].morning
	return not morning.get("choices", []).is_empty() and morning.get("selectedChoiceId") == null

static func morning_choice(input: Dictionary, choice_id: String) -> Dictionary:
	var state = input.duplicate(true)
	if state.history.is_empty(): return {}
	var report = state.history[-1]
	var morning = report.morning
	var found = morning.get("choices", []).filter(func(c): return c.id == choice_id)
	if found.is_empty(): return {}
	if morning.selectedChoiceId != null: return {"state": state, "report": report.duplicate(true)}
	morning.selectedChoiceId = choice_id
	morning.response = found[0].response
	var event = story().STONE_EVENTS.get(str(int(report.night)), {})
	if not event.is_empty() and event.id == morning.id and event.advanceChoice == choice_id and state.stoneProgress == event.requires and person_alive(state, "stone"):
		state.stoneProgress = event.stage
	if state.version == 3 and report.night == 1 and choice_id == "send-home": state.stoneClosed = true
	return {"state": state, "report": report.duplicate(true)}

static func ending(state: Dictionary) -> Dictionary:
	if not state.finished: return {}
	var count = alive(state).size()
	var id = "unfinished"
	if state.endReason == "mute" or (state.night == 10 and state.trust == 0): id = "mute"
	elif count < 10: id = "empty"
	elif state.night == 10 and state.stoneProgress == 3 and person_alive(state, "stone"): id = "legacy"
	elif state.trust >= 50 and count >= 16: id = "lights"
	var result = story().ENDINGS[id].duplicate(true)
	result.merge({"nights": state.history.size(), "living": count, "total": 20, "trust": state.trust})
	return result

static func equivalent(a, b) -> bool:
	# JSON decodes every number as float; native dictionaries also contain ints.
	if (a is float or a is int) and (b is float or b is int):
		return is_finite(a) and is_finite(b) and absf(float(a) - float(b)) < .00000001
	if typeof(a) != typeof(b): return false
	if a is Dictionary:
		if a.size() != b.size(): return false
		for key in a:
			if not b.has(key) or not equivalent(a[key], b[key]): return false
		return true
	if a is Array:
		if a.size() != b.size(): return false
		for i in range(a.size()):
			if not equivalent(a[i], b[i]): return false
		return true
	return a == b

static func before_last_night(state: Dictionary) -> Dictionary:
	# Dawn saves contain the resolved state. Reconstruct the preceding state
	# so a dynamic final-night score is checked against the actual first eight nights.
	var replay = create_run(state.seed, int(state.version))
	for entry in state.history.slice(0, state.history.size() - 1):
		replay = resolve(replay, entry.alarm, entry.heard).state
		if entry.morning.selectedChoiceId != null:
			replay = morning_choice(replay, entry.morning.selectedChoiceId).state
	return replay

static func validate_state(state) -> bool:
	# Replay authored history instead of trusting editable names, casualty lists,
	# defenses or responses. This also rejects saves from another rules version.
	if not state is Dictionary: return false
	# JSON numbers are floats. Array membership distinguishes numeric types,
	# while the supported-version comparison must accept 1.0 and 2.0 as well.
	var rules_version = state.get("version")
	if not (rules_version is int or rules_version is float) or (rules_version != 1 and rules_version != 2 and rules_version != 3): return false
	if not state.get("seed") is String or state.seed.is_empty() or state.seed.length() > 200: return false
	if not state.get("history") is Array or state.history.size() > TOTAL_NIGHTS: return false
	var replay = create_run(state.seed, int(state.version))
	for index in range(state.history.size()):
		var entry = state.history[index]
		if not entry is Dictionary or not entry.get("alarm") is bool or not entry.get("heard") is Array: return false
		if replay.finished or has_pending_choice(replay): return false
		var n = night(replay)
		var valid_ids = n.clues.map(func(c): return c.id)
		var seen = []
		for id in entry.heard:
			if not id is String or id not in valid_ids or id in seen: return false
			seen.append(id)
		var result = resolve(replay, entry.alarm, entry.heard)
		if result.is_empty(): return false
		replay = result.state
		var morning = entry.get("morning")
		if not morning is Dictionary or not morning.has("selectedChoiceId"): return false
		if morning.selectedChoiceId != null:
			if not morning.selectedChoiceId is String: return false
			var chosen = morning_choice(replay, morning.selectedChoiceId)
			if chosen.is_empty(): return false
			replay = chosen.state
		if not equivalent(replay.history[-1], entry): return false
	return equivalent(replay, state)
