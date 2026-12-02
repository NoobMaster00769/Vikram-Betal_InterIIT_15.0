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
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	await frames(20)
	var player = level.player
	player.toggle_mount()
	await frames(45)
	player.position = Vector2(138,-2)
	player.velocity = Vector2.ZERO
	Input.action_press("vikram_right")
	var air_frames: int = 0
	for i in 180:
		await frames(1)
		if player.position.x > 155 and player.position.x < 225 and not player.is_on_floor():
			air_frames += 1
		if player.position.x >= 232 and player.is_on_floor():
			break
	Input.action_release("vikram_right")
	check(player.position.x >= 232 and player.position.y < -60 and player.jump_count == 0, "On-foot Pabuji climbs the native rocky ramp without jumping")
	check(air_frames <= 3, "Uphill movement keeps the grounded running animation")
	await frames(10)
	check(player.is_on_floor() and absf(player.velocity.y) < 1, "Slope crest does not launch Pabuji into the air")
	Input.action_press("vikram_left")
	air_frames = 0
	for i in 180:
		await frames(1)
		if player.position.x > 155 and player.position.x < 225 and not player.is_on_floor():
			air_frames += 1
		if player.position.x < 142:
			break
	Input.action_release("vikram_left")
	check(air_frames <= 3 and player.position.x < 142, "Downhill movement stays snapped to the ramp")
	# Isolate combat from authored terrain, water and spikes.
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(120,-250)
	var floor_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(230,16)
	floor_shape.shape = rectangle
	floor_body.add_child(floor_shape)
	level.add_child(floor_body)
	player.position = Vector2(72,-260)
	player.velocity = Vector2.ZERO
	await frames(12)
	player.invulnerability = 0
	var before: Vector2 = player.position
	check(player.take_damage(14,-1), "A clean enemy hit damages Pabuji")
	level.juice._process(0.0)
	check(level.camera.offset == Vector2(-2, 0), "Taking damage gives a small directional camera kick")
	Input.action_press("vikram_right")
	await frames(12)
	Input.action_release("vikram_right")
	check(player.position.x < before.x-15 and player.hurt_left > 0, "Recoil moves Pabuji away even while input pushes toward the attacker")
	check(not player.take_damage(14,-1), "Hit invulnerability prevents overlapping damage")
	await frames(40)
	player.position = Vector2(72,-260)
	player.velocity = Vector2.ZERO
	player.invulnerability = 0
	player.hurt_left = 0
	player.facing = 1
	var enemy = load("res://scripts/level/desert_bandit.gd").new()
	enemy.mounted = false
	enemy.skin = "Tied-Hair"
	enemy.position = Vector2(112,-260)
	enemy.cooldown = 2.0
	level.add_child(enemy)
	level.bandits.append(enemy)
	await frames(8)
	check(enemy.sprite.sprite_frames.get_frame_texture("idle",0).atlas.resource_path.ends_with("bandits/Tied-Hair/on_foot/Idle.png"), "Foot bandit uses the supplied hair variant instead of Vikram")
	var enemy_before: Vector2 = enemy.position
	player.start_attack()
	await frames(12)
	check(enemy.health == 50 and enemy.hurt_left > 0, "Sword contact deals one hit and interrupts the bandit")
	check(not level.juice.combat_effects.is_empty(), "Sword and hit feedback are visible on contact")
	await frames(15)
	check(enemy.position.x > enemy_before.x+15, "Pabuji's sword knocks the bandit away")
	check(absf(enemy.position.x-player.position.x) >= 20, "Fighters stay separated after the hit")
	# Buffered click starts a follow-up after the first cut, without an idle gap.
	enemy.set_physics_process(false)
	player.start_attack()
	await frames(7)
	player.start_attack()
	var attack_number: int = player.attack_index
	await frames(18)
	check(player.attack_index == attack_number+1, "Buffered click chains the next sword cut")
	var preferences = root.get_node("Preferences")
	var saved: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = true
	player.invulnerability = 0
	player.hit_pause = 0
	player.take_damage(1,-1)
	level.juice._process(0.0)
	check(player.hit_pause == 0 and level.camera.offset == Vector2.ZERO, "Reduced motion skips hit pause and keeps feedback bounded")
	preferences.values.reduced_motion = saved
	player.respawn()
	check(player.hurt_left == 0 and player.hit_pause == 0 and level.juice.combat_effects.is_empty(), "Checkpoint reset clears combat feedback and recoil")
	print("DESERT FEEL: %d failure(s)" % failures)
	quit(1 if failures else 0)
