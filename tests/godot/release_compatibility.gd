extends SceneTree
## Exercise the actual title, credits and release resources under the target engine.
var checks = 0
var failures: Array = []
func check(value: bool, label: String):
	checks += 1
	if not value: failures.append(label)
func _initialize(): call_deferred("run")
func run():
	if "geng-godot-test" not in OS.get_user_data_dir(): quit(2); return
	var version = Engine.get_version_info()
	check(version.major == 4 and version.minor == 7 and version.status == "stable","actual Godot 4.7 stable")
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(3.5).timeout
	check(game.opening.step == "title","native game reaches title")
	var menu_has_license = false
	for item in game.opening.view.menu_actions.get_children():
		if item is Button and item.text == "制作与许可": menu_has_license = true
	check(menu_has_license,"license page accessible from current title")
	game._show_credits()
	var texts = ""
	var source_button = false
	for item in game.overlay_body.get_children():
		if item is Label: texts += item.text + "\n"
		if item is Button and item.text == "查看本版本完整源码": source_button = true
	check("项目代码：AGPL-3.0-only" in texts,"actual credits state code license")
	check("CC BY 4.0" in texts and "CC BY-SA 3.0" in texts,"team and third party licenses distinct")
	check(source_button,"source access button exists")
	check("ElevenLabs" not in texts and "MiniMax" not in texts and "Suno" not in texts,"no supplier processing records in credits")
	for path in ["LICENSE","ASSET_LICENSE.md","NOTICE.md","AUDIO_CREDITS.md","data/asset_licenses.json",
		"LICENSES/GODOT.txt","LICENSES/GODOT-COPYRIGHT.txt","LICENSES/CC-BY-4.0.txt"]:
		check(FileAccess.file_exists("res://" + path),"distributed license resource " + path)
	check(game.get_viewport().disable_3d,"2D viewport")
	print(JSON.stringify({"suite":"Godot 4.7 runtime and licensing","checks":checks,"passed":failures.is_empty(),"failures":failures,"engine":version.string}))
	if failures.is_empty(): await game._quit()
	else: quit(1)
