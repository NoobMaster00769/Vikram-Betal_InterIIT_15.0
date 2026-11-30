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
	var level = load("res://Levels/desert_level.tscn").instantiate()
	for marker in level.get_node("EnemySpawns").get_children():
		marker.enabled = false
	root.add_child(level)
	current_scene = level
	await frames(20)
	var player = level.player
	player.toggle_mount()
	await frames(45)
	player.position = Vector2(138,-2)
	player.velocity = Vector2.ZERO
	Input.action_press("vikram_right")
	var tilted: bool = false
	for i in 100:
		await frames(1)
		if player.is_on_floor() and absf(player.get_floor_normal().x) > 0.4 and absf(player.sprite.rotation) > 0.08 and absf(player.sprite.rotation) <= deg_to_rad(18.0)+0.01:
			tilted = true
		if player.position.x >= 232:
			break
	Input.action_release("vikram_right")
	check(tilted, "Unmounted Pabuji leans gently on slopes, capped at 18 degrees")
	var arena := StaticBody2D.new()
	arena.position = Vector2(120,-250)
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(230,16)
	shape.shape = rectangle
	arena.add_child(shape)
	level.add_child(arena)
	player.position = Vector2(72,-260)
	player.velocity = Vector2.ZERO
	player.facing = 1
	await frames(12)
	player.invulnerability = 0
	var before: Vector2 = player.position
	player.take_damage(1,-1)
	var kept_facing: bool = true
	for i in 45:
		await frames(1)
		kept_facing = kept_facing and player.facing == 1 and not player.sprite.flip_h
	check(player.position.x < before.x-10 and kept_facing, "Recoil moves Pabuji backwards without turning him during or after stun")
	var enemy = load("res://scripts/level/desert_bandit.gd").new()
	enemy.position = Vector2(115,-260)
	enemy.mounted = true
	enemy.coat = "Dark-Wheat"
	level.add_child(enemy)
	level.bandits.append(enemy)
	await frames(8)
	enemy.take_damage(100,1)
	check(enemy.collision_layer == 0, "Lethal damage immediately removes the bandit collision layer")
	await frames(95)
	check(enemy.defeated and enemy.visible and enemy.body_shape.disabled, "Dead mounted enemies remain visible and their collider is disabled")
	check(is_instance_valid(enemy.fallen_horse) and enemy.fallen_horse.scale.y < 0.6 and is_instance_valid(enemy.fallen_rider), "Mounted death finishes with a collapsed horse and fallen rider")
	check(enemy.fallen_horse.sprite_frames.get_frame_texture("collapse",0).atlas.resource_path.contains("Dark-Wheat"), "Horse death keeps the selected coat")
	player.position = Vector2(72,-260)
	player.velocity = Vector2.ZERO
	await frames(8)
	Input.action_press("vikram_right")
	await frames(45)
	Input.action_release("vikram_right")
	check(player.position.x > enemy.position.x+10, "Pabuji walks through a defeated enemy without an invisible barrier")
	enemy.reset()
	await frames(2)
	check(enemy.collision_layer == 4 and not enemy.body_shape.disabled and enemy.sprite.visible and enemy.fallen_horse == null, "Checkpoint reset restores the live collider and removes corpse visuals")
	enemy.mounted = false
	enemy.sprite.sprite_frames = load("res://scripts/level/desert_animation_frames.gd").foot_bandit(enemy.skin)
	enemy.take_damage(100,1)
	await frames(65)
	check(enemy.visible and enemy.defeated and enemy.sprite.animation == "death" and not enemy.sprite.is_playing(), "Foot bandits hold the last death frame instead of disappearing")
	print("DESERT POLISH: %d failure(s)" % failures)
	quit(1 if failures else 0)
