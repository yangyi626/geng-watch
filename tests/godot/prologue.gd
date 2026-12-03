extends SceneTree
## The opening is a playable memory; it never resolves or replaces a live watch.

var game: Node
var checks = 0
var failed = false

func _initialize(): call_deferred("run")

func require(value: bool, why: String):
	checks += 1
	if not value: failed = true; printerr("PROLOGUE FAIL: " + why)

func frames():
	for i in range(3): await process_frame

func key(code: Key):
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	game._input(event)
	await frames()

func dialogue_passes():
	game.audio.narration.stop()
	game.prologue._tick(game.prologue.wait_time + 1)
	await frames()

func run():
	if not "geng-godot-test" in OS.get_user_data_dir(): quit(2); return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames()
	game.set_process(false)
	game.world.set_process(false)
	game.cached_save = {}
	game.settings.tutorial_seen = true
	game._menu_start()
	game.prologue.set_process(false)
	require(game.phase == "prologue" and not paused, "new game begins in the world even after old tutorial was seen")
	require(not game.hud.visible and not is_instance_valid(game.overlay), "no sound catalogue or night statistics overlays the story")
	require(game.world.prologue_person.visible and game.audio.narration.playing, "Chen Bo and his spoken dialogue are present")
	require(game.audio.beds[0].playing, "the sea is already sounding without a preview click")
	game.prologue.last_tick = Time.get_ticks_msec() - 1200
	game.prologue._process(.001)
	require(game.prologue.stage_time >= 1.2, "dialogue follows listening time instead of slowing with render delta")
	var clock_before = game.prologue.stage_time
	game.prologue.last_tick = Time.get_ticks_msec() - 100000
	game.prologue._notification(Node.NOTIFICATION_UNPAUSED)
	game.prologue._process(.001)
	require(game.prologue.stage_time - clock_before < .1, "resuming excludes the paused wall time")
	await dialogue_passes()
	require(game.prologue.stage == 1 and not game.audio.voices.is_empty(), "waves and birds enter the scene naturally")
	await dialogue_passes()
	require(game.prologue.stage == 1, "scene waits for the player to look rather than mark a clip as heard")
	await key(KEY_A)
	game.prologue._tick(1)
	require(game.prologue.stage == 1, "looking away does not satisfy looking toward the sea")
	await key(KEY_W)
	game.prologue._tick(1)
	require(game.prologue.stage == 2 and game.world.focus_direction == "sea", "looking at the sea continues the story")
	require(game.audio.voices.any(func(v): return v.node.position == WatchAudio.POSITIONS.west), "oar sound comes from west before choosing it")
	await dialogue_passes()
	await key(KEY_A)
	game.prologue._tick(1)
	require(game.prologue.stage == 3 and game.world.focus_direction == "drum", "following western sound brings the player to the drum")
	await dialogue_passes()
	await key(KEY_SPACE)
	require(game.prologue.acted and not game.alarm, "a gentle opening tap does not consume a night alarm")
	game.prologue._tick(1)
	require(game.prologue.stage == 4 and game.world.prologue_leaving, "Chen Bo departs after the shared moment")
	await dialogue_passes()
	require(game.phase == "night" and game.state.night == 1 and game.state.trust == 70 and WatchRules.alive(game.state).size() == 20, "opening transitions into an intact first watch")
	require(not game.world.prologue_person.visible and not is_instance_valid(game.prologue), "opening actor and UI end cleanly")
	var original = JSON.stringify(game.state)
	var clock = game.elapsed
	game._pause_menu()
	game._school(false)
	game.prologue.set_process(false)
	await key(KEY_ESCAPE)
	var before = game.prologue.stage_time
	await frames()
	require(paused and game.prologue.stage_time == before and game.audio.narration.stream_paused, "pause stops story and dialogue")
	await key(KEY_ESCAPE)
	require(not paused, "story can resume")
	await key(KEY_ENTER)
	require(game.phase == "night" and game.elapsed == clock and JSON.stringify(game.state) == original, "returning from a memory preserves watch, trust and residents")
	game._school(true)
	var opening = game.prologue
	game._show_menu()
	await frames()
	require(game.phase == "menu" and not is_instance_valid(game.prologue), "return to title cancels the opening instead of starting a run later")
	print(JSON.stringify({"suite":"story opening", "checks":checks, "passed":not failed}))
	if failed: game.audio.shutdown(); quit(1)
	else: await game._quit()
