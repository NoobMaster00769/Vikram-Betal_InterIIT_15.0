extends SceneTree
var failures: int = 0
var order: Array[String] = []
const PLAYER = preload("res://scenes/cutscene/CutscenePlayer.tscn")

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func attach_player() -> CanvasLayer:
	var p: CanvasLayer = PLAYER.instantiate()
	root.add_child(p)
	p.cue_emitted.connect(func(cue: String) -> void: order.append(cue))
	p.sequence_handoff.connect(func(id: String, data: Dictionary) -> void:
		check(id == "bow_trap" and data.ward_active and data.lamps_lit == 3, "Handoff contains configured finale state")
		check(not p.visible and not p.playing, "Overlay removed before handoff")
		order.append("handoff")
	)
	p.sequence_finished.connect(func(_id: String) -> void: order.append("finished"))
	return p

func run_checks() -> void:
	var p: CanvasLayer = attach_player()
	p.play("res://data/bow_trap.json")
	check(paused and p.playing, "Cinematic owns pause")
	var r: Node2D = p.renderer
	r.set_process(false)
	var placeholder_root: Node2D = Node2D.new()
	root.add_child(placeholder_root)
	r.builder.build_layer(placeholder_root,{"id":"MissingAssetCheck","path":"res://assets/finale/intentionally_missing.png","fade_in":.2,"fade_out":.2})
	check(placeholder_root.get_child(0).get_child_count() == 2, "Missing texture produces a labeled placeholder")
	# The next load_scene clears the temporary builder record.
	check(r.scenes.size() == 3, "All three scenes load")
	for index: int in range(3):
		r.load_scene(index)
		for record: Dictionary in r.builder.records:
			check(record.sprite != null, "Texture loaded: " + str(record.node.name))
		r.elapsed = 7.41 if index == 2 else 2.0
		r.update_visuals(.016)
		if index == 2:
			check(r.hit_stop.remaining > 0 and r.builder.clash.fired and r.builder.ward == null, "Physical staff clash and hit stop trigger together without a magical shield")
			var before: float = r.elapsed
			r._process(.06)
			check(r.elapsed == before, "Hit stop freezes the motion timeline")
			r.elapsed = 11.5
			r.update_visuals(.016)
			check(r.name_card.visible, "Sorcerer title appears")
	r.finish()
	placeholder_root.queue_free()
	await create_timer(.3, true).timeout
	check(order == ["boss_music", "handoff", "finished"], "Normal finish emits cue, handoff, finish exactly once")
	check(not paused, "Normal finish restores unpaused state")
	p.queue_free()
	await process_frame
	order.clear()
	paused = true
	p = attach_player()
	p.play("res://data/bow_trap.json")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	await create_timer(.95,true).timeout
	check(order == ["boss_music", "handoff", "finished"], "Holding a key skips and preserves required signal order")
	check(paused, "Skip restores an already paused tree")
	key.pressed = false
	Input.parse_input_event(key)
	paused = false
	p.queue_free()
	await process_frame
	change_scene_to_file("res://scenes/levels/JungleBossArena.tscn")
	await scene_changed
	await process_frame
	check(paused and not current_scene.player.control_enabled and not current_scene.boss_fight.active, "Story arena waits behind cinematic")
	var live: CanvasLayer
	for child: Node in current_scene.get_children():
		if child.has_signal("sequence_handoff"): live = child
	check(live != null and live.sequence_id == "bow_trap", "Story entry plays bow_trap")
	live.renderer.finish()
	await create_timer(.3,true).timeout
	# The arena now presents its tutorial tome between the cinematic and combat.
	if not current_scene.boss_fight.active and current_scene.tutorial_hud != null:
		current_scene.tutorial_hud.book.close_book()
		await current_scene.tutorial_hud.tome_landed
		await process_frame
	check(not paused and current_scene.player.control_enabled and current_scene.boss_fight.active, "Impact handoff enables battle after the tutorial tome lands")
	current_scene.queue_free()
	await process_frame
	print("BOW TRAP CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
