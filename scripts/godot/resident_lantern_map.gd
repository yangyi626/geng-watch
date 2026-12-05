class_name ResidentLanternMap
extends Control
## The watchman's paper record: households and completed errands, in ink.
var profiles: Dictionary
var world: Dictionary
var font: Font
func setup(data: Dictionary,snapshot: Dictionary):
	profiles=data;world=snapshot.duplicate(true)
	font=load("res://assets/fonts/NotoSerifSC.ttf")
	custom_minimum_size=Vector2(620,490)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func _draw():
	if world.is_empty():return
	var s=Vector2(maxf(size.x,620),490)
	draw_rect(Rect2(Vector2.ZERO,s),Color("e5d5b3"))
	for i in range(6):draw_line(Vector2(15,20+i*80),Vector2(s.x-15,21+i*80),Color(.34,.27,.18,.12),1)
	draw_string(font,Vector2(25,40),"灯火卷 · 街巷间的旧往来",HORIZONTAL_ALIGNMENT_LEFT,-1,25,Color("4e3b29"))
	var places={}
	for row in range(profiles.streets.size()):
		var st=profiles.streets[row]
		var y=95+row*72
		draw_string(font,Vector2(24,y+18),st.name,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("5e4933"))
		var residents=profiles.people.filter(func(p):return p.street_id==st.id)
		for col in range(residents.size()):
			var p=residents[col]
			var point=Vector2(154+col*(s.x-190)/5,y)
			places[p.id]=point
			var alive=world.people[p.id].alive
			var roof=PackedVector2Array([point+Vector2(-21,-9),point+Vector2(0,-19),point+Vector2(21,-9)])
			draw_polyline(roof,Color(.28,.22,.17,.6),1.5,true)
			draw_rect(Rect2(point+Vector2(-17,-9),Vector2(34,29)),Color(.39,.29,.17,.18),false,1.5)
			draw_rect(Rect2(point+Vector2(-9,-4),Vector2(18,17)),Color("c29449") if alive else Color("8a8275"))
			draw_line(point+Vector2(0,-4),point+Vector2(0,13),Color(.3,.23,.16,.6),1)
			draw_string(font,point+Vector2(-31,41),p.name,HORIZONTAL_ALIGNMENT_LEFT,85,15,Color("5b4430") if alive else Color("8a8275"))
	var count=0
	for t in world.transfers:
		if t.stage!="placed" or not places.has(t["from"]) or not places.has(t.to):continue
		var a: Vector2=places[t["from"]]
		var b: Vector2=places[t.to]
		for i in range(1,12):
			var point=a.lerp(b,i/12.0)
			draw_line(point,point+Vector2(3,2),Color(.37,.25,.12,.35),1.4,true)
		count+=1
	if count==0:draw_string(font,Vector2(25,473),"窗里还有灯，街上便还有人等。",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("80684c"))
	else:draw_string(font,Vector2(25,473),"淡墨步迹，是今晨已经送到的心意。",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("80684c"))
