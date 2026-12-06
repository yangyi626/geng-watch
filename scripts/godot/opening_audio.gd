class_name OpeningAudio
extends Node
## Scene-specific recorded soundscapes. All nodes/timers/tweens pause together.

var streams: Dictionary
var voices: Dictionary
var beds = {}
var timers = {}
var incidental = []
var envelopes = {}
var speech: AudioStreamPlayer
var music: AudioStreamPlayer
var heartbeat: AudioStreamPlayer
var oar: AudioStreamPlayer
var speech_age = 0.0
var speaking = ""
var voice_tail_left = 0.0
var text = ""
var scene = ""
var focused = false
var sea_filter: AudioEffectLowPassFilter
var filter_tween: Tween
var clue_pan: AudioEffectPanner
var foot_pan: AudioEffectPanner
var sea_level = -14.0
var wind_level = -18.0
var harbor_level = -10.0
var hush_left = 0.0
var oar_gap = -1.0
var oar_auto = false
var sea_excerpt = -1.0
var strike_age = -1.0
var effects_played = {}
var queue: Array = []
var event_log: Array = []
var clock = 0.0
signal voice_finished(id: String)

func setup(resources: Dictionary, transcripts: Dictionary):
	process_mode = Node.PROCESS_MODE_PAUSABLE
	streams = resources
	voices = transcripts
	_bus("OpeningSea","Ambience")
	sea_filter = AudioEffectLowPassFilter.new()
	sea_filter.cutoff_hz = 1200
	AudioServer.add_bus_effect(AudioServer.get_bus_index("OpeningSea"),sea_filter)
	_bus("OpeningClue","Clues")
	clue_pan = AudioEffectPanner.new()
	AudioServer.add_bus_effect(AudioServer.get_bus_index("OpeningClue"),clue_pan)
	_bus("OpeningSteps","Ambience")
	foot_pan = AudioEffectPanner.new()
	AudioServer.add_bus_effect(AudioServer.get_bus_index("OpeningSteps"),foot_pan)
	for pair in [["OpeningDrumFar",800.0],["OpeningDrumMid",2000.0]]:
		_bus(pair[0],"Interface")
		var filter = AudioEffectLowPassFilter.new()
		filter.cutoff_hz = pair[1]
		AudioServer.add_bus_effect(AudioServer.get_bus_index(pair[0]),filter)
	beds.sea = player("ocean_waves_bed","OpeningSea",true)
	beds.wind = player("wind_soft","Ambience",true)
	beds.harbor = player("harbor_water","Ambience",true)
	for p in beds.values(): p.volume_db = -80; p.play()
	speech = player("","Narration")
	music = player("music_morning_peace","Music")
	heartbeat = player("heartbeat","Interface",true)
	oar = player("oar_single","OpeningClue")
	oar.finished.connect(func():
		if oar_auto: oar_gap = 3.0)
	speech.finished.connect(_voice_done)
	_random_timer("tower_beam",40,80,-20,"tower")
	_random_timer("tower_flame",25,50,-22,"tower")
	_random_timer("harbor_rope",15,30,-16,"harbor")
	_random_timer("harbor_plank",20,40,-18,"harbor")
	_random_timer("dawn_broom",20,40,-14,"dawn")
	_random_timer("dawn_bucket",30,60,-16,"dawn")
	var rooster = Timer.new()
	rooster.one_shot = true
	add_child(rooster)
	timers.rooster = rooster
	rooster.timeout.connect(func():
		if scene == "dawn": effect("dawn_rooster",-12,true))

func _bus(id: String, send: String):
	var idx = AudioServer.get_bus_index(id)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count-1
		AudioServer.set_bus_name(idx,id)
	AudioServer.set_bus_send(idx,send)
	while AudioServer.get_bus_effect_count(idx): AudioServer.remove_bus_effect(idx,0)

func player(sample: String, bus: String, loop = false) -> AudioStreamPlayer:
	var p = AudioStreamPlayer.new()
	p.set_meta("sample",sample)
	p.bus = bus
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	if streams.has(sample):
		p.stream = streams[sample].duplicate() if loop else streams[sample]
		if loop: p.stream.loop = true
	add_child(p)
	return p

func _random_timer(id: String, low: float, high: float, gain: float, place: String):
	var timer = Timer.new()
	timer.one_shot = true
	timer.set_meta("range",Vector2(low,high))
	timer.set_meta("scene",place)
	add_child(timer)
	timers[id] = timer
	timer.timeout.connect(func():
		if scene == place:
			effect(id,gain,true)
			timer.start(randf_range(low,high)))

func fade(p: AudioStreamPlayer, gain: float, seconds: float, equal_power = false):
	if not is_instance_valid(p): return
	envelopes[p] = {"from":p.volume_db,"to":gain,"age":0.0,"duration":maxf(.001,seconds),"equal_power":equal_power}

