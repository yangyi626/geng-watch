extends SceneTree
var checks=0
var failures=[]
func check(ok,label):
 checks+=1
 if not ok:failures.append(label)
func _initialize():call_deferred("go")
func go():
 if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
 var run=DirectorRules.create("autonomous-reactions")
 run=DirectorRules.resolve(run,true).state
 var world=ResidentState.create(run)
 check(world.people.qiu.window=="half","shutters close without a player interaction")
 check(world.people.yue.window=="closed" and world.people["a-qing"].window=="closed","shared pharmacy really closes")
 check(world.people.granny.demeanor=="attentive_warm","granny responds with care")
 check(world.people.lin.demeanor=="anxious_watchful","lin watches anxiously")
 check(world.people.fu.labor_rate>1 and world.people.fu.labor_gain>0,"fu labor accelerates")
 var same=ResidentState.advance(world,run)
 check(same.people==world.people and same.transfers==world.transfers,"same checkpoint does not repeat autonomous reactions")
 var a=ResidentState.line(world,"fu",run);world.people.fu.last_line=a
 var b=ResidentState.line(world,"fu",run)
 check(a!=b and not "没有再说话" in b,"second alarm reply has authored variation")
 run=DirectorRules.resolve(run,false).state
 var next=ResidentState.advance(world,run)
 check(next.people.qiu.window=="open" and next.people.yue.window=="open","new quiet morning reopens only authored shutters")
 print(JSON.stringify({"suite":"autonomous-reactions","checks":checks,"failures":failures,"passed":failures.is_empty()}))
 quit(0 if failures.is_empty() else 1)
