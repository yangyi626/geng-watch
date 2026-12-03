extends SceneTree
## Real-time playback, pause/resume, narrative accuracy and progressive focus.

var game: Node
var checks = 0
var failed = false
var capture_dir = ""

func _initialize():
	call_deferred("run")
	create_timer(65).timeout.connect(func(): printerr("MEDIA FAIL: timeout"); quit(1))

func require(value: bool, message: String):
	checks += 1
	if not value:
		failed = true
		printerr("MEDIA FAIL: " + message)

func frames(count = 3):
	for i in range(count): await process_frame

func capture(name: String):
	if capture_dir.is_empty(): return
	await frames(3)
	await RenderingServer.frame_post_draw
	require(root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png")) == OK, "capture " + name)

func answered(state: Dictionary) -> Dictionary:
	if not WatchRules.has_pending_choice(state): return state
	return WatchRules.morning_choice(state, WatchRules.story().STONE_EVENTS[str(int(state.history[-1].night))].advanceChoice).state

func prior_to(n: int, mask: int, version: int = 2) -> Dictionary:
	var state = WatchRules.create_run("media-live", version)
	for i in range(n - 1):
		state = answered(WatchRules.resolve(state, bool(mask & (1 << i))).state)
	return state

func run():
	if not "geng-godot-test" in OS.get_user_data_dir(): quit(2); return
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--capture-dir" and i + 1 < args.size(): capture_dir = args[i + 1]
	if not capture_dir.is_empty(): DirAccess.make_dir_recursive_absolute(capture_dir)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames(5)
	require(game.audio.streams.has("oar_group") and game.audio.streams.has("first_watch_voice"), "generated effects and Mandarin narration load")
	# A restored human cue should finish its remaining phrase, not restart it.
	var length = game.audio.streams.voice.get_length()
	game.audio.cue({"kind":"voice", "sample":"voice", "direction":"west", "intensity":.5, "duration":20.0, "offset":length-.4})
	await create_timer(1.0).timeout
	require(game.audio.voices.is_empty(), "restored human voice ends without repeating")
	game._start_run("media-live")
	game.elapsed = game.ndata.duration
	game._begin_long()
	game._resolve_night()
	await create_timer(1.1).timeout
	require(game.cinema_video.is_playing() and game.cinema_video.get_stream_position() > .3, "quiet movie actually advances")
	require(game.audio.narration.playing and "今晚平安" in game.audio.narration_text, "first-night teaching narration actually plays")
	await capture("01-quiet-film")
	var before = game.cinema_video.get_stream_position()
	var clock = game.phase_time
	game._pause_menu()
	await create_timer(.45).timeout
	require(absf(game.cinema_video.get_stream_position()-before) < .08 and game.phase_time == clock, "pause freezes movie and narrative clock")
	game._close_modal()
	await create_timer(13).timeout
	require(not game.cinema_video.visible and game.cinema_video.stream == null, "finished movie releases decoder and returns to native dawn")
	require(game.phase == "dawn" and WatchRules.has_pending_choice(game.state), "automatic reactions preserve meaningful inheritance choice")
	game.settings.large_text = true
	game._apply_settings()
	await frames(4)
	for button in game.cinema_choices.get_children():
		require(button.get_global_rect().end.y <= root.get_visible_rect().size.y, "large-text choice stays inside viewport")
	await capture("02-large-inheritance")
	game.settings.large_text = false
	game._apply_settings()
	game.state = prior_to(4, 2)
	game._begin_night()
	var dog = game.ndata.clues.filter(func(c): return c.kind == "dog")[0]
	var boat = game.ndata.clues.filter(func(c): return c.kind == "oar")[0]
	game.elapsed = maxf(dog.at, boat.at)+.05
	game._set_focus(dog.direction)
	game._process(.9)
	require(game.observations.get(dog.id,false) and not game.observations.get(boat.id,false), "fourth-night focus clarifies one simultaneous source")
	game._set_focus(boat.direction)
	game._process(.9)
	require(game.observations.get(boat.id,false), "changing direction clarifies the competing source")
	await capture("03-night-four")
	var old = WatchRules.create_run("legacy-present", 1)
	for i in range(7): old = answered(WatchRules.resolve(old, i in [3,5,6]).state)
	require(old.history[-1].saved.size() < 20 and not "每一扇门里的人，都还在" in game._visible_account_body(old.history[-1]), "legacy presentation respects real prior casualties")
	game.state = prior_to(9, 149)
	game._begin_night()
	game.elapsed = game.ndata.duration
	game._begin_long()
	game._resolve_night()
	await create_timer(1.1).timeout
	require(game.report.outcome == "breach" and game.cinema_video.is_playing(), "actual failed route plays breach movie")
	require(game.report.lost.size() > 0 and game.audio.narration.playing, "loss names and narration follow resolved state")
	await capture("04-breach-film")
	await create_timer(13).timeout
	require(not game.cinema_video.visible, "breach movie also returns to native scene")
	game._persist()
	require(WatchStore.validate_session(WatchStore.load_run()), "actual finale media progress remains resumable")
	await capture("05-breach-names")
	print(JSON.stringify({"suite":"media playback", "checks":checks, "passed":not failed}))
	if failed:
		game.audio.shutdown()
		game.cinema_video.stop()
		await create_timer(.25).timeout
		quit(1)
	else: await game._quit()
