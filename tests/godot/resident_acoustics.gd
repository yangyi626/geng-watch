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
 await create_timer(2.1).timeout
 game.set_process(false);var o=game.opening;o.set_process(false)
 o.run=DirectorRules.create("window-acoustics");var result=DirectorRules.resolve(o.run,false);o.run=result.state;o.outcome=result.report;game.state=o.run;o.step="residents";o._after_morning();o.enter_town_street("jing")
 var view=o.street_view
 var player=view.labor.qiu
 var bus=AudioServer.get_bus_index(player.bus)
 var capture=AudioEffectCapture.new();AudioServer.add_bus_effect(bus,capture)
 var tone=AudioStreamWAV.new();tone.format=AudioStreamWAV.FORMAT_16_BITS;tone.mix_rate=44100;tone.loop_mode=AudioStreamWAV.LOOP_FORWARD;tone.loop_end=44100
 var pcm=PackedByteArray();pcm.resize(44100*2)
 for i in range(44100):pcm.encode_s16(i*2,int(8000*(sin(TAU*400*i/44100.0)+sin(TAU*6000*i/44100.0))))
 tone.data=pcm;player.stream=tone;player.play()
 var energies=[]
 for state in ["open","closed"]:
  o.resident_client.world.people.qiu.window=state
  await create_timer(.8).timeout
  capture.clear_buffer();await create_timer(.4).timeout
  var samples=capture.get_buffer(capture.get_frames_available());var total=0.0;var high=0.0;var count=0;var prev=0.0
  for sample in samples:
   if sample.length_squared()<.0000000001:continue
   var mono=(sample.x+sample.y)*.5;total+=mono*mono;high+=(mono-prev)*(mono-prev);prev=mono;count+=1
  energies.append({"total":total/maxi(count,1),"high":high/maxi(count,1),"db":player.volume_db,"cutoff":AudioServer.get_bus_effect(bus,0).cutoff_hz})
 check(absf(energies[1].db-energies[0].db+6)<.1,"window volume reduction is exactly six dB")
 check(energies[1].cutoff==1500,"closed window lowpass reaches 1.5 kHz")
 check(energies[0].total>0 and energies[1].total<energies[0].total*.4,"recorded sound is quieter behind closed window")
 check(energies[1].high<energies[0].high*.12,"recorded high frequency content is occluded")
 o.resident_client.world.people.qiu.demeanor="guarded_cold";view.select_person("qiu")
 check(player.playing,"guarded resident keeps working while waiting")
 o.resident_client.world.people.qiu.demeanor="grieving_silent"
 view._process(.1)
 check(not player.playing,"grieving resident does not resume work on fallback")
 AudioServer.remove_bus_effect(bus,1);o.sound.shutdown();view.stop_labor();o.resident_client.shutdown()
 print(JSON.stringify({"suite":"resident-acoustics","checks":checks,"failures":failures,"passed":failures.is_empty(),"captured":energies}))
 game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame;await create_timer(.8).timeout;quit(0 if failures.is_empty() else 1)
