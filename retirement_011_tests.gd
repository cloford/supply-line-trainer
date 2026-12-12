extends SceneTree
var game
var failures:Array[String] = []
var checks := 0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool, text:String)->void:
	checks += 1
	if not ok: failures.append(text)
func run()->void:
	game = load("res://next_game.gd").new()
	game.is_test_mode = true
	root.add_child(game)
	await process_frame
	check(game.combat.state.is_empty(), "boot initialized retired combat")
	for key in ["names", "armor", "protection", "deployed", "front", "enemy_hp", "measurement_counts", "profiles", "previous_profiles", "combat_state"]:
		game.data.erase(key)
	game._show_prep()
	game._open_help()
	check(not "兵士" in game.info_text.text and not "部隊" in game.info_text.text, "help exposes retired features")
	game._close_info()
	check("コレクション" in game.navigation_buttons[1].text, "collection navigation missing")
	game.data.progression.preserved_weapons = [0,1,2,3,4]
	game.tab_panel.refresh(game.data,0,false)
	for node in game.tab_panel.find_children("*","Button",true,false):
		check(not ("兵士" in node.text or "測定" in node.text), "Tab exposes retired measurement")
	game.selected_measurement = true
	game._start_training()
	game._presentation_drawn_for_test()
	for frame in 40:
		game._process(0.1)
		if game.mode == game.Mode.TRAINING: break
	check(not game.training_measurement and game.mode == game.Mode.TRAINING, "measurement can still start")
	game.training_elapsed = 1.0
	await game._finish_training(false)
	check(game.mode == game.Mode.RESULT and game.reward_committed, "normal finish depends on army data")
	check(not game.adopt_button.visible and not game.trial_button.visible, "result exposes adoption/trial")
	check(game.combat.state.is_empty(), "finish initialized retired combat")
	var record:Dictionary = game.last_result_record.duplicate(true)
	record.measurement = {"conditions": {"legacy":true}, "weapon":0}
	game._show_records()
	game._open_history_record(record)
	check(game.result_title.text.contains("過去") and not game.adopt_button.visible, "old measurement is not read only")
	game._open_v2_result_details()
	check(game.info_text.text.contains("閲覧専用"), "historic detail missing readonly condition")
	game._close_info()
	game._show_prep()
	game._show_army()
	check(not game.army_panel.visible, "legacy destination opened army")
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("RETIREMENT_011_OK checks=",checks)
		quit(0)
	else:
		for failure in failures: push_error(failure)
		quit(1)
