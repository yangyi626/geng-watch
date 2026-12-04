class_name WatchOpening
extends Control
## The execution document is the authority for this complete, versioned opening.

const SAVE_STEPS = ["intro","listen","long","dawnrise","morning","report","stone","departure","gate2"]
var game: Node
var view: OpeningView
var world: OpeningWorld
var sound: OpeningAudio
var spec: Dictionary
var media: Dictionary
var resources = {}
var step = "boot"
var age = 0.0
var stage = 0
var stage_age = 0.0
var flags = {}
var practice_done = false
var compressed = false
var focused = false
var oar_pending = false
var quiet_age = -1.0
var alarm = false
var loading = []
var load_done = false
var pending_resume = {}
var resume_after_load = false
var first_title = false
var previous_disable_3d = false
var closing = false
var last_tick = Time.get_ticks_msec()
var save_clock = 0.0
var refusal_done = false
var pure_keys_hint = false
var latest_cue = "seabird_flock"
var latest_level = -10.0
var latest_pan = 0.0
var replay_count = 0
var return_line = false
var title_hint = false
signal finished

func setup(host: Node, boot = true, saved: Dictionary = {}):
	game = host
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.phase = "opening"
	game.audio.set_mode("preface")
	game.presentation.hide()
	game.grade.hide()
	game.world.hide()
	previous_disable_3d = get_viewport().disable_3d
	spec = JSON.parse_string(FileAccess.get_file_as_string("res://data/opening_v1.json"))
	media = JSON.parse_string(FileAccess.get_file_as_string("res://data/opening_media.json"))
	world = OpeningWorld.new()
	add_child(world)
	world.hide()
	sound = OpeningAudio.new()
	add_child(sound)
	view = OpeningView.new()
	add_child(view)
	view.setup(self)
	for entry in media.assets:
		loading.append(entry)
		ResourceLoader.load_threaded_request("res://"+entry.file)
	pending_resume = saved
	resume_after_load = not saved.is_empty()
	if not boot: age = 3
	view.boot_progress = 0
	get_viewport().disable_3d = true
	view.layout()

static func valid_save(envelope: Dictionary) -> bool:
	var run = envelope.state
	var s = envelope.session
	if run.version != 3 or s.get("segment","") not in SAVE_STEPS: return false
	if not s.get("alarm") is bool: return false
	if not s.get("elapsed") is float and not s.get("elapsed") is int: return false
	if not is_finite(s.elapsed) or s.elapsed < 0 or s.elapsed > 180: return false
	if s.segment in ["intro","listen","long","dawnrise"]:
		return run.night == 1 and run.history.is_empty() and not run.finished
	if run.night != 2 or run.history.size() != 1 or run.finished: return false
	if s.alarm != run.history[0].alarm: return false
	return WatchRules.has_pending_choice(run) if s.segment in ["morning","report","stone"] else not WatchRules.has_pending_choice(run)

func _ready(): mouse_filter = Control.MOUSE_FILTER_IGNORE

func _notification(what):
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_UNPAUSED]: last_tick = Time.get_ticks_msec()

func _process(_delta: float):
	var now = Time.get_ticks_msec()
	var delta = maxf(0,(now-last_tick)/1000.0)
	last_tick = now
	if not game.is_paused: advance(delta)
	view.layout()

func advance(delta: float):
	if closing or game.is_paused: return
	# Crossed cues run in order even when a frame spans a scene boundary.
	var remaining = maxf(0,delta)
	while remaining > .00001 and not closing:
		var slice = minf(.1,remaining)
		remaining -= slice
		age += slice
		view.clock += slice
		if load_done: sound.tick(slice)
		_tick(slice)
	if load_done:
		world.reduced = game.settings.reduced_motion
		view.caption.text = _subtitle()
		view.caption.visible = not view.caption.text.is_empty() and game.settings.subtitles and not game.settings.pure_audio
	view.layout()

func once(id: String, after: float) -> bool:
	if age < after or flags.has(id): return false
	flags[id] = true
	return true

