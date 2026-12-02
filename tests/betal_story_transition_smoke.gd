extends SceneTree
var failures := 0

func _initialize() -> void:
	run_checks.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func run_checks() -> void:
	change_scene_to_file("res://Levels/vikram_main_level.tscn")
	await scene_changed
	await process_frame
	var level: Node2D = current_scene
	level.tutorial_hud.book.close_book()
	await level.tutorial_hud.book.closed
	var encounter: Node = level.get_node("BetalTreeEncounter")
	encounter.set_physics_process(false)
	encounter._capture_betal()
	for index: int in range(3):
		encounter.story_index = index
		encounter.busy = false
		encounter.cover.color.a = 0.0
		level.player.control_enabled = true
		encounter._start_story()
		var panel: Control = encounter.question_panel
		check(not paused and not encounter.question_pause_owned and level.player.control_enabled, "Tale %d allows movement during the story invitation" % (index + 1))
		await create_timer(0.7).timeout
		check(panel.visible and not panel.continue_button.visible and panel.continue_button.disabled, "Tale %d shows no Enter prompt" % (index + 1))
		panel.finish_verdict()
		await create_timer(1.0).timeout
		check(encounter.phase == "story_invitation" and not encounter.cutscene.playing, "Tale %d waits two seconds and cannot be dismissed early" % (index + 1))
		await create_timer(0.5).timeout
		check(encounter.phase == "story_fade" and not paused and not panel.visible and encounter.cover.color.a > 0.0 and encounter.cover.color.a < 1.0, "Tale %d automatically fades out without pausing" % (index + 1))
		await create_timer(0.9).timeout
		check(encounter.phase == "story" and encounter.cutscene.playing and not paused and encounter.cutscene.renderer.black.color.a > 0.0, "Tale %d starts automatically and fades in with game time running" % (index + 1))
		encounter.cutscene.stop()
	encounter._present_question()
	check(not paused and not encounter.question_pause_owned and not level.player.control_enabled, "Answer selection holds movement while the forest keeps running")
	var atmosphere: Node = level.get_node("TreeAtmosphere")
	var before: float = atmosphere.clock
	await create_timer(0.2).timeout
	check(atmosphere.clock > before, "Forest wind and motes advance while the question book is open")
	encounter._release_question_pause()
	level.queue_free()
	await process_frame
	print("BETAL STORY TRANSITION CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
