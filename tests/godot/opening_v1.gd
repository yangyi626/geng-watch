extends SceneTree
## Full new-spec behavior: loading, optional refusal, mandatory practice and both first mornings.

var game: Node
var checks = 0
var failed = false
var shots = ""

func _initialize():
	call_deferred("run")
	create_timer(100).timeout.connect(func(): printerr("OPENING FAIL: timeout"); quit(1))

func require(value: bool, message: String):
	checks += 1
	if not value: failed = true; printerr("OPENING FAIL: "+message)

func frames(n = 3):
	for i in range(n): await process_frame

func key(code: Key):
	var e = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	game._input(e)

func picture(name: String):
	if shots.is_empty(): return
	await frames()
	game.opening.view.layout()
	await RenderingServer.frame_post_draw
	require(root.get_texture().get_image().save_png(shots.path_join(name+".png")) == OK,"capture "+name)

func finish_voice():
	game.opening.sound.stop_speech()

func until_step(id: String, max_seconds = 150.0):
	var o = game.opening
	var elapsed = 0.0
	while o.step != id and elapsed < max_seconds:
		o.advance(.1)
		elapsed += .1
	require(o.step == id,"reaches "+id)

func decision():
	var o = game.opening
	o.new_opening()
	o.skip()
	o.advance(.35)
	o.skip()
	finish_voice()
	key(KEY_ENTER)
	until_step("choice",20)
	o.advance(8.1)
	require(o.step == "choice","mandatory practice leads to the handover question")

func report_path(alarm: bool):
	var o = game.opening
	o.title()
	decision()
	o.accept_watch()
	o.advance(3.7)
	require(o.step == "intro" and game.state.version == 3 and game.state.night == 1,"accept creates a new opening-v1 run")
	await picture("05-first-night-entry")
	o.advance(15.1)
	require(o.step == "listen" and o.view.remaining <= 90 and o.sound.place == "tower","Chen Bo stays for the first watch")
	require(game.presentation.current == "tower_night" and game.presentation.visible and root.disable_3d,"first watch uses the shared illustrated tower")
	require(o.view.skip.visible == false,"listening has no skip button")
	o.skip()
	require(o.step == "listen","Space cannot skip teaching")
	for index in range(4):
		require(o.lesson == index and o.lesson_state == "answer","teach each cue in sequence")
		var remaining = o.view.remaining
		o.advance(30)
		o.replay_cue()
		require(o.lesson == index and o.view.remaining == remaining,"listening again never consumes the decision window")
		o.strike()
		require(o.step == "listen" and o.view.drum_button.disabled,"alarm stays locked in the lesson")
		o.confirm_cue()
		for i in range(300):
			o.advance(.1)
			if o.lesson_state != "explaining": break
	require(o.lesson_state == "decision" and not o.view.drum_button.disabled,"the final choice unlocks the painted drum")
	await picture("06-companion-night")
	if alarm:
		o.strike()
		require(o.step == "long" and o.alarm,"formal strike starts the long night")
		o.advance(2)
		require(o.view.main.visible and o.view.main.text == WatchPresentation.WAIT_TEXT and game.presentation.visible and game.presentation.lamp_wait > 0,"the lamp and automatic-dawn message remain on screen")
		until_step("morning",3.2)
	else:
		until_step("dawnrise",70)
		require(o.step == "dawnrise","silence reaches the ten-second natural dawn")
		until_step("morning",11)
	require(o.step == "morning" and game.state.night == 2,"first night resolves once into morning")
	require(game.presentation.visible and game.presentation.current == "village_dawn","first morning uses the painted village")
	require(game.state.trust == (67 if alarm else 72),"new-spec first-night trust")
	require(WatchRules.alive(game.state).size() == 20,"teaching night preserves all twenty people")
	require(WatchRules.validate_state(game.state),"new rules replay and validate")
	await picture("07-painted-dawn")
	until_step("report",6)
	require(o.step == "report","five-second village shot leads to the ledger")
	await picture("08-first-report-"+("alarm" if alarm else "quiet"))
	o.advance(12)
	require(o.step == "stone","stone appears after the ledger")
	await picture("09-stone-choice")
	o.stone_choice("send-home" if alarm else "teach")
	require(game.state.stoneProgress == (0 if alarm else 1),"stone invitation advances only the offered chain")
	require(game.state.stoneClosed == alarm,"sending Stone home closes this run's chain")
	require(o.step == "departure" and o.sound.speaking == "chen_morning1_leave","Chen Bo leaves only after the morning event")
	o.advance(8.1)
	require(o.step == "gate2" and not o.view.actions.visible,"second-night entrance waits before offering entry")
	require(o.world.shot == "gate2" and game.presentation.current == "tower_night","the gate frames the empty illustrated tower")
	await picture("10-next-night")
	o.finish_to_night()
	require(o.step == "gate2","early entry cannot skip the entrance title")
	o.advance(2.1)
	require(WatchStore.validate_session(WatchStore.load_run()),"new opening checkpoints can be loaded")
	if not alarm:
		o.finish_to_night()
		await frames()
		require(game.phase == "night" and game.state.night == 2,"explicit entry begins the second night")
		require(game.presentation.current == "tower_night" and game.presentation.visible and game.presentation.dawn_light == 0,"the later watch inherits the tower at night")

