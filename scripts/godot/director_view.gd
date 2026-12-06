class_name DirectorView
extends OpeningView

var directions = {}
var moon_button: Button
var thought: Label
var tally: Label
var replay_button: Button
var neutral_button: Button
var end_watch_button: Button
var chen_notice: Label
var next_button: Button
var mute_label: Label
var mallet_layer: Control
var wash: ColorRect
var sleepy: ColorRect
var glyphs = []
var torches: GPUParticles2D
var night_tint = Color.TRANSPARENT
var moon_glow = 0.0
var drowsiness = 0.0
var alarm_village: TextureRect
var hearth_town: TextureRect

func setup(host: Node):
	super.setup(host)
	wash = rect(Color.TRANSPARENT)
	move_child(wash,1)
	sleepy = rect(Color.WHITE)
	var blur = ShaderMaterial.new()
	blur.shader = load("res://shaders/director_doze.gdshader")
	sleepy.material = blur
	move_child(sleepy,2)
	for pair in [["west","◀ 西埠"],["sea","▲ 海面"],["east","▶ 东礁"],["town","▼ 城里"]]:
		var direction = pair[0]
		var b = button(pair[1],func(): director.focus_at(direction))
		add_child(b)
		b.hide()
		b.mouse_entered.connect(func(): director.hover_direction = direction)
		b.mouse_exited.connect(func():
			if director.hover_direction == direction: director.hover_direction = "")
		directions[direction] = b
	moon_button = button("☾",director.borrow_moon)
	set_text_size(moon_button,27)
	add_child(moon_button)
	moon_button.hide()
	replay_button = button("回听  R",director.replay_focused)
	add_child(replay_button)
	replay_button.hide()
	neutral_button = button("环听  0",func(): director.focus_at(""))
	add_child(neutral_button)
	neutral_button.hide()
	end_watch_button = button("不敲鼓，收更  E",director.ask_end_watch)
	add_child(end_watch_button)
	back_button(end_watch_button,false)
	end_watch_button.hide()
	for control in [moon_button,replay_button,neutral_button]:back_button(control,false)
	next_button = button("继续  Space",director.advance_read)
	add_child(next_button)
	next_button.hide()
	mute_label = label(17)
	mute_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mallet_layer = Control.new()
	mallet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mallet_layer.z_index = 2
	add_child(mallet_layer)
	mallet_layer.draw.connect(_draw_mallet)
	thought = label(20)
	tally = label(18)
	tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chen_notice = label(24)
	var chen_paper = StyleBoxFlat.new()
	chen_paper.bg_color = Color(.06,.08,.10,.94)
	chen_paper.border_color = Color(.65,.53,.35,.65)
	chen_paper.border_width_bottom = 1
	chen_paper.content_margin_left = 18
	chen_paper.content_margin_right = 18
	chen_paper.content_margin_top = 12
	chen_paper.content_margin_bottom = 12
	chen_notice.add_theme_stylebox_override("normal",chen_paper)
	chen_notice.hide()
	for i in range(10):
		var letter = label(32)
		letter.hide()
		glyphs.append(letter)
	torches = GPUParticles2D.new()
	torches.amount = 16
	torches.lifetime = 5
	torches.preprocess = 5
	torches.emitting = false
	var particle_material = ParticleProcessMaterial.new()
	particle_material.particle_flag_disable_z = true
	particle_material.gravity = Vector3(0,-1,0)
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particle_material.emission_box_extents = Vector3(85,16,0)
	particle_material.initial_velocity_min = .2
	particle_material.initial_velocity_max = 1.1
	particle_material.scale_min = 2
	particle_material.scale_max = 4
	particle_material.color = Color("c89b5a")
	torches.process_material = particle_material
	var texture = GradientTexture2D.new()
	texture.width = 16
	texture.height = 16
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(.5,1)
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([Color(1,.65,.24,.75),Color(1,.4,.12,0)])
	torches.texture = texture
	add_child(torches)
	alarm_village = TextureRect.new()
	alarm_village.texture = load("res://assets/art/village_dawn.jpg")
	alarm_village.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	alarm_village.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	alarm_village.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var alarm_material = ShaderMaterial.new()
	alarm_material.shader = load("res://shaders/alarm_village.gdshader")
	alarm_village.material = alarm_material
	add_child(alarm_village)
	move_child(alarm_village,1) # Above the black veil, below all text and controls.
	alarm_village.hide()

