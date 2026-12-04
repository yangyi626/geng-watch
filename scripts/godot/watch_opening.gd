class_name WatchOpening
extends Control
## v3 director: original living illustrations, recorded listening, explicit consent.

const SAVE_STEPS = ["intro","listen","long","dawnrise","morning","report","stone","departure","gate2"]

var game: Node
var view: OpeningView
var sound: OpeningAudio
var spec: Dictionary
var media: Dictionary
var resources = {}
var step = "boot"
var shot_id = "title"
var age = 0.0
var stage = 0
var stage_age = 0.0
var flags = {}
var practice_done = false
var focused = false
var alarm = false
var loading = []
var load_done = false
var pending_resume = {}
var closing = false
var refusal_done = false
var title_hint = false
var latest_cue = ""
var latest_level = -10.0
var latest_pan = 0.0
var replay_count = 0
var cue_index = 0
var lesson_pending = false
var explanation_pending = false
var explanation_at = -1.0
var explanation_voice = ""
var listen_elapsed = 0.0
var drum_enabled = false
var next_chime = 8.0
var buttons_shown = false
var save_count = 0
var acknowledgment_count = 0
signal finished

func setup(host: Node, boot = true, saved: Dictionary = {}):
	game = host
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.phase = "opening"
	game.audio.set_mode("preface")
	game.presentation.show()
	game.grade.hide()
	game.world.hide()
	spec = JSON.parse_string(FileAccess.get_file_as_string("res://data/opening_v5.json"))
	media = JSON.parse_string(FileAccess.get_file_as_string("res://data/opening_v5_media.json"))
	sound = OpeningAudio.new()
	add_child(sound)
	view = OpeningView.new()
	add_child(view)
	view.setup(self)
	for entry in media.assets:
		loading.append(entry)
		ResourceLoader.load_threaded_request("res://"+entry.file)
	pending_resume = saved
	if not boot: age = 3
	view.boot_progress = 0
	view.blackness = 1
	get_viewport().disable_3d = true
	shot("title",0)

static func valid_save(envelope: Dictionary) -> bool:
	var run = envelope.state
	var s = envelope.session
	if run.version != 3 or s.get("segment","") not in SAVE_STEPS: return false
	if not s.get("alarm") is bool: return false
	if not (s.get("elapsed") is float or s.get("elapsed") is int): return false
	if not is_finite(s.elapsed) or s.elapsed < 0 or s.elapsed > 180: return false
	if run.night == 1:
		return s.segment in ["intro","listen","long","dawnrise"] and run.history.is_empty() and not run.finished
	if run.night != 2 or run.history.size() != 1 or run.finished: return false
	if s.alarm != run.history[0].alarm: return false
	return WatchRules.has_pending_choice(run) if s.segment in ["morning","report","stone"] else not WatchRules.has_pending_choice(run)

func _process(delta: float):
	if not game.is_paused: advance(delta)

func advance(delta: float):
	if closing or game.is_paused: return
	var remaining = maxf(0,delta)
	while remaining > .00001 and not closing:
		var slice = minf(.05,remaining)
		remaining -= slice
		age += slice
		stage_age += slice
		view.clock += slice
		if load_done: sound.tick(slice)
		_tick(slice)
	if load_done:
		view.caption.text = sound.text
		view.caption.visible = not sound.text.is_empty() and game.settings.subtitles and not game.settings.pure_audio
	view.layout()

func once(id: String, after: float) -> bool:
	if age < after or flags.has(id): return false
	flags[id] = true
	return true

func shot(id: String, seconds = 1.0):
	shot_id = id
	game.presentation.opening_shot(id,seconds)

func _enter(id: String):
	step = id
	age = 0
	flags.clear()
	buttons_shown = false
	view.reset()
	view.blackness = 0

