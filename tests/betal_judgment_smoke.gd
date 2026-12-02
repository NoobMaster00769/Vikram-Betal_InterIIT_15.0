extends SceneTree
var failures: int = 0
var death_pulses: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func run_checks() -> void:
	var devices := root.get_node("InputDevices")
	devices.active_device = 0
	devices._set_controller_active(true)
	root.get_node("Preferences").values.vibration_enabled = true
	root.get_node("Preferences").values.vibration_strength = 1.0
	devices.haptic_played.connect(func(cue: String, _weak: float, _strong: float, _duration: float):
		if cue == "death": death_pulses += 1
	)
	var forest: Node2D = load("res://Levels/vikram_main_level.tscn").instantiate()
	root.add_child(forest)
	current_scene = forest
	await process_frame
	forest.tutorial_hud.book.close_book()
	var encounter: Node = forest.get_node("BetalTreeEncounter")
	encounter.set_physics_process(false)
	var player: CharacterBody2D = forest.player
	encounter.completed = true
	encounter.busy = true
	encounter._capture_betal()
	player.control_enabled = false
	encounter.question_checkpoint = player.global_position
	for story: int in range(3):
		devices.stop_haptics()
		encounter.story_index = story
		player.facing = -1.0 if story == 1 else 1.0
		encounter._present_question()
		encounter._on_answer(1 - int(encounter.stories[story].correct_choice))
		await create_timer(0.7).timeout
		encounter.question_panel.finish_verdict()
		await process_frame
		check(encounter.phase == "wrong_answer" and not paused, "Wrong verdict starts death with gameplay unpaused")
		var effect: Node2D = forest.get_node_or_null("BetalJudgment")
		if effect == null:
			check(false, "Judgment effect exists")
			quit(1)
			return
		check(not player.sprite.visible and not player.control_enabled, "Original sprite and movement are suppressed")
		check(effect.animation.sprite_frames.get_frame_count("Judgment") == 7, "All seven supplied poses are used")
		check(effect.animation.flip_h == (player.facing < 0), "Death faces the player's direction")
		await create_timer(0.4).timeout
		check(death_pulses == story + 1, "Death rumble plays on the judgment impact")
		check(effect.impact_at >= 0 and effect.sparks.emitting, "Spectral particle burst coincides with impact frame")
		if "--capture" in OS.get_cmdline_user_args() and story == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://betal-judgment-preview.png")
		await create_timer(2.1).timeout
		check(death_pulses == story + 1, "Respawn does not repeat the death rumble")
		check(encounter.phase == "question" and not player.control_enabled, "Death fades into the same question retry")
		check(not forest.has_node("BetalJudgment") and player.sprite.visible, "Death effect is cleaned up and original sprite restored")
		check(player.global_position.distance_to(encounter.question_checkpoint) < 0.1, "Retry restores the question checkpoint")
		check(player.carrying_betal and player.sprite.animation == &"Idle", "Betal and idle animation survive the retry")
		encounter._release_question_pause()
	forest.queue_free()
	await process_frame
	print("Betal judgment: %d failures" % failures)
	quit(1 if failures else 0)
