class_name WatchAudio
extends Node
## Local, streamed sound. Direction buses filter what the listener does not focus on.
## This class accepts audible cue attributes only; it never receives a threat value.

const POSITIONS = {
	"west": Vector3(-23, 5, -17), "sea": Vector3(0, 5, -30),
	"east": Vector3(25, 5, -18), "town": Vector3(3, 3, 23)
}
var streams = {}
var voices: Array = []
var beds: Array = []
var music: AudioStreamPlayer
var audition: AudioStreamPlayer
var focus = ""
var active_mode = "menu"
var muted = false
var filters = {}
var duck = 1.0

func _exit_tree():
	shutdown()

func shutdown():
	# Release looping decoders before the audio server shuts down. Merely
	# freeing the player leaves its active playback queued on the mixer.
	set_process(false)
	for player in get_children():
		if player is AudioStreamPlayer or player is AudioStreamPlayer3D:
			player.stop()
			player.stream = null
	voices.clear()
	beds.clear()
	music = null
	audition = null
	streams.clear()
	filters.clear()

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for name in ["sea_bed", "wind_bed", "surf", "oar", "metal", "steps", "whisper", "voice", "bird", "dog", "bell", "drum", "dawn_music"]:
		streams[name] = load("res://assets/audio/%s.ogg" % name)
	for direction in POSITIONS:
		var index = AudioServer.get_bus_index("Clue_" + direction)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, "Clue_" + direction)
			AudioServer.set_bus_send(index, "Clues")
			var filter = AudioEffectLowPassFilter.new()
			AudioServer.add_bus_effect(index, filter)
		filters[direction] = AudioServer.get_bus_effect(index, 0)
	for name in ["sea_bed", "wind_bed"]:
		var player = AudioStreamPlayer.new()
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.stream = streams[name].duplicate()
		player.stream.loop = true
		player.bus = "Ambience"
		player.volume_db = -12 if name == "wind_bed" else -7
		add_child(player)
		beds.append(player)
		player.play()
	music = AudioStreamPlayer.new()
	music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	music.stream = streams.dawn_music
	music.bus = "Music"
	add_child(music)
	audition = AudioStreamPlayer.new()
	audition.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	audition.process_mode = Node.PROCESS_MODE_ALWAYS
	audition.bus = "Clues"
	add_child(audition)

func configure(settings: Dictionary):
	muted = settings.mute
	AudioServer.set_bus_mute(0, muted)
	for pair in [["Master", "volume"], ["Ambience", "ambience"], ["Clues", "effects"], ["Music", "music"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(pair[0]), linear_to_db(maxf(.0001, settings[pair[1]])))

func set_mode(next_mode: String):
	active_mode = next_mode
	stop_clues()
	stop_audition()
	if next_mode in ["dawn", "ending"]:
		music.play()
	else:
		music.stop()

func set_focus(direction: String):
	focus = direction

func cue(data: Dictionary):
	if not streams.has(data.kind): return
	var player = AudioStreamPlayer3D.new()
	# Web sample playback bypasses buses/effects. Stream mixing keeps the
	# direction filters and ambience ducking consistent with desktop exports.
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.stream = streams[data.kind]
	player.bus = "Clue_" + data.direction
	player.position = POSITIONS[data.direction]
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.panning_strength = 1.25
	player.volume_db = linear_to_db(float(data.intensity)) + 1.0
	player.max_db = 3.0
	add_child(player)
	player.play()
	voices.append({"node": player, "left": float(data.duration)})

func stop_clues():
	for voice in voices:
		voice.node.stop()
		voice.node.queue_free()
	voices.clear()

func preview(kind: String):
	stop_audition()
	if streams.has(kind):
		audition.stream = streams[kind]
		audition.volume_db = -3 if kind == "drum" else 0
		audition.play()

func stop_audition():
	if is_instance_valid(audition): audition.stop()

func drum():
	_one_shot("drum", "Interface", 0)

func _one_shot(kind: String, bus: String, level: float):
	var player = AudioStreamPlayer.new()
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.stream = streams[kind]
	player.bus = bus
	player.volume_db = level
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func long_night(alarm: bool):
	# Deliberately ambiguous: tension sounds never disclose the hidden outcome.
	if alarm:
		_one_shot("steps", "Ambience", -12)
		_one_shot("metal", "Ambience", -16)

func _process(delta):
	duck = move_toward(duck, .65 if not voices.is_empty() else 1.0, delta * .65)
	for i in range(beds.size()):
		var base = -12.0 if i == 1 else -7.0
		beds[i].volume_db = base + linear_to_db(duck) + (-5.0 if active_mode == "tutorial" else 0.0)
	for direction in POSITIONS:
		var target = 0.0 if focus.is_empty() or direction == focus else -12.0
		var index = AudioServer.get_bus_index("Clue_" + direction)
		AudioServer.set_bus_volume_db(index, lerpf(AudioServer.get_bus_volume_db(index), target, 1.0 - exp(-delta * 8)))
		filters[direction].cutoff_hz = lerpf(filters[direction].cutoff_hz, (14000.0 if focus.is_empty() else (9000.0 if focus == direction else 850.0)), 1.0 - exp(-delta * 8))
	for i in range(voices.size() - 1, -1, -1):
		var voice = voices[i]
		voice.left -= delta
		if voice.left <= 0:
			voice.node.stop()
			voice.node.queue_free()
			voices.remove_at(i)
		elif not voice.node.playing:
			voice.node.play()
