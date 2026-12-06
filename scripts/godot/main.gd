extends Node
## Native Godot controller: input, local persistence, cinematic dawns and accessible UI.

const GOLD = Color("d7b472")
const INK = Color("0b1318")
const PAPER = Color("efe6d4")
const MUTED = Color("a19d90")
const NIGHT_WORDS = ["一", "二", "三", "四", "五", "六", "七", "八", "九"]
var world: WatchWorld
var audio: WatchAudio
var ui: Control
var theme: Theme
var settings: Dictionary
var state: Dictionary = {}
var ndata: Dictionary = {}
var report: Dictionary = {}
var phase = "menu"
var elapsed = 0.0
var phase_time = 0.0
var focus = ""
var alarm = false
var heard: Array = []
var observations: Dictionary = {}
var focus_times: Dictionary = {}
var fast = false
var save_clock = 0.0
var save_ok = true
var cached_save: Dictionary = {}
var overlay: Control
var overlay_body: VBoxContainer
var overlay_title: Label
var overlay_id = ""
var return_pause = false
var is_paused = false
var menu: Control
var menu_column: VBoxContainer
var hud: Control
var top_label: Label
var trust_label: Label
var progress: ProgressBar
var caption: Label
var caption_source: Label
var caption_panel: PanelContainer
var direction_row: Control
var direction_buttons: Dictionary = {}
var wave_bars: Dictionary = {}
var action_row: Control
var drum_button: Button
var speed_button: Button
var status_label: Label
var black: ColorRect
var cinema: Control
var cinema_title: Label
var cinema_body: Label
var cinema_hint: Label
var cinema_choices: VBoxContainer
var cinema_continue: Button
var cinema_video: VideoStreamPlayer
var cinema_stage = -1
var ending_layer: Control
var toast: Label
var toast_left = 0.0
var grade: ColorRect
var dialog: FileDialog
var closing = false
var presentation: WatchPresentation
var menu_glyph: Label
var menu_seal: Label
var menu_poem: Label
var prologue: WatchPrologue
var prologue_start_after = true
var prologue_return: Dictionary = {}
var preface: WatchPreface
var opening: WatchOpening

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	settings = WatchStore.settings()
	cached_save = WatchStore.load_run()
	world = WatchWorld.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	audio = WatchAudio.new()
	add_child(audio)
	_build_ui()
	_apply_settings()
	get_viewport().size_changed.connect(_resize)
	_resize()
	_launch_opening()
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(_quit)

func _style(color: Color, border = Color("405052"), corners = 3) -> StyleBoxFlat:
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(corners)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box

func _fill(control: Control):
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _paper_parent(parent: Node) -> bool:
	return is_instance_valid(overlay) and (parent == overlay or overlay.is_ancestor_of(parent))

func _link_box(color = Color(0,0,0,0), border = Color(0,0,0,0)) -> StyleBoxFlat:
	var box = _style(color,border,0)
	box.set_border_width_all(0)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box

func _text(parent: Node, value: String, size = 22, color = PAPER) -> Label:
	var label = Label.new()
	label.text = value
	label.set_meta("base_size", size)
	label.add_theme_font_size_override("font_size", int(size * (1.22 if settings.large_text else 1.0)))
	if _paper_parent(parent):
		color = Color("372b20") if color == PAPER else (Color("865b34") if color == GOLD else Color("776a57"))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0,0,0,0) if _paper_parent(parent) else Color(0,0,0,.8))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _button(parent: Node, value: String, callback: Callable, primary = false) -> Button:
	var button = Button.new()
	button.text = value
	button.custom_minimum_size.y = 40
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if is_instance_valid(menu) and menu.is_ancestor_of(parent):
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if primary: button.text = "—  " + value
	if primary:
		button.add_theme_color_override("font_color", GOLD)
		button.add_theme_font_size_override("font_size", 23)
	if _paper_parent(parent):
		button.add_theme_color_override("font_color", Color("493626"))
		button.add_theme_color_override("font_hover_color", Color("9a6035"))
		button.add_theme_color_override("font_focus_color", Color("9a6035"))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _space(parent: Node, height = 10):
	var space = Control.new()
	space.custom_minimum_size.y = height
	parent.add_child(space)

func _build_ui():
	var canvas = CanvasLayer.new()
	add_child(canvas)
	ui = Control.new()
	canvas.add_child(ui)
	_fill(ui)
	theme = Theme.new()
	theme.default_font = load("res://assets/fonts/NotoSerifSC.ttf")
	theme.default_font_size = 21
	theme.set_color("font_color", "Label", PAPER)
	for item in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box = _link_box()
		if item in ["hover", "focus", "pressed"]:
			box.border_color = Color(.84,.70,.45,.5)
			box.border_width_bottom = 1
		theme.set_stylebox(item, "Button", box)
	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_focus_color", "Button", GOLD)
	theme.set_color("font_disabled_color", "Button", Color(.6,.58,.5,.35))
	theme.set_stylebox("panel", "PanelContainer", _link_box())
	ui.theme = theme
	presentation = WatchPresentation.new()
	ui.add_child(presentation)
	presentation.setup(self)
	grade = ColorRect.new()
	_fill(grade)
	var material = ShaderMaterial.new()
	material.shader = load("res://shaders/atmosphere.gdshader")
	grade.material = material
	ui.add_child(grade)
	_build_menu()
	_build_hud()
	black = ColorRect.new()
	black.color = Color.BLACK
	_fill(black)
	black.visible = false
	ui.add_child(black)
	_build_cinema()
	ending_layer = Control.new()
	_fill(ending_layer)
	ui.add_child(ending_layer)
	ending_layer.hide()
	toast = _text(ui, "", 17, GOLD)
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast.offset_top = 90
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.hide()

