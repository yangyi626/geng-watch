extends SceneTree
## Exercises the native controller, controls, audio lifecycle and real save/restore.
## Run with a disposable XDG_DATA_HOME whose path contains "geng-godot-test".

var game: Node
var checks = 0
var failed = false
var capture_dir = ""
var screenshots: Array[String] = []

func _initialize():
	call_deferred("run")
	create_timer(90).timeout.connect(func():
		printerr("INTEGRATION FAIL: watchdog timeout")
		quit(1))

func require(condition: bool, message: String):
	checks += 1
	if not condition:
		failed = true
		printerr("INTEGRATION FAIL: " + message)

func frames(count = 3):
	for i in count: await process_frame

func capture(name: String):
	if capture_dir.is_empty(): return
	await frames(4)
	await RenderingServer.frame_post_draw
	var path = capture_dir.path_join(name + ".png")
	require(root.get_texture().get_image().save_png(path) == OK, "save screenshot " + name)
	screenshots.append(path)

func button_with_text(parent: Node, text_value: String) -> Button:
	if parent is Button and text_value in parent.text: return parent
	for child in parent.get_children():
		var found = button_with_text(child, text_value)
		if found != null: return found
	return null

func press(code: Key):
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func advance(seconds: float):
	var remaining = seconds
	while remaining > 0:
		var step = minf(.1, remaining)
		game._process(step)
		if not paused: game.world._process(step)
		remaining -= step

func roundtrip(label_value: String):
	game._persist()
	var saved = WatchStore.load_run()
	require(not saved.is_empty(), label_value + " saved with valid envelope")
	if saved.is_empty(): return
	var old_state = game.state.duplicate(true)
	var old_session = game._session().duplicate(true)
	game._show_menu()
	game._restore(saved)
	# JSON numbers reload as floats in Godot; normalize before comparing.
	require(JSON.parse_string(JSON.stringify(game.state)) == JSON.parse_string(JSON.stringify(old_state)), label_value + " restores state")
	require(JSON.parse_string(JSON.stringify(game._session())) == JSON.parse_string(JSON.stringify(old_session)), label_value + " restores listening progress")

