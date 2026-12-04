extends SceneTree
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		failures += 1

func continue_dialogue(panel: Control) -> void:
	for tick in 120:
		if not panel.continue_button.disabled:
			break
		await frames(1)
	panel.finish_verdict()

func run() -> void:
	var intro = load("res://scenes/intro/PabujiIntro.tscn").instantiate()
	check(intro.next_scene_path == "res://Levels/desert_level.tscn", "Standalone Pabuji intro leads directly to the desert")
	intro.free()
	var forest = load("res://Levels/vikram_main_level.tscn").instantiate()
	root.add_child(forest)
	current_scene = forest
	await frames(2)
	while not forest.tutorial_hud.book.visible:
		await process_frame
	forest.tutorial_hud.book.close_book()
	while forest.tutorial_hud.book.closing:
		await process_frame
	forest.set_physics_process(false)
	var encounter = forest.get_node("BetalTreeEncounter")
	encounter.set_physics_process(false)
	encounter.completed = true
	encounter.story_index = 2
	encounter.marvi_castle_completed = true
	encounter._capture_betal()
	forest.player.global_position = encounter.shrine_point
	encounter._start_story()
	await create_timer(0.7).timeout
	check(encounter.phase == "story_invitation" and not paused and not encounter.cutscene.playing, "Betal introduces the third tale without pausing")
	await continue_dialogue(encounter.question_panel)
	await create_timer(2.0).timeout
	check(encounter.cutscene.sequence_id == "pabuji_intro", "Third shrine story starts the Pabuji intro")
	encounter.cutscene.stop()
	encounter._on_sequence_finished("pabuji_intro")
	await frames(8)
	var desert = current_scene
	if not desert.has_node("DesertEnding"):
		check(false,"Pabuji intro enters desert gameplay")
		quit(1)
		return
	desert.tutorial.close_book()
	while desert.tutorial.closing:
		await process_frame
	await create_timer(0.9).timeout
	check(desert.tutorial_button.visible and desert.find_children("OpenCluePage", "Button", true, false).is_empty(), "Desert shows its guide and keeps the earned passkey in Castle")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	Input.parse_input_event(tab)
	await process_frame
	check(not paused, "Tab does not open the Castle passkey in Desert")
	check(not forest.is_inside_tree() and is_instance_valid(forest), "Desert retains the exact forest and its story progress")
	check(desert.ending.cage_window.visible and desert.ending.cage.position.y == 0, "Cows are trapped before the lever is used")
	for enemy in desert.bandits:
		enemy.set_physics_process(false)
	desert.player.position = Vector2(3995,-98)
	desert.player.velocity = Vector2.ZERO
	await frames(15)
	Input.action_press("vikram_interact")
	for i in range(120):
		if desert.ending.active:
			break
		await frames(1)
	Input.action_release("vikram_interact")
	check(desert.ending.active, "Lever begins the cattle rescue")
	for i in 450:
		await frames(1)
		if current_scene == forest:
			break
	check(current_scene == forest and forest.is_inside_tree(), "Freeing the cows returns to the retained forest")
	check(encounter.story_index == 2 and encounter.pabuji_desert_completed and encounter.pabuji_completed, "Desert completion resumes the third tale without replaying its intro")
	check(encounter.phase == "question_invitation" and not forest.player.control_enabled and forest.player.carrying_betal, "Betal invites the third question with the original player restored")
	var bells := forest.get_node_or_null("CattleRescueBells") as AudioStreamPlayer
	check(bells != null and bells.playing, "Cattle bells carry over into Betal's dialogue")
	await continue_dialogue(encounter.question_panel)
	await frames(45)
	check(encounter.phase == "question" and encounter.stories[2].id == "pabuji", "Continuing opens Pabuji's original third question")
	encounter._on_answer(1-int(encounter.stories[2].correct_choice))
	await continue_dialogue(encounter.question_panel)
	var recovery := root.get_node("FailureController")
	for i in range(480):
		if recovery.stage == recovery.Stage.INTERACTIVE:
			recovery._page.retry.pressed.emit()
			break
		if encounter.phase == "question":
			break
		await frames(1)
	for i in range(300):
		if encounter.phase == "question":
			break
		await frames(1)
	check(encounter.phase == "question" and encounter.pabuji_desert_completed and current_scene == forest, "Wrong answers retry the question without replaying the desert")
	# A directly launched desert also returns to the third question, not tale one.
	paused = false
	root.remove_child(forest)
	forest.queue_free()
	var standalone = load("res://Levels/desert_level.tscn").instantiate()
	root.add_child(standalone)
	current_scene = standalone
	standalone.tutorial.close_book()
	while standalone.tutorial.closing:
		await process_frame
	var journey = load("res://scripts/level/pabuji_journey.gd").new()
	journey.name = "PabujiJourney"
	root.add_child(journey)
	journey.return_from_desert(standalone)
	await frames(4)
	var fresh_encounter = current_scene.get_node("BetalTreeEncounter")
	check(fresh_encounter.story_index == 2 and fresh_encounter.phase == "question_invitation", "Standalone desert return opens the third question in a fresh forest")
	await continue_dialogue(fresh_encounter.question_panel)
	await frames(45)
	paused = false
	var final_forest = current_scene
	root.remove_child(final_forest)
	final_forest.queue_free()
	await frames(4)
	print("PABUJI JOURNEY: %d failure(s)" % failures)
	quit(1 if failures else 0)
