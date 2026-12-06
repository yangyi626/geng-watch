class_name ResidentTownView
extends Control
## An entry to the same streets and safe journals, never a second simulation.
var director: Node
var client: ResidentClient
var profiles: Dictionary
var people: Dictionary = {}
var map: ResidentLanternMap
var heading: Label
var journal_title: Label
var journal: RichTextLabel
var notebook: ScrollContainer
var top: HBoxContainer
var actions: VBoxContainer
var select_list: OptionButton
var enter_button: Button
var diary_button: Button
var biography_button: Button
var selected = "granny"
var reading_today = false
var poll_age = 0.0
var transition: Tween
var leaving = false
var last_world = ""
var context_key = ""
var biographies: Dictionary = {}
func setup(host: Node,connection: ResidentClient):
	director=host;client=connection;profiles=ResidentState.profiles()
	for p in profiles.people:people[p.id]=p
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var paper=ColorRect.new();paper.color=Color("e4d4b6");paper.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(paper);paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top=HBoxContainer.new();top.add_theme_constant_override("separation",10);add_child(top)
	heading=_label(25);top.add_child(heading);heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(_button("歇息 · 备更  Enter",func():leave_to(Callable(director,"leave_town"))))
	map=ResidentLanternMap.new();map.setup(profiles,client.world);add_child(map)
	map.resident_selected.connect(select_resident)
	map.street_selected.connect(func(id):leave_to(func():director.enter_town_street(id)))
	journal_title=_label(25);add_child(journal_title)
	select_list=OptionButton.new();select_list.set_meta("base_size",20);select_list.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"));select_list.add_theme_font_size_override("font_size",20);add_child(select_list)
	director.view.back_button(select_list,false)
	_control_colors(select_list)
	var popup=select_list.get_popup()
	for state in ["font_color","font_hover_color","font_accelerator_color"]:popup.add_theme_color_override(state,Color("30271e"))
	popup.add_theme_color_override("font_disabled_color",Color("615447"))
	var panel=StyleBoxFlat.new();panel.bg_color=Color("e4d4b6");panel.border_color=Color("716047");panel.set_border_width_all(1);panel.set_content_margin_all(10)
	popup.add_theme_stylebox_override("panel",panel)
	var hover=StyleBoxFlat.new();hover.bg_color=Color("d1ad6a");popup.add_theme_stylebox_override("hover",hover)
	for p in profiles.people:select_list.add_item(p.name)
	select_list.item_selected.connect(func(index):select_resident(str(profiles.people[index].id)))
	notebook=ScrollContainer.new();notebook.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;add_child(notebook)
	journal=RichTextLabel.new();journal.bbcode_enabled=false;journal.fit_content=true;journal.scroll_active=false;journal.selection_enabled=true
	journal.add_theme_font_override("normal_font",load("res://assets/fonts/NotoSerifSC.ttf"));journal.add_theme_color_override("default_color",Color("49392a"));journal.size_flags_horizontal=Control.SIZE_EXPAND_FILL;notebook.add_child(journal)
	actions=VBoxContainer.new();actions.add_theme_constant_override("separation",4);add_child(actions)
	enter_button=_button("去他的街巷",func():leave_to(func():director.enter_town_street(people[selected].street_id)));actions.add_child(enter_button)
	diary_button=_button("翻今晨新页",_turn_page);actions.add_child(diary_button)
	biography_button=_button("九夜小传",func():
		if biographies.has(selected):_journal()
		else:client.biography(selected));actions.add_child(biography_button)
	var streets=HBoxContainer.new();streets.name="StreetLinks";streets.add_theme_constant_override("separation",10);add_child(streets)
	for i in range(profiles.streets.size()):
		var st: Dictionary=profiles.streets[i];var id=str(st.id)
		streets.add_child(_button(str(i+1)+" · "+st.name,func():leave_to(func():director.enter_town_street(id))))
	var legend=_label(16);legend.name="Legend";legend.text="有姓名的标记是街坊；其余窗灯为镇景。墨线只记已送达的物件或有出处的消息。";add_child(legend)
	client.updated.connect(func(_snapshot):if visible:_refresh())
	client.answered.connect(func(response):
		if visible and response.get("resident_id")==selected and response.has("biography"):
			biographies[selected]=str(response.biography);_journal())
	hide()
