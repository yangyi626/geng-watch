class_name WatchDirector
extends WatchOpening
## The uploaded full v7 script. Original art; character presence is audio only.

const SAVE_FILE = "user://watch-director-v7.json"
const LABELS = {"west":"◀ 西埠","sea":"▲ 海面","east":"▶ 东礁","town":"▼ 城里"}
const NIGHT_WORDS = ["一","二","三","四","五","六","七","八","九"]
const SOUND_WORDS = {
	"oar_single":"湿木划水 · 慢而匀","oar_distant":"远处湿木划水","oar_tap":"远处另一道木声","oar_group":"几道橹声相叠 · 急而密",
	"baby_cry":"断续婴啼","hush_voice":"有人低声哄着","dog_calm":"几声犬吠，停了一阵","dog_frantic":"急促连续的犬吠",
	"night_heron":"一声夜鸟","seabird_flock":"几声参差的海鸟","footsteps_gravel":"砂石脚步","footsteps_running":"急促的脚步",
	"footsteps_shore":"岸边的脚步","weapons_close":"近处金属碰擦","weapons_distant":"远处金属碰擦","well_splash":"井边水声",
	"harbor_rope":"缆绳低响","harbor_water":"水拍木船","harbor_plank":"木板轻响","man_cough":"一声轻咳",
	"woman_lure":"远处有人哭泣","whisper_group":"几个人的低语","door_open":"门轴轻响","water_drip":"稀疏水滴",
	"ocean_irregular":"浪声里有不齐的拍点","muffled_boom":"闷沉的一声响",
	"fog_whistle":"风穿石隙 · 忽高忽低","reef_surge":"礁下暗涌 · 沉沉拍点","scare_dog":"远巷低吠转呜咽","loose_tile":"瓦片轻滑 · 尘屑落下","drift_wood":"湿木轻碰石阶","iron_chain":"锚链稀疏轻碰"
}
var run: Dictionary = {}
var dv: DirectorView
var ds: DirectorAudio
var nights: Dictionary
var night_data: Dictionary
var night_elapsed = 0.0
var event_index = 0
var night_flags = {}
var direction_light = {}
var focus_direction = ""
var hover_direction = ""
var hover_age = 0.0
var idle = 0.0
var drowsy = 0.0
var missed_cue = ""
var latest = {}
var rescue = false
var rescue_age = 0.0
var well_decided = false
var moon_until = -1.0
var moon_notice_seen = false
var moon_target = ""
var replay_notice_until = -1.0
var read_pending = ""
var read_delay = 0.0
var clue_caption = ""
var clue_caption_until = -1.0
var clue_caption_voice = false
var thought_age = 0.0
var thought_lines: Array = []
var thought_id = ""
var vignette = .05
var outcome: Dictionary = {}
var ledger_lines: Array = []
var resident_lines: Array = []
var resident_index = 0
var resident_elapsed = 0.0
var resident_last_age = 0.0
var resident_waiting_voice = false
var ending_id = ""
var ending_pages: Array = []
var ending_done = false
var journal: Array = []
var seed_override = "" # Reproducible new-game seed, never a forced outcome.
var presentation_ready = false
var night_start_checkpoint = {}
var direction_changes: Array = []
var residents_service: DirectorResidents
var generated_reactions: Array = []
var morning_from = ""
var street_view: WatchStreets
var morning_narrative: Array = []
var ending_story_pages: Array = []
var ending_stage = "title"
const HISTORY_PAGES = ["守望不是九夜。是每一个不想守却还是守了的夜，连成的一辈子。","四百年后，农历七月十五，温州龙湾。\n出巡的队伍走过二十五公里，领头的鼓点，和那一夜一样。","他们守的人叫汤和。他们自己，就是守望。"]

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
	spec = JSON.parse_string(FileAccess.get_file_as_string("res://data/director_v7.json"))
	media = JSON.parse_string(FileAccess.get_file_as_string("res://data/director_v7_media.json"))
	nights = JSON.parse_string(FileAccess.get_file_as_string("res://data/director_nights.json"))
	residents_service = DirectorResidents.new()
	add_child(residents_service)
	residents_service.resolved.connect(func(lines):
		if step in ["morning","report"]: generated_reactions = lines)
	ds = DirectorAudio.new()
	sound = ds
	add_child(sound)
	dv = DirectorView.new()
	view = dv
	add_child(view)
	view.setup(self)
	street_view = WatchStreets.new()
	add_child(street_view)
	street_view.setup(self)
	street_view.finished.connect(_after_streets)
	for entry in media.assets:
		loading.append(entry)
		ResourceLoader.load_threaded_request("res://"+entry.file)
	pending_resume = saved
	if not boot: age = 3
	view.boot_progress = 0
	view.blackness = 1
	get_viewport().disable_3d = true
	shot("title",0)

func note(kind: String, value = ""):
	journal.append({"at":sound.clock,"step":step,"night":run.get("night",0),"night_second":night_elapsed,"kind":kind,"value":value})

func _enter(id: String):
	if is_instance_valid(street_view) and id != "streets": street_view.close()
	super._enter(id)
	if is_instance_valid(dv):
		dv.main.visible_characters = -1
		view.set_text_size(dv.main,32)
		dv.main.add_theme_color_override("font_color",Color("e8dfc8"))
		dv.main.remove_theme_font_override("font")
		view.set_text_size(dv.lower,22)
		dv.thought.text = ""
	note("enter",id)

func title():
	if not load_done: return
	_enter("title")
	run = {}
	game.state = {}
	shot("title",1.2)
	game.presentation.show()
	view.blackness = 1
	view.text("更")
	view.title_start()
	var items = []
	var saved = load_director_save()
	if saved.is_empty(): items.append(["入 夜",new_opening])
	else:
		items.append(["继 续",continue_saved])
		items.append(["另 起 九 夜",confirm_new_run])
	items.append(["设 置",settings])
	items.append(["灯 火 集",show_collection])
	items.append(["制作与许可",game._show_credits])
	items.append(["退 出",confirm_exit])
	view.menu(items)
	if not game.settings.opening_hint_seen:
		view.corner.text = "Space 推进已读片段；试鼓与第一夜聆听保留"
		game.settings.opening_hint_seen = true
		WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
	sound.stop_speech()
	ds.stop_tracks(.5)
	sound.heartbeat.stop()
	sound.fade(sound.music,-80,.8)
	sound.set_scene("tower",1.2)
	sound.tower_levels(-18,-80,1.2)

func confirm_new_run():
	game._modal("new-run","另起九夜")
	game._text(game.overlay_body,"已有守夜进度。另起九夜后，进入第一夜时会替换当前进度。",22)
	game._button(game.overlay_body,"保留进度，继续旧更",func(): game._close_modal(); continue_saved(),true)
	game._button(game.overlay_body,"确认另起九夜",func(): game._close_modal(); new_opening())

func pause_menu():
	game._modal("pause","稍候片刻")
	game._text(game.overlay_body,"守夜、声音和晨间镜头均已暂停。",23)
	game._button(game.overlay_body,"接着听",game._close_modal,true)
	game._button(game.overlay_body,"声音与画面",settings)
	game._button(game.overlay_body,"更簿  J",show_journal)
	game._button(game.overlay_body,"街坊  L",game._show_roster)
	game._button(game.overlay_body,"灯火集",show_collection)
	if not export_record().is_empty(): game._button(game.overlay_body,"导出存档备份",game._export_save)
	game._button(game.overlay_body,"导入存档备份",game._import_panel)
	game._button(game.overlay_body,"返回题名",game._return_menu)
	var help = "1 / A 西埠 · 2 / W 海面 · 3 / D 东礁 · 4 / S 城里\n0 环听 · R 回听 · Q 借月光 · Space 敲鼓\nJ 更簿 · L 街坊 · M 静音 · Esc 暂停" if step in ["night","night_entry","well_choice"] else "Space 按画面提示推进；试敲与第一夜聆听保留。\nJ 更簿 · L 街坊 · M 静音 · Esc 暂停"
	game._text(game.overlay_body,help,19,game.MUTED)

