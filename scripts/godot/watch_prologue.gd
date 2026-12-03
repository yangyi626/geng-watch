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
	card.add_theme_stylebox_override("panel", game._style(Color(.02,.045,.056,.87)))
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
	gesture.add_theme_stylebox_override("normal", game._style(Color(.025,.055,.064,.75), Color(.42,.39,.26,.7)))
	gesture.pressed.connect(_gesture)
	add_child(gesture)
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
	narrative.text = beat.narrative
	dialogue.text = story.speaker + "：" + beat.text
	game.audio.narrate_named(beat.voice)
	var length = game.audio.streams[beat.voice].get_length() if game.audio.streams.has(beat.voice) else float(beat.text.length()) / 4.5
	wait_time = maxf(beat.min_time, length + .7)
	match beat.action:
		"auto":
			gesture.hide()
			if stage == 0: game.world.set_focus("lamp")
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

func _sound(kind: String, direction: String, duration: float, intensity: float):
	game.audio.cue({"kind":kind, "sample":kind, "direction":direction, "duration":duration, "intensity":intensity})

func _gesture():
	var action = str(story.stages[stage].action)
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
	var action = str(story.stages[stage].action)
	if action in ["sea", "west"] and looked_at == action:
		listening_time += delta
		if listening_time >= .85:
			acted = true
			gesture.hide()
	if stage_time >= wait_time and (action == "auto" or acted):
		if stage + 1 == story.stages.size(): finish()
		else: _enter(stage + 1)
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
	var target = game.world.prologue_target(action)
	var point = game.world.camera.unproject_position(target)
	gesture.size = Vector2(268, 46)
	gesture.position = Vector2(clampf(point.x - 134, 24, size.x - 292), clampf(point.y + 28, 115, card.position.y - 62))

func finish():
	if finished: return
	finished = true
	game.audio.stop_clues()
	game.audio.narration.stop()
	completed.emit()
