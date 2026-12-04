class_name OpeningView
extends Control
## Native typography and drawn controls. Text for decisions is independent of subtitles.

const PAPER = Color("efe6d4")
const GOLD = Color("d5b376")
var director: Node
var veil: ColorRect
var main: Label
var lower: Label
var caption: Label
var corner: Label
var skip: Button
var actions: VBoxContainer
var sea_button: Button
var drum_button: Button
var wait_button: Button
var movie: VideoStreamPlayer
var halo = false
var halo_at = 0.5
var halo_touch = -1.0
var boot_progress = -1.0
var show_clock = false
var remaining = 90.0
var flash = 0.0
var show_mallet = false
var cue_light = 0.0
var focus_on = false
var clock = 0.0
var blackness = 1.0
var primary: Button
var ledger = false
var columns: HBoxContainer
var choice_second: Label
var west_label: Label
var halo_light: ColorRect
var title_light: ColorRect
var drum_wave: ColorRect
var pulse_at = -10.0

func setup(host: Node):
	director = host
	theme = host.game.theme
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil = ColorRect.new()
	veil.color = Color.BLACK
	veil.show_behind_parent = true
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	halo_light = glow()
	title_light = glow()
	movie = VideoStreamPlayer.new()
	movie.expand = true
	movie.show_behind_parent = true
	movie.mouse_filter = Control.MOUSE_FILTER_IGNORE
	movie.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(movie)
	movie.hide()
	main = label(32)
	choice_second = label(25)
	west_label = label(19)
	west_label.text = "◀ 西埠"
	west_label.modulate.a = .5
	columns = HBoxContainer.new()
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_theme_constant_override("separation",24)
	add_child(columns)
	lower = label(21)
	caption = label(24)
	corner = label(14)
	corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	corner.modulate.a = .5
	skip = button("跳过  ▸" if DisplayServer.is_touchscreen_available() else "跳过  Space",func(): director.skip())
	skip.add_theme_font_size_override("font_size",15)
	skip.modulate.a = .5
	actions = VBoxContainer.new()
	actions.add_theme_constant_override("separation",20)
	add_child(actions)
	sea_button = button("▲ 海面",func(): director.focus_sea())
	drum_button = button("",func(): director.strike())
	wait_button = button("等天亮",func(): director.wait_until_dawn())
	drum_wave = ColorRect.new()
	drum_wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wave = ShaderMaterial.new()
	wave.shader = load("res://shaders/opening_ripple.gdshader")
	drum_wave.material = wave
	add_child(drum_wave)
	reset()

func glow() -> ColorRect:
	var node = ColorRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material = ShaderMaterial.new()
	material.shader = load("res://shaders/opening_radial.gdshader")
	material.set_shader_parameter("tint",Color(.92,.56,.22))
	node.material = material
	add_child(node)
	return node

func label(font_size: int) -> Label:
	var node = Label.new()
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",PAPER)
	node.add_theme_constant_override("line_spacing",16)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	return node

func style(color: Color) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.set_content_margin_all(8)
	return box

func button(text: String, callback: Callable, parent: Node = null) -> Button:
	if parent == null: parent = self
	var node = Button.new()
	node.text = text
	node.add_theme_stylebox_override("normal",style(Color(0,0,0,0)))
	node.add_theme_stylebox_override("hover",style(Color(.8,.6,.3,.08)))
	node.add_theme_stylebox_override("pressed",style(Color(.8,.6,.3,.12)))
	var focused = style(Color(0,0,0,0))
	focused.border_color = Color(.8,.6,.3,.4)
	focused.set_border_width_all(1)
	node.add_theme_stylebox_override("focus",focused)
	node.add_theme_font_size_override("font_size",24)
	node.add_theme_color_override("font_color",PAPER)
	node.add_theme_color_override("font_hover_color",GOLD)
	node.custom_minimum_size = Vector2(260,48)
	node.pressed.connect(callback)
	parent.add_child(node)
	return node

func choices(items: Array, vertical = false):
	for child in actions.get_children(): actions.remove_child(child); child.queue_free()
	actions.show()
	var row: Container = actions if vertical else HBoxContainer.new()
	if not vertical:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation",42)
		actions.add_child(row)
	for item in items:
		var b = button(item[0], item[1], row)
		if item[0].contains("入") and vertical:
			primary = b
			b.add_theme_font_size_override("font_size",28)
			b.mouse_entered.connect(func(): director.sound.effect("ui_alert",-20))
			b.focus_entered.connect(func(): director.sound.effect("ui_alert",-20))

func reset():
	if is_instance_valid(columns): columns.hide()
	for node in [main,choice_second,lower,caption,corner,skip,actions,sea_button,drum_button,wait_button]:
		if is_instance_valid(node): node.hide(); node.modulate.a = 1
	main.text = ""
	lower.text = ""
	caption.text = ""
	main.rotation = 0
	main.add_theme_font_size_override("font_size",32)
	main.add_theme_color_override("font_color",PAPER)
	lower.add_theme_color_override("font_color",PAPER)
	main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lower.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	primary = null
	halo = false
	show_clock = false
	show_mallet = false
	ledger = false
	boot_progress = -1
	blackness = 1
	veil.show()
	veil.material = null
	movie.stop()
	movie.hide()
	movie.stream = null