func show_journal():
	game._modal("journal","更簿 · 听过的夜")
	if run.is_empty():
		game._text(game.overlay_body,"还未入夜。",23)
		return
	if step in ["night","night_entry","well_choice"]:
		game._text(game.overlay_body,"第%s夜 · %s"%[NIGHT_WORDS[run.night-1],DirectorRules.NAMES[run.night-1]],25,game.GOLD)
		game._text(game.overlay_body,"已听到的方向："+"、".join(latest.keys().map(func(id): return LABELS[id])) if not latest.is_empty() else "潮声还未送来别的消息。",20)
	for report in run.history:
		game._space(game.overlay_body,12)
		game._text(game.overlay_body,"第%s夜 · %s"%[NIGHT_WORDS[int(report.night)-1],report.title],25,game.GOLD)
		game._text(game.overlay_body,report.body,21)
		game._text(game.overlay_body,"那夜敲过鼓。" if report.alarm else "那夜守到了天亮。",19,game.MUTED)
		for person in report.lost: game._text(game.overlay_body,"失去："+person.name,20)

func show_collection():
	game._modal("collection","灯火集")
	var found = WatchStore.read_json(WatchStore.COLLECTION)
	if not found is Array: found = []
	for id in DirectorRules.ENDINGS:
		game._text(game.overlay_body,DirectorRules.ENDINGS[id] if id in found else "尚未点亮",27,game.GOLD if id in found else game.MUTED)
		if id in found: game._text(game.overlay_body,"这是你的结局。",19,game.MUTED)

func settings():
	game._modal("settings","声音与画面")
	for pair in [["volume","总音量"],["ambience","海风与潮声"],["effects","声音线索"],["dialogue","人物说话"],["music","晨间音乐"]]:
		var setting = str(pair[0])
		game._text(game.overlay_body,pair[1],20,game.GOLD)
		var slider = HSlider.new()
		slider.min_value = 0
		slider.max_value = 1
		slider.step = .01
		slider.value = game.settings[setting]
		slider.custom_minimum_size.y = 32
		slider.value_changed.connect(func(value): game.settings[setting]=value; game._apply_settings())
		game.overlay_body.add_child(slider)
	for pair in [["subtitles","字幕"],["sound_captions","声音意象字幕"],["waves","方向声纹"],["pure_audio","纯粹听觉模式"],["mute","静音（M）"],["large_text","更大的文字"],["reduced_motion","减少镜头移动与闪烁"],["low_quality","轻量画面（关闭插画水面与灯光动画）"],["doze","困倦挑战：静置会漏听一条线索"]]:
		var setting = str(pair[0])
		var toggle = CheckButton.new()
		toggle.text = pair[1]
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			toggle.add_theme_color_override(state,Color("493626"))
		toggle.button_pressed = game.settings[setting]
		toggle.custom_minimum_size.y = 44
		toggle.toggled.connect(func(value): game.settings[setting]=value; game._apply_settings())
		game.overlay_body.add_child(toggle)
	game._button(game.overlay_body,"试听当前海浪",ds.preview_sea)
	game._text(game.overlay_body,"街坊交谈地址（可选）",20,game.GOLD)
	var endpoint = LineEdit.new()
	endpoint.placeholder_text = "http://127.0.0.1:8070/interact"
	endpoint.custom_minimum_size.y = 42
	var endpoint_config = WatchStore.read_json("user://watch-residents-endpoint.json")
	if endpoint_config is Dictionary: endpoint.text = str(endpoint_config.get("interact_url",endpoint_config.get("url","")))
	game.overlay_body.add_child(endpoint)
	game._button(game.overlay_body,"记住交谈地址",func():
		var url = endpoint.text.strip_edges()
		if url.is_empty():
			WatchStore.atomic_json("user://watch-residents-endpoint.json",{})
			game._notify("街坊会说已有的台词。")
		elif url.length()<=2048 and DirectorResidents.permitted_url(url):
			WatchStore.atomic_json("user://watch-residents-endpoint.json",{"interact_url":url})
			game._notify("已记住交谈地址。")
		else: game._notify("请输入 HTTPS 或本机交谈地址。"))
	game._text(game.overlay_body,"留空时使用已有街坊台词；交谈地址只接收镇子的故事痕迹。",18,game.MUTED)
	game._button(game.overlay_body,"导入V7存档备份",game._import_panel)
	game._text(game.overlay_body,"试听使用当前海浪的音源、声层音量和遮挡。聆听阶段不播放背景音乐。",18,game.MUTED)

func new_opening():
	journal.clear()
	ending_done = false
	super.new_opening()

func _history():
	view.blackness = 1
	view.skip_button.show()
	view.main.text = ""
	view.choice_second.text = ""
	view.third.text = ""
	view.lower.text = ""
	for letter in dv.glyphs: letter.hide()
	if once("history-env",2): ds.preface_environment()
	if age >= 2 and age < 8.8:
		var letters = "明·洪武二十年"
		for i in range(letters.length()):
			var letter = dv.glyphs[i]
			letter.text = letters[i]
			letter.show()
			letter.modulate.a = minf(clampf((age-2-i*.4)/.4,0,1),clampf((8.8-age)/1,0,1))
	if once("door-solo",8.8):
		sound.tower_levels(-28,-80,.3)
		sound.fade(sound.music,-30,.3)
		sound.effect("wind_door",-10,true)
	if once("page-two",12):
		sound.tower_levels(-14,-80,.8)
		sound.fade(sound.music,-14,.8)
		sound.effect("weapons_distant",-14,true)
	if age >= 12 and age < 20:
		_history_caption("东南沿海，倭患方烈。\n一座卫所，兵力不足。",age-12,1.5,5,1.5)
	var starts = [24.0,25.7,27.4,29.1]
	var words = ["九夜。","一面鼓。","一座镇子。","这，叫守望。"]
	var nodes = [view.main,view.choice_second,view.third,view.lower]
	for i in range(starts.size()):
		if once("word-drum-%d"%i,starts[i]): sound.effect(["drum_far","drum_mid","drum_near","drum_hit"][i],[-18,-12,-6,0][i])
		if age >= starts[i]:
			nodes[i].text = words[i]
			nodes[i].modulate.a = minf(clampf((age-starts[i])/.5,0,1),clampf((32-age)/1,0,1))
	if once("sudden-stillness",31): ds.light_wait()
	if age >= 32: _invitation()

func _invitation():
	_enter("invitation")
	game.presentation.prepare_black()
	view.blackness = 1
	view.halo_at = .50
	view.halo_start()
	view.lower.text = "轻触，开始"
	next_chime = 8
	ds.track("breath-light","breathing_light",-20,0)

func touch_light():
	if step != "invitation" or game.is_paused: return
	ds.stop_track("breath-light",.3)
	sound.fade(sound.music,-80,2)
	note("choice","touch-light")
	super.touch_light()

