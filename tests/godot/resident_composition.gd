extends SceneTree
var checks=0
var failures=[]
func check(ok: bool,label: String):
 checks+=1
 if not ok:failures.append(label)
func _initialize():call_deferred("go")
func go():
 if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
 var layout=ResidentSceneLayout.new()
 var profiles=ResidentState.profiles()
 check(layout.data.people.size()==20,"twenty residents share painting and input geometry")
 for viewport in [Vector2(1280,720),Vector2(1920,1080),Vector2(2560,1080),Vector2(1024,768)]:
  var a=layout.project(Vector2.ZERO,viewport)
  var b=layout.project(ResidentSceneLayout.CANVAS,viewport)
  check(a.x>=-.001 and a.y>=-.001 and b.x<=viewport.x+.001 and b.y<=viewport.y+.001,"original art fits without stretching or cropping at "+str(viewport))
  check(absf((b.x-a.x)/(b.y-a.y)-1376.0/768)<.0001,"uniform source-art aspect ratio")
 for person in profiles.people:
  var id=str(person.id);var hit=layout.hit_rectangle(id);var actor=layout.actor(id)
  check(hit.size.x>=70 and hit.size.y>=100,"usable projected figure target "+id)
  var parts=layout.visible_parts(id)
  check(not parts.is_empty(),"visible actor silhouette "+id)
  if actor.has("clip"):
   var aperture=layout.polygon(actor.clip)
   for polygon in parts:
    for point in polygon:
     check(Geometry2D.is_point_in_polygon(point,aperture) or aperture.any(func(p):return p.distance_to(point)<.1),"indoor/counter sprite remains behind its aperture "+id)
 for street in layout.data.streets:
  var previous=-1.0
  for id in layout.ordered(street):
   var y=float(layout.actor(id).foot[1]);check(y>=previous,"depth order for "+street);previous=y
 # Exercise the actual controls: projected figure rectangles have no arbitrary
 # pair offsets, and still respond on a wide window after a camera push.
 var game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await create_timer(2).timeout
 game.set_process(false);var o=game.opening;o.set_process(false)
 o.run=DirectorRules.create("layout-input");var r=DirectorRules.resolve(o.run,false);o.run=r.state;o.outcome=r.report;game.state=o.run;o.step="residents";o._after_morning();o.enter_town_street("jing")
 var view=o.street_view
 view.change_street("bridge");await process_frame;view.focus_scale=1.035;view._process(0)
 var s=root.get_visible_rect().size
 for control in view.controls:
  var id=str(control.get_meta("resident_id"));var hit=layout.hit_rectangle(id)
  check(control.position.distance_to(layout.project(hit.position,s,view.focus_scale))<.1,"click target shares actor projection "+id)
  check(control.text=="" and not control.tooltip_text.is_empty(),"name does not cover the person's body "+id)
 view.select_person("a-qing");await process_frame;await process_frame
 check(view.dialogue.text.begins_with("阿青"),"projected pharmacy person remains interactive")
 o.resident_client.shutdown();view.stop_labor();o.sound.shutdown();game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame
 print(JSON.stringify({"suite":"resident-composition","checks":checks,"passed":failures.is_empty(),"failures":failures}));quit(0 if failures.is_empty() else 1)
