class_name OpeningAudio
extends Node
## Fresh opening-v1 recordings with explicit relative levels and timed speech queues.

var streams = {}
var voices = {}
var sea: AudioStreamPlayer
var wind: AudioStreamPlayer
var speech: AudioStreamPlayer
var music: AudioStreamPlayer
var queue: Array = []
var text = ""
var speaking = ""
var speech_age = 0.0
var sea_level = -18.0
var wind_level = -80.0
var music_level = -12.0
var time = 0.0
var silence_until = 0.0
var active: Array = []
var heartbeat: AudioStreamPlayer
var fade_left = -1.0
var fade_gain = 1.0
signal voice_finished(id: String)

func setup(resources: Dictionary, transcripts: Dictionary):
	process_mode = Node.PROCESS_MODE_PAUSABLE
	streams = resources
	voices = transcripts
	sea = player("ocean_waves_bed","Ambience",true)
	wind = player("wind_ambient","Ambience",true)
	speech = player("","Narration")
	music = player("music_morning_peace","Music",true)
	heartbeat = player("heartbeat","Interface")
	speech.finished.connect(_voice_done)
	sea.volume_db = -80
	wind.volume_db = -80
	sea.play()
	wind.play()

func player(sample: String, bus: String, loop = false) -> AudioStreamPlayer:
	var p = AudioStreamPlayer.new()
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	p.bus = bus
	if not sample.is_empty():
		p.stream = streams[sample].duplicate() if loop else streams[sample]
		if loop: p.stream.loop = true
	add_child(p)
	return p

func duration(id: String) -> float:
	return streams[id].get_length() if streams.has(id) else 0.0

func say(id: String, immediate = false):
	if id.is_empty(): return
	if immediate:
		queue.clear()
		speech.stop()
		speaking = ""
	queue.append(id)
	_next_voice()

func _next_voice():
	if speech.playing or queue.is_empty(): return
	speaking = queue.pop_front()
	speech_age = 0
	text = voices.get(speaking,"")
	speech.stream = streams[speaking]
	speech.volume_db = -3
	speech.play()

func _voice_done():
	var id = speaking
	if id.is_empty(): return
	speaking = ""
	text = ""
	voice_finished.emit(id)
	_next_voice()

func stop_speech():
	queue.clear()
	speech.stop()
	text = ""
	speaking = ""

func busy() -> bool: return speech.playing or not queue.is_empty()

func effect(id: String, level: float, pan = 0.0, length = -1.0):
	if not streams.has(id): return
	var p = player(id,"Interface" if id in ["drum_hit","drum_reverb","ui_alert","bell"] else "Clues")
	p.volume_db = level
	if pan != 0:
		# Per-source stereo movement never modifies the shared gameplay direction buses.
		p.queue_free()
		var moving = AudioStreamPlayer2D.new()
		moving.stream = streams[id]
		moving.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		moving.bus = "Ambience"
		moving.volume_db = level
		moving.max_distance = 10000
		moving.attenuation = 0
		moving.panning_strength = 1
		add_child(moving)
		var viewport = get_viewport().get_visible_rect().size
		moving.position = Vector2(viewport.x*(.1 if id == "wind_window" else .5+pan*.45),viewport.y*.5)
		moving.play()
		active.append({"node":moving,"age":0.0,"length":.3 if id == "wind_window" else (duration(id) if length < 0 else length),"pan":id == "wind_window","level":level,"sample":id})
		return
	p.play()
	active.append({"node":p,"age":0.0,"length":duration(id) if length < 0 else length,"pan":false,"level":level,"sample":id})

func stop_sample(id: String):
	for i in range(active.size()-1,-1,-1):
		if active[i].sample == id:
			active[i].node.stop()
			active[i].node.queue_free()
			active.remove_at(i)

func drum(level: float):
	stop_effects()
	effect("drum_hit",level)
	effect("drum_reverb",level-3)

func stop_effects():
	for e in active:
		if is_instance_valid(e.node): e.node.stop(); e.node.queue_free()
	active.clear()

func tick(delta: float):
	time += delta
	speech_age += delta
	if fade_left >= 0:
		fade_left = maxf(0,fade_left-delta)
		fade_gain = fade_left/.3
	if not speaking.is_empty() and speech_age >= duration(speaking):
		speech.stop()
		_voice_done()
	for i in range(active.size()-1,-1,-1):
		var e = active[i]
		e.age += delta
		e.node.volume_db = e.level+linear_to_db(maxf(.00001,fade_gain))
		if e.pan: e.node.position.x = get_viewport().get_visible_rect().size.x*lerpf(.1,.9,clampf(e.age/.3,0,1))
		if e.age >= e.length:
			e.node.stop()
			e.node.queue_free()
			active.remove_at(i)
	var muted_bed = time < silence_until
	var fade_db = linear_to_db(maxf(.00001,fade_gain))
	sea.volume_db = -80 if muted_bed else sea_level+fade_db
	wind.volume_db = -80 if muted_bed else wind_level+fade_db
	music.volume_db = music_level+fade_db
	speech.volume_db = -3+fade_db

func fade_out(): fade_left = .3
func reset_fade(): fade_left = -1; fade_gain = 1

func pulse_heart(remaining: float, quiet: bool):
	if quiet or remaining > 20 or remaining <= 0: heartbeat.stop(); return
	if not heartbeat.playing: heartbeat.play(clampf(20-remaining,0,19.8))
	heartbeat.volume_db = lerpf(-34,-16,1-remaining/20)

func close():
	stop_speech()
	stop_effects()
	for p in [sea,wind,speech,music,heartbeat]:
		if is_instance_valid(p): p.stop(); p.stream = null