func _handover(beat = 0):
	super._handover(beat)
	# Same-picture re-framing is a slow look toward the sea, then back to
	# the watch. Keep the authored crops while easing the visible movement.
	if beat == 1: shot("sea",6)
	elif beat == 4: shot("watch",6)

func _tick(delta: float):
	if not read_pending.is_empty():
		read_delay -= delta
		if read_delay <= 0:
			var target = read_pending
			read_pending = ""
			if target == step:
				sound.stop_speech()
				_advance_read_step()
	match step:
		"history_skip":
			for label in [view.main,view.choice_second,view.third,view.lower]+dv.glyphs: label.modulate.a = maxf(0,1-age/.3)
			view.blackness = 1
			if age >= .3:
				ds.light_wait()
				_invitation()
		"night_entry":
			view.blackness = 1-clampf(age/1.2,0,1)
			if once("first-night-line",1.0) and run.night == 1: sound.say("chen_night1_01")
			# Start the watch when the two-second scene reveal is complete.
			# The longer memory voice keeps its tail without holding the timer.
			if age >= 2: _night()
		"night_memory":
			view.blackness = 1
			view.main.text = WatchRules.story().NIGHT_OPENINGS[int(run.night)-1]
			view.set_text_size(view.main,20)
			view.main.add_theme_color_override("font_color",Color("d5b376"))
			view.main.modulate.a = .9*minf(clampf(age/.8,0,1),clampf((4.5-age)/1.2,0,1))
			if age >= 4.5: _night_reveal()
		"night": _night_tick(delta)
		"well_choice": view.blackness = .55*clampf(age/.8,0,1)
		"result": _result_tick()
		"sunrise":
			view.blackness = clampf(age/.6,0,1)
			if once("dawn-music",.4): ds.prepare_dawn_music(_will_lose_people())
			if age >= 1.2: _morning()
		"morning":
			var blend = clampf(age/WatchPresentation.SCENE_TRANSITION_SECONDS,0,1)
			if morning_from == "result": view.blackness = 1-blend
			elif morning_from == "sunrise": view.blackness = 1-blend
			if age >= WatchPresentation.SCENE_TRANSITION_SECONDS+3: _report()
		"report": _report_tick()
		"residents": _residents_tick()
		"streets": street_view.advance(delta)
		"stone": pass
		"departure":
			if once("steps",sound.duration("chen_morning1_leave")+.3): sound.departure()
			if age >= sound.duration("chen_morning1_leave")+8.3: _next_gate()
		"next_gate":
			view.main.modulate.a = clampf(age/3,0,1)
			view.lower.modulate.a = .5*clampf((age-3)/2,0,1)
			view.actions.visible = age >= WatchPresentation.SCENE_TRANSITION_SECONDS
		"threshold": _threshold_tick()
		"ending": _ending_tick()
		_: super._tick(delta)
	dv.next_button.visible = can_advance_read()
	dv.next_button.disabled = not read_pending.is_empty()
	if step == "invitation" and ds.tracks.has("breath-light"):
		var p = ds.tracks["breath-light"].p
		p.volume_db = lerpf(-25,-20,clampf((view.halo_scale-1)/.06,0,1))

func accept_watch():
	if step != "choice" or age < 9.5 or game.is_paused: return
	run = DirectorRules.create(seed_override)
	game.state = run
	alarm = false
	_enter("accept")
	view.blackness = .5
	view.text("守望，从今夜开始。")
	note("choice","accept-watch")
	if game.settings.refused_first: game.settings.refused_return_pending = true

func refuse_watch():
	if step != "choice" or age < 9.5 or game.is_paused: return
	game.settings.refused_first = true
	WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
	note("choice","refuse-watch")
	_end("refused")

func _intro():
	_enter_night()

func _enter_night():
	if run.is_empty() or run.night > 9: return
	game.state = run
	night_data = nights[str(run.night)].duplicate(true)
	if run.night == 9: _final_night_data()
	else: _add_grey_cues()
	night_elapsed = 0
	event_index = 0
	night_flags.clear()
	latest.clear()
	direction_light.clear()
	idle = 0
	drowsy = 0
	missed_cue = ""
	alarm = false
	rescue = false
	rescue_age = 0
	well_decided = false
	moon_until = -1
	moon_target = ""
	replay_notice_until = -1
	clue_caption_until = -1
	focus_direction = ""
	hover_direction = ""
	hover_age = 0
	lesson_pending = false
	explanation_pending = false
	cue_index = 0
	thought_lines.clear()
	vignette = .10 if run.night in [4,7] else .05
	_enter("night_memory")
	shot("watch",0)
	game.presentation.prepare_black()
	view.blackness = 1
	ds.memory_scene()
	if run.night <= 3 and resources.has("VO_NIGHT_%02d"%run.night):
		sound.say("VO_NIGHT_%02d"%run.night)
	night_start_checkpoint = run.duplicate(true)
	checkpoint("night-start")

func _night_reveal():
	_enter("night_entry")
	game.presentation.reveal_from_black(2)
	view.blackness = 1
	view.top_label.text = "第%s夜 · %s" % [NIGHT_WORDS[run.night-1],DirectorRules.NAMES[run.night-1]]
	view.top_label.modulate.a = .8
	ds.night_scene(run.night,night_data)
	var bell_gain = {7:-8,8:-12}.get(run.night,-10)
	if run.night != 9 or run.trust > 0: sound.effect("bell",bell_gain)
	if run.night == 1 and game.settings.refused_return_pending:
		game.settings.refused_return_pending = false
		WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
		if resources.has("chen_return_after_refusal"): sound.say("chen_return_after_refusal")

func _add_grey_cues():
	if run.night < 3 or run.night > 7: return
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(run.seed+"-grey-"+str(run.night))
	var pool = ["fog_whistle","reef_surge","scare_dog","loose_tile","drift_wood","iron_chain"]
	for i in range(2):
		var id = pool.pop_at(rng.randi_range(0,pool.size()-1))
		var direction = "town" if id in ["scare_dog","loose_tile"] else ("west" if id in ["drift_wood","iron_chain"] else "sea")
		night_data.cues.append({"at":12+i*28+rng.randf_range(0,4),"sound":id,"gain":-17 if id != "loose_tile" else -21,"direction":direction,"stayed":run.night==6 and i==1})
	for i in range(night_data.cues.size()): night_data.cues[i]["order"] = i
	night_data.cues.sort_custom(func(a,b): return a.at < b.at if a.at != b.at else a.order < b.order)
	for cue in night_data.cues: cue.erase("order")

func _return_line():
	view.lower.text = "陈伯：昨夜的话，就当我没说。灯还在。"

func _night():
	if ds.scene!="tower": ds.night_scene(run.night,night_data)
	step = "night"
	age = 0
	view.blackness = 0
	view.show_clock = not game.settings.pure_audio
	view.clock_total = night_data.duration
	view.remaining = night_data.duration
	view.drum_visible = true
	view.drum_enabled = run.night > 1 and run.night != 6
	drum_enabled = view.drum_enabled
	view.breathe(2)
	view.lower.text = ""
	for id in night_data.directions: dv.directions[id].show()
	if run.night == 2: dv.directions.town.show(); dv.directions.town.disabled = true
	if run.night == 7: dv.night_tint = Color(.94,.96,.96,.08)
	if run.night == 8: dv.night_tint = Color(.91,.93,.94,.12)
	game.presentation.motion_scale = .1 if run.night == 8 else 1.0
	if run.night == 9:
		dv.night_tint = Color("8b7340") if run.trust >= 70 and DirectorRules.alive(run).size() == 20 else (Color("7a3a20") if run.trust >= 40 else Color("6b2020"))
		dv.night_tint.a = .08 if run.trust >= 70 else (.10 if run.trust >= 40 else .12)
		if run.trust == 0: dv.night_tint = Color(.35,.06,.06,.18)
	if run.quiet_streak >= 2: think(["你开始分得清，安静和死寂。","这是好事。"],"quiet-streak")
	note("night-start",run.variant6 if run.night == 6 else "")

