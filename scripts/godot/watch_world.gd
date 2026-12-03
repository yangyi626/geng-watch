class_name WatchWorld
extends Node3D
## Native coastal watchtower. All geometry is editable, generated from authored meshes.

var camera: Camera3D
var environment: Environment
var moonlight: DirectionalLight3D
var sky_material: ShaderMaterial
var water_material: ShaderMaterial
var materials = {}
var windows = {}
var window_lights = []
var lantern_lights = []
var residents = {}
var smoke_nodes = []
var boats = []
var drum: Node3D
var mallet: Node3D
var time = 0.0
var dawn = 0.0
var dawn_target = 0.0
var focus_direction = "sea"
var mode = "menu"
var reduced_motion = false
var low_quality = false
var camera_target = Vector3(0.0, 4.5, -25.0)
var camera_position = Vector3(-0.4, 5.25, 5.5)
var prologue_person: Node3D
var prologue_leaving = false
var prologue_walk = 0.0
var prologue_tick = Time.get_ticks_msec()
var cinematic_time = 0.0
var cinematic_outcome = "quiet"
var dawn_props: Node3D
var morning_actor = ""
var rng = RandomNumberGenerator.new()
var torch: OmniLight3D
var pulse = 0.0

func _ready():
	rng.seed = 20261203
	_materials()
	_environment()
	_coast()
	_tower()
	_village()
	_dock()
	_distant_land()
	_camera()
	set_process(true)

func _mat(color: Color, roughness = 0.9, metallic = 0.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

func _pbr(name: String, tint = Color.WHITE, scale_uv = 1.0) -> StandardMaterial3D:
	var m = _mat(tint)
	m.albedo_texture = load("res://assets/textures/%s.png" % name)
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/%s_normal.png" % name)
	m.normal_scale = 0.32
	m.roughness_texture = load("res://assets/textures/%s_roughness.png" % name)
	m.uv1_scale = Vector3.ONE * scale_uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _materials():
	for name in ["masonry", "stone", "wood", "plaster", "tiles", "leather", "paper"]:
		materials[name] = _pbr(name)
	materials["darkwood"] = _pbr("wood", Color(0.41, 0.34, 0.26))
	materials["redwood"] = _pbr("wood", Color(0.65, 0.28, 0.18))
	materials["iron"] = _mat(Color(0.12, 0.14, 0.13), 0.53, 0.65)
	materials["bronze"] = _mat(Color(0.39, 0.27, 0.12), 0.5, 0.65)
	materials["rope"] = _mat(Color(0.33, 0.27, 0.16))
	materials["ground"] = _pbr("stone", Color(0.43, 0.48, 0.42), 14)
	materials["cloth"] = _mat(Color(0.36, 0.16, 0.105))
	materials["waterline"] = _mat(Color(0.05, 0.11, 0.10), 0.5)
	materials["skin"] = _mat(Color(0.42, 0.32, 0.23))
	var fire = _mat(Color(1.0, 0.55, 0.18))
	fire.emission_enabled = true
	fire.emission = Color(1.0, 0.39, 0.08)
	fire.emission_energy_multiplier = 2.4
	materials["fire"] = fire
	var flame = _mat(Color(0.9, 0.5, 0.12, 0.23))
	flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.emission_enabled = true
	flame.emission = Color(1.0, 0.37, 0.06)
	materials["halo"] = flame

func _mesh(mesh: Mesh, pos: Vector3, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var obj = MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = material
	obj.position = pos
	parent.add_child(obj)
	return obj

func _box(pos: Vector3, size: Vector3, material: Material, parent: Node3D = self):
	var m = BoxMesh.new()
	m.size = size
	return _mesh(m, pos, material, parent)

func _cylinder(pos: Vector3, radius: float, height: float, material: Material, parent: Node3D = self, top_radius = -1.0):
	var m = CylinderMesh.new()
	m.top_radius = radius if top_radius < 0 else top_radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 32
	return _mesh(m, pos, material, parent)

func _sphere(pos: Vector3, radius: float, material: Material, parent: Node3D = self):
	var m = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2
	m.radial_segments = 16
	m.rings = 8
	return _mesh(m, pos, material, parent)

func _beam(a: Vector3, b: Vector3, radius: float, material: Material, parent: Node3D = self):
	var obj = _cylinder((a + b) * 0.5, radius, a.distance_to(b), material, parent)
	var direction = (b - a).normalized()
	if absf(direction.dot(Vector3.UP)) < 0.999:
		obj.quaternion = Quaternion(Vector3.UP, direction)
	return obj

func _torus(pos: Vector3, radius: float, thickness: float, material: Material, parent: Node3D = self):
	var m = TorusMesh.new()
	m.inner_radius = radius - thickness
	m.outer_radius = radius + thickness
	m.rings = 48
	m.ring_segments = 8
	return _mesh(m, pos, material, parent)

func _environment():
	var we = WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	sky_material = ShaderMaterial.new()
	sky_material.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_material
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.32, 0.44, 0.51)
	environment.ambient_light_energy = 0.24
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.09, 0.16, 0.19)
	environment.fog_light_energy = 0.65
	environment.fog_density = 0.0038
	environment.fog_sky_affect = 0.12
	we.environment = environment
	add_child(we)
	moonlight = DirectionalLight3D.new()
	moonlight.rotation_degrees = Vector3(-31, -29, 0)
	moonlight.light_color = Color(0.57, 0.72, 0.80)
	moonlight.light_energy = 0.58
	moonlight.shadow_enabled = true
	moonlight.directional_shadow_max_distance = 100
	moonlight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moonlight.shadow_bias = 0.1
	add_child(moonlight)