func _build_menu():
	menu = Control.new()
	_fill(menu)
	ui.add_child(menu)
	menu_glyph = _text(menu, "更", 132, PAPER)
	menu_glyph.autowrap_mode = TextServer.AUTOWRAP_OFF
	menu_seal = _text(menu, "", 12, PAPER)
	menu_seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var seal_box = _style(Color("a94536"),Color("a94536"),0)
	seal_box.content_margin_left = 3
	seal_box.content_margin_right = 3
	seal_box.content_margin_top = 3
	seal_box.content_margin_bottom = 3
	menu_seal.add_theme_stylebox_override("normal", seal_box)
	var seal_index = 0
	for character in ["望","秦","社"]:
		var seal_letter = _text(menu_seal,character,12,PAPER)
		seal_letter.position = Vector2(5,5+seal_index*17)
		seal_index += 1
	menu_poem = _text(menu, "躲\n过\n的\n灾\n没\n有\n形\n状", 14, Color(.93,.9,.82,.46))
	menu_column = VBoxContainer.new()
	menu_column.add_theme_constant_override("separation", 13)
	menu.add_child(menu_column)
	_text(menu_column, "T H E   N I G H T   W A T C H", 12, GOLD)
	_space(menu_column, 10)
	_text(menu_column, "你唯一的武器，是一面鼓。\n你唯一的敌人，是不确定。", 22)
	_space(menu_column, 20)
	_button(menu_column, "续 上 一 更" if not cached_save.is_empty() else "登 上 鼓 楼", _menu_start, true)
	if not cached_save.is_empty(): _button(menu_column, "另 起 九 夜", _confirm_new)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	menu_column.add_child(row)
	for item in [["上更之前",func(): _school(false)],["设置",_show_settings],["灯火集",_show_collection],["制作",_show_credits]]:
		var button = _button(row,item[0],item[1])
		button.add_theme_font_size_override("font_size",15)
		button.modulate.a = .65
	_space(menu_column, 8)
	_text(menu_column,"九 个 夜 晚  /  耳 机 听 海",13,Color(.93,.9,.82,.36))
	var foot = _text(menu,"汤和信俗为真实文化背景，人物与情节均为艺术创作。",13,Color(.93,.9,.82,.35))
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_left = 32
	foot.offset_top = -34

func _build_hud():
	hud = Control.new()
	_fill(hud)
	ui.add_child(hud)
	var top = HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 28
	top.offset_top = 22
	top.offset_right = -28
	hud.add_child(top)
	top_label = _text(top, "", 21, GOLD)
	top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	trust_label = _text(top, "", 15, Color(.93,.9,.82,.5))
	trust_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	trust_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_button(top, "手记 J", _show_journal)
	_button(top, "街坊 L", _show_roster)
	_button(top, "暂停 Esc", _pause_menu)
	for item in top.get_children():
		if item is Button:
			item.add_theme_font_size_override("font_size",15)
			item.custom_minimum_size.y = 32
			item.modulate.a = .6
	progress = ProgressBar.new()
	progress.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	progress.offset_top = 5
	progress.offset_left = 28
	progress.offset_right = -28
	progress.offset_bottom = 8
	progress.show_percentage = false
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.add_theme_stylebox_override("background", _link_box(Color(.93,.9,.82,.15)))
	progress.add_theme_stylebox_override("fill", _link_box(Color(.84,.70,.45,.7)))
	hud.add_child(progress)
	caption_panel = PanelContainer.new()
	hud.add_child(caption_panel)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	caption_panel.add_child(column)
	caption_source = _text(column, "", 14, GOLD)
	caption = _text(column, "", 23)
	direction_row = Control.new()
	_fill(direction_row)
	hud.add_child(direction_row)
	for d in WatchRules.story().DIRECTIONS:
		var item = VBoxContainer.new()
		item.custom_minimum_size = Vector2(180,50)
		direction_row.add_child(item)
		var id = str(d.id)
		var button = _button(item, d.label, func(): _set_focus(id))
		button.tooltip_text = d.description + "。再次点击恢复环听。"
		direction_buttons[id] = button
		button.add_theme_font_size_override("font_size",18)
		var bar = ProgressBar.new()
		bar.custom_minimum_size.y = 3
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("fill", _link_box(Color(.84,.70,.45,.45)))
		bar.add_theme_stylebox_override("background", _link_box(Color(.93,.9,.82,.12)))
		item.add_child(bar)
		wave_bars[id] = bar
	action_row = Control.new()
	_fill(action_row)
	hud.add_child(action_row)
	drum_button = _button(action_row, "落 槌\nSpace", _strike, true)
	drum_button.add_theme_font_size_override("font_size",18)
	speed_button = _button(action_row, "候声加速 F", _toggle_speed)
	status_label = _text(hud, "一夜一次。敲鼓即结束聆听；沉默则守到天明。", 15, MUTED)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _build_cinema():
	cinema = Control.new()
	_fill(cinema)
	ui.add_child(cinema)
	cinema.hide()
	cinema_video = VideoStreamPlayer.new()
	_fill(cinema_video)
	cinema_video.expand = true
	cinema_video.bus = "Music"
	cinema_video.finished.connect(_finish_optional_video)
	cinema.add_child(cinema_video)
	var upper = ColorRect.new()
	upper.color = Color(.01, .02, .025, 0)
	upper.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	upper.offset_bottom = 77
	upper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cinema.add_child(upper)
	cinema_title = _text(cinema, "", 28, GOLD)
	cinema_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	cinema_title.offset_left = 34
	cinema_title.offset_top = 20
	var lower = PanelContainer.new()
	lower.name = "Lower"
	lower.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lower.offset_top = -274
	lower.offset_left = 24
	lower.offset_right = -24
	lower.offset_bottom = -18
	cinema.add_child(lower)
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	lower.add_child(vbox)
	cinema_body = _text(vbox, "", 24)
	cinema_choices = VBoxContainer.new()
	vbox.add_child(cinema_choices)
	var row = HBoxContainer.new()
	vbox.add_child(row)
	cinema_hint = _text(row, "", 16, MUTED)
	cinema_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cinema_continue = _button(row, "跳过镜头 Enter", _skip_cinema)
	_button(row, "手记", _show_journal)
	_button(row, "暂停", _pause_menu)

