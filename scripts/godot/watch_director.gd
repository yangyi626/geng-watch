class_name WatchDirector
extends WatchOpening
## Nine authored watches with outcome-aware mornings and a separate resident world.

const SAVE_FILE = "user://watch-director-v7.json"
const LABELS = {"west":"◀ 西埠","sea":"▲ 海面","east":"▶ 东礁","town":"▼ 城里"}
const NIGHT_WORDS = ["一","二","三","四","五","六","七","八","九"]
const IDLE_THOUGHTS = [["陈伯的鼓槌还带着他掌心的温度。"],["潮声退了半寸。"],["灯芯结了一粒花。"],["更远处，风擦过礁石。手心有些凉。"],["更香烧过去一寸。"],["风停了一阵，又起来。"],["浪头越过礁沿，水声又近了一些。"],["什么都没有发生。"],["灯还在。你把掌心贴了一下鼓槌。"]]
const SOUND_WORDS = {
	"hull_scrape_wood":"木船底轻擦石桩","cough_stifled":"一声压住的轻咳","pebble_slip":"碎石滚落入水","shutter_latch":"木窗轻合落闩",
	"oar_single":"湿木划水 · 慢而匀","oar_distant":"远处湿木划水","oar_tap":"远处另一道木声","oar_group":"几道橹声相叠 · 急而密",
	"baby_cry":"断续婴啼","hush_voice":"有人低声哄着","dog_calm":"几声犬吠，停了一阵","dog_frantic":"急促连续的犬吠",
	"night_heron":"一声夜鸟","seabird_flock":"几声参差的海鸟","footsteps_gravel":"砂石脚步","footsteps_running":"急促的脚步",
	"footsteps_shore":"岸边的脚步","weapons_close":"近处金属碰擦","weapons_distant":"远处金属碰擦","well_splash":"井边水声",
	"harbor_rope":"缆绳低响","harbor_water":"水拍木船","harbor_plank":"木板轻响","man_cough":"一声轻咳",
	"woman_lure":"远处有人哭泣","whisper_group":"几个人的低语","door_open":"门轴轻响","water_drip":"稀疏水滴",
	"ocean_irregular":"浪声里有不齐的拍点","muffled_boom":"闷沉的一声响"
}
var run: Dictionary = {}
var dv: DirectorView
var ds: DirectorAudio
var nights: Dictionary
var night_data: Dictionary
var night_elapsed = 0.0
var end_watch_at = 0.0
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
var resident_voice_gap = -1.0
var ending_id = ""
var ending_pages: Array = []
var ending_done = false
var journal: Array = []
var seed_override = "" # Reproducible new-game seed, never a forced outcome.
var presentation_ready = false
var night_start_checkpoint = {}
var direction_changes: Array = []
var generated_reactions: Array = []
var morning_from = ""
var night_entry_line = ""
var night_entry_age = 0.0
var resident_client: ResidentClient
var street_view: ResidentStreetView
var town_view: ResidentTownView
var morning_street_done = false
var morning_video_active = false
var morning_video_skip = -1.0
var morning_voice_queue: Array = []
var stone_voice_gap = -1.0
var stone_extra = ""
var stone_extra_at = -1.0
var stone_response_ready = 0.0
var stone_response_duration = 0.0
var stone_response_beats: Array = []
var stone_response_teaching = false
var morning_video_ending = false
var chen_notice_at = -10.0
var chen_notice_until = -1.0
var chen_stop_at = -10.0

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
	resident_client = ResidentClient.new()
	add_child(resident_client)
	resident_client.answered.connect(func(response):
		if response.has("stone_speech") and step=="stone" and response.get("night")==outcome.night and response.get("run_id")==ResidentState.identity(run):
			# The fixed voiced question owns this beat. A generated question
			# would repeat or change its meaning; only a non-question supplement
			# may follow once the authored line and its reading interval finish.
			var extra = str(response.stone_speech).strip_edges()
			if not extra.contains("？") and not extra.contains("?") and not extra.contains("吗") and not extra.contains("谁"):
				stone_extra=extra)
	ds = DirectorAudio.new()
	sound = ds
	add_child(sound)
	dv = DirectorView.new()
	view = dv
	add_child(view)
	view.setup(self)
	street_view = ResidentStreetView.new()
	add_child(street_view)
	street_view.setup(self,resident_client)
	town_view=ResidentTownView.new()
	add_child(town_view)
	town_view.setup(self,resident_client)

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
	if is_instance_valid(street_view) and id!="street": street_view.cancel_transition();street_view.stop_labor();street_view.hide()
	if is_instance_valid(town_view) and id!="town":town_view.cancel_transition();town_view.hide()
	if is_instance_valid(view) and is_instance_valid(view.movie):
		view.movie.stop();view.movie.hide();morning_video_active=false;morning_video_skip=-1;morning_video_ending=false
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
	if is_instance_valid(resident_client):resident_client.shutdown()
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
	game._button(game.overlay_body,"街坊  L",show_people)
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
		game._text(game.overlay_body,"信任 %d → %d（%+d）"%[report.trust_before,report.trust_after,report.delta],19,game.MUTED)
		for person in report.lost: game._text(game.overlay_body,"失去："+person.name,20)