func _coast():
	water_material = ShaderMaterial.new()
	water_material.shader = load("res://shaders/water.gdshader")
	var water = PlaneMesh.new()
	water.size = Vector2(600, 550)
	water.subdivide_width = 150
	water.subdivide_depth = 140
	_mesh(water, Vector3(0, -1.1, -165), water_material)
	_box(Vector3(0, -1.6, 65), Vector3(150, 3.0, 130), materials.ground)
	# Shoreline blocks fade into the tide, with nonuniform stone contours.
	for i in range(42):
		var x = (i - 21) * 3.4
		var rock = _sphere(Vector3(x, -0.3, -2.8 + rng.randf_range(-1.8, 1.2)), rng.randf_range(1.4, 2.8), materials.stone)
		rock.scale = Vector3(1.3, .8, 1)
		rock.rotation_degrees = Vector3(rng.randf_range(-20,20), rng.randf()*180, 0)
	# Coastal wall and capstones.
	_box(Vector3(0, 0.65, 0.1), Vector3(126, 3.3, 1.5), materials.masonry)
	_box(Vector3(0, 2.35, 0.1), Vector3(126, .22, 1.8), materials.stone)
	for x in range(-60, 61, 3):
		_box(Vector3(x, 2.82, 0.1), Vector3(1.8, .8, 1.6), materials.masonry)
	# Narrow lantern-lit cobbled lane to the village.
	_box(Vector3(0, .04, 26), Vector3(5.8, .08, 50), materials.stone)
	for i in range(11):
		_box(Vector3(0, .14 + i * .22, 9.2 - i * .48), Vector3(4, .24, .5), materials.masonry)

