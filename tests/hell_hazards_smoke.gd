extends SceneTree
var failures: int = 0
var level: Node2D

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func verify_death(at: Vector2) -> void:
	level.player.position = at
	var previous_deaths: int = level.death_count
	var index: int = level.active_index
	level._physics_process(0.016)
	check(level.phase == "death" and not level.player.sprite.visible and level.player.sprite.animation != "Death", "Hazard removes player without a floating death pose")
	level._physics_process(0.016)
	check(level.death_count == previous_deaths + 1, "Hazard triggers only one death")
	await create_timer(1.05).timeout
	check(level.player.position.is_equal_approx(level.checkpoint_position) and level.player.control_enabled and level.player.sprite.visible, "Respawn returns visible player to safe checkpoint with controls")
	check(not paused and not level.busy and level.active_index == index, "Respawn preserves guardian progression")
	for guardian_index: int in range(index):
		check(level.guardians[guardian_index].cleared, "Previously completed guardian stays cleared")

func run() -> void:
	level = load("res://Levels/hell_level.tscn").instantiate()
	root.add_child(level)
	await process_frame
	level.set_physics_process(false)
	level.player.set_physics_process(false)
	check(level.atmosphere.water_regions.size() == 4, "Water regions follow all four animated water sprites")
	check(level.atmosphere.water_materials.size() == 4, "Every water sheet has surface wobble")
	check(level.atmosphere.fog_materials.size() == 2 and level.atmosphere.post_layer.layer < level.ui.layer, "Seamless pool mist and lava haze sit underneath parchment UI")
	var checkpoints: Array[Vector2] = [Vector2(48, -64), Vector2(193, 80), Vector2(353, 288)]
	var drops: Array[Vector2] = [Vector2(300, 1), Vector2(250, 185), Vector2(250, 417)]
	for index: int in range(3):
		level.active_index = index
		level.checkpoint_position = checkpoints[index]
		check(level._unfinished_drop_at(drops[index]) == index, "Unfinished guardian locks its drop")
		if index == 1:
			check(level._unfinished_drop_at(Vector2(650, 165)) == index, "Middle right gap is also lethal")
		if index == 2:
			check(level._unfinished_drop_at(Vector2(600, 433)) == index, "Lower right gap is also lethal")
		await verify_death(drops[index])
		level.guardians[index].allow_passage()
		level.active_index = index + 1
		check(level._unfinished_drop_at(drops[index]) == -1, "Completed guardian opens its drop")
	var water: Rect2 = level.atmosphere.water_regions[0]
	var surface: Vector2 = Vector2(water.get_center().x, water.position.y)
	check(not level._in_water(surface - Vector2(0, 1)), "Air above the water remains safe")
	check(level._in_water(surface + Vector2(0, 1)), "Entering visible water is lethal")
	await verify_death(surface + Vector2(0, 1))
	check(level.guardians.all(func(guardian: Node2D): return guardian.cleared), "Water death preserves all three completed guardians")
	level.queue_free()
	await process_frame
	print("HELL HAZARDS: %d failures" % failures)
	quit(1 if failures else 0)
