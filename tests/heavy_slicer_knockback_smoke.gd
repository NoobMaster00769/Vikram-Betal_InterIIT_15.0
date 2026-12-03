extends SceneTree
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func run() -> void:
	var level = load("res://Levels/hell_level.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	root.get_node("Preferences").values.reduced_motion = false
	level.tutorial.close_book()
	await process_frame
	level.guardians[0].allow_passage()
	level.active_index = 1
	var guardian = level.guardians[1]
	var player = level.player
	player.position = guardian.position + Vector2(49, 0)
	player.velocity = Vector2.ZERO
	level.safe_position = player.position
	level.checkpoint_position = guardian.position + Vector2(74, 0)
	level.last_liquid_check = player.global_position
	var deaths: int = level.death_count
	var splashes: int = level.atmosphere.splash_count
	var left_bank := false
	var controls_locked := true
	var physical_push := false
	var farthest: float = player.position.x
	for i in 180:
		await physics_frame
		await process_frame
		farthest = maxf(farthest, player.position.x)
		if player.guardian_knockback_left > 0:
			physical_push = true
			controls_locked = controls_locked and not player.control_enabled
		if player.position.x > 238 and player.position.y > guardian.position.y + 8:
			left_bank = true
		if level.death_count > deaths:
			break
	check(physical_push and farthest > 240, "Heavy Slicer drives the player past the platform edge")
	check(left_bank, "Gravity pulls the knocked-back player down into the pit")
	check(controls_locked, "The heavy stagger cannot be canceled by movement input")
	check(level.death_count == deaths + 1 and level.atmosphere.splash_count == splashes + 1, "The fall reaches visible lava and makes one splash death")
	var pool: Rect2 = level.get_node("LavaPools/LeftRecess").bounds()
	check(player.position.x >= pool.position.x and player.position.x <= pool.end.x and player.position.y >= pool.position.y, "The landing occurs inside the pit behind the player")
	var failure := root.get_node("FailureController")
	var notice_readable := false
	var notice_during_pause := false
	var deadline := Time.get_ticks_msec() + 5000
	while level.busy and Time.get_ticks_msec() < deadline:
		await process_frame
		if level.dialogue.dialogue_padding.is_visible_in_tree():
			notice_readable = notice_readable or level.dialogue.response.text == "You shall not pass."
			notice_during_pause = notice_during_pause or paused
		if failure.stage == failure.Stage.INTERACTIVE:
			failure._choose()
	check(notice_readable and (not failure.enabled or notice_during_pause), "Second guardian's warning opens and is readable during death")
	if level.dialogue.visible:
		await level.dialogue.entrance.finished
	check(not level.dialogue.visible, "The warning retracts after death")
	check(not level.busy and player.control_enabled and player.guardian_knockback_left == 0 and not level.physical_guardian_knockback, "Respawn clears the impulse and restores controls")
	check(level.active_index == 1 and level.guardians[0].cleared and not guardian.cleared, "Falling preserves the current guardian trial and earlier progress")
	paused = true
	var original_scale := Engine.time_scale
	Engine.time_scale = 0.05
	level.dialogue.present_notice(guardian.guardian_name, "Time-stop check")
	await create_timer(1.1, true, false, true).timeout
	check(level.dialogue.dialogue_padding.is_visible_in_tree(), "Shared scroll opens during scene pause and slow motion")
	level.dialogue.dismiss_notice()
	await create_timer(0.7, true, false, true).timeout
	check(not level.dialogue.visible, "Shared scroll retracts during scene pause and slow motion")
	Engine.time_scale = original_scale
	paused = false
	level.queue_free()
	await process_frame
	print("HEAVY SLICER KNOCKBACK: %d failures; reached x %.1f" % [failures, farthest])
	quit(1 if failures else 0)
