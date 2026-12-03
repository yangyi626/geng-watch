extends SceneTree
## Business checks for progressive listening, adaptive finale and real-history saves.

var checks = 0
var failed = false

func _initialize():
	call_deferred("run")

func require(value: bool, message: String):
	checks += 1
	if not value:
		failed = true
		printerr("CURVE FAIL: " + message)

func answer(state: Dictionary) -> Dictionary:
	if not WatchRules.has_pending_choice(state): return state
	var event = WatchRules.story().STONE_EVENTS[str(int(state.history[-1].night))]
	return WatchRules.morning_choice(state, event.advanceChoice).state

func played_to_nine(mask: int) -> Dictionary:
	var state = WatchRules.create_run("curve-actual-history")
	for n in range(8):
		if state.finished: return {}
		state = answer(WatchRules.resolve(state, bool(mask & (1 << n))).state)
	return {} if state.finished else state

func run():
	for seed_index in range(24):
		var state = WatchRules.create_run("progression-%d" % seed_index)
		var first = WatchRules.night(state)
		require(first.directions == ["sea"] and first.clues.all(func(c): return c.direction == "sea" and c.kind in ["surf", "bird"]), "first night is clear, peaceful and single direction")
		state = answer(WatchRules.resolve(state, false).state)
		require("平安" in state.history[-1].heading, "first dawn explicitly teaches peaceful success")
		var second = WatchRules.night(state)
		require(second.threat == 1 and second.clues.any(func(c): return c.sample == "oar_group") and second.clues.any(func(c): return c.kind == "metal"), "second night presents coordinated oars and iron together")
		state = answer(WatchRules.resolve(state, true).state)
		var third = WatchRules.night(state)
		require(third.threat == 0 and third.clues.any(func(c): return c.kind == "voice") and third.clues.any(func(c): return c.kind == "oar"), "third night is a returning boat with emotional calls")
		state = answer(WatchRules.resolve(state, false).state)
		var fourth = WatchRules.night(state)
		var dogs = fourth.clues.filter(func(c): return c.kind == "dog")
		var boats = fourth.clues.filter(func(c): return c.kind == "oar")
		require(fourth.directions == ["west", "east"] and dogs.size() == 1 and boats.size() == 1, "fourth night introduces exactly two competing directions")
		require(dogs[0].direction != boats[0].direction and minf(dogs[0].at + dogs[0].duration, boats[0].at + boats[0].duration) - maxf(dogs[0].at, boats[0].at) >= 10, "false dog and real oars overlap long enough for focused comparison")
		state = answer(WatchRules.resolve(state, true).state)
		require(WatchRules.night(state).threat == 0, "fifth night offers a clear peaceful repair window")
		state = answer(WatchRules.resolve(state, false).state)
		var sixth = WatchRules.night(state)
		require(sixth.threat == 1 and sixth.clues.any(func(c): return c.kind == "voice") and sixth.clues.any(func(c): return c.kind == "whisper") and sixth.clues.filter(func(c): return c.kind == "oar").size() >= 2, "sixth night mixes merchant and hostile-sounding evidence")
		state = answer(WatchRules.resolve(state, true).state)
		var seventh = WatchRules.night(state)
		require(seventh.threat == 3 and seventh.directions.size() == 4, "seventh night exposes pressure across all directions")
		state = answer(WatchRules.resolve(state, true).state)
		var eighth = WatchRules.night(state)
		require(eighth.threat == 0 and eighth.clues.size() == 1 and eighth.clues[0].kind == "wind", "eighth night is almost silent with only occasional wind")
		var silent = WatchRules.resolve(state, false).state
		var alarmed = WatchRules.resolve(state, true).state
		require(silent.trust > state.trust and alarmed.trust < state.trust, "eighth-night silence repairs trust and an unnecessary alarm loses trust")
		state = answer(silent)
		require(WatchRules.night(state).threat == 2 and WatchRules.alive(state).size() == 20, "an intact, trusted town earns the medium finale")
	var boundaries = [[70, 2], [69, 3], [40, 3], [39, 1], [0, 1]]
	for pair in boundaries:
		var state = WatchRules.create_run("threshold")
		state.trust = pair[0]
		require(WatchRules.finale_threat(state) == pair[1], "finale trust boundary %d" % pair[0])
	var damaged = WatchRules.create_run("recovered-trust")
	damaged.trust = 80
	damaged.residents[-1].alive = false
	require(WatchRules.finale_threat(damaged) == 3, "recovered high trust does not erase an earlier casualty")
	var classes = {}
	for mask in range(256):
		var prior = played_to_nine(mask)
		if prior.is_empty(): continue
		var n = WatchRules.night(prior)
		if classes.has(n.threat): continue
		classes[n.threat] = true
		var resolved = WatchRules.resolve(prior, true).state
		require(WatchRules.validate_state(resolved), "adaptive finale replays actual decisions")
		require(WatchRules.validate_state(JSON.parse_string(JSON.stringify(resolved))), "JSON numeric types preserve a real played history")
		var save = WatchStore.envelope(resolved, {"phase": "dawn", "elapsed": 0.0, "phase_time": 12.0, "focus": "", "alarm": true, "heard": [], "observations": {}, "focus_times": {}})
		require(WatchStore.validate_session(save), "adaptive finale dawn can be resumed without reconstructing an initial-trust score")
		require(WatchRules.equivalent(WatchRules.before_last_night(resolved), prior), "dawn reconstruction retains actual trust, lives and inheritance")
		if classes.size() == 3: break
	require(classes.size() == 3, "real first-eight-night routes reach all three final threat classes")
	var old = WatchRules.create_run("legacy-save", 1)
	old = answer(WatchRules.resolve(old, false).state)
	require(old.version == 1 and WatchRules.validate_state(old), "version-one histories still replay under their original rules")
	require(WatchRules.validate_state(JSON.parse_string(JSON.stringify(old))), "version-one JSON histories remain loadable")
	require(WatchRules.create_run("new-save").version == 2, "fresh games use the new curve")
	var peaceful_sounds = {}
	var threatening_sounds = {}
	for index in range(12):
		var state = WatchRules.create_run("shared-sound-%d" % index)
		for n in range(9):
			var score = WatchRules.night(state)
			var pool = threatening_sounds if score.threat > 0 else peaceful_sounds
			for clue in score.clues: pool[clue.kind] = true
			state = answer(WatchRules.resolve(state, score.threat > 0).state)
	for kind in ["oar", "metal", "voice", "whisper", "steps", "dog", "bird"]:
		require(peaceful_sounds.has(kind) and threatening_sounds.has(kind), "one sound kind cannot reveal the answer: " + kind)
	print(JSON.stringify({"suite": "nine-night curve", "checks": checks, "finale_classes": classes.keys(), "passed": not failed}))
	quit(1 if failed else 0)
