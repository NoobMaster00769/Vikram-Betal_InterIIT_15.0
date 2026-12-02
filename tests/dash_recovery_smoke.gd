extends SceneTree

var failures := 0
var seen: Array[int] = []

func _initialize() -> void:
	run_checks.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func frames(count: int) -> void:
	for index in range(count):
		await physics_frame
		await process_frame

func run_checks() -> void:
	change_scene_to_file("res://scenes/levels/JungleBossTest.tscn")
	await scene_changed
	var level: Node2D = current_scene
	level.boss_fight.active = false
	var player: CharacterBody2D = level.player
	await frames(5)
	player.sprite.frame_changed.connect(func():
		if player.sprite.animation == &"Dash" and player.sprite.frame not in seen:
			seen.append(player.sprite.frame)
	)
	for direction: float in [0.0, 1.0, -1.0]:
		player.position = level.boss_fight.ground_point((level.boss_fight.arena_left + level.boss_fight.arena_right) * 0.5)
		player.invulnerability = 0.0
		await frames(3)
		if direction != 0.0:
			Input.action_press("vikram_right" if direction > 0 else "vikram_left")
		seen.clear()
		player._start_dash(direction, true)
		await frames(14)
		check(player.sprite.animation == &"Dash" and player.dash_left > 0 and player.sprite.frame >= 4, "Dash keeps playing its recovery past the old cutoff")
		check(not player._dash_is_invulnerable(), "Longer visual recovery preserves the original damage immunity window")
		await frames(7)
		check(player.sprite.animation == &"Dash" and player.sprite.frame >= 6, "Standing recovery poses remain visible before returning to locomotion")
		await frames(8)
		check(seen == [0, 1, 2, 3, 4, 5, 6, 7], "Every dash frame plays in order without being cut")
		check(player.dash_left == 0 and player.sprite.animation == (&"Idle" if direction == 0 else &"Run"), "Completed dash transitions to idle or the held run direction")
		check(absf(player.velocity.x - direction * player.run_speed) < 1.0, "Exit velocity settles smoothly to the requested movement")
		Input.action_release("vikram_right")
		Input.action_release("vikram_left")
	var ground_position: Vector2 = level.boss_fight.ground_point((level.boss_fight.arena_left + level.boss_fight.arena_right) * 0.5)
	player.position = ground_position - Vector2(0, 180)
	player.velocity = Vector2(0, 100)
	var air_start_y: float = player.position.y
	player._start_dash(1.0, false)
	await frames(8)
	check(player.dash_left > 0 and player.position.y > air_start_y + 10 and player.velocity.y > 180, "Air dash preserves downward momentum and accelerates under gravity")
	await frames(8)
	var falling_speed: float = player.velocity.y
	await frames(10)
	check(player.dash_left == 0 and not player.is_on_floor() and player.velocity.y >= falling_speed and player.sprite.animation == &"Fall", "Dash recovery continues falling without restoring an old vertical speed")
	player.position = ground_position - Vector2(0, 180)
	player.velocity = Vector2(0, -120)
	player._start_dash(-1.0, false)
	await frames(5)
	check(player.position.y < ground_position.y - 180 and player.velocity.y > -120 and player.velocity.y < 0, "Dashing during a jump preserves ascent while gravity slows it")
	await frames(22)
	player.position = ground_position
	player.velocity = Vector2.ZERO
	await frames(3)
	player._start_dash(1.0, true)
	await frames(14)
	level.boss_fight.active = true
	level.boss_fight.boss.set_physics_process(false)
	var health_before: int = level.boss_fight.player_health
	level.boss_fight.fire_arrow(player.position + Vector2(8, -18), player.position + Vector2(0, -18))
	await frames(4)
	check(level.boss_fight.player_health == health_before - 2 and player.dash_left == 0.0, "Arrows can hit the visual recovery after dash immunity ends")
	current_scene.queue_free()
	await process_frame
	print("DASH RECOVERY: %d failure(s)" % failures)
	quit(1 if failures else 0)