func _resize():
	if not is_instance_valid(ui): return
	if is_instance_valid(prologue): prologue._layout()
	var size = get_viewport().get_visible_rect().size
	var w = size.x
	var h = size.y
	var gx = w*.085
	menu_seal.position = Vector2(gx+24,h*.35-65)
	menu_seal.size = Vector2(24,65)
	menu_glyph.position = Vector2(gx,h*.39)
	menu_glyph.size = Vector2(154,190)
	menu_poem.position = Vector2(gx+153,h*.43)
	menu_poem.size = Vector2(26,230)
	menu_column.position = Vector2(gx+195,maxf(70,h*.34))
	menu_column.size.x = minf(440,w-gx-232)
	var content_width = minf(930,w-64)
	caption_panel.position = Vector2((w-content_width)/2,h-156)
	caption_panel.size = Vector2(content_width,106)
	direction_row.position = Vector2.ZERO
	var points = {"west":Vector2(.12,.46),"sea":Vector2(.5,.28),"east":Vector2(.84,.46),"town":Vector2(.5,.72)}
	for id in direction_buttons:
		var item = direction_buttons[id].get_parent()
		item.position = points[id]*size-Vector2(90,24)
		item.size = Vector2(180,52)
	action_row.position = Vector2.ZERO
	drum_button.position = Vector2(w*.865-68,h*.70-35)
	drum_button.size = Vector2(136,100)
	speed_button.position = Vector2(w-200,h-40)
	speed_button.size = Vector2(180,32)
	speed_button.add_theme_font_size_override("font_size",14)
	speed_button.modulate.a = .55
	progress.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	progress.position = Vector2(-43,90)
	progress.size = Vector2(3,82)
	progress.fill_mode = ProgressBar.FILL_TOP_TO_BOTTOM
	status_label.position = Vector2(28,h-39)
	status_label.size = Vector2(w-280,28)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	status_label.add_theme_font_size_override("font_size",13)
	status_label.modulate.a = .45
	if is_instance_valid(overlay):
		var panel = overlay.get_node("Card")
		panel.position = Vector2(maxf(20, (w - 760) / 2), 24)
		panel.size = Vector2(minf(760, w - 40), h - 48)
	if is_instance_valid(ending_layer) and ending_layer.get_child_count() > 0:
		var p = ending_layer.get_child(0)
		p.position = Vector2(maxf(24, (w - 860) / 2), 55)
		p.size = Vector2(minf(860, w - 48), h - 110)

func _show_menu():
	if is_instance_valid(opening):
		opening.title()
		return
	_launch_opening()

func _launch_opening(saved: Dictionary = {}):
	_clear_prologue()
	for layer in [menu,hud,cinema,black,ending_layer,toast]: layer.hide()
	opening = WatchDirector.new()
	ui.add_child(opening)
	opening.setup(self,true,saved)

func _clear_opening():
	if is_instance_valid(opening):
		opening.close()
		opening.queue_free()
	opening = null
	presentation.show()
	grade.show()

func _menu_start():
	if not cached_save.is_empty():
		_restore(cached_save)
	else:
		_begin_preface()

func _confirm_new():
	_modal("new", "另起一局")
	_text(overlay_body, "开始后将替换当前守夜存档。已点亮的结局会保留。", 23)
	_button(overlay_body, "开始新的九夜", func():
		_close_modal()
		_begin_preface(), true)

func _begin_preface():
	_clear_prologue()
	_close_modal()
	phase = "preface"
	for layer in [menu, hud, cinema, black, ending_layer, toast]: layer.hide()
	cinema_video.stop()
	cinema_video.stream = null
	preface = WatchPreface.new()
	ui.add_child(preface)
	preface.completed.connect(func(): _school(true))
	preface.setup(self)

func _clear_preface():
	if is_instance_valid(preface):
		preface.finished = true
		preface.shutdown()
		preface.queue_free()
	preface = null

func _start_run(seed_text = ""):
	_clear_opening()
	_clear_prologue()
	state = WatchRules.create_run(seed_text)
	observations.clear()
	menu.hide()
	ending_layer.hide()
	_begin_night()

func _begin_night():
	if state.finished:
		_show_ending()
		return
	phase = "night"
	ndata = WatchRules.night(state)
	phase_time = 0
	elapsed = 0
	focus = ""
	alarm = false
	heard.clear()
	observations.clear()
	focus_times.clear()
	fast = false
	report = {}
	menu.hide()
	ending_layer.hide()
	cinema.hide()
	cinema_video.stop()
	black.hide()
	hud.show()
	world.set_mode("night")
	world.set_focus("")
	world.update_town(state)
	audio.set_mode("night")
	audio.set_soundscape(int(ndata.number) == 8)
	audio.set_focus("")
	_update_hud()
	if ndata.has("lesson") and int(state.version) < 3:
		_notify("陈伯的脚步声已经下了石阶。海声还在。" if int(ndata.number) == 1 else ndata.lesson)
		toast_left = 8.0
	_persist()

func _set_focus(id: String):
	if phase != "night" or is_paused: return
	if not id.is_empty() and id not in ndata.get("directions", ["west", "sea", "east", "town"]): return
	focus = "" if focus == id else id
	world.set_focus(focus)
	audio.set_focus(focus)
	_update_hud()

func _toggle_speed():
	if phase == "night" and not is_paused:
		fast = not fast
		speed_button.text = "恢复候声 F" if fast else "候声加速 F"

func _strike():
	if phase != "night" or is_paused: return
	alarm = true
	audio.drum()
	world.strike_drum()
	_begin_long()

func _begin_long():
	phase = "long"
	phase_time = 0
	audio.stop_clues()
	world.set_mode("dark")
	black.show()
	# Captions sit above the blackout; town geometry never discloses a raid.
	ui.move_child(hud, ui.get_child_count() - 1)
	if is_instance_valid(overlay): ui.move_child(overlay, ui.get_child_count() - 1)
	audio.long_night(alarm)
	_update_hud()
	_persist()

