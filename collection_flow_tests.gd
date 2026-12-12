extends SceneTree
var game
var checks := 0
var failures:Array[String] = []
var last_exact_gain := 0.0
func _init()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
	checks += 1
	if not ok:failures.append(message);push_error(message)
func settle(frames:int=4)->void:
	for frame in frames:await process_frame
func snap(name:String)->void:
	await settle()
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("SLT_CAPTURE_OUTPUT").path_join(name+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"capture "+name)
func fire(offset:float=0.0)->int:
	game.mode = game.Mode.TRAINING
	game.mouse_blocked = false
	game.app_focused = true
	game.training_elapsed += 0.4
	game.target_spawn_times[0] = game.training_elapsed
	game.last_success_time = -99.0
	game.streak = 0
	var radius:float = Balance.DIFFICULTY[game.training_difficulty].radius
	game.camera.look_at(game.targets[0].global_position+Vector3(radius*offset,0,0))
	var exact_before:float = game._training_result().exact_points
	var before:int = game._training_result().score
	game._fire_shot()
	last_exact_gain = float(game._training_result().exact_points)-exact_before
	game._update_hud()
	game._update_progress_ui()
	game._update_collection_hud()
	return int(game._training_result().score)-before
func wait_switch()->void:
	var deadline := Time.get_ticks_msec()+15000
	while (game.switch_in_progress or game.durable_busy) and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.switch_in_progress and not game.durable_busy,"commit completes")
func find_button(node:Node,text:String)->Button:
	if node is Button and node.text == text:return node
	for child in node.get_children():
		var found := find_button(child,text)
		if found:return found
	return null
func run()->void:
	if OS.get_environment("SLT_TEST_DATA")!="1":quit(2);return
	var fixture := V2Save.defaults()
	fixture.intro_seen = true
	fixture.guidance_credited = true
	fixture.help_seen = true
	fixture.v2_notice_seen = true
	fixture.settings.auto_update = false
	fixture.settings.auto_apply_update = false
	fixture.settings.sensitivity = 12.3456789
	fixture.settings.dpi = 1600.0
	check(V2Save.save_data(fixture),"fresh save")
	root.size = Vector2i(1280,720)
	DisplayServer.window_set_size(Vector2i(1280,720))
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.get_viewport().focus_exited.disconnect(game._on_focus_lost)
	await settle(10)
	game._show_prep()
	check(not game.is_test_mode,"real durable save path")
	check(CollectionRewards.total(game.data)==0 and not game.data.marker_equipped,"fresh gauge unmarked")
	game.start_button.pressed.emit()
	game.intro_session = false
	game.countdown_display.clear()
	game.mode = game.Mode.TRAINING
	for hit in 10:
		check(fire()>0,"actual hit "+str(hit+1))
		await settle(2)
	check(CollectionRewards.total(game.data)==10,"ten actual kills credited")
	check(CollectionRewards.model(game.data).marker_owned,"first marker earned")
	await snap("flow-720-training-score-gauge")
	game.tab_held = true
	game._open_tab()
	check(not game.tab_panel.marker_button.disabled,"marker enabled in Tab")
	game.tab_panel.marker_button.pressed.emit()
	await wait_switch()
	check(game.data.marker_equipped,"Tab equipped marker")
	game._close_tab()
	var center := fire()
	var edge := fire(0.7)
	check(center>edge,"equipped center awards more")
	game.tab_held = true
	game._open_tab()
	game.tab_panel.marker_button.pressed.emit()
	await wait_switch()
	check(not game.data.marker_equipped,"Tab unequipped marker")
	game._close_tab()
	var plain_center := fire()
	var plain_center_exact := last_exact_gain
	var plain_edge := fire(0.7)
	check(is_equal_approx(plain_center_exact,last_exact_gain) and absi(plain_center-plain_edge)<=1,"unequipped center edge equal before conserved rounding carry")
	var expected_total := CollectionRewards.total(game.data)
	await game._finish_training(false)
	check(game.mode==game.Mode.RESULT,"normal finish result")
	var collection_button := find_button(game.result_panel,"コレクションを見る")
	check(collection_button!=null,"result collection navigation")
	if collection_button:collection_button.pressed.emit()
	check(game.equipment_view.visible,"collection through result")
	await snap("flow-720-collection")
	root.size = Vector2i(1024,768)
	DisplayServer.window_set_size(Vector2i(1024,768))
	await snap("flow-768-collection")
	game.equipment_view.close_button.pressed.emit()
	game.start_button.pressed.emit()
	game.intro_session = false
	game.countdown_display.clear()
	game.mode = game.Mode.TRAINING
	check(fire()>0,"new practice after collection")
	await snap("flow-768-training-score-gauge")
	expected_total += 1
	await game._finish_training(false)
	check(await game._flush_current(),"flush real save")
	var saved := V2Save.load_data()
	check(CollectionRewards.total(saved)==expected_total,"reload count exact once")
	check(not saved.marker_equipped and CollectionRewards.model(saved).marker_owned,"reload ownership and unequip")
	check(is_equal_approx(float(saved.settings.sensitivity),12.3456789) and float(saved.settings.dpi)==1600.0,"settings preserved")
	check(not saved.has("migration_failed"),"save validates")
	game.queue_free()
	await settle(8)
	print("COLLECTION_FLOW_0211 checks=",checks," failures=",failures.size()," total=",expected_total," equipped_center=",center," edge=",edge," plain=",plain_center,"/",plain_edge)
	quit(0 if failures.is_empty() else 1)
