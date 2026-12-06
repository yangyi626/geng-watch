class_name WatchStreets
extends Control
## Layered morning visits. The asynchronous reply never blocks the scene clock.
signal finished
const ACTOR_IDLE = "ACTOR_IDLE"
const ACTOR_ENGAGED = "ACTOR_ENGAGED"
const ACTOR_SPEAKING = "ACTOR_SPEAKING"
var director: Node
var run: Dictionary = {}
var report: Dictionary = {}
var background: TextureRect
var actor_layer: Control
var detail_layer: Control
var navigation: HBoxContainer
var navigation_frame: PanelContainer
var guide_frame: PanelContainer
var paper: PanelContainer
var speaker: Label
var prose: Label
var hint: Label
var advance_button: Button
var done_button: Button
var gift_button: Button
var footer: PanelContainer
var guide: Label
var mute_status: Label
var current_street = "well_lane"
var actor_state = ACTOR_IDLE
var selected_actor: Dictionary = {}
var pending_reply: Dictionary = {}
var request_id = ""
var actor_age = 0.0
var clock = 0.0
var actors: Dictionary = {}
var props: Array = []
var conversation_source = ""

func setup(owner: Node):
	director = owner
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_process(false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	background = TextureRect.new()
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	actor_layer = Control.new()
	actor_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(actor_layer)
	detail_layer = Control.new()
	detail_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_layer.draw.connect(_draw_details)
	add_child(detail_layer)
	navigation_frame = PanelContainer.new()
	navigation_frame.add_theme_stylebox_override("panel",director.game._style(Color("e6dac1"),Color("927958"),0))
	add_child(navigation_frame)
	navigation = HBoxContainer.new()
	navigation.add_theme_constant_override("separation",12)
	navigation_frame.add_child(navigation)
	for street in DirectorBlackboard.streets().streets:
		var id = str(street.id)
		var button = director.game._button(navigation,street.name,func(): choose_street(id))
		button.add_theme_color_override("font_color",Color("45382a"))
		button.add_theme_color_override("font_hover_color",Color("895c34"))
		button.add_theme_color_override("font_focus_color",Color("895c34"))
		button.custom_minimum_size.y = 52
	paper = PanelContainer.new()
	paper.add_theme_stylebox_override("panel",director.game._style(Color("e6dac1"),Color("927958"),0))
	add_child(paper)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	paper.add_child(column)
	speaker = director.game._text(column,"",24,Color("6c4e32"))
	prose = director.game._text(column,"",25,Color("332c23"))
	prose.custom_minimum_size.y = 105
	hint = director.game._text(column,"轻触窗影或物件，听一段街坊的话。",18,Color("746650"))
	var controls = HBoxContainer.new()
	column.add_child(controls)
	column.remove_child(controls)
	footer = PanelContainer.new()
	footer.add_theme_stylebox_override("panel",director.game._style(Color("e6dac1"),Color("927958"),0))
	add_child(footer)
	footer.add_child(controls)
	guide_frame = PanelContainer.new()
	guide_frame.add_theme_stylebox_override("panel",director.game._style(Color("e6dac1"),Color("927958"),0))
	add_child(guide_frame)
	var guidance = HBoxContainer.new()
	guide_frame.add_child(guidance)
	guide = director.game._text(guidance,"轻触窗影或物件，听一段街坊的话。",20,Color("45382a"))
	guide.autowrap_mode = TextServer.AUTOWRAP_OFF
	guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mute_status = director.game._text(guidance,"静音 · M 恢复",18,Color("45382a"))
	mute_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	advance_button = director.game._button(controls,"听清了 · Space",advance_text)
	gift_button = director.game._button(controls,"鼓楼阶下的豆浆",inspect_gift)
	done_button = director.game._button(controls,"回鼓楼",func(): close(); finished.emit(),true)
	for button in [advance_button,gift_button,done_button]:
		button.add_theme_color_override("font_color",Color("493626"))
		button.add_theme_color_override("font_hover_color",Color("895c34"))
		button.add_theme_color_override("font_focus_color",Color("895c34"))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	director.residents_service.interaction_resolved.connect(_reply)
	resized.connect(_layout)
	hide()

func open(state: Dictionary, outcome: Dictionary):
	run = state
	report = outcome
	show()
	paper.hide()
	choose_street(current_street)

func close():
	hide()
	request_id = ""
	actor_state = ACTOR_IDLE
	selected_actor.clear()
	pending_reply.clear()
	if is_instance_valid(director) and is_instance_valid(director.residents_service):
		director.residents_service.cancel_interaction()

func choose_street(id: String):
	if run.is_empty(): return
	director.residents_service.cancel_interaction()
	request_id = ""
	actor_state = ACTOR_IDLE
	selected_actor.clear()
	pending_reply.clear()
	current_street = id
	for child in actor_layer.get_children(): child.queue_free()
	actors.clear()
	props.clear()
	var definitions = DirectorBlackboard.streets().streets.filter(func(street): return street.id==id)
	if definitions.is_empty(): return
	var street = definitions[0]
	background.texture = load("res://"+street.background)
	guide.text = street.name+" · 轻触窗影或物件，听一段街坊的话。"
	paper.hide()
	speaker.text = street.name
	prose.text = "街巷里仍有日常。你可以停一停，再回鼓楼。"
	prose.visible_characters = -1
	for definition in DirectorBlackboard.actors(run,id):
		var sprite = TextureRect.new()
		sprite.texture = load("res://"+definition.sprite)
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var material = ShaderMaterial.new()
		material.shader = load("res://shaders/street_silhouette.gdshader")
		material.set_shader_parameter("outdoor",definition.layer=="outdoor")
		sprite.material = material
		sprite.modulate.a = .72 if definition.layer=="indoor" else .95
		actor_layer.add_child(sprite)
		var button = director.game._button(actor_layer,"",func(): engage(definition))
		button.tooltip_text = definition.name+" · "+definition.action
		button.add_theme_stylebox_override("normal",director.game._link_box())
		var focus = director.game._link_box(Color(0,0,0,0),Color("d5b376"))
		focus.set_border_width_all(1)
		button.add_theme_stylebox_override("focus",focus)
		actors[definition.id] = {"definition":definition,"sprite":sprite,"button":button}
	for source_prop in street.props:
		var definition = source_prop.duplicate(true)
		if definition.get("board_item",false) and not DirectorBlackboard.ensure(run).active_items.has(definition.id): continue
		props.append(definition)
		var button = director.game._button(actor_layer,"",func(): inspect_prop(definition))
		button.tooltip_text = definition.text
		button.add_theme_stylebox_override("normal",director.game._link_box())
		definition["button"] = button
	var items = DirectorBlackboard.ensure(run).active_items
	gift_button.visible = items.has("tofu_bowl_tower") and items.tofu_bowl_tower.status=="delivered"
	apply_accessibility()
	_layout()

func engage(actor: Dictionary):
	if not visible or director.game.is_paused or director.step!="streets" or not actors.has(actor.id): return
	if actor_state==ACTOR_ENGAGED and selected_actor.get("id")==actor.id: return
	selected_actor = actor.duplicate(true)
	actor_state = ACTOR_ENGAGED
	actor_age = 0
	pending_reply = {}
	request_id = "%s-%d-%d"%[run.seed,DirectorBlackboard.ensure(run).sequence,Time.get_ticks_usec()]
	speaker.text = actor.name
	paper.show()
	prose.text = ""
	prose.visible_characters = 0
	hint.text = actor.action
	director.ds.effect("foley_rustle",-24,true)
	director.residents_service.interact(run,selected_actor,current_street,request_id)
	DirectorBlackboard.observe(run,actor.id,current_street,"停下手头的事，同更夫说了几句话")
	director.note("resident-engaged",actor.id)

func _reply(reply: Dictionary):
	if not visible or actor_state!=ACTOR_ENGAGED or reply.get("request_id")!=request_id or reply.get("actor_id")!=selected_actor.get("id"): return
	pending_reply = reply

func advance_text():
	if actor_state==ACTOR_IDLE:
		paper.hide()
		return
	if actor_state!=ACTOR_SPEAKING: return
	if prose.visible_characters != -1 and prose.visible_characters < prose.text.length(): prose.visible_characters = -1
	else:
		actor_state = ACTOR_IDLE
		selected_actor.clear()
		paper.hide()
		hint.text = "再走一走，或回鼓楼。"

func inspect_prop(prop: Dictionary):
	if director.game.is_paused: return
	director.residents_service.cancel_interaction()
	request_id = ""
	actor_state = ACTOR_IDLE
	selected_actor.clear()
	speaker.text = "街坊留下的东西"
	paper.show()
	prose.visible_characters = -1
	prose.text = DirectorBlackboard.inspect_item(run,prop.id) if prop.get("board_item",false) else prop.text
	director.note("item-inspected",prop.id)

func inspect_gift():
	inspect_prop({"id":"tofu_bowl_tower","board_item":true})
	speaker.text = "鼓楼阶下"
	gift_button.hide()

func apply_accessibility():
	if not is_instance_valid(prose): return
	var factor = 1.22 if director.game.settings.large_text else 1.0
	for pair in [[speaker,24],[prose,25],[hint,18],[guide,20],[mute_status,18]]:
		pair[0].add_theme_font_size_override("font_size",int(pair[1]*factor))
		pair[0].add_theme_color_override("font_shadow_color",Color(0,0,0,0))
	for button in [advance_button,gift_button,done_button]: button.add_theme_font_size_override("font_size",int(21*factor))
	for button in navigation.get_children(): button.add_theme_font_size_override("font_size",int(20*factor))
	background.visible = not director.game.settings.pure_audio
	mute_status.visible = bool(director.game.settings.mute)
	for actor in actors.values():
		actor.sprite.visible = not director.game.settings.pure_audio
		actor.button.text = actor.definition.name if director.game.settings.pure_audio else ""
	_layout()

func _layout():
	if not is_instance_valid(background): return
	var s = get_viewport_rect().size
	background.size = s
	actor_layer.size = s
	detail_layer.size = s
	navigation_frame.position = s*Vector2(.035,.025)
	navigation_frame.size = s*Vector2(.93,.09)
	for child in navigation.get_children(): child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper.position = s*Vector2(.10,.67)
	paper.size = s*Vector2(.80,.23)
	footer.position = s*Vector2(.10,.92)
	footer.size = s*Vector2(.80,.06)
	guide_frame.position = s*Vector2(.035,.13)
	guide_frame.size = s*Vector2(.93,.065)
	for actor in actors.values():
		var rect = actor.definition.rect
		actor.sprite.position = s*Vector2(rect[0],rect[1])
		actor.sprite.size = s*Vector2(rect[2],rect[3])
		actor.sprite.pivot_offset = actor.sprite.size*Vector2(.5,1)
		actor.button.position = actor.sprite.position
		actor.button.size = actor.sprite.size
	for prop in props:
		prop.button.position = s*Vector2(prop.anchor[0]-.025,prop.anchor[1]-.035)
		prop.button.size = s*Vector2(.05,.07)

func advance(delta: float):
	if not visible or director.game.is_paused: return
	clock += delta
	actor_age += delta
	for id in actors:
		var sprite = actors[id].sprite
		var engaged = selected_actor.get("id")==id
		sprite.material.set_shader_parameter("clock",clock)
		sprite.material.set_shader_parameter("movement",0.0 if director.game.settings.reduced_motion or director.game.settings.low_quality else 1.0)
		sprite.material.set_shader_parameter("engaged",1.0 if engaged else 0.0)
		sprite.rotation = .006*clampf(actor_age/.25,0,1) if engaged and not director.game.settings.reduced_motion else 0
	if actor_state==ACTOR_ENGAGED:
		if pending_reply.is_empty() and actor_age>=2.5:
			director.residents_service.cancel_interaction()
			pending_reply = DirectorResidents.offline_reply(selected_actor,DirectorBlackboard.ensure(run).get("last_night_trace",{}),request_id,DirectorBlackboard.bystanders(run,selected_actor.id,current_street))
		if not pending_reply.is_empty() and actor_age>=1.8:
			actor_state = ACTOR_SPEAKING
			actor_age = 0
			prose.text = pending_reply.text
			prose.visible_characters = 0
			conversation_source = pending_reply.source
			director.note("resident-speaking",selected_actor.id)
	elif actor_state==ACTOR_SPEAKING and prose.visible_characters!=-1:
		prose.visible_characters = mini(prose.text.length(),int(actor_age/.045))
	advance_button.disabled = actor_state==ACTOR_ENGAGED or not paper.visible
	detail_layer.queue_redraw()

func _draw_details():
	if not visible or director.game.settings.pure_audio: return
	var s = get_viewport_rect().size
	for prop in props:
		var p = s*Vector2(prop.anchor[0],prop.anchor[1])
		var scale = s.y/900.0
		match prop.kind:
			"herb":
				var wet = DirectorBlackboard.ensure(run).active_items[prop.id].status=="rain_damaged"
				detail_layer.draw_rect(Rect2(p-Vector2(17,12)*scale,Vector2(34,24)*scale),Color("49372c") if not wet else Color("303c3d"))
				for offset in [-7,7]: detail_layer.draw_line(p+Vector2(offset,-13)*scale,p+Vector2(offset,13)*scale,Color("8a7656"),2*scale,true)
				if wet:
					for i in range(4): detail_layer.draw_line(p,p+Vector2(-23+i*15,18)*scale,Color("50452d"),2*scale,true)
			"rope":
				for i in range(4): detail_layer.draw_arc(p,9*scale+i*3*scale,0,TAU,30,Color("74614c"),2*scale,true)
			"lantern":
				detail_layer.draw_rect(Rect2(p-Vector2(9,14)*scale,Vector2(18,28)*scale),Color("786a4e"),false,2*scale)
				detail_layer.draw_arc(p-Vector2(0,14)*scale,6*scale,PI,TAU,12,Color("594b35"),2*scale,true)
			"tubs":
				for i in range(2):
					detail_layer.draw_rect(Rect2(p+Vector2(-18,-12-i*18)*scale,Vector2(36,20)*scale),Color("76654e"))
					detail_layer.draw_line(p+Vector2(-18,-6-i*18)*scale,p+Vector2(18,-6-i*18)*scale,Color("393027"),2*scale,true)
				detail_layer.draw_rect(Rect2(p+Vector2(10,-32)*scale,Vector2(14,27)*scale),Color("c5bfaa"))
			"gongs":
				for i in range(3):
					var center = p+Vector2((i-1)*23,0)*scale
					detail_layer.draw_circle(center,9*scale,Color("8a7755"))
					detail_layer.draw_line(center,center-Vector2(0,26)*scale,Color("514738"),2*scale,true)
			"arrows":
				detail_layer.draw_rect(Rect2(p-Vector2(15,4)*scale,Vector2(30,22)*scale),Color("5c4d39"))
				for i in range(6): detail_layer.draw_line(p+Vector2(-12+i*5,6)*scale,p+Vector2(-10+i*4,-29)*scale,Color("8d8060"),2*scale,true)
			"bowl": detail_layer.draw_arc(p,12*scale,0,PI,24,Color("73624c"),5*scale,true)
			"slips":
				for i in range(2): detail_layer.draw_line(p+Vector2(i*5,-10)*scale,p+Vector2(i*5+2,10)*scale,Color("9a885d"),3*scale,true)
	if actor_state==ACTOR_ENGAGED and actors.has(selected_actor.get("id")):
		var sprite = actors[selected_actor.id].sprite
		var point = sprite.position+sprite.size*Vector2(.5,.12)
		var breath = .5 if director.game.settings.reduced_motion else .5+.5*sin(clock*PI)
		for i in range(3): detail_layer.draw_circle(point,(3+i*3)*(1+.08*breath),Color(.84,.70,.46,(.24-i*.07)*(.65+.35*breath)))