func _tower():
	_box(Vector3(0, 1.2, 2), Vector3(12.5, 3.9, 11.8), materials.masonry)
	_box(Vector3(0, 3.2, 2), Vector3(13, .26, 12.2), materials.stone)
	# Individual flags give depth to the foreground floor.
	for x in range(-5, 6, 2):
		for z in range(-3, 8, 2):
			var stone = _box(Vector3(x, 3.36 + rng.randf_range(-.025,.015), z), Vector3(1.96,.10,1.96), materials.stone)
			stone.rotation.y = rng.randf_range(-.01,.01)
	for x in [-6.1, 6.1]:
		_box(Vector3(x, 3.86, 1.4), Vector3(.56, 1.0, 11.3), materials.masonry)
		_box(Vector3(x, 4.43, 1.4), Vector3(.66, .15, 11.6), materials.stone)
		for z in [-3.4, -.4, 2.6, 5.6]:
			_box(Vector3(x, 4.65, z), Vector3(.65,.5,1.25), materials.masonry)
	_box(Vector3(0, 3.85, -3.9), Vector3(12.4, .8, .6), materials.masonry)
	_box(Vector3(0, 4.29, -3.9), Vector3(12.6, .15, .73), materials.stone)
	for x in [-5, -2.5, 0, 2.5, 5]:
		_box(Vector3(x, 4.58, -3.9), Vector3(1.4, .5, .65), materials.masonry)
	# Shelter. Rain-worn timber columns, braces and carved brackets.
	for x in [-4.8,4.8]:
		for z in [1.8,7.2]:
			_cylinder(Vector3(x,3.53,z), .35,.32,materials.stone)
			_cylinder(Vector3(x,5.34,z), .18,3.55,materials.darkwood)
			_box(Vector3(x,7.03,z),Vector3(.6,.18,.56),materials.wood)
			_beam(Vector3(x,6.2,z),Vector3(x + (-.9 if x>0 else .9),7.1,z),.09,materials.darkwood)
	_roof(Vector3(0,7.2,4.6), 11.2, 7.5, self)
	# Aged barrel drum, hide stretched over timber, two brass-studded rims.
	drum = Node3D.new()
	drum.name = "WatchDrum"
	drum.position = Vector3(2.7, 4.55, -.2)
	drum.rotation_degrees.x = 67
	add_child(drum)
	_cylinder(Vector3.ZERO,1.02,.74,materials.redwood,drum)
	_cylinder(Vector3(0,.39,0),1.045,.035,materials.leather,drum)
	_cylinder(Vector3(0,-.39,0),1.045,.035,materials.leather,drum)
	for h in [-.42,.42]:
		_torus(Vector3(0,h,0),1.04,.048,materials.bronze,drum)
		for i in range(36):
			var a = TAU*i/36
			_sphere(Vector3(sin(a)*.965,h+(.014 if h>0 else -.014),cos(a)*.965),.022,materials.iron,drum)
	for i in range(16):
		var a = TAU*i/16
		_beam(Vector3(sin(a)*1.025,-.32,cos(a)*1.025),Vector3(sin(a+.16)*1.025,.32,cos(a+.16)*1.025),.015,materials.rope,drum)
	for x in [1.92,3.48]:
		_beam(Vector3(x,3.4,-.6),Vector3(x,4.7,.4),.1,materials.darkwood)
		_beam(Vector3(x,3.4,.8),Vector3(x,4.7,-.2),.1,materials.darkwood)
		_box(Vector3(x,3.5,.0),Vector3(.18,.2,1.6),materials.wood)
	mallet = Node3D.new()
	mallet.position = Vector3(3.85,4.23,1.05)
	mallet.rotation_degrees = Vector3(-22,0,-43)
	add_child(mallet)
	_cylinder(Vector3(0,.28,0),.035,.9,materials.wood,mallet)
	_sphere(Vector3(0,.78,0),.085,materials.rope,mallet)
	# Table: watch register, brush, inkwell and an oil lamp.
	_box(Vector3(-3.8,4.06,1.1),Vector3(2.0,.17,1.1),materials.wood)
	for x in [-4.5,-3.1]:
		for z in [.8,1.4]:
			_box(Vector3(x,3.73,z),Vector3(.12,.64,.12),materials.darkwood)
	var book = _box(Vector3(-3.9,4.18,1.1),Vector3(.63,.08,.83),materials.paper)
	book.rotation.y = -.23
	for x in [-4.16,-4.1,-4.04,-3.98,-3.92,-3.86,-3.80,-3.74,-3.68]:
		_box(Vector3(x,4.222,1.1),Vector3(.009,.003,.49),materials.darkwood)
	_beam(Vector3(-3.3,4.19,.65),Vector3(-3.14,4.19,1.14),.012,materials.darkwood)
	_cylinder(Vector3(-3.34,4.2,1.37),.085,.06,materials.iron)
	_lantern(Vector3(-4.15,4.2,.75),.45,true)
	# Hanging lantern to the right, close enough to reveal leather grain.
	_lantern(Vector3(4.6,5.7,1.8),.95,true)
	# Rope coils and a water bucket.
	for i in range(4):
		_torus(Vector3(-4.4,3.49+i*.016,3.0),.17+i*.028,.022,materials.rope)
	_cylinder(Vector3(-4.9,3.68,3.9),.25,.45,materials.wood,self,.29)
	_torus(Vector3(-4.9,3.86,3.9),.285,.018,materials.iron)

