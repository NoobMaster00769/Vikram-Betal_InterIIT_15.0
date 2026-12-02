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
	var level = load("res://Levels/desert_level.tscn").instantiate()
	# Isolate combat checks from the user's editable encounter layout.
	var markers = level.get_node("EnemySpawns").get_children()
	for marker in markers:
		marker.enabled = false
	markers[0].enabled = true
	markers[0].mounted_count = 1
	markers[0].foot_count = 0
	markers[0].enemy_health = 75
	markers[0].position = Vector2(700,-2)
	root.add_child(level)
	current_scene = level
	level.tutorial.close_book()
	await frames(90)
	var player = level.player
	check(level.get_node("Background").get_children().all(func(node): return not node is Sprite2D), "Decorative water sprites removed while authored level effects remain")
	check(level.get_node("ShallowWater").surface.material is ShaderMaterial, "Water uses a shader")
	check(player.mounted and player.health == 100 and level.bandits.size() == 1, "Mounted start, full health, the configured mounted bandit")
	for enemy in level.bandits:
		check(enemy.is_on_floor(), "%s spawns on terrain" % enemy.name)
		# Isolate the first set of water and movement checks from combat.
		enemy.set_physics_process(false)
	player.position = Vector2(3000,35)
	player.velocity = Vector2.ZERO
	await frames(2)
	check(player.mounted and player.water_zones.is_empty(), "Passing above water does not dismount the rider")
	player.position = Vector2(3000,86)
	player.velocity = Vector2.ZERO
	await frames(12)
	check(player.dismount_left > 0 and player.sprite.animation == "dismount", "Falling into the final pool plays the imported dismount")
	await frames(50)
	check(not player.mounted and player.trapped_horse.visible, "Rider separates from trapped standalone horse")
	check(absf(player.trapped_horse.global_position.y + 32.0 - (level.get_node("FarWater").global_position.y + 12.0)) < 0.1, "Trapped horse floats near the final pool's surface")
	check(player.sprite.sprite_frames.get_frame_texture("idle",0).atlas.resource_path == "res://assets/pabuji/updated/on_foot/Idle.png", "Unmounted Pabuji uses supplied saffron stock")
	check(player.sprite.sprite_frames.get_frame_texture("idle",0).region.size == Vector2(64,48), "Saffron stock frames preserve 64x48 cells")
	check(level.health_hud.frame.size == Vector2(280,53) and level.health_hud.health_bar.size == Vector2(225,16) and not level.health_hud.health_bar.show_percentage, "Supplied pixel health bar stays compact and has no percentage text")
	check(player.is_on_floor() and player.global_position.y < level.get_node("FarWater").global_position.y + 18.0, "Thick daldal supports Pabuji at wading depth")
	var horse_position: Vector2 = player.trapped_horse.global_position
	Input.action_press("vikram_right")
	await frames(20)
	check(absf(player.velocity.x - player.foot_speed * player.water_speed_multiplier) < 1, "Wading speed is reduced to 48 percent")
	check(player.trapped_horse.global_position == horse_position, "Horse stays trapped while rider moves")
	Input.action_release("vikram_right")
	# Use the unobstructed third pool to verify exit restores land speed.
	player.position = Vector2(3080,100)
	player.velocity = Vector2.ZERO
	await frames(5)
	Input.action_press("vikram_right")
	await frames(85)
	Input.action_press("vikram_jump")
	await frames(35)
	Input.action_release("vikram_jump")
	await frames(30)
	Input.action_release("vikram_right")
	check(player.water_zones.is_empty() and not player.mounted, "Leaving water restores on-foot land speed")
	# Fight on the broad starting platform so terrain cannot hide test targets.
	player.position = Vector2(72,-2)
	player.velocity = Vector2.ZERO
	await frames(10)
	Input.action_press("vikram_right")
	await frames(15)
	check(absf(player.velocity.x - player.foot_speed) < 1.0 and player.velocity.x < player.run_speed, "On-foot land speed is slower than mounted speed")
	Input.action_release("vikram_right")
	await frames(10)
	var enemy = level.bandits[0]
	enemy.position = player.position + Vector2(32,0)
	enemy.velocity = Vector2.ZERO
	enemy.health = 75
	player.facing = 1
	player.start_attack()
	check(player.sprite.animation == "attack", "On-foot attack uses imported animation")
	await frames(38)
	check(enemy.health == 50, "On-foot sword deals damage once per swing")
	player.respawn()
	await frames(8)
	check(player.mounted and player.health == 100 and player.trapped_horse == null, "Respawn restores rider, horse and health")
	for foe in level.bandits:
		foe.set_physics_process(false)
	enemy.position = player.position + Vector2(32,0)
	enemy.health = 75
	player.facing = 1
	player.start_attack()
	await frames(45)
	check(enemy.health == 41, "Mounted slash deals damage once per swing")
	player.invulnerability = 0
	player.take_damage(14)
	player.take_damage(14)
	check(player.health == 86 and level.health_hud.health_bar.value == 86, "HUD tracks health and invulnerability prevents duplicate hits")
	player.invulnerability = 0
	enemy.cooldown = 0
	enemy.swing = 0
	enemy.defeated = false
	enemy.position = player.position + Vector2(38,0)
	enemy.hurt_left = 0
	enemy.hit_pause = 0
	player.hurt_left = 0
	player.hit_pause = 0
	player.velocity = Vector2.ZERO
	player.knockback_x = 0
	enemy.set_physics_process(true)
	var original_spawn: Vector2 = enemy.spawn_point
	enemy.spawn_point = enemy.position
	enemy.cooldown = 0.25
	player.start_attack()
	var initial_gap: float = enemy.position.x - player.position.x
	await frames(4)
	check(enemy.position.x - player.position.x > initial_gap, "A recovering bandit backs away from an incoming attack")
	player.attack_left = 0.0
	enemy.position = player.position + Vector2(38,0)
	enemy.cooldown = 0
	await frames(28)
	check(player.health == 72, "Mounted bandit winds up and attacks Pabuji")
	enemy.spawn_point = original_spawn
	enemy.take_damage(100)
	await frames(90)
	check(enemy.defeated and enemy.visible and enemy.collision_layer == 0 and is_instance_valid(enemy.loose_horse), "Defeated mounted bandit leaves a visible non-blocking horse and rider")
	player.invulnerability = 0
	player.take_damage(100)
	await frames(105)
	check(not player.dying and player.health == 100 and player.mounted, "Lethal combat damage completes checkpoint recovery")
	check(not enemy.defeated and enemy.health == 75, "Checkpoint recovery resets encounters")
	print("DESERT COMBAT: %d failure(s)" % failures)
	quit(1 if failures else 0)
