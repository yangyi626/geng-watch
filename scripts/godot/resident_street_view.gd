class_name ResidentStreetView
extends Control
## A living street is a composed 2D scene, with no people baked into its plate.
var director: Node
var client: ResidentClient
var data: Dictionary
var street = "jing"
var people: Dictionary = {}
var textures: Dictionary = {}
var props: Dictionary = {}
var patches: Dictionary = {}
var labor: Dictionary = {}
var masks: Dictionary = {}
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
var focus_scale = 1.0
var menu_panel: ColorRect
var pause_was = false
var reply_age = 0.0
var known_before = false
var fade_age = 0.0
var old_street: Texture2D
var poll_age = 0.0
var biography_labels: Dictionary = {}
var mute_tag: Label
var ambience_ducked = false
var navigation_shade: ColorRect
var entry_age = 0.0
var leaving = false
var leave_tween: Tween
const PROP_FILES = {"medicine_package":"medicine","charcoal_gift":"charcoal","warm_bowl":"bowl_warm","cold_bowl":"bowl_cold","fresh_fish":"fish","folded_note":"note","gardenias":"flower","drum_wedge":"wedge"}
func setup(host: Node,connection: ResidentClient):
	director=host;client=connection;data=ResidentState.profiles()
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
	top.add_child(_button("街坊日记",show_diary))
	top.add_child(_button("歇息 · 备更",leave))
	dialogue=_label(26);aside=_label(21);footer=_label(17)
	mute_tag=_label(17);mute_tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for l in [dialogue,aside]:l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	footer.modulate.a=.65
	menu_panel=ColorRect.new();menu_panel.color=Color(0,0,0,.58);menu_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(menu_panel);move_child(menu_panel,0)
	hide()
func _label(size: int) -> Label:
	var l=Label.new();l.set_meta("base_size",size);l.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"));l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",Color("e8dfcc"));l.add_theme_color_override("font_shadow_color",Color(0,0,0,.9));l.add_theme_constant_override("shadow_offset_x",1);l.add_theme_constant_override("shadow_offset_y",2);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(l);return l
func _button(label: String,callback: Callable) -> Button:
	var b=Button.new();b.text=label;b.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"));b.add_theme_font_size_override("font_size",19);b.add_theme_color_override("font_color",Color("e5d3ac"));b.pressed.connect(callback);return b
func open():
	show();entry_age=0;modulate.a=0;leaving=false;visits=0;selected="";waiting=false;dialogue.text="";aside.text="";fade_age=0;old_street=null;change_street("jing")
	director.sound.tower_levels(-20,-30,1)
func leave():
	if not visible or leaving:return
	leaving=true;waiting=false;selected="";stop_labor();client.shutdown()
	leave_tween=create_tween();leave_tween.tween_property(self,"modulate:a",0.0,.65)
	leave_tween.tween_callback(func():
		if visible and director.step=="street":hide();director.finish_streets())
func cancel_transition():
	if leave_tween and leave_tween.is_valid():leave_tween.kill()
	leaving=false
func change_street(id: String):
	if not visible:return
	old_street=_texture("res://assets/art/streets/"+street+"_peace.jpg") if visits>0 else null
	fade_age=0
	if waiting: client.shutdown();client.live=false
	waiting=false;selected="";dialogue.text="";aside.text="";bystander={};focus_scale=1.0
	stop_labor();street=id;visits+=1
	client.visit(street)
	_rebuild()
	queue_redraw()
func _rebuild():
	if not visible or client.world.is_empty():return
	for b in controls:b.queue_free()
	controls.clear()
	var taken={}
	for id in people:
		var p: Dictionary=people[id]
		if p.street_id!=street:continue
		var alive=client.world.people.get(id,{}).get("alive",false)
		if id=="chen" and client.world.night not in [3,5,7,8]:continue
		var b=_button(p.name if alive else "·",func():select_person(id))
		b.disabled=not alive
		b.flat=true;b.add_theme_color_override("font_disabled_color",Color("8a8275"));b.add_theme_font_size_override("font_size",17)
		b.set_meta("resident_id",id);b.set_meta("anchor",p.anchor);b.set_meta("pair_offset",int(taken.get(p.anchor,0)));taken[p.anchor]=int(taken.get(p.anchor,0))+1
		add_child(b);controls.append(b)
		if alive:_start_labor(id)
		elif labor.has(id):labor[id].stop();labor[id].queue_free();labor.erase(id)
	footer.text="清晨 · "+str(client.world.night)+"　　"+("晨光渐明，歇息后再上鼓楼。" if visits>=4 else "循着熟悉的声响，走近一些。")