func _tick(delta: float):
	match step:
		"boot": _boot()
		"title":
			view.corner.modulate.a = .4*clampf((6-age),0,1)
		"history": _history()
		"history_skip":
			view.main.modulate.a = 1-clampf(age/.3,0,1)
			if age >= .3: _handover()
		"history_touch":
			view.halo_touch = age
			if age >= .5:
				_scene(true)
				var mat = view.veil.material
				mat.set_shader_parameter("aspect",get_viewport_rect().size.x/get_viewport_rect().size.y)
				mat.set_shader_parameter("touch_age",.5+(age-.5)*3)
			if age >= 1: _handover()
		"handover": _handover_tick(delta)
		"handover_skip":
			if age >= .3:
				sound.stop_speech()
				sound.stop_effects()
				sound.reset_fade()
				step = "handover"
				stage = 3
				_enter_beat()
		"choice":
			view.blackness = clampf(age/.5,0,1)
			if once("choice-black",.5): _scene(false)
			view.main.modulate.a = clampf((age-.5)/.8,0,1)
			view.choice_second.modulate.a = clampf((age-2)/.8,0,1)
			view.lower.visible = age >= 3
			view.lower.modulate.a = clampf((age-3)/.6,0,1)
			view.actions.visible = age >= 4
		"accept_out", "refuse_out":
			view.actions.modulate.a = 1-clampf(age/.3,0,1)
			if age >= .3:
				if step == "accept_out":
					_enter("accept")
					view.text("守望，从今夜开始。")
					checkpoint("intro")
				else:
					_enter("refuse")
					_scene(false)
		"accept":
			view.main.modulate.a = WatchPreface.envelope(age,.8,3,.4)
			if age >= 4.6: _intro()
		"refuse": _refusal()
		"intro":
			view.blackness = 1-clampf(age/.5,0,1)
			if once("opening-voice",.5):
				if return_line: sound.say("chen_return_after_refusal")
				sound.say("chen_night1_01")
			if age >= 15: _listen()
		"listen": _listen_tick(delta)
		"long":
			if once("drum-explosion",.05): sound.drum(0)
			view.flash = maxf(0,1-age/.1) if not game.settings.reduced_motion else 0
			view.blackness = clampf((age-1.5)/.5,0,1)
			view.main.visible = age >= 2 and age < 5
			if age >= 10: _morning()
		"dawnrise":
			world.morning = clampf(age/10,0,1)
			sound.sea_level = lerpf(-12,-8,world.morning)
			if age >= 10: _morning()
		"morning":
			sound.music_level = lerpf(-60,-12,clampf(age/1.5,0,1))
			if age >= 5: _report()
		"report":
			if once("morning-voice",1): sound.say("chen_morning1_a" if alarm else "chen_morning1_b",true)
			if age >= maxf(7,sound.duration("chen_morning1_a" if alarm else "chen_morning1_b")+2): _stone()
		"departure":
			sound.music_level = lerpf(-12,-80,clampf(age/8,0,1))
			if age >= 8: _gate2()
		"gate2":
			view.main.modulate.a = clampf(age/3,0,1)
			view.lower.modulate.a = .5*clampf(age/3,0,1)
			view.actions.visible = age >= 10
	if step in SAVE_STEPS:
		save_clock += delta
		if save_clock >= 5: checkpoint(); save_clock = 0

