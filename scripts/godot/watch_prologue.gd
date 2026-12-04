class_name WatchPrologue
extends Control
## A first watch with Chen Bo: sounds belong to the scene, actions follow the story.

signal completed

var game: Node
var story: Dictionary
var stage = -1
var stage_time = 0.0
var wait_time = 0.0
var looked_at = ""
var listening_time = 0.0
var acted = false
var finished = false
var last_tick = Time.get_ticks_msec()
var card: PanelContainer
var narrative: Label
var dialogue: Label
var gesture: Button
var voice_started = false
var curtain: ColorRect
var night_title: Label

func setup(host: Node):
	game = host
	story = JSON.parse_string(FileAccess.get_file_as_string("res://data/prologue.json"))
	theme = game.theme
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title = Label.new()
	title.text = story.title
	title.position = Vector2(30, 24)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", game.GOLD)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	var skip = Button.new()
	skip.text = "直接上更 · Enter" if game.prologue_start_after else "返回 · Enter"
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.position = Vector2(-230, 24)
	skip.size = Vector2(206, 46)
	skip.pressed.connect(finish)
	add_child(skip)
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", game._link_box())
	add_child(card)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	narrative = Label.new()
	narrative.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	narrative.add_theme_font_size_override("font_size", 19 if not game.settings.large_text else 23)
	narrative.add_theme_color_override("font_color", game.MUTED)
	narrative.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(narrative)
	dialogue = Label.new()
	dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue.add_theme_font_size_override("font_size", 26 if not game.settings.large_text else 31)
	dialogue.add_theme_color_override("font_color", game.PAPER)
	dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(dialogue)
	gesture = Button.new()
	gesture.add_theme_font_size_override("font_size", 19)
	gesture.add_theme_stylebox_override("normal", game._link_box())
	gesture.pressed.connect(_gesture)
	add_child(gesture)
	curtain = ColorRect.new()
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.color = Color(0, 0, 0, 0)
	add_child(curtain)
	night_title = Label.new()
	night_title.text = "第 一 夜" if game.prologue_start_after else "灯 还 在"
	night_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	night_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	night_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	night_title.add_theme_font_size_override("font_size", 34)
	night_title.add_theme_color_override("font_color", game.PAPER)
	night_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	night_title.modulate.a = 0
	curtain.add_child(night_title)
	game.world.begin_prologue()
	game.audio.set_mode("prologue")
	game.audio.set_soundscape(false)
	game.audio.set_focus("")
	_enter(0)

func _enter(index: int):
	last_tick = Time.get_ticks_msec()
	stage = index
	stage_time = 0
	listening_time = 0
	acted = false
	looked_at = game.world.focus_direction if game.world.focus_direction in ["sea", "west"] else ""
	var beat = story.stages[stage]
	voice_started = false
	narrative.text = beat.narrative
	dialogue.text = story.speaker + "：" + beat.text
	var length = game.audio.streams[beat.voice].get_length() if game.audio.streams.has(beat.voice) else float(beat.text.length()) / 4.5
	wait_time = maxf(beat.min_time, float(beat.get("voice_delay", 0)) + length + .7)
	card.visible = float(beat.get("voice_delay", 0)) == 0
	if card.visible: _begin_voice()
	match beat.action:
		"auto":
			gesture.hide()
			if stage == 0:
				game.world.set_focus("lamp")
				_sound("steps", "town", 3.0, .22)
			else:
				game.world.set_focus("sea")
				game.audio.set_focus("sea")
				game.world.depart_prologue()
				_sound("steps", "town", 5.0, .3)
		"sea":
			gesture.text = "抬头望向海面 · W / 2"
			gesture.show()
			_sound("surf", "sea", 100.0, .6)
			_sound("bird", "sea", 3.0, .35)
		"west":
			gesture.text = "循声望向西埠 · A / 1"
			gesture.show()
			_sound("oar", "west", 100.0, .65)
		"drum":
			game.audio.stop_clues()
			game.audio.set_focus("")
			game.world.set_focus("drum")
			gesture.text = "轻试鼓沿 · Space"
			gesture.show()
	_layout()
	_update_staging()