func _resolve_night():
	var result = WatchRules.resolve(state, alarm, heard.filter(func(id): return observations.get(id, false)))
	if result.is_empty():
		_notify("本夜尚未完成，请先处理晨间的回应。")
		return
	state = result.state
	report = result.report
	phase = "dawn"
	phase_time = 0
	cinema_stage = -1
	hud.hide()
	black.hide()
	cinema.show()
	ui.move_child(cinema, ui.get_child_count() - 1)
	world.set_mode("dawn")
	world.prepare_dawn(state, report, phase_time)
	audio.set_mode("dawn")
	audio.narrate(report.outcome, int(report.night) == 1 and report.outcome == "quiet")
	_start_optional_video(report.outcome)
	_update_cinema()
	_persist()

func _start_optional_video(outcome: String, from_time: float = 0):
	cinema_video.stop()
	cinema_video.hide()
	cinema_video.stream = null
	# Godot's Theora player does not support reliable seeking. Resumed/skipped
	# dawns use the native scene, which can restore the exact narrative position.
	if from_time > 0: return
	var path = "res://assets/video/%s.ogv" % ("breach" if outcome == "breach" else "quiet")
	if ResourceLoader.exists(path):
		cinema_video.stream = load(path)
		cinema_video.show()
		cinema_video.modulate = Color(1, 1, 1, 0)
		cinema_video.paused = false
		cinema_video.play()

func _finish_optional_video():
	cinema_video.hide()
	cinema_video.stream = null

func _update_cinema():
	if cinema_video.is_playing():
		var at = cinema_video.get_stream_position()
		cinema_video.modulate.a = clampf(minf(at / .45, (12.0 - at) / .6), 0, 1)
	var stage = 0 if phase_time < 6 else (1 if phase_time < 14 else 2)
	if stage != cinema_stage:
		cinema_stage = stage
		for child in cinema_choices.get_children():
			cinema_choices.remove_child(child)
			child.queue_free()
		cinema_title.text = "第%s夜之后 · 天亮" % NIGHT_WORDS[int(report.night) - 1]
		if stage == 0:
			cinema_body.text = report.heading + "\n" + _visible_account_body(report)
		elif stage == 1:
			var names = "、".join(report.lost.map(func(p): return p.name))
			cinema_body.text = ("记住他们的名字：" + names + "。\n" + report.memorial) if not names.is_empty() else "街巷又有了日常的声音。\n昨夜，没有新的名字添进更簿。"
			cinema_body.text += "\n信任 %d → %d  ·  留在镇里的街坊 %d 人" % [report.trustBefore, report.trustAfter, WatchRules.alive(state).size()]
		else:
			cinema_body.text = report.morning.text
			if not str(report.morning.response).is_empty(): cinema_body.text += "\n\n" + report.morning.response
			if WatchRules.has_pending_choice(state):
				for choice in report.morning.choices:
					var id = str(choice.id)
					_button(cinema_choices, choice.label, func(): _choose_morning(id))
	var pending = WatchRules.has_pending_choice(state) and stage == 2
	cinema_continue.visible = not pending
	cinema_continue.text = "去看天明之后 Enter" if state.finished and stage == 2 else ("继续守夜 Enter" if stage == 2 else "跳过镜头 Enter")
	cinema_hint.text = "这一刻，石头在等你的回答。" if pending else ("晨间演出自动播放 · %d 秒后继续" % maxi(0, int(ceil(27 - phase_time))))
	if audio.narration.playing: cinema_hint.text = audio.narration_text
	if phase_time >= 27 and not WatchRules.has_pending_choice(state): _next_from_dawn()

func _choose_morning(id: String):
	if phase != "dawn" or not WatchRules.has_pending_choice(state): return
	var result = WatchRules.morning_choice(state, id)
	if result.is_empty(): return
	state = result.state
	report = result.report
	phase_time = 19
	world.cinematic_time = phase_time
	_start_optional_video(report.outcome, phase_time)
	cinema_stage = -1
	_update_cinema()
	_persist()

func _skip_cinema():
	if phase != "dawn" or is_paused: return
	if phase_time < 14:
		phase_time = 14
		world.cinematic_time = phase_time
		_start_optional_video(report.outcome, phase_time)
		cinema_stage = -1
		_update_cinema()
	elif not WatchRules.has_pending_choice(state):
		_next_from_dawn()

func _next_from_dawn():
	if WatchRules.has_pending_choice(state): return
	cinema_video.stop()
	if state.finished: _show_ending()
	else: _begin_night()

func _show_ending():
	phase = "ending"
	phase_time = 0
	menu.hide()
	hud.hide()
	black.hide()
	cinema.hide()
	cinema_video.stop()
	ending_layer.show()
	world.set_mode("ending")
	world.update_town(state)
	audio.set_mode("ending")
	var result = WatchRules.ending(state)
	WatchStore.collect(result.id)
	for child in ending_layer.get_children():
		ending_layer.remove_child(child)
		child.queue_free()
	var card = PanelContainer.new()
	ending_layer.add_child(card)
	var scroll = ScrollContainer.new()
	card.add_child(scroll)
	var column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 15)
	scroll.add_child(column)
	_text(column, "守 望 之 后", 16, GOLD)
	_text(column, result.title, 62, GOLD)
	_text(column, result.subtitle, 25)
	for paragraph in result.paragraphs: _text(column, paragraph, 23)
	if result.has("legacy"):
		_space(column, 10)
		for paragraph in result.legacy: _text(column, paragraph, 24, GOLD)
	_text(column, "守过 %d 夜  ·  留下 %d 人  ·  信任 %d" % [result.nights, result.living, result.trust], 17, MUTED)
	_text(column, WatchRules.story().CULTURAL_NOTE, 15, MUTED)
	var row = HBoxContainer.new()
	column.add_child(row)
	_button(row, "再守九夜", _confirm_new, true)
	_button(row, "翻看这九夜", _show_journal)
	_button(row, "返回题名", _return_menu)
	_resize()
	_persist()

