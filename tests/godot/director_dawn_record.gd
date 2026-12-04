extends SceneTree
## Short QA only: inspect both dawn transitions without any movie editing.
var game: Node
var o: WatchDirector
var age = 0.0
var stage = 0
var ready = false
var load_age = 0.0
var samples: Array = []
var checks = 0
var failures: Array = []
var output = ""

func _initialize(): call_deferred("run")
func run():
	if "geng-godot-test" not in OS.get_user_data_dir(): quit(2); return
	output = OS.get_environment("GENG_DAWN_QA_META")
	root.size = Vector2i(1280,720)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	o = game.opening
	o.set_process(false)
	RenderingServer.frame_post_draw.connect(sample)
	ready = true

func check(ok: bool, id: String):
	checks += 1
	if not ok: failures.append(id)

func _process(delta):
	if not ready: return false
	o.advance(delta)
	if not o.load_done: return false
	age += delta
	if stage == 0:
		o.run = DirectorRules.create("dawn-qa")
		o._enter_night()
		o._night()
		o.alarm = true
		o._enter("result")
		o.view.blackness = 1
		o.view.text("长夜")
		o.sound.set_scene("silent",.05)
		stage = 1; age = 0
	elif stage == 1 and age >= 2:
		o._morning()
		check(o.view.blackness == 1,"black veil preserved on exact transition frame")
		stage = 2; age = 0
	elif stage == 2:
		check(o.view.blackness >= 0 and o.view.blackness <= 1,"bounded transition mask")
		if age >= 3:
			o.run = DirectorRules.create("dawn-qa-quiet")
			o._enter_night()
			o._night()
			o._quiet_dawn()
			o.age = 8
			stage = 3; age = 0
	elif stage == 3 and o.step == "morning":
		check(o.view.dawn_light > .95,"sunrise veil persists on transition frame")
		stage = 4; age = 0
	elif stage == 4 and age >= 3:
		check(o.view.dawn_light == 0,"sunrise veil retires smoothly")
		ready = false
		call_deferred("finish")
	# The probe sets states after advance(); flush the same layout that normal
	# play performs at the end of advance, before sampling the rendered frame.
	o.view.layout()
	return false

func sample():
	if not ready or not o.load_done: return
	var p = game.presentation
	samples.append({"frame":Engine.get_frames_drawn(),"stage":stage,"age":age,"step":o.step,"black":o.view.blackness,"dawn":o.view.dawn_light,"scene":p.current,"alpha":p.front.modulate.a,"fade":p.fade})

func finish():
	var result = {"suite":"director-v7-dawn-qa","passed":failures.is_empty(),"checks":checks,"failures":failures,"samples":samples}
	if not output.is_empty(): FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(result))
	print(JSON.stringify({"suite":result.suite,"passed":result.passed,"checks":checks,"failures":failures}))
	game._clear_opening()
	game.presentation.shutdown()
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
