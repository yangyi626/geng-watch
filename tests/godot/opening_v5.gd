extends SceneTree
## v5 contract: exact sound timing, genuinely black frames, reveal and both skip routes.
var game: Node
var checks = 0
var failures: Array = []
var capture_dir = ""
var tree_violations: Array = []

func _initialize():
	call_deferred("run")
	create_timer(90).timeout.connect(func(): printerr("v5 watchdog"); quit(2))

func require(ok: bool, message: String):
	checks += 1
	if not ok: failures.append(message); printerr("V5 FAIL: "+message)

func frames(n = 3):
	for i in n: await process_frame

func picture(id: String, black = false):
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	await frames(4)
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	require(image.save_png(capture_dir.path_join(id+".png")) == OK,"capture "+id)
	if black:
		var nonblack = 0
		# Read clear margins, away from subtitles/halo/skip; catch a hidden-art regression.
		for y in [.05,.25,.50,.75]:
			for x in [.03,.14,.86,.97]:
				var c = image.get_pixel(int(x*image.get_width()),int(y*image.get_height()))
				if maxf(c.r,maxf(c.g,c.b)) > .005: nonblack += 1
		require(nonblack == 0,"black frame margins "+id)

func audit(node: Node):
	if node is Node3D or node is Sprite2D: tree_violations.append(node.get_path())
	for child in node.get_children(): audit(child)

func events(o: Node, id: String) -> Array:
	return o.sound.event_log.filter(func(e): return e.id == id)

func go_title(o: Node):
	o.sound.stop_speech()
	o.title()
	o.advance(1)

