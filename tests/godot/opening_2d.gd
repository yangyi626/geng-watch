extends SceneTree
## Check actual scene graph, timing, unlimited replay, sound fades and refusal return.
var game: Node
var o: WatchOpening
var checks = 0
var failed = false
var captures = ""
func _initialize():
	call_deferred("run")
	create_timer(90).timeout.connect(func(): printerr("2D timeout"); quit(1))
func require(value: bool,message: String):
	checks += 1
	if not value: failed = true; printerr("2D FAIL: "+message)
func frames(n=3):
	for i in range(n): await process_frame
func audit(node: Node):
	require(not node is Node3D,"no3D node: "+str(node.get_path()))
	for child in node.get_children(): audit(child)
func picture(name: String):
	if captures.is_empty(): return
	await frames(6)
	await RenderingServer.frame_post_draw
	require(root.get_texture().get_image().save_png(captures.path_join(name+".png"))==OK,"capture "+name)
func run():
	if not "geng-godot-test" in OS.get_user_data_dir(): quit(2); return
	var args=OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i]=="--capture-dir" and i+1<args.size(): captures=args[i+1]
	if not captures.is_empty(): DirAccess.make_dir_recursive_absolute(captures)
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	o=game.opening
	for i in range(600):
		if o.load_done: break
		await process_frame
	o.set_process(false)
	o.advance(3.1)
	audit(game)
	require(o.world is Node2D and game.world is Node2D and root.disable_3d,"entire application uses2D scene state")
	require(o.world.chen is Sprite2D and o.world.sparks is GPUParticles2D,"sprite character and2D particles")
	require(o.world.lamp_glow is ColorRect,"lamp uses radial ColorRect")
	await picture("01-flat-title")
	o.advance(6.1)
	require(o.view.corner.modulate.a==0,"first-launch hint fades naturally")
	o.new_opening();o.advance(57)
	require(o.view.main.modulate.a==1 and o.view.main.text=="他唯一的敌人，是不确定。","last information line remains while awaiting input")
	require(o.view.halo,"halo waits for readiness")
	await picture("02-last-line-and-halo")
	var touch=InputEventScreenTouch.new();touch.pressed=true;touch.position=Vector2(25,140)
	o.input_event(touch);o.advance(1.1)
	require(o.step=="handover","touch anywhere enters the2D tower")
	o.advance(9)
	await picture("03-flat-lamplight")
	var old_level=o.sound.speech.volume_db
	o.skip();o.advance(.15)
	require(o.step=="handover_skip" and o.sound.speech.volume_db<old_level-3,"skip fades speech for0.3 seconds")
	o.advance(.2)
	require(o.step=="handover" and o.stage==3 and not o.practice_done,"skip still requires actual mallet practice")
	o.skip();require(not o.practice_done,"repeated skips cannot grant practice")
	o.sound.stop_speech();o.strike();o.advance(.1)
	require(o.step=="choice","completed trial enters handover question")
	o.advance(1.3)
	require(o.view.choice_second.modulate.a==0 and not o.view.actions.visible,"question starts one sentence at a time")
	o.advance(1.1)
	require(o.view.choice_second.modulate.a>0 and not o.view.lower.visible,"second sentence precedes the question")
	o.advance(1.8)
	await picture("04-incremental-choice")
	o.refuse_watch();o.advance(24.5)
	require(game.settings.refused_return_pending and o.refusal_done,"refusal records the future response")
	await picture("05-refusal")
	o.title();o.new_opening();o.skip();o.advance(.35);o.skip();o.advance(.35);o.sound.stop_speech();o.strike();o.advance(.1);o.advance(4.1);o.accept_watch();o.advance(5.0)
	require(o.return_line and not game.settings.refused_return_pending,"subsequent acceptance consumes the extra line once")
	o.advance(.6)
	require(o.sound.speaking=="chen_return_after_refusal","Chen says the new return-after-refusal line")
	o.advance(15)
	require(o.step=="listen","companionship listening begins")
	for i in range(3): o.focus_sea()
	require(o.replay_count==3 and o.latest_cue=="seabird_flock","bird cue supports unlimited repeats")
	o.advance(20.1);o.focus_sea();o.focus_sea()
	require(o.replay_count==5 and not o.oar_pending and o.latest_cue=="oar_single","oar replays repeatedly without repeating the explanation")
	o.advance(20.1);o.focus_sea();o.focus_sea()
	require(o.latest_cue=="dog_bark" and o.replay_count==7,"dog is now the direction's replayable latest cue")
	o.advance(15);o.focus_sea()
	require(o.latest_cue=="oar_single" and o.latest_level==-12,"far oar is single automatic cue, available through explicit replay")
	o.advance(16)
	require(o.view.remaining<=20 and not o.view.wait_button.visible,"last20s offers text and the drum, not an extra decision button")
	o._voice_done("chen_night1_05");o.advance(.2)
	require(not o.sound.heartbeat.playing and o.sound.sea.volume_db<=-30,"decision pause suppresses heartbeat and sea")
	o.advance(4.1)
	require(o.sound.heartbeat.playing,"heartbeat resumes after the four-second quiet judgment")
	await picture("06-amber-final-countdown")
	o.strike()
	require(o.step=="long" and not o.sound.heartbeat.playing and o.sound.active.is_empty(),"formal strike first creates absolute silence")
	o.advance(.1)
	require(o.sound.active.size()==2,"drum attack and tail follow the brief silence")
	o.advance(10)
	require(game.state.trust==67,"first alarm settlement preserves the exact trust rule")
	o.advance(5.9);await picture("07-paper-settlement")
	o.advance(12)
	require(o.step=="stone" and o.view.ledger,"Stone event stays in the paper page style")
	await picture("08-stone-page")
	o.stone_choice("teach");o.advance(8.1);o.advance(10.1);o.finish_to_night();await frames()
	require(game.phase=="night" and game.state.night==2,"next entrance starts the second night")
	audit(game)
	game._update_hud()
	require(game.status_label.text.is_empty() and game.caption.text.is_empty(),"no tutorial prompts remain from night2")
	print(JSON.stringify({"suite":"fully2D storyboard","checks":checks,"passed":not failed}))
	if failed:game.audio.shutdown();quit(1)
	else:await game._quit()