func _roof(pos: Vector3, width: float, depth: float, parent: Node3D):
	var ridge = .84
	for side in [-1,1]:
		var roof = _box(pos+Vector3(side*width*.25,ridge*.46,0),Vector3(width*.53,.16,depth),materials.tiles,parent)
		roof.rotation.z = side * -.15
		# Eaves and individual raised tile ridges catch the moonlight.
		for z in range(int(depth/.36)+1):
			var zz = pos.z-depth*.5+z*.36
			_beam(Vector3(pos.x+side*.08,pos.y+.9,zz),Vector3(pos.x+side*(width*.5-.2),pos.y+.1,zz),.035,materials.tiles,parent)
		_box(pos+Vector3(side*width*.51,.06,0),Vector3(.15,.16,depth+.25),materials.darkwood,parent)
	_beam(pos+Vector3(0,.91,-depth*.52),pos+Vector3(0,.91,depth*.52),.13,materials.tiles,parent)
	for side in [-1,1]:
		_beam(pos+Vector3(0,.91,side*depth*.5),pos+Vector3(0,1.15,side*(depth*.5+.3)),.07,materials.tiles,parent)

func _lantern(pos: Vector3, size: float, light_on = true, parent: Node3D = self):
	var lantern = Node3D.new()
	lantern.position = pos
	lantern.scale = Vector3.ONE*size
	parent.add_child(lantern)
	_box(Vector3(0,0,0),Vector3(.35,.48,.35),materials.paper,lantern)
	for y in [-.28,.28]:
		_box(Vector3(0,y,0),Vector3(.44,.07,.44),materials.darkwood,lantern)
	for x in [-.18,.18]:
		for z in [-.18,.18]:
			_box(Vector3(x,0,z),Vector3(.024,.52,.024),materials.darkwood,lantern)
	_beam(Vector3(0,.3,0),Vector3(0,.64,0),.012,materials.iron,lantern)
	_cylinder(Vector3(0,-.02,0),.05,.26,materials.fire,lantern)
	if light_on:
		var light = OmniLight3D.new()
		light.light_color = Color(1.0,.52,.22)
		light.light_energy = 1.9
		light.omni_range = 7.0
		light.omni_attenuation = 1.3
		light.shadow_enabled = size > .7
		lantern.add_child(light)
		lantern_lights.append(light)
		if size > .7: torch = light
	return lantern