func set_scene(id: String, seconds = 1.0):
	var changed = scene != id
	scene = id
	if filter_tween: filter_tween.kill()
	focused = false
	oar_auto = id == "harbor"
	if not oar_auto: fade(oar,-80,seconds,true); oar_gap = -1
	if changed:
		for item in incidental:
			if item.env and is_instance_valid(item.p): fade(item.p,-80,seconds,true)
	for timer in timers.values():
		timer.stop()
		if timer.has_meta("scene") and timer.get_meta("scene") == id:
			var bounds: Vector2 = timer.get_meta("range")
			timer.start(randf_range(bounds.x,bounds.y))
	if id == "dawn" and changed: timers.rooster.start(5)
	sea_filter.cutoff_hz = 1200 if id == "tower" else 20000
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("OpeningSea"),0,id == "tower")
	sea_level = -16 if id == "dawn" else -14
	wind_level = -18
	_mix(seconds,true)
	if oar_auto: replay_oar(seconds if changed else 0.0)

func start_preface():
	stop_speech()
	set_scene("preface",.01)
	for item in incidental:
		if is_instance_valid(item.p): item.p.stop()
	sea_level = -12
	wind_level = -20
	beds.sea.volume_db = -80
	beds.wind.volume_db = -20
	beds.sea.play(0)
	_mix(1.5)
	effect("guqin_open",-10)

func cancel_preface():
	# Leave every existing fade audible for its specified300ms, then retire it.
	stop_speech()
	for item in incidental:
		if is_instance_valid(item.p):
			envelopes.erase(item.p)
			item.p.stop()
	scene = "preface"
	sea_level = -12
	wind_level = -14
	_mix(.4)

func _mix(seconds = 1.0, equal_power = false):
	var duck = -3.0 if not speaking.is_empty() or voice_tail_left>0 else 0.0
	var sea_gain = sea_level+duck if scene in ["tower","dawn","preface"] else -80.0
	var wind_gain = wind_level+duck if scene in ["tower","preface"] else -80.0
	if hush_left > 0: sea_gain = -22; wind_gain = -22
	fade(beds.sea,sea_gain,seconds,equal_power)
	fade(beds.wind,wind_gain,seconds,equal_power)
	fade(beds.harbor,harbor_level+duck if scene == "harbor" else -80,seconds,equal_power)

func focus_sea(seconds = 2.0):
	focused = true
	sea_level = -8
	if filter_tween: filter_tween.kill()
	filter_tween = create_tween()
	filter_tween.tween_property(sea_filter,"cutoff_hz",20000.0,seconds)
	filter_tween.finished.connect(func():
		if focused: AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("OpeningSea"),0,false))
	_mix(seconds)

func tower_levels(sea_db: float, wind_db = -18.0, seconds = 1.0):
	sea_level = sea_db
	wind_level = wind_db
	_mix(seconds)

func focus_tower_environment(sea_db: float, wind_db: float, seconds = .5):
	# Directional listening must not reuse the opening's full-volume sea
	# demonstration. Cancel it before restoring the authored tower bed.
	focused = false
	if filter_tween: filter_tween.kill()
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("OpeningSea"),0,true)
	filter_tween = create_tween()
	filter_tween.tween_property(sea_filter,"cutoff_hz",1200.0,seconds)
	tower_levels(sea_db,wind_db,seconds)

func hush(seconds = 4.0):
	hush_left = seconds
	_mix(.25)
	for item in incidental:
		if item.env and is_instance_valid(item.p): fade(item.p,-22,.25)

func duration(id: String) -> float:
	return streams[id].get_length() if streams.has(id) else 0.0

func say(id: String):
	if speaking.is_empty(): _start_voice(id)
	else: queue.append(id)

func _start_voice(id: String):
	voice_tail_left=0
	speaking = id
	text = voices.get(id,"")
	speech_age = 0
	speech.stream = streams[id]
	speech.volume_db = -3
	speech.play()
	_mix(.3)

func _voice_done():
	if speaking.is_empty(): return
	var id = speaking
	speaking = ""
	voice_tail_left=.8
	voice_finished.emit(id)
	if not queue.is_empty(): _start_voice(queue.pop_front())
	else: _mix(.5)

func stop_speech():
	queue.clear()
	voice_tail_left=0
	speech.stop()
	speaking = ""
	text = ""

