extends SceneTree
## Compare complete clue scores, reports, state and endings with the original JS.
var checks = 0
var routes = 0
var nights = 0
var failed = false
var endings = {}

func _initialize():
	call_deferred("run")

func compare(actual, expected, path: String):
	checks += 1
	if failed: return
	if (actual is float or actual is int) and (expected is float or expected is int):
		if absf(float(actual) - float(expected)) < .000001: return
	elif actual is Dictionary and expected is Dictionary:
		if actual.size() == expected.size():
			for key in expected:
				if not actual.has(key):
					failed = true
					printerr("PARITY FAIL missing key: " + path + "." + key)
					return
				compare(actual[key], expected[key], path + "." + key)
				if failed: return
			return
	elif actual is Array and expected is Array:
		if actual.size() == expected.size():
			for i in range(actual.size()): compare(actual[i], expected[i], "%s[%d]" % [path, i])
			return
	elif typeof(actual) == typeof(expected) and actual == expected: return
	failed = true
	printerr("PARITY FAIL at %s: actual=%s expected=%s" % [path, str(actual).left(200), str(expected).left(200)])

func require(value: bool, message: String):
	checks += 1
	if not value:
		failed = true
		printerr("RULES FAIL: " + message)

func run():
	var args = OS.get_cmdline_user_args()
	var file = FileAccess.open(args[0] if not args.is_empty() else "/tmp/geng-parity.jsonl", FileAccess.READ)
	require(file != null, "JS fixture file exists")
	if failed: quit(1); return
	while not file.eof_reached():
		var line = file.get_line()
		if line.is_empty(): continue
		var fixture = JSON.parse_string(line)
		var state = WatchRules.create_run(fixture.route.seed, 1)
		compare(state, fixture.initial, "initial")
		for step in fixture.steps:
			var prefix = "%s/%d/night%d" % [fixture.route.seed, fixture.route.mask, step.night.number]
			compare(WatchRules.night(state), step.night, prefix + ".score")
			var result = WatchRules.resolve(state, step.alarm, step.heard)
			compare(result, step.resolved, prefix + ".resolve")
			require(WatchRules.validate_state(result.state), prefix + " valid pending state")
			if step.choice != null:
				require(WatchRules.resolve(result.state, false).is_empty(), "pending response blocks next night")
				result = WatchRules.morning_choice(result.state, step.choice)
			compare(result, step.after, prefix + ".choice")
			state = result.state
			require(WatchRules.validate_state(JSON.parse_string(JSON.stringify(state))), prefix + " valid JSON roundtrip")
			nights += 1
			if failed: quit(1); return
		compare(WatchRules.ending(state), fixture.ending, "ending")
		endings[fixture.ending.id] = true
		var tampered = state.duplicate(true)
		tampered.trust = 42 if tampered.trust != 42 else 43
		require(not WatchRules.validate_state(tampered), "reject altered trust")
		tampered = state.duplicate(true)
		tampered.history[0].heading = "edited"
		require(not WatchRules.validate_state(tampered), "reject altered authored history")
		routes += 1
	require(endings.size() == 5, "all five endings covered")
	print(JSON.stringify({"suite": "JS/Godot parity", "routes": routes, "nights": nights, "checks": checks, "endings": endings.keys(), "passed": not failed}))
	quit(1 if failed else 0)