func _tick(delta: float):
	match step:
		"boot": _boot()
		"title":
			view.blackness = 1-clampf(age/.8,0,1)
			view.corner.modulate.a = .4*clampf(6-age,0,1)
		"history": _history()
		"invitation":
			if age >= next_chime:
				sound.effect("ui_alert",-20)
				next_chime += 10
		"history_touch":
			view.halo_touch = age
			view.lower.modulate.a = .6*(1-clampf(age/.2,0,1))
			view.blackness = 1-clampf(age/2,0,1)
			if age >= 2: _handover(0)
		"history_skip":
			view.main.modulate.a = maxf(0,1-age/.3)
			view.blackness = 1
			if age >= .3:
				sound.cancel_preface()
				_invitation()
		"skip_transition":
			if age >= .3:
				sound.stop_speech()
				_handover(3)
		"handover": _handover_tick()
		"trial_result":
			view.drum_visible = true
			if age >= 1 and sound.speaking.is_empty(): _handover(4)
		"choice": _choice_tick()
		"accept":
			view.blackness = .5*(1-clampf(age/.8,0,1))
			view.main.modulate.a = clampf((2.4-age)/.4,0,1)
			if age >= 2.4: _intro()
		"refuse": _refusal()
		"intro":
			if age >= 15: _listen()
		"listen": _listen_tick(delta)
		"long":
			view.flash = maxf(0,1-age/.1)
			if age >= 2.5:
				view.blackness = clampf((age-2.5)/.5,0,1)
				if once("black",3): sound.set_scene("silent",.05)
				view.main.text = "长夜" if age < 6 else ""
				view.main.modulate.a = clampf(age-3,0,1)
			if age >= 11: _morning()
		"dawnrise":
			view.dawn_light = clampf(age/10,0,1)
			if age >= 10: _morning()
		"morning":
			if age >= 5: _report()
		"report":
			if sound.speaking.is_empty() and age >= 8: _stone()
		"report_skip":
			if age >= .3: sound.stop_speech(); _stone()
		"departure":
			if once("steps",sound.duration("chen_morning1_leave")+.3): sound.departure()
			if age >= sound.duration("chen_morning1_leave")+8.3: _gate2()
		"gate2":
			view.main.modulate.a = clampf(age/2,0,1)
			view.actions.visible = age >= 2

func _boot():
	var count = 0
	for entry in loading:
		if resources.has(entry.name): count += 1; continue
		var path = "res://"+entry.file
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			resources[entry.name] = ResourceLoader.load_threaded_get(path)
			count += 1
	view.boot_progress = float(count)/maxi(1,loading.size())
	if count == loading.size() and not load_done:
		load_done = true
		sound.setup(resources,spec.voices)
		sound.set_scene("tower",3)
		sound.tower_levels(-16,-80,3)
	if age >= 3 and load_done:
		if pending_resume.is_empty(): title()
		else: _resume(pending_resume)

func title():
	if not load_done: return
	_enter("title")
	game.phase = "opening"
	game.presentation.show()
	shot("title",1)
	view.blackness = 1
	view.text("更")
	view.title_start()
	var items = [["入 夜",new_opening]]
	game.cached_save = WatchStore.load_run()
	if not game.cached_save.is_empty(): items.append(["继 续",continue_saved])
	items.append(["设 置",settings])
	items.append(["退 出",confirm_exit])
	view.menu(items)
	title_hint = not game.settings.opening_hint_seen
	if title_hint:
		view.corner.text = "Space 可跳过对话与过场"
		game.settings.opening_hint_seen = true
		WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
	sound.stop_speech()
	sound.heartbeat.stop()
	sound.music.stop()
	sound.set_scene("tower",1)
	view.layout()

func new_opening():
	if step != "title" or game.is_paused: return
	_enter("history")
	game.state = {}
	practice_done = false
	stage = 0
	stage_age = 0
	next_chime = 8
	replay_count = 0
	shot("title",0)
	game.presentation.prepare_black()
	view.blackness = 1
	view.skip_button.show()
	sound.start_preface()
	_history()