func _update_hud():
	if state.is_empty() or ndata.is_empty(): return
	caption.visible = settings.subtitles
	caption_source.visible = settings.subtitles
	top_label.text = "第%s夜  /  %s" % [NIGHT_WORDS[int(ndata.number) - 1], ndata.title]
	trust_label.text = "信任 %d\n街坊 %d" % [state.trust, WatchRules.alive(state).size()]
	progress.max_value = ndata.duration
	progress.value = elapsed
	drum_button.disabled = phase != "night"
	speed_button.disabled = phase != "night"
	speed_button.text = "恢复候声 F" if fast else "候声加速 F"
	for id in direction_buttons:
		direction_buttons[id].get_parent().visible = id in ndata.get("directions", ["west", "sea", "east", "town"])
		direction_buttons[id].disabled = phase != "night"
		direction_buttons[id].modulate = Color(1,1,1,1) if focus == id else Color(1,1,1,.55)
		direction_buttons[id].add_theme_color_override("font_color", GOLD if focus == id else PAPER)
	if phase == "long":
		caption_source.text = "长 夜"
		caption.text = "鼓声传向海面。你等着墙下的回应。" if alarm else "你没有敲鼓。天快亮了。"
		status_label.text = "这一夜的决定，已经落下。"
	else:
		status_label.text = "一夜一次。敲鼓即结束聆听；沉默则守到天明。" if not fast else "候声间隙 ×2；声音出现时自动恢复原速。"
		_update_caption()
	if state.get("version",2) >= 3 and state.night >= 2:
		status_label.text = ""
		caption_source.text = ""
		caption.text = ""

func _active_clues() -> Array:
	if ndata.is_empty(): return []
	return ndata.clues.filter(func(c): return elapsed >= c.at and elapsed < c.at + audio.cue_duration(c))

func _update_caption():
	var active = _active_clues()
	for id in wave_bars:
		wave_bars[id].visible = settings.waves
		var level = 0.0
		for c in active:
			if c.direction == id: level = maxf(level, float(c.intensity) * (1.0 if focus.is_empty() or focus == id else .25))
		wave_bars[id].value = level * (72 if settings.reduced_motion else (72 + sin(elapsed * 7.3) * 22))
	if active.is_empty():
		caption_source.text = "环 听 · 0 恢复" if focus.is_empty() else "专注 · " + _direction_name(focus)
		caption.text = ("城里的门都关了。灯还亮着，鼓槌压在你的掌心里。" if int(ndata.number) == 1 else ndata.opening) if elapsed < 10 else "海风把灯芯吹斜了。你侧耳，等下一阵动静。"
	else:
		var lines: Array[String] = []
		active.sort_custom(func(a, b): return a.direction == focus and b.direction != focus)
		for c in active.slice(0, 2):
			var clear = observations.get(c.id, false)
			lines.append("%s  %s" % [_direction_name(c.direction), c.clear if clear else c.vague])
		caption_source.text = ("凝神片刻，辨认声音……" if active.any(func(c): return c.direction == focus and not observations.get(c.id, false)) else "侧耳听清") if not focus.is_empty() else "声 音 正 在 发 生"
		caption.text = "\n".join(lines)

func _direction_name(id: String) -> String:
	for d in WatchRules.story().DIRECTIONS:
		if d.id == id: return d.label
	return "四周"

func _visible_account_body(entry: Dictionary) -> String:
	# Historical version-one reports are preserved for replay, while their
	# presentation must still respect casualties from earlier nights.
	if entry.saved.size() < 20:
		return str(entry.body).replace("每一扇门里的人，都还在。", "昨夜没有再失去谁。留下来的人，又开始了平常的一天。")
	return entry.body

func _process(delta):
	if is_instance_valid(grade): grade.material.set_shader_parameter("clock", 0 if settings.reduced_motion else Time.get_ticks_msec() / 1000.0)
	if toast_left > 0:
		toast_left -= delta
		if toast_left <= 0: toast.hide()
	if is_paused: return
	if phase == "night":
		var rate = 2.0 if fast and _active_clues().is_empty() else 1.0
		elapsed = minf(ndata.duration, elapsed + delta * rate)
		for c in ndata.clues:
			if elapsed >= c.at and c.id not in heard:
				heard.append(c.id)
				observations[c.id] = false
				if elapsed < c.at + c.duration:
					var audible = c.duplicate()
					audible.duration = minf(c.duration, c.at + c.duration - elapsed)
					audible.offset = elapsed - c.at
					audio.cue(audible)
		for c in _active_clues():
			if c.direction == focus:
				focus_times[c.id] = minf(.85, focus_times.get(c.id, 0.0) + delta)
				if focus_times[c.id] >= .85: observations[c.id] = true
		_update_hud()
		if elapsed >= ndata.duration: _begin_long()
	elif phase == "long":
		phase_time += delta
		if phase_time >= 8: _resolve_night()
	elif phase == "dawn":
		phase_time = minf(27.0, phase_time + delta)
		_update_cinema()
	if phase in ["night", "long", "dawn"]:
		save_clock += delta
		if save_clock >= 5:
			save_clock = 0
			_persist()

func _session() -> Dictionary:
	return {"phase": phase, "elapsed": elapsed, "phase_time": phase_time,
		"focus": focus, "alarm": alarm, "heard": heard.duplicate(), "observations": observations.duplicate(), "focus_times": focus_times.duplicate(),"refused_first":settings.refused_first}

func _persist():
	if is_instance_valid(opening):
		opening.checkpoint()
		return
	if state.is_empty() or phase not in ["night", "long", "dawn", "ending"]: return
	# v3 keeps a start-of-night checkpoint. Mid-night exit replays that night;
	# periodic/pause/quit callbacks must not save a decision or partial clock.
	if int(state.version) == 3 and phase != "ending" and not (phase == "night" and elapsed == 0): return
	var saved = WatchStore.envelope(state, _session())
	save_ok = WatchStore.atomic_json(WatchStore.SAVE, saved)
	if not save_ok: _notify(WatchStore.last_error)
	else: cached_save = saved

