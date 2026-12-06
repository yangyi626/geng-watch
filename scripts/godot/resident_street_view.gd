class_name ResidentStreetView
extends Control
## A living street is a composed 2D scene, with no people baked into its plate.
const REPLY_HOLD = 4.0
const RETURN_END = 5.25 # Five return frames (11–15), at four frames per second.
const NIGHT_WORDS = ["一","二","三","四","五","六","七","八","九"]
static func night_word(value) -> String:
	var number = int(value)
	return NIGHT_WORDS[number-1] if number>=1 and number<=NIGHT_WORDS.size() else "未记"
var director: Node
var client: ResidentClient
var data: Dictionary
var street = "jing"
var people: Dictionary = {}
var textures: Dictionary = {}
var labor: Dictionary = {}
var labor_wait: Dictionary = {}
var controls: Array = []
var top: HBoxContainer
var dialogue: Label
var aside: Label
var footer: Label
var selected = ""
var waiting = false
var talk_age = 0.0
var elapsed = 0.0
var visits = 0
var bystander = {}
var bystander_speaker = ""
var bystander_returns: Dictionary = {}
var focus_scale = 1.0
var menu_panel: ColorRect
var pause_was = false
var reply_age = 0.0
var known_before = false
var arrival_started: Dictionary = {}
var fade_age = 0.0
var transition_cover: TextureRect
var poll_age = 0.0
var biography_labels: Dictionary = {}
var mute_tag: Label
var ambience_ducked = false
const STREET_SEA_DB = {"jing":-56.0, "bridge":-42.0, "quay":-29.0, "tower":-36.0, "east":-58.0}
var previous_tower_levels := Vector2.ZERO
var navigation_shade: ColorRect
var entry_age = 0.0
var leaving = false
var scene_layout=ResidentSceneLayout.new()
var hovered=""
var name_label: Label
var leave_tween: Tween
var social_view: ResidentSocialView
const PROP_FILES = {"medicine_package":"medicine","charcoal_gift":"charcoal","warm_bowl":"bowl_warm","cold_bowl":"bowl_cold","fresh_fish":"fish","folded_note":"note","gardenias":"flower","drum_wedge":"wedge"}
func setup(host: Node,connection: ResidentClient):
	director=host;client=connection;data=ResidentState.profiles()
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/street_edges.gdshader")
	material = ink
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	navigation_shade=ColorRect.new();navigation_shade.color=Color(0,0,0,.36);navigation_shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(navigation_shade)
	for p in data.people: people[p.id]=p
	client.updated.connect(func(_world): if visible: _rebuild())
	client.answered.connect(_answered)
	top=HBoxContainer.new();add_child(top);top.add_theme_constant_override("separation",12)
	for st in data.streets:
		var id=str(st.id)
		var b=_button(st.name,func():change_street(id));top.add_child(b)
	top.add_child(_button("全镇",_show_town))
	top.add_child(_button("街坊日记",show_diary))
	top.add_child(_button("歇息 · 备更",leave))
	dialogue=_label(26);aside=_label(21);footer=_label(17)
	mute_tag=_label(17);mute_tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	name_label=_label(18);name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;name_label.hide()
	for l in [dialogue,aside]:l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	footer.modulate.a=.65
	menu_panel=ColorRect.new();menu_panel.color=Color(0,0,0,.58);menu_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(menu_panel);move_child(menu_panel,0)
	social_view=ResidentSocialView.new();add_child(social_view);social_view.setup(self)
	social_view.z_index=1
	transition_cover=TextureRect.new()
	transition_cover.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	transition_cover.stretch_mode=TextureRect.STRETCH_SCALE
	transition_cover.mouse_filter=Control.MOUSE_FILTER_IGNORE
	transition_cover.z_index=100
	add_child(transition_cover)
	transition_cover.hide()
	hide()
func _label(size: int) -> Label:
	var l=Label.new();l.set_meta("base_size",size);l.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"));l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",Color("e8dfcc"));l.add_theme_color_override("font_shadow_color",Color(0,0,0,.9));l.add_theme_constant_override("shadow_offset_x",1);l.add_theme_constant_override("shadow_offset_y",2);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(l);return l
func _button(label: String,callback: Callable) -> Button:
	var b=Button.new();b.text=label;b.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"));b.add_theme_font_size_override("font_size",19);b.add_theme_color_override("font_color",Color("e5d3ac"));b.pressed.connect(callback);return b
