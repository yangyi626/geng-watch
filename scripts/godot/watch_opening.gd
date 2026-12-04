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
const CUES = ["seabird_flock","oar_single","dog_bark","oar_distant"]
const LESSON_VOICES = ["chen_night1_02","chen_night1_03","chen_night1_04","chen_night1_05"]
const LEVELS = [-10,-8,-8,-14]
var lesson = 0
var lesson_state = ""
var lesson_clock = 0.0
var decision_left = 20.0
var drum_marks = []
var alarm = false
var loading = []
var load_done = false
var pending_resume = {}
var resume_after_load = false
var first_title = false
var previous_disable_3d = false
var scene_requested = false
var closing = false
var last_tick = Time.get_ticks_msec()

var refusal_done = false
var pure_keys_hint = false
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
	world.setup(game.presentation)
	world.hide()
	sound = OpeningAudio.new()
	add_child(sound)
	view = OpeningView.new()
	add_child(view)
	view.setup(self)
	for entry in media.assets:
		if entry.name == "morning_peace": continue # The five-second dawn uses the village illustration.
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
		world.tick(slice)
		_tick(slice)
	if load_done:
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
			view.corner.visible = view.corner.visible and age < 5
		"history": _history()
		"history_skip":
			view.main.modulate.a = 1-clampf(age/.3,0,1)
			if age >= .3: _start_trial()
		"history_touch":
			view.halo_touch = age
			if age >= .3: _handover()
		"handover_skip":
			if age >= .3: _start_trial()

		"handover": _handover_tick(delta)
		"choice":
			view.blackness = .5*clampf(age/.8,0,1)
			view.main.text = "更夫。九夜之后换防。" if age < 3.5 else "这九夜，这一镇子里的人，就交给你了。"
			view.main.modulate.a = clampf(fmod(age,3.5)/1.5,0,1) if age < 7 else 1
			view.lower.visible = age >= 7
			view.actions.visible = age >= 8
		"accept":
			view.blackness = .5*(1-clampf(age/.8,0,1))
			if age >= 3: _intro()

		"refuse": _refusal()
		"intro":
			view.blackness = 1-clampf(age/.5,0,1)
			if once("opening-voice",.5): sound.say("chen_night1_01")
			if age >= 15: _listen()
		"listen": _listen_tick(delta)
		"long":
			game.presentation.wait_light(age)
			sound.sea_level = lerpf(-80,-14,clampf((age-.5)/2,0,1))
			sound.wind_level = sound.sea_level-4
			if age >= WatchPresentation.WAIT_SECONDS: _morning()

		"dawnrise":
			world.morning = clampf(age/10,0,1)
			game.presentation.dawn_light = world.morning
			sound.sea_level = lerpf(-12,-8,world.morning)
			if age >= 10: _morning()
		"morning":
			sound.music_level = lerpf(-60,-12,clampf(age/1.5,0,1))
			if age >= 5: _report()
		"report":
			if age >= maxf(7,sound.duration("chen_morning1_a" if alarm else "chen_morning1_b")+2): _stone()
		"departure":
			sound.music_level = lerpf(-12,-80,clampf(age/8,0,1))
			if age >= 8: _gate2()
		"gate2":
			view.main.modulate.a = clampf(age/3,0,1)
			view.lower.modulate.a = .5*clampf(age/3,0,1)
			view.actions.visible = age >= 2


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
		sound.setup(resources,spec.voices)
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
	scene_requested = show_scene
	world.visible = scene_requested and not game.settings.pure_audio
	game.presentation.visible = world.visible
	game.grade.visible = world.visible

func title():
	game.phase = "opening"
	sound.stop_speech()
	sound.stop_effects()
	sound.music.stop()
	sound.sea_level = -16
	sound.wind_level = -80
	sound.silence_until = 0
	_enter("title")
	world.set_shot("title")
	_scene(true)
	view.blackness = .32
	sound.set_scene("tower")
	view.text("更")
	var items = [["入  夜", new_opening]]
	game.cached_save = WatchStore.load_run()
	if not game.cached_save.is_empty(): items.append(["继  续",continue_run])
	items.append(["设  置",settings])
	items.append(["退  出",confirm_exit])
	view.choices(items,true)
	if not game.settings.opening_hint_seen:
		view.corner.text = "Space 可跳过对话与过场"
		view.corner.modulate.a = .4
		view.corner.show()
		game.settings.opening_hint_seen = true
		WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)

