extends SceneTree
var checks=0
var failures: Array=[]
var game: Node
var o: WatchDirector
func check(ok: bool,label: String):
	checks+=1
	if not ok:failures.append(label)
func _initialize():call_deferred("go")
func state_to(n: int) -> Dictionary:
	var run=DirectorRules.create("resident-regression")
	while run.night<n:run=DirectorRules.resolve(run,DirectorRules.threat(run)>0,run.night==6).state
	return run
func go():
	if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
	game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
	await create_timer(2.3).timeout
	game.set_process(false);o=game.opening;o.set_process(false)
	var first=DirectorRules.create("resident-first-run")
	var w=ResidentState.create(first)
	check(w.people.size()==20,"first launch creates twenty people without a sidecar")
	check(ResidentState.valid(w,first),"first-run sidecar validates")
	check(not ResidentState.valid(null,first),"null save is an expected recovery path")
	check(ResidentState.load_world(first).people.size()==20,"missing sidecar recovers")
	var lines={}
	for p in ResidentState.profiles().people:
		lines[p.id]=ResidentState.line(w,p.id,first)
		check(lines[p.id].length()>2,"authored line for "+p.id)
		check(ResourceLoader.exists("res://assets/art/streets/people/"+p.id+"_sheet.png"),"motion sheet for "+p.id)
		check(ResourceLoader.exists("res://assets/art/streets/diary/diary_"+p.id+".png"),"diary cover for "+p.id)
	check(lines.values().size()==20 and lines.values().count(lines.granny)==1,"offline voices are distinct")
	var last=state_to(7);w=ResidentState.create(last)
	check(w.history==last.history,"world binds to full checkpoint history")
	var medicine=w.transfers.filter(func(t):return t.prop=="medicine_package")
	if not medicine.is_empty():
		check(medicine[0].holder=="a-qing","medicine begins at pharmacy")
		ResidentState.visit(w,"bridge")
		check(w.transfers.filter(func(t):return t.prop=="medicine_package")[0].holder=="a-qing","origin remains visible while visiting pharmacy")
		ResidentState.visit(w,"jing")
		check(w.transfers.filter(func(t):return t.prop=="medicine_package")[0].holder=="granny","same packet delivered at well")
		var count=w.transfers.size();ResidentState.visit(w,"jing")
		check(w.transfers.size()==count,"revisiting does not duplicate props")
	check(ResidentState.advance(w,first).transfers.is_empty(),"rewinding removes future gifts")
	var changed=last.duplicate(true);changed.history[-1].alarm=not changed.history[-1].alarm
	check(ResidentState.advance(w,changed).history==changed.history,"same-size alternate history rebuilds")
	o.run=state_to(2);game.state=o.run;o.outcome=o.run.history[-1]
	o.step="residents";o._after_morning();await process_frame
	check(o.step=="town" and o.town_view.visible,"morning opens the town overview")
	o.enter_town_street("jing");await process_frame
	check(o.step=="street" and o.street_view.visible,"town entry opens living streets")
	for st in ResidentState.profiles().streets:
		o.street_view.change_street(st.id);await process_frame
		var expected=ResidentState.profiles().people.filter(func(p):return p.street_id==st.id and p.id!="chen").size()
		check(o.street_view.controls.size()==expected,"complete clickable residents in "+st.id)
		check(ResourceLoader.exists("res://assets/art/streets/"+st.id+"_breach.jpg"),"matching mourning plate "+st.id)
	o.street_view.change_street("jing");o.street_view.select_person("granny");await process_frame;await process_frame
	check(not o.street_view.waiting and o.street_view.dialogue.text!="","offline response releases waiting state")
	check(o.street_view.bystander.get("resident_id")=="fu","co-present offline bystander is alive and local")
	o.show_town();await process_frame
	check(o.step=="town" and o.town_view.visible and not o.street_view.visible,"street returns to the same town")
	o.enter_town_street("jing");o.street_view.leave()
	await create_timer(.8).timeout
	check(o.step=="departure" and not o.street_view.visible,"street exit resumes first-night departure")
	o.run=state_to(4);game.state=o.run;o.outcome=o.run.history[-1]
	o.morning_street_done=false;o.step="residents";o._after_morning()
	o.town_view.leave_to(Callable(o,"leave_town"));await create_timer(.8).timeout
	check(o.step=="next_gate" and not o.town_view.visible,"town rest resumes the next-night gate")
	o._enter_night();o._night()
	o.sound.stop_speech();o.ds.stop_tracks(.01)
	o._event({"sound":"dog_calm","gain":-12,"direction":"town"})
	check(o.ds.incidental[-1].p.bus=="DirectorTown","town routing remains connected")
	o.outcome={"night":9,"lost":[]};o.run.history=[]
	check(o._morning_video_path().ends_with("quiet.ogv"),"no-loss ninth dawn uses terminal quiet film")
	o.outcome={"night":4,"lost":[{"id":"fu"}]};o.run.history=[]
	check(o._morning_video_path().ends_with("breach.ogv"),"first loss selects breach insert")
	o.run.history=[{"night":2,"lost":[{"id":"he"}]}]
	check(o._morning_video_path()=="","later loss does not repeat the first-loss insert")
	for id in ["refused","abandoned"]:
		o.run=DirectorRules.create("end-"+id);o._end(id)
		check(o.ending_pages.size()<6,"early ending remains short "+id)
		check(not o.ending_pages.any(func(t):return "我们把" in t),"no author lecture "+id)
	o.resident_client.shutdown();o.street_view.stop_labor();o.sound.shutdown()
	print(JSON.stringify({"suite":"resident-experience","checks":checks,"failures":failures,"passed":failures.is_empty()}))
	game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame;await process_frame
	quit(0 if failures.is_empty() else 1)
