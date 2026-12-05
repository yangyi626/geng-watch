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
 var pools=WatchRules.story().MORNING_POOLS
 for pair in [["quiet",16],["false-alarm",9],["defended",8],["breach",8]]:check(pools[pair[0]].size()>=pair[1],"outcome pool expanded")
 o.outcome={"night":1,"lost":[],"alarm":false,"threat":0}
 var lines=o._resident_reactions();check(lines.size()==3,"three fallback lines when no special scene")
 for person in o.run.residents:
  if person.id=="stone":person.alive=false
 o.outcome={"night":8,"lost":[],"alarm":true,"threat":0}
 o.run["morning_seen"]=[]
 check(not "石头" in " ".join(o._resident_reactions()),"a dead child cannot appear in a special scene")
 print(JSON.stringify({"suite":"morning-scenes","checks":checks,"failures":failures,"passed":failures.is_empty()}))
 game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame
 quit(0 if failures.is_empty() else 1)
