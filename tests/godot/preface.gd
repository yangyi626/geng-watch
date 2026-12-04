extends SceneTree
## Exercise the actual new-game entry, presentation clock, audio and cancellation.

var game: Node
var checks = 0
var failed = false
var capture_dir = ""

func _initialize():
	call_deferred("run")
	create_timer(60).timeout.connect(func(): printerr("PREFACE FAIL: timeout"); quit(1))

func require(value: bool, why: String):
	checks += 1
	if not value: failed = true; printerr("PREFACE FAIL: " + why)

func frames():
	for i in range(3): await process_frame

func advance_to(at: float):
	game.preface._advance(at - game.preface.elapsed)

func key(code: Key):
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	game._input(event)

func click(point: Vector2, touch = false):
	var event: InputEvent
	if touch:
		event = InputEventScreenTouch.new()
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = true
	game._input(event)

func capture(name: String):
	if capture_dir.is_empty(): return
	await frames()
	if is_instance_valid(game.prologue): game.prologue._layout()
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	require(image.save_png(capture_dir.path_join(name + ".png")) == OK, "capture " + name)
	if name == "00-silence":
		var light = image.get_pixel(image.get_width()/2, image.get_height()/2)
		require(light.r < 0.005 and light.g < 0.005 and light.b < 0.005, "first frame is black in the rendered game")

