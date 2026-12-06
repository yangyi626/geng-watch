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
 game.settings.doze=false
 var unique={}
 for n in range(2,10):
  o.run=DirectorRules.create("idle-"+str(n));o.run.night=n;o._enter_night();o._night();o.sound.stop_speech();o.night_data=o.night_data.duplicate(true);o.night_data.cues=[]
  for tick in range(242):o._night_tick(.05)
  check(o.night_flags.has("idle-text"),"idle prose does not depend on doze")
  check(o.drowsy==0,"quiet listening keeps challenge disabled")
  unique[" ".join(o.thought_lines)]=true
  o._update_thought(20)
  check(o.thought_lines.is_empty(),"finished prose can release a mutable copy of the source lines")
 check(unique.size()==8,"each ordinary watch has its own thought")
 print(JSON.stringify({"suite":"idle-thoughts","checks":checks,"failures":failures,"passed":failures.is_empty()}))
 game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame
 quit(0 if failures.is_empty() else 1)
