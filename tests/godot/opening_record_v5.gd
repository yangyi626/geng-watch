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
	ready = true
func once(id: String) -> bool:
	if requested.has(id): return false
	requested[id] = true
	return true
func _process(delta):
	if not ready or ending: return false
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
			if variant == "skip" and o.age >= 2: o.skip()
		"invitation":
			if o.age >= (3 if variant == "skip" else 9): o.touch_light()
		"handover":
			if variant == "skip" and o.stage < 3 and o.stage_age >= 1: o.skip()
			if o.stage in [1,2] and o.buttons_shown:
				var key = "replay-%d"%o.stage
				if once(key): o.replay(); requested[key+"-at"] = age
				if age-requested[key+"-at"] >= 8: o.acknowledge()
			if o.stage == 3 and o.stage_age >= 8.5: o.strike()
		"choice":
			if o.view.actions.visible and o.age >= 12: ending = true; finish()
	if age >= 240: ending = true; finish(false)
	return false
func finish(success = true):
	var o = game.opening
	var visible = o.step == "choice" and o.view.actions.visible and o.view.actions.get_child_count() == 2
	var file = FileAccess.open(output,FileAccess.WRITE)
	file.store_string(JSON.stringify({"variant":variant,"seconds":age,"markers":markers,"passed":success and visible,"stop":"consent options visible; no selection","state_empty":game.state.is_empty(),"runtime_assets":42,"audio_events":o.sound.event_log,"scene":"original2Dillustrations-v5"}))
	await game._quit()
