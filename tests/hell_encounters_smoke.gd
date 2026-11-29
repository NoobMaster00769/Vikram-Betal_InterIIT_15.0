extends SceneTree

var failures: int = 0
var level: Node2D

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, description: String) -> void:
	if value:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func dismiss_dialogue() -> void:
	await create_timer(0.7).timeout
	level.dialogue.finish_verdict()
	await process_frame

func open_guardian() -> void:
	level.in_range = true
	check(level.try_interact(), "Guardian accepts interaction")
	check(paused and not level.player.control_enabled, "Dialogue pauses exploration")
	await process_frame
	await process_frame
	var panel: Control = level.dialogue.dialogue_box
	var title_rect: Rect2 = level.dialogue.speaker.get_global_rect()
	var body_rect: Rect2 = level.dialogue.response.get_global_rect()
	var continue_rect: Rect2 = level.dialogue.continue_button.get_global_rect()
	check(is_equal_approx(title_rect.position.x, body_rect.position.x), "Dialogue title and body share a left margin")
	check(body_rect.position.y >= title_rect.end.y + 8 and continue_rect.position.y >= body_rect.end.y + 8, "Dialogue rows have consistent spacing without overlap")
	check(continue_rect.end.x <= panel.get_global_rect().end.x - 35 and continue_rect.end.y <= panel.get_global_rect().end.y - 39, "Continue stays above the lower paper border with clear padding")
	await dismiss_dialogue()
	check(level.phase == "trial" and is_instance_valid(level.minigame), "Continue opens the guardian's minigame")

func run() -> void:
	level = load("res://Levels/hell_level.tscn").instantiate()
	root.add_child(level)
	await physics_frame
	await physics_frame
	level.set_physics_process(false)
	var preferences: Node = root.get_node("Preferences")
	preferences.values.reduced_motion = false
	check(level.player.cream_ready and level.player.sprite.sprite_frames.has_animation("Block"), "Hell uses Cream Sash art and shield animation")
	check(level.player.run_speed == 115 and level.player.jump_speed == 250 and level.player.gravity == 720, "Original movement tuning is preserved")
	check(level.player.normal_frames.get_frame_count("Attack1") == 7 and level.player.normal_frames.get_animation_speed("Attack2") == 17, "Original combo timing and attack slots are preserved")
	check(level.player.collision_layer == 2 and level.player.collision_mask == 1, "Original player collision layers are preserved")
	var liquid_frame: int = level.juice.liquids[0].frame
	await create_timer(0.25).timeout
	check(level.juice.liquids[0].frame != liquid_frame and level.juice.liquids.all(func(liquid: AnimatedSprite2D): return liquid.is_playing()), "Fire and all four water sprites animate")
	check(level.guardians.size() == 3, "All three supplied guardians load")
	for guardian: Node2D in level.guardians:
		check(guardian.sprite.sprite_frames.get_frame_count("idle") == 12, guardian.guardian_name + " has animated idle frames")
	check(level._crossed_locked_passage(Vector2(520, -140)), "Jumping over Blood King is blocked")
	check(level._unfinished_drop_at(Vector2(100, 20)) == 0, "Dropping around Blood King is lethal")
	level.safe_position = Vector2(450, -64)
	level.player.position = Vector2(451, -64)
	check(level._crossed_locked_passage(level.player.position), "Guardian reacts at 50 pixels, before sprite overlap")
	level._repel(level.guardians[0])
	check(not level.player.control_enabled and level.guardians[0].sprite.animation == "attack", "Bypass attempt triggers attack and stun")
	check(level.attack_windup_left > 0 and level.player.sprite.animation == "Idle", "Attack has visible anticipation before the block reaction")
	level._physics_process(0.17)
	check(level.guardians[0].scale.x < 0 and level.player.sprite.animation == "Block", "Blood King faces player and player raises guard")
	check(not paused and level.juice.freeze_owned and level.player.sprite.speed_scale == 0, "Impact briefly holds poses without pausing the world")
	var frozen_position: Vector2 = level.player.position
	level._physics_process(0.01)
	check(level.player.position == frozen_position, "Recoil waits for the short impact beat")
	await create_timer(0.08).timeout
	check(not paused and not level.juice.freeze_owned and level.player.sprite.speed_scale == 1, "Impact beat restores pose animation automatically")
	level._physics_process(0.12)
	check(level.player.position.y == -64 and level.player.position.x < frozen_position.x, "Recoil slides along the ground without a floating arc")
	level._physics_process(0.4)
	check(level.player.control_enabled and level.player.position.x == 426, "Short recoil returns player safely to approach side")
	check(level.player.sprite.modulate == Color.WHITE, "Stun completion resets player tint")
	level.guardians[0].face_toward(550)
	check(level.guardians[0].scale.x > 0, "Guardian turns toward player from either side")
	preferences.values.reduced_motion = true
	level.juice.guardian_block()
	level.juice._process(0.4)
	check(not paused and level.player.get_node("Camera2D").offset == Vector2.ZERO, "Reduced motion disables hit-stop and shake")
	preferences.values.reduced_motion = false
	await open_guardian()
	check(level.minigame.has_signal("completed") and level.minigame.has_method("_rotate_tile"), "First challenge is mandala")
	level.minigame.close_book()
	await process_frame
	check(level.active_index == 0 and not level.guardians[0].cleared, "Closing an unfinished challenge preserves its lock")
	await dismiss_dialogue()
	check(not paused and level.player.control_enabled, "Closing dialogue resumes player and world")
	await open_guardian()
	level.minigame.tile_steps.fill(0)
	level.minigame._check_win()
	check(level.trial_won, "Mandala completion reaches host")
	level.minigame.close_book()
	await process_frame
	check(level.active_index == 1 and level.guardians[0].cleared, "Mandala success unlocks only first guardian")
	await dismiss_dialogue()
	check(level._crossed_locked_passage(Vector2(100, 80)), "Second guardian blocks leftward passage")
	check(level._unfinished_drop_at(Vector2(450, 240)) == 1, "Skipping second guardian through a drop is lethal")
	await open_guardian()
	check(level.minigame.has_method("_press_note"), "Second challenge is rhythm")
	level.minigame.completed.emit(1.0)
	check(level.minigame.primary.text == "Return to guardian", "Rhythm victory offers return to guardian")
	level.minigame.primary.pressed.emit()
	await process_frame
	check(level.active_index == 2 and level.guardians[1].cleared, "Rhythm victory unlocks second guardian")
	await dismiss_dialogue()
	check(level._crossed_locked_passage(Vector2(450, 288)), "Third guardian blocks lower passage")
	await open_guardian()
	check(level.minigame.has_signal("trial_completed"), "Third challenge is chess")
	level.minigame._win()
	level.minigame._on_result_pressed()
	await process_frame
	check(level.active_index == 3 and level.guardians[2].cleared, "Chess victory unlocks final guardian")
	await dismiss_dialogue()
	check(not paused and not level.busy and level.player.control_enabled, "Final verdict restores exploration")
	check(not level._crossed_locked_passage(Vector2(700, 480)), "All passages open after three victories")
	level.queue_free()
	await process_frame
	print("HELL ENCOUNTERS: %d failures" % failures)
	quit(1 if failures else 0)
