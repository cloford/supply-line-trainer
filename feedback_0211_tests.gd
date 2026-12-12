extends SceneTree
var failures:Array[String] = []
var checks := 0
var game
func check(ok:bool,message:String)->void:
	checks += 1
	if not ok:failures.append(message)
func _init()->void:call_deferred("run")
func capture(name:String)->void:
	var output := OS.get_environment("SLT_CAPTURE_OUTPUT")
	if output.is_empty() or DisplayServer.get_name()=="headless":return
	game.countdown_display.clear()
	game._update_hud()
	game._update_collection_hud()
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"feedback capture")
func run()->void:
	if OS.get_environment("SLT_TEST_DATA") != "1":quit(2);return
	game = load("res://main.tscn").instantiate()
	game.is_test_mode = true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.get_viewport().focus_exited.disconnect(game._on_focus_lost)
	game.data.progression.preserved_weapons = [0,1,2,3,4]
	game.data.settings.shot_sound = 3
	game.data.settings.hit_sound = 3
	game.data.settings.effects_enabled = false
	for equipped in [false,true]:
		game.data.marker_equipped = equipped
		for weapon in 5:
			game._show_prep()
			game.selected_weapon = weapon
			game.selected_measurement = false
			game._start_training()
			game.intro_session = false
			game.mode = game.Mode.TRAINING
			game.mouse_blocked = false
			game.training_elapsed = 0.5
			game.camera.look_at(game.targets[0].global_position)
			if weapon != 4:
				var center:Dictionary = game._ray_hit()
				game.camera.look_at(game.targets[0].global_position+Vector3(float(Balance.DIFFICULTY[game.training_difficulty].radius)*0.7,0,0))
				var edge:Dictionary = game._ray_hit()
				check(not edge.is_empty() and float(center.q)>float(edge.q),"raw accuracy preserved")
				check(equipped or (float(center.precision)==0.0 and float(edge.precision)==0.0),"same center edge unmarked")
				game.camera.look_at(game.targets[0].global_position)
			var before:Dictionary = game._training_result()
			if weapon == 1:
				Input.action_press("shoot")
				game._process_weapon(0.2)
				Input.action_release("shoot")
			elif weapon == 4:
				var projectile := TrainingExtras.launch(Vector3.ZERO,Vector3.FORWARD,0)
				projectile["generation"] = game.grenade_generation
				game.stats.shots = 1
				game._explode(projectile,{"position":game.targets[0].global_position,"direct_index":0})
			else:game._fire_shot()
			var added := int(game._training_result().score)-int(before.score)
			check(added>0,"weapon scores "+str(weapon))
			var popup:Label = game.score_popups.back()
			check(popup.text == "+%d" % added,"real award popup "+str(weapon))
			check(game.hit_label.text == "","no duplicate lower HUD")
			check(equipped or float(game.stats.center_bonus)==0.0,"unequipped center uniform")
			if not equipped:await capture("points-weapon-%d" % weapon)
			if weapon == 1:
				var count:int = game.score_popups.size()
				Input.action_press("shoot")
				game._process_weapon(0.02)
				Input.action_release("shoot")
				check(game.score_popups.size()==count,"AR short bucket")
				check(game.tracking_popup.text == "+%d" % (int(game._training_result().score)-int(before.score)),"AR total exact")
			game.reward_committed = true
			game._clear_targets()
	for effects in [false,true]:
		game.data.settings.effects_enabled = effects
		game._show_prep()
		game.selected_weapon = 0
		game.selected_measurement = false
		game._start_training()
		game.intro_session = false
		game.mode = game.Mode.TRAINING
		game.mouse_blocked = false
		game.training_elapsed = 1.0
		game.camera.look_at(game.targets[0].global_position)
		game._spawn_equipment_target(0)
		check(game.equipment_target != null,"equipment independently spawns")
		if game.equipment_target:
			var normal_position:Vector3 = game.targets[0].position
			game.camera.look_at(game.equipment_target.global_position)
			var before:Dictionary = game._training_result()
			game._fire_shot()
			var added := int(game._training_result().score)-int(before.score)
			check(game.score_popups.back().text == "+%d  ×10" % added,"equipment exact award with multiplier")
			check(int(game.stats.rare_bonus)*10 == added*9,"equipment exactly tenfold")
			check(game.equipment_target == null and game.targets[0].position == normal_position,"equipment kill preserves normal target")
			check(game.equipment_kills[0]==1,"catalog counted once")
			await capture("points-equipment-"+str(effects))
		game.reward_committed = true
		game._clear_targets()
	for dimensions in [Vector2(1280,720),Vector2(1024,768),Vector2(1920,1080)]:
		for point in [Vector2(-500,-500),dimensions+Vector2(500,500),dimensions*0.5]:
			var pos:Vector2 = game.score_popup_position(point,dimensions,Vector2(180,40))
			check(pos.x>=0 and pos.y>=0 and pos.x+180<=dimensions.x and pos.y+40<=dimensions.y,"popup bounds")
	game.queue_free()
	for frame in 6:await process_frame
	if failures.is_empty():print("FEEDBACK_0211_OK checks=",checks);quit(0)
	else:
		for message in failures:push_error(message)
		quit(1)