func _history():
	view.skip_button.show()
	view.blackness = 1
	if once("guqin-tension",5):
		sound.effect("guqin_tension",-12)
		sound.tower_levels(-12,-14,8)
	if once("drum-far",14): sound.effect("drum_far",-18)
	if once("drum-mid",19.5): sound.effect("drum_mid",-12)
	if once("drum-near",22): sound.effect("drum_near",-6)
	view.main.text = ""
	view.main.modulate.a = 0
	if age < 4.5:
		stage = 0
		_history_caption("明 · 洪武二十年",age,1,2.5,1)
	elif age >= 5 and age < 13:
		stage = 1
		_history_caption("东南沿海，倭患方烈。\n一座卫所，兵力不足。",age-5,1,6,1)
	elif age >= 13.5 and age < 19:
		stage = 2
		_history_caption("守夜的人，守了九夜。",age-13.5,1,3.5,1)
	elif age >= 19.5 and age < 23.5:
		stage = 3
		_history_caption("这叫守望。",age-19.5,1,2.5,.5)
	view.main.add_theme_font_size_override("font_size",35 if stage == 3 else 32)
	if age >= 24: _invitation()

func _history_caption(value: String, t: float, fade_in: float, hold: float, fade_out: float):
	view.main.text = value
	view.main.modulate.a = minf(clampf(t/fade_in,0,1),clampf((fade_in+hold+fade_out-t)/fade_out,0,1))

func _invitation():
	_enter("invitation")
	stage = 4
	view.blackness = 1
	game.presentation.prepare_black()
	view.halo_at = .50
	view.halo_start()
	view.lower.text = "轻触，开始"
	next_chime = 8
	sound.effect("drum_hit",0)

func touch_light():
	if step != "invitation" or game.is_paused: return
	step = "history_touch"
	age = 0
	view.halo_ripple()
	sound.effect("drum_trial",-10)
	shot("lamp",8)
	game.presentation.reveal_from_black(2)
	var tween = create_tween()
	tween.tween_property(view,"blackness",0.0,2).from(1.0)

func _handover(beat = 0):
	_enter("handover")
	stage = beat
	stage_age = 0
	game.presentation.show()
	if beat < 3: view.skip_button.show()
	match beat:
		0:
			# The lamp move already began during the2s reveal and continues here.
			if shot_id != "lamp": shot("lamp",8)
			sound.set_scene("tower",1)
			sound.say("chen_01_lamp")
		1:
			shot("sea",1)
			sound.focus_sea(2)
			sound.say("chen_02_sea")
		2:
			shot("oar",WatchPresentation.SCENE_TRANSITION_SECONDS)
			sound.set_scene("harbor",WatchPresentation.SCENE_TRANSITION_SECONDS)
			# v5 lists rope as the harbor's only incidental, so retire the
			# optional plank sound inherited from the broader v3 soundscape.
			sound.timers.harbor_plank.stop()
			flags["scene_ready_at"] = WatchPresentation.SCENE_TRANSITION_SECONDS
		3:
			shot("stick",WatchPresentation.SCENE_TRANSITION_SECONDS)
			sound.set_scene("tower",WatchPresentation.SCENE_TRANSITION_SECONDS)
			flags["scene_ready_at"] = WatchPresentation.SCENE_TRANSITION_SECONDS
		4:
			shot("watch",1)
			sound.tower_levels(-12)
			sound.say("chen_05_duty")

func _handover_tick():
	var scene_ready_at = float(flags.get("scene_ready_at",0.0))
	if stage in [2,3] and not flags.has("scene_ready"):
		if stage_age+.00001 < scene_ready_at: return
		flags["scene_ready"] = true
		if stage == 2:
			view.west_label.text = "◀ 西埠"
			sound.say("chen_03_oar")
		else:
			view.drum_visible = true
			view.drum_enabled = true
			view.breathe(2)
			view.lower.text = "轻触鼓沿，试试手感"
			sound.say("chen_04_stick")
	match stage:
		0:
			if stage_age >= maxf(8,sound.duration("chen_01_lamp")+2) and sound.speaking.is_empty(): _handover(1)
		1,2:
			if sound.speaking.is_empty() and not buttons_shown:
				buttons_shown = true
				view.choices([["再听一遍",replay],["我听清了",acknowledge]])
			if flags.has("sea-ack") and sound.speaking.is_empty() and age >= flags["sea-ack"]: _handover(2)
		3:
			view.lower.modulate.a = clampf((3.3-(stage_age-scene_ready_at))/.3,0,1)
			if once("sway",scene_ready_at+8): view.sway()
		4:
			if stage_age >= sound.duration("chen_05_duty")+1 and sound.speaking.is_empty(): _choice()