func _village():
	var people = WatchRules.story().RESIDENTS
	for i in range(20):
		var col = i % 5
		var row = floori(i / 5.0)
		var x = [-17.0,-9.0,8.0,16.0,24.0][col]
		var z = 14.0 + row*8.5
		var house = Node3D.new()
		house.position = Vector3(x,0,z)
		house.rotation.y = rng.randf_range(-.07,.07)
		add_child(house)
		_box(Vector3(0,1.7,0),Vector3(5.8,3.4,5.3),materials.plaster,house)
		_box(Vector3(0,.4,0),Vector3(5.95,.8,5.4),materials.masonry,house)
		for xx in [-2.8,0,2.8]:
			_box(Vector3(xx,1.7,-2.71),Vector3(.13,3.4,.14),materials.darkwood,house)
		_box(Vector3(0,2.95,-2.72),Vector3(5.9,.14,.16),materials.darkwood,house)
		# Door faces the tower; names correspond to the actual twenty residents.
		_box(Vector3(-.7,1.16,-2.73),Vector3(1.28,2.3,.12),materials.darkwood,house)
		for xx in [-1.29,-.09]:
			_box(Vector3(xx,1.2,-2.81),Vector3(.1,2.5,.09),materials.wood,house)
		_box(Vector3(-.7,2.4,-2.82),Vector3(1.52,.13,.12),materials.wood,house)
		_sphere(Vector3(-.38,1.13,-2.83),.04,materials.bronze,house)
		_box(Vector3(-.7,.1,-3),Vector3(1.7,.2,.65),materials.stone,house)
		var pane_mat = _mat(Color(.48,.26,.09))
		pane_mat.emission_enabled = true
		pane_mat.emission = Color(.83,.33,.06)
		pane_mat.emission_energy_multiplier = 1.2
		var pane = _box(Vector3(1.45,1.75,-2.74),Vector3(1.04,1.05,.05),pane_mat,house)
		windows[people[i].id] = pane_mat
		for xx in [1,1.23,1.46,1.69,1.92]:
			_box(Vector3(xx,1.75,-2.79),Vector3(.025,1.1,.04),materials.darkwood,house)
		for yy in [1.22,1.75,2.28]:
			_box(Vector3(1.46,yy,-2.79),Vector3(1.08,.025,.04),materials.darkwood,house)
		_roof(Vector3(0,3.25,0),6.7,6.4,house)
		_box(Vector3(2.0,3.6,1.3),Vector3(.5,1.9,.6),materials.masonry,house)
		_lantern(Vector3(-1.8,2.25,-2.95),.45,i in [1,2,6],house)
		# Clay storage jar and stacked firewood.
		_cylinder(Vector3(2.5,.45,-3.0),.32,.9,materials.stone,house,.22)
		for k in range(4):
			var log_obj = _cylinder(Vector3(-2.3,.17+k*.12,-2.9),.09,.6,materials.wood,house)
			log_obj.rotation.z = PI*.5
		residents[people[i].id] = house
	# Well and alley behind the first houses.
	_cylinder(Vector3(-4,.45,24),1.0,.9,materials.masonry)
	_cylinder(Vector3(-4,.92,24),.8,.04,materials.waterline)
	_torus(Vector3(-4,.92,24),.91,.14,materials.stone)
	for x in [-5.1,-2.9]:
		_box(Vector3(x,1.7,24),Vector3(.13,3.4,.15),materials.darkwood)
	_box(Vector3(-4,3.35,24),Vector3(2.6,.18,.2),materials.wood)
	_beam(Vector3(-4,3.3,24),Vector3(-4,.95,24),.015,materials.rope)
	# People appear only in the morning. Quiet, distant silhouettes keep attention on text.
	for i in range(6):
		var person = _villager(Vector3(-2.7+(i%2)*5.5,0,16+i*4.5),i)
		person.visible = false
		person.name = "DawnVillager%d" % i
		residents["figure%d" % i] = person

func _villager(pos: Vector3, index: int) -> Node3D:
	var person = Node3D.new()
	person.position = pos
	add_child(person)
	var robe = _mat([Color(.16,.21,.22),Color(.29,.24,.18),Color(.24,.28,.23)][index%3])
	_cylinder(Vector3(0,.74,0),.29,1.15,robe,person,.21)
	_sphere(Vector3(0,1.48,0),.145,materials.skin,person)
	var hair = _sphere(Vector3(0,1.54,.024),.15,materials.darkwood,person)
	hair.scale = Vector3(1,.6,1)
	for side in [-1,1]:
		_beam(Vector3(side*.2,1.18,0),Vector3(side*.27,.63,-.08),.08,robe,person)
		_box(Vector3(side*.12,.08,0),Vector3(.14,.15,.32),materials.darkwood,person)
	return person