func _start_labor(id: String):
	if labor.has(id):return
	var sound=str(people[id].sound)
	if sound=="" or not director.resources.has(sound):return
	var player=AudioStreamPlayer.new();player.stream=director.resources[sound].duplicate();player.bus="Ambience";player.volume_db=-25;add_child(player)
	var bus="ResidentLabor_"+id
	if AudioServer.get_bus_index(bus)<0:
		AudioServer.add_bus();AudioServer.set_bus_name(AudioServer.bus_count-1,bus);AudioServer.set_bus_send(AudioServer.get_bus_index(bus),"Ambience");var f=AudioEffectLowPassFilter.new();f.cutoff_hz=20000;AudioServer.add_bus_effect(AudioServer.get_bus_index(bus),f)
	player.bus=bus
	labor[id]=player
	player.finished.connect(func(): if visible and labor.get(id)==player and not _stopped(id): player.play())
	if not _stopped(id):player.play()
func stop_labor():
	for p in labor.values():
		if is_instance_valid(p) and p.playing:
			var fade=create_tween();fade.tween_property(p,"volume_db",-80.0,.65);fade.tween_callback(p.queue_free)
		elif is_instance_valid(p):p.queue_free()
	labor.clear()
func _stopped(id: String) -> bool:
	var mood=str(client.world.people.get(id,{}).get("demeanor","working_calm"))
	return mood=="grieving_silent" or (selected==id and (waiting or reply_age<4) and mood!="guarded_cold" and known_before)
func select_person(id: String):
	if waiting or client.busy or not client.world.people.get(id,{}).get("alive",false):return
	selected=id;waiting=true;talk_age=0;reply_age=0;dialogue.text="";aside.text="";bystander={}
	var mood=str(client.world.people[id].demeanor)
	known_before=client.world.people[id].get("demeanor_known",false)
	if mood!="guarded_cold" and known_before and labor.has(id):labor[id].stop()
	if mood!="guarded_cold" and known_before and director.resources.has("harbor_plank"):director.sound.effect("harbor_plank",-24,true)
	if not client.interact(id):waiting=false;selected=""
func _answered(response: Dictionary):
	if not visible:return
	if response.has("biography"):
		var label=biography_labels.get(response.get("resident_id"))
		if is_instance_valid(label):label.text=str(response.biography)
		return
	if response.get("resident_id")!=selected or not waiting:return
	waiting=false;reply_age=0
	dialogue.text=people[selected].name+"："+str(response.get("speech",""))
	bystander=response.get("bystander_reaction",{})
	queue_redraw()