func _boot():
	var ready = 0.0
	for entry in loading:
		if resources.has(entry.name): ready += 1; continue
		var progress = []
		var status = ResourceLoader.load_threaded_get_status("res://"+entry.file,progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			resources[entry.name] = ResourceLoader.load_threaded_get("res://"+entry.file)
			ready += 1
		elif not progress.is_empty(): ready += progress[0]
	view.boot_progress = ready/maxi(1,loading.size())
	if resources.size() == loading.size() and not load_done:
		var recordings = resources.duplicate()
		recordings.erase("morning_peace")
		sound.setup(recordings,spec.voices)
		sound.voice_finished.connect(_voice_done)
		load_done = true
	if load_done: sound.sea_level = lerpf(-60,-16,clampf(age/3,0,1))
	if load_done and age >= 3:
		if resume_after_load: _restore_opening(pending_resume)
		else: title()

func _enter(id: String):
	step = id
	age = 0
	flags.clear()
	view.reset()
	view.halo_touch = -1
	view.cue_light = 0
	view.flash = 0

func _scene(show_scene: bool):
	get_viewport().disable_3d = true
	world.process_mode = Node.PROCESS_MODE_PAUSABLE if show_scene else Node.PROCESS_MODE_DISABLED
	world.visible = show_scene and not game.settings.pure_audio

func title():
	game.phase = "opening"
	sound.stop_speech()
	sound.stop_effects()
	sound.music.stop()
	sound.sea_level = -16
	sound.wind_level = -80
	sound.silence_until = 0
	_enter("title")
	_scene(false)
	view.text("更")
	var items = [["入  夜", new_opening]]
	game.cached_save = WatchStore.load_run()
	if not game.cached_save.is_empty(): items.append(["继  续",continue_run])
	items.append(["设  置",settings])
	items.append(["退  出",confirm_exit])
	view.choices(items,true)
	title_hint = not game.settings.opening_hint_seen
	if title_hint:
		view.corner.text = "Space 可跳过对话与过场"
		view.corner.modulate.a = .4
		view.corner.show()
		game.settings.opening_hint_seen = true
		WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)

func new_opening():
	if game.is_paused: return
	practice_done = false
	compressed = false
	world.at_window = false
	world.leaving = -1
	world.chen.show()
	world.reset_actor()
	world.morning = 0
	_enter("history")
	view.skip.show()
	_scene(false)
	sound.sea_level = -18
	_history()

func _history():
	view.main.show()
	view.skip.show()
	if age < 12:
		view.main.text = "明\n·\n洪\n武\n二\n十\n年"
		view.main.modulate.a = WatchPreface.envelope(age,0,5,2)
	elif age < 24:
		view.main.text = "东南沿海，倭患方烈。\n一座卫所，兵力不足。"
		view.main.modulate.a = WatchPreface.envelope(age,12,5,2)
		sound.sea_level = -16
	elif age < 40:
		view.main.text = "守夜的，只剩一个人。"
		view.main.modulate.a = minf(clampf((age-24)/2,0,1),clampf((37-age)/2,0,1))
		view.lower.text = "他手里有一面鼓。"
		view.lower.show()
		view.lower.modulate.a = minf(clampf((age-28)/2,0,1),clampf((37-age)/2,0,1))
		if once("context-drum",32): sound.drum(-10)
		sound.sea_level = lerpf(-16,-18,clampf((age-35)/2,0,1))
	else:
		view.main.text = "他唯一的敌人，是不确定。"
		view.main.modulate.a = clampf((age-40)/2,0,1)
		view.halo = age >= 46
		view.halo_at = .56
		view.lower.text = "轻触，开始"
		view.lower.visible = view.halo
		view.lower.modulate.a = (.3+.25*(.5-.5*cos((age-44)*PI))) if not game.settings.reduced_motion else .55
		sound.sea_level = -18
		if age >= 54 and not flags.has("reminder-%d" % int((age-54)/10)):
			flags["reminder-%d" % int((age-54)/10)] = true
			sound.effect("ui_alert",-20,0,.2)
	if once("wind",7.8): sound.effect("wind_window",-22,1,.3)

func touch_light():
	if step != "history" or age < 46: return
	_enter("history_touch")
	view.halo = true
	view.halo_at = .56
	var mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/preface.gdshader")
	mat.set_shader_parameter("gate_age",1.0)
	mat.set_shader_parameter("touch_age",0.0)
	view.veil.material = mat
	world.set_shot("lamp")
	sound.drum(-14)