func effect(id: String, gain: float, environment = false, pan = 0.0) -> AudioStreamPlayer:
	if not streams.has(id): return null
	var bus = "Ambience" if environment else "OpeningClue"
	if id in ["drum_hit","drum_hit_legacy","drum_far","drum_mid","drum_near","drum_trial","drum_reverb","ui_alert","bell"]: bus = "Interface"
	if id == "drum_far": bus = "OpeningDrumFar"
	elif id == "drum_mid": bus = "OpeningDrumMid"
	elif id.begins_with("guqin_"): bus = "Music"
	if id == "footsteps": bus = "OpeningSteps"
	var p = player(id,bus)
	if bus == "OpeningClue": clue_pan.pan = pan
	p.volume_db = -22 if environment and hush_left > 0 else gain
	p.play()
	incidental.append({"p":p,"age":0.0,"length":duration(id),"env":environment})
	effects_played[id] = effects_played.get(id,0)+1
	event_log.append({"id":id,"at":clock,"gain":gain,"bus":bus})
	return p

func replay_oar(fade_in = 0.0):
	oar.stop()
	envelopes.erase(oar)
	oar.volume_db = -80 if fade_in > 0 else -6
	clue_pan.pan = -.35
	oar.play()
	if fade_in > 0: fade(oar,-6,fade_in,true)
	oar_gap = -1

func replay_sea():
	beds.sea.play(0)
	sea_excerpt = 8
	focus_sea()

func start_morning():
	set_scene("dawn",1)
	music.volume_db = -80
	music.play()
	fade(music,-12,3)

func start_heart():
	heartbeat.volume_db = -20
	heartbeat.play()

func decision_progress(ratio: float):
	heartbeat.volume_db = lerpf(-20,-10,clampf(ratio,0,1))

func formal_strike():
	queue.clear()
	for p in all_players(): fade(p,-80,.05)
	oar_auto = false
	for timer in timers.values(): timer.stop()
	strike_age = 0.0

func all_players() -> Array:
	var list: Array = beds.values()+[speech,music,heartbeat,oar]
	for item in incidental:
		if is_instance_valid(item.p): list.append(item.p)
	return list

func fade_out(seconds = .3):
	for p in all_players(): fade(p,-80,seconds)

func departure():
	set_scene("tower",2)
	tower_levels(-16,-20,2)
	fade(music,-80,8)
	foot_pan.pan = 0
	var steps = effect("footsteps",-6,true)
	var tween = create_tween().set_parallel(true)
	tween.tween_property(foot_pan,"pan",-1,5)
	fade(steps,-20,5)

func tick(delta: float):
	clock += delta
	if voice_tail_left>0:
		voice_tail_left=maxf(0,voice_tail_left-delta)
		if voice_tail_left==0:text="";_mix(.5)
	for p in envelopes.keys():
		if not is_instance_valid(p): envelopes.erase(p); continue
		var e = envelopes[p]
		e.age += delta
		var progress = clampf(e.age/e.duration,0,1)
		if e.equal_power:
			var from_gain = db_to_linear(e.from)
			var to_gain = db_to_linear(e.to)
			p.volume_db = linear_to_db(maxf(.0001,sqrt(lerpf(from_gain*from_gain,to_gain*to_gain,progress))))
		else: p.volume_db = lerpf(e.from,e.to,progress)
		if e.age >= e.duration: envelopes.erase(p)
	if not oar_auto and oar.playing and oar.volume_db <= -79: oar.stop()
	for i in range(incidental.size()-1,-1,-1):
		var item = incidental[i]
		item.age += delta
		if not is_instance_valid(item.p) or item.age >= item.length+.1:
			if is_instance_valid(item.p):
				envelopes.erase(item.p)
				item.p.stop()
				item.p.stream = null
				item.p.queue_free()
			incidental.remove_at(i)
	if not speaking.is_empty():
		speech_age += delta
		if speech_age >= duration(speaking)+.1: speech.stop(); _voice_done()
	if hush_left > 0:
		hush_left -= delta
		if hush_left <= 0: _mix(1)
	if sea_excerpt >= 0:
		sea_excerpt -= delta
		if sea_excerpt < 0: sea_excerpt = -1
	if oar_gap >= 0 and oar_auto:
		oar_gap -= delta
		if oar_gap <= 0: replay_oar()
	if strike_age >= 0:
		var before = strike_age
		strike_age += delta
		if before < .05 and strike_age >= .05:
			stop_speech()
			heartbeat.stop()
			effect("drum_hit_legacy" if streams.has("drum_hit_legacy") else "drum_hit",0)
		if before < .5 and strike_age >= .5:
			sea_level = -14
			wind_level = -18
			_mix(2)
		if before < 1.05 and strike_age >= 1.05: effect("drum_reverb",0)
		if strike_age >= 3.2: strike_age = -1

func shutdown():
	if filter_tween: filter_tween.kill(); filter_tween = null
	for timer in timers.values(): timer.stop()
	# Include completed one-shots still waiting in the deferred-free queue.
	for p in get_children():
		if p is AudioStreamPlayer: p.stop(); p.stream = null
	incidental.clear()
	envelopes.clear()
	streams.clear()