func show_hearth_town():
	if not is_instance_valid(hearth_town):
		hearth_town = TextureRect.new()
		hearth_town.texture = load("res://assets/art/hearth_town.jpg")
		hearth_town.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hearth_town.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hearth_town.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lamps := ShaderMaterial.new()
		lamps.shader = preload("res://shaders/hearth_windows.gdshader")
		hearth_town.material = lamps
		add_child(hearth_town)
		move_child(hearth_town,1)
	hearth_town.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hearth_town.show()

func reset():
	super.reset()
	for b in directions.values(): b.hide(); b.disabled = false
	if is_instance_valid(moon_button): moon_button.hide()
	if is_instance_valid(thought): thought.text = ""
	if is_instance_valid(tally): tally.text = ""
	if is_instance_valid(replay_button): replay_button.hide()
	if is_instance_valid(neutral_button): neutral_button.hide()
	if is_instance_valid(end_watch_button): end_watch_button.hide()
	if is_instance_valid(chen_notice): chen_notice.hide()
	if is_instance_valid(next_button): next_button.hide()
	for letter in glyphs: letter.hide()
	if is_instance_valid(torches): torches.emitting = false; torches.hide()
	night_tint = Color.TRANSPARENT
	if is_instance_valid(alarm_village):alarm_village.hide()
	if is_instance_valid(hearth_town):hearth_town.hide()
	moon_glow = 0
	drowsiness = 0

func layout():
	super.layout()
	if not is_instance_valid(wash): return
	var s = get_viewport_rect().size
	if is_instance_valid(alarm_village):alarm_village.size=s
	chen_notice.visible = director.chen_notice_active()
	if director.step=="night" and director.run.night==1:
		for action in actions.get_children():action.disabled=chen_notice.visible
	if chen_notice.visible:
		chen_notice.position = s*Vector2(.18,.30)
		chen_notice.size = s*Vector2(.64,.25)
		chen_notice.modulate.a = minf(clampf((director.age-director.chen_notice_at)/.35,0,1),clampf((director.chen_notice_until-director.age)/.6,0,1))
	mallet_layer.size = s
	var stopped = director.step=="night" and director.run.night==1 and clock-director.chen_stop_at>=0 and clock-director.chen_stop_at<1.6
	mallet_layer.visible = stopped or (director.step in ["trial_result","result","stone_response"] and clock-ripple_at>=0 and clock-ripple_at<.7)
	mallet_layer.queue_redraw()
	mute_label.visible = bool(director.game.settings.mute)
	mute_label.text = "静音 · M 恢复"
	mute_label.position = s*Vector2(.035,.10)
	mute_label.size = s*Vector2(.24,.035)
	if is_instance_valid(torches): torches.position = s*Vector2(.26,.56)
	wash.size = s
	wash.color = night_tint.lerp(Color(.94,.96,.96,.15),moon_glow)
	sleepy.size = s
	sleepy.visible = director.step == "night"
	sleepy.material.set_shader_parameter("drowsy",drowsiness)
	sleepy.material.set_shader_parameter("vignette",director.vignette if director.get("vignette") != null else 0.0)
	var positions = {"west":Vector2(.10,.45),"sea":Vector2(.43,.28),"east":Vector2(.75,.45),"town":Vector2(.43,.58)}
	for id in directions:
		var b = directions[id]
		b.position = s*positions[id]
		b.size = s*Vector2(.15,.07)
		b.custom_minimum_size.x = 0
		var lit = director.direction_light.get(id,0.0)
		b.modulate = Color(GOLD,clampf(.45+lit*.5,0,1)) if director.focus_direction == id or lit > .1 else Color(PAPER,.45)
		if director.step == "night" and director.run.night == 9:
			if director.run.trust == 0: b.modulate.a = 0
			elif director.run.trust < 40:
				if not director.game.settings.reduced_motion: b.position.x += 2*sin(clock*9+positions[id].x*10)
				if fmod(director.night_elapsed,10) >= 9: b.modulate.a = 0
			elif director.run.trust < 70: b.modulate.a *= .7+.3*sin(clock*2.7+sin(clock*.8)*2)
		if director.step == "night" and director.run.night == 7 and director.night_elapsed >= 70 and not director.game.settings.reduced_motion:
			b.position.x += 2*sin(clock*TAU*2)
	moon_button.position = s*Vector2(.79,.79)
	moon_button.size = s*Vector2(.18,.07)
	moon_button.custom_minimum_size.x = 0
	moon_button.modulate.a = 1
	next_button.position = s*Vector2(.79,.92)
	end_watch_button.position = s*Vector2(.74,.89)
	end_watch_button.custom_minimum_size.x = 0
	end_watch_button.size = s*Vector2(.23,.075)
	next_button.size = s*Vector2(.19,.06)
	next_button.custom_minimum_size.x = 0
	replay_button.position = s*Vector2(.02,.79)
	neutral_button.position = s*Vector2(.02,.87)
	for b in [replay_button,neutral_button]:
		b.size = s*Vector2(.18,.06)
		b.custom_minimum_size.x = 0
	thought.position = s*Vector2(.20,.14)
	thought.size = s*Vector2(.60,.10)
	tally.position = s*Vector2(.63,.04)
	tally.size = s*Vector2(.24,.05)
	if director.step in ["night","night_entry"]:
		lower.position.y = s.y*.91
		if director.step=="night":lower.modulate.a = .6
		caption.position.y = s.y*.87
		actions.position.y = s.y*.50

		sea_button.hide()
	if director.step == "ending":
		main.position.y = s.y*.10
		main.size.y = s.y*.12
		set_text_size(main,40)
		choice_second.position.y = s.y*.23
		choice_second.size.y = s.y*.13
		set_text_size(choice_second,20)
		third.position.y = s.y*.40
		third.size.y = s.y*.31
		set_text_size(third,27)
		lower.position.y = s.y*.78
		lower.size.y = s.y*.09
		actions.position.y = s.y*.90
	if director.step == "threshold":
		main.position.y = s.y*.28
		main.size.y = s.y*.28
	for i in range(glyphs.size()):
		glyphs[i].position = Vector2(s.x*.5-140+i*40,s.y*.40)
		glyphs[i].size = Vector2(32,s.y*.15)
	if director.step == "history" and director.age >= 24:
		main.position.y = s.y*.24
		main.size.y = s.y*.12
		choice_second.position.y = s.y*.38
		third.position.y = s.y*.49
		lower.position.y = s.y*.64


