extends SceneTree
var failures: int = 0
var forest: Node2D
var encounter: Node

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func finish_sequence(id: String) -> void:
	encounter.cutscene.stop()
	encounter._on_sequence_finished(id)

func continue_dialogue() -> void:
	var panel: Control = encounter.question_panel
	while panel.continue_button.disabled:
		await process_frame
	panel.finish_verdict()
	await panel.verdict_finished

func run() -> void:
	forest = load("res://Levels/vikram_main_level.tscn").instantiate()
	root.add_child(forest)
	current_scene = forest
	await process_frame
	while not forest.tutorial_hud.book.visible:
		await process_frame
	forest.tutorial_hud.book.close_book()
	while forest.tutorial_hud.book.closing:
		await process_frame
	forest.set_physics_process(false)
	encounter = forest.get_node("BetalTreeEncounter")
	encounter.set_physics_process(false)
	encounter.completed = true
	encounter._capture_betal()
	forest.player.global_position = encounter.shrine_point
	encounter._start_story()
	await create_timer(5.0).timeout
	check(encounter.cutscene.sequence_id == "nachiketa_intro", "First shrine visit starts the existing Nachiketa intro")
	finish_sequence("nachiketa_intro")
	await create_timer(0.15).timeout
	var hell: Node2D = current_scene
	if not hell.has_method("try_board_boat"):
		check(false, "Intro hands off to hell")
		quit(1)
		return
	hell.set_physics_process(false)
	hell.tutorial.close_book()
	while hell.tutorial.closing:
		await process_frame
	check(not forest.is_inside_tree(), "Forest is retained outside the tree without active collisions")
	check(is_instance_valid(hell.boat) and hell.boat_prompt != null, "Boat and paper interaction prompt are present")
	check(not hell.try_board_boat(), "Boat cannot bypass unfinished guardian challenges")
	for guardian: Node2D in hell.guardians:
		guardian.allow_passage()
	hell.active_index = 3
	hell.player.global_position = Vector2(704, 464)
	for index: int in range(4):
		await physics_frame
	hell._update_boat_prompt()
	check(hell.boat_available, "Board boat prompt is available from the right-hand landing")
	var boat_x: float = hell.boat.global_position.x
	check(hell.try_interact(), "E interaction begins boarding")
	check(hell.phase == "boarding" and not hell.player.control_enabled, "Player jumps to the boat with movement locked")
	await create_timer(1.0).timeout
	check(hell.phase == "sailing" and hell.boat.global_position.x < boat_x, "Boat starts sailing left after the jump")
	check(hell.get_node("LavaPools/LowerLake").z_index > hell.boat.z_index and hell.boat.z_index > hell.player.z_index, "Water covers the submerged hull while the hull covers the passenger's feet")
	check(hell.player.global_position.distance_to(hell._boat_deck_position()) < 1, "Passenger stays attached to the moving boat")
	check(hell.death_count == 0, "Boarded passenger is protected from the water")
	await create_timer(hell.voyage_duration - 0.2).timeout
	check(hell.phase == "disembarking" and hell.death_cover.color.a == 0, "Boat reaches opposite shore and player jumps off before any fade")
	check(absf(hell.boat.position.x - hell.dock_position.x) < 1, "Boat docks beside the left bank")
	await create_timer(0.9).timeout
	check(hell.phase == "door_opening" and hell.exit_door.is_playing() and hell.exit_door.frame > 0, "Door opening animation starts after landing")
	check(hell.player.position.y == hell.shore_position.y and hell.death_cover.color.a == 0, "Player reaches the door on solid ground while screen stays visible")
	check(hell.atmosphere.door_glow.modulate.a > 0.25, "Door glow brightens during opening")
	await create_timer(2.0).timeout
	check(current_scene == forest and forest.is_inside_tree(), "Door opening and fade return to the exact retained forest scene")
	check(encounter.nachiketa_hell_completed and encounter.cutscene.sequence_id == "nachiketa_mid", "Existing middle cutscene, including its ending, follows hell")
	check(encounter.stories[0].sequences.size() == 2, "Cutscene sequence content remains unchanged")
	finish_sequence("nachiketa_mid")
	check(encounter.phase == "question_invitation" and not forest.player.control_enabled, "Nachiketa ending waits for Betal's invitation before the question")
	check(encounter.question_panel.dialogue_box.visible and not encounter.question_panel.question_page.visible and encounter.question_panel.response.text == "Now answer the question, king.", "Nachiketa uses the same Betal invitation dialogue as Marvi")
	await continue_dialogue()
	await process_frame
	check(encounter.phase == "question" and not forest.player.control_enabled, "Continuing Betal's invitation opens the original question")
	var correct: int = int(encounter.stories[0].correct_choice)
	encounter._on_answer(1 - correct)
	await continue_dialogue()
	var recovery := root.get_node("FailureController")
	for attempt in range(160):
		if recovery.stage == recovery.Stage.INTERACTIVE:
			recovery._page.retry.pressed.emit()
			break
		if encounter.phase == "question":
			break
		await create_timer(0.05).timeout
	for attempt in range(100):
		if encounter.phase == "question":
			break
		await create_timer(0.05).timeout
	check(encounter.phase == "question" and encounter.nachiketa_hell_completed, "Wrong answer retries the question without replaying hell")
	encounter._on_answer(correct)
	await continue_dialogue()
	await create_timer(4.2).timeout
	check(encounter.story_index == 1 and encounter.betal_at_tree and not forest.player.carrying_betal, "Correct answer returns Betal to the tree and advances the original tale flow")
	check(not paused and not encounter.busy, "Original jungle exploration resumes")
	print("NACHIKETA JOURNEY: %d failures" % failures)
	quit(1 if failures else 0)
