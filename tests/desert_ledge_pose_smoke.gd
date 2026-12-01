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
			player.respawn()
			player.facing = side
			player.global_position = Vector2(100 + side * (40 + overhang), -442)
			var edge_x := player.global_position.x
			player.velocity = Vector2.ZERO
			player.sprite.rotation = 0.0
			for tick in range(50):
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
	check(nudged_forward, "Gradual movement clears unsupported corners on both sides")
	check(idle_sideways_speed < 0.01, "Clearing a ledge adds no persistent sideways velocity")
	player.respawn()
	player.global_position = Vector2(138, -442)
	player.velocity = Vector2.ZERO
	await frames(15)
	var supported_edge := player.global_position
	await frames(45)
	check(player._ledge_release_left == 0.0 and player.global_position.distance_to(supported_edge) < 0.1, "Standing on a supported edge never triggers a backstep or jitter")
	# A short jump can hook the rider's upper collider over the destination lip.
	# Hold toward the wall throughout, as in the reported pit-edge hang.
	for side: float in [-1.0, 1.0]:
		for overhang: float in [8.0, 12.0]:
			player.respawn()
			player.facing = -side
			player.global_position = Vector2(100 + side * (40 + overhang), -420)
			player.velocity = Vector2(0, 80)
			var start_x := player.global_position.x
			var action := "vikram_left" if side > 0.0 else "vikram_right"
			Input.action_press(action)
			var released := false
			var backed_away := false
			var biggest_step := 0.0
			var backstep_frames := 0
			var backward_gait := false
			var reversed_direction := false
			for tick in range(45):
				var previous_x := player.global_position.x
				var was_releasing: bool = player._ledge_release_left > 0.0
				await frames(1)
				if player._ledge_release_left > 0.0:
					released = true
					backed_away = backed_away or side * (player.global_position.x - start_x) > 5.0
					biggest_step = maxf(biggest_step, absf(player.global_position.x - previous_x))
					backstep_frames += 1
					backward_gait = backward_gait or (player.sprite.animation == &"run" and player.sprite.get_playing_speed() < 0.0)
					if was_releasing and player.global_position.y < -380:
						reversed_direction = reversed_direction or side * (player.global_position.x - previous_x) < -0.05
			Input.action_release(action)
			check(released and backed_away and player.global_position.y > -360, "Short jump releases backwards into the pit despite held input (side %s, overhang %s; released %s, backed %s, pos %s)" % [side, overhang, released, backed_away, player.global_position])
			check(biggest_step < 1.5 and backstep_frames > 8 and backward_gait and not reversed_direction, "Backstep uses small continuous steps and a backward gait without teleporting or jitter (largest step %.2f, frames %s, gait %s, reversal %s)" % [biggest_step, backstep_frames, backward_gait, reversed_direction])
			await frames(15)
			check(player._ledge_release_left <= 0.0 and absf(player.velocity.x) < 0.01, "Edge release expires without persistent sideways sliding")
	player.respawn()
	check(player._ledge_release_left == 0.0 and player.control_enabled and player.mounted, "Respawn clears edge release and restores mounted controls")
	var spikes := StaticBody2D.new()
	spikes.position = Vector2(100, -300)
	spikes.add_to_group("desert_spikes")
	var spike_shape := CollisionShape2D.new()
	var spike_rectangle := RectangleShape2D.new()
	spike_rectangle.size = Vector2(300, 16)
	spike_shape.shape = spike_rectangle
	spikes.add_child(spike_shape)
	level.add_child(spikes)
	await frames(2)
	var pit_deaths := [0]
	player.died.connect(func() -> void: pit_deaths[0] += 1)
	player.global_position = Vector2(148, -420)
	player.facing = -1.0
	player.velocity = Vector2(0, 80)
	Input.action_press("vikram_left")
	for tick in range(90):
		await frames(1)
		if player.dying:
			break
	Input.action_release("vikram_left")
	check(pit_deaths[0] == 1, "Releasing a caught edge reaches the pit spikes and triggers death")
	await frames(120)
	check(not player.dying and player.control_enabled and player.mounted and player._ledge_release_left == 0.0 and player.global_position.distance_to(player.spawn_point) < 3.0, "Pit death returns to the checkpoint with usable controls and no soft lock")
	spikes.queue_free()
	await frames(2)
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
	level.queue_free()
	await frames(2)
	print("DESERT LEDGE POSE: %d failures" % failures)
	quit(1 if failures else 0)
