extends SceneTree
## Source-project recording; no exported executable or new generated video.
var game: Node
var o: WatchDirector
var elapsed=0.0
var events={}
var seconds: Array=[]
var frame_dir=""
func _initialize():call_deferred("go")
func state_to(n: int) -> Dictionary:
 var run=DirectorRules.create("resident-capture-safe")
 run.variant6="A"
 while run.night<n:run=DirectorRules.resolve(run,DirectorRules.threat(run)>0,run.night==6).state
 return run
func once(id: String,t: float) -> bool:
 if elapsed<t or events.has(id):return false
 events[id]=elapsed;return true
func go():
 if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
 game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await create_timer(2).timeout
 game.set_process(false);o=game.opening;o.set_process(false)
 o.run=state_to(7);game.state=o.run;o.outcome=o.run.history[-1]
 o.step="residents";o._after_morning();o.enter_town_street("jing");o.street_view.change_street("jing")
 frame_dir=OS.get_environment("GENG_RESIDENT_FRAMES")
 if frame_dir!="":DirAccess.make_dir_recursive_absolute(frame_dir)
 process_frame.connect(frame)
func frame():
 elapsed+=1.0/24
 o.advance(1.0/24)
 if once("talk-granny",2):o.street_view.select_person("granny")
 if once("qiu",8):o.street_view.select_person("qiu")
 if once("closed",12):o.resident_client.world.people.qiu.window="closed"
 if once("open",17):o.resident_client.world.people.qiu.window="open"
 if once("bridge",20):o.street_view.change_street("bridge")
 if once("pharmacy",22):o.street_view.select_person("a-qing")
 if once("quay",28):o.street_view.change_street("quay")
 if once("lin",30):o.street_view.select_person("lin")
 if once("tower",36):o.street_view.change_street("tower")
 if once("stone",38):o.street_view.select_person("stone")
 if once("east",44):o.street_view.change_street("east")
 if once("xu",46):o.street_view.select_person("xu")
 if once("delivery",52):o.street_view.change_street("jing")
 if once("ledger",55):o.street_view.show_diary()
 if once("ledger-out",59):game._close_modal()
 if once("end-streets",61):o.street_view.leave()
 if once("reenter-watch",62):o._enter_night();o._night();o.night_data=o.night_data.duplicate(true);o.night_data.cues=[]
 if once("town-cue",63):o._event({"sound":"shutter_latch","gain":-9,"direction":"town"});o.focus_at("town")
 if once("well-dawn",66):o._morning()
 if once("skip-video",69):o._report()
 if once("voice",71):o.outcome.night=2;o._residents()
 if seconds.size()<=int(elapsed):
  seconds.append({"second":int(elapsed),"step":o.step,"street":o.street_view.street if o.street_view.visible else "","voice":o.sound.speaking,"text":o.street_view.dialogue.text if o.street_view.visible else o.view.main.text})
  if frame_dir!="":call_deferred("capture",int(elapsed))
 if elapsed>=81:
  var path=OS.get_environment("GENG_RESIDENT_META")
  if path!="":var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify({"duration":elapsed,"seconds":seconds,"journal":o.journal},"  "))
  o.sound.shutdown();o.resident_client.shutdown();o.street_view.stop_labor()
  quit()
func capture(second: int):
 await process_frame
 root.get_texture().get_image().save_jpg(frame_dir.path_join("%03d.jpg"%second),.9)
