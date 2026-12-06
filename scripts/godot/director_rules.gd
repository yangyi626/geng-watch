class_name DirectorRules
extends RefCounted
## v7 story state. Decisions, named losses and endings derive only from play.

const NAMES = ["初更","归船","婴啼","初敌","潮落","井边","众声","静潮","总账"]
const DURATIONS = [70,90,70,110,60,100,120,50,100]
const ENDINGS = {"legacy":"传灯","hearth":"万家灯火","unfinished":"长夜未尽","mute":"哑鼓","empty":"空巷","abandoned":"你放下了鼓","refused":"那人不是我"}

static func create(seed_text = "") -> Dictionary:
	if seed_text.is_empty(): seed_text = "%d-%d" % [Time.get_unix_time_from_system(),Time.get_ticks_usec()]
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	var people = WatchRules.story().RESIDENTS.duplicate(true)
	for person in people:
		person.alive = true
		person.lostOn = 0
	return {"version":7,"seed":seed_text,"night":1,"trust":70,"residents":people,"history":[],"stone_progress":0,"stone_closed":false,"stone_complete":false,"moon_left":3,"moon_lesson":false,"variant6":"A" if rng.randi_range(0,1) == 0 else "B","false_streak":0,"quiet_streak":0,"finished":false,"ending":""}

static func alive(run: Dictionary) -> Array:
	return run.residents.filter(func(p): return p.alive)

static func threat(run: Dictionary) -> int:
	if run.night == 4: return 2
	if run.night == 6: return 1 if run.variant6 == "B" else 0
	if run.night == 7: return 3
	if run.night == 9:
		if run.trust == 0: return 0
		return 2 if run.trust >= 70 else (3 if run.trust >= 40 else 1)
	return 0

static func resolve(input: Dictionary, alarm: bool, rescue = false, missed = "") -> Dictionary:
	var run = input.duplicate(true)
	var n = int(run.night)
	var danger = threat(run)
	var before = int(run.trust)
	var change = 0
	var count = 0
	if n == 6 and rescue:
		change = 1 if danger == 0 else -5
		count = 0 if danger == 0 else 3
	elif n == 9 and before == 0:
		# The mute ending is fixed on entry; quiet cannot restore lost trust.
		change = 0
	elif danger > 0:
		change = 5 if alarm else -15
		if not alarm: count = {4:4,6:3,7:6,9:3}.get(n,3)
	elif alarm:
		change = {1:-3,3:-6,8:-10}.get(n,-8)
	else:
		change = 3 if n == 8 else 2
	run.trust = clampi(before+change,0,100)
	run.false_streak = run.false_streak+1 if alarm and danger == 0 else 0
	run.quiet_streak = run.quiet_streak+1 if not alarm and danger == 0 else 0
	var lost: Array = []
	# The well decision alone decides the elder's fate. Earlier attacks cannot
	# remove a character whose mandatory event has not happened yet.
	if n == 6 and not rescue:
		for p in run.residents:
			if p.id == "granny" and p.alive: p.alive = false; p.lostOn = n; lost.append(p.duplicate())
	var eligible = alive(run).filter(func(p): return p.id not in ["granny","chen"])
	# Named, seeded casualties; never a nameless counter or a forced ending.
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(run.seed+"-loss-"+str(n))
	for i in range(mini(count,eligible.size())):
		var index = rng.randi_range(0,eligible.size()-1)
		var person = eligible.pop_at(index)
		person.alive = false
		person.lostOn = n
		lost.append(person.duplicate())
	if lost.any(func(p): return p.id == "stone"):
		run.stone_closed = true
		run.stone_complete = false
	var body = "你敲了鼓。昨夜平安。" if alarm else "你没有敲鼓。昨夜平安。"
	if n == 1 and alarm: body += "\n镇上有人被惊醒，少睡了半夜。"
	if danger > 0: body = "那夜的事，没人说得清。\n只知道天亮时，墙上的人都还活着。" if alarm else "天亮了。有些门，再没有打开。"
	if n == 3: body = "把娃惊着了。" if alarm else "谁家的娃昨夜哭了两阵。今早见着，眼睛还肿着。"
	if n == 5 and alarm: body = "鼓声响过。海面什么都没有。\n远处只有浪，拍在礁石上。"
	if n == 8 and alarm: body = "鼓声在空巷里回荡很久。\n没有人跑出来。\n也没有什么来。"
	if n == 6:
		if rescue: body = "她活着。码头平安。\n你把绳子绕在了手上，勒痕还在。" if danger == 0 else "她活着。\n账本上却多了别人的名字。\n那一夜，你不在。"
		elif danger == 0: body = "她的名字进了账本。\n鼓却敲错了。" if alarm else "她的名字进了账本。\n海面平安，这一夜没有敌情。\n你守住了。但守住了什么？"
		else: body = "她的名字进了账本。\n墙上的人，都还活着。\n这就是守望。" if alarm else "墙外与井边，都再没有回应。"
	var report = {"night":n,"title":NAMES[n-1],"alarm":alarm,"rescue":rescue,"threat":danger,"trust_before":before,"trust_after":run.trust,"delta":run.trust-before,"lost":lost,"alive":alive(run).size(),"body":body,"missed":missed,"false_streak":run.false_streak,"quiet_streak":run.quiet_streak}
	run.history.append(report.duplicate(true))
	run.night += 1
	return {"state":run,"report":report}