func run():
	if "geng-godot-test" not in OS.get_user_data_dir(): printerr("isolated profile required"); quit(2); return
	capture_dir = OS.get_environment("GENG_REVIEW_DIR")
	if not capture_dir.is_empty(): DirAccess.make_dir_recursive_absolute(capture_dir)
	root.size = Vector2i(1280,720)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	var o = game.opening
	o.set_process(false)
	for i in range(300):
		o.advance(.01)
		await process_frame
		if o.load_done: break
	o.advance(3.2)
	require(o.step == "title" and o.load_done,"load and title")
	require(o.media.version == 5 and o.media.assets.size() == 42,"six new assets plus36 retained")
	for file in ["tower_night","harbor_dusk","village_dawn"]:
		require(game.presentation.images[file].resource_path == "res://assets/art/"+file+".jpg","original image "+file)
	var drum_image = o.view.drum.texture.get_image()
	if drum_image.is_compressed(): drum_image.decompress()
	require(drum_image.get_size() == Vector2i(512,512) and drum_image.get_pixel(0,0).a == 0,"existing transparent512drum reused")
	var start_clock = o.sound.clock
	o.new_opening()
	require(o.step == "history" and not game.presentation.visible and o.view.blackness == 1,"new game immediately hides illustration under black")
	require(o.sound.scene == "preface" and o.sound.timers.tower_beam.is_stopped() and o.sound.timers.tower_flame.is_stopped(),"no indoor incidentals before reveal")
	require(events(o,"guqin_open").size() == 1 and is_equal_approx(events(o,"guqin_open")[0].at,start_clock),"one guqin note starts same frame as first caption")
	require(o.view.main.text == "明 · 洪武二十年" and o.view.main.modulate.a == 0,"era caption begins transparent")
	o.advance(1.5)
	require(is_equal_approx(o.sound.beds.sea.volume_db,-12),"sea fades linearly to-12 in1.5s")
	await picture("01-era-black",true)
	o.advance(3.1)
	require(o.view.main.text.is_empty(),"0.5s blank after era")
	o.advance(.5)
	require("一座卫所" in o.view.main.text and events(o,"guqin_tension").size() == 1,"two-line threat and tension cue at5seconds")
	require(o.sound.wind_level == -14,"wind targets-14 from5seconds")
	o.advance(4)
	require(o.sound.beds.wind.volume_db > -20 and o.sound.beds.wind.volume_db < -14,"wind rises smoothly instead of jumping")
	await picture("02-threat-black",true)
	o.advance(4.5)
	require("守夜的人" in o.view.main.text,"third exact caption at13.5")
	o.advance(.5)
	require(events(o,"drum_far").size() == 1 and events(o,"drum_far")[0].gain == -18,"far drum at14s,-18")
	var far_bus = AudioServer.get_bus_index("OpeningDrumFar")
	var mid_bus = AudioServer.get_bus_index("OpeningDrumMid")
	require(is_equal_approx(AudioServer.get_bus_effect(far_bus,0).cutoff_hz,800) and is_equal_approx(AudioServer.get_bus_effect(mid_bus,0).cutoff_hz,2000),"far800Hz and mid2000Hz have independent filters")
	o.advance(5.5)
	require(o.view.main.text == "这叫守望。" and o.view.main.get_theme_font_size("font_size") == 35,"fourth caption at19.5 with10pct larger font")
	require(events(o,"drum_mid").size() == 1 and events(o,"drum_mid")[0].gain == -12,"mid drum at19.5,-12")
	o.advance(2.5)
	require(events(o,"drum_near").size() == 1 and events(o,"drum_near")[0].bus == "Interface","near drum unfiltered at22seconds")
	await picture("03-watchword-black",true)
	o.advance(2)
	require(o.step == "invitation" and o.view.halo and not game.presentation.visible and o.view.blackness == 1,"24seconds switches to halo while still black")
	require(events(o,"drum_hit").size() == 1 and events(o,"drum_hit")[0].gain == 0,"full3second drum accompanies halo once")
	for pair in [["guqin_tension",5.0],["drum_far",14.0],["drum_mid",19.5],["drum_near",22.0],["drum_hit",24.0]]:
		require(absf(events(o,pair[0])[0].at-start_clock-pair[1]) <= .051,"accurate sound boundary "+pair[0])
	await picture("04-invitation-black",true)
	o.advance(7.9)
	require(events(o,"ui_alert").is_empty(),"chime waits8s")
	o.advance(.2)
	require(events(o,"ui_alert").size() == 1,"chime after8s")
	o.advance(10)
	require(events(o,"ui_alert").size() == 2,"chime repeats10s later")
	o.touch_light()
	require(o.step == "history_touch" and game.presentation.visible and o.shot_id == "lamp" and game.presentation.revealing,"tap begins real art reveal andlamp move")
	require(game.presentation.front.modulate.a == 0,"TextureRect starts transparent")
	o.advance(1)
	game.presentation.reveal_tween.custom_step(1)
	require(is_equal_approx(o.view.blackness,.5) and game.presentation.front.modulate.a > .4 and game.presentation.front.modulate.a < .6,"both art and black layer halfway at1s")
	require(o.sound.scene == "preface" and o.sound.timers.tower_flame.is_stopped(),"indoor soundscape waits for2second reveal")
	await picture("05-half-reveal")
	o.advance(1.1)
	game.presentation.reveal_tween.custom_step(1)
	require(o.step == "handover" and o.stage == 0 and o.sound.speaking == "chen_01_lamp","voice begins after2s reveal")
	require(o.sound.scene == "tower" and o.sound.sea_filter.cutoff_hz == 1200 and not o.sound.timers.tower_flame.is_stopped(),"tower starts1200Hz sea and incidentals")
	o.advance(7.7)
	require(o.stage == 0,"lamp does not leave before8s camera move")
	o.advance(.3)
	require(o.stage == 1 and o.shot_id == "sea","lamp proceeds at8s rather than old18s")
	o.sound.filter_tween.custom_step(2)
	require(not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("OpeningSea"),0),"focusing disables sea lowpass")
	o.advance(o.sound.duration("chen_02_sea")+.2)
	require(o.view.actions.visible and o.view.actions.get_child_count() == 2,"sea voice ends with replay/ack buttons")
	o.replay(); o.replay()
	require(o.replay_count == 2 and o.sound.sea_excerpt == 8 and o.view.actions.visible,"sea8s replay remains available")
	await picture("06-listen-sea")
	o.acknowledge()
	require(o.sound.speaking == "chen_02_sea_end" and not o.view.actions.visible,"acknowledge plays remember-it")
	o.advance(o.sound.duration("chen_02_sea_end")+1.2)
	require(o.stage == 2 and o.sound.scene == "harbor" and o.shot_id == "oar","harbor follows endvoice+1s")
	require(o.sound.timers.tower_flame.is_stopped() and not o.sound.timers.harbor_rope.is_stopped(),"only harbor timers active")
	require(o.sound.timers.harbor_plank.is_stopped(),"v5 harbor has only the specified rope incidental")
	require(o.sound.timers.harbor_rope.get_meta("range") == Vector2(15,30),"rope15–30s")
	o.advance(WatchPresentation.SCENE_TRANSITION_SECONDS)
	o.advance(o.sound.duration("chen_03_oar")+.2)
	o.replay()
	require(o.sound.oar.playing and o.sound.oar.volume_db == -6,"oar replay-6dB")
	await picture("07-harbor")
	o.acknowledge()
	require(o.stage == 3 and o.shot_id == "stick" and not o.view.drum_visible,"acknowledge transitions back before offering trial")
	o.skip(); require(o.stage == 3,"trial cannot skip")
	o.advance(WatchPresentation.SCENE_TRANSITION_SECONDS)
	require(o.view.drum_visible,"trial UI appears after the scene transition")
	o.advance(8.1)
	require(o.view.sway_count == 1 and o.view.lower.modulate.a == 0,"8s one-time sway and prompt gone after3s")
	await picture("08-mandatory-trial")
	o.advance(9)
	require(o.view.sway_count == 1,"sway does not repeat")
	o.strike(); o.advance(1.1)
	require(o.stage == 4 and o.shot_id == "watch" and o.sound.speaking == "chen_05_duty","trial triggers fifth handover voice")
	o.advance(o.sound.duration("chen_05_duty")+1.1)
	require(o.step == "choice" and game.presentation.visible,"duty voice+1s reaches consent")
	o.advance(9.6)
	require(o.view.actions.visible and o.view.actions.get_child_count() == 2,"stop point contains two visible choices")
	require(o.view.actions.get_child(0).text == "我 接 。" and o.view.actions.get_child(1).text == "我 不 接 。","exact consent labels")
	require(o.view.actions.get_child(0).custom_minimum_size == o.view.actions.get_child(1).custom_minimum_size,"equal choice sizing")
	require(is_equal_approx(o.view.blackness,.5) and o.sound.sea_level == -18,"consent art dimming and sea-18")
	require(game.state.is_empty() and not FileAccess.file_exists(WatchStore.SAVE),"no answer chosen/no progress save in scoped task")
	await picture("09-consent-stop")
	go_title(o); o.new_opening(); o.advance(1.2); o.skip(); o.advance(.2)
	require(o.step == "history_skip" and not game.presentation.visible,"history skip keeps black through300ms fade")
	o.advance(.11)
	require(o.step == "invitation" and o.view.halo and not game.presentation.visible,"history skip lands at halo,not trial")
	o.touch_light(); o.advance(2.1); o.advance(1); o.skip(); o.advance(.31)
	require(o.step == "handover" and o.stage == 3 and not o.practice_done,"handover skip lands at mandatory trial")
	o.advance(WatchPresentation.SCENE_TRANSITION_SECONDS)
	await picture("10-skipped-trial")
	audit(game)
	require(tree_violations.is_empty(),"no3D or character Sprite anywhere")
	print(JSON.stringify({"suite":"opening-v5","checks":checks,"passed":failures.is_empty(),"failures":failures}))
	if not failures.is_empty(): game.audio.shutdown(); quit(1)
	else:
		# Virtual-time stress creates many decoders within a few real frames.
		# Retire them on the real mixer before ending this accelerated harness.
		o.sound.shutdown()
		await create_timer(.5).timeout
		await game._quit()