func open():
	open_street("jing")
func _show_town():
	if director.has_method("show_town"):director.show_town()
	else:show_diary() # Keep the entry valid before the dependent overview PR.
func open_from_town(id: String):
	open_street(id)
func hide_for_town():
	cancel_transition()
	if is_instance_valid(social_view):social_view.cancel()
	waiting=false;selected="";dialogue.text="";aside.text="";bystander={}
	bystander_speaker="";bystander_returns.clear()
	stop_labor()
	director.sound.tower_levels(previous_tower_levels.x,previous_tower_levels.y,.65)
	hide()
func open_street(id: String):
	# Independent navigation entry for the town overview. It selects a place,
	# not a simulated walk or a new world event.
	if not data.streets.any(func(st):return st.id==id):return
	if visible:change_street(id);return
	previous_tower_levels = Vector2(director.sound.sea_level,director.sound.wind_level)
	show();entry_age=0;modulate.a=0;leaving=false;visits=0;selected="";waiting=false;dialogue.text="";aside.text="";fade_age=0;_clear_transition_frame();change_street(id)
func leave():
	if not visible or leaving:return
	leaving=true;waiting=false;selected="";stop_labor();client.shutdown()
	if is_instance_valid(social_view):social_view.cancel()
	director.sound.tower_levels(previous_tower_levels.x,previous_tower_levels.y,.65)
	leave_tween=create_tween();leave_tween.tween_property(self,"modulate:a",0.0,.65)
	leave_tween.tween_callback(func():
		if visible and director.step=="street":_clear_transition_frame();hide();director.finish_streets())
func cancel_transition():
	if leave_tween and leave_tween.is_valid():leave_tween.kill()
	_clear_transition_frame()
	leaving=false
func change_street(id: String):
	if not visible:return
	if not data.streets.any(func(st):return st.id==id):return
	_hold_transition_frame()
	if is_instance_valid(social_view):social_view.cancel()
	fade_age=0
	# The active interaction may already be billed. Let it finish, then the
	# client's pending visit uses its committed revision for the new street.
	waiting=false;selected="";hovered="";dialogue.text="";aside.text="";bystander={};focus_scale=1.0
	bystander_speaker="";bystander_returns.clear()
	stop_labor();street=id;visits+=1
	ambience_ducked=false
	_mix_street(1.0)
	client.visit(street)
	_rebuild()
	queue_redraw()
func _clear_transition_frame():
	if not is_instance_valid(transition_cover):return
	transition_cover.hide()
	transition_cover.texture=null
func _hold_transition_frame():
	# Keep precisely what was on screen, including the chosen peace/breach
	# painting, actors, windows, props and visible words. Never substitute a
	# naked peaceful plate. The single texture lives only for this transition.
	if visits==0:
		_clear_transition_frame()
		return
	var rendered=get_viewport().get_texture().get_image()
	if rendered==null or rendered.is_empty():
		_clear_transition_frame()
		return
	transition_cover.texture=ImageTexture.create_from_image(rendered)
	transition_cover.position=Vector2.ZERO
	transition_cover.size=get_viewport_rect().size
	transition_cover.modulate.a=1
	transition_cover.show()
func _mix_street(seconds: float):
	var duck = -2.5 if ambience_ducked else 0.0
	director.sound.tower_levels(float(STREET_SEA_DB[street])+duck,-30.0+duck,seconds)
