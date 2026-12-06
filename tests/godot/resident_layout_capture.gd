extends SceneTree
## QA driver for composition, original background occlusion and actual sprite motion.
var game: Node
var o: WatchDirector
var time=0.0
var fired={}
var seconds=[]
var sample_dir=""
func _initialize():call_deferred("go")
func once(id,t):
 if time<t or fired.has(id):return false
 fired[id]=true;return true
func go():
 if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
 root.size=Vector2i(1376,768)
 game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await create_timer(2).timeout
 game.set_process(false);o=game.opening;o.set_process(false)
 o.run=DirectorRules.create("layout-capture");o.run.variant6="A"
 while o.run.night<8:o.run=DirectorRules.resolve(o.run,DirectorRules.threat(o.run)>0,o.run.night==6).state
 o.outcome=o.run.history[-1];game.state=o.run;o.step="residents";o._after_morning();o.enter_town_street("jing")
 sample_dir=OS.get_environment("GENG_LAYOUT_FRAMES")
 if sample_dir!="":DirAccess.make_dir_recursive_absolute(sample_dir)
 process_frame.connect(frame)
func frame():
 time+=1.0/24;o.advance(1.0/24)
 if once("granny",2):o.street_view.select_person("granny")
 if once("qiu",6):o.street_view.select_person("qiu")
 if once("closed",9):o.resident_client.world.people.qiu.window="closed"
 if once("bridge",12):o.street_view.change_street("bridge")
 if once("pharmacy",14):o.street_view.select_person("a-qing")
 if once("tian",17):o.street_view.select_person("tian")
 if once("quay",21):o.street_view.change_street("quay")
 if once("lin",23):o.street_view.select_person("lin")
 if once("tower",28):o.street_view.change_street("tower")
 if once("song",30):o.street_view.select_person("song")
 if once("stone",34):o.street_view.select_person("stone")
 if once("stone-hidden",37):o.resident_client.world.people.stone.alive=false;o.street_view._rebuild()
 if once("east",40):o.street_view.change_street("east")
 if once("xu",42):o.street_view.select_person("xu")
 if once("bao",46):o.street_view.select_person("bao")
 if once("last-jing",50):o.street_view.change_street("jing")
 if seconds.size()<=int(time):
  seconds.append({"second":int(time),"street":o.street_view.street,"selected":o.street_view.selected})
  if sample_dir!="":call_deferred("capture",int(time))
 if time>=54:
  var path=OS.get_environment("GENG_LAYOUT_META")
  if path!="":var f=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify({"duration":time,"seconds":seconds}))
  o.resident_client.shutdown();o.sound.shutdown();o.street_view.stop_labor();quit()
func capture(second):
 await process_frame
 root.get_texture().get_image().save_jpg(sample_dir.path_join("%03d.jpg"%second),.92)