func show_people():
	if step in ["street","town"]:show_town();return
	if not run.is_empty():
		if ResidentState.signature(resident_client.game_run.get("history",[]))!=ResidentState.signature(run.history) or resident_client.world.is_empty():resident_client.setup(run)
		street_view.show_diary()
	else:game._show_roster()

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
	game._button(game.overlay_body,"导入存档备份",game._import_panel)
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
			view.blackness = .3*(1-clampf(age/1.2,0,1))
			view.lower.text = night_entry_line
			var entry_duration = maxf(5.5,_reading_duration(night_entry_line))
			if sound.speaking.is_empty():night_entry_age+=delta
			view.lower.modulate.a = minf(clampf(night_entry_age,0,1),clampf(entry_duration-night_entry_age,0,1))
			if not sound.speaking.is_empty():view.lower.modulate.a=0
			if once("first-night-line",1.0) and run.night == 1: sound.say("chen_night1_01")
			if age >= 7 and night_entry_age>=entry_duration and sound.speaking.is_empty(): _night()
		"night": _night_tick(delta)
		"well_choice": view.blackness = .55*clampf(age/.8,0,1)
		"result": _result_tick()
		"sunrise":
			if rescue: view.blackness = 1-clampf(age/1.2,0,1)
			view.dawn_light = clampf(age/10,0,1)
			if age >= 10: _morning()
		"morning":
			var blend = clampf(age/WatchPresentation.SCENE_TRANSITION_SECONDS,0,1)
			if morning_from == "result": view.blackness = 1-blend
			elif morning_from == "sunrise": view.dawn_light = 1-blend
			if morning_video_active:
				view.movie.modulate.a = clampf(age/1.2,0,1)
				if morning_video_skip>=0:
					view.movie.modulate.a = maxf(0,1-(age-morning_video_skip)/.5)
					if age-morning_video_skip>=.5: view.movie.stop();morning_video_active=false;view.movie.hide();_report()
				elif age>=14.5 or not view.movie.is_playing() or (view.movie.get_stream_length()>0 and view.movie.stream_position>=view.movie.get_stream_length()-.5):
					morning_video_skip=age
					morning_video_ending=true
			elif age >= WatchPresentation.SCENE_TRANSITION_SECONDS+3: _report()
		"report": _report_tick()
		"residents": _residents_tick()
		"stone":
			if not sound.speaking.is_empty():stone_voice_gap=-1
			else:
				if stone_voice_gap<0:stone_voice_gap=age
				if age-stone_voice_gap>=.8:view.card.show()
				if age-stone_voice_gap>=5 and not stone_extra.is_empty():
					if stone_extra_at<0:stone_extra_at=age
					view.lower.text="石头："+stone_extra
					view.lower.modulate.a=clampf((age-stone_extra_at)/.5,0,1)
		"stone_response": _stone_response_tick()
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
	# Use the published timeline, including both well variants. Never consult the threat.
	end_watch_at = 0.0
	for cue in night_data.cues:
		var listen_time = 2.0 if cue.has("channel") else maxf(1.0,sound.duration(cue.get("sound","")))
		end_watch_at = maxf(end_watch_at,float(cue.at)+listen_time)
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
	hover_age = 0
	focus_direction = ""
	hover_direction = ""
	lesson_pending = false
	explanation_pending = false
	chen_notice_until = -1
	chen_stop_at = -10
	cue_index = 0
	thought_lines.clear()
	vignette = .10 if run.night in [4,7] else .05
	_enter("night_entry")
	shot("watch",1.2)
	view.top_label.text = "第%s夜 · %s" % [NIGHT_WORDS[run.night-1],DirectorRules.NAMES[run.night-1]]
	view.top_label.modulate.a = .8
	var bell_gain = {7:-8,8:-12}.get(run.night,-10)
	if run.night == 9: bell_gain = -8 if run.trust >= 70 and DirectorRules.alive(run).size() == 20 else (-10 if run.trust >= 40 else -12)
	if run.night != 9 or run.trust > 0: sound.effect("bell",bell_gain)
	ds.night_scene(run.night,night_data)
	if run.night == 9:
		sound.tower_levels(night_data.sea,night_data.wind,1.2)
	var returning=run.night==1 and game.settings.refused_return_pending
	if returning:
		game.settings.refused_return_pending = false
		WatchStore.atomic_json(WatchStore.SETTINGS,game.settings)
		sound.say("chen_return_after_refusal") if resources.has("chen_return_after_refusal") else _return_line()
	night_entry_age=0
	night_entry_line = "陈伯：昨夜的话，就当我没说。灯还在。" if returning and not resources.has("chen_return_after_refusal") else _resolve_opening()
	view.lower.text = night_entry_line
	view.lower.modulate.a = 0
	night_start_checkpoint = run.duplicate(true)
	checkpoint("night-start")

func _resolve_opening() -> String:
	if run.night==3 and run.history.size()>=2:
		return "白天，街上有人问昨夜那声鼓。林嫂站在摊后，听了一会儿。" if run.history[1].alarm else "白天，林嫂说西埠的船回来了。锅沿的热气，遮住了她的笑。"
	var openings: Array = WatchRules.story().get("NIGHT_OPENINGS",[])
	return str(openings[run.night-1]) if run.night>=1 and run.night<=openings.size() else ""

func _return_line():
	view.lower.text = "陈伯：昨夜的话，就当我没说。灯还在。"

func _night():
	night_entry_line = ""
	view.lower.text=""
	view.lower.modulate.a = 1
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
	var key = "9a" if run.trust>=70 else ("9b" if run.trust>=40 else ("9c" if run.trust>0 else "9d"))
	var table: Dictionary = nights.get(key,{})
	if table.is_empty() or not table.get("cues") is Array:
		push_warning("缺少终夜分镜%s；使用与威胁相符的固定备用表。"%key)
		table = {"duration":110,"sea":-12,"wind":-18,"cues":[{"at":10,"sound":"oar_single","gain":-14,"direction":"west","critical":false},{"at":24,"sound":"night_heron","gain":-14,"direction":"east","critical":false}]}
		if DirectorRules.threat(run)>0:
			table.cues.append({"at":42,"sound":"oar_group","gain":-10,"direction":"sea","critical":true})
			table.cues.append({"at":65,"sound":"weapons_distant","gain":-10,"direction":"east","critical":true})
	night_data.cues = table.cues.duplicate(true)
	night_data.duration = table.get("duration",110)
	night_data.sea = table.get("sea",-12)
	night_data.wind = table.get("wind",-18)