func _rebuild():
	if not visible or client.world.is_empty():return
	var focused=get_viewport().gui_get_focus_owner()
	var focused_id=str(focused.get_meta("resident_id","")) if focused in controls else ""
	var reusable={}
	for b in controls:reusable[str(b.get_meta("resident_id"))]=b
	controls.clear()
	for id in people:
		var p: Dictionary=people[id]
		if p.street_id!=street:continue
		var state: Dictionary=client.world.people.get(id,{})
		if state.get("reaction",{}).get("gesture","")=="greet" and state.get("alive",false):
			var key=_arrival_key(id)
			if not arrival_started.has(key):arrival_started[key]=elapsed+.35+float(controls.size())*.18
		var alive=client.world.people.get(id,{}).get("alive",false)
		if id=="chen" and client.world.night not in [3,5,7,8]:continue
		var b: Button=reusable.get(id)
		reusable.erase(id)
		if not is_instance_valid(b):
			b=_button("",func():select_person(id))
			b.mouse_entered.connect(func():hovered=id)
			b.mouse_exited.connect(func():
				if hovered==id:hovered="")
			b.focus_entered.connect(func():hovered=id)
			b.focus_exited.connect(func():
				if hovered==id:hovered="")
			var focus=StyleBoxFlat.new();focus.bg_color=Color(0,0,0,0);focus.border_color=Color(.82,.68,.43,.7);focus.set_border_width_all(1);focus.set_corner_radius_all(5);b.add_theme_stylebox_override("focus",focus)
			b.flat=true;b.add_theme_color_override("font_disabled_color",Color("8a8275"));b.add_theme_font_size_override("font_size",17)
			b.set_meta("resident_id",id)
			add_child(b)
		b.tooltip_text=p.name if alive else p.name+" · 灯已熄"
		b.disabled=not alive
		controls.append(b)
		if alive:_start_labor(id)
		elif labor.has(id):labor[id].stop();labor[id].queue_free();labor.erase(id);labor_wait.erase(id)
	for b in reusable.values():b.queue_free()
	# Only a removed/dead target moves focus. Polling leaves the same live
	# Button (and its explicit approach signal for social scenes) intact.
	if focused_id!="" and not controls.any(func(b):return b.get_meta("resident_id")==focused_id and not b.disabled):
		top.get_child(0).grab_focus()
	footer.text="第"+night_word(client.world.night)+"夜之后的清晨　　"+("晨光渐明，歇息后再上鼓楼。" if visits>=4 else "循着熟悉的声响，走近一些。")
func _start_labor(id: String):
	if labor.has(id):return
	var sound=str(people[id].sound)
	if sound=="" or not director.resources.has(sound):return
	var player=AudioStreamPlayer.new();player.stream=director.resources[sound].duplicate();player.bus="Ambience";player.volume_db=-25;add_child(player)
	var bus="ResidentLabor_"+id
	if AudioServer.get_bus_index(bus)<0:
		AudioServer.add_bus();AudioServer.set_bus_name(AudioServer.bus_count-1,bus);AudioServer.set_bus_send(AudioServer.get_bus_index(bus),"Ambience");var f=AudioEffectLowPassFilter.new();f.cutoff_hz=20000;AudioServer.add_bus_effect(AudioServer.get_bus_index(bus),f)
	player.bus=bus
	# Recordings always retain their original speed and pitch. A slower work
	# rate inserts quiet time between complete takes, never stretches a take.
	player.pitch_scale=1.0
	labor[id]=player;labor_wait[id]=0.0
	player.finished.connect(func():
		if labor.get(id)==player:labor_wait[id]=_labor_gap(id,player))
	if _labor_available(id) and not director.game.is_paused and not _stopped(id):player.play()
func stop_labor():
	for p in labor.values():
		if is_instance_valid(p) and p.playing:
			var fade=create_tween();fade.tween_property(p,"volume_db",-80.0,.65);fade.tween_callback(p.queue_free)
		elif is_instance_valid(p):p.queue_free()
	labor.clear();labor_wait.clear()
func _labor_available(id: String) -> bool:
	return visible and not leaving and people.has(id) and people[id].street_id==street and client.world.people.get(id,{}).get("alive",false)
func _labor_gap(id: String,player: AudioStreamPlayer) -> float:
	# A complete recording followed by this rest gives the requested slower
	# event density. Fast animation never forces an audio sample above pitch1.
	var rate=clampf(float(client.world.people.get(id,{}).get("labor_rate",1.0)),.5,1.0)
	return player.stream.get_length()*(1.0/rate-1.0) if player.stream else 0.0
func _arrival_key(id: String) -> String:
	return str(client.world.get("run_id",""))+":"+ResidentState.signature(client.world.get("history",[]))+":"+id
func _arrival_frame(id: String) -> int:
	if id==selected or client.world.people.get(id,{}).get("demeanor","")!="attentive_warm":return -1
	var key=_arrival_key(id)
	if not arrival_started.has(key):return -1
	var t=elapsed-float(arrival_started[key])
	if t<0 or t>=RETURN_END:return -1
	if t<.75:return mini(8,4+int(t*6))
	if t<REPLY_HOLD:return 8
	return mini(15,11+int((t-REPLY_HOLD)*4))
func _grief_pause(id: String) -> bool:
	var reaction: Dictionary=client.world.people.get(id,{}).get("reaction",{})
	return reaction.get("gesture","")=="quiet_pause" and fmod(_actor_time(id),12)<3
