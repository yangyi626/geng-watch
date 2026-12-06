extends SceneTree
## Story invariants, real choice paths and well-night counterfactuals.
var failures: Array = []
var checks = 0
func check(ok: bool, label: String):
	checks += 1
	if not ok: failures.append(label)
func _initialize():
	var routes = JSON.parse_string(FileAccess.get_file_as_string("res://data/director_routes.json"))
	var outcomes = {}
	for id in routes:
		var route = routes[id]
		var run = seed_for(route.variant6)
		if id == "refused": continue
		for i in range(route.alarms.size()):
			var n = i+1
			var result = DirectorRules.resolve(run,route.alarms[i],n == 6 and route.rescue)
			check(result.state.history.size() == n,"one settlement per night "+id+str(n))
			check(DirectorRules.alive(result.state).size() <= DirectorRules.alive(run).size(),"no resurrection "+id+str(n))
			check(result.state.trust >= 0 and result.state.trust <= 100,"bounded trust "+id+str(n))
			run = result.state
			if route.teach and n in [1,5,8]: run.stone_progress += 1; run.stone_complete = run.stone_progress == 3
			check(DirectorRules.valid(run),"save invariant "+id+str(n))
		var ending = "abandoned" if id == "abandoned" else DirectorRules.ending(run)
		check(ending == id,"reachable ending "+id+" got "+ending)
		outcomes[id] = {"ending":ending,"trust":run.trust,"alive":DirectorRules.alive(run).size(),"seed":run.seed}
	for variant in ["A","B"]:
		for rescue in [false,true]:
			for alarm in [false,true]:
				if rescue and alarm: continue
				var run = seed_for(variant)
				# Reach the sixth night by ordinary completed decisions.
				for i in range(5): run = DirectorRules.resolve(run,i == 3).state
				var result = DirectorRules.resolve(run,alarm,rescue)
				var granny = result.state.residents.filter(func(p): return p.id == "granny")[0]
				check(granny.alive == rescue,"well decision determines elder "+variant+str(rescue)+str(alarm))
				check(result.report.lost.size() == (0 if rescue and variant == "A" else (3 if rescue else (4 if variant == "B" and not alarm else 1))),"well casualties "+variant+str(rescue)+str(alarm))
	var counterfactual_found = false
	for i in range(200):
		var run = DirectorRules.create("director-v7-stone-counterfactual-%d"%i)
		if run.variant6 != "A": continue
		for n in range(1,9):
			run = DirectorRules.resolve(run,n in [4,7],n == 6).state
			if n in [1,5,8]: run.stone_progress += 1; run.stone_complete = run.stone_progress == 3
		run = DirectorRules.resolve(run,false).state
		if run.residents.any(func(p): return p.id == "stone" and not p.alive):
			counterfactual_found = true
			check(run.trust >= 70,"late casualty can coexist with high trust")
			check(not run.stone_complete and run.stone_closed,"late loss ends the transmission")
			check(DirectorRules.ending(run) != "legacy","dead Stone never appears ten years later")
			break
	check(counterfactual_found,"late transmission counterfactual reached by ordinary decisions")
	var zero = DirectorRules.create("director-v7-sample-0")
	for alarmed in [true,true,true,false,true,false,false,true]:zero=DirectorRules.resolve(zero,alarmed,false).state
	check(zero.night==9 and zero.trust==0,"ordinary decisions reach final night with zero trust")
	for alarmed in [false,true]:
		var settled=DirectorRules.resolve(zero,alarmed)
		check(settled.state.trust==0 and settled.report.delta==0,"final-night zero trust stays zero "+str(alarmed))
		check(DirectorRules.ending(settled.state)=="mute","both final decisions preserve mute ending "+str(alarmed))
	var nonzero=zero.duplicate(true);nonzero.trust=40
	check(DirectorRules.resolve(nonzero,true).state.trust==45,"nonzero final-night correct alarm keeps reward")
	check(DirectorRules.resolve(nonzero,false).state.trust==25,"nonzero final-night silence keeps penalty")
	var earlier=DirectorRules.create("earlier-zero-trust");earlier.trust=0
	check(DirectorRules.resolve(earlier,false).state.trust==2,"earlier quiet nights can still restore trust")
	print(JSON.stringify({"suite":"director-v7-rules","passed":failures.is_empty(),"checks":checks,"failures":failures,"routes":outcomes}))
	quit(0 if failures.is_empty() else 1)
func seed_for(variant: String) -> Dictionary:
	for i in range(100):
		var run = DirectorRules.create("director-v7-sample-%d"%i)
		if run.variant6 == variant: return run
	return {}
