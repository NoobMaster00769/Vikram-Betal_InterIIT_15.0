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
	var horse_position: Vector2 = player.trapped_horse.global_position
	Input.action_release("vikram_interact")
	await frames(2)
	player.position.x += 60
	await frames(3)
	await press_e()
	check(player.mount_left == 0.0 and not player.mounted, "Cannot mount a distant horse")
	check(player.trapped_horse.global_position == horse_position, "Parked horse stays behind when rider walks away")
	player.global_position = player.parked_horse_feet + Vector2(15,0)
	await frames(3)
	await press_e()
	check(player.mount_left > 0.0 and player.sprite.animation == "mount", "E near the horse plays imported mounting animation")
	await frames(45)
	check(player.mounted and player.trapped_horse == null, "Mounting restores mounted movement and removes parked copy")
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
	player.global_position = Vector2(600,-8)
	player.velocity = Vector2.ZERO
	await frames(60)
	await press_e()
	check(not player.mounted and player.horse_trapped and player.mount_left == 0, "E cannot remount a horse trapped in daldal")
	player.respawn()
	await frames(8)
	await press_e()
	await frames(45)
	await press_e()
	check(player.mount_left > 0, "Can mount again after checkpoint reset")
	player.respawn()
	await frames(45)
	check(player.mounted and player.mount_left == 0 and player.dismount_left == 0 and player.trapped_horse == null, "Respawn cancels mounting without leaving a duplicate horse")
	print("DESERT MOUNT: %d failure(s)" % failures)
	quit(1 if failures else 0)