func run():
	if not "geng-godot-test" in OS.get_user_data_dir(): quit(2); return
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--capture-dir" and i+1 < args.size(): shots = args[i+1]
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in range(500):
		if game.opening.load_done: break
		await process_frame
	game.set_process(false)
	game.opening.set_process(false)
	game.opening.advance(3.1)
	var o = game.opening
	require(o.load_done and o.step == "title","real resource loading ends on the new black title")
	require(o.resources.has("heartbeat") and o.resources.has("tower_beam") and o.resources.has("music_morning_peace"),"all opening recordings are loaded")
	await picture("01-new-title")
	key(KEY_SPACE)
	require(o.step == "title","title itself is not skippable")
	o.new_opening()
	o.advance(6)
	require(o.view.main.text.contains("洪"),"new vertical era card")
	await picture("02-era")
	o.advance(43)
	require(o.view.halo,"halo begins during the final information card")
	await picture("03-history-halo")
	o.touch_light()
	o.advance(1.1)
	require(o.step == "handover" and game.presentation.visible and root.disable_3d,"touch reveals the illustrated tower")
	o.advance(8.2)
	require(o.sound.speaking == "chen_01_lamp","new exact lamp line begins at eight seconds")
	await picture("04-illustrated-tower")
	o.advance(20)
	require(o.stage == 1 and o.view.actions.visible,"sea lesson waits for confirmation")
	o.replay_handover()
	o.confirm_handover()
	o.advance(2)
	require(o.stage == 2,"the final sentence leads into the harbor")
	require(o.world.shot == "oar" and game.presentation.current == "harbor_dusk","the single oar is heard in the painted western harbor")
	key(KEY_SPACE)
	o.advance(.35)
	require(o.stage == 3 and not o.practice_done,"skipping lands at the mallet without granting practice")
	require(game.presentation.current == "tower_night","mallet returns to the tower")
	game.settings.pure_audio = true
	o.apply_accessibility()
	require(not o.world.visible and not game.presentation.visible and o.view.drum_button.visible,"pure audio hides both layers but keeps the trial playable")
	game.settings.pure_audio = false
	o.apply_accessibility()
	o.view.layout()
	var point = game.presentation.target_position("drum")
	require(root.get_visible_rect().has_point(point) and o.view.drum_button.get_global_rect().has_point(point),"trial hit area stays on screen and follows the painted drum")
	await picture("04b-trial-strike")
	key(KEY_SPACE)
	require(o.step == "handover" and not o.practice_done,"repeated skip cannot bypass the trial strike")
	var motion = InputEventMouseMotion.new()
	point = o.view.drum_button.get_global_rect().get_center()
	motion.position = point
	root.push_input(motion,true)
	for down in [true,false]:
		var click = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.pressed = down
		root.push_input(click,true)
	require(o.practice_done,"clicking the painted drum completes the trial")
	finish_voice()
	until_step("choice",20)
	o.advance(8.1)
	o.refuse_watch()
	require(o.step == "refuse" and game.settings.refused_first,"refusal is persisted as its own ending")
	o.advance(24.1)
	require(o.refusal_done and o.view.main.text == "那人不会是你。","refusal reaches its last independent line")
	key(KEY_SPACE)
	require(o.step == "title","refusal returns only when the player asks")
	o.new_opening()
	game._pause_menu()
	var before = o.age
	o.advance(3)
	require(o.age == before and paused,"pause freezes opening clock")
	game._close_modal()
	game.settings.pure_audio = true
	o.apply_accessibility()
	require(not o.world.visible,"pure listening removes scene imagery")
	game.settings.pure_audio = false
	await report_path(true)
	await report_path(false)
	var run = game.state.duplicate(true)
	require(WatchRules.validate_state(run),"second-night save after the new first night validates")
	for v in [1,2]:
		var legacy = WatchRules.create_run("opening-compat",v)
		legacy = WatchRules.resolve(legacy,false).state
		require(WatchRules.validate_state(legacy),"old rules version%d remains loadable" % v)
	print(JSON.stringify({"suite":"opening execution v1","checks":checks,"passed":not failed}))
	if failed: game.audio.shutdown(); quit(1)
	else: await game._quit()
