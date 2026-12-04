class_name WatchPresentation
extends Control
## User-supplied scene art, living water/boat/light, and sound-synchronized shots.

var game: Node
var images = {}
var front: TextureRect
var back: TextureRect
var current = ""
var fade = 1.0
var shot_scale = 1.06
var shot_anchor = Vector2(.5,.5)
var target_scale = 1.06
var target_anchor = Vector2(.5,.5)
var time = 0.0
var last_tick = Time.get_ticks_msec()
var last_pulse = 0.0
var hit_time = -10.0
var dawn_light = 0.0
const WAIT_SECONDS = 5.0
const WAIT_TEXT = "鼓声已传出，不必再敲。稍候片刻，天会自明。"
var lamp_wait = 0.0

func begin_wait():
	frame_art("tower_night",1.09,Vector2(.30,.48),true)
	hit_time = time
	wait_light(0)

func wait_light(elapsed: float):
	lamp_wait = smoothstep(0,.65,elapsed)
	dawn_light = smoothstep(2.4,WAIT_SECONDS,elapsed)
	lamp_wait *= 1.0-.55*dawn_light

func end_wait():
	lamp_wait = 0.0
	dawn_light = 0.0

func shutdown():
	set_process(false)
	for image in [front,back]:
		if is_instance_valid(image):
			image.texture = null
			image.material = null
	images.clear()

func _exit_tree():
	shutdown()

func setup(host: Node):
	game = host
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for name in ["tower_night", "harbor_dusk", "village_dawn"]:
		images[name] = load("res://assets/art/%s.jpg" % name)
	back = _image()
	front = _image()
	game.world.hide()
	_shot()

func _image() -> TextureRect:
	var image = TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/living_art.gdshader")
	image.material = mat
	add_child(image)
	return image

func _kind(name: String) -> int:
	return 1 if name == "harbor_dusk" else (2 if name == "village_dawn" else 0)

func _change(name: String):
	if current == name: return
	var old = front
	front = back
	back = old
	move_child(front, get_child_count()-1)
	front.texture = images[name]
	front.material.set_shader_parameter("scene_kind",_kind(name))
	front.modulate.a = 0
	current = name
	fade = 0

func _shot():
	if game.phase == "opening" or (game.phase == "long" and game.alarm): return # The opening director frames each authored beat.
	var name = "tower_night"
	target_anchor = Vector2(.5,.5)
	target_scale = 1.06
	match game.phase:
		"preface":
			target_scale = 1.22
			target_anchor = Vector2(.5, .65)
		"prologue":
			if is_instance_valid(game.prologue):
				match game.prologue.stage:
					0: target_scale = 1.22; target_anchor = Vector2(.27,.4)
					1: target_scale = 1.58; target_anchor = Vector2(.53,.49)
					2: name = "harbor_dusk"; target_scale = 1.75; target_anchor = Vector2(.3,.75)
					3: target_scale = 1.4; target_anchor = Vector2(.88,.70)
					4: target_scale = 1.08; target_anchor = Vector2(.52,.5)
		"night":
			target_scale = 1.09
			if get_viewport_rect().size.aspect() < 1.5: target_anchor.x = .75
			elif game.focus == "west": target_anchor.x = .44
			elif game.focus == "east": target_anchor.x = .57
			elif game.focus == "town": target_anchor.y = .55
		"dawn", "ending":
			name = "village_dawn"
			target_scale = 1.07
			target_anchor = Vector2(.51,.49)
	_change(name)

func frame_art(name: String, zoom: float, anchor: Vector2, cut = false):
	var new_image = current != name
	target_scale = zoom
	target_anchor = anchor
	_change(name)
	if cut or new_image or not visible:
		shot_anchor = anchor
		shot_scale = zoom
		_layout_front()

func art_position(uv: Vector2) -> Vector2:
	return front.position + uv*front.size

func target_position(action: String) -> Vector2:
	var point: Vector2
	if action == "drum": point = Vector2(.852,.648)
	elif action == "west" and current == "harbor_dusk": point = Vector2(.3,.75)
	elif action == "west": return get_viewport_rect().size*Vector2(.1,.46)
	else: point = Vector2(.54,.54)
	return art_position(point)

func _notification(what):
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED]: last_tick = Time.get_ticks_msec()

func _process(_delta):
	var now = Time.get_ticks_msec()
	var delta = maxf(0,(now-last_tick)/1000.0)
	last_tick = now
	_shot()
	var reduced = bool(game.settings.reduced_motion)
	if not reduced: time += delta
	fade = minf(1, fade+delta/1.05)
	front.modulate.a = fade
	back.modulate.a = 1.0-fade
	var factor = 1.0 if reduced else 1.0-exp(-delta*1.6)
	shot_scale = lerpf(shot_scale,target_scale,factor)
	shot_anchor = shot_anchor.lerp(target_anchor,factor)
	_layout_front()
	if game.world.pulse > last_pulse+.2: hit_time = time
	last_pulse = game.world.pulse
	var impact = 0.0 if reduced else maxf(0,1.0-(time-hit_time)*2.7)
	for image in [front,back]:
		image.material.set_shader_parameter("clock",time)
		image.material.set_shader_parameter("motion",0.0 if reduced else 1.0)
		image.material.set_shader_parameter("impact",impact)
		image.material.set_shader_parameter("dawn_light",dawn_light)
		image.material.set_shader_parameter("lamp_wait",lamp_wait)
	queue_redraw()

func _layout_front():
	var size = get_viewport_rect().size
	var native_size = front.texture.get_size()
	front.size = native_size*maxf(size.x/native_size.x,size.y/native_size.y)*shot_scale
	var pos = size*.5-shot_anchor*front.size
	pos = pos.clamp(size-front.size,Vector2.ZERO)
	if not game.settings.reduced_motion:
		pos += Vector2(sin(time*.12)*2.0,cos(time*.15))
	front.position = pos

func _draw():
	if not is_instance_valid(game): return
	var size = get_viewport_rect().size
	# Soft ink at the edges lets text sit directly on the world.
	for i in range(12):
		var strip = size.y/12.0
		var alpha = pow(float(i)/11.0,3)*.62
		draw_rect(Rect2(0,size.y-strip*(12-i),size.x,strip+1),Color(.012,.023,.029,alpha))
	if game.phase == "menu":
		for i in range(18): draw_rect(Rect2(size.x*i/36.0,0,size.x/36.0+1,size.y),Color(.008,.017,.024,(1-float(i)/18.0)*.038))
	var drum_scene = game.phase == "prologue" and is_instance_valid(game.prologue) and game.prologue.stage == 3
	var age = time-hit_time
	if drum_scene or (age >= 0 and age < .8):
		var drum = target_position("drum")
		var strike = sin(clampf(age/.5,0,1)*PI) if age >= 0 and age < .5 else 0.0
		var hand = drum+Vector2(42,118)
		var end = hand+Vector2(-60-strike*10,-178+strike*77)
		draw_line(hand+Vector2(3,3),end+Vector2(3,3),Color(0,0,0,.55),12,true)
		draw_line(hand,end,Color(.34,.21,.1),9,true)
		draw_line(hand-Vector2(2,0),end-Vector2(2,0),Color(.57,.40,.22),3,true)
		draw_circle(end,14,Color(.24,.15,.08))
		draw_arc(end,11,.3,3.2,20,Color(.65,.46,.25),4,true)
		if strike > .3: draw_arc(drum,44+(1-strike)*24,0,TAU,44,Color(.84,.70,.45,strike*.5),1.2,true)
