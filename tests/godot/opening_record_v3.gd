extends SceneTree
## Record actual game at fixed24fps; input automation only, no replacement visuals.
var game: Node
var age = 0.0
var markers: Array = []
var requested = {}
var variant = "quiet"
var output = ""
var ready = false
var ending = false
var cue_started = {}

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
	game.settings.ambience = .85
	game.settings.effects = 1
	game.settings.dialogue = .95
	game.settings.music = .55
	game._apply_settings()
	game.opening.set_process(false)
	ready = true

func once(id: String) -> bool:
	if requested.has(id): return false
	requested[id] = true
	return true

func _process(delta):
	if not ready or ending: return false
	age += delta
	if is_instance_valid(game.opening):
		var o = game.opening
		o.advance(delta)
		var marker = o.step
		if o.step in ["handover","history"]: marker += "-%d"%o.stage
		elif o.step == "listen": marker += "-%d"%o.cue_index
		if markers.is_empty() or markers[-1].step != marker:
			markers.append({"step":marker,"seconds":age})
			print(JSON.stringify(markers[-1]))
			if not output.is_empty():
				var progress = FileAccess.open(output+".progress",FileAccess.WRITE)
				progress.store_string(JSON.stringify(markers[-1]))
		match o.step:
			"title":
				if o.age >= 3: o.new_opening()
			"history":
				if variant == "quiet":
					if o.stage == 3 and o.stage_age >= 7: o.touch_light()
				elif o.age >= 2: o.skip()
			"handover":
				if o.stage in [1,2] and o.buttons_shown:
					var key = "replay-handover-%d"%o.stage
					if once(key): o.replay(); requested[key+"-at"] = age
					if age-requested[key+"-at"] >= 8: o.acknowledge()
				if o.stage == 3 and o.stage_age >= 8.5: o.strike()
			"choice":
				if o.age >= 11:
					if variant == "refuse": o.refuse_watch()
					else: o.accept_watch()
			"refuse":
				if o.refusal_done and o.age >= 16: ending = true; finish()
			"listen":
				if not cue_started.has(o.cue_index): cue_started[o.cue_index] = age
				var cue_age = age-cue_started[o.cue_index]
				if o.cue_index == 2 and cue_age >= 4.5 and once("night-oar-replay"): o.replay()
				if o.lesson_pending and cue_age >= (10 if o.cue_index == 2 else 5): o.acknowledge()
				if variant == "alarm" and o.view.remaining <= 12: o.strike()
			"stone":
				if o.age >= 5: o.stone_choice("send-home" if variant == "alarm" else "teach")
			"gate2":
				if o.age >= 5: ending = true; finish()
	if age >= 420: ending = true; finish(false)
	return false

func finish(success = true):
	if not output.is_empty():
		var file = FileAccess.open(output,FileAccess.WRITE)
		file.store_string(JSON.stringify({"variant":variant,"seconds":age,"markers":markers,"passed":success,"runtime_assets":36,"first_night_trust":game.state.get("trust",70),"scene":"original2Dillustrations-v3"}))
	await game._quit()