func run():
	if not "geng-godot-test" in OS.get_user_data_dir():
		printerr("Use an isolated XDG_DATA_HOME containing geng-godot-test.")
		quit(2)
		return
	# Repeated runs must start clean, within the guarded test directory only.
	for path in [WatchStore.SAVE, WatchStore.SETTINGS, WatchStore.COLLECTION]:
		for suffix in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(path + suffix)
	var args = OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--capture-dir" and i + 1 < args.size(): capture_dir = args[i + 1]
	if not capture_dir.is_empty(): DirAccess.make_dir_recursive_absolute(capture_dir)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames(5)
	game.set_process(false)
	game.world.set_process(false)
	require(game.phase == "menu", "starts at title")
	await capture("01-title")
	button_with_text(game.menu, "登 上").pressed.emit()
	require(game.phase == "preface" and not paused, "first play starts with the historical preface")
	game.preface.set_process(false)
	game.preface._advance(55)
	game.preface.activate()
	game.preface._advance(2)
	game.prologue._tick(8)
	require(game.phase == "prologue" and not paused and not is_instance_valid(game.overlay), "first play enters Chen Bo's story on the tower")
	require(game.audio.narration.playing and game.world.mode == "prologue", "opening dialogue and world run together without preview menu")
	await capture("02-prologue")
	game.prologue.finish()
	await frames()
	require(game.phase == "night" and not paused, "opening leads directly into first watch")
	require(not game.audio.narration.playing, "opening speech ends when the first watch starts")
	# A known test seed makes assertions deterministic; test knowledge of threats
	# is not evidence that a human can distinguish all the clues.
	game._start_run("native-integration")
	game.audio._process(1.0)
	var listening_bus = AudioServer.get_bus_index("Clue_sea")
	var neutral_hz = game.audio.filters.sea.cutoff_hz
	var neutral_db = AudioServer.get_bus_volume_db(listening_bus)
	await press(KEY_1)
	require(game.focus == "", "first night ignores directions not yet introduced")
	await press(KEY_2)
	require(game.focus == "sea", "physical direction key reaches controller")
	game.audio._process(1.0)
	require(game.audio.filters.sea.cutoff_hz > neutral_hz and AudioServer.get_bus_volume_db(listening_bus) > neutral_db, "focus makes target clearer and louder than neutral")
	require(game.audio.filters.west.cutoff_hz < neutral_hz and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Clue_west")) < neutral_db, "focus muffles and lowers competing source")
	await press(KEY_2)
	require(game.focus == "", "second press returns to neutral")
	game.audio._process(1.0)
	require(absf(game.audio.filters.sea.cutoff_hz - neutral_hz) < 10 and absf(AudioServer.get_bus_volume_db(listening_bus) - neutral_db) < .1, "leaving focus restores neutral hearing")
	var clue = game.ndata.clues[0]
	game.elapsed = clue.at
	game._set_focus(clue.direction)
	advance(.9)
	require(game.observations.get(clue.id, false), "focused listening unlocks clear caption")
	require(not game.audio.voices.is_empty(), "audible clue creates positional audio")
	await capture("03-listening")
	roundtrip("active clue")
	await press(KEY_ESCAPE)
	require(paused and game.is_paused, "escape pauses game")
	var clock = game.elapsed
	var world_clock = game.world.time
	advance(2)
	await frames(5)
	require(game.elapsed == clock and game.world.time == world_clock, "pause freezes game and world")
	game._school(false)
	require(game.phase == "prologue" and not paused, "paused watch can revisit Chen Bo's memory")
	game.prologue.finish()
	await frames()
	require(game.phase == "night" and not paused and game.elapsed == clock, "leaving memory restores the exact watch clock")
	game._show_settings()
	game.settings.large_text = true
	game.settings.reduced_motion = true
	game.settings.low_quality = true
	game._apply_settings()
	await capture("04-large-text-settings")
	game._close_modal()
	require(game.world.reduced_motion and game.world.low_quality, "accessibility settings reach world")
	require(is_equal_approx(root.scaling_3d_scale, 0.7), "lightweight mode scales the 3D buffer")
	game.settings.large_text = false
	game.settings.reduced_motion = false
	game.settings.low_quality = false
	game._apply_settings()
	require(is_equal_approx(root.scaling_3d_scale, 1.0), "full quality restores native 3D resolution")
	await press(KEY_SPACE)
	require(game.phase == "long" and game.black.visible and game.alarm, "space strikes once and blacks world")
	require(game.audio.voices.is_empty(), "blackout stops clue voices")
	await capture("05-blackout")
	roundtrip("long night")
	advance(8.1)
	require(game.phase == "dawn" and not game.black.visible, "long night resolves into dawn")
	roundtrip("dawn")
	await capture("06-dawn-report")
	advance(7)
	await capture("07-dawn-village")
	# Night one has an actual inheritance choice; it must wait for an answer.
	advance(20.1)
	require(game.phase == "dawn" and WatchRules.has_pending_choice(game.state), "first inheritance waits for player")
	game._choose_morning(WatchRules.story().STONE_EVENTS["1"].advanceChoice)
	advance(8.1)
	require(game.phase == "night" and game.state.night == 2, "inheritance response resumes night two")
	# Night two is passive and advances automatically, without acknowledging text.
	advance(game.ndata.duration + .1)
	advance(8.1)
	require(game.phase == "dawn" and not WatchRules.has_pending_choice(game.state), "second dawn has no required choice")
	advance(27.1)
	require(game.phase == "night" and game.state.night == 3, "passive morning automatically begins next night")
	# The complete ideal route preserves each meaningful inheritance choice.
	game._start_run("native-integration")
	var nights = 0
	var choices = 0
	while game.phase != "ending" and nights < 9:
		require(game.phase == "night", "each new night enters listening")
		if game.ndata.threat > 0: game._strike()
		else: advance(game.ndata.duration + .1)
		advance(8.1)
		require(game.phase == "dawn", "night resolves into cinematic")
		advance(28)
		if WatchRules.has_pending_choice(game.state):
			require(game.phase == "dawn" and not game.cinema_continue.visible, "inheritance pauses for actual decision")
			roundtrip("pending inheritance")
			var choice = WatchRules.story().STONE_EVENTS[str(int(game.report.night))].advanceChoice
			var choice_button = button_with_text(game.cinema_choices, game.report.morning.choices.filter(func(c): return c.id == choice)[0].label)
			require(choice_button != null, "meaningful choice is a usable button")
			if choice_button != null: choice_button.pressed.emit()
			choices += 1
			advance(8.1)
		nights += 1
	require(game.phase == "ending" and nights == 9 and choices == 3, "nine nights and three inheritance decisions finish")
	require(WatchRules.ending(game.state).id == "legacy", "complete native route reaches inheritance ending")
	require(WatchRules.alive(game.state).size() == 20, "ideal decisions keep all residents")
	roundtrip("ending")
	await frames()
	await capture("08-inheritance-ending")
	# A damaged current file must recover from its last valid local backup.
	game._persist()
	var damaged = FileAccess.open(WatchStore.SAVE, FileAccess.WRITE)
	damaged.store_string("{broken")
	damaged.close()
	require(not WatchStore.load_run().is_empty(), "damaged primary falls back to backup")
	game._persist()
	print(JSON.stringify({"suite": "native integration", "checks": checks, "nights": nights,
		"meaningful_choices": choices, "screenshots": screenshots, "passed": not failed}))
	game.queue_free()
	await frames(4)
	# The audio mix thread releases stopped Ogg decoders asynchronously.
	await create_timer(.25).timeout
	quit(1 if failed else 0)
