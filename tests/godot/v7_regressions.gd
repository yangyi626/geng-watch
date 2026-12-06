extends SceneTree
## Exercise the active V7 flow, with isolated saves and actual audio players.
var game: Node
var o: WatchDirector
var checks = 0
var failures: Array = []
func check(ok: bool, label: String):
	checks += 1
	if not ok: failures.append(label)
func key(code: int) -> InputEventKey:
	var event = InputEventKey.new()
	event.pressed = true
	event.physical_keycode = code
	return event
func run_to(n: int) -> Dictionary:
	var state = DirectorRules.create("v7-regression")
	while state.night < n: state = DirectorRules.resolve(state,DirectorRules.threat(state)>0).state
	return state
func night(n = 4):
	o.run = run_to(n)
	game.state = o.run
	o._enter_night()
	o._night()
	o.night_data = o.night_data.duplicate(true)
	o.night_data.cues = []
	o.sound.stop_speech()
	o.ds.stop_tracks(.01)
func _initialize(): call_deferred("run_tests")
func run_tests():
	if "geng-godot-test" not in OS.get_user_data_dir(): quit(2); return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(3.3).timeout
	game.set_process(false)
	o = game.opening
	o.set_process(false)
	night()
	o._event({"sound":"dog_calm","gain":-12,"direction":"town"})
	check(o.ds.incidental[-1].p.bus=="DirectorTown","town event uses its own bus")
	o.ds.track("town-loop","dog_calm",-12,3,"town")
	check(o.ds.tracks["town-loop"].p.bus=="DirectorTown","town loop retains direction")
	o.ds.replay_cue({"sound":"dog_calm"},"town",-12)
	check(o.ds.incidental[-1].p.bus=="DirectorTown","town replay retains direction")
	o.ds.focus_clues("town")
	check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("DirectorTown"))==0,"focus does not attenuate town")
	o.ds.focus_clues("")
	check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("DirectorCenter"))==0,"neutral focus restores sea")
	# Capture the same event on the town bus before/after focusing town.
	var capture = AudioEffectCapture.new()
	var bus = AudioServer.get_bus_index("DirectorTown")
	AudioServer.add_bus_effect(bus,capture)
	o.ds.stop_tracks(.01)
	await create_timer(.15).timeout
	var energies = []
	var tone = AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 44100
	var pcm = PackedByteArray()
	pcm.resize(44100*2)
	for i in range(44100): pcm.encode_s16(i*2,int(10000*sin(TAU*440*i/44100.0)))
	tone.data = pcm
	for focus in ["","town"]:
		for item in o.ds.incidental:
			if is_instance_valid(item.p): item.p.stop()
		capture.clear_buffer()
		o.ds.focus_clues(focus)
		o._event({"sound":"dog_calm","gain":-12,"direction":"town"})
		var player = o.ds.incidental[-1].p
		player.stream = tone
		player.play()
		await create_timer(.4).timeout
		var samples = capture.get_buffer(capture.get_frames_available())
		var energy = 0.0
		var active_frames=0
		for sample in samples:
			# Device scheduling can prepend silence before play(). Compare
			# actual tone frames, retaining sensitivity to a -3 dB bus error.
			if sample.length_squared()>.000000001:
				energy+=sample.length_squared();active_frames+=1
		check(active_frames>1000,"capture contains enough rendered town tone")
		energies.append(energy/maxi(1,active_frames))
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	check(energies[0]>.000001 and energies[1]>energies[0]*.85,"actual town sound remains audible and stable when focused")
	night(3)
	o._event({"sound":"oar_single","gain":-10,"direction":"sea"})
	o.focus_at("sea")
	check(o.dv.moon_button.visible and not o.dv.moon_button.disabled,"keyboard focus exposes usable moon without hover")
	o._event({"sound":"oar_tap","gain":-18,"direction":"west"})
	o.hover_direction = "west"
	o.hover_age = 3.1
	o._update_moon_controls()
	o.hover_direction = ""
	o.hover_age = 0
	o.input_event(key(KEY_Q))
	check(o.ds.focus_direction=="west","moving from hovered direction to moon retains west target")
	check(o.run.moon_lesson and o.run.moon_left==3,"N3 first borrow stays free")
	for i in range(3): o.borrow_moon()
	check(o.run.moon_left==0 and "余0次" in o.dv.tally.text,"moon remaining quota is visible")
	check(o.dv.moon_button.disabled,"moon disables when quota is exhausted")
	o.borrow_moon()
	check(o.run.moon_left==0,"repeated input never spends negative quota")
	night(7)
	var exported = o.export_record()
	check(WatchDirector.valid_record(exported) and exported.state.night==7,"export uses current V7 start-of-night checkpoint")
	var original_save = FileAccess.get_file_as_string(o.SAVE_FILE)
	var invalid = exported.duplicate(true)
	invalid.state.residents[0].id = "unknown"
	check(not o.import_record(invalid),"import rejects invalid resident identity")
	check(original_save==FileAccess.get_file_as_string(o.SAVE_FILE),"invalid import keeps original file")
	var roundtrip = JSON.parse_string(JSON.stringify(exported))
	check(o.import_record(roundtrip) and o.run.night==7,"V7 JSON roundtrip resumes the actual current flow")
	var threshold = {"format":"geng-director","version":7,"state":run_to(9),"gate":"threshold"}
	check(o.import_record(threshold) and o.step=="threshold","threshold backup restores the unresolved choice")
	threshold.state.history.pop_back()
	check(not o.import_record(threshold),"truncated history is rejected")
	var saved_before = FileAccess.get_file_as_string(o.SAVE_FILE)
	o.title()
	check(o.view.menu_actions.get_child(0).text=="继 续","Continue has first position when a save exists")
	o.confirm_new_run()
	check(game.overlay_id=="new-run" and o.step=="title","starting over requires an explicit confirmation")
	game._close_modal()
	check(FileAccess.get_file_as_string(o.SAVE_FILE)==saved_before,"cancelling new run preserves the save")
	night(4)
	o._event({"sound":"oar_single","gain":-10,"direction":"west"})
	var plays = o.sound.effects_played.oar_single
	o.input_event(key(KEY_A))
	check(o.focus_direction=="west" and o.sound.effects_played.oar_single==plays,"focusing listens live without replaying an old event")
	o.input_event(key(KEY_R))
	check(o.sound.effects_played.oar_single==plays+1 and o.view.lower.text.begins_with("回听"),"R explicitly replays with visible replay context")
	o.input_event(key(KEY_0))
	check(o.focus_direction=="" and o.ds.focus_direction=="","0 returns to equal listening")
	o.focus_at("west")
	o.focus_at("west")
	check(o.focus_direction=="","pressing the focused direction again returns to equal listening")
	o.continue_saved()
	game._input(key(KEY_J))
	check(game.overlay_id=="journal","J reaches the V7 journal through host input")
	game._close_modal()
	game._input(key(KEY_L))
	check(game.overlay_id=="resident-diary","L reaches the living resident diary and lantern map")
	game._close_modal()
	game._pause_menu()
	check(game.overlay_id=="pause","active V7 pause uses its own menu")
	check(game.overlay_body.get_child_count()>=8,"pause exposes journal, roster, collection and V7 backups")
	game._close_modal()
	WatchStore.collect("abandoned")
	o.show_collection()
	var collection_titles = game.overlay_body.get_children().filter(func(n): return n is Label).map(func(n): return n.text)
	check("你放下了鼓" in collection_titles,"collection includes the V7-only abandoned ending")
	game._close_modal()
	o.run = run_to(2)
	o._end("refused")
	var pages = o.ending_pages.size()
	for i in range(pages+1):
		o.input_event(key(KEY_SPACE))
		o.advance(.31)
	check(o.ending_done,"refusal ending can advance every read page without waiting 85 seconds")
	o._threshold()
	for i in range(5):
		o.advance_read()
		o.advance(.31)
	check(o.buttons_shown and o.step=="threshold","read advancement reveals threshold choices without selecting one")
	night(1)
	o.advance_read()
	check(o.read_pending.is_empty() and o.step=="night","first-night listening cannot be skipped")
	o._handover(3)
	o.advance_read()
	check(o.read_pending.is_empty() and not o.practice_done,"mandatory drum trial remains a required action")
	o.settings()
	var title_settings = game.overlay_body.get_child_count()
	game._close_modal()
	game._show_settings()
	check(game.overlay_body.get_child_count()==title_settings,"title and pause share the active settings menu")
	var setting_switch = game.overlay_body.get_children().filter(func(n): return n is CheckButton)[0]
	check(setting_switch.get_theme_color("font_color").srgb_to_linear().get_luminance()<.15,"settings switch labels contrast with the paper background")
	o.ds.preview_sea()
	check(o.ds.preview_player.playing and o.ds.preview_player.bus=="OpeningSea","actual sea audition runs on the current sea bus while paused")
	check(o.ds.preview_player.stream.get_length()==o.sound.beds.sea.stream.get_length(),"audition uses the current ocean recording")
	game._close_modal()
	check(not is_instance_valid(o.ds.preview_player),"leaving settings stops the audition")
	game.settings.large_text = false
	o.apply_accessibility()
	var normal_font = o.view.main.get_theme_font_size("font_size")
	game.settings.large_text = true
	game._apply_settings()
	o.view.layout()
	check(o.view.main.get_theme_font_size("font_size")>normal_font,"large text remains enlarged after active view layout")
	game.settings.large_text = false
	game._apply_settings()
	game.settings.low_quality = true
	game._apply_settings()
	check(game.presentation.front.material.get_shader_parameter("low_quality"),"quality setting reaches the currently visible illustration")
	game.settings.low_quality = false
	game._apply_settings()
	o.run = run_to(9)
	o._end("abandoned")
	check(o.ending_pages.size()==3 and o.ending_pages[0]!="你放下了鼓。","abandoned ending retains its authored three-paragraph narrative without heritage tail")
	var seen_ids = []
	var lines = []
	for n in [1,3,4,5,7,9]:
		o.run = run_to(n+1)
		o.run["morning_seen"] = seen_ids
		o.outcome = {"night":n,"threat":0,"lost":[]}
		o.generated_reactions = []
		o.alarm = false
		o.rescue = false
		var reaction = o._resident_reactions()
		check(reaction.is_empty() or reaction[0] not in lines,"offline morning %d never repeats an exhausted vignette"%n)
		lines.append_array(reaction)
		seen_ids = o.run.morning_seen
	o.run = run_to(7)
	for person in o.run.residents:
		if person.id=="lin": person.alive=false;person.lostOn=6
	o.run["morning_seen"] = []
	o.outcome = {"night":6,"threat":1,"lost":[{"id":"lin"}]}
	check(not "林嫂" in " ".join(o._resident_reactions()),"dead residents are never chosen from the fallback pool")
	o.run = run_to(5)
	o.outcome = {"night":4,"alarm":true,"threat":2,"lost":[]}
	o.generated_reactions = []
	o._residents()
	o.age = 1
	o._residents_tick()
	check(o.sound.speaking=="chen_morning4" and o.view.main.text=="","Chen's voice is the only foreground text during morning speech")
	o.sound.stop_speech()
	o.age = 2
	o._residents_tick()
	check(o.view.main.text=="","quiet beat remains after Chen finishes")
	o.morning_voice_queue.clear()
	o.age=2.81
	o._residents_tick()
	check(o.view.main.text!="" and o.resident_elapsed==0,"resident reading begins after the complete 0.8-second quiet beat")
	var focused = o.dv.directions.sea.get_theme_stylebox("focus")
	check(focused is StyleBoxFlat and focused.border_width_bottom>=1,"keyboard focus has a visible border")
	check(o.dv.directions.town.get_theme_color("font_disabled_color").a<.5,"disabled directions remain visibly different")
	night(4)
	game.settings.reduced_motion = true
	o.strike()
	check(o.step=="result" and o.view.flash==0,"reduced motion suppresses the strike's full-screen flash")
	o.age=.03
	o._result_tick()
	check(o.view.flash==0,"result updates do not restore a disabled flash")
	game.settings.reduced_motion = false
	game.settings.mute = false
	game._input(key(KEY_M))
	o.dv.layout()
	check(game.settings.mute and o.dv.mute_label.visible and game.toast.visible,"M gives both persistent mute status and immediate feedback")
	check(not o.dv.mute_label.get_rect().intersects(o.view.top_label.get_rect()),"persistent mute indicator does not overlap the night title")
	game._input(key(KEY_M))
	o.dv.layout()
	check(not o.dv.mute_label.visible,"unmuting removes the persistent status")
	night(3)
	game.settings.doze = false
	night(6)
	o._event({"sound":"well_cry","gain":-14,"direction":"town"})
	o.advance(.05)
	check("救人" in o.view.caption.text and o.view.caption.visible,"audible well speech has its real transcript")
	night(4)
	o.clue_caption_until = -1
	o._event({"sound":"weapons_distant","gain":-14,"direction":"east"})
	o.advance(.05)
	check("金属" in o.view.caption.text and not "敌" in o.view.caption.text,"optional captions describe sound without revealing threat")
	game.settings.sound_captions = false
	o.advance(.05)
	check(not o.view.caption.visible,"sound-description captions can be turned off")
	game.settings.sound_captions = true
	night(4)
	o.strike()
	o.dv.layout()
	check(o.dv.mallet_layer.visible and o.dv.mallet_layer.z_index>o.dv.drum.z_index,"mallet is drawn above the active drum UI")
	game._show_credits()
	var full_notice_visible = game.overlay_body.get_children().filter(func(n): return n is Label and n.text==Engine.get_license_text()).size()>0
	check(not full_notice_visible,"credits summary does not append an entire English engine notice")
	game._show_engine_licenses()
	check(game.overlay_id=="engine-licenses","complete third-party notice remains accessible")
	game._close_modal()
	o.idle = 30
	o._night_tick(0)
	check(o.drowsy==0 and o.ds.drowsy_filter.cutoff_hz==20000,"quiet attentive listening is not penalized in the default mode")
	game.settings.doze = true
	o._night_tick(0)
	var heard_before = o.sound.effects_played.get("night_heron",0)
	o._event({"sound":"night_heron","gain":-10,"direction":"east"})
	check(o.latest.east.missed and o.sound.effects_played.get("night_heron",0)==heard_before,"opt-in doze actually withholds the one missed cue")
	o._event({"sound":"night_heron","gain":-10,"direction":"east"})
	check(o.sound.effects_played.get("night_heron",0)==heard_before+1,"doze never withholds more than one cue per night")
	game.settings.doze = false
	print(JSON.stringify({"suite":"V7 verified-defect regressions","checks":checks,"passed":failures.is_empty(),"failures":failures,"town_energy":energies}))
	if not failures.is_empty(): await game._quit(); quit(1)
	else: await game._quit()