func _night_tick(delta: float):
	# The lesson clock waits while Chen stops an attempted alarm. Sound already
	# playing keeps its natural tail; no strike or warning sample is emitted.
	if chen_notice_active(): return
	idle += delta
	hover_age = hover_age+delta if not hover_direction.is_empty() else 0
	if run.night>1 and not rescue and idle>=12 and not night_flags.has("idle-text"):
		night_flags["idle-text"] = true
		think(IDLE_THOUGHTS[clampi(int(run.night)-1,0,8)].duplicate(),"idle")
	if run.night > 1 and not rescue and game.settings.doze:
		drowsy = clampf((idle-15)/8,0,1)
		dv.drowsiness = drowsy
		ds.drowsy_filter.cutoff_hz = lerpf(20000,650,drowsy)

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
		if step != "night": return
	view.remaining = maxf(0,night_data.duration-night_elapsed)
	if view.remaining <= (15 if run.night in [1,8] else 20) and not rescue:
		if not night_flags.has("decision"):
			night_flags["decision"] = true
			sound.start_heart()
			view.breathe(1)
			if run.night == 1: view.lower.text = "继续听海　　不敲鼓，收更 E"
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
			think(["月光移开了。剩下的，靠耳朵。"],"moon-end")
	_update_thought(delta)
	dv.end_watch_button.visible = can_end_watch()
	if night_elapsed >= night_data.duration and not hold: _quiet_dawn()

func can_end_watch() -> bool:
	return step == "night" and not alarm and not rescue and night_elapsed >= end_watch_at \
		and (run.night != 6 or well_decided) \
		and (run.night != 1 or (cue_index == 4 and not lesson_pending and not explanation_pending and sound.speaking.is_empty() and not chen_notice_active()))

func chen_notice_active() -> bool:
	return step == "night" and run.night == 1 and age < chen_notice_until

func _chen_notice(value: String, seconds = 6.0):
	chen_notice_at = age
	chen_notice_until = age+seconds
	dv.chen_notice.text = value
	dv.end_watch_button.hide()

func _chen_prevent_strike():
	if chen_notice_active(): return # Repeated clicks cannot restart the beat.
	var first = not night_flags.has("chen-stopped-drum")
	night_flags["chen-stopped-drum"] = true
	chen_stop_at = view.clock
	_chen_notice("陈伯伸手，按住了你举槌的手腕。\n“慢着。你这一敲，全村的人都得起来。\n先听清楚，别急着落槌。”" if first else "陈伯又把鼓槌轻轻按低。\n“槌先放下，听海。\n今夜我陪你，明夜再由你自己守。”",7.0 if first else 5.0)
	note("choice","chen-stops-early-alarm" if first else "chen-stops-alarm-again")

func ask_end_watch():
	if game.is_paused or not can_end_watch(): return
	game._modal("end-watch","不敲鼓，收更？")
	game._text(game.overlay_body,"收更后直接等天亮。若这一夜有敌情，镇上将收不到鼓警。",22)
	game._button(game.overlay_body,"继续听",game._close_modal,true)
	game._button(game.overlay_body,"确认收更",func():
		if game.overlay_id != "end-watch": return
		game._close_modal()
		if can_end_watch(): _quiet_dawn())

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
	if sound.text.is_empty() and sound.clock < clue_caption_until and step in ["night","well_choice"] and game.settings.subtitles and not game.settings.pure_audio:
		if clue_caption_voice or game.settings.sound_captions:
			view.caption.text = clue_caption
			view.caption.show()

func acknowledge():
	if step != "night": super.acknowledge(); return
	if game.is_paused or not lesson_pending or chen_notice_active(): return
	acknowledgment_count += 1
	lesson_pending = false
	explanation_pending = true
	view.actions.hide()
	explanation_voice = ["","chen_night1_02","chen_night1_03","chen_night1_04","chen_night1_05"][cue_index]
	explanation_at = age+(5 if cue_index == 3 else (4 if cue_index == 4 else 0))
	if cue_index == 4:
		# Chen is still responsible tonight; the player takes over next watch.
		explanation_pending = false
		drum_enabled = false
		view.drum_enabled = false
		_chen_notice("陈伯把鼓槌轻轻按低。\n“这橹声慢，今夜平安。先记住它。\n明夜起，敲还是不敲，都由你自己。”",7.0)
	note("choice","heard-%d"%cue_index)
	activity()

func replay():
	if step != "night": super.replay(); return
	if game.is_paused or cue_index >= 4 or chen_notice_active(): return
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
	# Focus the clues without raising or opening up their sea noise floor.
	# Neutral listening returns to this night's exact authored ambience.
	sound.focus_tower_environment(night_data.sea-(0 if direction.is_empty() else 3),night_data.wind,.5)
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
	thought_lines = lines.duplicate(true)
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
	if go and resources.has("bridge_sorrow"):ds.music_track("bridge_sorrow",-18,2)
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
	if rescue_age>=9.5+sound.duration("elder_cough")+1 and not night_flags.has("bridge-out"):
		night_flags["bridge-out"]=true;sound.fade(sound.music,-80,2)
	var lines = ["你跑下去了。","绳子。冷水。","她上来了。"]
	var index = mini(2,int(rescue_age/4))
	view.main.text = lines[index]
	view.main.modulate.a = clampf((rescue_age-index*4)/2,0,1)
	var finish_at = maxf(12,9.5+sound.duration("elder_cough")+3)
	view.main.modulate.a *= 1-clampf((rescue_age-finish_at+1),0,1)
	if rescue_age >= finish_at: _quiet_dawn()

func strike():
	if step != "night": super.strike(); return
	if game.is_paused or alarm or rescue: return
	if run.night == 1: _chen_prevent_strike(); return
	if not view.drum_enabled: return
	if run.night == 6 and not well_decided: return
	alarm = true
	note("choice","strike-drum")
	view.ripple()
	ds.formal_strike()
	_enter("result")
	view.flash = 0 if game.settings.reduced_motion else 1
	view.drum_visible = false

