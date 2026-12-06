class_name ResidentSceneLayout
extends RefCounted
## Original-plate coordinates are shared by painting, occlusion and hit targets.
const CANVAS = Vector2(1376,768)
var data: Dictionary
func _init():
	data=JSON.parse_string(FileAccess.get_file_as_string("res://data/residents/composition.json"))
func scale_for(viewport: Vector2) -> float:
	return minf(viewport.x/CANVAS.x,viewport.y/CANVAS.y)
func origin_for(viewport: Vector2,zoom=1.0) -> Vector2:
	return (viewport-CANVAS*scale_for(viewport)*zoom)*.5
func project(point: Vector2,viewport: Vector2,zoom=1.0) -> Vector2:
	return origin_for(viewport,zoom)+point*scale_for(viewport)*zoom
func actor(id: String) -> Dictionary:
	return data.people[id]
func ordered(street: String) -> Array:
	var ids: Array=data.streets[street].people.duplicate()
	ids.sort_custom(func(a,b):return actor(a).foot[1]<actor(b).foot[1])
	return ids
func rectangle(id: String) -> Rect2:
	var p=actor(id)
	var size=float(p.size)
	return Rect2(Vector2(p.foot[0],p.foot[1])-Vector2(size*.5,size*238/256.0),Vector2.ONE*size)
func hit_rectangle(id: String) -> Rect2:
	var p=actor(id).hit
	return Rect2(p[0],p[1],p[2]-p[0],p[3]-p[1])
func polygon(points: Array) -> PackedVector2Array:
	var result=PackedVector2Array()
	for point in points:result.append(Vector2(point[0],point[1]))
	return result
func visible_parts(id: String) -> Array:
	var rect=rectangle(id)
	var parts: Array=[PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)])]
	var p=actor(id)
	if p.has("body_clip"):
		var body=PackedVector2Array()
		for point in p.body_clip:
			var local=Vector2(point[0],point[1])
			if p.get("mirror",false):local.x=256-local.x
			body.append(rect.position+local*rect.size/256.0)
		parts=_intersect(parts,body)
	if p.has("clip"):parts=_intersect(parts,polygon(p.clip))
	return parts

# The carpenter's plane and fingers sit above the worktop. Keep their
# original frame UVs while the table legs still occlude the lower figure.
func over_counter(id: String) -> Array:
	var p = actor(id)
	var rect = rectangle(id)
	var mask = PackedVector2Array()
	for xy in p.over_counter:
		var local := Vector2(xy[0],xy[1])
		if p.get("mirror",false): local.x = 256-local.x
		mask.append(rect.position+local*rect.size/256.0)
	return _intersect(visible_parts(id),mask)
func _intersect(parts: Array,clip: PackedVector2Array) -> Array:
	var result: Array=[]
	for part in parts:result.append_array(Geometry2D.intersect_polygons(part,clip))
	return result
