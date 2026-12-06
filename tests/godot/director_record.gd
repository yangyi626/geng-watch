extends SceneTree
## Actual full gameplay capture, shared player for regression and remote movies.
var game: Node
var driver: RefCounted
var ready = false
var stopping = false
var clock = 0.0
var seconds: Array = []
var transitions: Array = []
var wall_frames: Array = []
var old_second = -1
var output = ""
var route = "legacy"
var test_fast = false
var pilot = false
var realtime = false
var last_wall = 0
var first_wall = 0
var frame_delta = 0.0
var frame_base = 0
var failures: Array = []
var logged_voice_events = 0
var ending_finished_at = -1.0
var tail_qa = false
var opening_qa = false

func _initialize(): call_deferred("run")
func run():
	if "geng-godot-test" not in OS.get_user_data_dir(): quit(2); return
	route = OS.get_environment("GENG_DIRECTOR_ROUTE")
	if route.is_empty(): route = "legacy"
	output = OS.get_environment("GENG_DIRECTOR_META")
	test_fast = OS.get_environment("GENG_DIRECTOR_FAST") == "1"
	pilot = OS.get_environment("GENG_DIRECTOR_PILOT") == "1"
	realtime = OS.get_environment("GENG_DIRECTOR_REALTIME") == "1"
	tail_qa = OS.get_environment("GENG_DIRECTOR_TAIL_QA") == "1"
	opening_qa = OS.get_environment("GENG_DIRECTOR_OPENING_QA") == "1"
	root.size = Vector2i(1280,720)
	root.borderless = true
	root.position = Vector2i.ZERO
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.settings.volume = .8
	game.settings.ambience = .8
	game.settings.effects = 1
	game.settings.dialogue = .9
	game.settings.music = .8
	game._apply_settings()
	game.opening.set_process(false)
	var driver_path = OS.get_environment("GENG_DIRECTOR_DRIVER")
	if driver_path.is_empty(): driver_path = "res://tests/godot/director_driver.gd"
	driver = load(driver_path).new()
	driver.setup(game.opening,route)
	first_wall = Time.get_ticks_usec()
	last_wall = first_wall
	frame_base = Engine.get_frames_drawn()
	if not test_fast: RenderingServer.frame_post_draw.connect(sample)
	ready = true

func _process(delta):
	if not ready or stopping: return false
	frame_delta = delta
	for i in range(80 if test_fast else 1):
		var dt = .10 if test_fast else delta
		clock += dt
		var o = game.opening
		o.advance(dt)
		if tail_qa and o.load_done and ending_finished_at < 0 and o.step != "ending":
			o._end("refused")
			o.age = 5+o.ending_pages.size()*8-1
		while logged_voice_events < o.ds.director_events.size():
			o.ds.director_events[logged_voice_events]["capture_frame"] = Engine.get_frames_drawn()-frame_base
			logged_voice_events += 1
		if opening_qa and o.step == "choice" and o.age >= 11:
			stopping = true;call_deferred("finish");break
		driver.tick()
		if o.ending_done:
			if ending_finished_at < 0: ending_finished_at = clock
			if clock-ending_finished_at < 8: continue
			if o.ending_id != route: failures.append("Route expected "+route+" got "+o.ending_id)
			stopping = true
			call_deferred("finish")
			break
		if pilot and o.step == "night" and o.run.night == 2:
			stopping = true;call_deferred("finish");break
		if realtime and clock >= 95:
			stopping = true;call_deferred("finish");break
		if clock > 2400:
			failures.append("Full-route timeout in "+o.step)
			stopping = true;call_deferred("finish");break
	return false

func labels() -> Array:
	var o = game.opening
	var list: Array = []
	for label in [o.view.main,o.view.choice_second,o.view.third,o.view.lower,o.view.caption,o.dv.thought,o.view.top_label,o.view.west_label,o.view.corner]+o.dv.glyphs:
		if label.visible and not label.text.is_empty() and label.modulate.a > .05:
			var r = label.get_global_rect()
			list.append({"text":label.text,"alpha":label.modulate.a,"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"lines":label.get_line_count(),"min_height":label.get_minimum_size().y,"font":label.get_theme_font_size("font_size")})
	return list

func sample():
	if not ready or stopping: return
	var now = Time.get_ticks_usec()
	wall_frames.append((now-last_wall)/1000.0)
	last_wall = now
	var o = game.opening
	var p = game.presentation
	var frame = Engine.get_frames_drawn()-frame_base
	if p.fade < 1 or p.revealing:
		transitions.append({"frame":frame,"time":clock,"scene":p.current,"fade":p.fade,"alpha":p.front.modulate.a,"black":o.view.blackness,"sea":o.sound.beds.sea.volume_db,"harbor":o.sound.beds.harbor.volume_db})
	var second = int(clock)
	if second == old_second: return
	old_second = second
	var active: Array = []
	for player in o.sound.all_players():
		if is_instance_valid(player) and player.playing and player.volume_db > -65:
			active.append({"id":o.sound.speaking if player == o.sound.speech else player.get_meta("sample",""),"gain":player.volume_db,"position":player.get_playback_position(),"bus":player.bus})
	seconds.append({"second":second,"time":clock,"frame":frame,"step":o.step,"age":o.age,"stage":o.stage,"night":o.run.get("night",0),"night_second":o.night_elapsed,"scene":p.current,"scene_alpha":p.front.modulate.a,"presentation_visible":p.visible,"black":o.view.blackness,"drowsy":o.drowsy,"clock_remaining":o.view.remaining,"drum_enabled":o.view.drum_enabled,"sound_clock":o.sound.clock,"speech":o.sound.speaking,"audio":active,"text":labels(),"choices":o.view.actions.get_children().filter(func(b): return b.visible and o.view.actions.visible).map(func(b): return b.text),"moon_left":o.run.get("moon_left",3)})
	if pilot and not output.is_empty():
		var directory = output.get_basename()+"-frames"
		DirAccess.make_dir_recursive_absolute(directory)
		root.get_texture().get_image().save_jpg(directory+"/%04d.jpg"%second,.88)

func finish():
	var o = game.opening
	var result = {"suite":"director-v7-full-route","passed":failures.is_empty(),"failures":failures,"route":route,"ending":o.ending_id,"seconds":clock,"frame_base":frame_base,"frame_count":Engine.get_frames_drawn()-frame_base,"wall_seconds":(Time.get_ticks_usec()-first_wall)/1000000.0,"wall_frame_ms":wall_frames,"seed":o.seed_override,"actions":driver.actions,"state":o.run,"journal":o.journal,"audio_events":o.sound.event_log,"director_audio_events":o.ds.director_events,"samples":seconds,"transitions":transitions,"capture_fps":0 if realtime else 24,"fast_logic_test":test_fast,"tail_qa":tail_qa,"opening_qa":opening_qa,"ending_page_hold_seconds":clock-ending_finished_at if ending_finished_at >= 0 else 0}
	if not output.is_empty():
		var file = FileAccess.open(output,FileAccess.WRITE)
		file.store_string(JSON.stringify(result))
	print(JSON.stringify({"suite":result.suite,"passed":result.passed,"route":route,"ending":o.ending_id,"seconds":clock,"actions":driver.actions.size(),"trust":o.run.get("trust",70),"alive":DirectorRules.alive(o.run).size() if not o.run.is_empty() else 20,"failures":failures}))
	# Quit from the intact final page. Removing the view and awaiting frames
	# here recorded empty teardown frames after the ending.
	if test_fast: await game._quit(0 if failures.is_empty() else 1)
	else: quit(0 if failures.is_empty() else 1)
