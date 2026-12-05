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
var shot_offset = Vector2(-.03,-.03)
var target_scale = 1.06
var target_anchor = Vector2(.5,.5)
var time = 0.0
var last_tick = Time.get_ticks_msec()
var last_pulse = 0.0
var hit_time = -10.0
var motion_scale = 1.0
const SCENE_TRANSITION_SECONDS = 1.2
var fade_duration = SCENE_TRANSITION_SECONDS
var shot_tween: Tween
var reveal_tween: Tween
var revealing = false
const OPENING_SHOTS = {
	"title": ["tower_night",1.06,Vector2(.50,.50)],
	"lamp": ["tower_night",1.22,Vector2(.27,.65)],
	"sea": ["tower_night",1.35,Vector2(.52,.38)],
	"oar": ["harbor_dusk",1.45,Vector2(.28,.72)],
	"stick": ["tower_night",1.18,Vector2(.88,.72)],
	"watch": ["tower_night",1.09,Vector2(.50,.42)],
	"morning": ["village_dawn",1.07,Vector2(.51,.49)]
}

func opening_shot(id: String, seconds = 1.0):
	var shot = OPENING_SHOTS[id]
	var scene_changed = current != shot[0]
	fade_duration = SCENE_TRANSITION_SECONDS
	_change(shot[0])
	target_scale = shot[1]
	target_anchor = shot[2]
	var destination = Vector2(.5,.5)-target_anchor*target_scale
	destination.x = clampf(destination.x,1-target_scale,0)
	destination.y = clampf(destination.y,1-target_scale,0)
	if shot_tween: shot_tween.kill()
	# Frame the incoming painting before it appears under the crossfade. A
	# scene change must not sweep the new picture through the previous crop.
	if game.settings.reduced_motion or seconds <= 0 or scene_changed:
		shot_scale = target_scale
		shot_anchor = target_anchor
		shot_offset = destination
	else:
		shot_tween = create_tween().set_parallel(true)
		shot_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		shot_tween.tween_property(self,"shot_scale",target_scale,seconds)
		shot_tween.tween_property(self,"shot_anchor",target_anchor,seconds)
		# Interpolate the actual clamped picture position. Interpolating its
		# anchor first made the view stick at an edge, then rush across the
		# image when the anchor crossed that edge's clamp threshold.
		shot_tween.tween_property(self,"shot_offset",destination,seconds)

func trigger_impact():
	# Existing shader uses a decaying amplitude, not a timestamp.
	hit_time = time

func prepare_black():
	if reveal_tween: reveal_tween.kill()
	revealing = false
	hide()
	front.modulate.a = 0
	back.modulate.a = 0

func reveal_from_black(seconds = 2.0):
	show()
	if reveal_tween: reveal_tween.kill()
	revealing = true
	fade = 1
	front.modulate.a = 0
	back.modulate.a = 0
	reveal_tween = create_tween()
	reveal_tween.tween_property(front,"modulate:a",1.0,seconds)
	reveal_tween.finished.connect(func(): revealing = false)

func shutdown():
	set_process(false)
	if reveal_tween: reveal_tween.kill(); reveal_tween = null
	if shot_tween: shot_tween.kill(); shot_tween = null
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
	var name = "tower_night"
	target_anchor = Vector2(.5,.5)
	target_scale = 1.06
	match game.phase:
		"opening":
			if is_instance_valid(game.opening):
				var shot = OPENING_SHOTS[game.opening.shot_id]
				name = shot[0]
				target_scale = shot[1]
				target_anchor = shot[2]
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
			if game.focus == "west": target_anchor.x = .44
			elif game.focus == "east": target_anchor.x = .57
			elif game.focus == "town": target_anchor.y = .55
		"dawn", "ending":
			name = "village_dawn"
			target_scale = 1.07
			target_anchor = Vector2(.51,.49)
	_change(name)

func target_position(action: String) -> Vector2:
	var point: Vector2
	if action == "drum": point = Vector2(.925,.745)
	elif action == "west" and current == "harbor_dusk": point = Vector2(.3,.75)
	elif action == "west": return get_viewport_rect().size*Vector2(.1,.46)
	else: point = Vector2(.54,.54)
	return front.position + point*front.size

func _notification(what):
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED]: last_tick = Time.get_ticks_msec()

func _process(delta):
	# Use the engine clock, shared with sound and fixed-frame recordings.
	_shot()
	var reduced = bool(game.settings.reduced_motion)
	if not reduced: time += delta
	fade = minf(1, fade+delta/maxf(.01,fade_duration))
	if not revealing:
		front.modulate.a = smoothstep(0.0,1.0,fade)
		# Keep the outgoing image opaque underneath. Fading both layers against
		# black caused a dark dip halfway through the normal alpha composition.
		back.modulate.a = 1.0 if fade < 1.0 else 0.0
	var factor = 1.0 if reduced else 1.0-exp(-delta*1.6)
	if game.phase != "opening":
		shot_scale = lerpf(shot_scale,target_scale,factor)
		shot_anchor = shot_anchor.lerp(target_anchor,factor)
	var size = get_viewport_rect().size
	front.size = size*shot_scale
	var pos = size*shot_offset if game.phase == "opening" else size*.5-shot_anchor*front.size
	pos.x = clampf(pos.x,size.x-front.size.x,0)
	pos.y = clampf(pos.y,size.y-front.size.y,0)
	var stationary = game.phase == "opening" and is_instance_valid(game.opening) and game.opening.shot_id == "title"
	if not reduced and not stationary: pos += Vector2(sin(time*.12)*2.0,cos(time*.15)*1.0)
	front.position = pos
	if back.size.x < 1: back.size = size*1.06; back.position = -size*.03
	if game.world.pulse > last_pulse+.2: hit_time = time
	last_pulse = game.world.pulse
	var impact = maxf(0,1.0-(time-hit_time)*2.7)
	for image in [front,back]:
		image.material.set_shader_parameter("low_quality",bool(game.settings.low_quality))
		image.material.set_shader_parameter("clock",time)
		image.material.set_shader_parameter("motion",0.0 if reduced else motion_scale)
		image.material.set_shader_parameter("impact",impact)
	queue_redraw()

func apply_quality():
	for image in [front,back]:
		if is_instance_valid(image): image.material.set_shader_parameter("low_quality",bool(game.settings.low_quality))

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
	var director_strike = game.opening is WatchDirector and game.opening.step in ["trial_result","result"] and age>=0 and age<.8
	if (game.phase != "opening" or director_strike) and (drum_scene or (age >= 0 and age < .8)):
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
