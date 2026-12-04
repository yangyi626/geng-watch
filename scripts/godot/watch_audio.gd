class_name WatchAudio
extends Node
## Local, streamed sound. Direction buses filter what the listener does not focus on.
## This class accepts audible cue attributes only; it never receives a threat value.

const POSITIONS = {
	"west": Vector2(-600, 0), "sea": Vector2(0, -250),
	"east": Vector2(600, 0), "town": Vector2(0, 250)
}
var streams = {}
var voices: Array = []
var beds: Array = []
var music: AudioStreamPlayer
var audition: AudioStreamPlayer
var narration: AudioStreamPlayer
var narration_text = ""
var transcripts = {}
var focus = ""
var active_mode = "menu"
var strike_age = 100.0
var muted = false
var filters = {}
var duck = 1.0
var quiet_watch = false
var prologue_tick = Time.get_ticks_msec()

func _exit_tree():
	shutdown()

func shutdown():
	# Release looping decoders before the audio server shuts down. Merely
	# freeing the player leaves its active playback queued on the mixer.
	set_process(false)
	for player in get_children():
		if player is AudioStreamPlayer or player is AudioStreamPlayer2D:
			player.stop()
			player.stream = null
	voices.clear()
	beds.clear()
	music = null
	audition = null
	narration = null
	streams.clear()
	filters.clear()

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for name in ["sea_bed", "wind_bed", "surf", "oar", "metal", "steps", "whisper", "voice", "bird", "dog", "bell", "drum", "dawn_music"]:
		streams[name] = load("res://assets/audio/%s.ogg" % name)
	streams["strike_hit"] = preload("res://assets/audio/opening/drum_hit.ogg")
	streams["strike_tail"] = preload("res://assets/audio/opening/drum_reverb.ogg")
	for pair in [["oar_group", "oar"], ["wind", "wind_bed"]]:
		var path = "res://assets/audio/%s.ogg" % pair[0]
		streams[pair[0]] = load(path) if ResourceLoader.exists(path) else streams[pair[1]]
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio_manifest.json"))
	for entry in manifest.assets:
		if entry.has("transcript"):
			var name = entry.get("name", str(entry.file).get_file().get_basename())
			streams[name] = load("res://" + entry.file)
			transcripts[name] = entry.transcript
	if ResourceLoader.exists("res://assets/audio/ending_music.ogg"):
		streams["ending_music"] = load("res://assets/audio/ending_music.ogg")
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
		# Start beds only when their scene requests a mode; the new loader owns startup sound.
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
	narration = AudioStreamPlayer.new()
	narration.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	narration.bus = "Narration"
	add_child(narration)

