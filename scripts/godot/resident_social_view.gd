class_name ResidentSocialView
extends Control
## Local playback of already committed neighbor events; no player conversation.
var street_view: Control
var connection: ResidentClient
var scene: Dictionary = {}
var age=0.0
var dwell=0.0
var context=""
var scope_key=""
var captions: Array = []
var residue: Dictionary = {}
var residue_age=0.0
var residue_label: Label
var processed_residue: Dictionary = {}
var approach_age=0.0
var ending=false
var ending_age=0.0
var request_age=0.0
func setup(host: Control):
	street_view=host;connection=host.client
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in range(2):
		var label=_caption(23)
		captions.append(label)
	residue_label=_caption(20)
func _caption(font_size: int) -> Label:
	var label=Label.new()
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",load("res://assets/fonts/NotoSerifSC.ttf"))
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("f4ead6"))
	var box=StyleBoxFlat.new()
	box.bg_color=Color(.035,.045,.05,.94)
	box.border_color=Color(.62,.53,.38,.75)
	box.set_border_width_all(1)
	box.set_content_margin_all(12)
	box.set_corner_radius_all(4)
	label.add_theme_stylebox_override("normal",box)
	add_child(label);label.hide()
	return label
func cancel(fade=false):
	if fade and not scene.is_empty() and not ending:
		ending=true;ending_age=0
		return
	scene={};age=0;ending=false;ending_age=0;approach_age=0
	for label in captions:label.hide()
func interrupt():
	# The world event remains committed. Only its local presentation stops.
	cancel(true)
	dwell=0
func _process(delta: float):
	if not street_view.visible or connection.world.is_empty():
		cancel();dwell=0;context="";residue={};residue_label.hide();return
	# A pause must freeze the two voices, their readable captions and return
	# animation. It never consumes or cancels a second scene.
	if street_view.director.game.is_paused:return
	var next_scope=ResidentSocial.scope(connection.world)
	var next_context=next_scope+":"+str(connection.world.get("epoch",""))+":"+street_view.street
	if scope_key!=next_scope:
		scope_key=next_scope;processed_residue.clear()
	if context!=next_context:
		cancel();dwell=0;context=next_context;residue={};residue_label.hide();request_age=0
	if not scene.is_empty() and not ResidentSocial.valid_scene(scene,connection.world,street_view.street):cancel(true)
	if street_view.waiting or not street_view.dialogue.text.is_empty() or not street_view.aside.text.is_empty():
		cancel(true);dwell=0
	elif not ending:dwell+=delta
	if ending:
		ending_age+=delta
		for label in captions:label.modulate.a=maxf(0,label.modulate.a-delta/.5)
		if ending_age>=1.25:cancel()
		return
	if scene.is_empty():
		if dwell<3:return
		_select_residue()
		if not residue.is_empty():
			if not connection.world.people.get(residue.subject,{}).get("alive",false):residue={};residue_label.hide();return
			_show_residue(delta)
			return
		var has_committed=false
		for candidate in connection.world.get("social_scenes",[]):
			if not ResidentSocial.valid_scene(candidate,connection.world,street_view.street):continue
			has_committed=true
			if connection.has_seen_social(candidate.id):continue
			scene=candidate.duplicate(true);age=0;approach_age=0
			connection.remember_social(scene.id,scene)
			break
		if scene.is_empty():
			request_age+=delta
			if not has_committed and request_age>=2:request_age=0;connection.request_social(street_view.street)
			return
	# Pointer motion is observation, not the player's body moving. Only an
	# explicit keyboard focus/selection signals approaching an actor.
	var focus_owner=get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner) and focus_owner.get_meta("resident_id","") in scene.speakers:
		approach_age+=delta
		if approach_age>=1.2:interrupt();return
	else:approach_age=0
	age+=delta
	_layout_caption()
	if age>=_scene_end()+1.25:cancel();dwell=0
func _scene_end() -> float:
	if scene.is_empty():return 0
	return _hold(0)+.8+_hold(1)
func _hold(index: int) -> float:
	return maxf(4.8,str(scene.lines[index].speech).length()/4.8)
func _layout_caption():
	var second_start=_hold(0)+.8
	var index=0 if age<second_start else 1
	var local_age=age if index==0 else age-second_start
	var viewport=street_view.get_viewport_rect().size
	var width=minf(420,viewport.x*.46)
	for i in range(2):
		var label: Label=captions[i]
		label.visible=i==index and local_age<_hold(i)
		if not label.visible:continue
		var line: Dictionary=scene.lines[i]
		label.text=street_view.people[line.resident_id].name+"："+line.speech
		var font_size=28 if street_view.director.game.settings.large_text else 23
		label.add_theme_font_size_override("font_size",font_size)
		label.size=Vector2(width,0)
		var height=maxf(88,label.get_combined_minimum_size().y)
		label.size=Vector2(width,height)
		var hit=street_view.scene_layout.hit_rectangle(line.resident_id)
		var anchor=street_view.scene_layout.project(Vector2(hit.get_center().x,hit.position.y),viewport,street_view.focus_scale)
		# Above the head when possible; clamp into the area between navigation
		# and player dialogue so narrow windows do not push text off-screen.
		var top=clampf(anchor.y-height-18,viewport.y*.19,maxf(viewport.y*.19,viewport.y*.81-height))
		label.position=Vector2(clampf(anchor.x-width*.5,12,viewport.x-width-12),top)
		label.modulate.a=minf(clampf(local_age/.6,0,1),clampf((_hold(i)-local_age)/.65,0,1))
func pose_frame(id: String) -> int:
	if scene.is_empty() or id not in scene.speakers:return -1
	if street_view.director.game.settings.reduced_motion:return 8 if age<_scene_end() else -1
	if ending:return mini(15,11+int(ending_age*4))
	if age<.65:return mini(7,4+int(age*6))
	if age<_scene_end():return 8
	if age<_scene_end()+1.25:return mini(15,11+int((age-_scene_end())*4))
	return -1
func listens(id: String) -> bool:
	return pose_frame(id)>=0
func _select_residue():
	if not residue.is_empty():return
	for event in connection.world.get("provenance",[]):
		if not event is Dictionary or event.get("street")!=street_view.street:continue
		if int(event.get("night",0))!=int(connection.world.get("night",0)):continue
		if event.get("kind") not in ["transfer_arrived","gift_received","visit","gossip_delivered"]:continue
		var marker="residue:"+str(event.get("id",""))
		if processed_residue.has(marker) or connection.has_seen_social(marker):continue
		var subject=str(event.get("subject",""))
		if not street_view.people.has(subject) or not connection.world.people.get(subject,{}).get("alive",false):continue
		processed_residue[marker]=true;connection.remember_social(marker)
		residue={"text":str(event.get("summary","")),"subject":subject};residue_age=0
		return
func _show_residue(delta: float):
	residue_age+=delta
	residue_label.text=residue.text
	var viewport=street_view.get_viewport_rect().size
	residue_label.size=Vector2(minf(660,viewport.x*.7),76)
	residue_label.position=Vector2((viewport.x-residue_label.size.x)*.5,viewport.y*.2)
	residue_label.add_theme_font_size_override("font_size",25 if street_view.director.game.settings.large_text else 20)
	residue_label.show()
	residue_label.modulate.a=minf(clampf(residue_age/.6,0,1),clampf((4.5-residue_age)/.8,0,1))
	if residue_age>=4.5:residue_label.hide();residue={}