func new_opening():
	if game.is_paused: return
	practice_done = false
	world.morning = 0
	game.presentation.dawn_light = 0
	_enter("history")
	view.skip.show()
	_scene(true)
	view.blackness = .38
	drum_marks = [27.0,31.0,35.0,39.0,42.0]
	for i in range(drum_marks.size()): drum_marks[i] += randf_range(-.3,.3)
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
	elif age < 44:
		view.main.text = "离换防，还有九夜。"
		view.main.modulate.a = WatchPreface.envelope(age,24,16,2)
		view.lower.text = "你能凭的，是这双耳朵。"
		view.lower.visible = age >= 28
		for i in range(drum_marks.size()):
			if once("drum%d"%i,drum_marks[i]):
				sound.drum([-18,-14,-10,-6,0][i])
				if i == 4: world.strike()
	else:
		var count = mini(3,1+int((age-44)/1.5))
		view.main.text = "\n".join(["九夜。","一面鼓。","一座镇子。"].slice(0,count))
		view.main.modulate.a = 1
		view.halo = age >= 48
		view.halo_at = .58
		view.lower.visible = view.halo
		view.lower.text = "轻触，开始"
		if age >= 56 and once("reminder%d"%int((age-56)/10),56): sound.effect("ui_alert",-20)

func touch_light():
	if step != "history" or not view.halo: return
	_enter("history_touch")
	view.blackness = .38
	view.halo = true
	sound.effect("drum_trial",-10)

func _start_trial():
	sound.stop_effects()
	sound.reset_fade()
	_enter("handover")
	_scene(true)
	stage = 3
	view.skip.hide()
	_enter_beat()


func _handover():
	_enter("handover")
	_scene(true)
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
	view.actions.hide()
	sound.set_scene("harbor" if beat.id == "oar" else "tower")
	view.text("上更之前")
	view.blackness = 0
	view.drum_button.visible = beat.id == "stick"
	view.show_mallet = beat.id == "stick"
	view.drum_button.disabled = false
	view.lower.text = "轻触鼓沿，试试手感"
	view.lower.visible = beat.id == "stick"
	if beat.id == "sea": sound.focus_water(true)
	if beat.id == "sea": sound.effect("seabird_flock",-14)
	if beat.voice_at == 0: sound.say(beat.voice,true); flags.voice = true

func _handover_tick(delta: float):
	stage_age += delta
	var beat = spec.handover[stage]
	if stage_age >= beat.voice_at and not flags.has("voice"):
		flags.voice = true
		sound.say(beat.voice,true)
	if beat.id in ["sea","oar"]:
		if flags.has("sea_end"): return
		if not sound.busy() and not view.actions.visible:
			view.choices([["再听一遍",replay_handover],["我听清了",confirm_handover]])
		return
	if beat.id == "stick":
		view.lower.visible = not practice_done and (stage_age < 3 or stage_age > 8)
		if not practice_done or world.impact_age < 1: return
		stage += 1
		_enter_beat()
		return
	if stage_age >= float(beat.duration) and not sound.busy():
		if beat.id == "duty": _choice()
		else:
			stage += 1
			_enter_beat()

func replay_handover():
	if step != "handover": return
	if stage == 1: sound.replay_water()
	elif stage == 2: sound.replay_oar()

func confirm_handover():
	if step != "handover" or stage not in [1,2] or not view.actions.visible: return
	if stage == 1 and not flags.has("sea_end"):
		flags.sea_end = true
		view.actions.hide()
		sound.say("chen_02_sea_end",true)
		return
	stage += 1
	_enter_beat()


func _choice():
	sound.stop_speech()
	_enter("choice")
	_scene(true)
	sound.sea_level = -16
	view.text("更夫。\n九夜之后换防。\n这九夜，这一镇子里的人，就交给你了。","你，接不接？")
	view.choices([["我 接 。",accept_watch],["我 不 接 。",refuse_watch]])
	view.lower.hide()
	view.actions.hide()

func accept_watch():
	if step != "choice" or age < 8: return
	game.state = WatchRules.create_run("",3)
	alarm = false
	_enter("accept")
	view.text("守望，从今夜开始。")
	view.blackness = .5

func refuse_watch():
	if step != "choice" or age < 8: return
	game.settings.refused_first = true
	WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
	WatchStore.collect("refused")
	refusal_done = false
	_enter("refuse")
	_scene(true)
	view.blackness = .5

