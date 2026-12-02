extends SceneTree
## Synthetic joypad events exercise the real input path without requiring hardware.
var failures := 0
var devices: Node
var preferences: Node
var original: Dictionary
var effects: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func frames(count := 3) -> void:
	for i in count:
		await process_frame
		await physics_frame

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	failures += int(not ok)

func pad_event(button: int, pressed := true, device := 0) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = pressed
	return event

func tap(button: int) -> void:
	Input.parse_input_event(pad_event(button))
	await frames(1)
	Input.parse_input_event(pad_event(button, false))
	await frames(3)

func stick(axis: int, strength: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = strength
	Input.parse_input_event(event)

func virtual_controller() -> void:
	preferences.values.input_mode = "Auto"
	preferences.values.controller_guid = ""
	devices.active_device = 0
	devices._rebuild_bindings()
	devices._set_controller_active(true)
	devices._refresh_prompts()

func find_button(parent: Node, title: String) -> Button:
	for button in parent.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text == title: return button
	return null

func _run() -> void:
	devices = root.get_node("InputDevices")
	preferences = root.get_node("Preferences")
	original = preferences.values.duplicate()
	preferences.values.reduced_motion = true
	if "--capture" in OS.get_cmdline_user_args():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.size = Vector2i(1280, 720)
	preferences.values.controller_prompts = "Xbox"
	preferences.values.vibration_enabled = true
	preferences.values.vibration_strength = 0.75
	print("Physical controllers detected: ", Input.get_connected_joypads())
	virtual_controller()
	var logical_alt := InputEventKey.new()
	logical_alt.keycode = KEY_ALT
	logical_alt.pressed = true
	check(logical_alt.is_action_pressed("tutorial_book"), "Keyboard shortcut actions preserve logical key events")
	check(InputMap.action_get_events("vikram_attack").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_X), "Attack has a controller binding")
	check(not devices.accepts(pad_event(JOY_BUTTON_A, true, 2)), "Unselected controllers cannot operate raw puzzle handlers")
	for family in ["Xbox", "PlayStation", "Nintendo"]:
		preferences.values.controller_prompts = family
		devices._refresh_prompts()
		var south: String = devices.button_name(JOY_BUTTON_A)
		var attack: String = devices.button_name(JOY_BUTTON_X)
		check(devices.adapt_text("Space · Jump") == south + " · Jump" and devices.adapt_text("Left click · Parry") == attack + " · Parry", family + " prompts use physical button positions")
		check(devices.adapt_text("E · Interact") == devices.button_name(JOY_BUTTON_Y) + " · Interact", family + " interaction prompts")
	preferences.values.controller_prompts = "Xbox"
	devices._refresh_prompts()
	check(devices.adapt_text("Enter the tale and answer Betal") == "Enter the tale and answer Betal", "Prompt updates preserve story prose")
	change_scene_to_file("res://scenes/menu/MainMenu.tscn")
	await frames(5)
	var menu: Control = current_scene
	find_button(menu, "Settings").grab_focus()
	await tap(JOY_BUTTON_A)
	check(menu.section == "Settings", "Controller confirm opens Settings through GUI input")
	find_button(menu, "Input").grab_focus()
	await tap(JOY_BUTTON_A)
	check(menu.settings_tab == "Input" and menu.page.get_node("SettingsInput").is_visible_in_tree(), "Controller preferences are reachable with the controller")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(menu.settings_tab == "Audio", "Right shoulder cycles settings categories with wraparound")
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	check(menu.settings_tab == "Input", "Left shoulder cycles settings categories backwards")
	var focus_before := root.gui_get_focus_owner()
	stick(JOY_AXIS_LEFT_Y, 0.25)
	await frames(3)
	stick(JOY_AXIS_LEFT_Y, 0.0)
	await frames(3)
	check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner() != focus_before, "Quarter-travel left stick navigates controller settings")
	var highlighted: Array = menu.canvas.find_children("*", "Button", true, false).filter(func(button): return button.has_meta("menu_marker") and button.get_meta("menu_marker").is_visible_in_tree())
	check(highlighted.size() <= 1 and highlighted.all(func(button): return button.has_focus()), "Only the current menu selection shows its focus marker")
	root.gui_get_focus_owner().release_focus()
	devices._recover_focus()
	check(root.gui_get_focus_owner() is BaseButton or root.gui_get_focus_owner() is Slider, "Focus recovery skips accessibility-only labels")
	var moves := [0]
	var track_focus: Callable = func(_control: Control): moves[0] += 1
	root.gui_focus_changed.connect(track_focus)
	stick(JOY_AXIS_LEFT_Y, 0.25)
	await frames(5)
	preferences.values.vibration_strength = 0.5
	preferences.changed.emit("vibration_strength")
	await frames(33)
	stick(JOY_AXIS_LEFT_Y, 0.0)
	await frames(3)
	root.gui_focus_changed.disconnect(track_focus)
	check(moves[0] >= 2, "Holding the left stick repeats navigation across settings changes")
	focus_before = root.gui_get_focus_owner()
	await tap(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner() != focus_before, "D-pad navigates the controller settings")
	menu._show("Controls")
	await frames(5)
	check(menu.page.get_node("ControlsVikram/ControlBinding3").text == "X", "Baked controls page changes to the active controller")
	var keyboard := InputEventKey.new()
	keyboard.physical_keycode = KEY_F10
	keyboard.pressed = true
	Input.parse_input_event(keyboard)
	await frames()
	check(not devices.controller_active and menu.page.get_node("ControlsVikram/ControlBinding3").text == "Left mouse", "Keyboard use restores the original keyboard and mouse prompts")
	keyboard.pressed = false
	Input.parse_input_event(keyboard)
	stick(JOY_AXIS_LEFT_X, 0.04)
	await frames()
	check(not devices.controller_active and not Input.is_action_pressed("vikram_right"), "Stick drift does not switch prompts or move the player")
	stick(JOY_AXIS_LEFT_X, 0.0)
	virtual_controller()
	if "--capture" in OS.get_cmdline_user_args():
		menu.settings_tab = "Input"
		menu._show("Settings")
		await frames(10)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://output/controller-settings.png")
		menu._show("Controls")
		await frames(10)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://output/controller-controls.png")
		preferences.values = original
		menu.queue_free()
		await frames(3)
		quit(0)
		return
	change_scene_to_file("res://Levels/vikram_main_level.tscn")
	await frames(8)
	var hud: Node = current_scene.get("tutorial_hud")
	if hud != null and hud.book.visible:
		check("Left stick" in hud.book.preview.controls.text, "Animated tutorial prompts follow the active device every frame")
		await tap(JOY_BUTTON_LEFT_SHOULDER)
		check(not hud.book.visible and not paused, "Left shoulder closes the tutorial and restores gameplay")
	await frames(25)
	var player: CharacterBody2D = current_scene.player
	await tap(JOY_BUTTON_B)
	check(not paused and not is_instance_valid(root.get_node("PauseMenu").menu), "B never opens the gameplay pause menu")
	var start := player.position.x
	stick(JOY_AXIS_LEFT_X, 1.0)
	await frames(12)
	stick(JOY_AXIS_LEFT_X, 0.0)
	check(player.position.x > start + 2, "Analog stick drives gameplay movement")
	await frames(15)
	await tap(JOY_BUTTON_A)
	check(player.velocity.y < 0 or not player.is_on_floor(), "South button jumps")
	await frames(60)
	await tap(JOY_BUTTON_X)
	check(player.attack_left > 0, "West button attacks")
	await frames(70)
	player.dash_enabled = true
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(player.dash_left > 0, "Right shoulder performs the gameplay dash")
	await frames(60)
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	check(hud != null and hud.book.visible and paused, "Left shoulder reopens the tutorial through its controller shortcut")
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	check(not paused, "The reopened tutorial closes cleanly")
	stick(JOY_AXIS_LEFT_X, 1.0)
	await frames(2)
	devices._connection_changed(0, false)
	await frames(5)
	var pause := root.get_node("PauseMenu")
	check(paused and is_instance_valid(pause.menu), "Disconnecting the active controller opens the pause book")
	check(not Input.is_action_pressed("vikram_right") and not devices.controller_active, "Disconnect clears held movement and restores keyboard prompts")
	devices._connection_changed(0, true)
	await frames()
	check(paused, "Reconnection never resumes the game automatically")
	pause.resume()
	virtual_controller()
	change_scene_to_file("res://Levels/Castle_Level.tscn")
	await frames(6)
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	await frames(5)
	Input.parse_input_event(pad_event(JOY_BUTTON_LEFT_STICK))
	await frames(2)
	check(current_scene.player.sneaking, "Stick press holds Marvi's sneak action")
	Input.parse_input_event(pad_event(JOY_BUTTON_LEFT_STICK, false))
	current_scene.clue_seen = true
	current_scene.clue_page_collected = true
	current_scene.clue_in_flight = false
	current_scene.veil.modulate.a = 0
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(current_scene.clue_viewer.visible and paused, "Right shoulder opens the collected castle clue")
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(not current_scene.clue_viewer.visible and not paused, "Right shoulder closes the clue without reopening it")
	change_scene_to_file("res://scenes/menu/MainMenu.tscn")
	await frames(5)
	virtual_controller()
	var mandala: Control = load("res://scenes/minigames/mandala.tscn").instantiate()
	mandala.pause_level_while_open = false
	root.add_child(mandala)
	await frames(5)
	var opening := mandala.get_node_or_null("BookOpening")
	if opening != null: opening.finish()
	mandala.board_area.grab_focus()
	mandala._selected_cell = Vector2i.ZERO
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check(mandala._selected_cell == Vector2i(1, 0), "D-pad selects a mandala tile")
	var orientation: int = mandala.tile_steps[1]
	await tap(JOY_BUTTON_A)
	check(mandala.tile_steps[1] == posmod(orientation + 1, 4), "Controller confirm rotates the selected mandala tile")
	await frames(50)
	mandala.queue_free()
	await frames()
	var chess: Control = load("res://scenes/minigames/chess.tscn").instantiate()
	chess.pause_level_while_open = false
	root.add_child(chess)
	await frames(5)
	opening = chess.get_node_or_null("BookOpening")
	if opening != null: opening.finish()
	chess.start(0)
	chess.grab_focus()
	var king: Vector2i = chess._raja
	await tap(JOY_BUTTON_DPAD_UP)
	check(chess._controller_cell == king + Vector2i.UP, "D-pad moves the chess target from the king's square")
	chess._enemies.clear()
	chess._rebuild_board_state()
	await tap(JOY_BUTTON_A)
	check(chess._raja == king + Vector2i.UP, "Controller confirm commits a legal chess move")
	await frames(40)
	chess.queue_free()
	await frames()
	var rhythm: Control = load("res://scenes/minigames/NachiketaRhythm.tscn").instantiate()
	root.add_child(rhythm)
	await frames(5)
	opening = rhythm.get_node_or_null("BookOpening")
	if opening != null: opening.finish()
	rhythm._start_round()
	for lane in range(4):
		await tap(devices.RHYTHM_BUTTONS[lane])
		check(rhythm.press_left[lane] > 0, "Rhythm face button operates lane %d" % lane)
	check(not is_instance_valid(pause.menu) and rhythm.phase == rhythm.Phase.PLAY, "Rhythm face buttons never activate menu actions during play")
	await tap(JOY_BUTTON_START)
	check(is_instance_valid(pause.menu) and rhythm.process_mode == Node.PROCESS_MODE_DISABLED, "Menu button pauses and freezes an active rhythm trial")
	pause.resume()
	rhythm.queue_free()
	await frames()
	devices.haptic_played.connect(func(cue: String, _weak: float, _strong: float, _duration: float): effects.append(cue))
	devices.stop_haptics()
	devices.pulse("hurt")
	devices.pulse("focus")
	check(effects == ["hurt"], "Damage rumble has priority over menu focus ticks")
	devices.stop_haptics()
	devices.pulse("desert_hurt")
	devices.pulse("hit")
	check(effects == ["hurt", "desert_hurt"], "Desert damage rumble plays ahead of attack feedback")
	devices.stop_haptics()
	preferences.values.vibration_enabled = false
	devices.pulse("desert_hurt")
	check(effects == ["hurt", "desert_hurt"], "Disabling vibration silences desert damage feedback")
	preferences.values.input_mode = "Keyboard"
	devices._resolve_device()
	check(not devices.controller_active and not InputMap.action_get_events("ui_accept").any(func(e): return e is InputEventJoypadButton), "Keyboard mode removes controller menu bindings")
	preferences.values = original
	devices._resolve_device()
	paused = false
	if current_scene != null:
		current_scene.queue_free()
		await frames()
	print("GAMEPAD SUPPORT: %d failures" % failures)
	quit(1 if failures else 0)


