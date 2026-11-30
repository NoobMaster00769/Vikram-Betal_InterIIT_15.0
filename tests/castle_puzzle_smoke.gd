extends SceneTree
var failures := 0
func _initialize() -> void:
	call_deferred("run_checks")
func frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame
		await process_frame
func check(ok: bool,label: String) -> void:
	if ok: print("PASS: "+label)
	else:
		failures += 1
		push_error("FAIL: "+label)
func run_checks() -> void:
	var intro: Node = load("res://scenes/intro/MarviIntro.tscn").instantiate()
	check(intro.next_scene_path=="res://scenes/levels/Level2_Marvi.tscn","Standalone Marvi intro leads to the castle")
	intro.free()
	change_scene_to_file("res://Levels/Castle_Level.tscn")
	await scene_changed
	await frames(5)
	var level: Node2D = current_scene
	var watchman: CharacterBody2D = level.get_node("Guards/DoorWatchman")
	check(watchman.kind=="pagri" and watchman.stationary and watchman.facing==-1,"Authored lower-door watchman is a pagri guard facing the doorway")
	for guard: CharacterBody2D in level.guards:
		guard.set_physics_process(false)
	level.player.position=Vector2(123,-19)
	level.player.velocity=Vector2.ZERO
	await frames(8)
	check(watchman.can_takedown(level.player),"Marvi can approach the watchman's exposed back")
	watchman.knock_down()
	check(level.get_node("CluePage").visible,"Watchman takedown drops a visible clue page")
	level._choose_interaction()
	check(level.target==level.get_node("CluePage"),"Dropped page offers read interaction")
	level.interact()
	check(level.clue_page_collected and level.modal_open and paused,"Reading the page opens the book and pauses the castle")
	check(level.clue_viewer.clue_lines[0].text.contains("Gold"),"Page displays the ordered named colour clue")
	check(level.clue_viewer.clue_mode and not level.clue_viewer.confirm.visible and not level.colour_book.visible,"Collected page contains only the clue, with no lock controls")
	level.clue_viewer.close_book()
	check(not paused and not level.modal_open,"Closing the page resumes the castle")
	check(not level.status.text.contains("HIDDEN"),"Hidden status overlay is absent")
	check(level.clue_button.visible,"Collected page exposes the persistent Page / Tab option")
	level.clue_button.pressed.emit()
	check(level.clue_viewer.visible and paused,"Page option reopens the clue away from the door")
	level.clue_viewer.enter_colour(0)
	level.clue_viewer.submit()
	check(level.clue_viewer.entered.is_empty() and not level.clue_viewer.locked,"Clue viewer cannot enter seals or unlock anything")
	level.clue_viewer.close_book()
	level._open_book(false)
	level._unlock_door()
	check(not level.colour_book.visible and not level.finished,"Lock entry and unlocking are blocked away from the door")
	level.player.position=Vector2(752,-19)
	level.player.velocity=Vector2.ZERO
	await frames(5)
	level._choose_interaction()
	check(level.target==level.get_node("CastleDoor") and level.prompt.caption.text=="Unlock door","Marked bottom-right doorway offers the unlock interaction")
	level.interact()
	var book: Control = level.colour_book
	check(book.visible and not book.clue_mode and not book.clue_lines[0].visible,"Door interaction opens a separate lock-only view")
	var safe_paper := Rect2(560,120,800,800)
	check([book.confirm,book.undo_button,book.close_button,book.page_button].all(func(control):return safe_paper.encloses(control.get_rect())),"All lock controls stay comfortably inside the paper border")
	check(book.page_button.text.is_empty() and level.clue_button.text.is_empty(),"Clue shortcuts use page icons instead of text buttons")
	book.enter_colour(3)
	book.enter_colour(0)
	book.clue_requested.emit()
	check(level.clue_viewer.visible and book.entered==[3,0] and paused,"Opening the clue from the lock preserves entered seals")
	level.clue_viewer.close_book()
	check(book.visible and paused and book.is_processing_input(),"Closing the nested clue returns to the lock with its pause and input intact")
	book.undo()
	book.undo()
	for i: int in [0,0,0,0]: book.enter_colour(i)
	book.submit()
	check(not book.locked and book.entered.is_empty() and book.caption.text.contains("try again"),"Wrong colour order retries without leaving the castle")
	book.close_book()
	book.present(false,false)
	for i: int in book.CODE: book.enter_colour(i)
	book.submit()
	check(not book.locked and book.caption.text.contains("page first"),"Door requires collecting the guard's clue")
	book.close_book()
	level._open_book(false)
	for i: int in book.CODE: book.enter_colour(i)
	book.submit()
	check(book.locked,"Correct sequence releases the lock")
	await create_timer(2.2).timeout
	await frames(5)
	check(current_scene.scene_file_path=="res://Levels/vikram_main_level.tscn","Solved door returns to the jungle scene")
	var encounter: Node = current_scene.get_node("BetalTreeEncounter")
	check(encounter.story_index==1 and encounter.phase=="question_invitation" and encounter.marvi_castle_completed,"Return begins with Betal's spoken-style invitation before the question")
	check(encounter.question_panel.dialogue_box.visible and not encounter.question_panel.question_page.visible and encounter.question_panel.response.text=="Now answer the question, king.","Invitation uses the same Betal dialogue box as correct/wrong verdicts")
	await create_timer(0.7).timeout
	encounter.question_panel.finish_verdict()
	await frames(2)
	check(encounter.phase=="question" and encounter.question_panel.question_page.visible,"Continuing Betal's dialogue opens the second question page")
	check(encounter.question_panel.visible and current_scene.player.carrying_betal,"Question book and carried Betal are restored")
	encounter._release_question_pause()
	# Verify story-hosted return preserves the existing forest, rather than restarting.
	var forest: Node2D = current_scene
	encounter.phase="story"
	encounter.story_index=1
	encounter.marvi_castle_completed=false
	encounter._on_sequence_finished("marvi_intro")
	await frames(5)
	check(current_scene.scene_file_path=="res://Levels/Castle_Level.tscn" and root.has_node("MarviJourney"),"Finishing the hosted Marvi intro enters the castle")
	root.get_node("MarviJourney").return_from_castle(current_scene)
	await frames(6)
	check(current_scene==forest and encounter.phase=="question_invitation" and encounter.story_index==1,"Castle completion resumes the same forest with Betal's invitation to question two")
	encounter._release_question_pause()
	print("CASTLE PUZZLE CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
