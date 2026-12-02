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
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	await process_frame
	level.set_physics_process(false)
	level.player.set_physics_process(false)
	var guardian = level.guardians[1]
	check(guardian.global_transform.x.x > 0, "Second Yamadūta faces the right-hand approach at startup")
	var preferences = root.get_node("Preferences")
	var saved_motion: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = false
	level.active_index = 1
	level.player.position = guardian.position + Vector2(49, 0)
	level.safe_position = level.player.position
	var anchor: Vector2 = guardian.position
	level._repel(guardian)
	check(level.attack_windup_left > 0.25 and guardian.sprite.animation == &"attack" and not guardian.slash.visible, "Heavy attack starts with a readable wind-up before its blade arc")
	await create_timer(0.12).timeout
	level._physics_process(0.12)
	check(guardian.sprite.position.x < guardian.home.x and guardian.position == anchor, "Anticipation leans the art without moving the guardian anchor")
	await create_timer(0.14).timeout
	level._physics_process(0.14)
	check(level.player.sprite.animation == &"Idle", "The defender does not react before the heavy wind-up finishes")
	await create_timer(0.04).timeout
	level._physics_process(0.04)
	check(guardian.slash.visible and guardian.slash_started and guardian.sprite.frame >= 5, "Supplied slash VFX align with the actual weapon swing")
	check(guardian.whoosh.playing and level.player.sprite.animation == &"Block", "Whoosh and shield reaction accompany the slash")
	check(level.juice.freeze_owned and guardian.sprite.speed_scale == 0 and guardian.slash.speed_scale == 0, "Impact holds the body and blade VFX together")
	check(level.juice.sparks.size() == 12 and level.juice.shake > 0.8, "Heavy slash produces stronger sparks and camera feedback")
	await create_timer(0.08).timeout
	check(not level.juice.freeze_owned and guardian.sprite.speed_scale == 1 and guardian.slash.speed_scale == 1, "Impact pause automatically restores both animations")
	await create_timer(0.55).timeout
	check(guardian.sprite.animation == &"idle" and guardian.sprite.position.is_equal_approx(guardian.home) and not guardian.slash.visible and guardian.position == anchor, "Recovery returns cleanly to idle without pose drift or lingering arcs")
	guardian.face_toward(guardian.position.x - 100)
	guardian.attack()
	guardian.show_attack_impact()
	check(guardian.slash.to_global(Vector2(52,20)).x < guardian.position.x, "Slash mirrors with the weapon when facing left")
	guardian.face_toward(guardian.position.x + 100)
	check(guardian.slash.to_global(Vector2(52,20)).x > guardian.position.x, "Slash mirrors back when facing right again")
	guardian.allow_passage()
	check(not guardian.slash.visible and not guardian.slash.is_playing() and not guardian.whoosh.playing, "Granting passage clears slash effects and sound")
	level.juice.clear_impact_effects()
	preferences.values.reduced_motion = true
	guardian.attack()
	guardian.show_attack_impact()
	level.juice.guardian_block(guardian)
	await create_timer(0.1).timeout
	check(guardian.sprite.position == guardian.home and level.player.get_node("Camera2D").offset == Vector2.ZERO and not level.juice.freeze_owned, "Reduced motion keeps the attack readable without lunging or shake")
	preferences.values.reduced_motion = saved_motion
	level.queue_free()
	await process_frame
	print("HEAVY SLICER SLASH: %d failures" % failures)
	quit(1 if failures else 0)
