extends SceneTree
var checks=0
var failures=[]
func check(ok,label):
 checks+=1
 if not ok:failures.append(label)
func _initialize():call_deferred("go")
func go():
 if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
 var game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await create_timer(2).timeout
 game.set_process(false);var o=game.opening;o.set_process(false)
 var run=DirectorRules.create("entry-test")
 run=DirectorRules.resolve(run,false).state;run=DirectorRules.resolve(run,false).state
 o.run=run;game.state=run;o._enter_night();o.sound.stop_speech()
 check("船回来了" in o.night_entry_line,"N3 quiet return uses positive arrival")
 o.run.history[1].alarm=true
 check("昨夜那声鼓" in o._resolve_opening(),"N3 alarm selects distinct opening")
 o.advance(1.5)
 check(o.step=="night_entry" and o.view.lower.modulate.a>.6,"entry text fades into view")
 o.advance(4)
 check(o.step=="night_entry","intro completion cannot cut seven-second entry short")
 o.advance(1.6)
 check(o.step=="night" and o.night_entry_line=="" and o.view.lower.text=="","entry leaves no fading label in listening")
 o.run=DirectorRules.create("entry-voice");o._enter_night();o.sound.stop_speech();o.sound.say("chen_night1_01")
 o.advance(.2)
 check(o.night_entry_age==0 and o.view.lower.modulate.a==0,"spoken handover never competes with introductory text")
 o.sound.stop_speech();o.advance(5.4)
 check(o.step=="night_entry","spoken entry leaves time to read the complete introduction")
 print(JSON.stringify({"suite":"night-entry","checks":checks,"failures":failures,"passed":failures.is_empty()}))
 o.sound.shutdown();game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
