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
 for alarmed in [false,true]:
  var text=o._morning_shift_text({"alarm":alarmed,"delta":-3,"lost":[],"alive":20})
  check(("鼓响" in text)==alarmed,"quiet nights cannot discuss an alarm")
  check(not "户" in text,"alive counts people")
 var text=o._morning_shift_text({"alarm":false,"delta":-5,"lost":[{"id":"fu"}],"alive":19,"rescue":true})
 check("少了" in text and not "什么都没有发生" in text,"casualties override quiet narrative")
 print(JSON.stringify({"suite":"morning-prose","checks":checks,"failures":failures,"passed":failures.is_empty()}))
 game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame
 quit(0 if failures.is_empty() else 1)