func _result_tick():
	view.drum_visible = age<.4
	view.drum_enabled = false
	view.flash = 0 if game.settings.reduced_motion else maxf(0,1-age/.1)
	if age >= 2: view.blackness = clampf((age-2)/.5,0,1)
	if age >= 2.5: view.text("长夜"); view.main.modulate.a = clampf(age-2.5,0,1)
	var n = run.night
	if n == 1:
		# Households wake and check the lane; the scripted "no reinforcements" stays true.
		view.blackness = clampf((age-1)/1.2,0,1)
		dv.alarm_village.visible = age>=2 and not game.settings.pure_audio
		dv.alarm_village.material.set_shader_parameter("response_age",age)
		dv.alarm_village.material.set_shader_parameter("opacity",minf(clampf((age-2)/1.2,0,1),clampf((15.2-age)/1.2,0,1)))
		if once("first-alarm-ambience",2):sound.tower_levels(-26,-30,1.2)
		for item in [[3,"door_open",-18,-.5],[4.2,"footsteps_gravel",-21,-.3],[6.8,"whisper_group",-22,-.3],[10.2,"footsteps_gravel",-24,-.5]]:
			if once("first-alarm-%s"%item[0],item[0]):
				var response_sound=sound.effect(item[1],-80,false,item[3])
				if is_instance_valid(response_sound):sound.fade(response_sound,item[2],.25)
		if age<3:view.text("")
		else:
			var start = 3.0 if age<7 else (7.0 if age<11 else 11.0)
			view.text("几户人家的灯亮了。\n门开了，巷里传来脚步。" if age<7 else ("有人隔着门低声问询。\n巷子里没有敌情。" if age<11 else "人们又回了屋。\n鼓声散去，镇子重新安静下来。"))
			view.main.modulate.a = minf(clampf((age-start)/.6,0,1),clampf((15.8-age)/.8,0,1))
		if age>=16:_morning()
	elif n == 2:
		for item in [[2,"door_open",-12],[2.8,"door_open",-12],[3.6,"door_open",-12],[4,"footsteps_gravel",-10],[6,"crowd_night",-14],[12,"fisherman_who",0]]:
			if once("result-%s-%s"%[item[0],item[1]],item[0]):
				if item[1] == "fisherman_who": sound.say(item[1])
				else: sound.effect(item[1],item[2])
		if age >= 8:
			dv.torches.show()
			dv.torches.emitting = true
			dv.torches.modulate.a = clampf((23-age)/3,0,1)
			view.blackness = 1-.65*clampf((age-8)/1.2,0,1)
		if age >= 14: view.text("火把照亮了码头。是林成。\n他举着手，眯眼挡着光。\n有人在笑，有人在骂。")
		if age >= 24: _morning()
	elif n == 3:
		if once("startled-baby",3.5): sound.effect("baby_cry_harder",-10)
		if age >= 11: _morning()
	elif n in [4,6,7,9] and DirectorRules.threat(run) > 0:
		if once("defense",4):
			sound.effect("shout_defense",-8)
			sound.effect("weapons_close",-6)
			sound.effect("footsteps_running",-8)
			sound.effect("drum_mid",-10)
		if once("defense-second",7):
			sound.effect("shout_defense",-11)
			sound.effect("weapons_close",-10)
			sound.effect("footsteps_running",-12)
		if once("defense-last",9.5):
			sound.effect("weapons_close",-14)
			sound.effect("drum_mid",-16)
		if age >= 12: _morning()
	elif n == 8:
		if age >= 9:
			var lines = ["鼓声在空巷里回荡很久。","没有人跑出来。","也没有什么来。"]
			var idx = mini(2,int((age-9)/2))
			view.text(lines[idx])
		if age >= 17: _morning()
	elif n == 9 and run.trust == 0:
		if age >= 7: view.text("你敲了。\n鼓声在空巷里回荡。\n没有脚步声响起。\n一盏灯，都没有亮。")
		if age >= 17: _morning()
	else:
		if age >= 11: _morning()

func _quiet_dawn():
	sound.heartbeat.stop()
	ds.stop_tracks(2)
	_enter("sunrise")
	view.blackness = 1 if rescue else 0
	sound.tower_levels(-8,-18,10)
	if sound.filter_tween: sound.filter_tween.kill()
	sound.filter_tween = sound.create_tween()
	sound.filter_tween.tween_property(sound.sea_filter,"cutoff_hz",20000.0,10)
	note("choice","wait-for-dawn")

func _morning():
	if run.is_empty(): return
	morning_from = step
	var result = DirectorRules.resolve(run,alarm,rescue,missed_cue)
	run = result.state
	game.state = run
	outcome = result.report
	game.report = outcome
	resident_client.setup(run)
	generated_reactions.clear()
	morning_street_done = false
	_enter("morning")
	# The outgoing night must keep its black/dawn veil while the paintings
	# crossfade. Resetting that veil here exposed a one-frame night flash.
	if morning_from == "result": view.blackness = 1
	elif morning_from == "sunrise": view.dawn_light = 1
	shot("morning",1.2)
	ds.stop_tracks(1.2)
	sound.stop_speech()
	sound.heartbeat.stop()
	sound.set_scene("dawn",1.2)
	ds.music_track("music_morning_loss" if not outcome.lost.is_empty() else "music_morning_peace",-12,1.5)
	if not outcome.lost.is_empty(): dv.night_tint = Color(.165,.208,.251,.25)
	ledger_lines.clear()
	for p in outcome.lost: ledger_lines.append("%s（第%s夜）"%[p.name,NIGHT_WORDS[outcome.night-1]])
	if not missed_cue.is_empty(): ledger_lines.append("（那阵声音来的时候，你睡着了。）")
	var video_path = _morning_video_path()
	if video_path!="" and ResourceLoader.exists(video_path):
		view.movie.stream=load(video_path)
		view.movie.expand=true
		view.movie.volume_db=-80
		view.movie.modulate.a=0
		view.movie.show();view.movie.play();morning_video_active=true
	note("settlement",outcome)

func _morning_video_path() -> String:
	if outcome.night==1:return "res://assets/video/opening/morning_peace.ogv"
	if not outcome.lost.is_empty():
		var prior=run.history.filter(func(r):return r.night<outcome.night and not r.lost.is_empty())
		if prior.is_empty():return "res://assets/video/breach.ogv"
	if outcome.night==9 and run.history.all(func(r):return r.lost.is_empty()):return "res://assets/video/quiet.ogv"
	return ""

func _report():
	_enter("report")
	view.ledger = true
	view.card.show()
	view.set_text_size(view.main,25)
	if outcome.night == 1: sound.say("chen_morning1_a" if outcome.alarm else "chen_morning1_b")
	_report_tick()

func _reading_duration(text: String) -> float:
	# Two seconds for the entrance/exit, then a readable full-opacity hold.
	return 2.0+text.replace("\n","").length()*.18

