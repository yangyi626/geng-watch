class_name OpeningView
extends Control
## Typography/HUD over the original illustrations; never draws a replacement scene.

const PAPER = Color("efe6d4")
const GOLD = Color("d5b376")
const AMBER = Color("c89b5a")
var director: Node
var veil: ColorRect
var card: ColorRect
var main: Label
var lower: Label
var caption: Label
var corner: Label
var top_label: Label
var choice_second: Label
var third: Label
var west_label: Label
var skip_button: Button
var actions: HBoxContainer
var menu_actions: VBoxContainer
var sea_button: Button
var drum: TextureRect
var drum_shape = CircleShape2D.new()
var drum_wave: ColorRect
var halo_light: ColorRect
var title_light: ColorRect
var dawn: ColorRect
var movie: VideoStreamPlayer # Silent chapter insert, behind the current text/UI.
var primary: Button
var show_clock = false
var remaining = 90.0
var clock_total = 90.0
var drum_visible = false
var drum_enabled = false
var drum_offset = 0.0
var drum_rect: Rect2
var boot_progress = -1.0
var halo = false
var halo_touch = -1.0
var halo_at = .65
var halo_scale = 1.0
var blackness = 1.0
var clock = 0.0
var pulse_at = -10.0
var cue_light = 0.0
var focus_on = false
var ledger = false
var flash = 0.0
var dawn_light = 0.0
var breath: Tween
var halo_breath: Tween
var breath_period = 2.0
var title_breath: Tween
var ripple_at = -10.0
var sway_count = 0

func shutdown():
	for tween in [breath,halo_breath,title_breath]:
		if tween: tween.kill()
	breath = null
	halo_breath = null
	title_breath = null

func _exit_tree():
	shutdown()

func setup(host: Node):
	director = host
	theme = host.game.theme
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil = rect(Color.BLACK)
	veil.show_behind_parent = true
	dawn = rect(Color.WHITE)
	var morning_mat = ShaderMaterial.new()
	morning_mat.shader = load("res://shaders/opening_dawn.gdshader")
	dawn.material = morning_mat
	card = rect(Color(.91,.85,.73,.87))
	card.hide()
	halo_light = glow()
	halo_light.material.set_shader_parameter("tint",AMBER)
	title_light = glow()
	drum = TextureRect.new()
	drum.texture = load("res://assets/art/drum_ui.png")
	drum.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drum.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	drum.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(drum)
	drum_wave = rect(Color.WHITE)
	var mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/opening_ripple.gdshader")
	drum_wave.material = mat
	main = label(32)
	choice_second = label(28)
	third = label(28)
	lower = label(20)
	caption = label(23)
	top_label = label(20)
	top_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top_label.add_theme_color_override("font_color",GOLD)
	west_label = label(20)
	west_label.text = "◀ 西埠"
	west_label.modulate.a = .5
	corner = label(14)
	corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	actions = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation",45)
	add_child(actions)
	menu_actions = VBoxContainer.new()
	menu_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_actions.add_theme_constant_override("separation",12)
	add_child(menu_actions)
	sea_button = button("▲ 海面",director.focus_sea)
	add_child(sea_button)
	skip_button = button("跳过 ▸" if DisplayServer.is_touchscreen_available() else "跳过  Space",director.skip)
	set_text_size(skip_button,15)
	add_child(skip_button)
	# All three morning clips are 16:9. Keep their proportions while filling
	# a resized viewport; crop excess edges symmetrically instead of stretching.
	var movie_frame = AspectRatioContainer.new()
	movie_frame.ratio = 16.0/9.0
	movie_frame.stretch_mode = AspectRatioContainer.STRETCH_COVER
	movie_frame.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	movie_frame.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	movie_frame.clip_contents = true
	movie_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(movie_frame)
	move_child(movie_frame,0)
	movie_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	movie = VideoStreamPlayer.new()
	movie_frame.add_child(movie)
	movie.expand=true
	movie.mouse_filter=Control.MOUSE_FILTER_IGNORE
	movie.hide()
	reset()

