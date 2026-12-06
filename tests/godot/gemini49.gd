extends SceneTree
var game: Node
var o: WatchDirector
var checks = 0
var failures: Array = []
func check(ok: bool, label: String):
	checks += 1
	if not ok: failures.append(label)
func state_at(n: int, teach = false) -> Dictionary:
	var state = DirectorRules.create("director-v7-sample-1")
	while state.night<n:
		var result = DirectorRules.resolve(state,DirectorRules.threat(state)>0,state.night==6)
		state = result.state
		if teach and result.report.night in [1,5,8]:
			state.stone_progress += 1
			state.stone_complete = state.stone_progress==3
		elif not teach: state.stone_closed = true
		DirectorBlackboard.update(state,result.report)
	return state
func _initialize(): call_deferred("run_tests")
func run_tests():
	if "geng-godot-test" not in OS.get_user_data_dir(): quit(2); return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(3.4).timeout
	game.set_process(false)
	o = game.opening
	o.set_process(false)
	check(o.load_done and o.resources.size()>=98,"all old/new audio assets load")
	o.run = state_at(1)
	o._enter_night()
	o.advance(4.4)
	check(o.step=="night_memory" and o.night_elapsed==0,"night memory holds the countdown for 4.5 seconds")
	check("井边婆婆" in o.view.main.text,"N1 introduces the elder before play")
	check(o.view.main.get_theme_font_size("font_size")==20,"memory typography uses requested 20px base")
	check(not o.view.caption.visible,"opening memory has a single central caption")
	o.advance(.2)
	check(o.step=="night_entry","memory fades into the watch scene")
	o.advance(2.0)
	check(o.step=="night" and o.night_elapsed<.2,"countdown begins after the scene reveal without waiting on the voice")
	for n in [2,3]:
		o.run = state_at(n)
		o._enter_night()
		o.advance(1)
		check(("林嫂" if n==2 else "石头") in o.view.main.text,"first three memories name the promised resident")
	# All four finales are authored, with no voice cue resurrecting a dead person.
	for variant in ["broken","fearful","together","stone"]:
		o.run = state_at(9,true)
		if variant=="broken": o.run.trust=20
		elif variant=="fearful": o.run.trust=57
		elif variant=="together": o.run.stone_closed=true; o.run.stone_complete=false
		o.night_data = o.nights["9"].duplicate(true)
		o._final_night_data()
		var first = o.night_data.cues.duplicate(true)
		check(o.night_data.final_script==variant,"correct fixed finale selected: "+variant)
		check(first.all(func(cue): return cue.sound not in ["well_cry","well_scream","baby_cry"]),"finale has no misplaced/dead voices")
		o._final_night_data()
		check(WatchRules.equivalent(first,o.night_data.cues),"fixed finale is repeatable without accumulating cues")
	o.run = state_at(3)
	o._enter_night()
	o._night()
	o.sound.stop_speech()
	o._morning()
	check("井边婆婆" in o.morning_narrative[0],"N3 morning guarantees a second elder bond")
	o._report()
	check(not "信任" in o.view.main.text and not "→" in o.view.main.text,"morning prose replaces the numeric spreadsheet")
	var backup = o.export_record()
	check(backup.state.night==3,"morning backup reuses the last committed checkpoint")
	o._streets()
	check(o.street_view.actors.has("granny") and o.street_view.actors.has("quiet_child"),"living well inhabitants appear as independent layers")
	o.street_view.actors.granny.button.pressed.emit()
	check(o.street_view.actor_state==WatchStreets.ACTOR_ENGAGED,"click enters engaged state immediately")
	var before = o.street_view.clock
	o.advance(1.7)
	check(o.street_view.clock>before and o.street_view.actor_state==WatchStreets.ACTOR_ENGAGED,"scene continues during dramatic waiting")
	o.advance(.15)
	check(o.street_view.actor_state==WatchStreets.ACTOR_SPEAKING,"authored or network reply begins after minimum 1.8s")
	o.advance(.45)
	check(o.street_view.prose.visible_characters>0 and o.street_view.prose.visible_characters<o.street_view.prose.text.length(),"speech reveals gradually at 45ms per character")
	var old_request = o.street_view.request_id
	o.street_view.choose_street("east_wharf")
	o.street_view._reply({"request_id":old_request,"actor_id":"granny","text":"late"})
	check(o.street_view.pending_reply.is_empty(),"late response cannot cross a street or actor change")
	var widow_reply = DirectorResidents.offline_reply(o.street_view.actors.lin.definition,{"lost":[],"dead_ids":["lin-cheng"]},"widow")
	check("再也等不来林成" in widow_reply.text and not "船还没露头" in widow_reply.text,"old losses remain known after a quiet night")
	var hesitant_reply = DirectorResidents.offline_reply(o.street_view.actors.lin.definition,{"lost":[],"hesitated":true},"hesitation")
	check("鼓楼似响了一声风" in hesitant_reply.text and DirectorResidents.valid_text(hesitant_reply.text),"offline prose also recalls hesitation within the character budget")
	o.street_view.actors.lin.button.pressed.emit()
	o.advance(5)
	o.street_view.advance_text()
	o.street_view.advance_text()
	o.street_view.actors.zhou.button.pressed.emit()
	check("林嫂" in o.street_view.pending_reply.text,"same-street neighbour can refer to a witnessed encounter")
	o.street_view.inspect_gift()
	check(o.run.blackboard.active_items.tofu_bowl_tower.inspected_by_player and o.run.blackboard.active_items.tofu_bowl_tower.status=="received","gift inspection commits its delivery state")
	# A true N6 loss updates both actor visibility and the package at the well.
	var prior = state_at(6)
	var loss = DirectorRules.resolve(prior,true,false)
	DirectorBlackboard.update(loss.state,loss.report)
	o.run = loss.state
	o.outcome = loss.report
	o._streets()
	o.street_view.choose_street("well_lane")
	check(o.street_view.actors.is_empty(),"dead elder and dependent child are absent from the well scene")
	check(o.run.blackboard.active_items.herb_pack_well.status=="rain_damaged","elder loss leaves a wet opened medicine package")
	# Drum and morning music keep separate, reversible mix states.
	o.run = state_at(4)
	o._enter_night()
	o._night()
	o.sound.stop_speech()
	o.strike()
	o.advance(.9)
	check(o.ds.dawn_music_ready and o.ds.morning_filter.cutoff_hz==800,"J-cut begins filtered music before the picture")
	check(o.sound.beds.sea.playing and o.sound.beds.sea.volume_db>-79,"strike keeps the sea bed alive")
	check(o.ds.incidental.any(func(item): return item.p.get_meta("sample","")=="drum_hit" and item.p.playing),"drum tail survives the first picture fade")
	o.advance(.8)
	check(o.step=="morning" and o.ds.dawn_filter_age>=0,"picture enters while music filter opens")
	o.ds.tick(2.5)
	check(o.ds.morning_filter.cutoff_hz>=19999,"morning filter opens in 2.5 seconds")
	for id in ["refused","abandoned","legacy"]:
		o.run = state_at(9,true)
		o._end(id)
		check(o.view.choice_second.text=="","ending has no fourth-wall subtitle")
		check(not "你以为你守了九夜" in " ".join(o.ending_pages),"ending has no compressed-life explanation")
		if id in ["refused","abandoned"]:
			check(o.ending_story_pages.size()==3 and o.ending_pages.size()==3,"short ending has exactly three pages and no history")
		else:
			o.age = 3+o.ending_story_pages.size()*8+1
			o._ending_tick()
			check(o.ending_stage=="blackout" and not o.can_advance_read(),"full ending preserves three seconds of black silence")
	# Ending completion cannot resurrect the previous .bak checkpoint.
	o.run = state_at(9,true)
	o.night_start_checkpoint = o.run.duplicate(true)
	o.checkpoint("threshold")
	o._end("abandoned")
	check(o.load_director_save().is_empty(),"finished run clears primary and fallback save")
	var invalid = {"format":"geng-director","version":7,"gate":"night","state":state_at(2)}
	invalid.state.history[0].erase("trust_before")
	check(not WatchDirector.valid_record(invalid),"broken history cannot reach journal rendering")
	var zero = state_at(9)
	zero.trust = 0
	check(DirectorRules.ending(DirectorRules.resolve(zero,false).state)=="mute","zero-trust finale stays mute when waiting quietly")
	print(JSON.stringify({"suite":"gemini49 A/B/C/D","checks":checks,"passed":failures.is_empty(),"failures":failures}))
	await game._quit(0 if failures.is_empty() else 1)