func _report_summary_text() -> String:
	return "第%s夜 · %s\n\n%s\n\n%s"%[NIGHT_WORDS[outcome.night-1],outcome.title,outcome.body,_morning_shift_text(outcome)]

func _report_summary_time() -> float:
	var duration = maxf(7,_reading_duration(_report_summary_text()))
	if outcome.night != 1: return duration
	var voice = "chen_morning1_a" if outcome.alarm else "chen_morning1_b"
	return maxf(duration,sound.duration(voice)+1)

func _report_tick():
	var prefix = "第%s夜 · %s\n\n" % [NIGHT_WORDS[outcome.night-1],outcome.title]
	var summary_time = _report_summary_time()
	if ledger_lines.is_empty() or age < summary_time:
		view.text(_report_summary_text())
	else:
		var count = mini(ledger_lines.size(),int((age-summary_time)/1.5)+1)
		var shown = ledger_lines.slice(maxi(0,count-6),count)
		view.text(prefix+("这夜，失去的是：\n" if not outcome.lost.is_empty() else "这一夜的记事：\n")+"\n".join(shown))
	var finish_at = summary_time+(ledger_lines.size()*1.5+2 if not ledger_lines.is_empty() else 0)
	if age >= finish_at and sound.speaking.is_empty(): _residents()

func _morning_shift_text(o: Dictionary) -> String:
	var lost: Array = o.get("lost",[])
	var delta = int(o.get("delta",0))
	var alarmed = bool(o.get("alarm",false))
	var line = ""
	if not lost.is_empty():
		if o.get("rescue",false): line = "你带她回来了。巷子里，却还有人在等另一个人。"
		elif alarmed and int(o.get("threat",0))>0: line = "鼓声护住了城墙。井边的那个人，却没有回来。"
		elif alarmed: line = "井边的那个人，没有回来。"
		elif int(o.get("night",0))==6 and int(o.get("threat",0))==0: line = "天亮了。有人等了一夜，没有等回该回来的人。"
		else: line = "有人等了一夜，没有等到鼓响。"
	elif delta > 0: line = "街面上看你的眼神，比昨日稳了一些。"
	elif delta < 0: line = "早市有人低声议论昨晚的鼓响，见你下来便住了口。" if alarmed else "你经过楼下，巷口的人把话收住了。"
	else: line = "镇子照常生火做饭，没人提起昨晚的夜色。" if int(o.get("trust_after",50))>=60 else "巷子里各走各的路，没人抬头看鼓楼。"
	if lost.is_empty(): return line+"\n"+("满镇的烟火都在。" if int(o.get("alive",20))==20 else "昨夜没有再熄一盏灯。")
	var numbers = ["零","一","二","三","四","五","六","七","八","九","十","十一","十二","十三","十四","十五","十六","十七","十八","十九","二十"]
	return line+"\n巷子里少了%s盏灯。"%numbers[clampi(lost.size(),0,20)]

func _residents():
	_enter("residents")
	view.ledger = true
	view.card.show()
	resident_lines = _resident_reactions()
	resident_index = 0
	resident_elapsed = 0
	resident_last_age = 0
	resident_waiting_voice = false
	resident_voice_gap = -1
	morning_voice_queue.clear()
	if outcome.night==2 and DirectorRules.alive(run).any(func(p):return p.id=="granny"): morning_voice_queue.append("granny_water")
	if outcome.night==4 and DirectorRules.alive(run).any(func(p):return p.id=="granny"): morning_voice_queue.append("granny_net")
	# This recording says "last night's boat": it belongs immediately after
	# the second watch, before the infant-cry watch can make "last night" false.
	if outcome.night==2 and not outcome.alarm and DirectorRules.alive(run).any(func(p):return p.id=="lin-cheng") and DirectorRules.alive(run).any(func(p):return p.id=="lin"): morning_voice_queue.append("lin_lin_cheng")
	if outcome.night>=4 and outcome.lost.is_empty() and "lin_soy" not in run.get("heard_voices",[]) and resident_client.world.people.get("lin",{}).get("alive",false) and resident_client.world.people.lin.trust>=7:morning_voice_queue.append("lin_soy")
	var n = outcome.night
	if n == 4 and run.trust >= 40 and outcome.alarm: sound.say("chen_morning4")
	if n == 5:
		if run.false_streak >= 2: sound.say("chen_morning5_warn")
	if n == 7 and run.trust >= 60 and outcome.alarm: sound.say("chen_morning7")
	if n == 8 and run.history[6].alarm: sound.say("chen_morning8_oil")
	if sound.speaking.is_empty() and not morning_voice_queue.is_empty():_say_morning_voice()
	if not sound.speaking.is_empty():
		resident_waiting_voice = true
		view.card.hide()
		view.main.text = ""

func _say_morning_voice():
	var voice=str(morning_voice_queue.pop_front())
	var heard: Array=run.get("heard_voices",[])
	if voice not in heard:heard.append(voice)
	run["heard_voices"]=heard
	sound.say(voice)

func _resident_reactions() -> Array:
	if not generated_reactions.is_empty(): return generated_reactions.duplicate()
	var reactions: Array = []
	var alive_ids: Array = DirectorRules.alive(run).map(func(p):return p.id)
	var n = int(outcome.night)
	var seen: Array = run.get("morning_seen",[])
	if n==2 and "lin" in alive_ids:
		reactions.append("林嫂今早没开摊。昨夜鼓楼那一声，惊得她半宿没有睡。" if alarm else "林嫂多盛了一勺，没说话，只是笑了。")
	if n==6 and rescue and "granny" in alive_ids:
		reactions.append("井边婆婆：碗还是昨晚那只。温的。")
	elif n==6 and "granny" not in alive_ids:
		reactions.append("井台上摆着一只没有收走的碗。你等了一会儿。水凉了，也没有人来。")
		if "unclaimed-bowl" not in seen: seen.append("unclaimed-bowl")
	if n==8 and alarm and "stone" in alive_ids: reactions.append("石头学着鼓声，在衣角上敲了两下，又停住了。")
	var target_total = 3 if reactions.is_empty() else 2
	var category = "breach" if not outcome.get("lost",[]).is_empty() else ("defended" if outcome.threat>0 and alarm else ("false-alarm" if alarm else "quiet"))
	var pool: Array = WatchRules.story().MORNING_POOLS.get(category,[])
	for offset in range(pool.size()):
		if reactions.size()>=target_total: break
		var item: Dictionary = pool[(n-1+offset)%pool.size()]
		if item.id in seen: continue
		var actors: Array = item.get("actors",[]).duplicate()
		if not item.get("actor","").is_empty(): actors.append(item.actor)
		if actors.any(func(id):return id not in alive_ids): continue
		if item.id=="chen-warning" and run.false_streak<2: continue
		if item.id=="unclaimed-bowl" and "granny" in alive_ids: continue
		if item.id=="q-boat" and (run.history.size()<2 or run.history[1].alarm or "lin-cheng" not in alive_ids): continue
		reactions.append(item.text)
		seen.append(item.id)
	run["morning_seen"] = seen
	return reactions

