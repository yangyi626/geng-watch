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
 o.run=DirectorRules.resolve(DirectorRules.create("autonomous-neighbors-test"),false).state
 o.outcome=o.run.history[-1];game.state=o.run;o.resident_client.setup(o.run)
 o._after_morning()
 var view=o.street_view;var social=view.social_view
 o.resident_client.social_seen={};social.consumed={}
 social.set_process(false);social._process(3.1);social._process(1.0)
 check(not social.scene.is_empty(),"two neighbors begin without a click")
 check(social.active_speaker=="granny","granny speaks first at well")
 check(social.captions[0].visible and "阿福" not in social.captions[0].text,"speaker captions are local and readable")
 check(view._stopped("fu"),"listener actually stops labor")
 var first_id=social.scene.id
 social._process(4.7)
 check(social.active_speaker=="fu","response comes from the second resident")
 check(o.resident_client.world.people.granny.heard_words[0].from=="fu","each resident records the other's attributed words")
 social.cancel();social.dwell=3.1;social._process(.1)
 check(social.scene.is_empty(),"ordinary reentry cannot replay consumed scene")
 o.resident_client.social_seen={};social.consumed={};social.dwell=3.1;social._process(.1)
 view.hovered="granny";social._process(.1)
 check(social.scene.is_empty(),"approaching a participant ends the observed exchange")
 view.hovered="";view.change_street("bridge");social._process(3.1);social._process(3.1)
 check(social.scene.get("street")=="bridge","next street observes a different pair")
 o.resident_client.shutdown();o.sound.shutdown();view.stop_labor();game.queue_free();await process_frame
 print(JSON.stringify({"suite":"autonomous-social","checks":checks,"failures":failures,"passed":failures.is_empty()}));quit(0 if failures.is_empty() else 1)