func _restore(saved: Dictionary):
	if saved.get("session",{}).get("phase") == "opening":
		_clear_opening()
		_launch_opening(saved)
		return
	if not WatchStore.validate_session(saved):
		_notify("存档无法读取。原存档未被替换。")
		return
	_clear_opening()
	_clear_prologue()
	state = saved.state.duplicate(true)
	var session = saved.session.duplicate(true)
	if session.get("refused_first",false):
		settings.refused_first = true
		WatchStore.atomic_json(WatchStore.SETTINGS,settings)
	if int(state.version) == 3 and session.phase in ["night","long"]:
		_begin_night()
		return
	observations = session.get("observations", {}).duplicate()
	focus_times = session.get("focus_times", {}).duplicate()
	if session.phase == "ending":
		_show_ending()
		return
	if session.phase == "dawn":
		phase = "dawn"
		report = state.history[-1].duplicate(true)
		phase_time = session.phase_time
		elapsed = session.elapsed
		alarm = session.alarm
		heard = session.heard
		cinema_stage = -1
		menu.hide(); hud.hide(); black.hide(); cinema.show(); ending_layer.hide()
		world.set_mode("dawn")
		world.prepare_dawn(state, report, phase_time)
		audio.set_mode("dawn", phase_time)
		audio.narrate(report.outcome, int(report.night) == 1 and report.outcome == "quiet", phase_time)
		_start_optional_video(report.outcome, phase_time)
		_update_cinema()
		return
	_begin_night()
	elapsed = session.elapsed
	focus = session.focus
	heard = session.heard
	observations = session.get("observations", {}).duplicate()
	focus_times = session.get("focus_times", {}).duplicate()
	world.set_focus(focus)
	audio.set_focus(focus)
	if session.phase == "long":
		alarm = session.alarm
		_begin_long()
		phase_time = session.phase_time
	else:
		for c in _active_clues():
			var remaining = c.duplicate()
			remaining.duration = c.at + c.duration - elapsed
			remaining.offset = elapsed - c.at
			audio.cue(remaining)
	_update_hud()
	_persist()

func _modal(id: String, title: String):
	if opening is WatchDirector: opening.ds.stop_preview()
	if is_instance_valid(overlay): overlay.queue_free()
	overlay_id = id
	is_paused = true
	get_tree().paused = true
	cinema_video.paused = true
	if is_instance_valid(opening): opening.view.movie.paused = true
	audio.stop_audition()
	if phase != "menu": _persist()
	overlay = Control.new()
	_fill(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(overlay)
	var dim = ColorRect.new()
	_fill(dim)
	dim.color = Color(.005, .012, .018, .78)
	overlay.add_child(dim)
	var card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color("e7dbc3"), Color("917954"),0))
	card.name = "Card"
	overlay.add_child(card)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)
	var header = HBoxContainer.new()
	column.add_child(header)
	overlay_title = _text(header, title, 31, GOLD)
	overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(header, "返回 Esc", _close_modal)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	overlay_body = VBoxContainer.new()
	overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_body.add_theme_constant_override("separation", 14)
	scroll.add_child(overlay_body)
	_resize()

func _close_modal():
	if opening is WatchDirector: opening.ds.stop_preview()
	if is_instance_valid(overlay):
		overlay.queue_free()
		overlay = null
	overlay_id = ""
	is_paused = false
	get_tree().paused = false
	cinema_video.paused = false
	if is_instance_valid(opening): opening.view.movie.paused = false
	audio.stop_audition()
	if phase == "menu": audio.set_mode("menu")

func _pause_menu():
	if opening is WatchDirector: opening.pause_menu(); return
	if phase == "menu": return
	_modal("pause", "歇一歇，夜还在。")
	_text(overlay_body, "字幕、声音和光晕均已暂停。" if phase == "preface" else ("陈伯的声音和海风暂时停了。" if phase == "prologue" else "守夜、声音和晨间镜头均已暂停。"), 22, MUTED)
	_button(overlay_body, "继续守望", _close_modal, true)
	_button(overlay_body, "声音与画面", _show_settings)
	if phase not in ["opening", "preface", "prologue"]:
		if state.get("version",2) < 3: _button(overlay_body, "回想陈伯的叮嘱", func(): _school(false))
		_button(overlay_body, "导出存档备份", _export_save)
		_button(overlay_body, "导入存档备份", _import_panel)
	_button(overlay_body, "返回题名", _return_menu)
	_text(overlay_body, "Space 跳过对白与过场；试敲与第一夜聆听保留。\n轻触海面，靠近听；轻触鼓沿，试敲或落槌。\nM 静音 · Esc 暂停" if phase == "opening" else "1 / A 西埠 · 2 / W 海面 · 3 / D 东礁 · 4 / S 城里\n0 环听 · Space 敲鼓 · F 候声加速\nJ 手记 · L 街坊 · M 静音 · Esc 暂停", 19, MUTED)

func _school(start_after: bool):
	# This is an in-world memory, including when revisited from a paused watch.
	_clear_preface()
	prologue_return = WatchStore.envelope(state.duplicate(true), _session()) if phase in ["night", "long", "dawn", "ending"] and not state.is_empty() else {}
	prologue_start_after = start_after
	_close_modal()
	phase = "prologue"
	menu.hide()
	hud.hide()
	cinema.hide()
	black.hide()
	ending_layer.hide()
	cinema_video.stop()
	cinema_video.stream = null
	if is_instance_valid(prologue): prologue.queue_free()
	prologue = WatchPrologue.new()
	ui.add_child(prologue)
	prologue.completed.connect(_finish_prologue)
	prologue.setup(self)

func _clear_prologue():
	_clear_preface()
	if is_instance_valid(prologue):
		prologue.finished = true
		prologue.queue_free()
	prologue = null
	prologue_return = {}

func _finish_prologue():
	if is_instance_valid(prologue): prologue.queue_free()
	prologue = null
	settings.tutorial_seen = true
	WatchStore.atomic_json(WatchStore.SETTINGS, settings)
	if prologue_start_after: _start_run()
	elif not prologue_return.is_empty(): _restore(prologue_return)
	else: _show_menu()
	prologue_return = {}