func text(value: String, small = ""):
	main.text = value
	main.show()
	lower.text = small
	lower.visible = not small.is_empty()

func vertical_text(lines: Array):
	for child in columns.get_children(): columns.remove_child(child); child.queue_free()
	for i in range(lines.size()-1,-1,-1):
		var column = Label.new()
		var text = ""
		for character in str(lines[i]): text += character+"\n"
		column.text = text.strip_edges()
		column.add_theme_font_size_override("font_size",22)
		column.add_theme_constant_override("line_spacing",2)
		column.add_theme_color_override("font_color",PAPER)
		column.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		columns.add_child(column)
	columns.show()
	main.hide()

func layout():
	var size = get_viewport_rect().size
	var w = size.x
	var h = size.y
	var large = 1.16 if director.game.settings.large_text else 1.0
	west_label.position = Vector2(w*.08,h*.44)
	west_label.size = Vector2(150,32)
	west_label.visible = director.step == "handover" and director.world.shot == "oar"
	var breath = .5 if director.game.settings.reduced_motion else .5-.5*cos(clock*PI)
	halo_light.visible = halo and halo_touch < 0
	halo_light.size = Vector2(w*.18,w*.18)*(1+breath*.08)
	halo_light.position = Vector2(w*.5,h*halo_at)-halo_light.size*.5
	halo_light.material.set_shader_parameter("strength",.26+breath*.08)
	title_light.visible = director.step == "title" and is_instance_valid(primary)
	if title_light.visible:
		title_light.size = Vector2(250,95)
		title_light.position = Vector2(w*.5,h*.49+24)-title_light.size*.5
		title_light.material.set_shader_parameter("strength",.10+.05*(.5-.5*cos(clock*PI/2)))
	columns.position = Vector2(w*.1,h*.18)
	columns.size = Vector2(w*.8,h*.4)
	columns.modulate.a = clampf(director.age/.5,0,1)
	for child in columns.get_children(): child.add_theme_font_size_override("font_size",roundi(22*large))
	main.position = Vector2(w*.06,h*.23)
	main.size = Vector2(w*.88,h*.36)
	main.add_theme_font_size_override("font_size",roundi((30 if w >= 1000 else 26)*large))
	lower.position = Vector2(w*.08,h*.60)
	lower.size = Vector2(w*.84,h*.10)
	lower.add_theme_font_size_override("font_size",roundi(20*large))
	choice_second.position = Vector2(w*.12,h*.43)
	choice_second.size = Vector2(w*.76,85)
	choice_second.add_theme_font_size_override("font_size",roundi(25*large))
	if director.step == "choice":
		main.position.y = h*.24
		main.size.y = h*.16
	caption.position = Vector2(w*.09,h*.79)
	caption.size = Vector2(w*.82,h*.15)
	caption.add_theme_font_size_override("font_size",roundi(23*large))
	corner.position = Vector2(w*.62,h-44)
	corner.size = Vector2(w*.35,28)
	skip.position = Vector2(w-180,h-54)
	skip.size = Vector2(160,34)
	sea_button.position = Vector2(w*.5-110,h*.40)
	sea_button.size = Vector2(220,52)
	sea_button.modulate.a = 1 if focus_on else .5+cue_light*.5
	sea_button.add_theme_color_override("font_color",GOLD)
	drum_button.position = Vector2(w*.5-72,h*.68-48)
	drum_button.size = Vector2(144,106)
	drum_button.custom_minimum_size = Vector2(144,106)
	drum_wave.position = drum_button.position-Vector2(12,10)
	drum_wave.size = drum_button.size+Vector2(24,20)
	drum_wave.visible = clock-pulse_at >= 0 and clock-pulse_at < .3
	drum_wave.material.set_shader_parameter("age",clock-pulse_at)
	wait_button.position = Vector2(w*.5+100,h*.68-10)
	wait_button.size = Vector2(140,45)
	wait_button.custom_minimum_size = Vector2(140,45)
	actions.position = Vector2(24,h*.70)
	actions.size = Vector2(w-48,180)
	if director.step == "title":
		main.position = Vector2(0,h*.025)
		main.size = Vector2(w,h*.43)
		main.add_theme_font_size_override("font_size",roundi(h*.35))
		actions.position = Vector2(w*.5-140,h*.49)
		actions.size = Vector2(280,h*.43)
		actions.add_theme_constant_override("separation",maxi(8,roundi(h*.015)))
		for child in actions.get_children():
			if child is Button: child.custom_minimum_size.y = maxf(40,h*.06)
	if director.step == "boot": main.hide()
	if director.step == "history" and director.age < 12:
		main.position = Vector2(w*.5-50,h*.12)
		main.size = Vector2(100,h*.65)
		main.add_theme_font_size_override("font_size",24)
	if director.step == "history" and halo:
		main.position.y = h*.16
		main.size.y = h*.18
		lower.position = Vector2(w*.1,h*.72)
		lower.size = Vector2(w*.8,44)
	if director.step in ["handover","intro","listen","departure"]:
		main.position = Vector2(28,24)
		main.size = Vector2(w*.6,50)
		main.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		main.add_theme_font_size_override("font_size",22)
		main.add_theme_color_override("font_color",GOLD)
	veil.color = Color(0,0,0,blackness)
	queue_redraw()