func _dock():
	# West quay, two fishing vessels and neutral navigation lamps.
	for i in range(18):
		_box(Vector3(-20,-.05,-3-i*1.15),Vector3(3.4,.17,1.08),materials.wood)
	for z in [-4,-9,-14,-19,-23]:
		for x in [-21.5,-18.5]:
			_cylinder(Vector3(x,-.9,z),.15,3.8,materials.darkwood)
	_lantern(Vector3(-21.6,1.0,-18),.7,true)
	for i in range(3):
		var boat = Node3D.new()
		boat.position = [Vector3(-24,-.75,-19),Vector3(-18,-.75,-29),Vector3(21,-.75,-45)][i]
		boat.rotation.y = -.4+i*.6
		add_child(boat)
		var hull = _sphere(Vector3.ZERO,1,materials.darkwood,boat)
		hull.scale = Vector3(.9,.38,3.0)
		_box(Vector3(0,.24,0),Vector3(1.25,.12,4.1),materials.wood,boat)
		for z in [-1.3,0,1.3]:
			_box(Vector3(0,.48,z),Vector3(1.7,.1,.29),materials.darkwood,boat)
		_beam(Vector3(-.5,.4,.2),Vector3(1.8,.65,-1.9),.04,materials.wood,boat)
		if i == 0:
			_beam(Vector3(0,.4,.6),Vector3(0,3.3,.6),.055,materials.darkwood,boat)
			var sail = _box(Vector3(.42,2.5,.6),Vector3(.8,.45,.025),materials.cloth,boat)
		_lantern(Vector3(0,.8,-1.3),.45,false,boat)
		boats.append(boat)
	# Fishing net stretched on a frame.
	for x in [-23,-20]:
		_beam(Vector3(x,.0,-5),Vector3(x,2.2,-5),.065,materials.darkwood)
	for i in range(13):
		_beam(Vector3(-23+i*.25,.4,-5),Vector3(-23+i*.25,2,-5),.006,materials.rope)
	for i in range(8):
		_beam(Vector3(-23,.4+i*.2,-5),Vector3(-20,.4+i*.2,-5),.006,materials.rope)

func _distant_land():
	for i in range(18):
		var x = rng.randf_range(-150,140)
		var z = rng.randf_range(-200,-130)
		var island = _sphere(Vector3(x,-4,z),rng.randf_range(12,28),materials.ground)
		island.scale = Vector3(2.1,rng.randf_range(.25,.53),1)
	for i in range(14):
		var rock = _sphere(Vector3(25+i*2.3,-.7,-20-i*2.4),rng.randf_range(1,3.6),materials.stone)
		rock.scale = Vector3(1.6,1,1)
	# Mist banks are transparent meshes, not volumetric fog (works on web/mobile).
	var mist = StandardMaterial3D.new()
	mist.albedo_texture = load("res://assets/textures/mist.png")
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.cull_mode = BaseMaterial3D.CULL_DISABLED
	mist.no_depth_test = false
	for i in range(9):
		var quad = QuadMesh.new()
		quad.size = Vector2(55,7)
		var obj = _mesh(quad,Vector3(rng.randf_range(-85,80),rng.randf_range(.3,2.2),-25-i*12),mist)
		smoke_nodes.append(obj)

func _camera():
	camera = Camera3D.new()
	camera.fov = 62
	camera.near = .08
	camera.far = 500
	camera.position = camera_position
	add_child(camera)
	camera.look_at(camera_target)
	camera.current = true
	var listener = AudioListener3D.new()
	camera.add_child(listener)
	listener.make_current()

func set_focus(direction: String):
	focus_direction = direction

func set_mode(next_mode: String):
	mode = next_mode
	prologue_tick = Time.get_ticks_msec()
	if is_instance_valid(prologue_person): prologue_person.visible = mode == "prologue"
	dawn_target = 1.0 if mode == "dawn" else 0.0
	if mode == "dawn": cinematic_time = 0
	else:
		if is_instance_valid(dawn_props): dawn_props.hide()
		for key in residents:
			if key.begins_with("figure"): residents[key].hide()
	if mode == "ending": dawn_target = 0.65
	if mode == "prologue": dawn_target = .08