func replay():
	if game.is_paused: return
	if step == "handover" and buttons_shown and not flags.has("sea-ack"):
		replay_count += 1
		if stage == 1: sound.replay_sea()
		elif stage == 2: sound.replay_oar()
	elif step == "listen" and cue_index in [1,2,3] and lesson_pending:
		replay_count += 1
		sound.effect(latest_cue,latest_level,false,latest_pan)

func acknowledge():
	if game.is_paused: return
	if step == "handover" and buttons_shown and not flags.has("sea-ack"):
		acknowledgment_count += 1
		view.actions.hide()
		if stage == 1:
			flags["sea-ack"] = age+sound.duration("chen_02_sea_end")+1
			sound.say("chen_02_sea_end")
		else: _handover(3)
	elif step == "listen" and lesson_pending:
		acknowledgment_count += 1
		lesson_pending = false
		explanation_pending = true
		view.actions.hide()
		explanation_voice = ["","chen_night1_02","chen_night1_03","chen_night1_04","chen_night1_05"][cue_index]
		explanation_at = age+(5 if cue_index == 3 else (3 if cue_index == 4 else 0))

func _choice():
	_enter("choice")
	shot("watch",1)
	sound.tower_levels(-18)
	view.text("更夫。九夜之后换防。")
	view.choice_second.text = "这九夜，这一镇子里的人，就交给你了。"
	view.third.text = "你，接不接？"
	view.choices([["我 接 。",accept_watch],["我 不 接 。",refuse_watch]])
	view.actions.hide()

func _choice_tick():
	view.blackness = .5*clampf(age/.8,0,1)
	view.main.modulate.a = clampf(age/1.5,0,1)
	view.choice_second.modulate.a = clampf((age-3.5)/1.5,0,1)
	view.third.modulate.a = clampf((age-7)/1.5,0,1)
	view.actions.visible = age >= 9.5

func accept_watch():
	if step != "choice" or age < 9.5 or game.is_paused: return
	game.state = WatchRules.create_run("",3)
	alarm = false
	_enter("accept")
	view.blackness = .5
	view.text("守望，从今夜开始。")

func refuse_watch():
	if step != "choice" or age < 9.5 or game.is_paused: return
	game.settings.refused_first = true
	WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
	WatchStore.collect("refused")
	_enter("refuse")
	view.blackness = .5
	refusal_done = false

func _refusal():
	var lines = ["你没有接更。","海会照常涨落。镇子会照常过日子。","只是今夜起，鼓楼上的灯，是陈伯自己点的。","那人不会是你。"]
	var index = mini(3,int(age/3))
	view.main.text = lines[index]
	view.main.modulate.a = clampf((age-index*3)/.8,0,1)
	if index == 3 and not flags.has("italic"):
		flags.italic = true
		var italic = FontVariation.new()
		italic.base_font = game.theme.default_font
		italic.variation_transform = Transform2D(Vector2(1,0),Vector2(.18,1),Vector2.ZERO)
		view.main.add_theme_font_override("font",italic)
	refusal_done = age >= 13
	if refusal_done: view.corner.text = "回到标题  Space"; view.corner.modulate.a = .5

func _intro():
	_enter("intro")
	shot("watch",1)
	sound.set_scene("tower",1)
	sound.effect("bell",-10)
	sound.say("chen_night1_01")
	view.show_clock = true
	view.remaining = 90
	view.top_label.text = "一更　第一夜 · 初更"
	view.top_label.modulate.a = .8
	view.sea_button.show()
	view.drum_visible = true
	view.drum_enabled = false
	view.breathe(2)
	drum_enabled = false
	focused = false
	listen_elapsed = 0
	cue_index = 0
	lesson_pending = false
	explanation_pending = false

