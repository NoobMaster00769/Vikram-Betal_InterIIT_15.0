extends SceneTree
## --headless --path . --script res://tests/pause_menu_smoke.gd
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func frames(count := 3) -> void:
	for i in range(count):
		await process_frame
		await physics_frame

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
	else:
		print("PASS: " + message)

func escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	Input.parse_input_event(event)
	event = InputEventKey.new()
	event.keycode = KEY_ESCAPE
	Input.parse_input_event(event)

func _run() -> void:
	var preferences := root.get_node("Preferences")
	var reduced_before: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = true
	var pause := root.get_node("PauseMenu")
	var cursor := root.get_node("GameplayCursor")
	for path in ["mandala", "NachiketaRhythm", "chess"]:
		var game: Control = load("res://scenes/minigames/%s.tscn" % path).instantiate()
		paused = true
		root.add_child(game)
		if path == "NachiketaRhythm":
			game._start_round()
			game._process(-game.elapsed)
			await frames()
		escape()
		await frames()
		check(is_instance_valid(pause.menu) and game.process_mode == Node.PROCESS_MODE_DISABLED, "Escape opens the level pause book and freezes " + path)
		var frozen_time: float = game.elapsed if path == "NachiketaRhythm" else 0.0
		if path == "NachiketaRhythm":
			await create_timer(0.15).timeout
			check(game.elapsed == frozen_time, "Pause freezes the rhythm clock")
			check(game.timeline.stream_paused or not game.timeline.playing, "Pause silences the rhythm soundtrack")
		escape()
		await frames()
		check(not is_instance_valid(pause.menu) and paused and game.can_process() and game.visible, "Resume restores the minigame and preserves the host pause for " + path)
		if path == "NachiketaRhythm":
			await create_timer(0.15).timeout
			# The soundtrack clock follows real mixer time, even under --fixed-fps.
			OS.delay_msec(120)
			await frames(3)
			check(game.elapsed > frozen_time and game.timeline.playing and not game.timeline.stream_paused, "Resume restarts the rhythm clock and soundtrack from the paused round")
		game.queue_free()
		await frames()
	paused = false
	for path in pause.PLAYABLE.slice(1, 5):
		change_scene_to_file(path)
		await frames(5)
		var tutorial: Control = current_scene.get("tutorial")
		var forest_hud: Node = current_scene.get("tutorial_hud")
		if forest_hud != null:
			tutorial = forest_hud.book
		if tutorial != null and tutorial.visible:
			check(cursor._show_cursor(), "The tutorial shows the cursor")
			escape()
			await frames()
			check(not paused and not tutorial.visible, "Escape closes the entry guide before pausing " + path)
		check(not cursor._show_cursor(), "Gameplay hides the cursor with the guide closed")
		escape()
		await frames()
		check(paused and is_instance_valid(pause.menu), "Escape pauses " + path)
		if not is_instance_valid(pause.menu):
			continue
		check(cursor._show_cursor(), "The pause menu shows the cursor")
		var player: Node2D = current_scene.get("player")
		var position_before := player.position
		Input.action_press("vikram_right")
		await frames(10)
		Input.action_release("vikram_right")
		check(player.position == position_before, "Gameplay remains frozen while the book is open")
		var book: Control = pause.menu
		check(book.scene_file_path == pause.MENU_PATH, "Pause uses the main menu's book scene")
		check(book.page.get_node("Journey/TheChronicle").text == "A quiet moment" and book.page.get_node("Journey/BeginTheTale").text == "Resume the tale", "The shared layout keeps the pause copy")
		book.page.get_node("Journey/Settings").pressed.emit()
		await frames(15)
		check(paused and book.section == "Settings", "Settings work while gameplay is paused")
		if DisplayServer.get_name() != "headless" and path == pause.PLAYABLE[1]:
			for category: String in ["Audio", "Display", "Comfort"]:
				book.settings_tab = category
				book._show("Settings")
				await frames(15)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("user://settings-" + category.to_lower() + "-preview.png")
			book.settings_tab = "Audio"
		escape()
		await frames(15)
		check(paused and book.section == "Journey", "Escape returns from settings without resuming")
		book._show("Controls")
		await frames(15)
		check(book.find_children("ControlBinding*", "Label", true, false).filter(func(label: Label): return label.is_visible_in_tree()).size() >= 5, "Controls display the selected tale's bindings")
		if path == pause.PLAYABLE[1]:
			for tale: String in ["Vikram", "Nachiketa", "Marvi", "Pabuji"]:
				book.controls_tale = tale
				book._show("Controls")
				await frames(15)
				check(book.find_children("ControlBinding*", "Label", true, false).filter(func(label: Label): return label.is_visible_in_tree()).size() == (6 if tale in ["Vikram", "Nachiketa"] else 5), "Tale controls: " + tale)
				check(book.page.get_node("ControlsVikram/ControlBindingDash").is_visible_in_tree() == (tale == "Vikram"), "Left Shift dash appears only in Vikram's controls")
				if DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("user://controls-" + tale.to_lower() + "-preview.png")
		book.controls_tale = "Nachiketa"
		book._show("Controls")
		await frames(15)
		if DisplayServer.get_name() != "headless" and path == pause.PLAYABLE[1]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://controls-preview.png")
		escape()
		await frames(15)
		book._confirm_quit()
		check(is_instance_valid(book.modal) and paused, "Leaving the journey requires confirmation")
		if DisplayServer.get_name() != "headless" and path == pause.PLAYABLE[1]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://confirmation-preview.png")
		escape()
		await frames()
		check(not is_instance_valid(book.modal) and paused, "Escape dismisses the confirmation")
		if DisplayServer.get_name() != "headless" and path == pause.PLAYABLE[1]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://pause-preview.png")
		escape()
		await frames()
		check(not paused and not is_instance_valid(pause.menu), "Escape resumes and removes the pause book")
		check(not cursor._show_cursor(), "Returning to gameplay hides the cursor again")
		paused = true
		escape()
		await frames()
		check(paused and not is_instance_valid(pause.menu), "An existing story pause is preserved")
		paused = false
	# Confirm returning disposes the pause book and all retained journey state.
	var coordinator := load("res://scripts/level/pabuji_journey.gd").new() as Node
	var retained_forest := Node2D.new()
	coordinator.suspended_forest = retained_forest
	root.add_child(coordinator)
	preferences.values.reduced_motion = false
	pause.open()
	check(pause.menu.paper_sound.playing, "Opening the pause book plays its paper cue")
	await create_timer(0.4).timeout
	check(not pause.menu.busy, "Opening animation completes while the scene is paused")
	pause.menu._show("Controls")
	await create_timer(0.85).timeout
	check(not pause.menu.busy and pause.menu.section == "Controls", "Animated page turns complete while paused")
	escape()
	await create_timer(0.8).timeout
	var resume_button: Button
	for button in pause.menu.page.find_children("*", "Button", true, false):
		if button.text == "Resume the tale":
			resume_button = button
	resume_button.pressed.emit()
	check(paused and pause.menu.busy and not pause.menu.page.visible, "Resume button begins closing the book before unpausing")
	var frozen_position: Vector2 = current_scene.player.position
	Input.action_press("vikram_right")
	await create_timer(0.1).timeout
	check(paused and current_scene.player.position == frozen_position, "Gameplay stays frozen during the closing animation")
	Input.action_release("vikram_right")
	await create_timer(0.35).timeout
	check(not paused and not is_instance_valid(pause.menu), "Resume button unpauses after the book closes")
	pause.open()
	await create_timer(0.4).timeout
	escape()
	await frames(1)
	check(paused and pause.menu.busy, "Escape also begins the closing animation")
	await create_timer(0.4).timeout
	check(not paused and not is_instance_valid(pause.menu), "Escape resumes after the book closes")
	pause.open()
	await create_timer(0.4).timeout
	pause.menu.page.get_node("Journey/CloseTheBook").pressed.emit()
	for button in pause.menu.modal.find_children("*", "Button", true, false):
		if button.text == "Main menu":
			button.pressed.emit()
			break
	await frames(2)
	check(pause.return_sound.playing and pause.return_sound.stream.resource_path == "res://assets/menu/sounds/paper.wav", "Confirming Main menu plays the paper cue across the scene change")
	await frames(20)
	check(not paused and current_scene.scene_file_path == pause.MENU_PATH, "Returning to main menu releases the pause")
	check(cursor._show_cursor(), "The main menu shows the cursor")
	check(not is_instance_valid(coordinator) and not is_instance_valid(retained_forest), "Returning releases the detached forest and its tale coordinator")
	preferences.values.reduced_motion = true
	await frames(30)
	escape()
	await frames()
	check(not is_instance_valid(pause.menu), "The main menu does not open a gameplay pause")
	current_scene._close_modal()
	current_scene._show("Controls")
	await frames(15)
	check(current_scene.section == "Controls", "Main menu shares the updated controls spread")
	if DisplayServer.get_name() != "headless":
		current_scene._show("Journey")
		await frames(15)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://main-menu-background-preview.png")
	preferences.values.reduced_motion = reduced_before
	print("PAUSE MENU CHECKS: %d failures" % failures)
	quit(1 if failures else 0)
