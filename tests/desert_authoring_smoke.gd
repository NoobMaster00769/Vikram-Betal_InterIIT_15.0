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
	var scene: PackedScene = load("res://Levels/desert_level.tscn")
	var authored = scene.instantiate()
	var markers = authored.get_node("EnemySpawns").get_children()
	for marker in markers:
		marker.enabled = false
	var chosen = markers[0]
	chosen.enabled = true
	chosen.mounted_count = 2
	chosen.foot_count = 3
	chosen.enemy_health = 93
	chosen.spacing = 35
	chosen.position = Vector2(1100,-120)
	chosen.rotation = 0.15
	chosen.scale = Vector2(1.2,1)
	root.add_child(authored)
	current_scene = authored
	authored.tutorial.close_book()
	check(authored.bandits.size() == 5, "Marker counts create the exact requested enemy total")
	var positions_match: bool = true
	for i in authored.bandits.size():
		var enemy = authored.bandits[i]
		positions_match = positions_match and enemy.global_position.distance_to(chosen.to_global(Vector2(i*35,0))) < 0.1
		check(enemy.mounted == (i < 2), "Spawn %d uses its selected mounted or foot type" % i)
		check(enemy.health == 93, "Spawn %d respects inspector health" % i)
	check(positions_match, "Dragging, rotating and scaling a marker controls world spawn positions")
	check(authored.bandits[2].sprite.sprite_frames.get_frame_texture("idle",0).atlas.resource_path.ends_with("bandits/Short-Hair/on_foot/Idle.png"), "Foot bandits use on-foot sprites")
	var enemy = authored.bandits[0]
	enemy.take_damage(100)
	authored.reset_bandits()
	check(not enemy.defeated and enemy.health == 93 and enemy.position == enemy.spawn_point, "Checkpoint reset preserves authored spawn and health settings")
	authored.queue_free()
	await frames(2)
	var empty = scene.instantiate()
	for marker in empty.get_node("EnemySpawns").get_children():
		marker.mounted_count = 0
		marker.foot_count = 0
	root.add_child(empty)
	current_scene = empty
	empty.tutorial.close_book()
	while empty.tutorial.closing:
		await process_frame
	check(empty.bandits.is_empty(), "Zero counts create an empty desert without fallback enemies")
	await frames(20)
	var player = empty.player
	Input.action_press("vikram_right")
	await frames(12)
	check(player.facing == 1 and player.velocity.x > 140, "Horse reaches mounted speed")
	Input.action_release("vikram_right")
	Input.action_press("vikram_left")
	await frames(2)
	check(player.horse_stop_left > 0 and player.sprite.animation == "stop" and player.facing == 1 and player.velocity.x >= 0, "Reversing plays Stop before flipping or moving backwards")
	await frames(12)
	check(absf(player.velocity.x) < 0.1 and player.facing == 1 and player.horse_stop_left > 0, "Horse brakes to rest while completing the stop animation")
	await frames(22)
	check(player.horse_stop_left == 0 and player.facing == -1 and player.velocity.x < -20, "Horse turns and resumes movement after Stop finishes")
	Input.action_release("vikram_left")
	player.respawn()
	check(player.horse_stop_left == 0, "Respawn clears the horse turn state")
	print("DESERT AUTHORING: %d failure(s)" % failures)
	quit(1 if failures else 0)
