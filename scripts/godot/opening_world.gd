class_name OpeningWorld
extends Node3D
## A watchtower made entirely from meshes, lights and shaders, with no image assets.

var camera: Camera3D
var lamp: Node3D
var light: OmniLight3D
var chen: Node3D
var mallet: Node3D
var head: MeshInstance3D
var sea: ShaderMaterial
var environment: Environment
var moonlight: DirectionalLight3D
var shot = "lamp"
var shot_age = 0.0
var clock = 0.0
var impact = -10.0
var morning = 0.0
var leaving = -1.0
var at_window = false
var reduced = false

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var world = WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("07121d")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("758caa")
	environment.ambient_light_energy = .35
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("0b1c29")
	environment.fog_density = .008
	world.environment = environment
	add_child(world)
	moonlight = DirectionalLight3D.new()
	moonlight.rotation_degrees = Vector3(-28,-35,0)
	moonlight.light_color = Color("9bb9d1")
	moonlight.light_energy = .7
	add_child(moonlight)
	var wood = _material("302b24")
	var pale_wood = _material("60503a")
	var stone = _material("394049")
	for i in range(25):
		_box(self,Vector3(-4.5+i*.375,-.1,0),Vector3(.36,.2,9), wood if i%3 else pale_wood)
	for x in [-4.2,4.2]:
		for z in [-3.9,3.9]:
			_box(self,Vector3(x,1.8,z),Vector3(.24,3.6,.24),wood)
		_box(self,Vector3(x,3.65,0),Vector3(.33,.3,8.6),wood)
	for z in [-3.9,3.9]: _box(self,Vector3(0,3.65,z),Vector3(8.6,.3,.33),wood)
	for x in [-4.0,4.0]:
		_box(self,Vector3(x,.8,-1),Vector3(.2,1.6,6.1),stone)
	_box(self,Vector3(0,.48,-3.9),Vector3(8,.95,.3),stone)
	for x in range(-4,5):
		_box(self,Vector3(x,.97,-3.9),Vector3(.55,.6,.5),stone)
	# Lattice windows frame the sea rather than becoming a flat backdrop.
	for x in [-2.9,-1.8,-.7,.4,1.5,2.6]:
		_box(self,Vector3(x,2.25,-4),Vector3(.055,2.55,.06),wood)
	for y in [1.1,2.6,3.4]: _box(self,Vector3(0,y,-4),Vector3(7,.05,.06),wood)
	_box(self,Vector3(-1.9,.86,-.7),Vector3(1.5,.16,1.05),stone)
	for x in [-2.4,-1.4]: _box(self,Vector3(x,.42,-.7),Vector3(.15,.84,.65),stone)
	var drum = Node3D.new()
	add_child(drum)
	drum.position = Vector3(.4,1.05,.3)
	_cylinder(drum,Vector3.ZERO,.72,.7,_material("4f2920"))
	for y in [-.31,.31]: _cylinder(drum,Vector3(0,y,0),.745,.055,pale_wood)
	head = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(1.45,1.45)
	head.mesh = plane
	head.position.y = .345
	var mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/opening_drum.gdshader")
	head.material_override = mat
	drum.add_child(head)
	for x in [-.14,.94]:
		_box(self,Vector3(x,.38,.3),Vector3(.13,.76,1.15),wood)
		_box(self,Vector3(x,.13,.3),Vector3(.35,.12,1.5),wood)
	for i in range(16):
		var a = i*TAU/16.0
		_sphere(drum,Vector3(cos(a)*.71,.27,sin(a)*.71),.025,_material("947648"))
	mallet = Node3D.new()
	add_child(mallet)
	mallet.position = Vector3(.65,1.64,1.0)
	mallet.rotation_degrees.z = -18
	_cylinder(mallet,Vector3(0,.15,0),.027,.7,pale_wood)
	_sphere(mallet,Vector3(0,-.24,0),.065,pale_wood)
	lamp = Node3D.new()
	add_child(lamp)
	_cylinder(lamp,Vector3.ZERO,.15,.06,_material("6a522b"))
	_cylinder(lamp,Vector3(0,.13,0),.035,.22,_material("6a522b"))
	_cylinder(lamp,Vector3(0,.25,0),.18,.055,_material("80602c"))
	_sphere(lamp,Vector3(0,.33,0),.04,_material("f7c079",true))
	light = OmniLight3D.new()
	light.position.y = .32
	light.light_color = Color("ffc77c")
	light.light_energy = 2.6
	light.omni_range = 7
	lamp.add_child(light)
	lamp.position = Vector3(-2.2,1.35,-.6)
	chen = _person()
	chen.position = Vector3(-2.6,0,-1.1)
	add_child(chen)
	# Simple distant coast, mooring lights, and a moving moonlit ocean.
	var water = MeshInstance3D.new()
	var mesh = PlaneMesh.new()
	mesh.size = Vector2(500,500)
	water.mesh = mesh
	water.position = Vector3(0,-2.9,-100)
	sea = ShaderMaterial.new()
	sea.shader = load("res://shaders/opening_sea.gdshader")
	water.material_override = sea
	add_child(water)
	_sphere(self,Vector3(5,17,-90),2.0,_material("a7c0d2",true))
	for i in range(8):
		var b = _box(self,Vector3(-22-i*3,-1.8,-19-i*.3),Vector3(2,.4,4),wood)
		if i%2 == 0:
			_sphere(b,Vector3(0,.7,0),.12,_material("c49a50",true))
	camera = Camera3D.new()
	camera.position = Vector3(1.6,2.3,3.0)
	camera.fov = 50
	add_child(camera)
	camera.current = true
	camera.look_at(Vector3(-1.2,1.15,-.5))