func _refusal():
	var index = mini(3,int(age/3))
	view.text(spec.refusal[index])
	var local_age = age-index*3
	view.main.modulate.a = minf(clampf(local_age/2,0,1),clampf(3-local_age,0,1)) if index < 3 else clampf((age-9)/2,0,1)
	refusal_done = age >= 13
	if refusal_done:
		view.corner.text = "回到标题  Space"
		view.corner.modulate.a = .5
		view.corner.show()

func _intro():
	sound.set_scene("tower")
	_enter("intro")
	_scene(true)
	world.morning = 0
	game.presentation.dawn_light = 0
	world.set_shot("watch")
	view.text("第一夜 · 初更")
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
	view.text("第一夜 · 初更")
	view.show_clock = not game.settings.pure_audio
	view.remaining = 90
	view.sea_button.show()
	view.drum_button.show()
	view.drum_button.disabled = true
	view.show_clock = false
	lesson = 0
	decision_left = 20
	_begin_cue()

func _begin_cue():
	lesson_state = "answer"
	lesson_clock = 0
	view.remaining = [90,70,50,35][lesson]
	view.cue_light = 1
	view.focus_on = false
	sound.focus_water(false)
	sound.effect(CUES[lesson],LEVELS[lesson])
	var items = []
	if lesson < 3: items.append(["再听一遍",replay_cue])
	items.append(["我听到了" if lesson == 3 else "我听清了",confirm_cue])
	view.choices(items)
	if lesson == 3: sound.sea_level = -22

func replay_cue():
	if step != "listen" or lesson_state != "answer" or lesson >= 3: return
	sound.stop_sample(CUES[lesson])
	sound.effect(CUES[lesson],LEVELS[lesson])

func confirm_cue():
	if step != "listen" or lesson_state != "answer": return
	lesson_state = "explaining"
	lesson_clock = 0
	view.actions.hide()
	flags.erase("explanation")


func _listen_tick(delta: float):
	lesson_clock += delta
	view.cue_light = maxf(0,1-lesson_clock*2.5)
	if lesson_state == "explaining":
		var delay = [0,0,5,3][lesson]
		if lesson_clock >= delay and not sound.active.any(func(e): return e.sample == CUES[lesson]) and not flags.has("explanation"):
			flags.explanation = true
			sound.say(LESSON_VOICES[lesson],true)
		if flags.has("explanation") and not sound.busy():
			if lesson == 3:
				lesson_state = "decision"
				view.show_clock = not game.settings.pure_audio
				view.remaining = decision_left
				view.drum_button.disabled = false
				view.wait_button.show()
				view.lower.text = "点鼓或按 Enter 落槌，也可等候天明"
				view.lower.show()
			else:
				lesson += 1
				_begin_cue()
	elif lesson_state == "decision":
		decision_left = maxf(0,decision_left-delta)
		view.remaining = decision_left
		view.lower.visible = decision_left > 15
		sound.pulse_heart(decision_left,false)
		if decision_left <= 0: wait_until_dawn()

func focus_sea():
	if step not in ["intro","listen"] or game.is_paused: return
	view.focus_on = true
	sound.focus_water(true)
	if step == "listen" and lesson == 0: replay_cue()


func strike():
	if game.is_paused: return
	if step == "handover" and spec.handover[stage].id == "stick":
		if practice_done: return
		practice_done = true
		sound.effect("drum_trial",-8)
		world.strike()
		return
	if step != "listen" or lesson_state != "decision": return
	alarm = true
	sound.stop_speech()
	sound.heartbeat.stop()
	sound.silence_until = sound.time+.5
	sound.sea.volume_db = -80
	sound.wind.volume_db = -80
	sound.stop_effects()
	sound.due.clear()
	game.audio.drum()
	world.strike()
	game.presentation.begin_wait()
	_enter("long")
	view.blackness = 0
	view.text(WatchPresentation.WAIT_TEXT)
	checkpoint()

func wait_until_dawn():
	if step != "listen" or lesson_state != "decision": return
	alarm = false
	sound.heartbeat.stop()
	_enter("dawnrise")
	view.blackness = 0


