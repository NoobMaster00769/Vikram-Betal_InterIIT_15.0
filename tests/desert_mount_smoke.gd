extends SceneTree
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		failures += 1

func press_e() -> void:
	Input.action_press("vikram_interact")
	await frames(2)
	Input.action_release("vikram_interact")
	await frames(1)

func run() -> void:
	var level = load("res://Levels/desert_level.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	await frames(20)
	var player = level.player
	for enemy in level.bandits:
		enemy.set_physics_process(false)
	var e_bound: bool = false
	for event in InputMap.action_get_events("vikram_interact"):
		if event is InputEventKey and event.physical_keycode == KEY_E:
			e_bound = true
	check(e_bound, "Existing interact action is bound to E")
	Input.action_press("vikram_interact")
	await frames(3)
	check(player.sprite.animation == "dismount" and player.dismount_left > 0.0, "E plays dismount on dry ground")
	await frames(65)
	check(not player.mounted and player.trapped_horse.visible and not player.horse_trapped, "Holding E leaves rider dismounted beside a parked horse")
	var mount_prompt: Control = level.get_node("PabujiHUD/MountPrompt")
	check(mount_prompt.requested, "Mount prompt appears by the parked horse")
	var horse_position: Vector2 = player.trapped_horse.global_position
	Input.action_release("vikram_interact")
	await frames(2)
	player.position.x += 60
	await frames(3)
	await press_e()
	check(player.mount_left == 0.0 and not player.mounted, "Cannot mount a distant horse")
	check(not mount_prompt.requested, "Mount prompt clears out of range")
	check(player.trapped_horse.global_position == horse_position, "Parked horse stays behind when rider walks away")
	player.global_position = player.parked_horse_feet + Vector2(15,0)
	await frames(3)
	await press_e()
	check(player.mount_left > 0.0 and player.sprite.animation == "mount", "E near the horse plays imported mounting animation")
	await frames(45)
	check(player.mounted and player.trapped_horse == null, "Mounting restores mounted movement and removes parked copy")
	var failure_notice: Control = level.get_node("DeathTransition/QuicksandFailure")
	await frames(300)
	check(not mount_prompt.requested and not failure_notice.visible, "Remounting cancels the early dismount deadline")
	await press_e()
	await frames(289)
	check(not failure_notice.visible and not player.dying, "Voluntary dismount gives the player nearly five seconds to remount")
	await frames(12)
	check(failure_notice.visible and player.dying and not player.horse_trapped, "Staying off the horse for five seconds shows Too Late")
	await frames(35)
	var early_retry: Button = failure_notice.find_child("Retry", true, false)
	early_retry.pressed.emit()
	await frames(72)
	check(player.mounted and not failure_notice.visible, "Retry restores the rider after an early dismount")
	player.global_position.y -= 45
	await frames(1)
	await press_e()
	check(player.mounted and player.dismount_left == 0, "Cannot dismount in midair")
	player.respawn()
	await frames(8)
	player.start_attack()
	await press_e()
	check(player.mounted and player.dismount_left == 0, "E cannot interrupt a sword attack")
	await frames(45)
	var shore := level.get_node("ShallowWater") as Area2D
	var right_edge: Vector2 = shore.to_global(Vector2(shore.pool_size.x, 0))
	player.position = right_edge + Vector2(60,-5)
	player.velocity = Vector2.ZERO
	await frames(10)
	Input.action_press("vikram_left")
	await frames(32)
	Input.action_release("vikram_left")
	var bank_x: float = player.position.x
	check(player.can_dismount_at_quicksand() and player.sprite.animation == &"raise" and player.sprite.frame >= 2 and absf(bank_x - right_edge.x - 32.0) <= 3.0, "Horse stops and rears about two tiles back from the quicksand")
	await frames(20)
	var prompt: Control = level.get_node("PabujiHUD/QuicksandDismountPrompt")
	check(prompt.requested and player.mounted and player.water_zones.is_empty() and is_equal_approx(player.position.x, bank_x), "The horse stays dry and shows E Dismount after releasing the reins")
	await press_e()
	await frames(45)
	check(not player.mounted and not player.horse_trapped and is_equal_approx(player.parked_horse_feet.x, bank_x), "E parks the horse on the dry bank")
	Input.action_press("vikram_left")
	await frames(38)
	Input.action_release("vikram_left")
	check(not player.dying and not player.water_zones.is_empty() and is_equal_approx(player.parked_horse_feet.x, bank_x), "Pabuji enters the first pool on foot while his horse stays behind")
	await frames(220)
	check(failure_notice.visible, "Dismounting at the bank also shows Too Late while mounted bandits are alive")
	await frames(35)
	early_retry.pressed.emit()
	await frames(72)
	player.respawn()
	await frames(8)
	player.global_position = Vector2(3000,86)
	player.velocity = Vector2.ZERO
	await frames(270)
	await press_e()
	check(not player.mounted and player.horse_trapped and player.mount_left == 0 and not failure_notice.visible, "The final pool traps the horse without a failure screen")
	player.respawn()
	var final_pool: Area2D = level.get_node("FarWater")
	player.global_position = final_pool.to_global(Vector2(final_pool.pool_size.x + 40.0, -12.0))
	await frames(20)
	await press_e()
	await frames(310)
	check(failure_notice.visible, "Living mounted bandits trigger Too Late even past the final pool")
	await frames(35)
	early_retry.pressed.emit()
	await frames(72)
	for enemy in level.bandits:
		if enemy.mounted:
			enemy.take_damage(enemy.max_health)
	await press_e()
	await frames(310)
	check(not player.mounted and not failure_notice.visible, "Defeating the mounted bandits allows dismounting while foot bandits are alive")
	player.respawn()
	await frames(8)
	await press_e()
	await frames(45)
	await press_e()
	check(player.mount_left > 0, "Can mount again after checkpoint reset")
	player.respawn()
	await frames(45)
	check(player.mounted and player.mount_left == 0 and player.dismount_left == 0 and player.trapped_horse == null, "Respawn cancels mounting without leaving a duplicate horse")
	var terrain := level.get_node("Main Layer") as TileMapLayer
	var stone_corners := terrain.get_used_cells_by_id(1, Vector2i(12,6))
	check(not stone_corners.is_empty(), "Desert has the square stone platform tiles")
	if not stone_corners.is_empty():
		var tile_corner := terrain.to_global(terrain.map_to_local(stone_corners[0]))
		player.position = tile_corner + Vector2(20,-18)
		player.velocity = Vector2.ZERO
		await frames(18)
		var hooves: float = player.sprite.global_position.y + 31.0
		check(player.is_on_floor() and absf(player.position.y - (tile_corner.y - 6.0)) < 0.15 and absf(hooves - player.position.y) <= 1.05, "Mounted idle hooves meet the painted stone top")
	for pool_name: String in ["ShallowWater", "LongWater"]:
		var pool: Area2D = level.get_node(pool_name)
		player.global_position = pool.to_global(Vector2(90, -10))
		player.velocity = Vector2.ZERO
		for tick in range(40):
			await frames(1)
			if player.dismount_left > 0.0:
				break
		check(not failure_notice.visible and player.sprite.animation == &"dismount", pool_name + " starts the normal dismount")
		for tick in range(45):
			await frames(1)
			if not player.mounted:
				break
		var dismount_x: float = player.position.x
		Input.action_press("vikram_right")
		await frames(90)
		Input.action_release("vikram_right")
		check(player.position.x > dismount_x + 35.0 and not failure_notice.visible and player.control_enabled and player.horse_trapped, pool_name + " lets Pabuji move on foot while the horse stays behind")
		await frames(100)
		check(not failure_notice.visible and not player.dying, pool_name + " gives Pabuji more than three seconds after the dismount")
		await frames(24)
		check(failure_notice.visible and player.dying and not player.control_enabled and not player.mounted and player.sprite.animation == &"idle" and player.trapped_horse.animation == &"idle", pool_name + " shows the failure after about 3.5 seconds with both characters idle")
		var retry: Button = failure_notice.find_child("Retry", true, false)
		await frames(12)
		check(failure_notice.modulate.a > 0.0 and failure_notice.modulate.a < 1.0 and level.death_cover.color.a < 0.86 and retry.disabled, "The parchment and backdrop fade in before Retry is enabled")
		await frames(20)
		check(retry.has_focus() and failure_notice.modulate.a >= 0.99, "The fully visible Retry button is ready for keyboard input")
		var respawn_covered := [false]
		player.fell.connect(func() -> void:
			respawn_covered[0] = is_equal_approx(level.death_cover.color.a, 1.0)
		, CONNECT_ONE_SHOT)
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = true
		Input.parse_input_event(enter)
		await frames(1)
		var release := enter.duplicate() as InputEventKey
		release.pressed = false
		Input.parse_input_event(release)
		await frames(10)
		check(failure_notice.visible and failure_notice.modulate.a > 0.0 and failure_notice.modulate.a < 1.0 and retry.disabled and not player.mounted, "Retry fades the parchment out before moving the player")
		await frames(30)
		check(respawn_covered[0] and not failure_notice.visible and level.death_cover.color.a > 0.0 and level.death_cover.color.a < 1.0, "Retry resets under the full cover and fades back into the checkpoint")
		await frames(24)
		check(not player.dying and player.mounted and player.control_enabled and player.is_on_floor() and player.position.distance_to(player.spawn_point) < 3.0 and is_zero_approx(level.death_cover.color.a), "The checkpoint fade finishes and restores control")
	print("DESERT MOUNT: %d failure(s)" % failures)
	quit(1 if failures else 0)