func configure(settings: Dictionary):
	muted = settings.mute
	AudioServer.set_bus_mute(0, muted)
	for pair in [["Master", "volume"], ["Ambience", "ambience"], ["Clues", "effects"], ["Music", "music"], ["Narration", "dialogue"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(pair[0]), linear_to_db(maxf(.0001, settings[pair[1]])))

func set_mode(next_mode: String, from_time: float = 0):
	active_mode = next_mode
	for bed in beds:
		if next_mode == "preface": bed.stop()
		elif not bed.playing: bed.play()
	prologue_tick = Time.get_ticks_msec()
	stop_clues()
	stop_audition()
	narration.stop()
	narration_text = ""
	if next_mode in ["dawn", "ending"]:
		music.stream = streams.get("ending_music", streams.dawn_music).duplicate() if next_mode == "ending" else streams.dawn_music
		music.stream.loop = next_mode == "ending"
		if next_mode == "ending" or from_time < music.stream.get_length(): music.play(from_time)
		else: music.stop()
	else:
		music.stop()

func narrate(outcome: String, first_watch: bool = false, from_time: float = 0):
	var name = "first_watch_voice" if first_watch else "dawn_%s_voice" % outcome.replace("-", "_")
	narrate_named(name, from_time)

func narrate_named(name: String, from_time: float = 0):
	narration.stop()
	if not streams.has(name): return
	narration.stream = streams[name]
	narration_text = transcripts.get(name, "")
	if from_time < narration.stream.get_length(): narration.play(from_time)

func set_focus(direction: String):
	focus = direction

func set_soundscape(quiet: bool):
	quiet_watch = quiet

func cue(data: Dictionary):
	var sample = data.get("sample", data.kind)
	if not streams.has(sample): return
	var player = AudioStreamPlayer2D.new()
	# Web sample playback bypasses buses/effects. Stream mixing keeps the
	# direction filters and ambience ducking consistent with desktop exports.
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.stream = streams[sample]
	player.bus = "Clue_" + data.direction
	player.position = get_viewport().get_visible_rect().size*.5 + POSITIONS[data.direction]
	player.attenuation = 0
	player.max_distance = 20000
	player.panning_strength = 1.25
	player.volume_db = linear_to_db(float(data.intensity)) + 1.0
	add_child(player)
	var offset = maxf(0, float(data.get("offset", 0)))
	var repeating = data.kind not in ["voice", "whisper"]
	if repeating: offset = fposmod(offset, maxf(.01, player.stream.get_length()))
	var remaining = float(data.duration) if repeating else minf(data.duration, player.stream.get_length() - offset)
	if remaining <= 0:
		player.queue_free()
		return
	player.play(offset)
	voices.append({"node": player, "left": remaining, "repeat": repeating})

func cue_duration(data: Dictionary) -> float:
	var sample = data.get("sample", data.kind)
	return minf(data.duration, streams[sample].get_length()) if data.kind in ["voice", "whisper"] and streams.has(sample) else float(data.duration)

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
	strike_age = 0
	_one_shot("strike_hit","Interface",0)

func _one_shot(kind: String, bus: String, level: float):
	var player = AudioStreamPlayer.new()
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.stream = streams[kind]
	player.bus = bus
	player.volume_db = level
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func _notification(what):
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED]: prologue_tick = Time.get_ticks_msec()

func _process(delta):
	var last_age = strike_age
	strike_age += delta
	if last_age < .55 and strike_age >= .55: _one_shot("strike_tail","Interface",-3)
	if active_mode == "prologue":
		var now = Time.get_ticks_msec()
		delta = maxf(0, (now - prologue_tick)/1000.0)
		prologue_tick = now
	music.volume_db = move_toward(music.volume_db, -7.0 if narration.playing else 0.0, delta * 8.0)
	duck = move_toward(duck, .65 if not voices.is_empty() else 1.0, delta * .65)
	for i in range(beds.size()):
		var base = -12.0 if i == 1 else -7.0
		if active_mode in ["dawn", "ending"]: base -= 6.0
		if active_mode == "night" and quiet_watch: base -= 10.0 if i == 0 else 6.0
		if narration.playing: base -= 5.0
		beds[i].volume_db = lerpf(-80,0,clampf((strike_age-.5)/2,0,1)) + base + linear_to_db(duck) + (-5.0 if active_mode == "tutorial" else 0.0)
	for direction in POSITIONS:
		var target = -3.0 if focus.is_empty() else (0.0 if direction == focus else -12.0)
		var index = AudioServer.get_bus_index("Clue_" + direction)
		AudioServer.set_bus_volume_db(index, lerpf(AudioServer.get_bus_volume_db(index), target, 1.0 - exp(-delta * 8)))
		filters[direction].cutoff_hz = lerpf(filters[direction].cutoff_hz, (2100.0 if focus.is_empty() else (9000.0 if focus == direction else 850.0)), 1.0 - exp(-delta * 8))
	for i in range(voices.size() - 1, -1, -1):
		var voice = voices[i]
		voice.left -= delta
		if voice.left <= 0:
			voice.node.stop()
			voice.node.queue_free()
			voices.remove_at(i)
		elif not voice.node.playing and voice.repeat:
			voice.node.play()
		elif not voice.node.playing:
			voice.node.queue_free()
			voices.remove_at(i)
