extends SceneTree
## Capture actual mixed stereo to verify the2D migration preserved directional hearing.
var game: Node
var capture: AudioEffectCapture
var checks=0
var failed=false
func _initialize(): call_deferred("run")
func require(value: bool,why: String):
	checks+=1
	if not value: failed=true;printerr("AUDIO2D FAIL: "+why)
func listen(direction: String) -> Vector2:
	game.audio.stop_clues()
	capture.clear_buffer()
	game.audio.cue({"kind":"oar","sample":"oar","direction":direction,"duration":1.0,"intensity":.7})
	await create_timer(.65).timeout
	var frames=capture.get_buffer(capture.get_frames_available())
	var energy=Vector2.ZERO
	for sample in frames:energy+=sample*sample
	game.audio.stop_clues()
	return Vector2(sqrt(energy.x/maxi(1,frames.size())),sqrt(energy.y/maxi(1,frames.size())))
func run():
	if not "geng-godot-test" in OS.get_user_data_dir():quit(2);return
	game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
	for i in range(3):await process_frame
	game._clear_opening()
	game.settings.volume=1.0;game.settings.effects=1.0;game._apply_settings()
	capture=AudioEffectCapture.new();capture.buffer_length=3
	var bus=AudioServer.get_bus_index("Clues");var index=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,capture)
	var west=await listen("west")
	var east=await listen("east")
	require(west.x>west.y*1.2,"west sounds stronger in the left channel")
	require(east.y>east.x*1.2,"east sounds stronger in the right channel")
	require(minf(west.x,east.y)>.001,"both directional samples produce audible mixed frames")
	AudioServer.remove_bus_effect(bus,index)
	print(JSON.stringify({"suite":"mixed2D stereo","checks":checks,"passed":not failed,"west":[west.x,west.y],"east":[east.x,east.y]}))
	if failed:game.audio.shutdown();quit(1)
	else:await game._quit()
