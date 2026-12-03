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
	while level.phase == "night_cycle":
		await process_frame
	while level.dialogue.continue_button.disabled:
		await process_frame
	level.dialogue.finish_verdict()
	check(level.dialogue.scroll_sound.playing and level.dialogue.scroll_sound.stream == level.dialogue.SCROLL_CLOSE_SOUND, "Closing plays the shorter parchment cue")
	if not level.dialogue._reduced_motion():
		check(level.dialogue.visible and not level.dialogue.dialogue_padding.visible, "Scroll retracts with its text concealed")
		await level.dialogue.verdict_finished
	check(not level.dialogue.visible, "Dialogue hides when the scroll has retracted")
	await process_frame

func open_guardian() -> void:
	if not level.guardian_has_stunned[level.active_index]:
		level.in_range = true
		check(not level.try_interact(), "A new guardian cannot be spoken to before its first stun")
		var original_position: Vector2 = level.player.global_position
		level._repel(level.guardians[level.active_index])
		level.attack_windup_left = 0.0
		level._apply_guardian_hit()
		check(level.dialogue.visible and level.dialogue.response.text == "You shall not pass." and not paused, "First pushback shows a warning without pausing")
		level.juice._release_freeze()
		level._physics_process(level.stun_left + 0.01)
		var guardian_position: Vector2 = level.guardians[level.active_index].global_position
		var approach_side := 1.0 if level.active_index == 1 else -1.0
		level.player.global_position = guardian_position + Vector2(65.0 * approach_side, 0)
		level._physics_process(0.016)
		await level.dialogue.entrance.finished
		check(not level.dialogue.visible, "Returning to the Yamadūta dismisses the warning")
		level.player.global_position = original_position
		check(level.guardian_has_stunned[level.active_index] and level.player.control_enabled, "First stun enables later guardian interactions")
	level.in_range = true
	check(level.try_interact(), "Guardian accepts interaction")
	check(paused and not level.player.control_enabled, "Dialogue pauses exploration")
	var panel: Control = level.dialogue.dialogue_box
	if not level.dialogue._reduced_motion():
		check(level.dialogue.scroll_width == 0.0 and not level.dialogue.dialogue_padding.visible, "Dialogue enters rolled shut with its text concealed")
		var entry: Tween = level.dialogue.entrance
		await create_timer(0.5).timeout
		check(level.dialogue.scroll_sound.playing and level.dialogue.scroll_sound.stream == level.dialogue.SCROLL_OPEN_SOUND, "Unrolling plays the opening parchment cue")
		await entry.finished
	check(level.dialogue.dialogue_padding.visible and level.dialogue.scroll_width > 0.0, "The opened scroll reveals the dialogue")
	await process_frame
	await process_frame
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
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	await physics_frame
	await physics_frame
	level.set_physics_process(false)
	level.night_cycle.duration = 0.9
	var preferences: Node = root.get_node("Preferences")
	preferences.values.reduced_motion = false
	level.night_cycle._set_cycle(0.5)
	check(is_equal_approx(level.night_cycle.daylight, 1.0) and is_equal_approx(level.night_cycle.sun.modulate.a, 1.0), "Night cycle reaches daylight with the sun visible")
	preferences.values.reduced_motion = true
	level.night_cycle._set_cycle(0.25)
	var moon_at: Vector2 = level.night_cycle.moon.position
	level.night_cycle._set_cycle(0.75)
	check(level.night_cycle.moon.position == moon_at, "Reduced motion keeps the celestial bodies still")
	level.night_cycle._set_cycle(0.0)
	preferences.values.reduced_motion = false
	check(level.player.cream_ready and level.player.sprite.sprite_frames.has_animation("Block"), "Hell uses Cream Sash art and shield animation")
	check(level.player.run_speed == 115 and level.player.jump_speed == 250 and level.player.gravity == 720, "Original movement tuning is preserved")
	Input.action_press("vikram_attack")
	for i in 12:
		await physics_frame
		await process_frame
	Input.action_release("vikram_attack")
	level.player._start_attack(1)
	level.player._start_attack(2)
	check(level.player.attack_left == 0 and not str(level.player.sprite.animation).begins_with("Attack") and level.player.effects.is_empty(), "Nachiketa cannot punch through attack input or combo requests")
	check(level.player.collision_layer == 2 and level.player.collision_mask == 1, "Original player collision layers are preserved")
	var liquid_frame: int = level.juice.liquids[0].frame
	await create_timer(0.25).timeout
	check(level.juice.liquids[0].frame != liquid_frame and level.juice.liquids.all(func(liquid: AnimatedSprite2D): return liquid.is_playing()), "Fire and all four water sprites animate")
	check(level.guardians.size() == 3, "All three supplied guardians load")
	check(level.guardians.all(func(guardian: Node2D): return guardian.guardian_name == "Yamadūta"), "All three guardians use Yamadūta as their dialogue name")
	check(level.guardians[1].challenge_index == 1 and level.guardians[1].sprite.sprite_frames.get_frame_texture("idle", 0).atlas.resource_path.ends_with("heavy_slicer/character.png"), "Second guardian retains the Heavy Slicer sprite and rhythm trial")
	for guardian: Node2D in level.guardians:
		check(guardian.sprite.sprite_frames.get_frame_count("idle") == 12, guardian.guardian_name + " has animated idle frames")
	check(level._crossed_locked_passage(Vector2(520, -140)), "Jumping over Blood King is blocked")
	check(not level.atmosphere.liquid_contact(Vector2(100, 20)).is_finite(), "Air below Blood King is safe until a liquid surface is reached")
	level.safe_position = Vector2(450, -64)
	level.player.position = Vector2(430, -64)
	level._physics_process(0.016)
	check(not level.in_range and not level.prompt.requested, "Prompt stays hidden on the first guardian approach")
	level.player.position = Vector2(451, -64)
	check(level._crossed_locked_passage(level.player.position), "Guardian reacts at 50 pixels, before sprite overlap")
	level._repel(level.guardians[0])
	check(not level.player.control_enabled and level.guardians[0].sprite.animation == "attack", "Bypass attempt triggers attack and stun")
	check(level.attack_windup_left > 0 and level.player.sprite.animation == "Idle", "Attack has visible anticipation before the block reaction")
	level._physics_process(0.17)
	check(level.dialogue.visible and level.dialogue.speaker.text == "Yamadūta" and level.dialogue.response.text == "You shall not pass." and not level.dialogue.continue_button.visible, "First pushback shows a warning with no continue button")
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
	level._physics_process(0.016)
	check(level.dialogue.visible and not level.prompt.requested and not level.try_interact(), "Warning stays visible after recoil until the player approaches again")
	level.player.position.x = 435
	level._physics_process(0.016)
	await level.dialogue.entrance.finished
	check(not level.dialogue.visible and level.in_range and level.prompt.requested and level.prompt.caption.text == "Speak to Yamadūta", "Reapproaching dismisses the warning and restores the interaction prompt")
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
	await create_timer(0.7).timeout
	check(level.active_index == 0 and not level.guardians[0].cleared, "Closing an unfinished challenge preserves its lock")
	check(level.night_cycle.completed_cycles == 0, "Unfinished puzzles do not pass a night")
	await dismiss_dialogue()
	check(not paused and level.player.control_enabled, "Closing dialogue resumes player and world")
	await open_guardian()
	level.minigame.tile_steps.fill(0)
	level.minigame._check_win()
	check(level.trial_won, "Mandala completion reaches host")
	level.minigame.close_book()
	await create_timer(0.7).timeout
	check(level.active_index == 1 and level.guardians[0].cleared, "Mandala success unlocks only first guardian")
	check(level.phase == "night_cycle" and level.night_cycle.visible and paused and not level.player.control_enabled, "Moon cutaway keeps the world and player paused after puzzle success")
	check(level.night_cycle.get_node("SkipHint").text == "HOLD ANY KEY TO SKIP", "Night cycle advertises the new skip control")
	var hold_key := InputEventKey.new()
	hold_key.keycode = KEY_SPACE
	hold_key.pressed = true
	level.night_cycle._input(hold_key)
	level.night_cycle._process(0.3)
	check(level.phase == "night_cycle" and level.night_cycle.skip_ring.progress > 0, "Short Space hold fills the cutscene ring without skipping")
	hold_key.pressed = false
	level.night_cycle._input(hold_key)
	check(level.night_cycle.skip_ring.progress == 0, "Releasing Space resets skip progress")
	hold_key.pressed = true
	level.night_cycle._input(hold_key)
	level.night_cycle._process(0.4)
	var other_key := InputEventKey.new()
	other_key.physical_keycode = KEY_W
	other_key.pressed = true
	level.night_cycle._input(other_key)
	hold_key.pressed = false
	level.night_cycle._input(hold_key)
	level.night_cycle._process(0.21)
	check(level.phase == "night_cycle", "Switching keys does not combine their hold times")
	level.night_cycle._process(0.4)
	check(level.phase == "verdict" and not level.night_cycle.playing and paused and not level.player.control_enabled, "Holding W skips to the paused guardian verdict")
	level.night_cycle.skip_cycle()
	check(level.night_cycle.completed_cycles == 1, "Repeated skip cannot finish the same night twice")
	await dismiss_dialogue()
	check(level._crossed_locked_passage(Vector2(100, 80)), "Second guardian blocks leftward passage")
	check(not level.atmosphere.liquid_contact(Vector2(450, 240)).is_finite(), "Air below the middle platform has no invisible death plane")
	await open_guardian()
	check(level.minigame.has_method("_press_lane"), "Second challenge is rhythm")
	level.minigame._start_round()
	for stage in range(3):
		for cue in level.minigame.notes:
			level.minigame._advance(cue.time)
			level.minigame._judge(cue.lane)
			if cue.hold:
				level.minigame._advance(float(cue.time) + float(cue.duration))
		level.minigame._advance(level.minigame.sequence_duration)
		level.minigame.timeline.finished.emit()
		if stage < 2: level.minigame.primary.pressed.emit()
	check(not level.minigame.primary.visible and level.minigame.success_prompt.visible, "Rhythm opens Continue after a pass")
	level.minigame.continue_button.pressed.emit()
	await create_timer(0.7).timeout
	check(level.active_index == 2 and level.guardians[1].cleared, "Rhythm victory unlocks second guardian")
	var skip_key := InputEventKey.new()
	skip_key.physical_keycode = KEY_RIGHT
	skip_key.pressed = true
	level.night_cycle._input(skip_key)
	level.night_cycle._process(0.61)
	check(level.phase == "verdict" and level.night_cycle.completed_cycles == 2, "Right arrow skips the second night without losing guardian progress")
	await dismiss_dialogue()
	check(level._crossed_locked_passage(Vector2(450, 288)), "Third guardian blocks lower passage")
	await open_guardian()
	check(level.minigame.has_signal("trial_completed"), "Third challenge is chess")
	level.minigame._win()
	level.minigame._on_result_pressed()
	await create_timer(0.7).timeout
	check(level.active_index == 3 and level.guardians[2].cleared, "Chess victory unlocks final guardian")
	await dismiss_dialogue()
	check(not paused and not level.busy and level.player.control_enabled, "Final verdict restores exploration")
	check(level.night_cycle.completed_cycles == 3 and not level.night_cycle.visible, "Each guardian success plays exactly one full night cycle")
	check(is_zero_approx(level.night_cycle.daylight), "The cycle returns to night before exploration")
	check(not level._crossed_locked_passage(Vector2(700, 480)), "All passages open after three victories")
	level.queue_free()
	await process_frame
	print("HELL ENCOUNTERS: %d failures" % failures)
	quit(1 if failures else 0)
