extends SceneTree
## Verify the real Begin action, its reverse riffle, and the cinematic handoff.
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

func wait_for(condition: Callable, timeout: float = 8.0) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < timeout * 1000.0:
		if condition.call():
			return true
		await process_frame
	return false

func _run() -> void:
	preferences = root.get_node("Preferences")
	original_preferences = preferences.values.duplicate()
	preferences.values.reduced_motion = false
	change_scene_to_file("res://scenes/menu/Startup.tscn")
	await scene_changed
	var menu := current_scene
	var splash := menu.get_node("MenuCanvas/StartupSplash")
	splash.set_process(false)
	splash.elapsed = 12.1
	splash._process(0.2)
	await process_frame
	var printed_book: Node2D = menu.cinematic_book
	check(is_instance_valid(printed_book) and not menu.busy, "The startup hands a ready printed book to the live menu")
	var first_button: Button = menu.page.get_node("Journey/BeginTheTale")
	first_button.grab_focus()
	menu._sync_menu_highlights()
	var marker: TextureRect = first_button.get_meta("menu_marker")
	check(marker.visible, "Cached printed buttons do not interfere with the real menu's focus mark")
	first_button.pressed.emit()
	var departure := menu.get_node("MenuCanvas/BookDeparture")
	departure.set_process(false)
	check(menu.busy and departure.book_rig == printed_book, "Begin starts the illustrated departure using the existing printed book")
	first_button.pressed.emit()
	check(menu.canvas.find_children("BookDeparture", "Control", false, false).size() == 1, "Repeated Begin input cannot create another transition")
	departure._sample(1.15)
	var airborne := 0
	for sheet: MeshInstance2D in printed_book.sheets:
		airborne += int(sheet.visible)
	check(airborne >= 3 and departure.phase == departure.Phase.RIFFLE, "Begin flies forward through multiple illustrated leaves")
	check(departure.fade.color.a == 0.0 and not printed_book.cover.visible, "The fade waits while the pages turn")
	departure._sample(2.95)
	check(printed_book.cover.visible and departure.phase == departure.Phase.CLOSING and departure.fade.color.a == 0.0, "The cover closes after the riffle and before the fade")
	departure._sample(3.6)
	check(printed_book.cover.material.get_shader_parameter("progress") == 0.0 and departure.fade.color.a == 0.0, "The closed cover gets a short visible hold")
	departure._sample(4.0)
	check(departure.phase == departure.Phase.FADE and departure.fade.color.a > 0.0 and departure.fade.color.a < 1.0, "Only then does the complete scene fade to black")
	departure.elapsed = 4.3
	departure._process(0.1)
	check(departure.fade.color.a == 1.0, "The handoff is fully covered by black")
	check(await wait_for(func(): return current_scene != null and current_scene.scene_file_path == "res://scenes/intro/IntroSequence.tscn"), "Begin reaches the real opening cinematic")
	# The real intro starts loading its destination immediately. Join that load
	# before switching scenes or quitting, so shutdown cannot interrupt it.
	var forest_path := "res://Levels/vikram_main_level.tscn"
	check(await wait_for(func(): return ResourceLoader.load_threaded_get_status(forest_path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS, 30.0), "The intro's background destination load completes")
	var prepared_forest := ResourceLoader.load_threaded_get(forest_path) as PackedScene
	check(prepared_forest != null, "The incoming cinematic can prepare its destination")

	# The normal direct-menu destination also needs the same departure path.
	preferences.values.reduced_motion = true
	change_scene_to_file("res://scenes/menu/MainMenu.tscn")
	await scene_changed
	menu = current_scene
	await process_frame
	check(await wait_for(func(): return not menu.busy), "Returning directly to the main menu is still immediately usable")
	menu._begin()
	departure = menu.get_node("MenuCanvas/BookDeparture")
	departure.set_process(false)
	departure._sample(0.3)
	check(departure.reduced_motion and departure.book_rig == null and departure.fade.color.a > 0.0, "Reduced motion uses a gentle fade without riffling or rotating the cover")
	departure.elapsed = 0.6
	departure._process(0.1)
	check(await wait_for(func(): return current_scene != null and current_scene.scene_file_path == "res://scenes/intro/IntroSequence.tscn"), "Reduced-motion Begin reaches the same cinematic")
	await wait_for(func(): return ResourceLoader.load_threaded_get_status(forest_path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS, 30.0)
	if ResourceLoader.load_threaded_get_status(forest_path) == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(forest_path)

	preferences.values.reduced_motion = false
	change_scene_to_file("res://scenes/menu/MainMenu.tscn")
	await scene_changed
	menu = current_scene
	await wait_for(func(): return not menu.busy)
	departure = load("res://scripts/menu/book_departure.gd").new()
	menu.canvas.add_child(departure)
	departure.start(menu)
	departure.set_process(false)
	check(is_instance_valid(departure.book_rig) and departure.book_rig.page_viewports.size() == 34, "A direct-menu visit prepares the unique illustrated book without a startup cache")
	departure._sample(4.0)
	departure.restore_menu()
	departure.queue_free()
	await process_frame
	check(menu.page.visible and menu.book.visible and menu.page.modulate.a == 1.0 and not menu.cinematic_book.visible, "A failed handoff can restore the original menu and retain its printed book")
	preferences.values = original_preferences
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	print("BOOK DEPARTURE: %d failures" % failures)
	quit(1 if failures else 0)
