class_name OpeningWorld
extends Control
## Actors and framing for the opening, in coordinates of the shared watch illustrations.

const CHEN = preload("res://assets/art/chen_watch.png")
var art: WatchPresentation
var shot = ""
var at_window = false
var leaving = -1.0
var morning = 0.0
var impact_age = 1.0

func setup(presentation: WatchPresentation):
	art = presentation
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(func(): if shot == "watch": set_shot("watch"))

func set_shot(id: String):
	shot = id
	var image = "tower_night"
	var zoom = 1.09
	var anchor = Vector2(.5,.5)
	match id:
		"lamp": zoom = 1.38; anchor = Vector2(.27,.45)
		"sea": zoom = 1.52; anchor = Vector2(.57,.48)
		"oar": image = "harbor_dusk"; zoom = 1.55; anchor = Vector2(.31,.69)
		"stick": zoom = 1.42; anchor = Vector2(.82,.66)
		"dawn": image = "village_dawn"; zoom = 1.07; anchor = Vector2(.51,.49)
	# Keep the sea and the actionable drum in frame on narrow windows.
	if id == "watch" and size.aspect() < 1.5: anchor.x = .75
	art.frame_art(image, zoom, anchor, id == "stick")
	queue_redraw()

func strike():
	impact_age = 0
	art.hit_time = art.time

func tick(delta: float):
	impact_age += delta
	queue_redraw()

func _draw():
	if not is_instance_valid(art) or art.current != "tower_night": return
	if shot not in ["lamp","duty","watch","stone","morning"]: return
	var ink = Color("8796a2").lerp(Color("b4b4ac"),morning)
	var feet = Vector2(.32,.99) if not at_window else Vector2(.46,.965)
	if leaving >= 0:
		var walk = smoothstep(.22,1.0,leaving/8.0)
		if not art.game.settings.reduced_motion:
			feet += Vector2(-.35,.10)*walk
		ink.a = 1.0-walk
	var height = art.front.size.y*(.50 if at_window else .58)
	var figure = Vector2(height*CHEN.get_width()/CHEN.get_height(),height)
	var ground = art.art_position(feet)
	var rect = Rect2(ground-figure*Vector2(.5,.992),figure)
	ink.a *= art.front.modulate.a
	draw_set_transform(ground,0,Vector2(1,.18))
	for i in range(3,0,-1):
		draw_circle(Vector2.ZERO,height*(.055+i*.018),Color(0.02,.027,.03,ink.a*.14),true,-1,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	draw_texture_rect(CHEN,rect,false,ink)
