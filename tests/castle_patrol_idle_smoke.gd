extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	change_scene_to_file("res://Levels/Castle_Level.tscn")
	await scene_changed
	var level: Node2D = current_scene
	level.tutorial.close_book()
	var idle_time: Dictionary = {}
	var reported: Dictionary = {}
	# Leave Marvi at spawn with no input for two minutes of game time.
	for frame: int in range(7200):
		await physics_frame
		await process_frame
		for guard: CharacterBody2D in level.guards:
			if guard.stationary or guard.resting or level.retrying:
				continue
			idle_time[guard.name] = float(idle_time.get(guard.name, 0.0)) + 1.0 / 60.0 if absf(guard.velocity.x) < 1 else 0.0
			if idle_time[guard.name] > 2.0 and not reported.has(guard.name):
				reported[guard.name] = true
				failures += 1
				push_error("Patrol stuck: %s at %s, turn wait %s, target B %s" % [guard.name, guard.position, guard.turn_wait, guard.target_b])
	# A patrol must recover if a wall blocks it before its authored endpoint.
	level.player.set_hidden(true)
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(8, 60)
	shape.shape = rectangle
	wall.add_child(shape)
	wall.position = Vector2(600, -750)
	level.add_child(wall)
	var guard: CharacterBody2D = level.get_node("Guards/UpperHelmet")
	guard.position = Vector2(580, -723)
	guard.velocity = Vector2.ZERO
	guard.target_b = true
	guard.turn_wait = 0
	var turned_away := false
	for frame: int in range(240):
		await physics_frame
		await process_frame
		turned_away = turned_away or (guard.facing < 0 and guard.position.x < 575)
	if not turned_away:
		failures += 1
		push_error("Guard stays blocked against terrain instead of resuming patrol")
	print("CASTLE IDLE PATROL CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