func _label(font_size: int) -> Label:
	var l=Label.new();l.set_meta("base_size",font_size);l.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"));l.add_theme_font_size_override("font_size",font_size);l.add_theme_color_override("font_color",Color("49392a"));l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.mouse_filter=Control.MOUSE_FILTER_IGNORE;return l
func _button(value: String,callback: Callable) -> Button:
	var b=Button.new();b.text=value;b.set_meta("base_size",18);b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"));b.add_theme_font_size_override("font_size",18);b.custom_minimum_size=Vector2(0,44)
	director.view.back_button(b,false)
	_control_colors(b)
	b.pressed.connect(callback,CONNECT_DEFERRED);return b
func _control_colors(b: Button):
	# back_button supplies a dark plate on paper; cover its inherited focus
	# text too, including OptionButton's closed state and disabled selections.
	b.add_theme_color_override("font_focus_color",Color("efe6d4"))
	b.add_theme_color_override("font_disabled_color",Color("bcb2a2"))
func open():
	cancel_transition();reading_today=false;show();modulate.a=0;last_world="";_refresh()
	transition=create_tween();transition.tween_property(self,"modulate:a",1.0,.65)
func cancel_transition():
	if transition and transition.is_valid():transition.kill()
	leaving=false
func leave_to(callback: Callable):
	if leaving or director.game.is_paused:return
	if transition and transition.is_valid():transition.kill()
	leaving=true;transition=create_tween();transition.tween_property(self,"modulate:a",0.0,.65)
	transition.tween_callback(func():hide();leaving=false;callback.call())
func select_resident(id: String):
	if not people.has(id) or leaving:return
	selected=id;reading_today=false;notebook.scroll_vertical=0;_journal();request_diary()
func _turn_page():
	reading_today=not reading_today
	notebook.scroll_vertical=0
	_journal()
	if reading_today:request_diary()
func request_diary():
	if not client.world.get("people",{}).get(selected,{}).get("alive",false):return
	for page in client.world.get("diaries",{}).get(selected,[]):
		if page.get("night") == client.world.night:return
	client.request_diary(selected)
func _refresh():
	if client.world.is_empty():return
	var key=str(client.world.get("run_id",""))+"|"+str(client.world.get("epoch",""))+"|"+ResidentState.signature(client.world.get("history",[]))
	if key!=context_key:context_key=key;biographies.clear()
	map.set_world(client.world);heading.text="灯火卷 · 第"+ResidentStreetView.night_word(client.world.night)+"夜后的清晨"
	var signature=JSON.stringify(client.world)
	if signature!=last_world:last_world=signature;_journal()
func _source(entry: Dictionary) -> String:
	var from=str(entry.get("heard_from",""))
	if from in people:return "听"+str(people[from].name)+"说"
	if entry.get("kind","")=="street_gossip":return "听街坊转述"
	if entry.get("kind","") in ["drum_heard","attack_heard"]:return "亲闻"
	if entry.get("source","")=="neighbors":return "同街确认"
	if entry.get("source","")=="own_sight":return "亲见"
	return "亲见/亲历" if entry.get("source","") in [selected,"own_hearing"] else "本人记录"