func run():
	if not "geng-godot-test" in OS.get_user_data_dir(): quit(2); return
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--capture-dir" and i + 1 < args.size(): capture_dir = args[i + 1]
	if not capture_dir.is_empty(): DirAccess.make_dir_recursive_absolute(capture_dir)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames()
	# Retained 2.4 behavior is exercised explicitly;2.5 has a separate entry suite.
	game._clear_opening()
	game.set_process(false)
	game.cached_save = {}
	game._menu_start()
	game.preface.set_process(false)
	require(game.phase == "preface" and not paused, "new game enters the preface")
	require(game.state.is_empty() and not is_instance_valid(game.prologue), "history waits until the player is ready")
	require(not game.presentation.visible and not game.grade.visible and root.disable_3d, "covered art and 3D rendering stop during the black sequence")
	require(not game.audio.beds[0].playing and not game.audio.beds[1].playing and not game.audio.music.playing and not game.audio.narration.playing, "menu audio and narration stop for absolute silence")
	await capture("00-silence")
	key(KEY_ENTER)
	key(KEY_SPACE)
	click(root.get_visible_rect().size * 0.5, true)
	require(game.preface.touch_age < 0, "early keyboard and touch input cannot skip the background")
	advance_to(1.99)
	require(not game.preface.sea.playing and not game.preface.drum.playing and not game.preface.wind.playing and not game.preface.chime.playing, "first two seconds are entirely silent")
	advance_to(2.1)
	require(game.preface.sea.playing and game.preface.sea.volume_db < -50, "distant sea begins softly in the third second")
	advance_to(6)
	require(game.preface.heading.text == "明 · 洪武二十年" and game.preface.heading.modulate.a == 1, "first date appears after its three-second fade")
	await capture("01-era")
	advance_to(12)
	require(game.preface.heading.text == "东南沿海，倭患方烈" and game.preface.heading.modulate.a == 0, "second card starts from black")
	advance_to(12.7)
	require(game.preface.wind_active and game.preface.wind.position.x < root.get_visible_rect().size.x/2.0, "brief wind starts at the left")
	advance_to(13.0)
	require(game.preface.wind.position.x > root.get_visible_rect().size.x/2.0, "wind crosses to the right")
	advance_to(13.11)
	require(not game.preface.wind.playing, "wind lasts only half a second")
	advance_to(15)
	require(game.preface.heading.modulate.a == 1, "threat card holds without extra effects")
	await capture("02-threat")
	advance_to(25)
	require("守夜的，只剩一个人。" in game.preface.heading.text and game.preface.heading.modulate.a == 1, "two-line role context is visible")
	await capture("03-outpost")
	advance_to(33)
	require(game.preface.heading.modulate.a == 0 and game.preface.sea.volume_db > -22, "card fades as sea rises")
	advance_to(38)
	require(game.preface.role_first.modulate.a == 1 and game.preface.role_second.modulate.a == 0, "second role line starts three seconds after the first")
	advance_to(41.1)
	require(game.preface.drum.playing and is_equal_approx(game.preface.drum.volume_db, -10), "restrained background drum plays at the role handover")
	await capture("04-role")
	advance_to(45)
	require(not game.preface.drum.playing and is_equal_approx(game.preface.sea.volume_db, -16), "drum settles and sea returns to a low bed")
	advance_to(55)
	require(game.preface.role_first.modulate.a == 0 and game.preface.role_second.modulate.a == 0 and game.preface.hint.modulate.a == 0, "text clears before the halo appears")
	advance_to(56.5)
	await capture("05-light")
	click(Vector2(12, 12))
	require(game.preface.touch_age < 0, "clicking away from the light does not begin the watch")
	advance_to(62.99)
	require(game.preface.chime_count == 0, "reminder waits eight seconds")
	advance_to(63.01)
	require(game.preface.chime_count == 1 and game.preface.chime.playing, "first gentle reminder sounds after eight seconds")
	advance_to(63.22)
	require(not game.preface.chime.playing, "reminder is limited to 0.2 seconds")
	advance_to(74.01)
	require(game.preface.chime_count == 2, "reminder repeats after eleven seconds")
	key(KEY_ESCAPE)
	var at = game.preface.elapsed
	game.preface._advance(20)
	require(paused and game.preface.elapsed == at and game.preface.sea.stream_paused, "pause freezes both clock and audio")
	key(KEY_ESCAPE)
	require(not paused and not game.preface.sea.stream_paused, "preface resumes in place")
	game.settings.reduced_motion = true
	game.preface._render()
	require(game.preface.canvas.material.get_shader_parameter("reduced_motion"), "reduced-motion setting reaches the halo")
	game.settings.reduced_motion = false
	click(root.get_visible_rect().size * 0.5, true)
	require(game.preface.touch_age == 0 and not game.preface.chime.playing, "touch starts the transition and clears the reminder")
	game.preface._advance(0.11)
	require(game.preface.drum.playing and game.preface.drum.volume_db == -8, "full drum follows the touch by 0.1 seconds")
	game.preface._advance(0.11)
	require(game.preface.hint.modulate.a == 0, "start hint disappears within 0.2 seconds")
	game.preface._advance(0.90)
	require(game.phase == "preface" and game.world.mode == "prologue" and not game.audio.narration.playing, "lamp space emerges before Chen Bo speaks")
	require(game.presentation.visible and game.grade.visible and not root.disable_3d, "warm reveal restores the original scene rendering")
	await capture("06-warm-reveal")
	game.preface._advance(0.9)
	game.prologue.set_process(false)
	require(game.phase == "prologue" and game.prologue.stage == 0 and not game.audio.narration.playing, "two-second transition enters the quiet lamp close-up")
	require(not is_instance_valid(game.preface) and game.audio.beds[0].playing, "preface audio is cleaned up as normal sea resumes")
	game.prologue._tick(8)
	require(game.audio.narration.playing, "Chen Bo speaks after the establishing lamp shot")
	await capture("07-chen-bo")
	key(KEY_ENTER)
	require(game.phase == "night" and game.state.night == 1 and game.state.trust == 70 and WatchRules.alive(game.state).size() == 20 and not game.alarm, "preface drum does not affect the first night's trust, people or alarm")
	var saved = FileAccess.get_file_as_string(WatchStore.SAVE)
	game._begin_preface()
	game.preface.set_process(false)
	advance_to(56)
	key(KEY_ENTER)
	game.preface._advance(0.3)
	game._show_menu()
	await frames()
	require(game.phase == "opening" and not is_instance_valid(game.preface) and not is_instance_valid(game.prologue), "cancelled transition cannot start a watch later")
	require(FileAccess.get_file_as_string(WatchStore.SAVE) == saved, "cancelling a new opening leaves the prior save intact")
	require(is_instance_valid(game.opening), "returning to title hands audio ownership to the new opening")
	print(JSON.stringify({"suite":"black-screen preface", "checks":checks, "passed":not failed}))
	if failed: game.audio.shutdown(); quit(1)
	else: await game._quit()