static func ending(run: Dictionary) -> String:
	if run.trust == 0: return "mute"
	if alive(run).size() < 10: return "empty"
	if run.trust >= 70 and run.stone_complete and alive(run).any(func(p): return p.id == "stone"): return "legacy"
	if run.trust >= 50 and alive(run).size() >= 16: return "hearth"
	return "unfinished"

static func valid(run) -> bool:
	if not run is Dictionary or run.get("version") != 7: return false
	for key in ["seed","night","trust","residents","history","variant6","stone_progress","stone_closed","stone_complete","moon_left","moon_lesson","finished","ending","false_streak","quiet_streak"]:
		if not run.has(key): return false
	if not run.seed is String or run.seed.length() > 200: return false
	if not _integer_in_range(run.night,1,10) or not _integer_in_range(run.trust,0,100): return false
	if not _integer_in_range(run.moon_left,0,3) or not _integer_in_range(run.stone_progress,0,3): return false
	for field in ["stone_closed","stone_complete","moon_lesson","finished"]:
		if not run[field] is bool: return false
	if not run.ending is String or (run.ending != "" and not ENDINGS.has(run.ending)): return false
	if run.stone_complete and run.stone_progress != 3: return false
	if not run.residents is Array or run.residents.size() != 20 or not run.history is Array: return false
	if run.history.size() != run.night-1 or run.variant6 not in ["A","B"]: return false
	for field in ["false_streak","quiet_streak"]:
		if not _integer_in_range(run[field],0,run.history.size()): return false
	var expected = WatchRules.story().RESIDENTS.map(func(p): return p.id)
	var ids = []
	for person in run.residents:
		if not person is Dictionary or not person.get("id") is String or not person.get("alive") is bool or not person.get("name") is String: return false
		if person.id not in expected or person.id in ids: return false
		if not person.get("role") is String or not person.get("street") is String: return false
		if not _integer_in_range(person.get("lostOn"),0,run.history.size()): return false
		ids.append(person.id)
	return _valid_history(run,expected)

static func _integer_in_range(value, minimum: int, maximum: int) -> bool:
	# JSON represents whole numbers as floats. Accept those, but reject
	# strings, booleans, fractions and non-finite values before conversion.
	if not (value is int or value is float): return false
	return is_finite(value) and value >= minimum and value <= maximum and value == floor(value)

static func _valid_history(run: Dictionary, expected: Array) -> bool:
	var trust = 70
	var false_streak = 0
	var quiet_streak = 0
	var lost_on = {}
	for i in range(run.history.size()):
		var report = run.history[i]
		if not report is Dictionary or not _integer_in_range(report.get("night"),i+1,i+1): return false
		for field in ["title","body","missed"]:
			if not report.get(field) is String: return false
		for field in ["alarm","rescue"]:
			if not report.get(field) is bool: return false
		for field in ["trust_before","trust_after"]:
			if not _integer_in_range(report.get(field),0,100): return false
		if not _integer_in_range(report.get("delta"),-100,100) or not _integer_in_range(report.get("threat"),0,3): return false
		if not _integer_in_range(report.get("alive"),0,20): return false
		for field in ["false_streak","quiet_streak"]:
			if not _integer_in_range(report.get(field),0,i+1): return false
		if report.trust_before != trust or report.delta != report.trust_after-report.trust_before: return false
		trust = int(report.trust_after)
		false_streak = false_streak+1 if report.alarm and report.threat == 0 else 0
		quiet_streak = quiet_streak+1 if not report.alarm and report.threat == 0 else 0
		if report.false_streak != false_streak or report.quiet_streak != quiet_streak: return false
		if not report.get("lost") is Array or report.lost.size() > 20: return false
		for person in report.lost:
			if not person is Dictionary or person.get("id") not in expected or not person.get("name") is String: return false
			if lost_on.has(person.id): return false
			lost_on[person.id] = i+1
		if report.alive != 20-lost_on.size(): return false
	for person in run.residents:
		if person.alive != (not lost_on.has(person.id)) or person.lostOn != lost_on.get(person.id,0): return false
	return run.trust == trust and run.false_streak == false_streak and run.quiet_streak == quiet_streak

static func normalize(input: Dictionary) -> Dictionary:
	var run = input.duplicate(true)
	for key in ["version","night","trust","stone_progress","moon_left","false_streak","quiet_streak"]: run[key] = int(run[key])
	return run
