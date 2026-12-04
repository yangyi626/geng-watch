class_name WatchPreface
extends Control
## Black, type and local sound; the first watch starts only after the offered touch.

signal completed

const GATE_TIME = 55.0
const WARM_WHITE = Color("efe6d4")
var game: Node
var elapsed = 0.0
var touch_age = -1.0
var finished = false
var next_chime = GATE_TIME + 8.0
var chime_count = 0
var last_tick = Time.get_ticks_msec()
var canvas: ColorRect
var heading: Label
var role_first: Label
var role_second: Label
var hint: Label
var sea: AudioStreamPlayer
var wind: AudioStreamPlayer2D
var drum: AudioStreamPlayer
var chime: AudioStreamPlayer
var drum_age = -1.0
var drum_length = 1.5
var drum_level = -10.0
var revealed = false
var wind_active = false
var chime_age = -1.0
var underlay_hidden = false
var previous_disable_3d = false

func setup(host: Node):
	game = host
	theme = game.theme
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.audio.set_mode("preface")
	# Covered art and the 3D sky need no rendering during the black sequence.
	previous_disable_3d = get_viewport().disable_3d
	get_viewport().disable_3d = true
	game.presentation.hide()
	game.grade.hide()
	underlay_hidden = true
	canvas = ColorRect.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material = ShaderMaterial.new()
	material.shader = load("res://shaders/preface.gdshader")
	canvas.material = material
	add_child(canvas)
	heading = _label(34)
	role_first = _label(25)
	role_first.text = "他手里有一面鼓。"
	role_second = _label(25)
	role_second.text = "他唯一的敌人，是不确定。"
	hint = _label(16)
	hint.text = "轻触，开始"
	sea = _player("sea_bed", "Ambience")
	sea.stream = sea.stream.duplicate()
	sea.stream.loop = true
	drum = _player("drum", "Interface")
	chime = _player("bell", "Interface")
	wind = AudioStreamPlayer2D.new()
	wind.stream = game.audio.streams.wind
	wind.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	wind.bus = "Ambience"
	wind.max_distance = 20000
	wind.attenuation = 0
	wind.panning_strength = 1.2
	add_child(wind)
	_render()

func _player(sample: String, bus: String) -> AudioStreamPlayer:
	var player = AudioStreamPlayer.new()
	player.stream = game.audio.streams[sample]
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.bus = bus
	add_child(player)
	return player

func _label(font_size: int) -> Label:
	var label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", WARM_WHITE)
	label.add_theme_constant_override("line_spacing", 24)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

static func envelope(at: float, start: float, hold: float, fade = 3.0) -> float:
	return clampf(minf((at - start) / fade, (start + fade * 2.0 + hold - at) / fade), 0, 1)

func handle_input(event: InputEvent) -> bool:
	if finished or game.is_paused: return false
	if event is InputEventKey:
		if event.pressed and not event.echo and event.physical_keycode in [KEY_SPACE, KEY_ENTER]: activate()
		return true
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _inside_light(event.position): activate()
		return true
	if event is InputEventScreenTouch:
		if event.pressed and _inside_light(event.position): activate()
		return true
	return event is InputEventScreenDrag or event is InputEventMouseMotion

func _inside_light(point: Vector2) -> bool:
	var viewport = get_viewport_rect().size
	return point.distance_to(viewport * 0.5) <= maxf(72.0, viewport.x * 0.10)

func activate():
	if elapsed < GATE_TIME or touch_age >= 0 or finished: return
	touch_age = 0
	chime.stop()
	chime_age = -1
	_render()

func _notification(what):
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED]: last_tick = Time.get_ticks_msec()

func _process(_delta: float):
	var now = Time.get_ticks_msec()
	var delta = maxf(0, (now - last_tick) / 1000.0)
	last_tick = now
	_advance(delta)

func _advance(delta: float):
	if finished or game.is_paused: return
	var before = elapsed
	elapsed += maxf(delta, 0)
	if chime_age >= 0:
		chime_age += delta
		if chime_age >= 0.2: chime.stop(); chime_age = -1
	if elapsed >= 2.0 and not sea.playing: sea.play()
	if before < 12.6 and elapsed >= 12.6 and elapsed < 13.1:
		wind_active = true
		wind.play()
	if drum_age >= 0: drum_age += delta
	if before < 41.0 and elapsed >= 41.0 and elapsed < 42.5: _strike(-10, 1.5, elapsed - 41.0)
	if touch_age >= 0:
		var previous_touch = touch_age
		touch_age += delta
		if previous_touch < 0.1 and touch_age >= 0.1: _strike(-8, 2.0, touch_age - 0.1)
		if touch_age >= 0.5 and not revealed:
			revealed = true
			_show_scene()
			game.world.begin_prologue()
			game.world.set_focus("lamp")
		if touch_age >= 2.0:
			finished = true
			shutdown()
			completed.emit()
			return
	elif elapsed >= next_chime:
		# Missed reminders do not pile up after a suspended tab or slow frame.
		var recent = next_chime + floorf((elapsed - next_chime) / 11.0) * 11.0
		next_chime = recent + 11.0
		if elapsed - recent < 0.2:
			chime.volume_db = -28
			chime.play()
			chime_age = elapsed - recent
			chime_count += 1
	_update_audio()
	_render()