func _final_night_data():
	var living = DirectorRules.alive(run).size()
	var broken = living < 10 or run.trust < 30
	var together = not broken and run.trust >= 60 and living >= 16
	night_data.cues = []
	var script: Array
	if broken:
		script = [[5,"town","wind_door",-20],[20,"sea","muffled_boom",-18],[38,"west","footsteps_shore",-12]]
		night_data["final_script"] = "broken"
	elif together:
		script = [[6,"town","whisper_group",-15],[18,"west","harbor_rope",-14],[32,"sea","oar_group",-10],[48,"east","weapons_distant",-12]]
		night_data["final_script"] = "together"
	else:
		# Includes 55–59 trust and 60+ trust with 10–15 survivors, absent in the spec table.
		script = [[8,"town","dog_frantic",-14],[22,"east","oar_single",-14],[40,"sea","seabird_flock",-15]]
		night_data["final_script"] = "fearful"
	for row in script:
		night_data.cues.append({"at":row[0],"direction":row[1],"sound":row[2],"gain":row[3]})
	if together and run.stone_progress >= 2 and not run.stone_closed and DirectorBlackboard.living(run,"stone"):
		night_data.cues.append({"at":55,"direction":"town","sound":"oar_tap","gain":-23,"thought":"楼梯口有一串急促的脚步声停住了。他在等你放下鼓槌。"})
		night_data.final_script = "stone"
	night_data.sea = -16 if run.trust == 0 else (-14 if broken else -12)

func _night_tick(delta: float):
	idle += delta
	hover_age = hover_age+delta if not hover_direction.is_empty() else 0
	if run.night > 1 and not rescue and game.settings.doze:
		drowsy = clampf((idle-15)/8,0,1)
		dv.drowsiness = drowsy
		ds.drowsy_filter.cutoff_hz = lerpf(20000,650,drowsy)
		if idle >= 12 and not night_flags.has("idle-text"):
			night_flags["idle-text"] = true
			think(["什么都没有发生。","这也是守望的一种。"] if run.night == 8 else ["太无聊了是吧。","大部分的夜晚，都是这样的。","可是你不知道，今夜是哪一种。"],"idle")
	else:
		drowsy = 0
		dv.drowsiness = 0
		ds.drowsy_filter.cutoff_hz = 20000
	if explanation_pending and age >= explanation_at and not night_flags.has("explained-%d"%cue_index):
		night_flags["explained-%d"%cue_index] = true
		sound.say(explanation_voice)
	if explanation_pending and night_flags.has("explained-%d"%cue_index) and sound.speaking.is_empty(): explanation_pending = false
	var hold = run.night == 1 and (lesson_pending or explanation_pending or not sound.speaking.is_empty())
	if not hold: night_elapsed = minf(night_data.duration,night_elapsed+delta)
	while event_index < night_data.cues.size() and night_data.cues[event_index].at <= night_elapsed+.00001:
		var event = night_data.cues[event_index]
		event_index += 1
		_event(event)
		if step != "night": return
	for id in direction_light: direction_light[id] = maxf(0,direction_light[id]-delta*.13)
	if rescue:
		rescue_age += delta
		_rescue_tick()
	view.remaining = maxf(0,night_data.duration-night_elapsed)
	if view.remaining <= (15 if run.night in [1,8] else 20) and not rescue:
		if not night_flags.has("decision"):
			night_flags["decision"] = true
			sound.start_heart()
			view.breathe(1)
			if run.night == 1: view.lower.text = "敲鼓　　　等天亮"
		var window = 15 if run.night in [1,8] else 20
		var ratio = clampf((window-view.remaining)/window,0,1)
		sound.heartbeat.volume_db = lerpf(-22 if run.night == 8 else -20,-12 if run.night == 8 else (-6 if run.night == 7 else -10),ratio)
		if run.night in [4,7]: vignette = .10+.05*ratio
	if run.night == 1 and view.remaining < 10: view.lower.text = ""
	if run.night == 2 and night_elapsed >= 60: direction_light.west = maxf(0,(70-night_elapsed)/10)
	_update_moon_controls()
	_update_listen_controls()
	if replay_notice_until >= 0 and age >= replay_notice_until:
		view.lower.text = ""
		replay_notice_until = -1
	if moon_until >= 0:
		dv.moon_glow = sin(PI*clampf((moon_until-night_elapsed)/3,0,1))
		if night_elapsed >= moon_until:
			moon_until = -1
			dv.moon_glow = 0
			ds.focus_clues(focus_direction)
			think(["月光移开了。剩下的，靠耳朵。"],"moon-end")
	_update_thought(delta)
	if view.remaining <= 3 and not night_flags.has("dawn-foley"):
		night_flags["dawn-foley"] = true
		ds.dawn_foley()
	if night_elapsed >= night_data.duration and not hold: _quiet_dawn()

func _event(event: Dictionary):
	if event.get("variant",run.variant6) != run.variant6: return
	if event.get("stayed",false) and rescue: return
	var action = event.get("action","")
	var channel = event.get("channel","")
	if action == "well-choice":
		if not well_decided: _well_choice()
		return
	if action == "heart": sound.start_heart(); return
	if action == "stop": ds.stop_track(channel,.5); return
	if action == "fade":
		if ds.tracks.has(channel): sound.fade(ds.tracks[channel].p,event.to,event.seconds)
		return
	var direction = event.get("direction","")
	if not direction.is_empty(): direction_light[direction] = 1.0
	if action == "light": return
	var id = event.get("sound","")
	if id.is_empty(): return
	var missed = drowsy >= .999 and missed_cue.is_empty() and not direction.is_empty()
	if missed: missed_cue = id; note("missed",id)
	if not direction.is_empty(): latest[direction] = event.merged({"missed":missed})
	if missed: return
	if not channel.is_empty(): ds.track(channel,id,event.gain,event.get("gap",0),direction)
	else:
		var p = ds.directional_effect(id,event.gain,direction) if not direction.is_empty() else sound.effect(id,event.gain,true)
		if is_instance_valid(p) and event.has("tail_gain"): sound.fade(p,event.tail_gain,sound.duration(id))
		if is_instance_valid(p) and event.has("seconds"): sound.fade(p,-80,event.seconds)
	if event.get("duck",false): sound.tower_levels(night_data.sea-6,night_data.wind,.7)
	_describe_cue(id,direction)
	if event.has("thought"): think([event.thought],"stone-approach")
	if event.has("lesson"):
		cue_index = event.lesson
		latest_cue = id
		latest_level = event.gain
		lesson_pending = true
		if cue_index < 4: view.choices([["再听一遍",replay],["我听清了",acknowledge]])
		else:
			view.choices([["我听到了",acknowledge]])
			view.drum_enabled = false
			sound.hush(4)
	note("cue",id)

func _describe_cue(id: String, direction: String):
	if direction.is_empty(): return
	var voice = spec.voices.get(id,"")
	if clue_caption_voice and sound.clock < clue_caption_until and voice.is_empty(): return
	var text = voice if not voice.is_empty() else SOUND_WORDS.get(id,"")
	if text.is_empty(): return
	clue_caption_voice = not voice.is_empty()
	clue_caption = "［%s］%s"%[LABELS[direction].substr(2),text]
	clue_caption_until = sound.clock+maxf(2.5,sound.duration(id))