func _handover():
	_enter("handover")
	_scene(true)
	world.zoom = 1.0
	world.framing = Vector2.ZERO
	world.set_shot("lamp",true)
	view.blackness = 0
	view.skip.show()
	stage = 0
	_enter_beat()
	sound.effect("footsteps",-12,0,5)

func _enter_beat():
	stage_age = 0
	flags.clear()
	sound.stop_speech()
	var beat = spec.handover[stage]
	world.set_shot(beat.id)
	view.text("上更之前")
	view.blackness = 0
	view.drum_button.visible = beat.id == "stick"
	view.show_mallet = beat.id == "stick"
	view.lower.text = "轻触鼓沿，试试手感"
	view.lower.visible = beat.id == "stick"
	if beat.id == "duty": world.at_window = true
	if beat.voice_at == 0: sound.say(beat.voice,true); flags.voice = true

func _handover_tick(delta: float):
	stage_age += delta
	var beat = spec.handover[stage]
	if stage_age >= beat.voice_at and not flags.has("voice"):
		flags.voice = true
		sound.say(beat.voice,true)
	if beat.id == "lamp" and stage_age < 8: view.blackness = 1-clampf(stage_age/8,0,1)
	if beat.id == "oar" and stage_age >= 2 and not flags.has("oar"):
		flags.oar = true
		sound.effect("oar_single",-6,-.65)
		sound.sea_level = -15
	if beat.id == "sea": sound.sea_level = -10
	elif beat.id == "lamp": sound.sea_level = -18
	elif beat.id == "duty": sound.sea_level = -12
	if beat.id == "stick":
		view.lower.modulate.a = .6*maxf(0,1-stage_age/3)
		if not practice_done: return
		if compressed: _choice(); return
		if not sound.busy(): stage += 1; _enter_beat(); return
	if stage_age >= float(beat.duration) and not sound.busy():
		if stage == spec.handover.size()-1: _choice()
		else: stage += 1; _enter_beat()

func _choice():
	sound.stop_speech()
	_enter("choice")
	_scene(true)
	view.blackness = 0
	sound.sea_level = -16
	view.text("更夫。九夜之后换防。","你，接不接？")
	view.choice_second.text = "这九夜，这一镇子里的人，就交给你了。"
	view.choice_second.show()
	view.choices([["我 接 。",accept_watch],["我 不 接 。",refuse_watch]])
	view.lower.hide()
	view.actions.hide()

func accept_watch():
	if step != "choice" or age < 4: return
	return_line = game.settings.refused_return_pending
	game.state = WatchRules.create_run("",3)
	alarm = false
	step = "accept_out"
	age = 0
	checkpoint("intro")

func refuse_watch():
	if step != "choice" or age < 4: return
	game.settings.refused_first = true
	game.settings.refused_return_pending = true
	WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
	WatchStore.collect("refused")
	refusal_done = false
	step = "refuse_out"
	age = 0

func _refusal():
	var index = mini(3,int(age/6))
	view.text(spec.refusal[index])
	var local_age = age-index*6
	view.main.modulate.a = minf(clampf(local_age/2,0,1),clampf(6-local_age,0,1)) if index < 3 else clampf((age-18)/2,0,1)
	refusal_done = age >= 24
	if refusal_done:
		view.corner.text = "回到标题  Space"
		view.corner.modulate.a = .5
		view.corner.show()

func _intro():
	_enter("intro")
	_scene(true)
	world.at_window = true
	world.set_shot("watch")
	if return_line:
		game.settings.refused_return_pending = false
		WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
	view.text("一更  第一夜 · 初更")
	view.show_clock = true
	view.remaining = 90
	view.sea_button.show()
	view.drum_button.show()
	view.drum_button.disabled = true
	sound.sea_level = -12
	sound.wind_level = -16
	sound.effect("bell",-10)
	checkpoint()

