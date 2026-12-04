class_name OpeningLayer
extends Node2D
## Original flat artwork on a 1600 by 900 canvas.
var world: OpeningWorld
var kind = ""
func poly(points: Array, color: Color): draw_colored_polygon(PackedVector2Array(points),color)
func line(a: Vector2,b: Vector2,color: Color,width=1.0): draw_line(a,b,color,width,true)
func _draw():
	var dawn = world.morning
	var sea_shot = world.shot == "sea"
	if kind == "sky":
		for y in range(0,902,6):
			var c = Color("07121a").lerp(Color("172c37"),float(y)/900).lerp(Color("64767a"),dawn*.6)
			draw_rect(Rect2(0,y,1600,6),c)
		var moon = Vector2(976,210) if not sea_shot else Vector2(925,180)
		draw_circle(moon,16,Color(.73,.79,.77,.65),true,-1,true)
		poly([Vector2(0,396),Vector2(130,363),Vector2(230,382),Vector2(330,353),Vector2(460,389),Vector2(640,400),Vector2(1600,398),Vector2(1600,480),Vector2(0,480)],Color("0a1920").lerp(Color("4a5e63"),dawn*.5))
	elif kind == "water":
		for y in range(404,742,3): draw_rect(Rect2(0,y,1600,3),Color("0b1c25").lerp(Color("10212a"),(y-404)/338.0).lerp(Color("637a7e"),dawn*.4))
		var t = 0.0 if world.reduced else world.clock
		for i in range(72):
			var y = 409+i*4.1
			var width = 4+pow(float(i)/72,1.2)*85
			var x = 967+sin(i*2.3+t*.27)*width*.25
			line(Vector2(x-width/2,y),Vector2(x+width/2,y),Color(.59,.67,.64,.09+.1*pow(sin(i*.7+t*.2),2)),1)
		for i in range(64):
			var x = fmod(i*137.3,1600)
			var y = 425+fmod(i*47.7,270)
			line(Vector2(x,y),Vector2(x+17+fmod(i*31,55),y),Color(.35,.46,.48,.055),1)
		if not sea_shot:
			poly([Vector2(125,420),Vector2(207,420),Vector2(196,428),Vector2(138,428)],Color("080f14"))
			line(Vector2(165,414),Vector2(165,388),Color("101c22"),2)
			draw_circle(Vector2(175,402),1.7,Color(.76,.48,.19,.65),true,-1,true)
	elif kind == "architecture":
		if sea_shot:
			for x in [110,430,750,1070,1390]: draw_rect(Rect2(x,0,34,900),Color("030b10"))
			for y in [90,650,860]: draw_rect(Rect2(0,y,1600,32),Color("030b10"))
			return
		poly([Vector2(0,0),Vector2(210,0),Vector2(200,726),Vector2(0,900)],Color("080e12"))
		poly([Vector2(0,0),Vector2(1600,0),Vector2(1600,104),Vector2(0,64)],Color("090f13"))
		for x in [214,610,1006,1402]:
			draw_rect(Rect2(x,82,11,537),Color("0a1116"))
			line(Vector2(x+12,85),Vector2(x+12,605),Color(.32,.32,.26,.12))
		for y in [101,320,604]:
			draw_rect(Rect2(210,y,1300,9),Color("091116"))
			line(Vector2(216,y+10),Vector2(1500,y+10),Color(.29,.32,.29,.1))
		poly([Vector2(0,700),Vector2(1600,621),Vector2(1600,900),Vector2(0,900)],Color("0b1115").lerp(Color("333a38"),dawn*.23))
		for i in range(9): line(Vector2(0,720+i*29),Vector2(1600,638+i*27),Color(.27,.26,.21,.16),1)
		for x in [190,420,720,1040,1390]: line(Vector2(x,900),Vector2(x+40,680),Color(.03,.06,.07,.7),2)
		poly([Vector2(200,604),Vector2(1513,604),Vector2(1560,652),Vector2(180,652)],Color("152128"))
		line(Vector2(205,605),Vector2(1510,605),Color(.45,.48,.44,.22),1.3)
		for x in [380,698,1028,1356]: line(Vector2(x,607),Vector2(x+20,650),Color(.04,.08,.1,.8))
		if dawn > .2:
			for x in [250,340,440,550]: poly([Vector2(x,581),Vector2(x+34,557),Vector2(x+72,581),Vector2(x+65,604),Vector2(x+4,604)],Color(.12,.16,.17,dawn*.7))
	elif kind == "table":
		if sea_shot: return
		poly([Vector2(250,650),Vector2(690,650),Vector2(720,684),Vector2(226,684)],Color("24292a"))
		line(Vector2(252,650),Vector2(690,650),Color(.58,.5,.34,.30),1.5)
		poly([Vector2(252,684),Vector2(286,684),Vector2(274,899),Vector2(238,899)],Color("141b1e"))
		poly([Vector2(653,684),Vector2(685,684),Vector2(703,880),Vector2(667,880)],Color("11191d"))
		for i in range(12): line(Vector2(273+i*34,661),Vector2(282+i*34,665),Color(.65,.61,.47,.05))
		var hand = clampf((world.shot_age-8)/.5,0,1) if world.shot == "lamp" else 1.0
		var p = Vector2(350,539).lerp(Vector2(510,649),hand)
		line(p+Vector2(-26,0),p+Vector2(26,0),Color("766044"),2)
		line(p+Vector2(-18,-3),p+Vector2(18,-3),Color("ad8b56"),1)
		line(p+Vector2(0,-4),p+Vector2(0,-35),Color("826340"),4)
		poly([p+Vector2(-18,-37),p+Vector2(18,-37),p+Vector2(9,-28),p+Vector2(-9,-28)],Color("5c4a31"))
		poly([p+Vector2(-3,-37),p+Vector2(-6,-48),p+Vector2(0,-63),p+Vector2(5,-48),p+Vector2(3,-37)],Color("e7bc74"))
		line(p+Vector2(0,-44),p+Vector2(0,-54),Color("ffe3a6"),2)
		poly([Vector2(1006,633),Vector2(1397,633),Vector2(1374,818),Vector2(1035,818)],Color("211a18"))
		for i in range(10): line(Vector2(1030+i*37,657),Vector2(1055+i*32,806),Color(.4,.27,.18,.08))
		ellipse(Vector2(1204,644),Vector2(198,111),Color("393029"))
		ellipse(Vector2(1204,644),Vector2(187,100),Color("504331"))
		for i in range(28):
			var a = i*TAU/28
			draw_circle(Vector2(1204+cos(a)*193,644+sin(a)*106),1.5,Color("8d754c"),true,-1,true)
		line(Vector2(1034,816),Vector2(1372,816),Color("604c31"),4)
		line(Vector2(1090,818),Vector2(1065,900),Color("171b1b"),19)
		line(Vector2(1320,818),Vector2(1340,900),Color("171b1b"),19)
		line(Vector2(1072,873),Vector2(1333,873),Color("211e18"),10)
func ellipse(center: Vector2,radius: Vector2,color: Color):
	var points = PackedVector2Array()
	for i in range(97): points.append(center+Vector2(cos(i*TAU/96)*radius.x,sin(i*TAU/96)*radius.y))
	draw_colored_polygon(points,color)