func _residents_tick():
	var delta = maxf(0,age-resident_last_age)
	resident_last_age = age
	if not sound.speaking.is_empty():
		resident_voice_gap = -1
		return
	if resident_waiting_voice:
		if resident_voice_gap<0: resident_voice_gap = age
		if age-resident_voice_gap<.8: return
		resident_waiting_voice = false
		resident_elapsed = 0
		delta = 0
	if not morning_voice_queue.is_empty():
		_say_morning_voice();resident_waiting_voice=true;resident_voice_gap=-1;view.card.hide();return
	view.card.show()
	if resident_index >= resident_lines.size():
		if outcome.night in [1,5,8] and not run.stone_closed and (outcome.night == 1 or (outcome.night == 5 and run.stone_progress == 1) or (outcome.night == 8 and run.stone_progress == 2)):
			if DirectorRules.alive(run).any(func(p): return p.id == "stone"): _stone(); return
		_after_morning()
		return
	resident_elapsed += delta
	var hold = maxf(4,float(resident_lines[resident_index].length())/6)
	view.text(resident_lines[resident_index])
	view.main.modulate.a = minf(clampf(resident_elapsed/.6,0,1),clampf((hold-resident_elapsed)/.5,0,1))
	if resident_elapsed >= hold:
		resident_index += 1
		resident_elapsed = 0

func _stone():
	_enter("stone")
	stone_voice_gap=-1
	stone_extra=""
	stone_extra_at=-1
	view.ledger = true
	view.card.show()
	var items: Array
	match outcome.night:
		1:
			view.text("石头躲在鼓楼柱后，手指在衣角上敲着什么。\n你回头，少年急忙把手藏到背后。")
			items = [["让他敲一下鼓沿",func(): stone_choice("teach")],["让他先回家睡觉",func(): stone_choice("close")]]
		5:
			view.text("石头：我见过的上一个更夫，他最后疯了。\n你怕吗？")
			items = [["陪他听一阵海，再慢慢敲",func(): stone_choice("teach")],["告诉他这不是孩子的事",func(): stone_choice("close")]]
		_:
			view.text("石头：等你老了，谁来守？")
			items = [["把整段更鼓教给他",func(): stone_choice("teach")],["说自己还守得动",func(): stone_choice("close")]]
	view.choices(items)
	view.back_choices()
	var voice={5:"stone_q1",8:"stone_q3"}.get(int(outcome.night),"")
	if voice!="" and resources.has(voice):sound.say(voice)
	resident_client.request_stone()

func stone_choice(id: String):
	if step != "stone" or game.is_paused or id not in ["teach","close"]: return
	if id == "teach":
		run.stone_progress += 1
		run.stone_complete = run.stone_progress == 3
	else: run.stone_closed = true
	note("choice","stone-"+id)
	# Commit the choice once, then leave the input state before presenting it.
	sound.fade(sound.speech,-80,.3)
	_enter("stone_response")
	view.ledger = true
	view.card.show()
	stone_response_teaching = id=="teach"
	var replies = {
		1:["你把鼓槌倒过来递给他。\n“先听，再敲。”\n他的第一声很轻，却认真等了许久才落下。","他点了点头，跑到巷口，\n又回头看了一眼鼓。"],
		5:["你没有急着回答，陪他听了一阵海。\n他把两声鼓点放慢，在中间留出一段潮声。\n“原来不敲的时候，也要听。”","他把敲衣角的手藏回袖子里。\n这回没有再问，独自走下了鼓楼。"],
		8:["你教他起鼓，教他收声，\n也教他哪一拍要留给海。\n他又试了一遍，落槌比先前稳了些。","“好。”他说。\n临走前，他把鼓槌摆正了。"]}
	view.text(replies[int(outcome.night)][0 if stone_response_teaching else 1])
	stone_response_beats = {1:[1.2],5:[1.0,3.2],8:[1.0,1.8,4.2]}.get(int(outcome.night),[]) if stone_response_teaching else []
	stone_response_ready = 1.0
	if not stone_response_beats.is_empty():stone_response_ready=float(stone_response_beats.back())+sound.duration("drum_trial")+.3
	elif outcome.night in [1,5]:stone_response_ready=1.0+sound.duration("footsteps_gravel")+.3
	stone_response_duration = maxf(stone_response_ready+1,maxf(6,float(view.main.text.length())/6+1))
	view.drum_visible = stone_response_teaching
	view.drum_enabled = false
	view.main.modulate.a = 0

func _stone_response_tick():
	view.main.modulate.a = clampf(read_delay/.3,0,1) if read_pending==step else clampf((age-.35)/.6,0,1)
	for i in range(stone_response_beats.size()):
		if once("stone-practice-%d"%i,float(stone_response_beats[i])):
			sound.effect("drum_trial",-22)
			view.ripple(false)
	if not stone_response_teaching and outcome.night in [1,5] and once("stone-leaves",1):sound.effect("footsteps_gravel",-24,true)
	if age>=stone_response_duration:advance_read()

func _after_morning():
	if not morning_street_done:
		show_town()
		return
	if outcome.night == 1: _departure()
	elif outcome.night == 8: _threshold()
	elif outcome.night == 9: _end(DirectorRules.ending(run))
	else: _next_gate()