func _actor_time(id: String) -> float:
	# Identity supplies a stable phase; never reroll when streets are revisited.
	return elapsed+float(posmod(id.hash(),997))/113.0
func _stopped(id: String) -> bool:
	if is_instance_valid(social_view) and social_view.listens(id):return true
	if _bystander_frame(id)>=0:return true
	var mood=str(client.world.people.get(id,{}).get("demeanor","working_calm"))
	return _grief_pause(id) or _arrival_frame(id)>=0 or (selected==id and _reply_pose_active() and mood!="guarded_cold" and known_before)
func _update_bystander_pose():
	var active=str(bystander.get("resident_id","")) if aside.text!="" else ""
	if active!=bystander_speaker:
		if bystander_speaker!="":bystander_returns[bystander_speaker]=elapsed
		bystander_speaker=active
		bystander_returns.erase(active)
	for id in bystander_returns.keys():
		if elapsed-float(bystander_returns[id])>=RETURN_END-REPLY_HOLD:bystander_returns.erase(id)
func _bystander_frame(id: String) -> int:
	if id==bystander_speaker and id!="":return 8
	if bystander_returns.has(id):return mini(15,11+int((elapsed-float(bystander_returns[id]))*4))
	return -1
func _reply_pose_active() -> bool:
	return waiting or reply_age<(REPLY_HOLD if director.game.settings.reduced_motion else RETURN_END)
func select_person(id: String):
	if waiting or client.busy or not client.world.people.get(id,{}).get("alive",false):return
	if is_instance_valid(social_view):social_view.interrupt()
	selected=id;waiting=true;talk_age=0;reply_age=0;dialogue.text="";aside.text="";bystander={}
	var mood=str(client.world.people[id].demeanor)
	known_before=client.world.people[id].get("demeanor_known",false)
	if mood!="guarded_cold" and known_before and labor.has(id):labor[id].stop()
	if mood!="guarded_cold" and known_before and director.resources.has("harbor_plank"):director.sound.effect("harbor_plank",-24,true)
	if not client.interact(id):waiting=false;selected=""
func _answered(response: Dictionary):
	if response.has("biography"):
		var label=biography_labels.get(response.get("resident_id"))
		if is_instance_valid(label):label.text=str(response.biography)
		return
	if not visible:return
	if response.get("resident_id")!=selected or not waiting:return
	waiting=false;reply_age=0
	dialogue.text=people[selected].name+"："+str(response.get("speech",""))
	bystander=response.get("bystander_reaction",{})
	queue_redraw()
func show_diary():
	director.game._modal("resident-diary","街坊 · 灯火与旧事")
	var body=director.game.overlay_body
	biography_labels.clear()
	var scenes: Array=client.world.get("social_archive",client.world.get("social_scenes",[])).duplicate(true)
	for record in client.social_records:
		if not scenes.any(func(item):return item.get("id")==record.get("id")):scenes.append(record)
	if not scenes.is_empty():
		director.game._text(body,"街边听闻",27,director.game.GOLD)
		for event in scenes:
			if not event is Dictionary or not event.get("lines") is Array:continue
			var source="联网生成的交谈" if event.get("mode")=="live" else "离线预写的街坊片段"
			director.game._text(body,source+" · "+str(event.get("source","同处一地的交谈")),18,director.game.MUTED)
			for line in event.lines:
				if line is Dictionary and people.has(line.get("resident_id")):
					director.game._text(body,people[line.resident_id].name+"："+str(line.get("speech","")),20)
	var atlas=ResidentLanternMap.new();atlas.setup(data,client.world);body.add_child(atlas)
	for st in data.streets:
		director.game._text(body,st.name,27,director.game.GOLD)
		for p in data.people:
			if p.street_id!=st.id:continue
			var alive=client.world.people.get(p.id,{}).get("alive",false)
			var cover=_texture("res://assets/art/streets/diary/diary_"+p.id+".png")
			if cover:
				var picture=TextureRect.new();picture.texture=cover;picture.custom_minimum_size=Vector2(96,96);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;body.add_child(picture)
			director.game._text(body,p.name+("" if alive else " · 灯已熄"),23)
			for entry in client.world.diaries.get(p.id,[]):
				director.game._text(body,"旧页 · "+entry.text if entry.get("night")==null else "第%s夜 · %s"%[night_word(entry.night),entry.text],19,director.game.MUTED)
			if alive and client.world.night>0 and not client.world.diaries.get(p.id,[]).any(func(entry):return entry.get("night")==client.world.night):
				director.game._text(body,"（这一天，%s没有留下字。）"%p.name,19,director.game.MUTED)
			var id=str(p.id)
			var biography=Label.new();biography.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;biography.add_theme_font_size_override("font_size",22);body.add_child(biography);biography_labels[id]=biography
			if client.world.night>=9:director.game._button(body,"翻阅"+p.name+"的九夜小传",func():client.biography(id))
	for t in client.world.transfers:
		if t.stage=="placed" and t["from"] in people and t.to in people:
			director.game._text(body,"第%s夜后 · %s留给%s一份%s"%[night_word(t.created_night),people[t["from"]].name,people[t.to].name,{"medicine_package":"草药","fresh_fish":"鲜鱼","charcoal_gift":"炭"}.get(t.prop,"东西")],19)
