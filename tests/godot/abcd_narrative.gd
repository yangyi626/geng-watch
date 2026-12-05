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
 o.run=DirectorRules.create("narrative-abc");game.state=o.run
 for alarmed in [false,true]:
  var s=o._morning_shift_text({"lost":[],"rescue":false,"delta":-3,"alarm":alarmed,"alive":20})
  check(("鼓响" in s)==alarmed,"only an actual alarm is discussed as a drum")
  check("户" not in s and "70" not in s,"morning prose counts people without HUD arithmetic")
 var loss=o._morning_shift_text({"lost":[{"id":"fu"}],"rescue":true,"delta":-10,"alarm":false,"alive":19})
 check("少了" in loss and not "什么都没有发生" in loss,"casualties take priority over a quiet or rescued morning")
 var pools=WatchRules.story().MORNING_POOLS
 for pair in [["quiet",16],["false-alarm",9],["defended",8],["breach",8]]:check(pools[pair[0]].size()>=pair[1],"expanded outcome pool "+pair[0])
 o.outcome={"night":1,"lost":[],"alarm":false,"threat":0}
 check(o._resident_reactions().size()==3,"no special line still receives three distinct reactions")
 o.run=DirectorRules.create("boat-voice")
 o.run=DirectorRules.resolve(o.run,false).state
 var second=DirectorRules.resolve(o.run,false)
 o.run=second.state;o.outcome=second.report;o.resident_client.setup(o.run);o._residents()
 check("lin_lin_cheng" in o.morning_voice_queue or o.sound.speaking=="lin_lin_cheng","boat recording plays on the actual next morning")
 o.sound.stop_speech()
 var third=DirectorRules.resolve(o.run,false)
 o.run=third.state;o.outcome=third.report;o.resident_client.setup(o.run);o._residents()
 check(not "lin_lin_cheng" in o.morning_voice_queue and o.sound.speaking!="lin_lin_cheng","boat recording cannot call the infant-cry watch last night")
 o.sound.stop_speech()
 var original=o.nights.duplicate(true)
 for trust in [90,55,20,0]:
  o.run=DirectorRules.create("ninth-"+str(trust));o.run.night=9;o.run.trust=trust
  o.night_data=o.nights["9"].duplicate(true);o._final_night_data()
  var cues=o.night_data.cues.duplicate(true)
  var critical=cues.filter(func(c):return c.get("critical",false)).size()
  check(critical==({90:4,55:5,20:2,0:0}[trust]),"authored critical density follows threat tier "+str(trust))
  check(not cues.any(func(c):return c.sound=="well_cry"),"finale cannot resurrect well victim")
  check(not cues.any(func(c):return c.sound=="baby_cry" and c.direction=="sea"),"baby does not appear at sea")
  o._final_night_data();check(cues==o.night_data.cues,"finale is repeatable without RNG")
  for key in ["9a","9b","9c","9d"]:o.nights.erase(key)
  o._final_night_data()
  check((o.night_data.cues.filter(func(c):return c.get("critical",false)).size()>0)==(DirectorRules.threat(o.run)>0),"missing timeline fallback remains fair for "+str(trust))
  o.nights=original.duplicate(true)
 for id in DirectorRules.ENDINGS:
  o.run=DirectorRules.create("ending-"+id);o._end(id)
  check(not "这是你的结局" in o.view.choice_second.text,"role epigraph for "+id)
  check(not o.ending_pages.any(func(t):return "我们把它" in t),"ending leaves interpretation to player "+id)
 o.sound.shutdown();o.resident_client.shutdown();game.queue_free();await process_frame
 print(JSON.stringify({"suite":"abcd-narrative","checks":checks,"failures":failures,"passed":failures.is_empty()}));quit(0 if failures.is_empty() else 1)