func rect(color: Color) -> ColorRect:
	var r = ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func glow() -> ColorRect:
	var r = rect(Color.WHITE)
	var mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/opening_radial.gdshader")
	mat.set_shader_parameter("tint",Color("dfa24c"))
	mat.set_shader_parameter("strength",.7)
	r.material = mat
	return r

func set_text_size(node: Control, base_size: int):
	node.set_meta("base_size",base_size)
	var factor = 1.18 if director.game.settings.large_text else 1.0
	node.add_theme_font_size_override("font_size",roundi(base_size*factor))

func apply_text_scale(node: Node = self):
	if (node is Label or node is Button) and node.has_meta("base_size"):
		set_text_size(node,int(node.get_meta("base_size")))
	for child in node.get_children(): apply_text_scale(child)

func label(font_size: int) -> Label:
	var node = Label.new()
	set_text_size(node,font_size)
	node.add_theme_color_override("font_color",PAPER)
	node.add_theme_color_override("font_shadow_color",Color(0,0,0,.9))
	node.add_theme_constant_override("shadow_offset_x",1)
	node.add_theme_constant_override("shadow_offset_y",2)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(node)
	return node

func button(value: String, action: Callable) -> Button:
	var b = Button.new()
	b.text = value
	set_text_size(b,22)
	b.add_theme_color_override("font_color",PAPER)
	b.add_theme_color_override("font_hover_color",GOLD)
	b.add_theme_color_override("font_pressed_color",PAPER)
	b.add_theme_color_override("font_disabled_color",Color(.55,.53,.48,.42))
	for state in ["normal","disabled"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["hover","pressed","focus"]:
		var box = StyleBoxFlat.new()
		box.bg_color = Color(.78,.61,.35,.12 if state=="pressed" else .035)
		box.border_color = Color(GOLD,.9 if state=="focus" else .4)
		box.border_width_bottom = 2 if state=="focus" else 1
		box.corner_radius_top_left = 2
		box.corner_radius_top_right = 2
		b.add_theme_stylebox_override(state,box)
	b.custom_minimum_size = Vector2(220,45)
	# A choice replaces its own controls. Finish input dispatch before removing
	# the pressed button (Web otherwise calls can_process on a detached node).
	b.pressed.connect(action,CONNECT_DEFERRED)
	return b

func clear_buttons(parent: Control):
	for child in parent.get_children(): parent.remove_child(child); child.queue_free()

func choices(items: Array):
	clear_buttons(actions)
	for item in items: actions.add_child(button(item[0],item[1]))
	actions.show()

func back_button(b: Button, paper = true):
	# Stable contrast over both bright water and dark architectural details.
	var ink = Color("30271e") if paper else PAPER
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state,ink)
	b.add_theme_color_override("font_disabled_color",Color("766d60") if paper else Color("a89f91"))
	for state in ["normal","disabled","hover","pressed","focus"]:
		var box = StyleBoxFlat.new()
		box.bg_color = Color(.91,.85,.73,.97) if paper else Color(.08,.09,.10,.94)
		box.border_color = GOLD if state in ["hover","focus"] else Color("716047")
		box.set_border_width_all(2 if state=="focus" else 1)
		box.set_corner_radius_all(4)
		box.content_margin_left = 16
		box.content_margin_right = 16
		box.content_margin_top = 10
		box.content_margin_bottom = 10
		if state=="focus":box.bg_color.a=0
		b.add_theme_stylebox_override(state,box)

func back_choices():
	for b in actions.get_children():
		back_button(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0,56)

func menu(items: Array):
	clear_buttons(menu_actions)
	for item in items:
		var b = button(item[0],item[1])
		menu_actions.add_child(b)
		if menu_actions.get_child_count() == 1:
			primary = b
			set_text_size(b,24)
	menu_actions.show()

func reset():
	if halo_breath: halo_breath.kill()
	for node in [main,choice_second,third,lower,caption,top_label,west_label,corner]:
		node.text = ""
		node.modulate.a = 1
		node.show()
	set_text_size(main,32)
	main.add_theme_color_override("font_color",PAPER)
	main.add_theme_color_override("font_shadow_color",Color(0,0,0,.9))
	lower.add_theme_color_override("font_color",PAPER)
	if main.has_theme_font_override("font"): main.remove_theme_font_override("font")
	clear_buttons(actions)
	clear_buttons(menu_actions)
	actions.hide()
	menu_actions.hide()
	sea_button.hide()
	skip_button.hide()
	card.hide()
	ledger = false
	halo = false
	halo_scale = 1
	halo_touch = -1
	boot_progress = -1
	show_clock = false
	drum_visible = false
	drum_enabled = false
	dawn_light = 0
	title_light.hide()
	flash = 0