func _strike(level: float, length: float, offset = 0.0):
	drum_level = level
	drum_length = length
	drum_age = offset
	if offset < length:
		drum.volume_db = level
		drum.play(offset)

func _update_audio():
	var sea_level = -22.0
	if elapsed < 3.0: sea_level = lerpf(-60, -22, clampf(elapsed - 2, 0, 1))
	elif elapsed < 35: sea_level = lerpf(-22, -16, clampf((elapsed - 30) / 5, 0, 1))
	elif elapsed < 41: sea_level = lerpf(-16, -14, clampf(elapsed - 35, 0, 1))
	else: sea_level = lerpf(-14, -16, clampf((elapsed - 42.5) / 2.5, 0, 1))
	sea.volume_db = sea_level
	if wind_active:
		var age = elapsed - 12.6
		wind.position = Vector2(get_viewport_rect().size.x * lerpf(0.12, 0.88, clampf(age / 0.5, 0, 1)), get_viewport_rect().size.y * 0.5)
		wind.volume_db = -28 + linear_to_db(maxf(0.0001, sin(clampf(age / 0.5, 0, 1) * PI)))
		if age >= 0.5: wind.stop(); wind_active = false
	if drum_age >= 0:
		drum.volume_db = drum_level + linear_to_db(clampf((drum_length - drum_age) / 0.35, 0.0001, 1))
		if drum_age >= drum_length: drum.stop(); drum_age = -1

func _render():
	var viewport = get_viewport_rect().size
	canvas.material.set_shader_parameter("aspect", viewport.x / maxf(viewport.y, 1))
	canvas.material.set_shader_parameter("gate_age", elapsed - GATE_TIME)
	canvas.material.set_shader_parameter("touch_age", touch_age)
	canvas.material.set_shader_parameter("reduced_motion", game.settings.reduced_motion)
	heading.text = "明 · 洪武二十年" if elapsed < 12 else ("东南沿海，倭患方烈" if elapsed < 22 else "宁村海防卫所，兵力不足。\n守夜的，只剩一个人。")
	heading.modulate.a = envelope(elapsed, 3, 3) if elapsed < 12 else (envelope(elapsed, 12, 3) if elapsed < 22 else envelope(elapsed, 22, 5))
	role_first.modulate.a = envelope(elapsed, 35, 12)
	role_second.modulate.a = envelope(elapsed, 38, 9)
	var breath = 0.5 if game.settings.reduced_motion else 0.5 - 0.5 * cos(maxf(0, elapsed - GATE_TIME) * PI)
	hint.modulate.a = (0.3 + 0.3 * breath) * clampf((elapsed - GATE_TIME) / 1.5, 0, 1)
	if touch_age >= 0: hint.modulate.a *= clampf(1 - touch_age / 0.2, 0, 1)
	_place(heading, 0.5, 180, 34)
	_place(role_first, 0.5 - 0.035, 52, 25)
	_place(role_second, 0.5 + 0.035, 52, 25)
	_place(hint, 0.5 + 0.078 * viewport.x / viewport.y + 0.05, 38, 16)

func _place(label: Label, center_y: float, height: float, font_size: int):
	var viewport = get_viewport_rect().size
	var scale = clampf(viewport.x / 1440.0, 0.78, 1.15) * (1.18 if game.settings.large_text else 1.0)
	label.add_theme_font_size_override("font_size", roundi(font_size * scale))
	label.position = Vector2(24, viewport.y * center_y - height / 2)
	label.size = Vector2(maxf(1, viewport.x - 48), height)

func shutdown():
	set_process(false)
	_show_scene()
	for player in [sea, wind, drum, chime]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

func _show_scene():
	if not underlay_hidden: return
	get_viewport().disable_3d = previous_disable_3d
	game.presentation.show()
	game.grade.show()
	underlay_hidden = false

func _exit_tree():
	shutdown()