func advance(delta: float):
	super.advance(delta)
	if not load_done: return
	if step=="night_memory": view.caption.hide()
	if sound.text.is_empty() and sound.clock < clue_caption_until and step in ["night","well_choice"] and game.settings.subtitles and not game.settings.pure_audio:
		if clue_caption_voice or game.settings.sound_captions:
			view.caption.text = clue_caption
			view.caption.show()

func acknowledge():
	if step != "night": super.acknowledge(); return
	if game.is_paused or not lesson_pending: return
	acknowledgment_count += 1
	lesson_pending = false
	explanation_pending = true
	view.actions.hide()
	explanation_voice = ["","chen_night1_02","chen_night1_03","chen_night1_04","chen_night1_05"][cue_index]
	explanation_at = age+(5 if cue_index == 3 else (4 if cue_index == 4 else 0))
	if cue_index == 4: drum_enabled = true; view.drum_enabled = true
	note("choice","heard-%d"%cue_index)
	activity()

func replay():
	if step != "night": super.replay(); return
	if game.is_paused or cue_index >= 4: return
	if run.night == 1 and lesson_pending:
		ds.replay_cue({"sound":latest_cue},"sea",latest_level)
		replay_count += 1
		note("choice","replay-"+latest_cue)
		activity()

func focus_at(direction: String):
	if step != "night" or game.is_paused or (not direction.is_empty() and direction not in night_data.directions) or rescue: return
	activity()
	if direction == focus_direction: direction = ""
	if focus_direction != direction:
		direction_changes.append(age)
		direction_changes = direction_changes.filter(func(t): return age-t <= 3)
		if direction_changes.size() >= 5 and not night_flags.has("restless"):
			night_flags.restless = true
			think(["风没变。海没变。","稳住。"],"restless")
	focus_direction = direction
	moon_target = direction
	_update_moon_controls()
	ds.focus_clues(direction)
	if direction == "sea": sound.focus_sea(1)
	else:
		sound.tower_levels(night_data.sea if direction.is_empty() else night_data.sea-3,night_data.wind,.5)
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("OpeningSea"),0,true)
	_update_listen_controls()

func _update_listen_controls():
	var active = step == "night" and run.night > 1 and not rescue
	dv.replay_button.visible = active
	dv.neutral_button.visible = active
	dv.neutral_button.disabled = focus_direction.is_empty()
	dv.replay_button.disabled = not latest.has(focus_direction) or latest[focus_direction].get("ephemeral",false) or latest[focus_direction].get("missed",false)
	dv.replay_button.tooltip_text = "选择方向后，回听该方向最近的声音"

func replay_focused():
	if step != "night" or game.is_paused or rescue or not latest.has(focus_direction): return
	var cue = latest[focus_direction]
	if cue.get("ephemeral",false) or cue.get("missed",false): return
	activity()
	ds.replay_cue(cue,focus_direction,cue.gain+2)
	view.lower.text = "回听 · "+LABELS[focus_direction].substr(2)
	replay_notice_until = age+maxf(2,sound.duration(cue.sound))
	note("choice","relisten-"+cue.sound)

func focus_sea():
	focus_at("sea")

func _update_moon_controls():
	var available = step == "night" and run.night >= 3 and not rescue
	dv.moon_button.visible = available
	dv.tally.text = ""
	if not available: return
	# A hover can nominate a target, but leaving it to press the moon cannot
	# erase that target. Keyboard/touch focus nominates the same stable field.
	if hover_age >= 3 and latest.has(hover_direction):
		moon_target = hover_direction
	var free = run.night == 3 and not run.moon_lesson
	var has_cue = latest.has(moon_target) and not latest[moon_target].get("missed",false)
	dv.moon_button.disabled = not has_cue or (run.moon_left <= 0 and not free)
	dv.moon_button.text = "☾ 借光  Q"
	dv.moon_button.tooltip_text = "先选择有声音的方向" if not has_cue else "借光听"+LABELS[moon_target].substr(2)
	dv.tally.text = "月光 · 教学免费 / 余%d次"%run.moon_left if free else "月光 · 余%d次"%run.moon_left

func borrow_moon():
	if step != "night" or game.is_paused or rescue or run.night < 3: return
	var direction = moon_target
	if not latest.has(direction) or latest[direction].get("missed",false): return
	var free = run.night == 3 and not run.moon_lesson
	if free: run.moon_lesson = true
	elif run.moon_left > 0: run.moon_left -= 1
	else: return
	activity()
	_update_moon_controls()
	hover_age = 0
	moon_until = night_elapsed+3
	ds.focus_clues(direction)
	var cue = latest[direction]
	sound.hush(3)
	ds.replay_cue(cue,direction,-6)
	note("choice","moon-free" if free else "moon-%d-left"%run.moon_left)

func activity():
	if drowsy > .05 and step == "night":
		sound.effect("sharp_inhale",-12)
		think(["别睡着。"],"wake")
	drowsy = 0
	idle = 0
	dv.drowsiness = 0
	if is_instance_valid(ds.drowsy_filter): ds.drowsy_filter.cutoff_hz = 20000

func think(lines: Array, id: String):
	thought_lines = lines
	thought_age = 0
	thought_id = id

func _update_thought(delta: float):
	if thought_lines.is_empty(): return
	thought_age += delta
	var length = 2.0 if thought_id == "wake" else 7.0
	var index = int(thought_age/length)
	if index >= thought_lines.size(): dv.thought.text = ""; thought_lines.clear(); return
	var t = fmod(thought_age,length)
	dv.thought.text = thought_lines[index]
	dv.thought.modulate.a = minf(clampf(t/(.25 if length == 2 else 2),0,1),clampf((length-t)/(.4 if length == 2 else 2),0,1))*.7

func _well_choice():
	step = "well_choice"
	age = 0
	view.actions.hide()
	view.lower.text = ""
	view.text("井边传来最后一声呼救。")
	view.choices([["下鼓楼救人",func(): choose_well(true)],["守在鼓前",func(): choose_well(false)]])
	view.drum_enabled = false
	note("waiting","well-choice")

func choose_well(go: bool):
	if step != "well_choice" or game.is_paused: return
	well_decided = true
	rescue = go
	rescue_age = 0
	view.actions.hide()
	view.main.text = ""
	view.blackness = 1 if go else 0
	view.show_clock = not go
	view.drum_visible = not go
	view.drum_enabled = not go
	for id in dv.directions: dv.directions[id].visible = not go
	step = "night"
	age = 0
	activity()
	note("choice","rescue" if go else "stay-at-drum")

func _rescue_tick():
	view.blackness = 1
	view.drum_enabled = false
	var sequence = [[.5,"stairs_run",-8],[2.5,"rope_pull",-10],[5.5,"well_splash",-12],[7.5,"breath_relief",-12],[9.5,"elder_cough",-12]]
	for item in sequence:
		var key = "rescue-"+item[1]
		if rescue_age >= item[0] and not night_flags.has(key):
			night_flags[key] = true
			sound.effect(item[1],item[2])
	var lines = ["你跑下去了。","绳子。冷水。","她上来了。"]
	var index = mini(2,int(rescue_age/4))
	view.main.text = lines[index]
	view.main.modulate.a = clampf((rescue_age-index*4)/2,0,1)