func _listen():
	_enter("listen")
	_scene(true)
	world.set_shot("watch")
	view.blackness = 0
	view.text("一更  第一夜 · 初更")
	view.show_clock = not game.settings.pure_audio
	view.remaining = 90
	view.sea_button.show()
	view.drum_button.show()
	view.drum_button.disabled = false
	focused = true
	oar_pending = false
	quiet_age = -1
	latest_cue = "seabird_flock"
	latest_level = -10
	latest_pan = 0
	replay_count = 0
	flags.bird = true
	sound.effect("seabird_flock",-10,0,3)
	sound.say("chen_night1_02")
	sound.sea_level = -8
	checkpoint()

func _listen_tick(delta: float):
	view.remaining = maxf(0,90-age)
	view.focus_on = focused
	if game.settings.pure_audio:
		view.blackness = 1
		view.show_clock = false
		view.main.hide()
		view.sea_button.text = "▲ 海面"
	view.cue_light = 0
	for at in [0.0,40.0,55.0]:
		if age >= at and age < at+.4: view.cue_light = 1-(age-at)/.4
	if age >= 20 and age <= 21: view.cue_light = sin((age-20)*PI)
	if oar_pending: view.cue_light = 1
	if age > 3 and quiet_age < 0: sound.sea_level = -12
	if once("first-oar",20):
		focused = false
		oar_pending = true
		sound.effect("oar_single",-8,-.25,3)
		latest_cue = "oar_single"
		latest_level = -6
		latest_pan = -.25
		view.lower.text = "点击 海面 ，靠近去听"
		view.lower.show()
	if age > 23: view.lower.hide()
	if once("dog",40):
		sound.effect("dog_bark",-8,0,3)
		latest_cue = "dog_bark"
		latest_level = -6
		latest_pan = 0
		focused = false
	if once("dog-question",45): sound.say("chen_night1_04")
	if once("far-oar",55):
		sound.effect("oar_single",-12,-.12,3)
		latest_cue = "oar_single"
		latest_level = -12
		latest_pan = -.12
		focused = false
	if once("decision-question",60): sound.say("chen_night1_05")
	if quiet_age >= 0:
		quiet_age += delta
		sound.sea_level = -34 if quiet_age < 4 else -12
		sound.wind_level = -60 if quiet_age < 4 else -16
	sound.pulse_heart(view.remaining,quiet_age >= 0 and quiet_age < 4)
	if age >= 70:
		view.lower.text = "敲鼓                 等天亮"
		view.lower.visible = age < 75
	if age >= 90:
		if sound.busy() or (quiet_age >= 0 and quiet_age < 4): age = 89.9
		else: sound.heartbeat.stop(); alarm = false; _enter("dawnrise"); _scene(true); view.blackness = 0; view.show_clock = false; checkpoint()

func focus_sea():
	if step not in ["intro","listen"] or game.is_paused: return
	focused = true
	if step == "listen":
		sound.stop_sample(latest_cue)
		sound.effect(latest_cue,latest_level,latest_pan,3)
		replay_count += 1
	if oar_pending:
		oar_pending = false
		sound.say("chen_night1_03")
	view.focus_on = true

func strike():
	if game.is_paused: return
	if step == "handover" and spec.handover[stage].id == "stick":
		if practice_done: return
		practice_done = true
		sound.drum(-18)
		world.strike()
		view.pulse_at = view.clock
		return
	if step != "listen": return
	alarm = true
	sound.stop_speech()
	sound.stop_effects()
	sound.heartbeat.stop()
	sound.music.stop()
	sound.silence_until = sound.time+10
	sound.sea.volume_db = -80
	sound.wind.volume_db = -80
	world.strike()
	view.pulse_at = view.clock
	_enter("long")
	view.blackness = 0
	view.text("长夜")
	view.main.hide()
	checkpoint()

func wait_until_dawn():
	if step != "listen": return
	view.lower.text = "你继续听着，等天亮。"
	view.lower.show()

