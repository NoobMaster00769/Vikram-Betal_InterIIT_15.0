extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame
		await process_frame

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func run() -> void:
	var level := load("res://Levels/desert_level.tscn").instantiate() as Node2D
	for marker in level.get_node("EnemySpawns").get_children():
		marker.enabled = false
	root.add_child(level)
	current_scene = level
	level.tutorial.close_book()
	await frames(20)
	var player: CharacterBody2D = level.player
	# Two square platforms above the map, with a gap and a higher opposing wall.
	for placement: Vector2 in [Vector2(100,-400), Vector2(240,-432)]:
		var platform := StaticBody2D.new()
		platform.position = placement
		var collider := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(80,80)
		collider.shape = rectangle
		platform.add_child(collider)
		level.add_child(platform)
	await frames(2)
	var max_edge_tilt := 0.0
	var corner_contact := false
	var hovering := false
	var nudged_forward := true
	var idle_sideways_speed := 0.0
	# Balance the capsule at increasing overhangs on both square corners.
	for side: float in [-1.0, 1.0]:
		for overhang: float in [0.0, 1.0, 2.0, 3.0, 4.0]:
			player.facing = side
			player.global_position = Vector2(100 + side * (40 + overhang), -442)
			var edge_x := player.global_position.x
			player.velocity = Vector2.ZERO
			player.sprite.rotation = 0.0
			for tick in range(28):
				await frames(1)
				corner_contact = corner_contact or (player.is_on_floor() and absf(player.get_floor_normal().x) > 0.2)
			if overhang > 0:
				hovering = hovering or player.global_position.y < -432
				nudged_forward = nudged_forward and side * (player.global_position.x-edge_x) > 0.0
				idle_sideways_speed = maxf(idle_sideways_speed, absf(player.velocity.x))
			max_edge_tilt = maxf(max_edge_tilt, absf(player.sprite.rotation))
	check(corner_contact, "Regression exercises rounded-body contact against square platform corners")
	check(max_edge_tilt < deg_to_rad(3.0), "Square ledges never tilt the horse like a slope (max %.1f degrees)" % rad_to_deg(max_edge_tilt))
	check(not hovering, "Unsupported corner contacts cannot leave the horse hovering")
	check(nudged_forward, "The nudge clears the edge in the facing direction on both sides")
	check(idle_sideways_speed < 0.01, "Clearing a ledge adds no persistent sideways velocity")
	player.global_position = Vector2(150,-420)
	player.facing = 1.0
	player.velocity = Vector2.ZERO
	await frames(35)
	check(player.global_position.y > -380, "Rider torso cannot catch on a platform while the horse is below it")
	player.global_position = Vector2(125,-442)
	player.velocity = Vector2.ZERO
	await frames(28)
	Input.action_press("vikram_right")
	var max_gap_tilt := 0.0
	var left_platform := false
	for i in range(45):
		await frames(1)
		if player.global_position.x > 139:
			left_platform = true
			max_gap_tilt = maxf(max_gap_tilt,absf(player.sprite.rotation))
	Input.action_release("vikram_right")
	check(left_platform and max_gap_tilt < deg_to_rad(3.0), "Walking off a ledge into a gap keeps the rider upright")
	# Genuine ramp surfaces must still lean the horse and keep it grounded.
	player.global_position = Vector2(138,-2)
	player.velocity = Vector2.ZERO
	await frames(20)
	Input.action_press("vikram_right")
	var slope_tilt := false
	for i in range(100):
		await frames(1)
		slope_tilt = slope_tilt or (player.is_on_floor() and absf(player.sprite.rotation) > deg_to_rad(10.0))
		if player.position.x >= 232: break
	Input.action_release("vikram_right")
	check(slope_tilt and player.position.x >= 232, "Real rocky ramps still align the mounted horse and remain climbable")
	player.global_position = Vector2(190,-100)
	player.velocity = Vector2.ZERO
	await frames(40)
	var slope_position := player.global_position
	await frames(30)
	check(player.is_on_floor() and player.global_position.distance_to(slope_position) < 0.1, "An idle horse holds its position on a real slope without sliding")
	print("DESERT LEDGE POSE: %d failures" % failures)
	quit(1 if failures else 0)
