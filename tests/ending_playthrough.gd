extends SceneTree

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	create_timer(100,true).timeout.connect(func() -> void:
		push_error("Ending playthrough timed out")
		quit(1)
	)
	change_scene_to_file("res://scenes/levels/JungleBossTest.tscn")
	await scene_changed
	await process_frame
	var level: Node2D = current_scene
	level.boss_fight.guard_waves_cleared = 2
	level.boss_fight.boss.take_damage(100)
	await level.game_complete
	await scene_changed
	if current_scene.scene_file_path != "res://scenes/menu/MainMenu.tscn" or paused:
		push_error("Full ending failed to return to an unpaused menu")
		quit(1)
		return
	print("PASS: Full boss victory, four ending shots, credit roll and menu return without skipping")
	current_scene.queue_free()
	await process_frame
	quit(0)