func _begin_voice():
	voice_started = true
	card.show()
	game.audio.narrate_named(story.stages[stage].voice)

func _update_staging():
	var beat = story.stages[stage]
	if beat.action != "auto": gesture.visible = not acted and stage_time >= float(beat.get("action_after", 0))
	var closing_age = stage_time - 12.0 if stage == story.stages.size() - 1 else -1.0
	curtain.color = Color(0, 0, 0, clampf(closing_age / 3.0, 0, 1))
	night_title.modulate.a = clampf((closing_age - 0.5) / 1.5, 0, 1)

func _sound(kind: String, direction: String, duration: float, intensity: float):
	game.audio.cue({"kind":kind, "sample":kind, "direction":direction, "duration":duration, "intensity":intensity})

func _gesture():
	var action = str(story.stages[stage].action)
	if stage_time < float(story.stages[stage].get("action_after", 0)): return
	if action == "drum":
		if acted: return
		acted = true
		game.audio._one_shot("drum", "Interface", -12)
		game.world.strike_drum()
		gesture.hide()
		return
	look(action)

func look(direction: String):
	if direction not in ["sea", "west"]: return
	if direction == story.stages[stage].action and stage_time < float(story.stages[stage].get("action_after", 0)): return
	looked_at = direction
	listening_time = 0
	game.world.set_focus(direction)
	game.audio.set_focus(direction)

func handle_input(event: InputEvent) -> bool:
	if finished or game.is_paused: return false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ENTER: finish(); return true
			KEY_W, KEY_2: look("sea"); return true
			KEY_A, KEY_1: look("west"); return true
			KEY_SPACE:
				if story.stages[stage].action == "drum": _gesture()
				return true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var h = get_viewport_rect().size.y
		var w = get_viewport_rect().size.x
		if event.position.y < 95 or event.position.y > card.position.y - 10: return false
		var action = str(story.stages[stage].action)
		if event.position.distance_to(game.presentation.target_position(action)) < 165:
			_gesture(); return true
		if action == "sea" and event.position.x > w * .32:
			look("sea"); return true
		if action == "west" and event.position.x < w * .42:
			look("west"); return true
		if action == "drum" and event.position.distance_to(gesture.position + gesture.size / 2) < 180:
			_gesture(); return true
	return false

func _notification(what):
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED]: last_tick = Time.get_ticks_msec()

func _process(_delta: float):
	# Spoken scenes follow elapsed listening time even when rendering is slow.
	var now = Time.get_ticks_msec()
	var elapsed = maxf(0, (now - last_tick) / 1000.0)
	last_tick = now
	_tick(elapsed)

func _tick(delta: float):
	if finished: return
	stage_time += delta
	if not voice_started and stage_time >= float(story.stages[stage].get("voice_delay", 0)): _begin_voice()
	var action = str(story.stages[stage].action)
	if action in ["sea", "west"] and looked_at == action:
		listening_time += delta
		if listening_time >= .85:
			acted = true
			gesture.hide()
	if stage_time >= wait_time and (action == "auto" or acted):
		if stage + 1 == story.stages.size(): finish()
		else: _enter(stage + 1)
	_update_staging()
	_layout()

func _layout():
	var size = get_viewport_rect().size
	dialogue.add_theme_font_size_override("font_size", 31 if game.settings.large_text else 26)
	narrative.add_theme_font_size_override("font_size", 23 if game.settings.large_text else 19)
	var width = minf(1040, size.x - 48)
	card.size.x = width
	var height = maxf(150, card.get_combined_minimum_size().y)
	card.position = Vector2((size.x - width) / 2, size.y - height - 28)
	card.size.y = height
	if not gesture.visible: return
	var action = str(story.stages[stage].action)
	var point = game.presentation.target_position(action)
	gesture.size = Vector2(268, 46)
	gesture.position = Vector2(clampf(point.x - 134, 24, size.x - 292), clampf(point.y + 28, 115, card.position.y - 62))

func finish():
	if finished: return
	finished = true
	game.audio.stop_clues()
	game.audio.narration.stop()
	completed.emit()
