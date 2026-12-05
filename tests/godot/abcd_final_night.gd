extends SceneTree
var failures=[]
var checks=0
func check(ok,label):
 checks+=1
 if not ok:failures.append(label)
func _initialize():call_deferred("go")
func go():
 if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
 var game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await create_timer(2).timeout
 game.set_process(false);var o=game.opening;o.set_process(false)
 o.run=DirectorRules.create("isolated-abcd-fix")
 game.state=o.run
 var source=o.nights.duplicate(true)
 for trust in [90,55,20,0]:
  o.run=DirectorRules.create("final-"+str(trust));o.run.night=9;o.run.trust=trust;o.night_data=o.nights["9"].duplicate(true);o._final_night_data()
  var cues=o.night_data.cues.duplicate(true)
  check(cues.filter(func(c):return c.get("critical",false)).size()=={90:4,55:5,20:2,0:0}[trust],"authored threat tier")
  check(not cues.any(func(c):return c.sound=="well_cry"),"no random resurrection")
  o._final_night_data();check(cues==o.night_data.cues,"same input yields same sounds")
  for key in ["9a","9b","9c","9d"]:o.nights.erase(key)
  o._final_night_data();check((o.night_data.cues.filter(func(c):return c.get("critical",false)).size()>0)==(DirectorRules.threat(o.run)>0),"fallback retains audible threat")
  o.nights=source.duplicate(true)
 print(JSON.stringify({"suite":"final-night","checks":checks,"failures":failures,"passed":failures.is_empty()}))
 game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame
 quit(0 if failures.is_empty() else 1)
