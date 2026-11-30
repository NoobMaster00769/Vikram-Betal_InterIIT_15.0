extends SceneTree
var failures: int = 0
var level: Node2D
var player: CharacterBody2D

func _initialize() -> void:
	call_deferred("run_checks")

func frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame
		await process_frame

func check(value: bool,label: String) -> void:
	if value:
		print("PASS: "+label)
	else:
		failures += 1
		push_error("FAIL: "+label)

func run_checks() -> void:
	change_scene_to_file("res://scenes/levels/Level2_Marvi.tscn")
	await frames(20)
	level = current_scene
	player = level.player
	check(player.is_on_floor() and absf(player.position.y+722)<0.3,"Marvi spawns on the painted top floor")
	check(player.run_speed==115 and player.jump_speed==250 and player.coyote_time==0.11,"Marvi preserves the previous controller's movement")
	check(player.sprite.sprite_frames.get_frame_count("run")==8,"Supplied Marvi run atlas is loaded")
	player.set_hidden(true)
	var turns: Dictionary = {}
	var reported: Dictionary = {}
	var patrol_valid := true
	for i: int in range(1200):
		await frames(1)
		for guard: CharacterBody2D in level.guards:
			if (not guard.is_on_floor() or guard.position.x<guard.point_a.x-4 or guard.position.x>guard.point_b.x+4) and not reported.has(guard):
				print("PATROL DETAIL ",guard.kind," ",guard.point_a," at ",guard.position," floor ",guard.is_on_floor())
				reported[guard]=true
			patrol_valid = patrol_valid and guard.is_on_floor() and guard.position.x>=guard.point_a.x-4 and guard.position.x<=guard.point_b.x+4
			patrol_valid = patrol_valid and guard.sprite.flip_h == (guard.facing>0)
			if guard.facing<0:
				turns[guard]=true
	check(patrol_valid,"All guards stay grounded, within patrol endpoints, and face their movement")
	check(turns.size()==level.guards.size(),"Every patrol reaches an endpoint and turns around")
	for guard: CharacterBody2D in level.guards:
		guard.set_physics_process(false)
		guard.suspicion = 0
	player.set_hidden(false)
	var pagri: CharacterBody2D = level.guards[2]
	pagri.position=Vector2(420,-386)
	pagri.facing=1
	player.position=Vector2(400,-386)
	player.velocity=Vector2.ZERO
	await frames(5)
	check(pagri.can_takedown(player),"Rear approach permits a pagri guard takedown")
	player.position=Vector2(440,-386)
	await frames(3)
	check(not pagri.can_takedown(player),"Front approach cannot perform a quiet takedown")
	var helmet: CharacterBody2D = level.guards[1]
	helmet.position=Vector2(700,-386)
	helmet.facing=1
	player.position=Vector2(680,-386)
	await frames(3)
	check(not helmet.can_takedown(player),"Helmet guard rejects rear takedowns")
	player.position=Vector2(740,-386)
	await frames(3)
	check(helmet.can_see_player(),"Guard sees Marvi within its forward range")
	player.set_hidden(true)
	check(not helmet.can_see_player(),"Cover prevents guard detection")
	player.set_hidden(false)
	player.position=Vector2(800,-210)
	await frames(3)
	check(not helmet.can_see_player(),"A different floor cannot trigger detection")
	player.position=Vector2(576,-722)
	player.velocity=Vector2.ZERO
	await frames(5)
	level._choose_interaction()
	check(level.target==player and level.cover_index==0,"Original upper well offers parchment hide prompt")
	level.interact()
	check(player.hidden_in_cover,"Interacting with the well enters cover")
	level._choose_interaction()
	level.interact()
	check(not player.hidden_in_cover,"Second interaction exits cover")
	player.position=Vector2(400,-386)
	await frames(4)
	level._choose_interaction()
	check(level.target==pagri,"Rear guard receives takedown prompt")
	level.interact()
	await frames(30)
	check(pagri.resting and player.action_left==0,"Takedown completes into resting state and restores movement")
	helmet.position=Vector2(770,-386)
	player.position=Vector2(744,-386)
	player.velocity=Vector2.ZERO
	await frames(5)
	level._choose_interaction()
	check(level.target==level.levers[0],"Upper lever is reachable from the middle walkway")
	level.interact()
	await frames(85)
	check(level.used[0] and level.boxes[0].released and level.boxes[0].landed,"Lever animates and releases the suspended crate")
	check(helmet.resting,"Falling crate knocks down an armoured guard")
	level.caught()
	await frames(100)
	check(not level.retrying and player.position.distance_to(player.spawn_point)<0.3,"Spotted transition returns Marvi to the upper start")
	check(not level.guards.any(func(g):return g.resting) and not level.boxes[0].released and not level.used[0],"Retry resets guards, crates and levers together")
	for guard: CharacterBody2D in level.guards:
		guard.set_physics_process(false)
	player.position=Vector2(750,-18)
	player.velocity=Vector2.ZERO
	await frames(5)
	check(level.finished,"The lower gate completes the downward route")
	print("CASTLE CHECKS: "+str(failures)+" failure(s)")
	quit(1 if failures else 0)
