extends SceneTree

var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func check(ok: bool, description: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + description)
	if not ok:
		failures += 1

func run() -> void:
	var editable_scene = load("res://Levels/desert_level.tscn").instantiate()
	editable_scene.return_to_betal_on_completion = false
	var ground: TileMapLayer = editable_scene.get_node("Main Layer")
	check(ground.tile_set.get_physics_layers_count() == 1 and ground.tile_set.resource_path.ends_with("DesertTerrain.tres") and not ground.has_node("TerrainCollision") and not ground.has_node("Ramps"), "Desert uses native TileSet collision without separate terrain bodies")
	var tile := ground.get_cell_tile_data(Vector2i.ZERO)
	var original: PackedVector2Array = tile.get_collision_polygon_points(0, 0).duplicate()
	var edited: PackedVector2Array = original.duplicate()
	edited[0].x -= 1.0
	tile.set_collision_polygon_points(0, 0, edited)
	root.add_child(editable_scene)
	current_scene = editable_scene
	await frames(20)
	check(tile.get_collision_polygon_points(0, 0) == edited, "Starting the level preserves TileSet collision edits")
	tile.set_collision_polygon_points(0, 0, original)
	var level = current_scene
	var rider = level.player
	var preferences = root.get_node("Preferences")
	var saved_motion: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = false
	var jump_events := [0]
	rider.jumped.connect(func() -> void: jump_events[0] += 1)
	var visible_buttons: Array = level.find_children("*", "Button", true, false).filter(func(button: Control) -> bool: return button.is_visible_in_tree())
	check(level.has_node("PabujiHUD/HealthBar") and visible_buttons.is_empty(), "Desert has the requested health HUD without buttons during play")
	check(rider.is_on_floor(), "Mounted Pabuji spawns on solid terrain")
	rider.position = Vector2(138, -2)
	rider.velocity = Vector2.ZERO
	Input.action_press("vikram_right")
	for i in 120:
		await frames(1)
		if rider.position.x >= 232 and rider.is_on_floor():
			break
	Input.action_release("vikram_right")
	check(rider.position.x > 225 and rider.position.y < -60 and rider.jump_count == 0, "Horse climbs the rocky ramp without jumping")
	await frames(15)
	Input.action_press("vikram_jump")
	await frames(8)
	check(not rider.is_on_floor() and rider.velocity.y < 0, "Mounted jump leaves the ground")
	check(jump_events[0] == 1 and level.juice.get_child_count() > 0, "Jump produces one takeoff event and dust feedback")
	Input.action_release("vikram_jump")
	await frames(70)
	rider.position.y = rider.fall_limit + 50
	await frames(90)
	check(rider.is_on_floor() and rider.position.distance_to(rider.spawn_point) < 2, "Falling returns horse and rider to the starting bank")
	var spikes: Array[Vector2i] = []
	for cell in ground.get_used_cells():
		if ground.get_cell_tile_data(cell).get_custom_data("lethal"):
			spikes.append(cell)
	check(not spikes.is_empty(), "Spike tiles carry lethal custom data")
	var spike_position := ground.to_global(ground.map_to_local(spikes[0]))
	var contacts := [0]
	rider.died.connect(func() -> void: contacts[0] += 1)
	rider.global_position = spike_position + Vector2(0, -48)
	rider.velocity = Vector2.ZERO
	await frames(3)
	check(not rider.dying and contacts[0] == 0, "Passing above spikes does not kill the rider")
	rider.global_position = spike_position + Vector2(0, -12)
	rider.velocity = Vector2.ZERO
	await frames(12)
	check(rider.dying and rider.visible and not rider.control_enabled and contacts[0] == 1, "Spike death shows a visible hit reaction and locks controls")
	check(level.juice.shake > 0.0 and level.juice.shake <= 3.0, "Spike impact triggers bounded camera shake")
	rider.die()
	check(contacts[0] == 1, "Repeated spike contact cannot restart the death sequence")
	await frames(48)
	check(level.death_cover.color.a > 0.9, "Checkpoint reset is covered by the death fade")
	await frames(65)
	check(not rider.dying and rider.visible and rider.control_enabled and rider.position.distance_to(rider.spawn_point) < 2, "Spike death respawns the horse and rider at the start")
	check(level.death_cover.color.a < 0.01 and rider.sprite.modulate == Color.WHITE and not level.recovering, "Respawn restores the scene and clears the death effects")
	check(level.camera.offset == Vector2.ZERO and rider.sprite.scale == Vector2.ONE and level.juice.get_child_count() == 0, "Respawn clears shake, deformation and dust")
	preferences.values.reduced_motion = true
	level.juice.add_shake(3.0)
	await frames(2)
	check(level.camera.offset == Vector2.ZERO and level.juice.shake == 0.0, "Reduced motion disables camera shake")
	preferences.values.reduced_motion = saved_motion
	# Check the endpoint trigger independently of the platforming route.
	rider.position = Vector2(level.finish_x - 24, -98)
	rider.velocity = Vector2.ZERO
	await frames(15)
	Input.action_press("vikram_right")
	await frames(30)
	Input.action_release("vikram_right")
	check(not level.completed and rider.control_enabled, "Reaching the end does not bypass the lever ending")
	rider.position = Vector2(4030,-98)
	rider.velocity = Vector2.ZERO
	await frames(12)
	Input.action_press("vikram_interact")
	await frames(3)
	Input.action_release("vikram_interact")
	await frames(320)
	check(level.completed and not rider.control_enabled and not rider.dying, "Lever and cage sequence complete the level")
	print("DESERT CHECKS: %d failure(s), final position %s" % [failures, rider.position])
	quit(1 if failures else 0)
