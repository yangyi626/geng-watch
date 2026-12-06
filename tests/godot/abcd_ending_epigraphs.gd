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
 for id in DirectorRules.ENDINGS:
  o.run=DirectorRules.create("ending-"+id);o._end(id)
  check(not "这是你的结局" in o.view.choice_second.text,"ending epigraph stays in the world")
  check(not o.ending_pages.any(func(t):return "我们把它" in t),"no explanatory author pages")
  if id in ["refused","abandoned"]:check(o.ending_pages.size()<5,"early departure stays short")
 print(JSON.stringify({"suite":"ending-epigraphs","checks":checks,"failures":failures,"passed":failures.is_empty()}))
 game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame
 quit(0 if failures.is_empty() else 1)
