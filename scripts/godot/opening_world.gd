class_name OpeningWorld
extends Control
## Actors and framing for the opening, in coordinates of the shared watch illustrations.


var art: WatchPresentation
var shot = ""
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
		"title": zoom = 1.06
		"lamp","stone": zoom = 1.22; anchor = Vector2(.27,.65)
		"sea": zoom = 1.35; anchor = Vector2(.52,.38)
		"oar": image = "harbor_dusk"; zoom = 1.45; anchor = Vector2(.28,.72)
		"stick": zoom = 1.18; anchor = Vector2(.88,.72)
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
