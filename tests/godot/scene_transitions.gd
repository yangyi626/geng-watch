extends SceneTree
## Tests the real scene/controller path, including mid-fade image/audio state.
var game: Node
var checks = 0
var failures: Array = []
var capture_dir = ""

func _initialize(): call_deferred("run")

func require(ok: bool, message: String):
	checks += 1
	if not ok: failures.append(message); printerr("TRANSITION FAIL: "+message)

func picture(id: String):
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	for i in range(3): await process_frame
	await RenderingServer.frame_post_draw
	require(root.get_texture().get_image().save_png(capture_dir.path_join(id+".png")) == OK,"capture "+id)

func run():
	if "geng-godot-test" not in OS.get_user_data_dir(): quit(2); return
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
	var p = game.presentation
	p.set_process(false)
	game.settings.reduced_motion = true
	o._handover(1)
	o.sound.stop_speech()
	o.sound.focus_sea(.01)
	o.sound.tick(2)
	p._process(2)
	o.view.layout()
	var sea_start: float = o.sound.beds.sea.volume_db
	var old_position: Vector2 = p.front.position
	var old_size: Vector2 = p.front.size
	var old_texture = p.front.texture
	await picture("01-sea-before")
	o._handover(2)
	require(p.fade_duration == 1.2,"picture transition uses1.2s")
	require(p.front.texture == p.images.harbor_dusk and p.back.texture == old_texture,"distinct original images retained for composition")
	require(p.back.position == old_position and p.back.size == old_size,"outgoing picture keeps its old framing")
	require(o.sound.speaking.is_empty() and not o.view.drum_visible,"scene change does not start speech or trialUI immediately")
	require(o.sound.oar.volume_db == -80,"new oar starts quiet and fades with picture")
	require(o.sound.envelopes[o.sound.beds.harbor].duration == p.fade_duration,"sound and picture share one duration")
	o.advance(.3); p._process(.3)
	require(p.front.modulate.a > .1 and p.front.modulate.a < .25,"quarter-time really contains a partial new image")
	require(p.back.modulate.a == 1,"opaque old image prevents a dip to black")
	await picture("02-harbor-quarter")
	o.advance(.3); p._process(.3)
	require(is_equal_approx(p.front.modulate.a,.5) and p.back.modulate.a == 1,"halfway has both visible images")
	require(p.back.position == old_position and p.back.size == old_size,"old scene does not jump to new scene crop")
	var sea_power = pow(db_to_linear(o.sound.beds.sea.volume_db)/db_to_linear(sea_start),2)
	var harbor_power = pow(db_to_linear(o.sound.beds.harbor.volume_db)/db_to_linear(-10),2)
	require(absf(sea_power-.5) < .005 and absf(harbor_power-.5) < .005,"crossfade keeps half power in each bed instead of a silent midpoint")
	require(o.sound.oar.volume_db > -10 and o.sound.oar.volume_db < -8,"oar fades up rather than appearing at full gain")
	require(o.sound.speaking.is_empty() and not o.buttons_shown,"no new dialogue/buttons over the middle of a transition")
	await picture("03-harbor-half")
	o.advance(.59); p._process(.59)
	require(o.sound.speaking.is_empty(),"dialogue waits for whole scene change")
	o.advance(.03); p._process(.03)
	require(p.front.modulate.a == 1 and p.back.modulate.a == 0,"complete image replaces old only at end")
	require(o.sound.speaking == "chen_03_oar","harbor narration starts once scene is established")
	await picture("04-harbor-complete")
	o.sound.stop_speech()
	o._handover(3)
	require(not o.view.drum_visible and not o.view.drum_enabled,"trialUI waits while harbor fades to tower")
	o.strike()
	require(not o.practice_done,"invisible trial cannot receive an early strike")
	o.advance(.6); p._process(.6)
	require(p.back.texture == p.images.harbor_dusk and p.front.texture == p.images.tower_night,"return uses both proper original images")
	require(is_equal_approx(p.front.modulate.a,.5),"return transition is equally gradual")
	require(not o.view.drum_visible and o.sound.speaking.is_empty(),"no floating drum on departing harbor")
	require(o.sound.oar.volume_db > -12 and o.sound.oar.volume_db < -8,"outgoing oar still present halfway rather than hard stopped")
	await picture("05-return-half")
	o.advance(.61); p._process(.61)
	require(o.view.drum_visible and o.view.drum_enabled,"drum appears after tower is stable")
	require(o.sound.speaking == "chen_04_stick","trial line starts after return transition")
	require(not o.sound.oar.playing,"harbor oar stops after fadeout finishes")
	await picture("06-return-complete")
	# The same image compositor also handles dawn changes; explicit black reveal
	# remains independently controlled and starts truly transparent.
	o.shot("morning",0)
	p._process(.6)
	require(p.front.texture == p.images.village_dawn and is_equal_approx(p.front.modulate.a,.5),"other picture changes use the same fade")
	p.prepare_black()
	p.reveal_from_black(2)
	require(p.front.modulate.a == 0 and p.back.modulate.a == 0,"black-to-image reveal keeps both layers transparent at start")
	p.reveal_tween.custom_step(1)
	require(p.front.modulate.a > .4 and p.front.modulate.a < .6,"explicit2s reveal is preserved")
	print(JSON.stringify({"suite":"scene-transitions","checks":checks,"failures":failures,"passed":failures.is_empty()}))
	o.sound.shutdown()
	await create_timer(.5).timeout
	if failures.is_empty(): await game._quit()
	else: game.audio.shutdown(); quit(1)