func show_town():
	if step not in ["residents","stone_response","street","town"] or run.is_empty():return
	if step=="street":street_view.hide_for_town()
	if ResidentState.signature(resident_client.game_run.get("history",[]))!=ResidentState.signature(run.history) or resident_client.world.is_empty():resident_client.setup(run)
	_enter("town")
	view.text("")
	view.blackness=0
	town_view.open()

func enter_town_street(id: String):
	if step!="town" or not ResidentState.profiles().streets.any(func(st):return st.id==id):return
	_enter("street")
	view.text("")
	view.blackness=0
	street_view.open_from_town(id)

func leave_town():
	if step!="town":return
	resident_client.shutdown()
	morning_street_done=true
	ResidentState.save_world(resident_client.world,run)
	_after_morning()

func finish_streets():
	morning_street_done=true
	street_view.stop_labor()
	street_view.hide()
	ResidentState.save_world(resident_client.world,run)
	_after_morning()

func _next_gate():
	_enter("next_gate")
	shot("morning",1.2)
	view.blackness = .65
	view.text("第%s夜 · %s"%[NIGHT_WORDS[run.night-1],DirectorRules.NAMES[run.night-1]],"今夜起，只有你。" if run.night == 2 else "")
	view.choices([["入　夜",_enter_night]])
	view.back_choices()
	view.actions.hide()
	checkpoint("gate")

func _threshold():
	_enter("threshold")
	if resources.has("bridge_sorrow"):ds.music_track("bridge_sorrow",-20,2)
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
	shot("morning" if id in ["legacy","hearth"] else "watch",1.2)
	if id == "hearth":
		dv.show_hearth_town()
		dv.hearth_town.visible = not game.settings.pure_audio
		dv.hearth_town.material.set_shader_parameter("reveal",1.0 if game.settings.reduced_motion else 0.0)
	view.blackness = .55
	sound.stop_speech()
	sound.heartbeat.stop()
	ds.stop_tracks(1.2)
	sound.set_scene("tower",1.2)
	sound.tower_levels(-24,-80,1.2)
	if id == "legacy": ds.music_track("music_ending_legacy",-14,2)
	else: sound.fade(sound.music,-80,2)
	view.main.text = DirectorRules.ENDINGS[id]
	view.choice_second.text = {"refused":"鼓楼上的灯，今夜是别人点的。","abandoned":"八夜长风，止于黎明之前。","mute":"到最后，巷子里已经没有信你的人。","empty":"鼓还在，听鼓的人不在了。","unfinished":"有人走散在夜里，有人等到了天光。","hearth":"窗后的灯，替你记住了这一夜。","legacy":"鼓点之间的空白，也是在守。"}.get(id,"")
	ending_done = false
	var stories = {
		"refused":["你没有接更。","海会照常涨落。镇子会照常过日子。","只是今夜起，鼓楼上的灯，是陈伯自己点的。","那人不会是你。"],
		"abandoned":["你把鼓槌轻轻放下。","八夜，你都守过。\n最后一夜，你放了手。","灯还亮着。海声还在。"],
		"mute":["你敲了。\n鼓声在空巷里回荡。","没有脚步声响起。\n一盏灯，都没有亮。"],
		"empty":["账本翻到最后，留下的是名字。","那些名字，昨天还都在街上。","海照常涨落。巷子里却没有回应。"],
		"unfinished":["九夜过去了。","有人还在，有人没有等到天亮。","灯没有灭。\n长夜也还没有完。"],
		"hearth":["九夜过去了。","窗后的灯，一盏接着一盏亮起来。","有人替你留了早饭。\n镇子还在过日子。"],
		"legacy":["九夜过去了。\n镇子的人，记得那一面鼓。","十年后，石头接过了鼓槌。","陈伯：这孩子，比你当年稳。","鼓点之间的空白，也是在守。"]}
	var canonical_id = "lights" if id == "hearth" else id
	var canonical = WatchRules.story().ENDINGS.get(canonical_id,{})
	var narrative = canonical.paragraphs.duplicate() if canonical.has("paragraphs") else stories[id]
	if id == "legacy": narrative.append("陈伯：这孩子，比你当年稳。")
	# The game's opening is 1387; this elapsed time is not the origin date
	# of the festival. The official entry dates its listing to 2008.
	var history_tail = ["六百多年后，温州龙湾。\n每逢农历七月十五，人们举行汤和出巡，\n追悼倭难亡魂。","他们纪念的人叫汤和。\n明初，他曾奉命在沿海筑城设卫。"]
	var heritage_tail = history_tail if id in ["mute","empty"] else ["守望不是九夜。\n是每一个不想守却还是守了的夜，\n连成的一辈子。"]+history_tail
	ending_pages = narrative if id in ["refused","abandoned"] else narrative+heritage_tail
	note("ending",id)
	if id!="refused":
		for path in [SAVE_FILE,SAVE_FILE+".bak"]:
			if FileAccess.file_exists(path):DirAccess.remove_absolute(path)

func _ending_tick():
	view.blackness = .55*clampf(age/1.2,0,1)
	var title_age = age
	if ending_id == "hearth":
		dv.hearth_town.visible = not game.settings.pure_audio
		dv.hearth_town.material.set_shader_parameter("reveal",1.0 if game.settings.reduced_motion else clampf(age/3.0,0,1))
		if not game.settings.reduced_motion and not game.settings.pure_audio: title_age -= 2.5
	view.main.modulate.a = clampf(title_age/1.5,0,1)
	view.choice_second.modulate.a = clampf((title_age-1.5)/1.5,0,1)
	var page = int(maxf(0,age-5)/8)
	if page < ending_pages.size() and age >= 5:
		view.third.text = ending_pages[page]
		var t = fmod(age-5,8)
		view.third.modulate.a = minf(clampf(t/1.5,0,1),clampf((8-t)/1,0,1))
		if ending_id == "legacy" and ending_pages[page].begins_with("陈伯：") and once("chen-legacy",0): sound.say("chen_ending_legacy")
	if page >= ending_pages.size() and not ending_done:
		ending_done = true
		view.third.text = ""
		view.lower.text = "" if ending_id in ["refused","abandoned"] else "汤和信俗 · 2008年列入国家级非物质文化遗产\n本作人物与情节为艺术创作。"
		view.lower.modulate.a = .5
		view.choices([["回到标题",title]])
		note("ending-complete",ending_id)