func _morning():
	if game.state.night == 1:
		var result = WatchRules.resolve(game.state,alarm,[])
		game.state = result.state
		game.report = result.report
	_enter("morning")
	_scene(false)
	view.movie.stream = resources.morning_peace
	view.movie.show()
	view.movie.play()
	sound.stop_speech()
	sound.sea_level = -16
	sound.wind_level = -80
	sound.music.play()
	checkpoint()

func _report():
	_enter("report")
	_scene(false)
	var report = game.state.history[0]
	view.text("第一夜  · 初更\n"+report.heading+"\n"+report.body,
		"信任  70 → %d（%s）\n存活  20 / 20" % [report.trustAfter,"-3" if alarm else "+2"])
	view.ledger = true
	view.main.add_theme_color_override("font_color",Color("3b3027"))
	view.lower.add_theme_color_override("font_color",Color("574637"))
	checkpoint()

func _stone():
	_enter("stone")
	_scene(false)
	view.text("一个少年躲在鼓楼柱后，手指在衣角上敲着什么。\n你回头，他急忙把手藏到背后。")
	view.ledger = true
	view.main.add_theme_color_override("font_color",Color("322a22"))
	view.choices([["让他敲一下鼓沿",func(): stone_choice("teach")],["让他先回家睡觉",func(): stone_choice("send-home")]])
	checkpoint()

func stone_choice(id: String):
	if step != "stone" or game.is_paused: return
	var result = WatchRules.morning_choice(game.state,id)
	if result.is_empty(): return
	game.state = result.state
	_departure()

func _departure():
	_enter("departure")
	_scene(true)
	world.set_shot("morning")
	world.morning = 1
	world.at_window = true
	world.leaving = 0
	view.blackness = 0
	sound.stop_speech()
	sound.say("chen_morning1_leave",true)
	sound.effect("footsteps",-6,0,6)
	sound.sea_level = -14
	checkpoint()

func _gate2():
	_enter("gate2")
	_scene(true)
	world.morning = 1
	world.set_shot("morning")
	world.chen.hide()
	view.blackness = .65 if not game.settings.pure_audio else 1
	view.text("第二夜 · 海面有声","今夜起，只有你。")
	view.choices([["入  夜",finish_to_night]])
	view.actions.hide()
	sound.music.stop()
	sound.sea_level = -14
	checkpoint()

func finish_to_night():
	if step != "gate2" or age < 10 or game.is_paused: return
	close()
	game.opening = null
	game.presentation.visible = not game.settings.pure_audio
	game.grade.show()
	game._begin_night()
	queue_free()

func _voice_done(id: String):
	if id == "chen_02_sea" and step == "handover": sound.effect("ocean_waves_bed",-10,0,3)
	if id == "chen_night1_05":
		quiet_age = 0
		sound.stop_effects()
		sound.heartbeat.stop()
		sound.sea_level = -34
		sound.wind_level = -60

func _subtitle() -> String:
	if sound == null or sound.speaking.is_empty(): return ""
	if sound.speaking == "chen_night1_04" and sound.speech_age < 5.5: return "陈伯：是威胁吗？"
	return "陈伯："+sound.text

func skip():
	if game.is_paused: return
	if step == "history": _enter("history_skip"); return
	if step == "handover":
		if stage < 3:
			compressed = true
			step = "handover_skip"
			age = 0
			sound.fade_out()
		return
	if step == "intro": sound.stop_speech(); _listen()
	elif step == "morning": _report()
	elif step == "report": sound.stop_speech(); _stone()
	elif step == "departure": sound.stop_speech(); _gate2()

func checkpoint(segment = ""):
	if game.state.is_empty() or game.state.get("version") != 3: return
	var at = step if segment.is_empty() else segment
	if at not in SAVE_STEPS: return
	var envelope = WatchStore.envelope(game.state,{"phase":"opening","segment":at,"elapsed":age,"alarm":alarm})
	if WatchStore.validate_session(envelope):
		WatchStore.atomic_json(WatchStore.SAVE,envelope)
		game.cached_save = envelope