func _morning():
	if game.state.night == 1:
		var result = WatchRules.resolve(game.state,alarm,[])
		game.state = result.state
		game.report = result.report
	_enter("morning")
	game.presentation.end_wait()
	sound.set_scene("dawn")
	world.set_shot("dawn")
	_scene(true)
	view.blackness = 0
	sound.stop_speech()
	sound.sea_level = -16
	sound.wind_level = -80
	sound.music.play()
	checkpoint()

func _report():
	_enter("report")
	world.set_shot("dawn")
	_scene(true)
	view.blackness = .12
	var report = game.state.history[0]
	view.text("第一夜  · 初更\n"+report.heading+"\n"+report.body,
		"信任  70 → %d（%s）\n存活  20 / 20" % [report.trustAfter,"-3" if alarm else "+2"])
	view.ledger = true
	view.main.add_theme_color_override("font_color",Color("3b3027"))
	view.lower.add_theme_color_override("font_color",Color("574637"))
	sound.say("chen_morning1_a" if alarm else "chen_morning1_b",true)
	checkpoint()

func _stone():
	_enter("stone")
	world.morning = 1
	game.presentation.dawn_light = 1
	sound.set_scene("tower")
	world.set_shot("stone")
	_scene(true)
	view.blackness = .68
	view.text("一个少年躲在鼓楼柱后，手指在衣角上敲着什么。\n你回头，他急忙把手藏到背后。")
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
	game.presentation.dawn_light = 1
	view.blackness = 0
	sound.stop_speech()
	sound.say("chen_morning1_leave",true)
	sound.set_scene("tower")
	sound.effect("footsteps",-6,-1,5)
	sound.sea_level = -14
	checkpoint()

func _gate2():
	_enter("gate2")
	_scene(true)
	world.morning = 1
	game.presentation.dawn_light = 1
	sound.set_scene("tower")
	world.set_shot("gate2")
	view.blackness = .65 if not game.settings.pure_audio else 1
	view.text("第二夜 · 海面有声","今夜起，只有你。")
	view.choices([["入  夜",finish_to_night]])
	view.actions.hide()
	sound.music.stop()
	sound.sea_level = -14
	checkpoint()

func finish_to_night():
	if step != "gate2" or age < 2 or game.is_paused: return
	close()
	game.opening = null
	game.presentation.visible = not game.settings.pure_audio
	game.grade.show()
	game._begin_night()
	queue_free()

func _voice_done(id: String):
	if id == "chen_02_sea_end" and step == "handover" and stage == 1:
		stage += 1
		_enter_beat()


func _subtitle() -> String:
	if sound == null or sound.speaking.is_empty(): return ""
	if sound.speaking == "chen_night1_04" and sound.speech_age < 5.5: return "陈伯：是威胁吗？"
	return "陈伯："+sound.text

func skip():
	if game.is_paused: return
	if step == "history" or (step == "handover" and stage < 3):
		sound.fade_out()
		_enter("history_skip" if step == "history" else "handover_skip")
		view.blackness = .35

	elif step == "morning": _report()
	elif step == "report": sound.stop_speech(); _stone()
	elif step == "departure": sound.stop_speech(); _gate2()

func checkpoint(segment = ""):
	if game.state.is_empty() or game.state.get("version") != 3: return
	var at = step if segment.is_empty() else segment
	if at not in ["departure","gate2"]: return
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
		view.show_clock = not game.settings.pure_audio and (step == "intro" or lesson_state == "decision")
		# Keep actionable controls available to mouse/touch in the audio-only view.
		view.sea_button.show()
		view.blackness = 1 if game.settings.pure_audio else 0
		view.main.visible = not game.settings.pure_audio
	_scene(scene_requested)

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
			KEY_ENTER,KEY_KP_ENTER:
				if step == "history": touch_light()
				elif step == "handover" and stage == 3: strike()
				elif step == "listen" and lesson_state == "decision": strike()
				else: return false
				return true
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		if view.skip.visible and view.skip.get_global_rect().has_point(event.position): return false
		if step == "refuse" and refusal_done: title(); return true
		if step == "history" and age >= 44:
			if event is InputEventScreenTouch or event.position.distance_to(get_viewport_rect().size*Vector2(.5,.58)) < maxf(80,get_viewport_rect().size.x*.10):
				touch_light(); return true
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
	game.presentation.dawn_light = 0
	game.presentation.end_wait()
	get_viewport().disable_3d = previous_disable_3d
	world.hide()

func _exit_tree():
	if not closing and is_instance_valid(game): close()
