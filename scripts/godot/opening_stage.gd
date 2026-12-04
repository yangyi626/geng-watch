class_name OpeningWorld
extends Node2D
## Layered flat artwork: canvas zoom, sprite paths and radial ColorRects.
var canvas: Node2D
var chen: Sprite2D
var lamp_glow: ColorRect
var dawn_glow: ColorRect
var west_glow: ColorRect
var sparks: GPUParticles2D
var ripple: ColorRect
var shot = "lamp"
var shot_age = 0.0
var clock = 0.0
var impact = -10.0
var morning = 0.0
var leaving = -1.0
var at_window = false
var reduced = false
var zoom = 1.0
var framing = Vector2.ZERO
var motion: Tween
var actor_motion: Tween
var layers: Array = []

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	canvas = Node2D.new()
	add_child(canvas)
	for kind in ["sky","water","architecture","table"]:
		var layer = OpeningLayer.new()
		layer.world = self
		layer.kind = kind
		canvas.add_child(layer)
		layers.append(layer)
		if kind == "architecture": _actor()
	_light(Vector2(510,820),Vector2(900,650),Color(1,.57,.18),.11)
	lamp_glow = _light(Vector2(510,540),Vector2(820,720),Color(1,.63,.25),.23)
	west_glow = _light(Vector2(177,402),Vector2(115,85),Color(.92,.55,.18),.16)
	dawn_glow = _light(Vector2(-160,420),Vector2(1900,1800),Color(.86,.9,.83),0)
	ripple = ColorRect.new()
	ripple.position = Vector2(1008,528)
	ripple.size = Vector2(392,230)
	ripple.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/opening_ripple.gdshader")
	ripple.material = mat
	canvas.add_child(ripple)
	_particles()
	set_shot("lamp",true)

func _light(center: Vector2, extent: Vector2, color: Color, strength: float) -> ColorRect:
	var rect = ColorRect.new()
	rect.position = center-extent*.5
	rect.size = extent
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/opening_radial.gdshader")
	mat.set_shader_parameter("tint",color)
	mat.set_shader_parameter("strength",strength)
	rect.material = mat
	canvas.add_child(rect)
	return rect

func _actor():
	chen = Sprite2D.new()
	var image = Image.new()
	# Original vector silhouette rasterized for the Sprite2D, no external image.
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="180" height="390" viewBox="0 0 180 390"><path fill="#0c171c" d="M61 88C40 102 34 135 29 173L17 299 40 358 75 361 82 385 106 385 113 359 147 354 151 327 136 164Q132 116 108 91Z"/><path fill="#17242a" d="M65 103Q42 127 45 179L39 308 65 343 85 339 88 134Z"/><path fill="#0a1317" d="m82 191-2 170 19 13 15-8-9-178Z"/><path fill="#928d7d" d="M61 77Q47 45 63 24Q84 7 105 27L113 55 103 88 82 102Z"/><path fill="#a39e8d" d="M58 40Q54 14 76 9L97 11 111 27 103 36 85 29 68 48Z"/><path fill="#465053" d="M61 70 77 79 86 96 96 86 102 72 100 101 83 117 66 96Z"/><path stroke="#867a5d" stroke-opacity=".33" fill="none" d="M57 111Q38 143 37 185L26 293M46 316l18 25M99 124l13 38 7 144"/><path fill="#122025" d="M48 132 19 207 31 225 65 177 73 143Z"/></svg>')
	chen.texture = ImageTexture.create_from_image(image)
	chen.position = Vector2(406,500)
	chen.scale = Vector2(.72,.72)
	canvas.add_child(chen)

func _particles():
	sparks = GPUParticles2D.new()
	sparks.position = Vector2(175,402)
	sparks.amount = 5
	sparks.lifetime = 3
	sparks.visibility_rect = Rect2(-60,-50,120,100)
	var process = ParticleProcessMaterial.new()
	process.gravity = Vector3.ZERO
	process.direction = Vector3(0,-1,0)
	process.initial_velocity_min = 1
	process.initial_velocity_max = 3
	process.scale_min = 1
	process.scale_max = 2
	process.color = Color(.8,.5,.18,.5)
	sparks.process_material = process
	var gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color(1,.7,.3,.8),Color(1,.7,.3,0)])
	var texture = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(1,.5)
	texture.width = 8
	texture.height = 8
	sparks.texture = texture
	canvas.add_child(sparks)

func reset_actor():
	if is_instance_valid(actor_motion): actor_motion.kill()
	at_window = false
	leaving = -1
	chen.position = Vector2(406,500)
	chen.scale = Vector2(.72,.72)
	chen.show()

func strike(): impact = clock

func set_shot(id: String, force = false):
	if shot == id and not force: return
	shot = id
	shot_age = 0
	if is_instance_valid(motion): motion.kill()
	var destination = 1.15 if id in ["lamp","stick","duty"] else (1.0 if id == "sea" else 1.04)
	var offset = Vector2(-80,0) if id == "oar" else Vector2.ZERO
	if reduced: zoom = destination; framing = offset
	else:
		motion = create_tween().set_parallel(true)
		motion.tween_property(self,"zoom",destination,8 if id == "lamp" else 1.0).set_trans(Tween.TRANS_SINE)
		motion.tween_property(self,"framing",offset,1.0).set_trans(Tween.TRANS_SINE)
	if id == "duty" or (id == "watch" and at_window and chen.position.distance_to(Vector2(1110,480)) > 10):
		at_window = true
		if is_instance_valid(actor_motion): actor_motion.kill()
		actor_motion = create_tween().set_parallel(true)
		actor_motion.tween_property(chen,"position",Vector2(1110,480),5).set_trans(Tween.TRANS_SINE)
		actor_motion.tween_property(chen,"scale",Vector2(.62,.62),5)

func _process(delta: float):
	clock += delta
	shot_age += delta
	var viewport = get_viewport_rect().size
	var fit = maxf(viewport.x/1600.0,viewport.y/900.0)
	canvas.scale = Vector2.ONE*fit*zoom
	canvas.position = viewport*.5-Vector2(800,450)*fit*zoom+framing*fit
	chen.visible = leaving < 8 and shot != "sea"
	chen.flip_h = at_window
	chen.modulate = Color(.48,.58,.60) if at_window else Color(.8,.83,.78)
	if leaving >= 0:
		leaving = minf(8,leaving+delta)
		chen.position = Vector2(1110,480).lerp(Vector2(1730,740),smoothstep(0,8,leaving))
		chen.rotation = 0 if reduced else sin(leaving*6)*.012
	var shift = clampf((shot_age-8)/.5,0,1) if shot == "lamp" else 1.0
	lamp_glow.position = Vector2(350,470).lerp(Vector2(510,575),shift)-lamp_glow.size*.5
	lamp_glow.material.set_shader_parameter("strength",.09 if shot == "sea" else .23)
	west_glow.visible = shot in ["oar","watch"]
	sparks.emitting = shot == "oar" and not reduced
	dawn_glow.material.set_shader_parameter("strength",morning*.34)
	var age = clock-impact
	ripple.visible = age >= 0 and age <= .3 and shot != "sea"
	ripple.material.set_shader_parameter("age",age)
	for layer in layers: layer.queue_redraw()