func continue_run():
	var saved = WatchStore.load_run()
	if saved.is_empty(): return
	if saved.session.phase == "opening": _restore_opening(saved); return
	# Continue an in-progress watch at its entrance; pending morning choices stay pending.
	if saved.session.phase in ["night","long"]:
		saved.session.elapsed = 0
		saved.session.phase_time = 0
		saved.session.phase = "night"
		saved.session.alarm = false
		saved.session.focus = ""
		saved.session.heard = []
		saved.session.observations = {}
		saved.session.focus_times = {}
	close()
	game.opening = null
	game.presentation.visible = not game.settings.pure_audio
	game.grade.show()
	game._restore(saved)
	queue_free()

func _restore_opening(saved: Dictionary):
	game.state = saved.state.duplicate(true)
	alarm = saved.session.alarm
	match saved.session.segment:
		"intro","listen","long","dawnrise": _intro()
		"morning","report": _report()
		"stone": _stone()
		"departure": _departure()
		"gate2": _gate2()

func settings():
	game._modal("settings","声音与聆听")
	for row in [["volume","主音量"],["effects","音效音量"],["dialogue","语音音量"]]:
		game._text(game.overlay_body,row[1],20,game.GOLD)
		var slider = HSlider.new()
		slider.max_value = 1
		slider.step = .01
		slider.value = game.settings[row[0]]
		slider.custom_minimum_size.y = 36
		var key = row[0]
		slider.value_changed.connect(func(value): game.settings[key] = value; game._apply_settings())
		game.overlay_body.add_child(slider)
	for row in [["subtitles","字幕"],["pure_audio","纯粹听觉模式"]]:
		var toggle = CheckButton.new()
		toggle.text = row[1]
		toggle.button_pressed = game.settings[row[0]]
		var key = row[0]
		toggle.toggled.connect(func(value): game.settings[key] = value; game._apply_settings(); apply_accessibility())
		game.overlay_body.add_child(toggle)
	game._button(game.overlay_body,"返回",game._close_modal)

func apply_accessibility():
	if step in ["intro","listen"]:
		view.show_clock = not game.settings.pure_audio
		# Keep actionable controls available to mouse/touch in the audio-only view.
		view.sea_button.show()
		view.blackness = 1 if game.settings.pure_audio else 0
		view.main.visible = not game.settings.pure_audio
	world.visible = step in ["handover","intro","listen","long","dawnrise","departure","gate2"] and not game.settings.pure_audio

func confirm_exit():
	game._modal("quit","退出守望？")
	game._button(game.overlay_body,"退出",game._quit)
	game._button(game.overlay_body,"返回",game._close_modal)

func input_event(event: InputEvent) -> bool:
	if closing or game.is_paused: return false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: game._pause_menu(); return true
			KEY_M:
				game.settings.mute = not game.settings.mute
				game._apply_settings()
				return true
			KEY_SPACE:
				if step == "refuse" and refusal_done: title()
				else: skip()
				return true
			KEY_W,KEY_2: focus_sea(); return true
			KEY_ENTER:
				if step == "history": touch_light()
				elif step == "handover" and stage == 3: strike()
				elif step == "listen": strike()
				return true
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		if view.skip.visible and view.skip.get_global_rect().has_point(event.position): return false
		if step == "refuse" and refusal_done: title(); return true
		if step == "history" and age >= 46: touch_light(); return true
	return false

func close():
	if closing: return
	closing = true
	set_process(false)
	# Returning to a live save can cancel the title while asynchronous loads
	# are pending. Collect each request so the loader releases its references.
	if not load_done:
		for entry in loading:
			if resources.has(entry.name): continue
			var status = ResourceLoader.load_threaded_get_status("res://"+entry.file)
			if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:
				ResourceLoader.load_threaded_get("res://"+entry.file)
	if load_done: sound.close()
	view.movie.stop()
	view.movie.stream = null
	get_viewport().disable_3d = true
	world.hide()

func _exit_tree():
	if not closing and is_instance_valid(game): close()
