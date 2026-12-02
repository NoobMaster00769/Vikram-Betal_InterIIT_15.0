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

func run() -> void:
	var scene = load("res://Levels/desert_level.tscn").instantiate()
	for marker in scene.get_node("EnemySpawns").get_children():
		marker.enabled = false
	root.add_child(scene)
	current_scene = scene
	scene.tutorial.close_book()
	while scene.tutorial.closing:
		await process_frame
	await frames(20)
	var player = scene.player
	var spear_sheets := {&"idle":"RiderIdle", &"run":"RiderRun", &"recoil":"RiderRecoil", &"attack":"FrontalRun", &"attack_idle":"FrontalIdle", &"down":"DownwardRun", &"down_idle":"DownwardIdle"}
	for animation in player.mounted_frames.get_animation_names():
		var texture: AtlasTexture = player.mounted_frames.get_frame_texture(animation,0)
		var expected_path := "res://assets/pabuji/updated/mounted/"
		if spear_sheets.has(animation):
			expected_path = "res://assets/Pabuji-Mounted-Spear/%s.png" % spear_sheets[animation]
		check(texture.atlas.resource_path.begins_with(expected_path) and texture.region.size == Vector2(64,64), "%s uses its mounted sheet at native frame size" % animation)
	var initial: Vector2 = player.position
	player.start_attack()
	check(player.sprite.animation == "attack_idle", "Stationary mounted attacks use the supplied idle-horse variant")
	await frames(10)
	check(player.position.distance_to(initial) < 0.5, "Stationary mounted attacks do not make the horse slide")
	Input.action_press("vikram_right")
	await frames(3)
	check(player.sprite.animation == "attack" and player.velocity.x > 0, "Moving during a mounted attack switches to the galloping variant")
	for tick in range(45):
		await frames(1)
		if player.attack_left <= 0.0:
			break
	check(player.sprite.animation == &"run" and player.sprite.frame == 2, "The gallop continues at the next matching stride frame")
	Input.action_release("vikram_right")
	await frames(12)
	player.toggle_mount()
	check(player.sprite.sprite_frames.get_frame_texture("dismount",0).atlas.resource_path.ends_with("updated/mounted/MountOff.png"), "Dismount uses the revised Pabuji-MountOff strip")
	await frames(45)
	check(not player.mounted and player.trapped_horse.sprite_frames.get_frame_texture("idle",0).atlas.resource_path.ends_with("updated/horse/Idle.png"), "Parked horse uses the matching updated horse art")
	check(player.foot_frames.get_frame_texture("idle",0).atlas.resource_path == "res://assets/pabuji/updated/on_foot/Idle.png", "On-foot animations use the newly supplied pack")
	player.toggle_mount()
	await frames(45)
	check(player.mounted and player.trapped_horse == null, "Updated mount animation returns to the mounted controller")
	player.respawn()
	await frames(12)
	Input.action_press("vikram_jump")
	await frames(5)
	check(player.sprite.animation == &"raise" and not player._spear_art._drawing.is_empty(), "The spear stays in Pabuji's hand during a mounted jump")
	Input.action_release("vikram_jump")
	await frames(45)
	Input.action_press("vikram_right")
	await frames(12)
	Input.action_release("vikram_right")
	Input.action_press("vikram_left")
	await frames(2)
	var kept_spear := true
	for tick in range(28):
		kept_spear = kept_spear and player.sprite.animation == &"stop" and not player._spear_art._drawing.is_empty()
		await frames(1)
	Input.action_release("vikram_left")
	check(kept_spear, "The spear remains visible through the horse's stopping animation")
	player.respawn()
	await frames(12)
	player.facing = 1.0
	var target = load("res://scripts/level/desert_bandit.gd").new()
	target.position = player.position + Vector2(63,0)
	scene.add_child(target)
	target.set_physics_process(false)
	player.start_attack()
	while player.sprite.frame < 5 and player.attack_left > 0.0:
		await frames(1)
	check(target.health == 75 and player.sprite.frame == 5, "A target beyond the spear's reach is safe through the first active frame")
	target.position = player.position + Vector2(52,0)
	await frames(20)
	check(target.health == 41, "The longer spear reaches 52 pixels and deals 34 damage once from a standstill")
	target.health = 75
	check(player.mounted_spear_damage(0.0) == 34 and player.mounted_spear_damage(0.5) == 43
		and player.mounted_spear_damage(1.0) == 51, "Momentum scales from 34 through 43 to 51 damage")
	player.position = Vector2(2350, 94)
	player.velocity = Vector2.ZERO
	target.position = Vector2(2492, 96)
	await frames(7)
	Input.action_press("vikram_right")
	await frames(16)
	player.start_attack()
	for tick in range(60):
		await frames(1)
		if target.health < 75:
			break
	Input.action_release("vikram_right")
	check(target.health == 24, "A full-speed thrust deals 51 damage")
	player.respawn()
	await frames(12)
	player.facing = 1.0
	target.position = player.position + Vector2(120, 0)
	target.health = 75
	Input.action_press("pabuji_aim_down")
	player.start_attack()
	Input.action_release("pabuji_aim_down")
	check(player.sprite.animation == &"down_idle", "Holding down aims a stationary mounted thrust downward")
	while player.sprite.frame < 4 and player.attack_left > 0.0:
		await frames(1)
	var tip: Vector2 = player._spear_art.tip_world(1.0)
	target.position = tip + Vector2(18, 0)
	check(not player._strike() and target.health == 75, "A downward strike misses outside the visible tip")
	target.position = tip + Vector2(0, 2)
	check(player._strike() and target.health == 41 and target.sprite.animation == &"recoil",
		"A downward strike connects at its tip and triggers mounted recoil")
	player.respawn()
	await frames(8)
	player.invulnerability = 0.0
	player.take_damage(1, -1.0)
	await frames(5)
	check(player.sprite.animation == &"recoil" and not player._spear_art._drawing.is_empty(),
		"Pabuji keeps his spear in hand while recoiling")
	print("UPDATED PABUJI ANIMATIONS: %d failure(s)" % failures)
	quit(1 if failures else 0)