func _listen():
	step = "listen"
	age = 0
	flags.clear()
	cue_index = 0
	listen_elapsed = 0
	_cue(1)

func _cue(index: int):
	cue_index = index
	lesson_pending = true
	explanation_pending = false
	explanation_at = -1
	latest_cue = ["","seabird_flock","oar_single","dog_bark","oar_distant"][index]
	latest_level = [-80,-10,-8,-8,-14][index]
	latest_pan = -.25 if index in [2,4] else 0.0
	sound.effect(latest_cue,latest_level,false,latest_pan)
	view.cue_light = .4
	view.focus_on = false
	if index < 4:
		view.choices([["再听一遍",replay],["我听清了",acknowledge]])
	else:
		view.choices([["我听到了",acknowledge]])
		drum_enabled = true
		view.drum_enabled = true
		sound.hush(4)
	view.actions.position.y = get_viewport_rect().size.y*.56

func _listen_tick(delta: float):
	view.cue_light = maxf(0,view.cue_light-delta)
	if explanation_pending and age >= explanation_at and not flags.has("explain-%d"%cue_index):
		flags["explain-%d"%cue_index] = true
		sound.say(explanation_voice)
	if explanation_pending and flags.has("explain-%d"%cue_index) and sound.speaking.is_empty(): explanation_pending = false
	var boundary = [0,20,40,55,90][cue_index]
	# Unresolved listening/voice holds only at the next boundary. Time is never
	# rewound and a later cue cannot replace an unanswered lesson.
	if lesson_pending or explanation_pending:
		listen_elapsed = minf(boundary,listen_elapsed+delta)
	else: listen_elapsed += delta
	view.remaining = maxf(0,90-listen_elapsed)
	if not lesson_pending and not explanation_pending and cue_index < 4 and listen_elapsed >= boundary:
		_cue(cue_index+1)
	if cue_index == 2 and lesson_pending: view.cue_light = .3+.2*sin(age*PI)
	if view.remaining <= 20:
		if once("decision",0):
			sound.start_heart()
			view.breathe(1)
			view.lower.text = "敲鼓　　　等天亮"
			flags["decision-at"] = age
		view.lower.modulate.a = clampf(5-(age-flags.get("decision-at",age)),0,1)
		sound.decision_progress((20-view.remaining)/20)
	if listen_elapsed >= 90 and not lesson_pending and not explanation_pending: _quiet_dawn()

func focus_sea():
	if step not in ["intro","listen"] or game.is_paused: return
	focused = true
	view.focus_on = true
	sound.focus_sea(2)
	# The far oar is deliberately ephemeral, even after acknowledging it.
	if step == "listen" and cue_index in [1,2,3]:
		replay_count += 1
		sound.effect(latest_cue,latest_level,false,latest_pan)

func strike():
	if game.is_paused: return
	if step == "handover" and stage == 3 and not practice_done:
		if not flags.has("scene_ready"): return
		practice_done = true
		view.ripple()
		sound.effect("drum_trial",-8)
		step = "trial_result"
		age = 0
		view.drum_enabled = false
		view.lower.text = ""
	elif step == "listen" and drum_enabled:
		alarm = true
		view.ripple()
		sound.formal_strike()
		_enter("long")
		view.flash = 1

func _quiet_dawn():
	sound.heartbeat.stop()
	_enter("dawnrise")
	sound.tower_levels(-8,-18,10)
	var tween = create_tween()
	tween.tween_property(sound.sea_filter,"cutoff_hz",20000.0,10)

func _morning():
	if game.state.night == 1:
		var result = WatchRules.resolve(game.state,alarm,[])
		game.state = result.state
		game.report = result.report
	_enter("morning")
	shot("morning",1)
	sound.stop_speech()
	sound.start_morning()