func strike():
	if step != "night": super.strike(); return
	if game.is_paused or alarm or rescue or not view.drum_enabled: return
	if run.night == 6 and not well_decided: return
	alarm = true
	night_flags["hesitated"] = night_elapsed >= night_data.duration-5
	note("choice","strike-drum")
	view.ripple()
	ds.formal_strike()
	_enter("result")
	view.flash = 0 if game.settings.reduced_motion else 1
	view.drum_visible = false

func _result_tick():
	view.drum_visible = age < .4
	view.drum_enabled = false
	view.flash = 0 if game.settings.reduced_motion else maxf(0,1-age/.1)
	view.blackness = clampf((age-.15)/.65,0,1)
	if DirectorRules.threat(run)>0 and once("defense",.7):
		sound.effect("shout_defense",-14)
		sound.effect("weapons_close",-15)
	if once("dawn-foley",.4): ds.dawn_foley()
	if once("dawn-music",.8): ds.prepare_dawn_music(_will_lose_people())
	if age >= 1.6: _morning()

func _will_lose_people() -> bool:
	return not DirectorRules.resolve(run,alarm,rescue).report.lost.is_empty()

func _quiet_dawn():
	sound.fade(sound.heartbeat,-80,.3)
	ds.stop_tracks(2.8)
	_enter("sunrise")
	view.blackness = 0
	sound.tower_levels(-22,-24,2.8)

func _morning():
	if run.is_empty(): return
	morning_from = step
	var result = DirectorRules.resolve(run,alarm,rescue,missed_cue,{"hesitated":night_flags.get("hesitated",false)})
	run = result.state
	game.state = run
	outcome = result.report
	game.report = outcome
	DirectorBlackboard.update(run,outcome)
	generated_reactions.clear()
	_enter("morning")
	view.blackness = 1
	shot("morning",1.2)
	ds.stop_tracks(2.8)
	sound.stop_speech()
	sound.fade(sound.heartbeat,-80,.3)
	ds.morning_scene(_will_morning_lose())
	if not outcome.lost.is_empty(): dv.night_tint = Color(.165,.208,.251,.25)
	ledger_lines.clear()
	for person in outcome.lost: ledger_lines.append(person.name)
	morning_narrative = _resident_reactions()
	if morning_narrative.is_empty(): morning_narrative = [outcome.body]
	note("settlement",outcome)

func _will_morning_lose() -> bool:
	return not outcome.lost.is_empty()

func _report():
	_enter("report")
	view.ledger = true
	view.card.show()
	view.set_text_size(view.main,25)
	if outcome.night == 1: sound.say("chen_morning1_a" if alarm else "chen_morning1_b")
	var voice = ""
	if outcome.lost.any(func(person): return person.id == "granny"): voice = "VO_MORN_WELL_LOST"
	elif outcome.lost.size() >= 3: voice = "VO_MORN_TOTAL_BREACH"
	elif outcome.threat > 0 and outcome.alarm and DirectorBlackboard.living(run,"stone"): voice = "VO_MORN_STONE_SAVED"
	if not voice.is_empty() and voice not in run.spoken_vo and resources.has(voice):
		run.spoken_vo.append(voice)
		sound.say(voice)
	_report_tick()

func _report_tick():
	var text = str(morning_narrative[0])
	if not ledger_lines.is_empty(): text += "\n\n这夜失去的，是：\n"+"、".join(ledger_lines)
	if not missed_cue.is_empty(): text += "\n那阵声音来的时候，你睡着了。"
	view.text(text)
	var hold = maxf(5,float(text.length())/6)
	if age >= hold and sound.speaking.is_empty(): _residents()

func _residents():
	_enter("residents")
	view.ledger = true
	view.card.show()
	resident_lines = morning_narrative.slice(1)
	resident_index = 0
	resident_elapsed = 0
	resident_last_age = 0
	resident_waiting_voice = false
	var n = outcome.night
	if n == 4 and run.trust >= 40 and outcome.alarm: sound.say("chen_morning4")
	if n == 5:
		if run.false_streak >= 2: sound.say("chen_morning5_warn")
		elif run.trust >= 60: sound.say("chen_morning5_good")
	if n == 7 and run.trust >= 60 and outcome.alarm: sound.say("chen_morning7")
	if n == 8 and run.history[6].alarm: sound.say("chen_morning8_oil")
	if not sound.speaking.is_empty():
		resident_waiting_voice = true
		view.card.hide()
		view.main.text = ""

func _resident_reactions() -> Array:
	var reactions: Array = []
	var alive_ids = DirectorRules.alive(run).map(func(person): return person.id)
	var story = WatchRules.story()
	var lost_ids = outcome.lost.map(func(person): return person.id)
	if "granny" in lost_ids: reactions.append(story.MORNING_SPECIALS.granny_lost.text)
	if "lin-cheng" in lost_ids and "lin" in alive_ids: reactions.append(story.MORNING_SPECIALS.lin_cheng_lost.text)
	if outcome.night == 3 and "granny" in alive_ids: reactions.append(story.MORNING_SPECIALS.night3_granny.text)
	var category = "breach" if not outcome.lost.is_empty() else ("defended" if outcome.threat>0 else ("false-alarm" if alarm else "quiet"))
	var seen = run.get("morning_seen",[])
	var available = story.MORNING_POOLS[category].filter(func(item): return item.id not in seen and (item.get("actor","").is_empty() or item.actor in alive_ids))
	available = available.filter(func(item): return not (item.id=="chen-warning" and run.false_streak<2) and not (item.id=="unclaimed-bowl" and "granny" in alive_ids))
	if not available.is_empty():
		var rng = RandomNumberGenerator.new()
		rng.seed = hash(run.seed+"-morning-"+str(outcome.night))
		var picked = available[rng.randi_range(0,available.size()-1)]
		reactions.append(picked.text)
		seen.append(picked.id)
	run.morning_seen = seen
	return reactions

func _residents_tick():
	var delta = maxf(0,age-resident_last_age)
	resident_last_age = age
	if not sound.speaking.is_empty(): return
	if resident_waiting_voice:
		resident_waiting_voice = false
		resident_elapsed = 0
		delta = 0
	view.card.show()
	if resident_index >= resident_lines.size():
		_streets()
		return
	resident_elapsed += delta
	var hold = maxf(4,float(resident_lines[resident_index].length())/6)
	view.text(resident_lines[resident_index])
	view.main.modulate.a = minf(clampf(resident_elapsed/.6,0,1),clampf((hold-resident_elapsed)/.5,0,1))
	if resident_elapsed >= hold:
		resident_index += 1
		resident_elapsed = 0

func _streets():
	_enter("streets")
	view.main.text = ""
	view.card.hide()
	game.presentation.hide()
	street_view.open(run,outcome)

func _after_streets():
	street_view.close()
	game.presentation.show()
	if outcome.night in [1,5,8] and not run.stone_closed and (outcome.night==1 or (outcome.night==5 and run.stone_progress==1) or (outcome.night==8 and run.stone_progress==2)):
		if DirectorBlackboard.living(run,"stone"): _stone(); return
	_after_morning()

