extends SceneTree
## Direct Godot checks; no exported game build is needed.
const STARTUP := "res://scenes/menu/Startup.tscn"
var failures := 0
var preferences: Node
var original_preferences: Dictionary

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		failures += 1
		push_error(message)

func make_menu(reduced: bool = false) -> Control:
	preferences.values.reduced_motion = reduced
	var menu: Control = load(STARTUP).instantiate()
	root.add_child(menu)
	await process_frame
	var splash := menu.get_node("MenuCanvas/StartupSplash")
	splash.set_process(false)
	return menu

func dispose(menu: Control) -> void:
	menu.queue_free()
	await process_frame
	await process_frame

func _run() -> void:
	preferences = root.get_node("Preferences")
	original_preferences = preferences.values.duplicate()
	var menu := await make_menu()
	var splash := menu.get_node("MenuCanvas/StartupSplash")
	check(menu.busy and not menu.page.visible, "Startup owns input while preparing the real menu")
	check(not splash.has_node("SkipCinematic"), "There is no visible Skip Intro button")
	check(splash.book_rig.sheets.size() == 16, "The book riffles through sixteen leaves")
	check(splash.book_rig.page_viewports.size() == 34, "All 32 illustrated sides and the two menu pages have their own print")
	var art_sources := {}
	var page_textures := {}
	for viewport: SubViewport in splash.book_rig.page_viewports:
		page_textures[viewport.get_texture().get_instance_id()] = true
		if viewport.has_meta("story_art"):
			art_sources[viewport.get_meta("story_art")] = true
	check(art_sources.size() == 32 and page_textures.size() == 34, "Every story side has a different primary illustration and a distinct printed texture")
	var all_reverse := true
	for sheet: MeshInstance2D in splash.book_rig.sheets:
		all_reverse = all_reverse and sheet.material.get_shader_parameter("direction") == -1.0
	check(all_reverse, "Every story leaf turns left to right toward the first page")
	splash._sample(3.0)
	check(splash.title_card.modulate.a > 0.95 and splash.experience_card.modulate.a > 0.95, "Title and device recommendation have a readable hold")
	splash._sample(6.8)
	check(splash.book_rig.visible and splash.book_rig.cover.visible and not splash.experience_card.modulate.a > 0.01, "The closed cover has its own hold after the device recommendation")
	splash._sample(9.18)
	var back_page: SubViewport = splash.book_rig.page_viewports[0]
	check(splash.book_rig.left_paper.texture == back_page.get_texture()
		and str(back_page.get_meta("story_art")).contains("finale/d_vikram_weary"),
		"The backward page turn exposes Vikram's victory first")
	splash._sample(9.95)
	var airborne := 0
	for sheet: MeshInstance2D in splash.book_rig.sheets:
		airborne += int(sheet.visible)
	check(airborne >= 3, "Several illustrated leaves are airborne during the fast riffle")
	check(splash.book_rig.left_paper.texture != splash.book_rig.left_texture and splash.book_rig.right_paper.texture != splash.book_rig.right_texture, "Both exposed stationary pages carry story illustrations")
	splash._sample(11.15)
	var last_story: SubViewport = splash.book_rig.page_viewports[31]
	check(splash.book_rig.right_paper.texture == last_story.get_texture()
		and str(last_story.get_meta("story_art")).contains("s06c_yama_buffalo"),
		"Yamraj is the last story illustration before the menu")
	splash._sample(11.36)
	check(splash.book_rig.position.is_equal_approx(Vector2.ZERO) and splash.book_rig.scale.is_equal_approx(Vector2.ONE), "The book lands exactly on the authored menu geometry")
	check(menu.page.visible and menu.page.modulate.a == 1.0, "The final printed menu becomes the identical live menu without losing its ink")
	splash.elapsed = 11.36
	splash._process(1.0)
	await process_frame
	check(not menu.busy and not menu.has_node("MenuCanvas/StartupSplash"), "Natural completion releases focus and removes the splash")
	check(is_instance_valid(menu.cinematic_book) and not menu.cinematic_book.visible, "The printed book is cached invisibly for the Begin transition")
	check(menu.page.visible and menu.book.visible and not is_instance_valid(menu.modal), "The completed menu is open and has no accidental dialog")
	await dispose(menu)

	# Input cannot shorten the title, cover, opening, or riffle. Held input
	# must never be forwarded to Begin the Tale at the natural handoff.
	for phase_time in [2.0, 6.8, 8.3, 10.0]:
		menu = await make_menu()
		splash = menu.get_node("MenuCanvas/StartupSplash")
		splash.elapsed = phase_time
		splash._sample(phase_time)
		var press := InputEventKey.new()
		press.keycode = KEY_ENTER
		press.pressed = true
		Input.parse_input_event(press)
		await process_frame
		splash._process(0.2)
		check(menu.busy and not splash._reveal_started and not splash._held.is_empty(), "Enter cannot skip startup at %.1f seconds" % phase_time)
		splash.elapsed = splash.DURATION
		splash._process(0.2)
		check(menu.busy, "Held Enter blocks menu activation after natural completion")
		var release := InputEventKey.new()
		release.keycode = KEY_ENTER
		Input.parse_input_event(release)
		await process_frame
		splash._process(0.2)
		await process_frame
		check(not menu.busy and menu.is_inside_tree() and not menu.has_node("MenuCanvas/StartupSplash"), "Releasing Enter after natural completion opens the menu once at %.1f seconds" % phase_time)
		await dispose(menu)

	for device_kind in ["mouse", "controller"]:
		menu = await make_menu()
		splash = menu.get_node("MenuCanvas/StartupSplash")
		splash.elapsed = 9.9
		splash._sample(9.9)
		var device_press: InputEvent
		if device_kind == "mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = true
			device_press = mouse
		else:
			preferences.values.input_mode = "Auto"
			root.get_node("InputDevices").active_device = 7
			var pad := InputEventJoypadButton.new()
			pad.device = 7
			pad.button_index = JOY_BUTTON_A
			pad.pressed = true
			device_press = pad
		Input.parse_input_event(device_press)
		await process_frame
		splash._process(0.2)
		check(menu.busy and not splash._reveal_started and not splash._held.is_empty(), "%s input cannot skip the book opening" % device_kind)
		splash.elapsed = splash.DURATION
		splash._process(0.2)
		check(menu.busy, "Held %s input blocks menu activation after natural completion" % device_kind)
		if device_kind == "mouse":
			var release := InputEventMouseButton.new()
			release.button_index = MOUSE_BUTTON_LEFT
			Input.parse_input_event(release)
		else:
			splash._on_pad_connection_changed(7, false)
		await process_frame
		splash._process(0.2)
		await process_frame
		check(not menu.busy, "Release or disconnect safely activates the completed menu for %s" % device_kind)
		await dispose(menu)

	menu = await make_menu(true)
	splash = menu.get_node("MenuCanvas/StartupSplash")
	splash._sample(3.0)
	check(not splash.book_rig.visible and splash.title_card.scale == Vector2.ONE, "Reduced motion uses readable cards without a camera move or page curl")
	splash.elapsed = 6.5
	splash._process(0.3)
	await process_frame
	check(not menu.busy and menu.page.visible and menu.book.visible, "Reduced motion reaches the same interactive menu")
	await dispose(menu)

	menu = await make_menu()
	await dispose(menu)
	check(root.get_node("AncientRagaMusic").get_child_count() == 2, "Removing the splash does not duplicate or orphan persistent menu audio")
	preferences.values = original_preferences
	print("STARTUP SPLASH: %d failures" % failures)
	quit(1 if failures else 0)