func _process(delta):
	if not visible or client.world.is_empty():return
	if director.game.is_paused:
		if not pause_was:
			pause_was=true
			for player in labor.values():player.stream_paused=true
		return
	if pause_was:
		pause_was=false
		for player in labor.values():player.stream_paused=false
	elapsed+=delta;talk_age+=delta;fade_age+=delta
	entry_age+=delta
	if not leaving:modulate.a=clampf(entry_age/1.2,0,1)
	if not waiting:reply_age+=delta
	poll_age+=delta
	if poll_age>=10 and not waiting:poll_age=0;client.poll_world()
	var s=get_viewport_rect().size
	if transition_cover.visible:
		transition_cover.size=s
		transition_cover.modulate.a=1-clampf(fade_age/WatchPresentation.SCENE_TRANSITION_SECONDS,0,1)
		if fade_age>=WatchPresentation.SCENE_TRANSITION_SECONDS:_clear_transition_frame()
	navigation_shade.size=Vector2(s.x,s.y*.17)
	top.position=s*Vector2(.025,.025);top.size=s*Vector2(.95,.065)
	dialogue.position=s*Vector2(.12,.86);dialogue.size=s*Vector2(.76,.08)
	aside.position=s*Vector2(.16,.94);aside.size=s*Vector2(.68,.06)
	footer.position=s*Vector2(.025,.12);footer.size=s*Vector2(.9,.04)
	mute_tag.position=s*Vector2(.80,.12);mute_tag.size=s*Vector2(.17,.04);mute_tag.text="静音 · M 恢复" if director.game.settings.mute else ""
	for label in [dialogue,aside,footer,mute_tag]:label.add_theme_font_size_override("font_size",roundi(int(label.get_meta("base_size"))*(1.2 if director.game.settings.large_text else 1.0)))
	menu_panel.color=Color(0,0,0,.40);menu_panel.position=s*Vector2(0,.85);menu_panel.size=s*Vector2(1,.15);menu_panel.visible=selected!=""
	for b in controls:
		var id=str(b.get_meta("resident_id"))
		var hit=scene_layout.hit_rectangle(id)
		b.position=scene_layout.project(hit.position,s,focus_scale)
		b.size=hit.size*scene_layout.scale_for(s)*focus_scale
	var named=hovered if hovered!="" else selected
	name_label.visible=named!="" and people.has(named)
	if name_label.visible:
		var hit=scene_layout.hit_rectangle(named)
		name_label.text=people[named].name
		name_label.position=scene_layout.project(Vector2(hit.get_center().x,hit.position.y-30),s,focus_scale)-Vector2(70,0)
		name_label.size=Vector2(140,28)
	var motion=not director.game.settings.reduced_motion and not director.game.settings.low_quality
	var mood=str(client.world.people.get(selected,{}).get("demeanor","working_calm"))
	var duck=selected!="" and mood!="guarded_cold" and known_before and (waiting or reply_age<4)
	if not leaving and duck!=ambience_ducked:
		ambience_ducked=duck
		_mix_street(.5)
	focus_scale=move_toward(focus_scale,1.035 if selected!="" and mood!="guarded_cold" and known_before and motion else 1,delta*.02)
	dialogue.modulate.a=minf(1,reply_age/.5) if not waiting else 0
	if not waiting and not bystander.is_empty() and reply_age>maxf(2.5,dialogue.text.length()/7.0)+.8:
		var id=str(bystander.get("resident_id",""))
		if people.has(id) and client.world.people[id].alive:aside.text=people[id].name+"："+str(bystander.get("aside",""))
	if not waiting and selected!="":
		var reply_hold=maxf(7,float(dialogue.text.length())/5+float(aside.text.length())/5+2)
		if reply_age>reply_hold:
			dialogue.modulate.a=1-clampf((reply_age-reply_hold)/.6,0,1)
			aside.modulate.a=dialogue.modulate.a
			if reply_age>=reply_hold+.6:selected="";dialogue.text="";aside.text="";bystander={};aside.modulate.a=1
	_update_bystander_pose()
	for id in labor:
		var p: AudioStreamPlayer=labor[id];var st: Dictionary=client.world.people[id]
		var closed=st.get("window","open")=="closed";var half=st.get("window","open")=="half"
		var volume=(-18 if closed else (-15 if half else -12))+float(st.get("labor_gain",0.0))
		var listening_stop=(is_instance_valid(social_view) and social_view.listens(id)) or _bystander_frame(id)>=0
		p.volume_db=move_toward(p.volume_db,-80 if listening_stop else volume,delta*(180 if listening_stop else 35))
		p.pitch_scale=1.0
		var f=AudioServer.get_bus_effect(AudioServer.get_bus_index(p.bus),0)
		f.cutoff_hz=move_toward(f.cutoff_hz,1500 if closed else (5000 if half else 20000),delta*50000)
		if not _labor_available(id):p.stop();continue
		if listening_stop:
			if p.volume_db<=-60:p.stop()
		elif _stopped(id):p.stop()
		elif not p.playing:
			# The surrounding pause return and stop guards freeze this rest;
			# no Timer/finished callback can restart labor in a hidden scene.
			labor_wait[id]=maxf(0,float(labor_wait.get(id,0.0))-delta)
			if labor_wait[id]<=0:p.play()
	queue_redraw()