func show_diary():
	director.game._modal("resident-diary","街坊 · 灯火与旧事")
	var body=director.game.overlay_body
	biography_labels.clear()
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
				director.game._text(body,"旧页 · "+entry.text if entry.get("night")==null else "第%d夜 · %s"%[entry.night,entry.text],19,director.game.MUTED)
			if alive and client.world.night>0 and not client.world.diaries.get(p.id,[]).any(func(entry):return entry.get("night")==client.world.night):
				director.game._text(body,"（这一天，%s没有留下字。）"%p.name,19,director.game.MUTED)
			var id=str(p.id)
			var biography=Label.new();biography.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;biography.add_theme_font_size_override("font_size",22);body.add_child(biography);biography_labels[id]=biography
			if client.world.night>=9:director.game._button(body,"翻阅"+p.name+"的九夜小传",func():client.biography(id))
	for t in client.world.transfers:
		if t.stage=="placed" and t["from"] in people and t.to in people:
			director.game._text(body,"初%s晨 · %s留给%s一份%s"%[str(t.created_night),people[t["from"]].name,people[t.to].name,{"medicine_package":"草药","fresh_fish":"鲜鱼","charcoal_gift":"炭"}.get(t.prop,"东西")],19)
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
	navigation_shade.size=Vector2(s.x,s.y*.17)
	top.position=s*Vector2(.025,.025);top.size=s*Vector2(.95,.065)
	dialogue.position=s*Vector2(.15,.85);dialogue.size=s*Vector2(.7,.09)
	aside.position=s*Vector2(.18,.94);aside.size=s*Vector2(.64,.06)
	footer.position=s*Vector2(.025,.12);footer.size=s*Vector2(.9,.04)
	mute_tag.position=s*Vector2(.80,.12);mute_tag.size=s*Vector2(.17,.04);mute_tag.text="静音 · M 恢复" if director.game.settings.mute else ""
	for label in [dialogue,aside,footer,mute_tag]:label.add_theme_font_size_override("font_size",roundi(int(label.get_meta("base_size"))*(1.2 if director.game.settings.large_text else 1.0)))
	menu_panel.position=s*Vector2(0,.83);menu_panel.size=s*Vector2(1,.17);menu_panel.visible=selected!=""
	for b in controls:
		var id=str(b.get_meta("resident_id"));var p: Dictionary=people[id];var offset=int(b.get_meta("pair_offset"))
		b.position=(_position(p,s)-s*.5)*focus_scale+s*.5+Vector2(-48,-12);b.size=Vector2(96,36)
		if not b.disabled:b.modulate.a=.72+.2*sin(elapsed*PI)
	var motion=not director.game.settings.reduced_motion and not director.game.settings.low_quality
	var mood=str(client.world.people.get(selected,{}).get("demeanor","working_calm"))
	var duck=selected!="" and mood!="guarded_cold" and known_before and (waiting or reply_age<4)
	if duck!=ambience_ducked:
		ambience_ducked=duck;director.sound.tower_levels(-22.5 if duck else -20,-32.5 if duck else -30,.5)
	focus_scale=move_toward(focus_scale,1.035 if selected!="" and mood!="guarded_cold" and known_before and motion else 1,delta*.02)
	dialogue.modulate.a=minf(1,reply_age/.5) if not waiting else 0
	if not waiting and not bystander.is_empty() and reply_age>maxf(2.5,dialogue.text.length()/7.0)+.8:
		var id=str(bystander.get("resident_id",""))
		if people.has(id) and client.world.people[id].alive:aside.text=people[id].name+"："+str(bystander.get("aside",""))
	for id in labor:
		var p: AudioStreamPlayer=labor[id];var st: Dictionary=client.world.people[id]
		var closed=st.get("window","open")=="closed";var half=st.get("window","open")=="half"
		var volume=(-18 if closed else (-15 if half else -12))+(2 if st.demeanor=="guarded_cold" else 0)
		p.volume_db=move_toward(p.volume_db,volume,delta*35)
		p.pitch_scale=1.1 if st.demeanor=="guarded_cold" else 1.0
		var f=AudioServer.get_bus_effect(AudioServer.get_bus_index(p.bus),0)
		f.cutoff_hz=move_toward(f.cutoff_hz,1500 if closed else (5000 if half else 20000),delta*50000)
		if _stopped(id):p.stop()
		elif not p.playing:p.play()
	queue_redraw()
func _position(p: Dictionary,s: Vector2) -> Vector2:
	var pos=Vector2(p.position[0],p.position[1])*s
	var peers=data.people.filter(func(other):return other.id!=p.id and other.anchor==p.anchor and other.position==p.position)
	if not peers.is_empty():pos.x+=(-.035 if p.id<peers[0].id else .035)*s.x
	return pos
func _texture(path: String):
	if not textures.has(path):textures[path]=load(path) if ResourceLoader.exists(path) else null
	return textures[path]