func _show_settings():
	if opening is WatchDirector: opening.settings(); return
	_modal("settings", "听见海，也看得清。")
	for pair in [["volume", "总音量"], ["ambience", "海风与潮声"], ["effects", "声音线索"], ["dialogue", "人物说话"], ["music", "晨间音乐"]]:
		var key = str(pair[0])
		_text(overlay_body, pair[1], 20, GOLD)
		var slider = HSlider.new()
		slider.min_value = 0
		slider.max_value = 1
		slider.step = .01
		slider.value = settings[key]
		slider.custom_minimum_size.y = 32
		slider.value_changed.connect(func(value):
			settings[key] = value
			_apply_settings())
		overlay_body.add_child(slider)
	for pair in [["subtitles", "字幕"], ["pure_audio", "纯粹听觉模式"], ["mute", "静音（M）"], ["waves", "显示声音方向波纹"], ["large_text", "更大的文字"], ["reduced_motion", "减少镜头移动与闪烁"], ["low_quality", "轻量画面（推荐低配置设备）"]]:
		var key = str(pair[0])
		var check = CheckButton.new()
		check.text = pair[1]
		check.button_pressed = settings[key]
		check.custom_minimum_size.y = 45
		check.toggled.connect(func(value):
			settings[key] = value
			_apply_settings())
		overlay_body.add_child(check)
	_button(overlay_body, "试听当前音量 · 海浪", func(): audio.preview("surf"))
	_button(overlay_body, "导入存档备份", _import_panel)
	_text(overlay_body, "聆听阶段不播放背景音乐。线索出现时，海风会轻轻退后。\n字幕始终保留。波纹反映正在播放的声音，不显示隐藏敌情。", 18, MUTED)

func _apply_settings():
	audio.configure(settings)
	world.set_quality(settings.low_quality, settings.reduced_motion)
	if is_instance_valid(opening): opening.apply_accessibility()
	elif is_instance_valid(presentation): presentation.visible = not settings.pure_audio
	theme.default_font_size = 25 if settings.large_text else 21
	_resize_text(ui)
	WatchStore.atomic_json(WatchStore.SETTINGS, settings)

func _resize_text(node: Node):
	if node is Label and node.has_meta("base_size"):
		node.add_theme_font_size_override("font_size", int(node.get_meta("base_size") * (1.18 if settings.large_text else 1.0)))
	for child in node.get_children(): _resize_text(child)

func _show_journal():
	_modal("journal", "更簿 · 听过的夜")
	if state.is_empty():
		_text(overlay_body, "还未入夜。", 23)
		return
	if phase in ["night", "long"]:
		_text(overlay_body, "本夜 · " + ndata.title, 24, GOLD)
		var entries = ndata.clues.filter(func(c): return c.id in heard)
		if entries.is_empty(): _text(overlay_body, "潮声还未送来别的消息。", 20)
		for c in entries:
			_text(overlay_body, "%s · %s" % [_direction_name(c.direction), c.clear if observations.get(c.id, false) else c.vague], 20)
	for r in state.history:
		_space(overlay_body, 12)
		_text(overlay_body, "第%s夜 · %s" % [NIGHT_WORDS[int(r.night) - 1], r.title], 25, GOLD)
		_text(overlay_body, r.heading + "\n" + _visible_account_body(r), 21)
		_text(overlay_body, "敲鼓" if r.alarm else "沉默", 17, MUTED)
		for p in r.lost: _text(overlay_body, "失去：%s · %s" % [p.name, p.street], 20, Color("d6a091"))
		_text(overlay_body, r.morning.text + ("\n" + r.morning.response if not r.morning.response.is_empty() else ""), 20)
		for line in r.damage: _text(overlay_body, line, 18, MUTED)

func _show_roster():
	_modal("roster", "街坊 · 每一扇门后的人")
	var people = WatchRules.story().RESIDENTS if state.is_empty() else state.residents
	for p in people:
		var living = p.get("alive", true)
		_text(overlay_body, "%s  ·  %s" % [p.name, p.street], 24, GOLD if living else Color("9a8d87"))
		_text(overlay_body, p.role + ("\n第%s夜后，这扇门没有再打开。" % NIGHT_WORDS[int(p.lostOn) - 1] if not living else ""), 19, MUTED)

func _show_collection():
	_modal("collection", "灯火集")
	var found = WatchStore.read_json(WatchStore.COLLECTION)
	if not found is Array: found = []
	if "refused" in found:
		_text(overlay_body,"那人不是我",29,GOLD)
		_text(overlay_body,"海会照常涨落。只是鼓楼上的灯，是陈伯自己点的。",21)
	for id in WatchRules.story().ENDINGS:
		var ending = WatchRules.story().ENDINGS[id]
		_text(overlay_body, ending.title if id in found else "尚未点亮", 29, GOLD if id in found else MUTED)
		if id in found: _text(overlay_body, ending.subtitle, 21)
	_text(overlay_body, "有些夜，需要再听一次。", 19, MUTED)

func _show_credits():
	_modal("credits", "制作与素材")
	_text(overlay_body, "《更》 · THE NIGHT WATCH", 30, GOLD)
	_text(overlay_body, "设计署名：望秦社\nGodot 4.7 · 九夜守望", 22)
	_text(overlay_body, "海浪实录：mnalis · CC BY 3.0\n犬吠实录：Amada44 · CC BY-SA 3.0\n砂砾脚步：Gravity Sound · CC BY 4.0", 21)
	_text(overlay_body, "团队原创及有权再授权的画面、声音、音乐、对白和叙事文本：CC BY 4.0。\n环境海浪：L.Finck · CC0 1.0；环境风声：dhallcomposer · CC0 1.0。第三方录音保留原许可及署名，犬吠改编仍以 CC BY-SA 3.0 发布。", 20)
	_text(overlay_body, "项目代码：AGPL-3.0-only\n字体：Noto Serif SC · SIL Open Font License 1.1\n引擎：Godot Engine · MIT", 21)
	_text(overlay_body, "完整许可见 LICENSE、ASSET_LICENSE.md、AUDIO_CREDITS.md、MEDIA_CREDITS.md 与 LICENSES/。\n对应源码与构建方法：https://github.com/yangyi626/geng-watch\n发行包 SOURCE_VERSION.json 记录对应提交。", 19, MUTED)
	var source_url = "https://github.com/yangyi626/geng-watch"
	if FileAccess.file_exists("res://data/build_info.json"):
		var build_info = JSON.parse_string(FileAccess.get_file_as_string("res://data/build_info.json"))
		if build_info is Dictionary and str(build_info.get("commit", "")).length() == 40:
			source_url += "/tree/" + str(build_info.commit)
	_button(overlay_body, "查看本版本完整源码", func(): OS.shell_open(source_url))
	_button(overlay_body,"引擎及第三方许可全文",_show_engine_licenses)