func _position(p: Dictionary,s: Vector2) -> Vector2:
	var point=scene_layout.actor(p.id).foot
	return scene_layout.project(Vector2(point[0],point[1]),s,focus_scale)
func _texture(path: String):
	if not textures.has(path):textures[path]=load(path) if ResourceLoader.exists(path) else null
	return textures[path]
func _actor_frame(id: String) -> int:
	var state: Dictionary=client.world.people[id]
	var mood=str(state.demeanor)
	var actor_time=_actor_time(id)
	var frame=int(fmod(actor_time*4*float(state.get("labor_rate",1.0)),4))
	if mood=="anxious_watchful":frame=6+int(fmod(actor_time*1.5,4))
	# Lowered return poses and a quiet work cadence distinguish mourning from
	# listening (frame 8). Even grief pauses return to slow daily movement.
	if _grief_pause(id):frame=11+int(fmod(actor_time*.7,2))
	if _arrival_frame(id)>=0:frame=_arrival_frame(id)
	if id==selected and mood!="guarded_cold" and _reply_pose_active():frame=mini(8,int(talk_age*6)+4) if waiting else (8 if reply_age<REPLY_HOLD else mini(15,11+int((reply_age-REPLY_HOLD)*4)))
	if _bystander_frame(id)>=0:frame=_bystander_frame(id)
	if director.game.settings.reduced_motion:frame=8 if (id==selected and mood!="guarded_cold" and _reply_pose_active()) or _arrival_frame(id)>=0 else (11 if _grief_pause(id) else 0)
	if director.game.settings.reduced_motion and _bystander_frame(id)>=0:frame=8 if id==bystander_speaker else 11
	if id!=selected and is_instance_valid(social_view) and social_view.listens(id):frame=social_view.pose_frame(id)
	return frame
func _paint_actor(id: String,tex: Texture2D,parts: Array):
	var rect=scene_layout.rectangle(id)
	var frame=_actor_frame(id)
	var frame_origin=Vector2(frame%4,int(frame/4))
	var tint = Color(.84,.88,.93) if scene_layout.actor(id).has("clip") else Color(.94,.96,.98)
	tint.a = clampf(fade_age,0,1)
	for polygon in parts:
		var uv=PackedVector2Array()
		for point in polygon:
			var relative=(point-rect.position)/rect.size
			if scene_layout.actor(id).get("mirror",false):relative.x=1-relative.x
			uv.append((frame_origin+relative)/4.0)
		draw_polygon(polygon,PackedColorArray([tint]),uv,tex)