func _draw():
	if not visible:return
	var s=get_viewport_rect().size
	draw_set_transform(s*.5-s*.5*focus_scale,0,Vector2.ONE*focus_scale)
	var mourning = data.people.any(func(p):return p.street_id==street and client.world.people.has(p.id) and not client.world.people[p.id].alive) if not client.world.is_empty() else false
	var plate=_texture("res://assets/art/streets/"+street+("_breach.jpg" if mourning else "_peace.jpg"))
	if not plate:plate=_texture("res://assets/art/streets/"+street+"_peace.jpg")
	if plate:draw_texture_rect(plate,Rect2(Vector2.ZERO,s),false,Color(.93,.96,1))
	else:draw_rect(Rect2(Vector2.ZERO,s),Color("25313a"))
	if old_street and fade_age<1.0:draw_texture_rect(old_street,Rect2(Vector2.ZERO,s),false,Color(1,1,1,1-fade_age))
	if client.world.is_empty():return
	if street=="bridge" and client.world.people["a-qing"].get("window","open")=="closed":
		var patch=_texture("res://assets/art/streets/layers/bridge_window_closed.png")
		if patch:draw_texture_rect(patch,Rect2(Vector2.ZERO,s),false)
	if street=="quay" and not client.world.people.lin.alive:
		var patch=_texture("res://assets/art/streets/layers/quay_stall_closed.png")
		if patch:draw_texture_rect(patch,Rect2(Vector2.ZERO,s),false)

	if street=="jing":
		var mode=client.world.people.get("qiu",{}).get("window","open")
		if mode in ["half","closed"]:
			var patch=_texture("res://assets/art/streets/layers/jing_window_"+mode+".png")
			if patch:draw_texture_rect(patch,Rect2(Vector2.ZERO,s),false)
	for p in data.people:
		if p.street_id!=street or not client.world.people.has(p.id):continue
		var marker=_position(p,s)
		if not client.world.people[p.id].alive:draw_circle(marker,3,Color(.54,.51,.46,.4));continue
		var breath=.15 if director.game.settings.reduced_motion else .12+.05*sin(elapsed*PI)
		draw_circle(marker,24,Color(.78,.60,.35,breath*.4));draw_circle(marker,4,Color(.78,.60,.35,.65))
		if p.id=="chen" and client.world.night not in [3,5,7,8]:continue
		if p.id=="qiu" and client.world.people[p.id].get("window","open")=="closed":continue
		if p.id in ["a-qing","yue"] and client.world.people[p.id].get("window","open")=="closed":continue
		var tex=_texture("res://assets/art/streets/people/"+p.id+"_sheet.png")
		if not tex:continue
		var mood=str(client.world.people[p.id].demeanor)
		var frame=int(fmod(elapsed*4,4))
		if p.id==selected and mood!="guarded_cold":frame=mini(8,int(talk_age*6)+4) if waiting else (8 if reply_age<4 else mini(15,11+int((reply_age-4)*4)))
		elif mood=="grieving_silent":frame=8
		elif mood=="anxious_watchful":frame=6+int(fmod(elapsed*1.5,4))
		if bystander.get("resident_id")==p.id and aside.text!="":frame=8
		if director.game.settings.reduced_motion:frame=8 if p.id==selected and mood!="guarded_cold" else 0
		var pos=_position(p,s)
		var height=s.y*float(p.get("height",.27 if p.visual=="body" else .25));var size=Vector2(height,height)
		draw_texture_rect_region(tex,Rect2(pos-Vector2(size.x*.5,size.y*.91),size),Rect2(Vector2(frame%4,frame/4)*Vector2(tex.get_width()/4.0,tex.get_height()/4.0),Vector2(tex.get_width()/4.0,tex.get_height()/4.0)),Color(.86,.90,.95,clampf(fade_age,0,1)))
		for prop in client.world.people[p.id].get("props",[]):
			var key=PROP_FILES.get(prop,"")
			var item=_texture("res://assets/art/streets/props/prop_"+key+".png")
			var point=Vector2(.15,.66)*s if p.id=="lin" else pos+Vector2(26,-36)
			if item:draw_texture_rect(item,Rect2(point-Vector2(20,20),Vector2(40,40)),false)
	for t in client.world.transfers:
		if t.stage in ["interrupted","in_transit"]:continue
		var holder=str(t.get("holder",""));var anchor=holder
		var point=Vector2(.38,.77)
		if people.has(holder):
			if people[holder].street_id!=street:continue
			anchor=people[holder].anchor
			point=Vector2(people[holder].position[0],people[holder].position[1])
		else:
			var matches=data.people.filter(func(p):return p.anchor==anchor and p.street_id==street)
			if matches.is_empty():continue
			point=Vector2(matches[0].position[0],matches[0].position[1])
		var places={"well":[.31,.73],"tofu":[.11,.66],"wall":[.51,.64],"school":[.12,.54],"pharmacy":[.85,.45],"berth":[.53,.61],"woodshop":[.20,.76],"charcoal":[.13,.73]}
		if places.has(anchor):point=Vector2(places[anchor][0],places[anchor][1])
		var key=PROP_FILES.get(t.prop,"");var texture=_texture("res://assets/art/streets/props/prop_"+key+".png")
		if texture:draw_texture_rect(texture,Rect2(point*s-Vector2(20,20),Vector2(40,40)),false)
