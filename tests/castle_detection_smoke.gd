extends SceneTree

var failures: int = 0
var level: Node2D
var guard: CharacterBody2D
var player: CharacterBody2D

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: "+label)
	else:
		failures += 1
		push_error("FAIL: "+label)

func setup(distance: float) -> void:
	guard.reset_guard()
	guard.position = Vector2(550,-723)
	guard.facing = 1
	player.position = guard.position+Vector2(distance,0)
	player.hidden_in_cover = false
	player.takedown_target = null
	player.action_left = 0

func run_checks() -> void:
	change_scene_to_file("res://Levels/Castle_Level.tscn")
	await scene_changed
	level = current_scene
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	player = level.player
	for g: CharacterBody2D in level.guards:
		g.set_physics_process(false)
	guard = level.get_node("Guards/UpperHelmet")
	player.set_physics_process(false)
	level.set_physics_process(false)
	await physics_frame
	await process_frame
	setup(110)
	guard._update_detection(0.1)
	var far_suspicion: float = guard.suspicion
	setup(55)
	guard._update_detection(0.1)
	check(guard.suspicion > far_suspicion*1.5 and not level.retrying,"Nearby Marvi raises suspicion much faster than distant Marvi")
	guard._physics_process(1.0/60.0)
	check(guard.alert_left > 0 and guard.velocity.x == 0,"Guard interrupts patrol to investigate a clear sighting")
	player.position.x = guard.position.x-60
	var crossing_suspicion: float = guard.suspicion
	guard._physics_process(1.0/60.0)
	check(guard.facing == 1 and guard.suspicion == crossing_suspicion and not guard.can_see_player(),"Alert memory cannot detect Marvi behind the visible cone")
	setup(130)
	guard.alert_left = 1
	guard._update_detection(0.2)
	check(guard.suspicion == 0 and not guard.can_see_player(),"Scaled guard cannot detect beyond the drawn cone's far edge, even when alerted")
	setup(55)
	player.position.y += 35
	guard._update_detection(0.2)
	check(guard.suspicion == 0 and not guard.can_see_player(),"Marvi below the visible cone is not detected")
	setup(55)
	player.position.y -= 35
	guard._update_detection(0.2)
	check(guard.suspicion == 0 and not guard.can_see_player(),"Marvi above the visible cone is not detected")
	setup(-55)
	guard.facing = -1
	check(guard.can_see_player(),"Left-facing cone detects Marvi inside its visible area")
	player.position.x = guard.position.x-130
	check(not guard.can_see_player(),"Left-facing cone obeys the same scaled range")
	setup(-22)
	guard._update_detection(0.3)
	check(guard.suspicion == 0 and not level.retrying,"Unaware guards allow a quiet rear approach")
	setup(20)
	player.hidden_in_cover = true
	guard._update_detection(0.5)
	check(guard.suspicion == 0 and not level.retrying,"Cover protects Marvi even at close range")
	setup(8)
	player.position.y += 90
	guard._update_detection(0.1)
	check(not level.retrying and guard.suspicion == 0,"Proximity does not catch Marvi on another floor")
	setup(-8)
	player.takedown_target = guard
	player.action_left = 0.4
	guard._update_detection(0.1)
	check(not level.retrying,"An active rear takedown is not interrupted by contact detection")
	setup(65)
	guard._update_detection(0.1)
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(8,70)
	shape.shape = rectangle
	wall.add_child(shape)
	wall.position = Vector2(580,-750)
	level.add_child(wall)
	await physics_frame
	await process_frame
	var before: float = guard.suspicion
	guard._update_detection(0.3)
	check(guard.suspicion == before and not guard.can_see_player(),"A wall blocks detection even while the guard remembers Marvi")
	var ends_at_wall := true
	for point: Vector2 in guard.vision_polygon:
		ends_at_wall = ends_at_wall and guard.to_global(point).x <= 576.1
	check(ends_at_wall,"Visible cone stops at the front of the wall")
	guard._update_detection(1.2)
	check(guard.alert_left == 0 and guard.suspicion < before,"Guard eventually calms down after losing sight")
	player.position.x = 570
	guard.position.x = 590
	guard.facing = -1
	guard._update_detection(0.1)
	check(not level.retrying,"Close detection cannot catch through a wall")
	guard.position.x = 575
	guard.facing = 1
	player.position.x = 610
	check(not guard.can_see_player() and guard.vision_polygon.is_empty(),"A cone starting inside a wall cannot see out through it")
	wall.free()
	await physics_frame
	await process_frame
	setup(55)
	guard._update_detection(0.3)
	check(level.retrying,"Sustained nearby sight catches Marvi before she reaches contact distance")
	level.retrying = false
	setup(25)
	guard._update_detection(1.0/60.0)
	check(level.retrying and guard.suspicion == 1,"Walking close in front triggers a catch immediately")
	level.retrying = false
	setup(-8)
	guard._update_detection(1.0/60.0)
	check(not level.retrying,"Rear proximity cannot catch Marvi outside the visible cone")
	print("CASTLE DETECTION CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