func _material(hex: String, emissive = false) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = .95
	if emissive:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = Color(hex)
	return m

func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)
	return node

func _cylinder(parent: Node, pos: Vector3, radius: float, height: float, mat: Material):
	var node = MeshInstance3D.new()
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 48
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)

func _sphere(parent: Node, pos: Vector3, radius: float, mat: Material):
	var node = MeshInstance3D.new()
	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius*2
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	parent.add_child(node)

func _person() -> Node3D:
	var person = Node3D.new()
	var robe = _material("222b30")
	var body = MeshInstance3D.new()
	var mesh = CylinderMesh.new()
	mesh.top_radius = .24
	mesh.bottom_radius = .4
	mesh.height = 1.25
	body.mesh = mesh
	body.material_override = robe
	body.position.y = .78
	person.add_child(body)
	_sphere(person,Vector3(0,1.58,0),.18,_material("918677"))
	_sphere(person,Vector3(0,1.71,.07),.16,_material("666666"))
	_box(person,Vector3(.22,1.1,.16),Vector3(.15,.58,.17),robe)
	return person

func strike(): impact = clock

func set_shot(id: String):
	if shot == id: return
	shot = id
	shot_age = 0

func _process(delta: float):
	clock += delta
	shot_age += delta
	sea.set_shader_parameter("clock", 0.0 if reduced else clock)
	sea.set_shader_parameter("morning",morning)
	head.material_override.set_shader_parameter("impact",maxf(0,1-(clock-impact)/.3))
	mallet.rotation_degrees.x = 28*sin(clampf((clock-impact)/.3,0,1)*PI)
	light.light_energy = 2.6 if reduced else 2.6+sin(clock*3.8)*.06
	if leaving >= 0:
		leaving = minf(8,leaving+delta)
		chen.position = Vector3(-2.7,0,-2.9).lerp(Vector3(-4.7,-1.5,3),leaving/8)
		chen.visible = leaving < 8
	elif at_window:
		chen.position = chen.position.lerp(Vector3(-2.7,0,-2.9),minf(1,delta*.8))
	if shot == "lamp": lamp.position = Vector3(-2.2,1.35,-.6).lerp(Vector3(-1.9,.99,-.7),clampf((shot_age-8)/.5,0,1))
	var pos = Vector3(1.6,2.3,3.0)
	var target = Vector3(-1.2,1.15,-.5)
	var fov = 50.0
	match shot:
		"lamp": pos = pos.lerp(Vector3(1.1,2.15,2.5),clampf(shot_age/8,0,1))
		"sea": pos = Vector3(.5,2.1,1.4); target = Vector3(4,6,-60); fov = 55
		"oar": pos = Vector3(-.8,2.1,1.3); target = Vector3(-25,-.5,-25); fov = 55
		"stick", "duty": pos = Vector3(1.2,2.1,2.35); target = Vector3(.05,1.15,-.35); fov = 50
		"watch", "morning": pos = Vector3(1.3,2.35,3.4); target = Vector3(.5,1.7,-35); fov = 70
	var factor = 1.0 if reduced else 1-exp(-delta*1.8)
	camera.position = camera.position.lerp(pos,factor)
	camera.look_at(camera.position + (target-camera.position).normalized()*10)
	camera.fov = lerpf(camera.fov,fov,factor)
	moonlight.light_energy = lerpf(.7,1.4,morning)
	environment.ambient_light_energy = lerpf(.35,.8,morning)
	environment.background_color = Color("07121d").lerp(Color("8296a3"),morning)
	environment.fog_light_color = Color("0b1c29").lerp(Color("8c9ba4"),morning)
