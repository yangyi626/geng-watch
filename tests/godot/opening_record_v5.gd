extends SceneTree
## Real game capture; automate inputs and stop when both consent options are visible.
var game: Node
var age = 0.0
var markers: Array = []
var requested = {}
var variant = "full"
var output = ""
var ready = false
var ending = false
var telemetry = false
var frame_samples: Array = []
var wall_started_us = 0
var wall_previous_us = 0
var frame_delta = 0.0

func _initialize(): call_deferred("run")
func run():
	if "geng-godot-test" not in OS.get_user_data_dir(): quit(2); return
	variant = OS.get_environment("GENG_OPENING_VARIANT")
	output = OS.get_environment("GENG_OPENING_RECORD_META")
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
	telemetry = OS.get_environment("GENG_FRAME_TELEMETRY") == "1"
	if telemetry:
		wall_started_us = Time.get_ticks_usec()
		wall_previous_us = wall_started_us
		RenderingServer.frame_post_draw.connect(_sample_frame)
	ready = true

func _sample_frame():
	if not ready or ending or not telemetry or not is_instance_valid(game.opening): return
	var now = Time.get_ticks_usec()
	var o = game.opening
	var p = game.presentation
	frame_samples.append({"frame":Engine.get_frames_drawn(),"simulation_seconds":age,
		"wall_seconds":(now-wall_started_us)/1000000.0,"wall_frame_ms":(now-wall_previous_us)/1000.0,
		"delta":frame_delta,"step":o.step,"stage":o.stage,"stage_age":o.stage_age,
		"scene":p.current,"picture_alpha":p.front.modulate.a,"picture_progress":p.fade,
		"audio_clock":o.sound.clock,"speech":o.sound.speaking,"speech_position":o.sound.speech.get_playback_position(),
		"sea_db":o.sound.beds.sea.volume_db,"harbor_db":o.sound.beds.harbor.volume_db,
		"oar_db":o.sound.oar.volume_db,"oar_position":o.sound.oar.get_playback_position()})
	wall_previous_us = now
func once(id: String) -> bool:
	if requested.has(id): return false
	requested[id] = true
	return true
func _process(delta):
	if not ready or ending: return false
	frame_delta = delta
	age += delta
	var o = game.opening
	o.advance(delta)
	var marker = o.step
	if o.step in ["history","handover"]: marker += "-%d"%o.stage
	if o.step == "choice" and o.view.actions.visible: marker = "choices-visible"
	if markers.is_empty() or markers[-1].step != marker:
		markers.append({"step":marker,"seconds":age})
		print(JSON.stringify(markers[-1]))
		if not output.is_empty():
			var progress = FileAccess.open(output+".progress",FileAccess.WRITE)
			progress.store_string(JSON.stringify(markers[-1]))
	match o.step:
		"title":
			if o.age >= 2: o.new_opening()
		"history":
			if variant in ["skip","transition"] and o.age >= 2: o.skip()
		"invitation":
			if o.age >= (1 if variant == "transition" else (3 if variant == "skip" else 9)): o.touch_light()
		"handover":
			if variant == "skip" and o.stage < 3 and o.stage_age >= 1: o.skip()
			if variant == "transition" and o.stage in [1,2] and o.buttons_shown:
				o.acknowledge()
			elif o.stage in [1,2] and o.buttons_shown:
				var key = "replay-%d"%o.stage
				if once(key): o.replay(); requested[key+"-at"] = age
				if age-requested[key+"-at"] >= 8: o.acknowledge()
			var trial_wait = WatchPresentation.SCENE_TRANSITION_SECONDS+(o.sound.duration("chen_04_stick")+.5 if variant == "transition" else 8.5)
			if o.stage == 3 and o.stage_age >= trial_wait: o.strike()
		"choice":
			if o.view.actions.visible and o.age >= 12: ending = true; finish()
	if age >= 240: ending = true; finish(false)
	return false
func finish(success = true):
	var o = game.opening
	var visible = o.step == "choice" and o.view.actions.visible and o.view.actions.get_child_count() == 2
	var file = FileAccess.open(output,FileAccess.WRITE)
	var data = {"variant":variant,"seconds":age,"markers":markers,"passed":success and visible,"stop":"consent options visible; no selection","state_empty":game.state.is_empty(),"runtime_assets":42,"audio_events":o.sound.event_log,"scene":"original2Dillustrations-v5"}
	if telemetry:
		var wall_seconds = (Time.get_ticks_usec()-wall_started_us)/1000000.0
		data["timing"] = {"wall_seconds":wall_seconds,"drawn_frames":frame_samples.size(),
			"wall_render_fps":frame_samples.size()/maxf(.001,wall_seconds),
			"processor_count":OS.get_processor_count(),"renderer":RenderingServer.get_video_adapter_name()}
		var frames_file = FileAccess.open(output+".frames.json",FileAccess.WRITE)
		frames_file.store_string(JSON.stringify(frame_samples))
	file.store_string(JSON.stringify(data))
	await game._quit()