func _stone():
	_enter("stone")
	view.ledger = true
	view.card.show()
	var items: Array
	match outcome.night:
		1:
			view.text("一个少年躲在鼓楼柱后，手指在衣角上敲着什么。\n你回头，他急忙把手藏到背后。")
			items = [["让他敲一下鼓沿",func(): stone_choice("teach")],["让他先回家睡觉",func(): stone_choice("close")]]
		5:
			view.text("石头：我见过的上一个更夫，他最后疯了。\n你怕吗？")
			items = [["陪他听一阵海，再慢慢敲",func(): stone_choice("teach")],["告诉他这不是孩子的事",func(): stone_choice("close")]]
		_:
			view.text("石头：如果有一天，你守不动了，\n你会把鼓传给谁？")
			items = [["把整段更鼓教给他",func(): stone_choice("teach")],["说自己还守得动",func(): stone_choice("close")]]
	view.choices(items)
	for b in view.actions.get_children(): b.add_theme_color_override("font_color",Color("d9c7a3"))

func stone_choice(id: String):
	if step != "stone" or game.is_paused: return
	if id == "teach":
		run.stone_progress += 1
		run.stone_complete = run.stone_progress == 3
	else: run.stone_closed = true
	note("choice","stone-"+id)
	_after_morning()

func _after_morning():
	if outcome.night == 1: _departure()
	elif outcome.night == 8: _threshold()
	elif outcome.night == 9: _end(DirectorRules.ending(run))
	else: _next_gate()

func _next_gate():
	_enter("next_gate")
	shot("morning",1.2)
	view.blackness = .22
	view.text("第%s夜 · %s"%[NIGHT_WORDS[run.night-1],DirectorRules.NAMES[run.night-1]],"今夜起，只有你。" if run.night == 2 else "")
	view.choices([["入　夜",_enter_night]])
	view.actions.hide()
	checkpoint("gate")

func _threshold():
	_enter("threshold")
	view.blackness = .65
	sound.tower_levels(-18,-24,1.2)
	checkpoint("threshold")

func _threshold_tick():
	var lines = ["八夜了。","你的手在鼓槌上生了茧，耳中的海声换了八种。","有人信你，有人不再信。","最后一夜。","你是否愿意，忍受这最后的煎熬，守望这个镇子？"]
	var idx = mini(4,int(age/5))
	view.text(lines[idx])
	var t = age-idx*5
	view.main.modulate.a = minf(clampf(t/2,0,1),clampf((5-t)/1,0,1)) if idx < 4 else clampf(t/2,0,1)
	view.set_text_size(view.main,36 if idx == 3 else 30)
	if age >= 25 and not buttons_shown:
		buttons_shown = true
		view.choices([["我 守 。",_enter_night],["我 放 手 。",abandon]])

func abandon():
	if step != "threshold" or not buttons_shown or game.is_paused: return
	sound.effect("drum_trial",-18)
	note("choice","let-go")
	_end("abandoned")

func _end(id: String):
	ending_id = id
	if not run.is_empty():
		run.finished = true
		run.ending = id
	WatchStore.collect(id)
	_enter("ending")
	game.presentation.show()
	shot("morning" if id in ["legacy","hearth"] else "watch",1.2)
	view.blackness = .55
	sound.stop_speech()
	sound.fade(sound.heartbeat,-80,.3)
	ds.stop_tracks(2.8)
	sound.tower_levels(-24,-80,2.8)
	if id == "legacy": ds.music_track("music_ending_legacy",-18,2)
	else: sound.fade(sound.music,-80,2.8)
	view.main.text = DirectorRules.ENDINGS[id]
	view.choice_second.text = ""
	ending_done = false
	ending_stage = "title"
	var short_stories = {
		"refused":["你没有接更。","海会照常涨落。镇子会照常过日子。","鼓楼上的灯，是陈伯自己点的。"],
		"abandoned":["你把鼓槌轻轻放下。","八夜，你都守过。\n最后一夜，你放了手。","灯还亮着。海声还在。"]}
	if id in short_stories:
		ending_story_pages = short_stories[id].duplicate()
	else:
		var canonical_id = "lights" if id == "hearth" else id
		ending_story_pages = WatchRules.story().ENDINGS[canonical_id].paragraphs.duplicate()
		if id == "legacy": ending_story_pages.append("陈伯：这孩子，比你当年稳。")
	ending_pages = ending_story_pages.duplicate()
	if id not in ["refused","abandoned"]: ending_pages.append_array(HISTORY_PAGES)
	note("ending",id)
	if id != "refused":
		for path in [SAVE_FILE,SAVE_FILE+".bak",SAVE_FILE+".tmp"]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)

func _ending_tick():
	var story_end = 3+ending_story_pages.size()*8
	var short_route = ending_id in ["refused","abandoned"]
	var history_start = story_end+(1.2 if short_route else 3.0)
	var staff_start = history_start+(0 if short_route else HISTORY_PAGES.size()*8)
	view.choice_second.text = ""
	view.third.text = ""
	view.lower.text = ""
	view.main.text = ""
	if age < 3:
		ending_stage = "title"
		view.main.text = DirectorRules.ENDINGS[ending_id]
		view.main.modulate.a = minf(clampf(age/1.2,0,1),clampf((3-age)/.8,0,1))
	elif age < story_end:
		ending_stage = "story"
		var page = int((age-3)/8)
		view.third.text = ending_story_pages[page]
		var t = fmod(age-3,8)
		view.third.modulate.a = minf(clampf(t/1.2,0,1),clampf((8-t)/1,0,1))
		if ending_id == "legacy" and view.third.text.begins_with("陈伯：") and once("chen-legacy",0): sound.say("chen_ending_legacy")
	elif age < history_start:
		ending_stage = "blackout"
		view.blackness = 1
		game.presentation.hide()
		if once("quiet-tail",0):
			sound.fade_out(.3)
	elif not short_route and age < staff_start:
		ending_stage = "history"
		view.blackness = 1
		game.presentation.hide()
		var page = int((age-history_start)/8)
		view.third.text = HISTORY_PAGES[page]
		var t = fmod(age-history_start,8)
		view.third.modulate.a = minf(clampf(t/1.5,0,1),clampf((8-t)/1,0,1))
	else:
		ending_stage = "staff"
		view.blackness = 1
		game.presentation.hide()
		view.third.text = "《更》\n\n望秦社\n叙事 · 声音 · 程序 · 美术\n\nGodot Engine"
		view.third.modulate.a = clampf((age-staff_start)/1.2,0,1)
		if age >= staff_start+5 and not ending_done:
			ending_done = true
			view.choices([["回到题名",title],["制作与许可",game._show_credits]])
			note("ending-complete",ending_id)
	if age < story_end:
		var last_page_fade = clampf((age-(story_end-1.2))/1.2,0,1)
		view.blackness = lerpf(.55,1.0,last_page_fade)*clampf(age/1.2,0,1)

func checkpoint(reason = ""):
	if run.is_empty() or run.finished or reason not in ["night-start","gate","threshold"]: return
	var checkpoint_run = night_start_checkpoint if reason == "night-start" else run
	var record = {"format":"geng-director","version":7,"state":checkpoint_run.duplicate(true),"gate":"threshold" if reason == "threshold" else "night"}
	if not valid_record(record): return
	game.save_ok = WatchStore.atomic_json(SAVE_FILE,record)
	if game.save_ok: save_count += 1
	else: game._notify(WatchStore.last_error)

func load_director_save() -> Dictionary:
	for path in [SAVE_FILE,SAVE_FILE+".bak"]:
		var record = WatchStore.read_json(path)
		if valid_record(record):
			record.state = DirectorRules.normalize(record.state)
			return record
	return {}