func begin_prologue():
	set_mode("prologue")
	update_town(WatchRules.create_run("before-the-watch"))
	if not is_instance_valid(prologue_person):
		prologue_person = _villager(Vector3(-4.1,3.62,.7), 1)
		prologue_person.name = "ChenBo"
	prologue_person.position = Vector3(-4.1,3.62,.7)
	prologue_person.rotation_degrees.y = 180
	prologue_person.show()
	prologue_leaving = false
	prologue_walk = 0

func depart_prologue():
	prologue_leaving = true
	prologue_walk = 0

func prologue_target(action: String) -> Vector3:
	if action == "drum": return drum.global_position
	return Vector3(-24,2.1,-24) if action == "west" else Vector3(0,2,-35)

func update_town(state: Dictionary):
	for p in state.residents:
		if windows.has(p.id):
			windows[p.id].emission_energy_multiplier = 1.3 if p.alive else 0.0
			windows[p.id].albedo_color = Color(.48,.26,.09) if p.alive else Color(.045,.054,.052)
	for i in range(6):
		residents["figure%d" % i].visible = mode == "dawn" and i < mini(6,WatchRules.alive(state).size()/3)

func prepare_dawn(state: Dictionary, report: Dictionary, at: float = 0):
	cinematic_outcome = report.outcome
	cinematic_time = at
	if at > 0: dawn = minf(1, at * .18)
	morning_actor = report.morning.get("actor", "stone" if not report.morning.choices.is_empty() else "")
	update_town(state)
	if is_instance_valid(dawn_props):
		remove_child(dawn_props)
		dawn_props.queue_free()
	dawn_props = Node3D.new()
	add_child(dawn_props)
	# Consequences appear only after resolution. Each lost household is dark,
	# marked with a mourning cloth, broken timber and an individual lantern.
	var mourning = _mat(Color(.48, .49, .41))
	for i in range(report.lost.size()):
		var p = report.lost[i]
		var house = residents[p.id]
		var pos = house.position
		_box(pos + Vector3(-.7, 2.5, -2.9), Vector3(1.2,.38,.07), mourning, dawn_props)
		var timber = _box(pos + Vector3(1.1,.25,-3.4), Vector3(2.4,.17,.22), materials.darkwood, dawn_props)
		timber.rotation_degrees.y = 25 + i * 13
		_lantern(Vector3(-5.1 + i * .48, .28, 22.5), .3, false, dawn_props)
	if cinematic_outcome == "defended":
		for x in [-2.7, 2.7]:
			_box(Vector3(x,6.6,-2.5),Vector3(.07,2.5,.07),materials.wood,dawn_props)
			_box(Vector3(x+.36,7.1,-2.5),Vector3(.7,.95,.03),materials.cloth,dawn_props)
	for i in range(6):
		var person = residents["figure%d" % i]
		person.position = Vector3(-2.7+(i%2)*5.5,0,16+floori(i/2.0)*4.5)
		person.rotation = Vector3.ZERO
		if cinematic_outcome == "breach":
			person.position = Vector3(-1.8+(i%3)*.9,0,21.2+floori(i/3.0)*1.3)
		elif cinematic_outcome == "false-alarm":
			person.position = Vector3(-2.5+i,0,11.5+(i%2))
		elif cinematic_outcome == "defended":
			person.position = Vector3(-2.7+(i%2)*5.4,0,11+floori(i/2.0)*2.8)

func strike_drum():
	pulse = 1.0

func set_quality(low: bool, reduced: bool):
	low_quality = low
	reduced_motion = reduced
	moonlight.shadow_enabled = not low
	for light in lantern_lights: light.shadow_enabled = not low and light == torch
	for obj in smoke_nodes: obj.visible = not low
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	# Scale only the 3D buffer so text and controls stay at window resolution.
	get_viewport().scaling_3d_scale = 0.7 if low else 1.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if low else Environment.REFLECTION_SOURCE_SKY
	water_material.set_shader_parameter("motion",0.0 if reduced else 1.0)

