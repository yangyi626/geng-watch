class_name DirectorAudio
extends OpeningAudio
## Directional Foley, engine-clock loop gaps and scene-continuous fades.

var tracks = {}
var strike_delay = -1.0
var director_events: Array = []
var drowsy_filter: AudioEffectLowPassFilter
var focus_direction = ""
var preview_player: AudioStreamPlayer
var morning_filter: AudioEffectLowPassFilter
var dawn_music_ready = false
var dawn_foley_ready = false
var dawn_filter_age = -1.0

func preview_sea():
	stop_preview()
	preview_player = player("ocean_waves_bed","OpeningSea")
	preview_player.process_mode = Node.PROCESS_MODE_ALWAYS
	preview_player.stream = beds.sea.stream.duplicate()
	preview_player.stream.loop = false
	preview_player.volume_db = sea_level
	preview_player.play()
	var audition = preview_player
	get_tree().create_timer(4,true).timeout.connect(func():
		if is_instance_valid(audition) and audition == preview_player: stop_preview())

func stop_preview():
	if is_instance_valid(preview_player):
		preview_player.stop()
		preview_player.stream = null
		preview_player.queue_free()
	preview_player = null

func _start_voice(id: String):
	super._start_voice(id)
	director_events.append({"at":clock,"kind":"voice","id":id,"gain":speech.volume_db,"length":duration(id)})

func setup(resources: Dictionary, transcripts: Dictionary):
	super.setup(resources,transcripts)
	for item in [["Left",-.65],["Center",0.0],["Right",.65],["Town",.15]]:
		_bus("Director"+item[0],"Clues")
		var pan = AudioEffectPanner.new()
		pan.pan = item[1]
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Director"+item[0]),pan)
	_bus("DirectorDoze","Ambience")
	drowsy_filter = AudioEffectLowPassFilter.new()
	drowsy_filter.cutoff_hz = 20000
	AudioServer.add_bus_effect(AudioServer.get_bus_index("DirectorDoze"),drowsy_filter)
	AudioServer.set_bus_send(AudioServer.get_bus_index("OpeningSea"),"DirectorDoze")
	beds.wind.bus = "DirectorDoze"
	_bus("DirectorMorningMusic","Music")
	morning_filter = AudioEffectLowPassFilter.new()
	morning_filter.cutoff_hz = 20000
	AudioServer.add_bus_effect(AudioServer.get_bus_index("DirectorMorningMusic"),morning_filter)
	music.bus = "DirectorMorningMusic"

func effect(id: String, gain: float, environment = false, pan = 0.0) -> AudioStreamPlayer:
	var p = super.effect(id,gain,environment,pan)
	if is_instance_valid(p) and p.bus == "OpeningClue":
		p.bus = "DirectorLeft" if pan < -.2 else ("DirectorRight" if pan > .2 else "DirectorCenter")
	if is_instance_valid(p): p.set_meta("sample",id)
	return p

static func clue_bus(direction: String) -> String:
	return {"west":"DirectorLeft","east":"DirectorRight","town":"DirectorTown"}.get(direction,"DirectorCenter")

func directional_effect(id: String, gain: float, direction: String) -> AudioStreamPlayer:
	var p = effect(id,gain)
	if is_instance_valid(p): p.bus = clue_bus(direction)
	return p

func replay_cue(cue: Dictionary, direction: String, gain: float):
	for item in incidental:
		if is_instance_valid(item.p) and item.p.get_meta("sample","") == cue.sound: item.p.stop()
	# A replay is a single extra performance, never a permanent gain change to a loop.
	directional_effect(cue.sound,gain,direction)

func start_preface():
	stop_speech()
	stop_tracks(.1)
	set_scene("silent",.05)
	for p in beds.values(): p.volume_db = -80
	music.stream = streams.main_theme.duplicate()
	music.stream.loop = true
	music.volume_db = -60
	music.play()
	fade(music,-14,1.5)

func preface_environment():
	set_scene("preface",1)
	tower_levels(-14,-80,1)
	effect("wind_door",-16,true)

func light_wait():
	stop_speech()
	set_scene("preface",.1)
	tower_levels(-30,-80,.1)
	fade(music,-80,.1)
	for item in incidental:
		if is_instance_valid(item.p): fade(item.p,-80,.1)

func music_track(id: String, gain: float, seconds = 1.2, loop = false):
	music.stop()
	envelopes.erase(music)
	music.stream = streams[id].duplicate()
	music.stream.loop = loop
	music.volume_db = -80
	music.play()
	fade(music,gain,seconds,true)

func track(id: String, sample: String, gain: float, gap: float, direction = ""):
	stop_track(id,.25)
	var p = player(sample,clue_bus(direction))
	p.stream = p.stream.duplicate()
	p.stream.loop = false
	p.volume_db = gain
	p.play()
	tracks[id] = {"p":p,"sample":sample,"gain":gain,"gap":gap,"clock":0.0,"period":duration(sample)+gap,"direction":direction,"active":true}
	director_events.append({"at":clock,"kind":"track","id":sample,"gain":gain,"channel":id,"direction":direction})

