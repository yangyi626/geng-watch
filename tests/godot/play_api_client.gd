extends SceneTree
var failures=[]
var checks=0
var answers=[]
func check(ok,label):
	checks+=1
	if not ok:failures.append(label)
func _initialize():call_deferred("go")
func go():
	if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
	WatchStore.atomic_json("user://watch-residents-endpoint.json",{"base_url":"http://127.0.0.1:8881/residents","anonymous":true,"interaction_timeout_seconds":12})
	var run=DirectorRules.resolve(DirectorRules.create("anonymous-http-client"),false).state
	var client=ResidentClient.new();root.add_child(client);client.answered.connect(func(value):answers.append(value))
	client.setup(run);client.visit("jing")
	await wait_ready(client)
	check(client.live and not client.busy,"anonymous admission, sync and queued visit complete")
	check(client.play_session.length()>=20,"automatically acquired play session")
	check(client.token=="","no manually configured API key or service token")
	check(client._headers().has("X-Geng-Play-Session: "+client.play_session),"session is sent on resident requests")
	check(client.interaction_timeout==12,"client gives decision plus prose enough time")
	check(client.control_timeout==15,"anonymous control requests allow an Internet TLS handshake")
	check(ResidentState.signature(client.world.history)==ResidentState.signature(run.history),"resident snapshot matches the actual watch checkpoint")
	client.interact("granny");await create_timer(1).timeout
	check(answers.size()==1 and answers[0].get("mode")=="live","two-provider fixture result reaches actual Godot client")
	var saved=WatchStore.read_json("user://watch-play-session.json")
	var previous=client.play_session
	check(saved is Dictionary and saved.session_id==previous,"play session persists outside the exported project")
	client.shutdown();client.setup(run);await wait_ready(client)
	check(client.play_session==previous,"reconnecting preserves the same seat and allowance")
	client.shutdown();client.queue_free();await process_frame
	print(JSON.stringify({"suite":"anonymous-play-api-client","passed":failures.is_empty(),"checks":checks,"failures":failures}));quit(0 if failures.is_empty() else 1)
func wait_ready(client):
	var deadline=Time.get_ticks_msec()+6000
	while client.busy and Time.get_ticks_msec()<deadline:await process_frame
