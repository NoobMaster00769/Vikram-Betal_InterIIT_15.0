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
	var baked_ground: StaticBody2D = editable_scene.get_node("TerrainCollision/Ground")
	var baked_spikes: StaticBody2D = editable_scene.get_node("TerrainCollision/Spikes")
	check(not ground.collision_enabled and baked_ground.get_child_count() > 0 and baked_spikes.get_child_count() > 0, "The scene saves editable terrain and spike bodies with TileMap collision disabled")
	check(baked_ground.get_children().all(func(node): return node is CollisionPolygon2D and node.owner == editable_scene), "Ground polygons belong to the saved scene")
	var starting_bank: CollisionPolygon2D = baked_ground.get_node("Ground_001")
	var original_position := starting_bank.position
	starting_bank.position.y += 8.0
	root.add_child(editable_scene)
	current_scene = editable_scene
	var guide = editable_scene.tutorial
	check(paused and guide.visible and editable_scene.find_children("OpenCluePage", "Button", true, false).is_empty(), "Standalone Desert opens its guide without an unearned Castle passkey")
	var preview_ground := guide.preview.viewport.get_node("Main Layer") as TileMapLayer
	check(preview_ground.tile_map_data == ground.tile_map_data and preview_ground.tile_set == ground.tile_set and not preview_ground.collision_enabled, "Desert preview uses the authored terrain without its collisions")
	var pool_material: ShaderMaterial = editable_scene.get_node("ShallowWater").surface.material
	check(guide.preview.pool_materials[0] != pool_material and guide.preview.pool_materials[0].shader == pool_material.shader, "The preview uses a private copy of the real quicksand material")
	await create_timer(0.43).timeout
	guide.next_button.pressed.emit()
	guide.next_button.pressed.emit()
	await create_timer(0.54).timeout
	check(guide.page == 1 and guide.preview.charge_damage > guide.preview.standing_damage, "Page flip locks extra clicks and teaches the stronger galloping attack")
	guide.close_book()
	while guide.closing:
		await process_frame
	check(not paused and not editable_scene.tutorial_button.visible, "Closing the first guide resumes play and starts the book flight")
	await create_timer(0.9).timeout
	check(editable_scene.tutorial_button.get_node("TutorialShortcutHint").text == "Press Alt\nto open", "The tome shows its Alt shortcut")
	var alt := InputEventKey.new()
	alt.keycode = KEY_ALT
	alt.pressed = true
	Input.parse_input_event(alt)
	await process_frame
	check(paused and guide.visible and guide.page == 1, "Alt reopens the last tutorial page")
	await create_timer(0.43).timeout
	guide.next_button.pressed.emit()
	await create_timer(2.62).timeout
	var halted_at: Vector2 = guide.preview.rider.position
	await create_timer(0.30).timeout
	check(guide.page == 2 and guide.preview.rider.position == halted_at and guide.preview.caption.text == "Horse stops at the bank" and guide.preview.action_prompt.caption.text == "Dismount" and guide.preview.action_prompt.visible, "Quicksand preview holds the horse at the bank")
	var pool = editable_scene.get_node("ShallowWater")
	var right_bank: Vector2 = pool.to_global(Vector2(pool.pool_size.x, 0))
	check(is_equal_approx(halted_at.x, right_bank.x + 32.0) and guide.preview.rider.flip_h, "The preview reins in on the authored right bank facing the pool")
	var preview: Control = guide.preview
	var spear: Node2D = preview.rider.get_child(0)
	preview.elapsed = 2.4
	preview._pose()
	check(preview.rider.animation == &"raise" and preview.rider.frame >= preview.rider.sprite_frames.get_frame_count(&"run"), "Quicksand preview reaches a rearing frame outside the run clip")
	preview.elapsed = 0.0
	preview._pose()
	check(preview.rider.animation == &"run" and preview.rider.frame == 0 and spear._drawing == {"grip": spear.SPEAR_POSES[&"run"][0][0], "tip": spear.SPEAR_POSES[&"run"][0][1]}, "Looping from the rear into the run resyncs the mounted spear")
	guide.close_book()
	while guide.closing:
		await process_frame
	await frames(20)
	var bank_ray := PhysicsRayQueryParameters2D.create(Vector2(72, -10), Vector2(72, 18), 1)
	var bank_hit := baked_ground.get_world_2d().direct_space_state.intersect_ray(bank_ray)
	check(not bank_hit.is_empty() and bank_hit.collider == baked_ground and is_equal_approx(bank_hit.position.y, 8.0), "Physics uses the edited bank polygon at runtime")
	var level = current_scene
	var rider = level.player
	starting_bank.position = original_position
	rider.position = rider.spawn_point
	rider.velocity = Vector2.ZERO
	await frames(20)
	var preferences = root.get_node("Preferences")
	var saved_motion: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = false
	var jump_events := [0]
	rider.jumped.connect(func() -> void: jump_events[0] += 1)
	var visible_buttons: Array = level.find_children("*", "Button", true, false).filter(func(button: Control) -> bool: return button.is_visible_in_tree())
	check(level.has_node("PabujiHUD/HealthBar") and visible_buttons == [level.tutorial_button] and level.health_hud.get_global_rect().position.x == 30 and not level.health_hud.get_global_rect().intersects(level.tutorial_button.get_global_rect()), "Desert health and tutorial HUD do not overlap")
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
	check(baked_spikes.is_in_group(&"desert_spikes"), "The saved spike body is marked lethal")
	# This spike has room above it for the mounted body without intersecting a ledge.
	var spike_position := ground.to_global(ground.map_to_local(Vector2i(71,-1)))
	check(baked_spikes.get_children().any(func(node): return node.global_position == spike_position and node.owner == editable_scene), "The exposed test spike has a saved collider")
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
	var reset_covered := false
	for tick in range(90):
		await frames(1)
		reset_covered = reset_covered or level.death_cover.color.a > 0.9
		if not rider.dying: break
	check(reset_covered, "Checkpoint reset is covered by the death fade")
	await frames(65)
	check(not rider.dying and rider.visible and rider.control_enabled and rider.position.distance_to(rider.spawn_point) < 2, "Spike death respawns the horse and rider at the start")
	check(level.death_cover.color.a < 0.01 and rider.sprite.modulate == Color.WHITE and not level.recovering, "Respawn restores the scene and clears the death effects")
	check(level.camera.offset == Vector2.ZERO and rider.sprite.scale == Vector2.ONE and level.juice.get_child_count() == 0, "Respawn clears shake, deformation and dust")
	preferences.values.reduced_motion = true
	level.juice.add_shake(3.0)
	await frames(2)
	check(level.camera.offset == Vector2.ZERO and level.juice.shake == 0.0, "Reduced motion disables camera shake")
	preferences.values.reduced_motion = saved_motion
	rider.position = Vector2(702,-2)
	rider.velocity = Vector2.ZERO
	await frames(10)
	Input.action_press("vikram_right")
	await frames(45)
	Input.action_release("vikram_right")
	await frames(10)
	check(rider.mounted and rider.is_on_floor() and rider.position.x > 785.0 and rider.position.x < 834.0, "The mounted horse can ride under the low overhang")
	var jump_count: int = rider.jump_count
	Input.action_press("vikram_jump")
	await frames(12)
	Input.action_release("vikram_jump")
	check(rider.jump_count == jump_count and rider.is_on_floor(), "The horse cannot jump directly under the overhang")
	await frames(12)
	rider.toggle_mount()
	await frames(44)
	var lowest_y: float = rider.position.y
	var bumped_ceiling := false
	Input.action_press("vikram_jump")
	for tick in range(12):
		await frames(1)
		lowest_y = minf(lowest_y, rider.position.y)
		bumped_ceiling = bumped_ceiling or rider.is_on_ceiling()
	Input.action_release("vikram_jump")
	check(not rider.mounted and bumped_ceiling and lowest_y > -2.0, "On-foot Pabuji also hits the underside with his upper body")
	rider.respawn()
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
	await frames(440)
	check(level.completed and not rider.control_enabled and not rider.dying, "Lever and cage sequence complete the level")
	print("DESERT CHECKS: %d failure(s), final position %s" % [failures, rider.position])
	quit(1 if failures else 0)