func text(value: String, small = ""):
	main.text = value
	lower.text = small

func breathe(period = 2.0):
	breath_period = period
	if breath: breath.kill()
	breath = create_tween().set_loops()
	breath.tween_property(drum,"modulate:a",1.0,period*.5).from(.85).set_trans(Tween.TRANS_SINE)
	breath.tween_property(drum,"modulate:a",.85,period*.5).set_trans(Tween.TRANS_SINE)

func halo_start():
	halo = true
	if halo_breath: halo_breath.kill()
	halo_scale = 1
	halo_breath = create_tween().set_loops()
	halo_breath.tween_property(self,"halo_scale",1.06,1).from(1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	halo_breath.tween_property(self,"halo_scale",1.0,1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func halo_ripple():
	halo = false
	halo_touch = 0
	if halo_breath: halo_breath.kill()

func title_start():
	title_light.show()
	if title_breath: title_breath.kill()
	title_breath = create_tween().set_loops()
	title_breath.tween_property(title_light,"modulate:a",.6,1).from(.3).set_trans(Tween.TRANS_SINE)
	title_breath.tween_property(title_light,"modulate:a",.3,1).set_trans(Tween.TRANS_SINE)

func sway():
	sway_count += 1
	if director.game.settings.reduced_motion: return
	var tween = create_tween()
	tween.tween_property(self,"drum_offset",4.0,.1)
	tween.tween_property(self,"drum_offset",-4.0,.2)
	tween.tween_property(self,"drum_offset",0.0,.1)

func ripple(impact = true):
	ripple_at = clock
	pulse_at = clock
	if impact:director.game.presentation.trigger_impact()

func drum_contains(point: Vector2, require_enabled = true) -> bool:
	return drum_visible and (drum_enabled or not require_enabled) and drum_shape.collide(Transform2D(0,drum_rect.get_center()),_point_shape(),Transform2D(0,point))

func _point_shape() -> CircleShape2D:
	var point = CircleShape2D.new()
	point.radius = 1
	return point

func layout():
	var s = get_viewport_rect().size
	veil.position = Vector2.ZERO
	veil.size = s
	dawn.size = s
	dawn.material.set_shader_parameter("progress",dawn_light)
	dawn.visible = dawn_light > 0
	veil.color.a = 1.0 if director.game.settings.pure_audio and director.step not in ["boot","title"] else blackness
	card.position = s*Vector2(.17,.20)
	card.size = s*Vector2(.66,.52)
	main.position = s*Vector2(.1,.27)
	main.size = s*Vector2(.8,.23)
	choice_second.position = s*Vector2(.1,.43)
	choice_second.size = s*Vector2(.8,.10)
	third.position = s*Vector2(.1,.56)
	third.size = s*Vector2(.8,.09)
	lower.position = s*Vector2(.1,.63)
	lower.size = s*Vector2(.8,.08)
	caption.position = s*Vector2(.13,.86)
	caption.size = s*Vector2(.74,.10)
	corner.position = s*Vector2(.57,.93)
	corner.size = s*Vector2(.40,.05)
	top_label.position = s*Vector2(.035,.035)
	top_label.size = s*Vector2(.6,.06)
	west_label.position = s*Vector2(.08,.55)
	west_label.size = s*Vector2(.18,.07)
	actions.position = s*Vector2(.12,.73)
	actions.size = s*Vector2(.76,.10)
	if director.step == "listen":
		actions.position.y = s.y*.55
		sea_button.position.y = s.y*.40
	menu_actions.position = s*Vector2(.38,.48)
	menu_actions.size = s*Vector2(.24,.36)
	sea_button.position = s*Vector2(.37,.44)
	sea_button.size = s*Vector2(.26,.07)
	sea_button.modulate = GOLD if focus_on or cue_light > 0 else Color(PAPER,.5)
	var h = s.y*.22
	drum_rect = Rect2(Vector2((s.x-h)*.5+drum_offset,s.y*.68),Vector2(h,h))
	drum.position = drum_rect.position
	drum.size = drum_rect.size
	drum.visible = drum_visible and not director.game.settings.pure_audio
	drum.self_modulate.a = 1 if drum_enabled else .28
	drum_shape.radius = h*.44
	drum_wave.position = drum_rect.position-Vector2.ONE*h*.22
	drum_wave.size = drum_rect.size*1.44
	drum_wave.material.set_shader_parameter("age",clock-ripple_at if clock-ripple_at < .3 else -1)
	skip_button.position = s*Vector2(.80,.92)
	skip_button.size = s*Vector2(.18,.06)
	halo_light.visible = halo
	var diameter = s.y*.22*halo_scale
	halo_light.size = Vector2.ONE*diameter
	halo_light.position = Vector2(s.x*.5,s.y*halo_at)-halo_light.size*.5
	if halo: lower.modulate.a = lerpf(.3,.6,clampf((halo_scale-1)/.06,0,1))
	title_light.position = s*Vector2(.33,.45)
	title_light.size = s*Vector2(.34,.14)
	if is_instance_valid(primary) and menu_actions.visible:
		title_light.position.y = primary.get_global_rect().get_center().y-title_light.size.y*.5
	if director.step == "title":
		main.position.y = s.y*.10
		main.size.y = s.y*.35
		set_text_size(main,140)
	if director.step in ["history","history_skip"]:
		main.position.y = s.y*.40
		main.size.y = s.y*.20
	if director.step in ["invitation","history_touch"]:
		lower.position.y = s.y*(halo_at+.14)
	if director.step in ["handover","trial_result"] and director.stage == 3:
		lower.position.y = s.y*.91
	if ledger:
		main.position = s*Vector2(.20,.24)
		main.size = s*Vector2(.60,.43)
		set_text_size(main,25)
		main.add_theme_color_override("font_color",Color("2c2823"))
		main.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	queue_redraw()

func _draw():
	var s = get_viewport_rect().size
	if boot_progress >= 0:
		var center = s*.5
		var r = s.x/16
		draw_arc(center,r,0,TAU,64,Color(PAPER,.6),1.2,true)
		draw_arc(center,r*.85,0,TAU,64,Color(PAPER,.35),1,true)
		for side in [-1,1]:
			draw_line(center+Vector2(side*r*.7,r*.7),center+Vector2(side*r*.9,r*1.1),Color(PAPER,.45),1,true)
		draw_line(center+Vector2(-r,r*1.45),center+Vector2(r,r*1.45),Color(PAPER,.12),1,true)
		draw_line(center+Vector2(-r,r*1.45),center+Vector2(-r+2*r*boot_progress,r*1.45),Color(PAPER,.6),1,true)
	if show_clock:
		var center = s*Vector2(.94,.085)
		var r = s.y*.032
		var color = GOLD if remaining <= 20 else PAPER
		draw_arc(center,r,-PI/2,-PI/2+TAU*maxf(.001,remaining/maxf(1,clock_total)),64,color,2,true)
		if drum_visible and drum_enabled and remaining <= 20:
			for i in range(24):
				var from = TAU*i/24+clock*.2
				draw_arc(drum_rect.get_center(),drum_shape.radius+10,from,from+.12,4,Color(GOLD,.55),1,true)
	if halo:
		var center = Vector2(s.x*.5,s.y*halo_at)
		draw_circle(center,s.x*.02*halo_scale,Color(AMBER,.75))
		for i in range(1,4): draw_arc(center,s.y*(.035+i*.022)*halo_scale,0,TAU,64,Color(AMBER,.22/float(i)),1,true)
	if halo_touch >= 0 and halo_touch < .3:
		draw_arc(Vector2(s.x*.5,s.y*halo_at),s.y*(.04+.28*halo_touch/.3),0,TAU,64,Color(AMBER,.5*(1-halo_touch/.3)),1,true)
	if flash > 0 and not director.game.settings.reduced_motion: draw_rect(Rect2(Vector2.ZERO,s),Color(1,1,1,flash))
