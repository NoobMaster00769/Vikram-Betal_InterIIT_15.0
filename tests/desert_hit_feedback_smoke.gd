extends SceneTree
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1
func run() -> void:
	var level = load("res://Levels/desert_level.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	level.tutorial._finish_closing()
	paused = false
	var enemy = load("res://scripts/level/desert_bandit.gd").new()
	enemy.mounted = false
	enemy.position = Vector2(120, -2)
	level.add_child(enemy)
	level.bandits.append(enemy)
	enemy.set_physics_process(false)
	var juice = level.juice
	juice.clear_feedback()
	await process_frame
	enemy.take_damage(25, 1.0)
	var sparks = juice.get_node_or_null("EnemyImpactSparks")
	check(sparks != null and sparks.amount >= 16, "sword contact emits at least as many sparks as a summoned goon")
	check(float(enemy.hit_material.get_shader_parameter("flash")) > 0.0, "sword contact flashes immediately before hit stop")
	juice.clear_feedback()
	await process_frame
	juice.mounted_spear_hit(enemy.global_position + Vector2(0,-24), 1.0, 1.0)
	check(juice.get_node("EnemyImpactSparks").amount >= 28 and juice.combat_effects.any(func(e): return e.kind == "mounted_atlas"), "fast spear contact combines particles with its original spear animation")
	juice.clear_feedback()
	await process_frame
	enemy.take_damage(1000, 1.0)
	check(enemy.defeated and juice.get_children().any(func(n): return n is CPUParticles2D and n.amount >= 40), "finishing blow adds a distinct larger burst")
	juice.clear_feedback()
	await process_frame
	var preferences = root.get_node("Preferences")
	var original: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = true
	juice.enemy_impact(enemy.global_position, 1.0, true)
	juice._process(0.0)
	check(juice.get_node("EnemyImpactSparks").amount == 8 and level.camera.offset == Vector2.ZERO, "reduced motion retains a small contact cue without camera shake")
	preferences.values.reduced_motion = original
	for i in 60:
		juice.enemy_impact(enemy.global_position, 1.0, true)
	check(juice.combat_effects.size() <= 24 and juice.find_children("EnemyImpactSparks*", "CPUParticles2D", false, false).size() <= 32, "rapid impacts keep particle emitters and drawn effects bounded")
	juice.clear_feedback()
	await process_frame
	check(juice.get_child_count() == 0 and juice.combat_effects.is_empty(), "checkpoint cleanup removes all new impact effects")
	check(root.snap_2d_transforms_to_pixel and root.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST, "game viewport uses pixel snapping and nearest filtering")
	level.queue_free()
	await process_frame
	print("DESERT HIT FEEDBACK: %d failures" % failures)
	quit(failures)