func _journal():
	if client.world.is_empty() or selected not in people:return
	for i in range(profiles.people.size()):
		if profiles.people[i].id==selected:select_list.select(i);break
	var state: Dictionary=client.world.people.get(selected,{})
	var pages: Array=client.world.get("diaries",{}).get(selected,[])
	var status=str(client.world.get("diary_status",{}).get(selected,""))
	diary_button.text="返回个人手札" if reading_today else "翻今晨新页"
	diary_button.disabled=not reading_today and not state.get("alive",false)
	biography_button.visible=not reading_today and int(client.world.get("night",0))>=9
	if reading_today:
		journal_title.text=people[selected].name+" · 今晨新页"
		for page in pages:
			if page.get("night")==client.world.night:
				journal.text=_page_text(page)
				return
		if status in ["failed","unknown_after_restart"]:journal.text="今晨没有收到新页，旧页仍收在手札里。"
		elif not client.live or client.world.get("offline_mode",false):journal.text="今晨的新页尚未收到。离线时仍可翻阅已收录的手札。"
		else:journal.text="今晨的新页还在写，写好后会显示在这里。"
		return
	journal_title.text=people[selected].name+" · "+("个人手札" if state.get("alive",false) else "留下的旧页")
	var paragraphs=[]
	paragraphs.append(map._observable(state))
	for page in pages:
		paragraphs.append(_page_text(page))
	if pages.is_empty():paragraphs.append("这一天，没有新留下的字。")
	if status in ["queued","submitted"]:paragraphs.append("今晨的新页还在写，旧页仍可翻阅。")
	elif status in ["failed","unknown_after_restart"]:paragraphs.append("今晨没有收到新页，保留先前的字。")
	paragraphs.append("他所知道的消息")
	var known: Array=client.world.get("knowledge",{}).get(selected,[])
	if known.is_empty():paragraphs.append("这页尚未记下别的消息。")
	for entry in known:
		var heard=int(entry.get("heard_night",entry.get("night",0)))
		paragraphs.append(_source(entry)+" · 第"+ResidentStreetView.night_word(heard)+"夜后\n"+str(entry.get("summary","")))
	var scenes: Array=client.world.get("social_archive",[]).duplicate(true);scenes.append_array(client.world.get("social_scenes",[]))
	var seen={};var records=[]
	for scene in scenes:
		if scene.get("status","")!="ready" or selected not in scene.get("speakers",[]) or seen.has(scene.id):continue
		seen[scene.id]=true
		var lines=[]
		for line in scene.get("lines",[]):lines.append(str(people.get(line.get("resident_id",""),{}).get("name","街坊"))+"："+str(line.get("speech","")))
		records.append("第"+ResidentStreetView.night_word(scene.night)+"夜后 · "+("在线生成" if scene.get("mode","")=="live" else "校对片段")+"\n"+"\n".join(lines))
	if not records.is_empty():paragraphs.append("已经发生的往来\n"+"\n\n".join(records))
	if biographies.has(selected):paragraphs.append("九夜小传\n"+str(biographies[selected]))
	journal.text="\n\n".join(paragraphs)
func _page_text(page: Dictionary) -> String:
	var date="无日期的旧页" if page.get("night")==null else "第"+ResidentStreetView.night_word(page.night)+"夜记"
	var origin="在线生成" if page.get("mode","")=="live" else ("生前留字（在线生成）" if page.get("mode","")=="live-pre-event-fragment" else "既有离线旧页" if page.get("night")==null else "校对片段")
	return date+" · "+origin+"\n"+str(page.get("text",""))
func _process(delta):
	if not visible:return
	var s=get_viewport_rect().size;size=s
	get_child(0).size=s
	var margin=20.0;var split=s.x*.65
	top.position=Vector2(margin,12);top.size=Vector2(s.x-margin*2,50)
	map.position=Vector2(margin,80);map.size=Vector2(split-margin*1.5,s.y-190)
	journal_title.position=Vector2(split+12,80);journal_title.size=Vector2(s.x-split-margin,50)
	select_list.position=Vector2(split+12,134);select_list.size=Vector2(s.x-split-margin,44)
	notebook.position=Vector2(split+12,188);notebook.size=Vector2(s.x-split-margin,maxf(80,s.y-438))
	actions.position=Vector2(split+12,s.y-234);actions.size=Vector2(s.x-split-margin,150)
	var links=get_node("StreetLinks");links.position=Vector2(margin,s.y-70);links.size=Vector2(s.x-margin*2,44)
	var legend=get_node("Legend");legend.position=Vector2(margin,s.y-24);legend.size=Vector2(s.x-margin*2,22)
	var factor=1.2 if director.game.settings.large_text else 1.0
	journal.add_theme_font_size_override("normal_font_size",roundi(20*factor));_text_scale(self,factor)
	map.reduced_motion=director.game.settings.reduced_motion
	if director.game.is_paused:return
	poll_age+=delta
	if poll_age>=4:poll_age=0;client.poll_world()
func _text_scale(node: Node,factor: float):
	if (node is Label or node is Button) and node.has_meta("base_size"):
		node.add_theme_font_size_override("font_size",roundi(int(node.get_meta("base_size"))*factor))
	for child in node.get_children():_text_scale(child,factor)
