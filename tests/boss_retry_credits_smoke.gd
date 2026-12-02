extends SceneTree

var failures := 0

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
	create_timer(20).timeout.connect(func(): quit(1))
	change_scene_to_file("res://scenes/levels/JungleBossTest.tscn")
	await scene_changed
	await frames(2)
	for attempt in range(2):
		var level: Node2D = current_scene
		var fight: Node2D = level.boss_fight
		if attempt == 0:
			fight.player_health = 1
			fight._player_damaged(1)
		else:
			fight._player_fell()
		check(not fight.active and not level.player.control_enabled and not fight.result_label.visible, "Defeat holds combat without a result banner")
		await frames(10)
		check(level.flow_cover.color.a > 0 and level.flow_cover.color.a < 1, "Defeat fades gradually to black")
		await scene_changed
		level = current_scene
		check(level.flow_cover.color.a == 1 and not level.player.control_enabled and not level.boss_fight.active, "Fresh arena starts fully covered with combat held")
		await frames(10)
		check(level.flow_cover.color.a > 0 and level.flow_cover.color.a < 1, "Fresh fight fades back in")
		await frames(25)
		fight = level.boss_fight
		check(fight.active and level.player.control_enabled and fight.player_health == 24 and fight.boss.health == 20 and fight.phase == 1, "Health loss and falling both restart a fresh fight automatically")
		check(not paused and not level.tutorial_hud.book.visible and level.tutorial_hud.tome.visible and not level.ending_started, "Retry skips cinematic and tutorial while preserving guide access")
	current_scene.queue_free()
	await process_frame
	var cinematic: CanvasLayer = load("res://scenes/cutscene/CutscenePlayer.tscn").instantiate()
	root.add_child(cinematic)
	cinematic.play("res://data/credits.json")
	var renderer: Node2D = cinematic.renderer
	check(renderer.credit_roll.position.y == 1100 and renderer.credit_roll.get_child(0).global_position.y >= 1080, "Credits are below the screen before their first update")
	renderer.set_process(false)
	renderer.elapsed = 0.01
	renderer.update_visuals(0)
	check(renderer.credit_roll.position.y > 1080, "First scroll update does not flash the credits onscreen")
	renderer.elapsed = 5
	renderer.update_visuals(0)
	check(renderer.credit_roll.position.y < 1080, "Credits enter naturally as the roll advances")
	cinematic.stop()
	cinematic.queue_free()
	await process_frame
	print("BOSS RETRY AND CREDITS: %d failure(s)" % failures)
	quit(1 if failures else 0)