func _notification(what):
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED]: prologue_tick = Time.get_ticks_msec()

func _process(delta):
	if mode == "prologue":
		var now = Time.get_ticks_msec()
		delta = maxf(0, (now - prologue_tick)/1000.0)
		prologue_tick = now
	time += delta
	if mode == "prologue" and prologue_leaving and is_instance_valid(prologue_person):
		prologue_walk = minf(6.0, prologue_walk + delta)
		prologue_person.position = Vector3(-4.1,3.62,.7).lerp(Vector3(-4.1,2.5,8),prologue_walk/6.0)
	dawn = move_toward(dawn,dawn_target,delta*.18)
	sky_material.set_shader_parameter("clock",time if not reduced_motion else 0.0)
	sky_material.set_shader_parameter("dawn",dawn)
	water_material.set_shader_parameter("clock",time)
	water_material.set_shader_parameter("dawn",dawn)
	moonlight.light_color = Color(.57,.72,.8).lerp(Color(.98,.90,.76),dawn)
	moonlight.light_energy = lerpf(.58,1.35,dawn)
	environment.ambient_light_color = Color(.32,.44,.51).lerp(Color(.55,.61,.65),dawn)
	environment.ambient_light_energy = lerpf(.24,.55,dawn)
	environment.fog_light_color = Color(.09,.16,.19).lerp(Color(.30,.34,.37),dawn)
	if torch and not reduced_motion: torch.light_energy = 1.85+sin(time*7.2)*.08+sin(time*12.1)*.05
	if not reduced_motion:
		for i in range(boats.size()):
			boats[i].position.y = -.75+sin(time*.71+i)*.08
			boats[i].rotation.z = sin(time*.63+i)*.018
	if pulse > 0:
		pulse = maxf(0,pulse-delta*2)
		mallet.rotation_degrees.x = -22+sin(pulse*PI)*37
	var target = Vector3(0,4.1,-28)
	var pos = Vector3(-.4,5.25,5.5)
	if mode == "menu":
		pos = Vector3(-1.6,5.5,6.8)
		target = Vector3(1.4,4.5,-24)
	elif mode == "dawn":
		cinematic_time += delta
		var t = cinematic_time
		var shot_time = (0.0 if t < 6 else (6.0 if t < 14 else 14.0)) if reduced_motion else t
		if t < 6:
			if cinematic_outcome == "quiet":
				pos = Vector3(-11+shot_time*.09,4.8,-7)
				target = Vector3(-20,0,-21)
			elif cinematic_outcome == "defended":
				pos = Vector3(9,7.5,9+shot_time*.06)
				target = Vector3(0,5,-2.5)
			else:
				pos = Vector3(-2,3.8,7+shot_time*.1)
				target = Vector3(-9,1.7,14)
		elif t < 14:
			pos = Vector3(1,3.1,9+(shot_time-6)*.09)
			target = Vector3(-4,1.1,23) if cinematic_outcome == "breach" else Vector3(7,1.7,15)
		else:
			pos = Vector3(1,2.4,15+(shot_time-14)*.06)
			target = Vector3(-3,1.2,23) if cinematic_outcome == "breach" else Vector3(0,1.2,21)
	elif mode == "ending":
		pos = Vector3(-.5,6.9,7)
		target = Vector3(0,3.8,-35)
	elif focus_direction == "west": target = Vector3(-24,2.1,-24)
	elif focus_direction == "east": target = Vector3(32,2,-32)
	elif focus_direction == "town": target = Vector3(0,1.8,25)
	elif mode == "prologue" and focus_direction == "lamp": target = Vector3(-3.1,4.2,1.1)
	elif mode == "prologue" and focus_direction == "drum": target = drum.global_position
	if mode == "dark":
		target = Vector3(0,4.1,-28)
	var factor = 1.0 if reduced_motion else 1.0-exp(-delta*2.5)
	camera_position = camera_position.lerp(pos,factor)
	camera_target = camera_target.lerp(target,factor)
	camera.position = camera_position
	camera.look_at(camera_target)
