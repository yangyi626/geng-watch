extends SceneTree
## New histories must replay deterministically without changing older rules.
var checks = 0
var failed = false
func _initialize(): call_deferred("run")
func require(value: bool, why: String):
	checks += 1
	if not value: failed = true; printerr("SAVE FAIL: "+why)
func run():
	for version in [1,2,3]:
		for mask in [0,2,10,85,255,511]:
			for teach in [false,true]:
				var state = WatchRules.create_run("new-opening-compat-%d" % mask,version)
				for n in range(9):
					if state.finished: break
					var result = WatchRules.resolve(state,bool(mask & (1 << n)))
					require(not result.is_empty(),"night resolves")
					state = result.state
					require(WatchRules.validate_state(state),"resolved history validates for version%d" % version)
					if WatchRules.has_pending_choice(state):
						var morning = state.history[-1].morning
						var choice = morning.choices[0].id if teach else morning.choices[-1].id
						state = WatchRules.morning_choice(state,choice).state
						require(WatchRules.validate_state(state),"morning choice replays")
					if version == 3 and not teach:
						require(state.stoneClosed and state.stoneProgress == 0,"declined Stone chain stays closed")
				if version == 3:
					var report = state.history[0]
					require(report.trustAfter == (67 if mask & 1 else 72),"new teaching settlement is exact")
					var tampered = state.duplicate(true)
					tampered.stoneClosed = not tampered.stoneClosed
					require(not WatchRules.validate_state(tampered),"tampering with chain closure fails validation")
	print(JSON.stringify({"suite":"versioned opening saves","checks":checks,"passed":not failed}))
	quit(1 if failed else 0)