func stop_track(id: String, seconds = .5):
	if not tracks.has(id): return
	var t = tracks[id]
	t.active = false
	fade(t.p,-80,seconds,true)
	# Keep the outgoing player alive until its fade finishes. A new track with
	# the same identity may enter while this one leaves.
	incidental.append({"p":t.p,"age":0.0,"length":seconds,"env":true})
	tracks.erase(id)

func stop_tracks(seconds = .5):
	for id in tracks.keys(): stop_track(id,seconds)

func focus_clues(direction: String):
	focus_direction = direction
	# Apply focus once at the shared directional bus, equally to one-shots and loops.
	for pair in [["DirectorLeft","west"],["DirectorCenter","sea"],["DirectorRight","east"],["DirectorTown","town"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(pair[0]),0 if direction.is_empty() or pair[1] == direction else -3)

func night_scene(number: int, data: Dictionary):
	stop_tracks(1.2)
	set_scene("tower",1.2)
	tower_levels(data.sea,data.wind,1.2)
	fade(music,-80,1.2)
	# Exact authored incicentals replace the broader inherited random pool.
	for timer in timers.values(): timer.stop()
	if number not in [1,6,8]:
		timers.tower_beam.start(randf_range(40,80))
		timers.tower_flame.start(randf_range(25,50))
	if number == 1: timers.tower_flame.start(randf_range(25,50))
	focus_clues("")
	dawn_music_ready = false
	dawn_foley_ready = false
	dawn_filter_age = -1
	morning_filter.cutoff_hz = 20000

func memory_scene():
	stop_speech()
	stop_tracks(1.2)
	for timer in timers.values(): timer.stop()
	set_scene("silent",.8)
	for bed in beds.values(): fade(bed,-80,.8)
	fade(music,-80,.8)

func dawn_foley():
	if dawn_foley_ready: return
	dawn_foley_ready = true
	effect("dawn_rooster",-18,true)
	director_events.append({"at":clock,"kind":"j-cut-foley"})

func prepare_dawn_music(loss: bool):
	if dawn_music_ready: return
	dawn_music_ready = true
	morning_filter.cutoff_hz = 800
	dawn_filter_age = -1
	music_track("music_morning_loss" if loss else "music_morning_peace",-16,.8)
	director_events.append({"at":clock,"kind":"j-cut-music","cutoff_hz":800})

func morning_scene(loss: bool):
	dawn_foley()
	prepare_dawn_music(loss)
	set_scene("dawn",2.8)
	tower_levels(-22,-24,2.8)
	fade(beds.wind,-24,2.8)
	dawn_filter_age = 0
	director_events.append({"at":clock,"kind":"dawn-picture","filter_open_seconds":2.5})

func _mix(seconds = 1.0, equal_power = false):
	super._mix(seconds,equal_power)
	if scene=="dawn" and beds.has("wind"):
		var duck = -3.0 if not speaking.is_empty() else 0.0
		fade(beds.wind,wind_level+duck,seconds,equal_power)

func all_players() -> Array:
	var list = super.all_players()
	for t in tracks.values(): list.append(t.p)
	return list

func formal_strike():
	stop_speech()
	for timer in timers.values(): timer.stop()
	stop_tracks(2.8)
	for item in incidental:
		if is_instance_valid(item.p): fade(item.p,-80,2.8)
	tower_levels(-22,-24,.25)
	fade(heartbeat,-80,.3)
	fade(music,-80,2.8)
	oar_auto = false
	strike_age = -1
	strike_delay = .05
	hush_left = 0
	director_events.append({"at":clock,"kind":"l-cut","tail_seconds":2.8})

func tick(delta: float):
	super.tick(delta)
	if strike_delay >= 0:
		strike_delay -= delta
		if strike_delay < 0:
			var hit = effect("drum_hit",0)
			if is_instance_valid(hit): fade(hit,-80,2.8,true)
			var tail = effect("drum_reverb",-9)
			if is_instance_valid(tail): fade(tail,-80,2.8,true)
	if dawn_filter_age >= 0:
		dawn_filter_age += delta
		morning_filter.cutoff_hz = lerpf(800,20000,smoothstep(0,1,clampf(dawn_filter_age/2.5,0,1)))
		if dawn_filter_age >= 2.5: dawn_filter_age = -1
	for id in tracks.keys():
		var t = tracks[id]
		t.clock += delta
		if t.active and t.clock >= t.period:
			t.clock -= t.period
			t.p.play()

func shutdown():
	stop_preview()
	stop_tracks(.01)
	super.shutdown()
	for bus in ["OpeningSea","OpeningClue","OpeningSteps","OpeningDrumFar","OpeningDrumMid","DirectorLeft","DirectorCenter","DirectorRight","DirectorTown","DirectorDoze","DirectorMorningMusic"]:
		var index = AudioServer.get_bus_index(bus)
		if index >= 0: AudioServer.remove_bus(index)
	sea_filter = null
	clue_pan = null
	foot_pan = null
	drowsy_filter = null
	morning_filter = null