func _paint_plate_polygon(plate: Texture2D,points: Array):
	var polygon=scene_layout.polygon(points)
	var uv=PackedVector2Array()
	for point in polygon:uv.append(point/ResidentSceneLayout.CANVAS)
	draw_polygon(polygon,PackedColorArray([Color.WHITE]),uv,plate)
func _draw():
	if not visible:return
	var s=get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO,s),Color("11191f"))
	var scale=scene_layout.scale_for(s)*focus_scale
	draw_set_transform(scene_layout.origin_for(s,focus_scale),0,Vector2.ONE*scale)
	var canvas=Rect2(Vector2.ZERO,ResidentSceneLayout.CANVAS)
	var mourning = data.people.any(func(p):return p.street_id==street and client.world.people.has(p.id) and not client.world.people[p.id].alive) if not client.world.is_empty() else false
	var plate=_texture("res://assets/art/streets/"+street+("_breach.jpg" if mourning else "_peace.jpg"))
	if not plate:plate=_texture("res://assets/art/streets/"+street+"_peace.jpg")
	if plate:draw_texture_rect(plate,canvas,false)
	if client.world.is_empty():return
	for id in scene_layout.ordered(street):
		if not client.world.people[id].alive:continue
		if id=="chen" and client.world.night not in [3,5,7,8]:continue
		if id in ["qiu","a-qing","yue"] and client.world.people[id].get("window","open")=="closed":continue
		var tex=_texture("res://assets/art/streets/people/"+id+"_sheet.png")
		if not tex:continue
		var p=scene_layout.actor(id)
		if not p.has("clip"):
			var foot=Vector2(p.foot[0],p.foot[1])
			var width=float(p.size)*.30
			for i in range(4,0,-1):
				draw_set_transform(scene_layout.origin_for(s,focus_scale)+(foot-Vector2(0,2))*scale,0,Vector2(scale,scale*.12))
				draw_circle(Vector2.ZERO,width*.5*i/4.0,Color(.02,.04,.06,.075*clampf(fade_age,0,1)))
			draw_set_transform(scene_layout.origin_for(s,focus_scale),0,Vector2.ONE*scale)
		_paint_actor(id,tex,scene_layout.visible_parts(id))
		for foreground in scene_layout.data.streets[street].foreground:
			if foreground.after==id and plate:_paint_plate_polygon(plate,foreground.polygon)
		if p.has("over_counter"):
			_paint_actor(id,tex,scene_layout.over_counter(id))
		for prop in client.world.people[id].get("props",[]):
			var key=PROP_FILES.get(prop,"")
			var item=_texture("res://assets/art/streets/props/prop_"+key+".png")
			var surface=_prop_surface(people[id].anchor,prop)
			if item:draw_texture_rect(item,surface,false)
	if street=="bridge" and client.world.people["a-qing"].get("window","open")=="closed":
		var patch=_texture("res://assets/art/streets/layers/bridge_window_closed.png")
		if patch:draw_texture_rect(patch,canvas,false)
	if street=="quay" and not client.world.people.lin.alive:
		var patch=_texture("res://assets/art/streets/layers/quay_stall_closed.png")
		if patch:draw_texture_rect(patch,canvas,false)
	if street=="jing":
		var mode=client.world.people.get("qiu",{}).get("window","open")
		if mode in ["half","closed"]:
			var patch=_texture("res://assets/art/streets/layers/jing_window_"+mode+".png")
			if patch:draw_texture_rect(patch,canvas,false)

	for t in client.world.transfers:
		if t.stage in ["interrupted","in_transit"]:continue
		var holder=str(t.get("holder",""));var anchor=holder
		if people.has(holder):
			if people[holder].street_id!=street:continue
			anchor=people[holder].anchor
		else:
			var matches=data.people.filter(func(p):return p.anchor==anchor and p.street_id==street)
			if matches.is_empty():continue
		var key=PROP_FILES.get(t.prop,"");var texture=_texture("res://assets/art/streets/props/prop_"+key+".png")
		if texture:draw_texture_rect(texture,_prop_surface(anchor,t.prop),false)

func _prop_surface(anchor: String,prop: String) -> Rect2:
	var surfaces=scene_layout.data.surfaces.get(anchor,{})
	var surface=surfaces.get(prop,surfaces.get("default",{"point":[0,0],"size":0}))
	var point=Vector2(surface.point[0],surface.point[1])
	var side=float(surface.size)
	return Rect2(point-Vector2.ONE*side*.5,Vector2.ONE*side)
