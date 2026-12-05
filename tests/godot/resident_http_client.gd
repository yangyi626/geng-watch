extends SceneTree
## Requires the isolated FakeGateway HTTP fixture on 8879. No external calls.
var failures=[]
var answers=[]
func check(ok,label):
 if not ok:failures.append(label)
func _initialize():call_deferred("go")
func go():
 if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
 WatchStore.atomic_json("user://watch-residents-endpoint.json",{"base_url":"http://127.0.0.1:8879"})
 var run=DirectorRules.create("http-client-runtime")
 run=DirectorRules.resolve(run,false).state
 var client=ResidentClient.new();root.add_child(client);client.answered.connect(func(r):answers.append(r))
 client.setup(run);client.visit("jing")
 await create_timer(.6).timeout
 check(client.live and not client.busy,"client sync and queued street visit complete")
 check(ResidentState.signature(client.world.history)==ResidentState.signature(run.history),"HTTP world matches current checkpoint")
 client.interact("granny")
 await create_timer(.6).timeout
 check(answers.size()==1 and answers[0].get("mode")=="live","validated HTTP interaction reaches client")
 check(client.world.people.granny.last_line!="","committed state card is stored locally")
 check(client.world.people.granny.demeanor_known,"returned demeanor becomes next waiting-state source")
 check(client.world.people.size()==20,"twenty public identities survive JSON envelope")
 client.interact("qiu");client.shutdown()
 await create_timer(.3).timeout
 check(answers.size()==1,"late reply after shutdown cannot enter a new scene")
 client.setup(run);await create_timer(.4).timeout
 client.base_url="http://127.0.0.1:1"
 client.interact("qiu");await create_timer(.6).timeout
 check(answers.size()==2 and answers[-1].get("mode")=="offline","unavailable service returns authored fallback")
 check(not client.busy,"failed HTTP request releases client")
 client.shutdown();client.queue_free()
 print(JSON.stringify({"suite":"resident-http-client","passed":failures.is_empty(),"checks":9,"failures":failures}))
 await process_frame;quit(0 if failures.is_empty() else 1)
