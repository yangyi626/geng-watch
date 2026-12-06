extends SceneTree
func _initialize():call_deferred("go")
func go():
 if "geng-godot-test" not in OS.get_user_data_dir():quit(2);return
 var game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await create_timer(2).timeout
 game.set_process(false);var o=game.opening;o.set_process(false)
 o.run=DirectorRules.create("finished-save-backup")
 while o.run.night<9:o.run=DirectorRules.resolve(o.run,DirectorRules.threat(o.run)>0,o.run.night==6).state
 var record={"format":"geng-director","version":7,"gate":"night","state":o.run.duplicate(true)}
 WatchStore.atomic_json(o.SAVE_FILE,record);WatchStore.atomic_json(o.SAVE_FILE,record)
 var backup_created=FileAccess.file_exists(o.SAVE_FILE+".bak")
 o._end("hearth")
 var cleared=o.load_director_save().is_empty()
 print(JSON.stringify({"suite":"ending-checkpoint","passed":backup_created and cleared,"checks":2,"backup_created":backup_created,"finished_checkpoint_cleared":cleared}))
 game._clear_opening();game.presentation.shutdown();game.audio.shutdown();game.queue_free();await process_frame;quit(0 if backup_created and cleared else 1)
