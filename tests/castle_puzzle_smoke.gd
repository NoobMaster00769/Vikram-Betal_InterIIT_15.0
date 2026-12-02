extends SceneTree
const Keys = preload("res://scripts/level/castle_elemental_keys.gd")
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
	check(paused and level.tutorial.visible, "Castle opens the guide before gameplay")
	await create_timer(0.42).timeout
	level.tutorial.flip(1)
	level.tutorial.flip(1)
	check(level.tutorial.locked and level.tutorial.page == 0, "Rapid clicks cannot skip the page turn")
	await create_timer(0.54).timeout
	check(level.tutorial.page == 1 and level.tutorial.preview.guard.sprite_frames == level.get_node("Guards/StairPatrol").sprite.sprite_frames, "Second page previews a helmeted guard")
	level.tutorial.flip(1)
	await create_timer(0.54).timeout
	check(level.tutorial.page == 2 and level.tutorial.counter.text == "3 / 4", "Third page presents cover and detection")
	var gallery: Control = level.tutorial.cover_gallery
	check(gallery.is_visible_in_tree() and gallery.get_child_count() == 5 and gallery.get_child_count() == level.wells.size(), "The hiding page shows all five authored cover objects")
	var hide_layer: TileMapLayer = level.get_node("Hide")
	for index in gallery.get_child_count():
		var art := gallery.get_child(index) as TileMapLayer
		check(art.tile_set == hide_layer.tile_set and art.get_used_cells().size() == level.cover_cells[index].size() and not art.collision_enabled, "Cover image %d uses the level's original tiles" % (index + 1))
	level.tutorial.flip(1)
	await create_timer(0.54).timeout
	check(level.tutorial.page == 3 and level.tutorial.heading.text == "Levers & Barrels", "Fourth page introduces the lever and barrel trap")
	check(not gallery.visible, "The cover gallery appears only on the hiding page")
	level.tutorial.previous_button.pressed.emit()
	check(level.tutorial.locked and level.tutorial.book_art.texture == level.tutorial.flip_right[0] and not level.tutorial.page_content.visible, "Back starts the bundled right-flip frames without showing stale content")
	await create_timer(0.54).timeout
	check(level.tutorial.page == 2 and level.tutorial.page_content.visible, "Back reveals the previous lesson after the flip")
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	check(not paused and not level.tutorial_button.visible, "Closing the first guide resumes gameplay and starts the flight")
	await create_timer(0.9).timeout
	check(level.tutorial_button.visible, "The guide lands in its HUD slot")
	check(level.tutorial_button.get_node("TutorialShortcutHint").text == "Press Alt\nto open", "The tome shows its Alt shortcut")
	var alt := InputEventKey.new()
	alt.keycode = KEY_ALT
	alt.pressed = true
	Input.parse_input_event(alt)
	await process_frame
	check(paused and level.tutorial.visible, "Alt reopens the Castle guide")
	check(level.tutorial.get_node("TutorialCloseHint").is_visible_in_tree(), "The open guide displays its close shortcut during the opening animation")
	var release := InputEventKey.new()
	release.keycode = KEY_ALT
	Input.parse_input_event(release)
	Input.parse_input_event(alt)
	await process_frame
	while level.tutorial.closing:
		await process_frame
	check(not paused and not level.tutorial.visible, "A second Alt press closes the Castle guide and resumes gameplay")
	var watchman: CharacterBody2D = level.get_node("Guards/DoorWatchman")
	check(watchman.kind=="pagri" and watchman.stationary and watchman.facing==-1,"The stationary clue carrier is a pagri guard")
	var exit_patrol: CharacterBody2D = level.get_node("Guards/LowerPatrol")
	check(exit_patrol.kind=="helmet" and not exit_patrol.stationary and exit_patrol.point_a==Vector2(380,-18) and exit_patrol.point_b==Vector2(510,-18),"The helmet guard patrols the original route toward the exit")
	check(exit_patrol.sprite.sprite_frames.get_frame_texture("walk",0).atlas.resource_path.ends_with("guard_helmet.png"),"The roaming exit guard uses helmet artwork")
	for guard: CharacterBody2D in level.guards:
		guard.set_physics_process(false)
	level.player.position=Vector2(123,-19)
	level.player.velocity=Vector2.ZERO
	await frames(8)
	check(watchman.can_takedown(level.player),"Marvi can approach the clue carrier from behind")
	level._choose_interaction()
	check(level.target==watchman,"The clue carrier offers a quiet takedown")
	level.interact()
	await frames(55)
	check(watchman.resting and level.get_node("CluePage").visible,"The quiet takedown drops the clue")
	await create_timer(0.4).timeout
	level._choose_interaction()
	check(level.target==level.get_node("CluePage"),"Dropped page offers read interaction")
	var page: Node2D = level.target
	var origin: Vector2 = page.paper.get_global_transform_with_canvas().origin
	level.interact()
	var hud: CanvasLayer = level.veil.get_parent()
	var proxy: Sprite2D = hud.get_node("FlyingCluePage")
	check(proxy.get_global_transform_with_canvas().origin.is_equal_approx(origin) and not page.visible,"Flying paper starts at the visible world pickup")
	check(page.get_child_count()==1,"Only the folded parchment is visible at the pickup")
	await create_timer(0.3).timeout
	var destination: Vector2 = level.clue_button.get_global_transform_with_canvas() * (level.clue_button.size*0.5)
	var midflight := proxy.get_global_transform_with_canvas().origin
	check(midflight.distance_to(origin)>0 and midflight.distance_to(destination)<origin.distance_to(destination),"Paper moves toward the top-right corner")
	await create_timer(0.4).timeout
	check(level.elemental_keys.size()==4 and not is_instance_valid(proxy) and level.clue_button.visible,"Paper arrival registers the keys and reveals the scroll icon")
	check(level.clue_button.visible and not level.clue_button.get_global_rect().intersects(level.tutorial_button.get_global_rect()),"Scroll and tutorial icons stay in separate HUD slots")
	check(level.tutorial_button.global_position.x > level.clue_button.global_position.x, "The tutorial owns the rightmost HUD slot")
	check(level.clue_button.get_node("PasskeyShortcutHint").is_visible_in_tree(), "Tab keycap sits beneath the passkey icon")
	check(not hud.has_node("ElementalKeySlots"),"The HUD has no elemental key icons")
	await create_timer(0.25).timeout
	check(level.clue_page_collected and level.modal_open and paused and level.clue_viewer.visible,"The passkey opens automatically after its first pickup")
	check(level.clue_viewer.reopen_hint.visible and level.clue_viewer.reopen_hint.text=="Press Tab to open again","First view explains how to reopen the passkey")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	check(not level.clue_button.visible and not level.tutorial_button.visible,"The HUD shortcut hides while the passkey is open")
	var sequence: Array[int] = level.lock_sequence.duplicate()
	var sorted_sequence := sequence.duplicate()
	sorted_sequence.sort()
	check(sorted_sequence == Keys.Element.values(), "The randomized passkey uses each element once")
	var clue_text := sequence.map(func(index): return Keys.NAMES[index])
	check(level.clue_viewer.heading.text=="Elemental Passkey" and level.clue_viewer.clue_lines.map(func(line):return line.text)==clue_text,"The passkey shows this run's order without numbering")
	check(level.clue_viewer.clue_mode and not level.clue_viewer.undo_button.visible and not level.key_book.visible,"Collected page contains only the clue, with no lock controls")
	level.clue_viewer.close_book()
	await frames(2)
	check(not paused and not level.modal_open,"Closing the page resumes the castle")
	check(level.clue_button.visible and level.tutorial_button.visible,"Both HUD icons return when the clue closes")
	check(level.clue_viewer.clue_lines.all(func(line):return line.text.is_empty()),"Closing the clue clears the displayed password")
	check(not level.status.text.contains("HIDDEN"),"Hidden status overlay is absent")
	level.clue_button.grab_focus()
	Input.parse_input_event(tab)
	await process_frame
	check(level.clue_viewer.visible and paused and not level.clue_viewer.reopen_hint.visible,"Tab reopens the clue without repeating the first-view hint")
	check(level.clue_viewer.clue_lines.map(func(line): return line.text) == clue_text, "Reopening the clue keeps this run's password")
	Input.parse_input_event(tab)
	await process_frame
	check(not paused and not level.clue_viewer.visible, "Tab toggles the focused passkey view closed")
	level.open_clue_page()
	level.clue_viewer.enter_key(Keys.Element.AGNI)
	check(level.clue_viewer.entered.is_empty() and not level.clue_viewer.locked,"Clue viewer cannot enter keys or unlock anything")
	level.clue_viewer.close_book()
	level._open_lock()
	level._unlock_door()
	check(not level.key_book.visible and not level.finished,"Lock entry and unlocking are blocked away from the door")
	level.player.position=Vector2(752,-19)
	level.player.velocity=Vector2.ZERO
	await frames(5)
	level._choose_interaction()
	check(level.target==level.get_node("CastleDoor") and level.prompt.caption.text=="Unlock door","Marked bottom-right doorway offers the unlock interaction")
	level.interact()
	var book: Control = level.key_book
	check(book.visible and not book.clue_mode and not book.clue_lines[0].visible,"Door interaction opens a separate lock-only view")
	check(book.heading.text=="Elemental Lock","The gate puzzle uses the Elemental Lock heading")
	check(book.clue_lines.all(func(line):return line.text.is_empty()) and book.entered.is_empty() and book.undo_button.disabled,"The lock opens with empty sockets and no password")
	var safe_paper := Rect2(560,120,800,800)
	check([book.undo_button,book.close_button,book.page_button].all(func(control):return safe_paper.encloses(control.get_rect())),"All lock controls stay comfortably inside the paper border")
	check(book.page_button.get_script()==level.clue_button.get_script(),"The lock uses the scroll shortcut")
	for i in range(Keys.ICONS.size()):
		var key_button: Button = book.key_buttons[i]
		check(book.key_icons[i].texture==Keys.ICONS[i] and key_button.text==Keys.NAMES[i] and key_button.get_theme_stylebox("normal") is StyleBoxEmpty,Keys.NAMES[i]+" uses an unnumbered stone icon without a box")
		check(key_button.get_theme_color("font_hover_color")==key_button.get_theme_color("font_color"),Keys.NAMES[i]+" keeps the same label color on hover")
	check(is_equal_approx(book.undo_button.get_rect().get_center().x, book.LOCK_CENTER.x) and not book.get_children().any(func(node): return node is Button and node.text == "Unlock"), "Undo is centered and the lock has no Unlock button")
	check(not level.clue_button.get_parent().has_node("ElementalKeySlots"),"Stone icons stay inside the lock and clue")
	book.key_buttons[Keys.Element.VAYU].pressed.emit()
	book.enter_key(Keys.Element.AGNI)
	check(book.entry_labels[0].text=="Vayu" and book.entry_labels[1].text=="Agni" and book.stamp_left>0,"Inserted keys show their names and animate into the sockets")
	book.page_button.pressed.emit()
	check(level.clue_viewer.visible and book.entered==[Keys.Element.VAYU,Keys.Element.AGNI] and paused,"Opening the clue from the lock preserves entered keys")
	level.clue_viewer.close_book()
	check(book.visible and paused and book.is_processing_input(),"Closing the nested clue returns to the lock with its pause and input intact")
	book.undo()
	book.undo()
	for i in range(4): book.enter_key(Keys.Element.AGNI)
	check(not book.locked and book.entered.is_empty() and book.undo_button.disabled and book.caption.text.to_lower().contains("try again"),"The fourth wrong key resets the order without leaving the castle")
	check(book.reject_left>0 and book.rejected_keys.size()==4,"The rejected keys flash together as the lock rattles")
	book.close_book()
	book.present(false,false,sequence,level.elemental_keys)
	for i: int in sequence: book.enter_key(i)
	check(not book.locked and book.entered.is_empty() and book.caption.text.contains("watchman's page"),"Door requires collecting the guard's clue")
	book.close_book()
	level._open_lock()
	for i: int in sequence.slice(0, -1): book.enter_key(i)
	check(not book.locked and book.entered.size() == 3, "The lock waits for the last key")
	book.key_buttons[sequence[-1]].pressed.emit()
	check(book.locked and book.caption.text == "Unlocked.", "The last correct key immediately releases the lock")
	level.open_clue_page()
	check(not level.clue_viewer.visible, "The clue cannot interrupt the unlock")
	await create_timer(0.2).timeout
	check(book.unlock_progress>0 and book.undo_button.disabled,"The shackle animates while the solved lock ignores further input")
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
	var panel: Control = encounter.question_panel
	check(panel.locked and not panel.page_content.visible and panel.book_art.texture == panel.BOOK_OPENING.FRAMES[0], "The question starts with the closed book")
	await create_timer(0.45).timeout
	check(not panel.locked and panel.page_content.visible and panel.book_art.texture == panel.BOOK_OPENING.FRAMES.back() and panel.buttons[0].has_focus(), "The book opens and focuses the first answer while gameplay is paused")
	encounter._release_question_pause()
	# Verify story-hosted return preserves the existing forest, rather than restarting.
	var forest: Node2D = current_scene
	encounter.busy = false
	encounter.marvi_castle_completed = false
	encounter._start_story()
	await create_timer(0.7).timeout
	check(encounter.phase == "story_invitation" and not paused and not encounter.question_panel.continue_button.visible and not encounter.cutscene.playing, "Betal introduces the second tale without pausing or a prompt")
	await create_timer(2.5).timeout
	check(encounter.cutscene.playing and encounter.cutscene.sequence_id == "marvi_intro", "Marvi's cutscene follows Betal's dialogue")
	encounter.cutscene.stop()
	encounter._on_sequence_finished("marvi_intro")
	await frames(5)
	check(current_scene.scene_file_path=="res://Levels/Castle_Level.tscn" and root.has_node("MarviJourney"),"Finishing the hosted Marvi intro enters the castle")
	root.get_node("MarviJourney").return_from_castle(current_scene)
	await frames(6)
	check(current_scene==forest and encounter.phase=="question_invitation" and encounter.story_index==1,"Castle completion resumes the same forest with Betal's invitation to question two")
	encounter._release_question_pause()
	print("CASTLE PUZZLE CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
