extends SceneTree
## Mandatory teaching, replay exclusion, pause, moon quota and save recovery.
var game: Node
var o: WatchDirector
var checks = 0
var failures: Array = []
func check(ok: bool, id: String):
	checks += 1
	if not ok: failures.append(id)
func _initialize(): call_deferred("run")
func run():
	if "geng-godot-test" not in OS.get_user_data_dir(): quit(2); return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	o = game.opening
	o.set_process(false)
	for i in range(300):
		o.advance(.05)
		if o.load_done: break
		await process_frame
	check(o.load_done,"all authored resources load")
	check(o.resources.size() >= 85,"original and new media present")
	o.title()
	o.new_opening()
	o.advance(20)
	check(o.step == "history" and not game.presentation.visible and o.view.blackness == 1,"history stays black")
	game.is_paused = true
	var paused_age = o.age
	o.advance(10)
	check(o.age == paused_age,"timeline pauses")
	game.is_paused = false
	o.skip()
	o.advance(.4)
	check(o.step == "invitation" and not game.presentation.visible,"skip to halo only")
	o.touch_light()
	check(o.step == "history_touch" and game.presentation.visible,"touch begins art reveal")
	o.advance(2.1)
	check(o.step == "handover" and o.stage == 0,"reveal enters handover")
	o.skip()
	o.advance(.4)
	check(o.step == "handover" and o.stage == 3,"handover skip lands on mandatory trial")
	o.skip()
	check(o.step == "handover" and not o.practice_done,"mandatory trial cannot skip")
	o.advance(1.3)
	game.settings.pure_audio = true
	o.apply_accessibility()
	var trial_key = InputEventKey.new()
	trial_key.pressed = true
	trial_key.physical_keycode = KEY_SPACE
	o.input_event(trial_key)
	check(o.practice_done and o.step == "trial_result","trial requires one drum interaction")
	check(o.sound.effects_played.get("drum_trial",0) >= 2,"audio-only keyboard trial produces the same strike feedback")
	game.settings.pure_audio = false
	o.run = DirectorRules.create("integration")
	o._enter_night()
	o._night()
	o.sound.stop_speech() # This fixture tests listening, after the new memory voice.
	o.advance(17)
	check(o.lesson_pending and o.cue_index == 1 and abs(o.night_elapsed-15)<.1,"N1 waits at first authored cue")
	o.advance(20)
	check(o.cue_index == 1,"N1 pending lesson never overwritten")
	# Progress the story state to N3 without editing any outcome.
	o.run = DirectorRules.resolve(o.run,false).state
	o.run.stone_closed = true # The actual N1 morning choice was to send him home.
	o.run = DirectorRules.resolve(o.run,false).state
	o._enter_night()
	o._night()
	check(not o.dv.directions.town.disabled,"town focus restored in N3")
	game.settings.doze = true
	o.advance(24)
	check(o.drowsy > .99,"idle darkening reaches full doze")
	o._event({"at":24,"sound":"night_heron","gain":-14,"direction":"east"})
	check(o.missed_cue == "night_heron" and o.latest.east.missed,"at most one sleeping cue marked unavailable")
	var count = o.sound.effects_played.get("night_heron",0)
	o.focus_at("east")
	check(o.sound.effects_played.get("night_heron",0) == count,"missed cue cannot be replayed")
	check(o.drowsy == 0 and o.idle == 0,"input wakes immediately")
	o._event({"at":24,"sound":"baby_cry","gain":-12,"direction":"town"})
	o.hover_direction = "town"
	o.moon_target = "town"
	o.dv.moon_button.show()
	o.borrow_moon()
	check(o.run.moon_left == 3 and o.run.moon_lesson,"N3 first moon is free")
	for i in range(3):
		o.dv.moon_button.show()
		o.borrow_moon()
	check(o.run.moon_left == 0,"subsequent moon uses bounded at three")
	o.dv.moon_button.show()
	o.borrow_moon()
	check(o.run.moon_left == 0,"cannot borrow below zero")
	# JSON turns integers into floats; the on-disk boundary normalizes them.
	o.checkpoint("gate")
	var restored = o.load_director_save()
	check(not restored.is_empty() and restored.state.night is int,"JSON checkpoint survives round trip")
	check(restored.state.history.size()==2 and restored.state.moon_left==0,"checkpoint retains choices and scarce resources")
	var saved = FileAccess.get_file_as_string(o.SAVE_FILE)
	WatchStore.atomic_json(o.SAVE_FILE,{"bad":true})
	check(not o.load_director_save().is_empty(),"invalid primary falls back to validated backup")
	WatchStore.atomic_json(o.SAVE_FILE,JSON.parse_string(saved))
	var good = {"reactions":[{"id":"a","text":"今朝锅里还热着，慢慢吃。"},{"id":"b","text":"昨夜那阵海风，听着就冷。"},{"id":"c","text":"灯还亮着，便还能安心。"}]}
	check(DirectorResidents.validate(good,{"a":"甲","b":"乙","c":"丙"}).size()==3,"valid living resident responses")
	check(DirectorResidents.validate(good,{"a":"甲","b":"乙"}).is_empty(),"dead or unknown speaker rejected")
	good.reactions[0].text = "这是AI生成的游戏台词，不能出现。"
	check(DirectorResidents.validate(good,{"a":"甲","b":"乙","c":"丙"}).is_empty(),"out of world generation falls back")
	print(JSON.stringify({"suite":"director-v7-integration","passed":failures.is_empty(),"checks":checks,"failures":failures}))
	game._clear_opening()
	game.presentation.shutdown()
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	# Retire stopped Ogg decoders before destroying the audio server.
	await create_timer(.2).timeout
	quit(0 if failures.is_empty() else 1)