func _draw():
	super._draw()
	if not is_instance_valid(director) or director.step!="night" or not director.game.settings.waves or director.game.settings.pure_audio: return
	for id in directions:
		var strength = float(director.direction_light.get(id,0))
		if strength <= .1 or not directions[id].visible: continue
		var b = directions[id]
		var center = b.position+b.size*.5
		for i in range(2):
			draw_arc(center,28+float(i)*9+5*(1-strength),0,TAU,40,Color(GOLD,strength*.16),1,true)

func _draw_mallet():
	var stopped = director.step=="night" and director.run.night==1
	var age = clock-(director.chen_stop_at if stopped else ripple_at)
	if age<0 or age>=(1.6 if stopped else .7): return
	var center = drum_rect.get_center()
	var contact = .28*smoothstep(0.0,.25,age) if stopped else (smoothstep(0.0,.18,age) if age<.18 else 1-smoothstep(.18,.55,age))
	if director.game.settings.reduced_motion: contact = .28 if stopped else 1
	var alpha = 1-smoothstep(1.1,1.6,age) if stopped else 1-smoothstep(.45,.7,age)
	if stopped:alpha *= clampf(age/.15,0,1)
	var hand = center+Vector2(64,114)
	var head = center+Vector2(0,-65+65*contact)
	mallet_layer.draw_line(hand+Vector2(3,3),head+Vector2(3,3),Color(0,0,0,.5*alpha),11,true)
	mallet_layer.draw_line(hand,head,Color(.34,.21,.1,alpha),8,true)
	mallet_layer.draw_line(hand-Vector2(2,0),head-Vector2(2,0),Color(.57,.40,.22,alpha),2,true)
	mallet_layer.draw_circle(head,13,Color(.24,.15,.08,alpha))
	mallet_layer.draw_arc(head,10,.3,3.2,20,Color(.65,.46,.25,alpha),3,true)
	if stopped:
		# A sleeve and steadying hand cross the raised wrist; the head never
		# reaches the drum, and no impact ripple/flash/sound is triggered.
		var grip = hand.lerp(head,.28)
		mallet_layer.draw_line(grip+Vector2(-70,-18),grip+Vector2(-12,0),Color(.18,.21,.22,alpha),22,true)
		mallet_layer.draw_line(grip+Vector2(-12,0),grip+Vector2(11,4),Color(.56,.43,.31,alpha),11,true)