func _report():
	_enter("report")
	view.ledger = true
	view.card.show()
	var detail = "你敲了鼓。今夜平安。\n镇上有人被惊醒，少睡了半夜。" if alarm else "你没有敲鼓。今夜平安。"
	view.text("第一夜 · 初更\n\n"+detail+"\n\n信任  70 → %d（%s）\n存活  20 / 20"%[67 if alarm else 72,"−3" if alarm else "+2"])
	sound.say("chen_morning1_a" if alarm else "chen_morning1_b")

func _stone():
	_enter("stone")
	view.ledger = true
	view.card.show()
	view.text("一个少年躲在鼓楼柱后，手指在衣角上敲着什么。\n你回头，他急忙把手藏到背后。")
	view.choices([["让他敲一下鼓沿",func(): stone_choice("teach")],["让他先回家睡觉",func(): stone_choice("send-home")]])
	for b in view.actions.get_children(): b.add_theme_color_override("font_color",Color("d9c7a3"))

func stone_choice(id: String):
	if step != "stone" or game.is_paused: return
	var result = WatchRules.morning_choice(game.state,id)
	if result.is_empty(): return
	game.state = result.state
	checkpoint("stone-complete")
	_departure()

func _departure():
	_enter("departure")
	shot("morning",1)
	sound.stop_speech()
	sound.say("chen_morning1_leave")

func _gate2():
	_enter("gate2")
	shot("morning",1)
	view.blackness = .25
	view.text("第二夜 · 海面有声","今夜起，只有你。")
	view.lower.modulate.a = .5
	view.choices([["入　夜",finish_to_night]])
	view.actions.hide()
	checkpoint("gate2")

func finish_to_night():
	if step != "gate2" or age < 2 or game.is_paused: return
	close()
	game.opening = null
	game.presentation.show()
	game.grade.show()
	game._begin_night()
	queue_free()

func checkpoint(reason = ""):
	# Calls from pause/quit/periodic host persistence are intentionally inert.
	if reason not in ["stone-complete","gate2"] or game.state.is_empty(): return
	var session = {"phase":"opening","segment":"gate2","elapsed":0.0,"alarm":alarm,"refused_first":game.settings.refused_first,"opening_version":3}
	var saved = WatchStore.envelope(game.state,session)
	if not WatchStore.validate_session(saved): return
	game.save_ok = WatchStore.atomic_json(WatchStore.SAVE,saved)
	if game.save_ok: game.cached_save = saved; save_count += 1
	else: game._notify(WatchStore.last_error)

func continue_saved():
	if game.cached_save.is_empty(): return
	if game.cached_save.session.phase == "opening": _resume(game.cached_save)
	else: game._restore(game.cached_save)

func _resume(saved: Dictionary):
	pending_resume = {}
	game.state = saved.state.duplicate(true)
	alarm = saved.session.get("alarm",false)
	if saved.session.get("refused_first",false):
		game.settings.refused_first = true
		WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
	if game.state.night == 1: _intro()
	elif WatchRules.has_pending_choice(game.state):
		shot("morning",0)
		sound.start_morning()
		_stone()
	else:
		sound.set_scene("tower",.5)
		sound.tower_levels(-16,-20,1)
		_gate2()

func skip():
	if game.is_paused: return
	if step == "history":
		step = "history_skip"
		age = 0
		sound.fade_out(.3)
	elif step == "handover" and stage < 3:
		_enter("skip_transition")
		sound.fade_out(.3)
	elif step == "report":
		sound.fade(sound.speech,-80,.3)
		step = "report_skip"
		age = 0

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
	view.show_clock = step in ["intro","listen"] and not game.settings.pure_audio
	view.layout()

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
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		if step == "invitation": touch_light(); return true
		if step == "refuse" and refusal_done: title(); return true
		if view.drum_contains(event.position): strike(); return true
	return false

func close():
	if closing: return
	closing = true
	view.shutdown()
	sound.shutdown()
	resources.clear()
	finished.emit()