func _draw():
	if director == null: return
	var viewport = get_viewport_rect().size
	var breath = .5 if director.game.settings.reduced_motion else .5-.5*cos(clock*PI)
	if boot_progress >= 0:
		var center = viewport*.5
		var r = viewport.x*.0625
		draw_arc(center,r,0,TAU,80,Color(PAPER,.6),1.5,true)
		draw_line(center+Vector2(-r,-r*.3),center+Vector2(r,-r*.3),Color(PAPER,.5),1,true)
		draw_line(center+Vector2(-r*.7,r*.75),center+Vector2(-r*.9,r*1.2),Color(PAPER,.5),2,true)
		draw_line(center+Vector2(r*.7,r*.75),center+Vector2(r*.9,r*1.2),Color(PAPER,.5),2,true)
		draw_line(center+Vector2(-100,r*1.7),center+Vector2(100,r*1.7),Color(PAPER,.12),2,true)
		draw_line(center+Vector2(-100,r*1.7),center+Vector2(-100+200*boot_progress,r*1.7),Color(PAPER,.6),2,true)
	if ledger:
		var spread = clampf(director.age/.6,0,1)
		var rect = Rect2(Vector2(viewport.x*(.5-.36*spread),viewport.y*.12),Vector2(viewport.x*.72*spread,viewport.y*.65))
		draw_rect(rect,Color("e7dbc3"))
		draw_rect(rect,Color("a08765"),false,1,true)
		draw_line(Vector2(rect.position.x+22,rect.position.y+20),Vector2(rect.position.x+22,rect.end.y-20),Color("b49772"),1,true)
		draw_line(Vector2(rect.position.x+32,rect.position.y+20),Vector2(rect.position.x+32,rect.end.y-20),Color(.5,.4,.3,.22),1,true)
	if halo:
		var center = Vector2(viewport.x*.5,viewport.y*halo_at)
		var radius = viewport.x*.02*(1+.08*breath)
		if halo_touch >= 0:
			if halo_touch < .3: draw_arc(center,radius*(1+halo_touch*18),0,TAU,96,Color(GOLD,(1-halo_touch/.3)*.5),2,true)
		else:
			draw_circle(center,radius,Color(.9,.61,.28,.85+.15*breath),true,-1,true)
			for i in range(3): draw_arc(center,radius*(1.9+i*.9),0,TAU,96,Color(GOLD,.11-i*.035),1,true)
	if show_clock:
		var center = Vector2(viewport.x-68,76)
		draw_arc(center,25,-PI/2,TAU-PI/2,80,Color(PAPER,.16),2,true)
		draw_arc(center,25,-PI/2,-PI/2+TAU*clampf(remaining/90,0,1),80,Color(GOLD if remaining <= 20 else PAPER,.8),2,true)
	if drum_button.visible:
		var center = drum_button.get_rect().get_center()
		var speed = 2.0 if remaining <= 20 and show_clock else 1.0
		var glow = .5 if director.game.settings.reduced_motion else .5-.5*cos(clock*PI*speed)
		draw_circle(center,48,Color(.13,.085,.045,.45),true,-1,true)
		draw_arc(center,48,0,TAU,80,Color(GOLD,.45+glow*.3),2,true)
		draw_arc(center,43,0,TAU,80,Color(GOLD,.25),1,true)
		if remaining <= 20 and show_clock:
			for i in range(18): draw_arc(center,54,i*TAU/18+clock*.15,i*TAU/18+clock*.15+.12,8,Color(GOLD,.5),1,true)
		if show_mallet:
			var waiting = director.stage_age
			var swing = sin((waiting-8)*TAU)*.10 if waiting >= 8 and waiting <= 9 and not director.practice_done else 0.0
			var start = center+Vector2(35,36)
			var end = center+Vector2(-30+sin(swing)*40,-30)
			draw_line(start,end,Color("c9a574"),6,true)
			draw_circle(end,8,Color("c9a574"),true,-1,true)
	if flash > 0: draw_rect(Rect2(Vector2.ZERO,viewport),Color(1,1,1,flash))

func draw_ellipse_glow(center: Vector2, radius: Vector2, opacity: float):
	var points = PackedVector2Array()
	for i in range(49): points.append(center+Vector2(cos(i*TAU/48)*radius.x,sin(i*TAU/48)*radius.y))
	draw_colored_polygon(points,Color(.9,.56,.24,opacity))
