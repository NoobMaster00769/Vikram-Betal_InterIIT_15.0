extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func run() -> void:
	var level = load("res://Levels/desert_level.tscn").instantiate()
	for marker in level.get_node("EnemySpawns").get_children():
		marker.enabled = false
	root.add_child(level)
	current_scene = level
	level.tutorial._finish_closing()
	paused = false
	var preferences = root.get_node("Preferences")
	var original: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = false
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(1200, -400)
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(2200, 16)
	shape.shape = rectangle
	floor_body.add_child(shape)
	level.add_child(floor_body)
	var player = level.player
	player.position = Vector2(900, -410)
	player.velocity = Vector2.ZERO
	await frames(15)
	check(level.camera.zoom.is_equal_approx(Vector2(3, 3)), "Idle horse keeps the original camera framing")
	Input.action_press("vikram_right")
	await frames(70)
	check(player.get_real_velocity().x > 100.0 and level.camera.zoom.x < 2.7, "Real mounted gallop smoothly widens the view")
	check(not level.juice.speed_trails.is_empty() and level.juice.speed_trails.size() <= 18, "Gallop emits bounded speed trails")
	Input.action_release("vikram_right")
	await frames(90)
	check(level.camera.zoom.x > 2.99 and level.juice.speed_trails.is_empty(), "Stopping restores framing and fades every trail")
	Input.action_press("vikram_left")
	await frames(70)
	check(level.camera.zoom.x < 2.7 and level.juice.speed_trails.any(func(t): return t.facing < 0.0), "Leftward gallop reverses the trails and widens the view")
	preferences.values.reduced_motion = true
	await frames(2)
	check(level.camera.zoom.is_equal_approx(Vector2(3, 3)) and level.juice.speed_trails.is_empty(), "Reduced Motion disables camera pullback and speed trails")
	preferences.values.reduced_motion = false
	player.mounted = false
	await frames(90)
	check(level.camera.zoom.x > 2.99 and level.juice.speed_trails.is_empty(), "On-foot running does not trigger mounted speed effects")
	Input.action_release("vikram_left")
	level.juice.clear_feedback()
	check(level.camera.zoom.is_equal_approx(Vector2(3, 3)), "Checkpoint cleanup resets camera zoom immediately")
	preferences.values.reduced_motion = original
	level.queue_free()
	await frames(2)
	print("DESERT SPEED FEEDBACK: %d failures" % failures)
	quit(failures)