func checkpoint(reason = ""):
	if run.is_empty() or run.finished or reason not in ["night-start","gate","threshold"]: return
	var checkpoint_run = night_start_checkpoint if reason == "night-start" else run
	var record = {"format":"geng-director","version":7,"state":checkpoint_run.duplicate(true),"gate":"threshold" if reason == "threshold" else "night"}
	_attach_residents(record)
	if not DirectorRules.valid(record.state): return
	game.save_ok = WatchStore.atomic_json(SAVE_FILE,record)
	if game.save_ok: save_count += 1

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
	if state.finished or state.night > 9 or (record.gate == "threshold" and state.night != 9): return false
	return true

func export_record() -> Dictionary:
	# A morning is not committed until its choices and street visit finish.
	# Replay from the watch's start rather than skipping its pending choices.
	if run.is_empty() or run.finished: return load_director_save()
	var replay_watch = step in ["night","night_entry","well_choice","result","sunrise","morning","report","residents","stone","stone_response","town","street","departure"]
	var state = night_start_checkpoint if replay_watch and not night_start_checkpoint.is_empty() else run
	var record = {"format":"geng-director","version":7,"state":state.duplicate(true),"gate":"threshold" if step=="threshold" else "night"}
	_attach_residents(record)
	if not record.has("resident_world"):
		# The current world may already contain this morning. Retain the
		# saved world's matching past, never attach its future to the replay.
		var saved = load_director_save()
		if ResidentState.valid(saved.get("resident_world"),state) and ResidentState.signature(saved.resident_world.history)==ResidentState.signature(state.history):
			record["resident_world"] = saved.resident_world.duplicate(true)
	return record if valid_record(record) else {}

func _attach_residents(record: Dictionary):
	if is_instance_valid(resident_client) and ResidentState.valid(resident_client.world,record.state) and ResidentState.signature(resident_client.world.history)==ResidentState.signature(record.state.history):
		record["resident_world"]=resident_client.world.duplicate(true)

func _restore_residents(record: Dictionary):
	if ResidentState.valid(record.get("resident_world"),record.state) and ResidentState.signature(record.resident_world.history)==ResidentState.signature(record.state.history):
		var restored: Dictionary=record.resident_world.duplicate(true)
		restored["_restore_requested"]=true
		ResidentState.save_world(restored,record.state)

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
	_restore_residents(saved)
	game.state = run
	if saved.gate == "threshold": _threshold()
	else: _enter_night()

func _resume(saved: Dictionary):
	if valid_record(saved):
		run = DirectorRules.normalize(saved.state)
		_restore_residents(saved)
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
		if run.night == 1 and ((event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
			if view.drum_contains(event.position,false):strike();return true
	if event is InputEventKey and event.pressed and not event.echo:
		var key = event.physical_keycode
		if key == KEY_M:
			game.settings.mute = not game.settings.mute
			game._apply_settings()
			game._notify("声音已关闭；按 M 恢复。" if game.settings.mute else "声音已恢复。")
			return true
		if key == KEY_J: show_journal(); return true
		if key == KEY_L: show_people(); return true
		if step=="town":
			var focused=get_viewport().gui_get_focus_owner()
			if event.is_action("ui_accept") and is_instance_valid(focused) and town_view.is_ancestor_of(focused):return false
			if key in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]:town_view.leave_to(func():enter_town_street(str(ResidentState.profiles().streets[key-KEY_1].id)));return true
			if key==KEY_ENTER:town_view.leave_to(leave_town);return true
			if key==KEY_SPACE:return true
		if step=="street":
			# Let the focused street button receive its normal GUI activation.
			# _input runs before GUI dispatch, so consuming ui_accept here
			# would either swallow Space or leave the street on Enter.
			var focused = get_viewport().gui_get_focus_owner()
			if event.is_action("ui_accept") and is_instance_valid(focused) and street_view.is_ancestor_of(focused): return false
			if key in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]:street_view.change_street(str(ResidentState.profiles().streets[key-KEY_1].id));return true
			if key==KEY_ENTER:street_view.leave();return true
			if key==KEY_SPACE:return true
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
			if key == KEY_E: ask_end_watch(); return true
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

func skip():
	if can_advance_read(): advance_read()
	elif step in ["history","handover"]: super.skip()

func can_advance_read() -> bool:
	if game.is_paused: return false
	if step == "stone_response": return age>=stone_response_ready
	if step == "handover": return stage == 4
	if step == "choice": return age < 9.5
	if step == "threshold": return not buttons_shown
	return step in ["accept","night_entry","sunrise","morning","report","residents","departure","next_gate","ending","result"]

func advance_read():
	if not can_advance_read() or not read_pending.is_empty(): return
	if step=="morning" and morning_video_active:
		if morning_video_skip<0:morning_video_skip=age
		return
	read_pending = step
	read_delay = maxf(.3,WatchPresentation.SCENE_TRANSITION_SECONDS-age if step=="morning" else .3)
	sound.fade(sound.speech,-80,.3)
	note("choice","advance-"+step)

func _advance_read_step():
	match step:
		"handover": _choice()
		"choice": age = 9.5
		"accept": _enter_night()
		"night_entry": _night()
		"sunrise": view.dawn_light = 1; _morning()
		"result": _morning()
		"morning": _report()
		"report":
			var summary_time = _report_summary_time()
			if not ledger_lines.is_empty() and age < summary_time: age = summary_time+ledger_lines.size()*1.5
			else: _residents()
		"residents":
			if resident_waiting_voice:
				resident_waiting_voice = false
				resident_elapsed = 0
			else:
				resident_index += 1
				resident_elapsed = 0
		"stone_response": _after_morning()
		"departure": _next_gate()
		"next_gate": _enter_night()
		"threshold": age = minf(25,(floorf(age/5)+1)*5)
		"ending":
			if ending_done: title()
			elif age < 5: age = 5
			else: age = 5+(floorf((age-5)/8)+1)*8
