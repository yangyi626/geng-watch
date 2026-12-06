class_name ResidentLanternMap
extends Control
## An observable town painting: named people, shared doors and committed routes.
signal resident_selected(id: String)
signal street_selected(id: String)
var profiles: Dictionary
var world: Dictionary = {}
var layout: Dictionary
var people: Dictionary = {}
var buttons: Dictionary = {}
var lights: Dictionary = {}
var hovered = ""
var font: Font
var plate: Texture2D
var reduced_motion = false
func setup(data: Dictionary,snapshot: Dictionary):
	profiles=data;world=snapshot.duplicate(true)
	layout=JSON.parse_string(FileAccess.get_file_as_string("res://data/residents/overview_layout.json"))
	plate=load(str(layout.image));font=load("res://assets/fonts/NotoSerifSC.ttf")
	custom_minimum_size=Vector2(320,260);mouse_filter=Control.MOUSE_FILTER_STOP
	for p in profiles.people:
		people[p.id]=p
		var id=str(p.id)
		var b=Button.new();b.text="·";b.tooltip_text=p.name
		b.custom_minimum_size=Vector2(28,28);b.add_theme_font_override("font",font)
		b.add_theme_font_size_override("font_size",24)
		var box=StyleBoxFlat.new();box.bg_color=Color(.08,.1,.11,.86);box.border_color=Color("ba9961");box.set_border_width_all(1);box.set_corner_radius_all(14)
		b.add_theme_stylebox_override("normal",box)
		var focus=box.duplicate();focus.border_color=Color("ffe5a6");focus.set_border_width_all(3)
		for state in ["focus","hover","pressed"]:b.add_theme_stylebox_override(state,focus)
		b.mouse_entered.connect(func():hovered=id;queue_redraw())
		b.mouse_exited.connect(func():hovered="";queue_redraw())
		b.focus_entered.connect(func():hovered=id;queue_redraw())
		b.pressed.connect(func():resident_selected.emit(id))
		add_child(b);buttons[id]=b
	set_world(snapshot)
func set_world(snapshot: Dictionary):
	world=snapshot.duplicate(true)
	for house in layout.get("households",[]):
		if not lights.has(house.id):lights[house.id]=0.0
	for id in buttons:
		var p: Dictionary=world.get("people",{}).get(id,{})
		buttons[id].text="·" if p.get("alive",false) else "×"
		buttons[id].tooltip_text=people[id].name+" · "+_observable(p)
		for scene in world.get("social_scenes",[]):
			if scene.get("status","")=="ready" and id in scene.get("speakers",[]):
				var others: Array=scene.speakers.filter(func(person):return person!=id)
				if not others.is_empty() and others[0] in people:buttons[id].tooltip_text+="\n与"+str(people[others[0]].name)+"说过几句"
	queue_redraw()
func _observable(p: Dictionary) -> String:
	if not p.get("alive",false):return "只余旧页"
	if p.get("window","")=="closed":return "门窗已合"
	var gesture=str(p.get("reaction",{}).get("gesture","work"))
	return {"greet":"抬手招呼","work":"仍在忙活","look_out":"向巷口张望","quiet_pause":"停手片刻","slow_work":"手里的活慢了下来"}.get(gesture,"仍在忙活")
func _frame() -> Rect2:
	var scale=minf(size.x/1376.0,size.y/768.0)
	return Rect2((size-Vector2(1376,768)*scale)*.5,Vector2(1376,768)*scale)
func _point(xy: Array) -> Vector2:
	var rect=_frame();return rect.position+Vector2(xy[0],xy[1])*rect.size
func _polygon(points: Array) -> PackedVector2Array:
	var result=PackedVector2Array()
	for xy in points:result.append(_point(xy))
	return result
func _resident_point(id: String) -> Vector2:
	return _point(layout.residents[id].point)
func _process(delta):
	if not visible or world.is_empty():return
	for id in buttons:
		buttons[id].position=_resident_point(id)-Vector2(14,14);buttons[id].size=Vector2(28,28)
	for house in layout.households:
		var target=0.0
		for id in house.residents:
			var p: Dictionary=world.get("people",{}).get(id,{})
			if p.get("alive",false) and p.get("window","open")!="closed":target=maxf(target,1.0 if p.get("window","open")=="open" else .45)
		lights[house.id]=target if reduced_motion else move_toward(float(lights[house.id]),target,delta/.8)
	queue_redraw()
func _draw_route(a: String,b: String,alpha: float):
	if a==b or not layout.residents.has(a) or not layout.residents.has(b):return
	var path=PackedVector2Array([_resident_point(a)])
	var sa=str(layout.residents[a].street);var sb=str(layout.residents[b].street)
	if sa==sb:path.append(_point(layout.streets[sa].point))
	else:
		for xy in layout.street_routes[sa]:path.append(_point(xy))
		var destination: Array=layout.street_routes[sb].duplicate();destination.reverse()
		for xy in destination:path.append(_point(xy))
	path.append(_resident_point(b));draw_polyline(path,Color(.80,.48,.16,alpha),2,true)
func _draw():
	if world.is_empty() or not is_instance_valid(plate):return
	draw_rect(Rect2(Vector2.ZERO,size),Color("252b2b"));draw_texture_rect(plate,_frame(),false)
	for house in layout.households:
		var light=float(lights.get(house.id,0))
		for pane in house.windows:
			draw_colored_polygon(_polygon(pane),Color(.83,.55,.20,.48*light) if light>.01 else Color(.08,.12,.15,.90))
	for transfer in world.get("transfers",[]):
		if transfer.get("stage","")=="placed":_draw_route(str(transfer.get("from","")),str(transfer.get("to","")),.68)
	var seen={}
	for event in world.get("provenance",[]):
		var source=str(event.get("source",""))
		for listener in event.get("known",{}):
			var route: Dictionary=event.known[listener]
			var via=str(route.get("via",source));var key=via+">"+str(listener)
			if int(route.get("night",event.get("night",0)))!=int(world.get("night",0)) or int(route.get("hop",0))!=1 or seen.has(key):continue
			if via in people and listener in people:_draw_route(via,str(listener),.44);seen[key]=true
	if hovered in people:
		var xy=_resident_point(hovered);var name=str(people[hovered].name)
		var width=maxf(120,font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+24)
		var box=Rect2(Vector2(clampf(xy.x-width*.5,0,maxf(0,size.x-width)),clampf(xy.y-62,0,maxf(0,size.y-48))),Vector2(width,45))
		draw_style_box(_name_box(),box);draw_string(font,box.position+Vector2(12,28),name,HORIZONTAL_ALIGNMENT_LEFT,width-24,20,Color("eee0c6"))
func _name_box() -> StyleBoxFlat:
	var box=StyleBoxFlat.new();box.bg_color=Color(.05,.07,.08,.94);box.set_corner_radius_all(4);return box
func _gui_input(event):
	if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		for id in layout.streets:
			if Geometry2D.is_point_in_polygon(event.position,_polygon(layout.streets[id].polygon)):
				street_selected.emit(id);accept_event();return
