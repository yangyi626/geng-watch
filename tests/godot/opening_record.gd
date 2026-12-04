extends SceneTree
## Deterministic recording of the actual application; movie writing keeps mixer and frames together.
var game: Node
var variant = "quiet"
var started = false
var ending = false
var output = ""
var markers: Array = []
var age = 0.0
var first_frames = 0
var did_focus = false
var did_strike = false
var requested = {}

func _initialize(): call_deferred("run")

func run():
	if not "geng-godot-test" in OS.get_user_data_dir(): quit(2); return
	variant = OS.get_environment("GENG_OPENING_VARIANT")
	if variant.is_empty(): variant = "quiet"
	output = OS.get_environment("GENG_OPENING_RECORD_META")
	root.size = Vector2i(1280,720)
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.borderless = true
	root.position = Vector2i.ZERO
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.settings.volume = .8
	game.settings.ambience = .8
	game.settings.effects = 1
	game.settings.dialogue = .9
	game.settings.music = .5
	if variant == "return":
		game.settings.refused_first = true
		game.settings.refused_return_pending = true
	game._apply_settings()
	game.opening.set_process(false)
	game.opening.age = 0
	started = true

func once(id: String) -> bool:
	if requested.has(id): return false
	requested[id] = true
	return true

func _process(delta):
	if not started or ending: return false
	age += delta
	if game.is_paused: game._close_modal()
	if is_instance_valid(game.opening):
		var o = game.opening
		o.advance(delta)
		var marker = o.step+("-%d" % o.stage if o.step == "handover" else "")
		if markers.is_empty() or markers[-1].step != marker:
			markers.append({"step":marker,"seconds":age})
			print(JSON.stringify(markers[-1]))
			if not output.is_empty():
				var progress = FileAccess.open(output+".progress",FileAccess.WRITE)
				progress.store_string(JSON.stringify(markers[-1]))
				progress.close()
		match o.step:
			"title":
				if o.age >= 3 and once("new"): o.new_opening()
			"history":
				if variant == "quiet":
					if o.age >= 55: o.touch_light()
				elif o.age >= 2: o.skip()
			"handover":
				if variant != "quiet" and o.stage < 3: o.skip()
				if o.stage == 3 and o.stage_age >= 8.5 and not o.practice_done: o.strike()
			"choice":
				if o.age >= 4:
					if variant == "refuse": o.refuse_watch()
					else: o.accept_watch()
			"refuse":
				if o.age > 25: ending = true; finish()
			"listen":
				if o.oar_pending and o.age >= 23: o.focus_sea()
				if o.age >= 28 and once("replay-oar"): o.focus_sea()
				if variant == "alarm" and o.age >= 82 and not did_strike: did_strike = true; o.strike()
				if variant == "return" and o.age >= 4: ending = true; finish()
			"stone":
				if o.age >= 5: o.stone_choice("send-home" if variant == "alarm" else "teach")
			"gate2":
				if o.age >= 12: ending = true; finish()
	if age >= 360: ending = true; printerr("Recording timed out"); finish(false)
	return false

func finish(success = true):
	if not output.is_empty():
		var file = FileAccess.open(output,FileAccess.WRITE)
		file.store_string(JSON.stringify({"variant":variant,"seconds":age,"markers":markers,"passed":success,"runtime_assets":28,"first_night_trust":game.state.get("trust",70),"scene":"2D"}))
		file.close()
	await game._quit()