static func valid_record(record) -> bool:
	if not record is Dictionary or record.get("format") != "geng-director" or record.get("version") != 7: return false
	if record.get("gate") not in ["threshold","night"] or not DirectorRules.valid(record.get("state")): return false
	var state = record.state
	if state.finished or state.night > 9 or not state.ending.is_empty() or (record.gate == "threshold" and state.night != 9): return false
	var canonical = WatchRules.story().RESIDENTS
	if state.stone_complete and (state.stone_progress!=3 or state.stone_closed or not DirectorBlackboard.living(state,"stone")): return false
	if not state.stone_closed and DirectorBlackboard.living(state,"stone"):
		var minimum = 3 if state.night>=9 else (2 if state.night>=6 else (1 if state.night>=2 else 0))
		if state.stone_progress<minimum: return false
	var expected = canonical.map(func(person): return person.id)
	for person in state.residents:
		if person.id not in expected or not person.get("role") is String or not person.get("street") is String: return false
		var original = canonical.filter(func(entry): return entry.id == person.id)[0]
		if person.name != original.name or person.role != original.role or person.street != original.street: return false
		if not DirectorRules.whole_number(person.get("lostOn"),0,9): return false
		if person.alive and person.lostOn != 0: return false
	var previous_trust = 70
	var lost_ids: Array = []
	for i in range(state.history.size()):
		var report = state.history[i]
		if not report is Dictionary or report.get("night") != i+1: return false
		for field in ["title","body","missed"]:
			if not report.get(field) is String or report[field].length() > 3000: return false
		for field in ["alarm","rescue"]:
			if not report.get(field) is bool: return false
		if report.has("hesitated") and not report.hesitated is bool: return false
		for field in ["trust_before","trust_after"]:
			if not DirectorRules.whole_number(report.get(field),0,100): return false
		if not DirectorRules.whole_number(report.get("delta"),-100,100) or report.delta != report.trust_after-report.trust_before: return false
		if report.trust_before != previous_trust: return false
		previous_trust = report.trust_after
		if not DirectorRules.whole_number(report.get("alive"),0,20) or not DirectorRules.whole_number(report.get("threat"),0,3): return false
		if not report.get("lost") is Array: return false
		for person in report.lost:
			if not person is Dictionary or person.get("id") not in expected or not person.get("name") is String or person.id in lost_ids: return false
			var actual = state.residents.filter(func(entry): return entry.id == person.id)[0]
			if actual.alive or actual.lostOn != report.night or actual.name != person.name: return false
			lost_ids.append(person.id)
		if report.alive != 20-lost_ids.size(): return false
	if state.trust != previous_trust: return false
	for person in state.residents:
		if not person.alive and person.id not in lost_ids: return false
	return true

func export_record() -> Dictionary:
	# Every pre-choice morning exports the committed start checkpoint, never a
	# next-night state that could bypass an inheritance choice or street visit.
	if run.is_empty() or run.finished: return load_director_save()
	var state = run if step == "threshold" else night_start_checkpoint
	if state.is_empty(): return load_director_save()
	var record = {"format":"geng-director","version":7,"state":state.duplicate(true),"gate":"threshold" if step=="threshold" else "night"}
	return record if valid_record(record) else {}

func import_record(record) -> bool:
	if not valid_record(record): return false
	var normalized = record.duplicate(true)
	normalized.state = DirectorRules.normalize(record.state)
	if not WatchStore.atomic_json(SAVE_FILE,normalized): return false
	game._close_modal()
	_resume(normalized)
	return true

func continue_saved():
	var saved = load_director_save()
	if saved.is_empty(): return
	run = saved.state
	game.state = run
	if saved.gate == "threshold": _threshold()
	else: _enter_night()

func _resume(saved: Dictionary):
	if valid_record(saved):
		run = DirectorRules.normalize(saved.state)
		game.state = run
		if saved.gate == "threshold": _threshold()
		else: _enter_night()
	else: title()

func input_event(event: InputEvent) -> bool:
	if closing or game.is_paused: return false
	if step == "night":
		if event is InputEventMouseMotion or event is InputEventScreenDrag:
			activity()
		if (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed(): activity()
	if event is InputEventKey and event.pressed and not event.echo:
		var key = event.physical_keycode
		if key == KEY_M:
			game.settings.mute = not game.settings.mute
			game._apply_settings()
			game._notify("声音已关闭；按 M 恢复。" if game.settings.mute else "声音已恢复。")
			return true
		if key == KEY_SPACE and step == "streets": street_view.advance_text(); return true
		if key == KEY_J: show_journal(); return true
		if key == KEY_L: game._show_roster(); return true
		if key == KEY_SPACE and step == "handover" and stage == 3 and flags.has("scene_ready"):
			strike()
			return true
		if key == KEY_SPACE and step == "ending":
			if ending_done: title()
			else: advance_read()
			return true
		if key == KEY_SPACE and can_advance_read(): advance_read(); return true
		if key == KEY_SPACE and step == "night": strike(); return true
		if step == "night":
			if key == KEY_Q: borrow_moon(); return true
			if key == KEY_R: replay_focused(); return true
			if key == KEY_0: focus_at(""); return true
			var keys = {KEY_A:"west",KEY_W:"sea",KEY_D:"east",KEY_S:"town",KEY_1:"west",KEY_2:"sea",KEY_3:"east",KEY_4:"town"}
			if keys.has(key): focus_at(keys[key]); return true
	return super.input_event(event)

func apply_accessibility():
	if is_instance_valid(view):
		view.show_clock = step == "night" and not rescue and not game.settings.pure_audio
		view.layout()
		view.apply_text_scale()
		game.presentation.apply_quality()
		if is_instance_valid(street_view): street_view.apply_accessibility()

func skip():
	if can_advance_read(): advance_read()
	elif step in ["history","handover"]: super.skip()

func can_advance_read() -> bool:
	if game.is_paused: return false
	if step == "ending": return ending_stage != "blackout"
	if step == "handover": return stage == 4
	if step == "choice": return age < 9.5
	if step == "threshold": return not buttons_shown
	return step in ["accept","night_entry","sunrise","morning","report","residents","departure","next_gate","ending","result"]

func advance_read():
	if not can_advance_read() or not read_pending.is_empty(): return
	read_pending = step
	read_delay = maxf(.3,WatchPresentation.SCENE_TRANSITION_SECONDS-age if step=="morning" else .3)
	if step in ["result","sunrise"]:
		ds.dawn_foley()
		ds.prepare_dawn_music(_will_lose_people())
		read_delay = .8
	sound.fade(sound.speech,-80,.3)
	note("choice","advance-"+step)

func _advance_read_step():
	match step:
		"handover": _choice()
		"choice": age = 9.5
		"accept": _enter_night()
		"night_entry": _night()
		"sunrise": _morning()
		"result": _morning()
		"morning": _report()
		"report": _residents()
		"residents":
			if resident_waiting_voice:
				resident_waiting_voice = false
				resident_elapsed = 0
			else:
				resident_index += 1
				resident_elapsed = 0
		"departure": _next_gate()
		"next_gate": _enter_night()
		"threshold": age = minf(25,(floorf(age/5)+1)*5)
		"ending":
			if ending_done: title(); return
			var story_end = 3+ending_story_pages.size()*8
			var short_route = ending_id in ["refused","abandoned"]
			var history_start = story_end+(1.2 if short_route else 3.0)
			match ending_stage:
				"title": age = 3
				"story": age = minf(story_end,3+(floorf((age-3)/8)+1)*8)
				"history": age = history_start+(floorf((age-history_start)/8)+1)*8
				"staff": age = history_start+(0 if short_route else HISTORY_PAGES.size()*8)+5
				_: pass

func close():
	if is_instance_valid(street_view): street_view.close()
	super.close()
