extends RefCounted
## UI-only deterministic player. Never edits story outcomes or trust.
var o: WatchDirector
var route: Dictionary
var route_id = ""
var done = {}
var actions: Array = []
var choice_clock = {}
var last_activity = -1.0
var last_hover = ""

func setup(director: WatchDirector, id: String):
	o = director
	route_id = id
	route = JSON.parse_string(FileAccess.get_file_as_string("res://data/director_routes.json"))[id]
	for i in range(100):
		var seed_text = "director-v7-sample-%d"%i
		if DirectorRules.create(seed_text).variant6 == route.variant6: o.seed_override = seed_text; break

func once(key: String) -> bool:
	if done.has(key): return false
	done[key] = true
	return true

func action(id: String):
	actions.append({"at":o.sound.clock,"step":o.step,"night":o.run.get("night",0),"night_second":o.night_elapsed,"action":id})

func button(text: String, parent: Control) -> bool:
	for b in parent.get_children():
		if b is Button and b.text == text and b.is_visible_in_tree() and not b.disabled:
			b.grab_focus()
			b.pressed.emit()
			action(text)
			return true
	return false

func tick():
	if not o.load_done: return
	match o.step:
		"title":
			if o.age >= 2 and once("new"): button("入 夜",o.view.menu_actions)
		"invitation":
			if o.age >= 2 and once("light"): o.touch_light(); action("轻触，开始")
		"handover":
			if o.stage in [1,2] and o.buttons_shown and o.view.actions.visible:
				var key = "handover-%d"%o.stage
				if not choice_clock.has(key): choice_clock[key] = o.sound.clock
				var t = o.sound.clock-choice_clock[key]
				if t >= 1.5 and once(key+"-replay"): button("再听一遍",o.view.actions)
				if t >= (10.5 if o.stage == 1 else 7) and once(key+"-ack"): button("我听清了",o.view.actions)
			elif o.stage == 3 and o.flags.has("scene_ready") and o.sound.speaking.is_empty() and o.stage_age >= o.sound.duration("chen_04_stick")+2.5 and once("trial"):
				o.strike(); action("轻触鼓沿，试试手感")
		"choice":
			if o.age >= 11 and once("consent"): button("我 不 接 。" if route_id == "refused" else "我 接 。",o.view.actions)
		"night": _night()
		"well_choice":
			if o.age >= 3 and once("well"): button("下鼓楼救人" if route.rescue else "守在鼓前",o.view.actions)
		"stone":
			var key = "stone-%d"%o.outcome.night
			if o.age >= 5 and once(key):
				var buttons = o.view.actions.get_children()
				button(buttons[0 if route.teach else 1].text,o.view.actions)
		"town":
			if o.age>=3:
				var key="%d"%o.outcome.night
				if once("town-visit-"+key):
					o.town_view.leave_to(func():o.enter_town_street("jing"));action("全镇 · 进入井巷")
				elif done.has("street-return-"+key) and once("town-rest-"+key):
					o.town_view.leave_to(Callable(o,"leave_town"));action("全镇 · 歇息备更")
				if OS.get_environment("GENG_DIRECTOR_FAST")=="1" and o.town_view.transition and o.town_view.transition.is_valid():o.town_view.transition.custom_step(.7)
		"street":
			if o.age>=3 and once("street-return-%d"%o.outcome.night):button("全镇",o.street_view.top)
		"next_gate":
			if o.age >= 10 and once("gate-%d"%o.run.night): button("入　夜",o.view.actions)
		"threshold":
			if o.age >= 28 and once("last-gate"): button("我 放 手 。" if route_id == "abandoned" else "我 守 。",o.view.actions)

func _night():
	var n = int(o.run.night)
	if n == 1 and o.lesson_pending:
		var key = "lesson-%d"%o.cue_index
		if not choice_clock.has(key): choice_clock[key] = o.sound.clock
		var t = o.sound.clock-choice_clock[key]
		if o.cue_index == 2 and t >= o.sound.duration(o.latest_cue)+1 and once(key+"-replay"): button("再听一遍",o.view.actions)
		var wait = o.sound.duration(o.latest_cue)+1.5+(o.sound.duration(o.latest_cue)+1 if o.cue_index == 2 else 0)
		if t >= wait and once(key+"-ack"): button("我听到了" if o.cue_index == 4 else "我听清了",o.view.actions)
	if n > 1 and not o.rescue:
		var demonstrate_sleep = route_id == "unfinished" and n in [3,8] and o.night_elapsed < 36
		if not demonstrate_sleep and o.sound.clock-last_activity >= 9:
			o.activity()
			last_activity = o.sound.clock
		# Each first clue is approached after hearing it, with the naturally
		# recurring environmental channels continuing underneath.
		for direction in o.latest:
			var cue = o.latest[direction]
			var key = "focus-%d-%s-%s"%[n,direction,cue.sound]
			if not demonstrate_sleep and o.night_elapsed-cue.at >= o.sound.duration(cue.sound)+1 and direction in o.night_data.directions and once(key):
				button(o.LABELS[direction],o.dv)
		if n == 3 and route_id in ["legacy","hearth"] and o.night_elapsed >= 20 and not done.has("moon"):
			o.hover_direction = "town"
			if o.dv.moon_button.visible:
				o.borrow_moon(); action("借月光（第三夜免费）");done.moon = true
	if n <= route.alarms.size() and route.alarms[n-1] and not o.rescue and o.view.drum_enabled and o.sound.speaking.is_empty() and not o.lesson_pending and not o.explanation_pending and o.view.remaining <= (4 if n == 1 else 8) and once("alarm-%d"%n):
		o.strike(); action("敲鼓")