func _show_engine_licenses():
	_modal("engine-licenses","引擎及第三方许可")
	_text(overlay_body,Engine.get_license_text(),16,MUTED)
	_button(overlay_body,"返回制作与素材",_show_credits)

func _return_menu():
	_persist()
	_close_modal()
	if is_instance_valid(opening):
		menu.hide()
		opening.title()
		return
	cached_save = WatchStore.load_run()
	menu.queue_free()
	_build_menu()
	_resize()
	_show_menu()

func _export_save():
	_persist()
	var data = opening.export_record() if opening is WatchDirector else WatchStore.envelope(state, _session())
	if data.is_empty(): _notify("目前没有可导出的守夜进度。"); return
	var content = JSON.stringify(data, "  ")
	var filename = "geng-director-v7.json" if opening is WatchDirector else "geng-save.json"
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(content.to_utf8_buffer(), filename, "application/json")
		_notify("存档备份已交给浏览器下载。")
		return
	dialog = FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.json ; 守夜存档"])
	dialog.current_file = filename
	dialog.file_selected.connect(func(path):
		var file = FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(content)
			_notify("已导出存档。")
		else: _notify("无法写入所选文件。"))
	ui.add_child(dialog)
	dialog.popup_centered_ratio(.8)
	dialog.close_requested.connect(dialog.queue_free)

func _import_panel():
	_modal("import", "导入守夜存档")
	_text(overlay_body, "打开备份 JSON，粘贴其全部内容。确认通过后会替换本地进度；读取失败时保留原存档。", 21)
	var edit = TextEdit.new()
	edit.custom_minimum_size.y = 220
	edit.placeholder_text = "粘贴 geng-director-v7.json 的内容" if opening is WatchDirector else "粘贴 geng-save.json 的内容"
	overlay_body.add_child(edit)
	_button(overlay_body, "校验并导入", func():
		if edit.text.to_utf8_buffer().size() > WatchStore.LIMIT:
			_notify("备份超过 1 MiB，无法导入。")
			return
		var data = JSON.parse_string(edit.text)
		if opening is WatchDirector:
			if opening.import_record(data): _notify("已恢复V7守夜进度；从本夜开头继续。")
			else: _notify("备份格式或进度不完整，未替换当前存档。")
			return
		if not WatchStore.validate_session(data):
			_notify("备份格式或进度不完整，未替换当前存档。")
			return
		_close_modal()
		_restore(data)
		_persist()
		_notify("已恢复守夜进度。"), true)

func _notify(message: String):
	toast.text = message
	toast_left = 5.0
	toast.show()
	ui.move_child(toast, ui.get_child_count() - 1)

func _input(event):
	if is_instance_valid(opening) and not is_instance_valid(overlay):
		if opening.input_event(event): get_viewport().set_input_as_handled()
		return
	if phase == "preface" and is_instance_valid(preface) and not is_instance_valid(overlay):
		var system_key = event is InputEventKey and event.physical_keycode in [KEY_ESCAPE, KEY_M]
		if not system_key and preface.handle_input(event):
			get_viewport().set_input_as_handled()
			return
	if phase == "prologue" and is_instance_valid(prologue) and not is_instance_valid(overlay) and event is InputEventMouseButton:
		if prologue.handle_input(event): get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key = event.physical_keycode
	if key == KEY_ESCAPE:
		if is_instance_valid(overlay): _close_modal()
		elif phase != "menu": _pause_menu()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(overlay): return
	if phase == "prologue" and is_instance_valid(prologue) and key != KEY_M:
		if prologue.handle_input(event): get_viewport().set_input_as_handled()
		return
	if key == KEY_M:
		settings.mute = not settings.mute
		_apply_settings()
		_notify("声音已关闭；字幕保留。" if settings.mute else "声音已恢复。")
	elif key == KEY_J and phase != "menu": _show_journal()
	elif key == KEY_L and phase != "menu": _show_roster()
	elif phase == "dawn" and key == KEY_ENTER: _skip_cinema()
	elif phase == "night":
		match key:
			KEY_1, KEY_A: _set_focus("west")
			KEY_2, KEY_W: _set_focus("sea")
			KEY_3, KEY_D: _set_focus("east")
			KEY_4, KEY_S: _set_focus("town")
			KEY_0: _set_focus(focus)
			KEY_SPACE: _strike()
			KEY_F: _toggle_speed()
			_: return
	else: return
	get_viewport().set_input_as_handled()

func _quit(exit_code = 0):
	if closing: return
	closing = true
	set_process(false)
	if is_instance_valid(opening):
		opening.checkpoint()
		_clear_opening()
	_clear_preface()
	if is_instance_valid(presentation): presentation.shutdown()
	_persist()
	cinema_video.stop()
	cinema_video.stream = null
	audio.shutdown()
	# The mixer retires stopped Ogg playback asynchronously. Keep the tree
	# alive briefly so a normal window close also releases looping decoders.
	await get_tree().create_timer(.25).timeout
	get_tree().quit(exit_code)

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_node_ready() and phase in ["night", "long", "dawn", "opening", "preface", "prologue"] and not is_paused: _pause_menu()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready(): _persist()
