extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		failures += 1
		push_error(message)

func settle() -> void:
	await create_timer(0.22).timeout

func _run() -> void:
	var preferences := root.get_node("Preferences")
	var original: Dictionary = preferences.values.duplicate()
	preferences.values.reduced_motion = true
	var packed := load("res://scenes/menu/MainMenu.tscn") as PackedScene
	var menu := packed.instantiate() as Control
	check(menu.has_node("MenuCanvas/BookContent/Journey"), "Menu layout exists before ready")
	var journey := menu.get_node("MenuCanvas/BookContent/Journey")
	var heading := journey.get_node("MainMenu") as Label
	heading.text = "Edited in the scene"
	heading.position += Vector2(12, 8)
	var edited_position := heading.position
	var canvas_children := menu.get_node("MenuCanvas").get_child_count()
	root.add_child(menu)
	await settle()
	check(menu.get_node("MenuCanvas").get_child_count() == canvas_children, "Runtime uses the baked canvas without duplicating it")
	check(menu.page.get_child_count() == 9 and menu.page.has_node("SettingsInput"), "Eight authored spreads and controller preferences are available")
	var decorated_spread: Texture2D = menu.book.texture
	var settings_button: Button
	for button: Button in journey.find_children("*", "Button", true, false):
		if button.get_meta("menu_action", "") == "section:Settings": settings_button = button
	settings_button.text = "Edited settings label"
	settings_button.pressed.emit()
	await settle()
	check(menu.section == "Settings" and menu.page.get_node("SettingsAudio").visible, "Edited button text preserves its action")
	for tab in ["Display", "Comfort", "Input", "Audio"]:
		menu._baked_action("settings:" + tab)
		await settle()
		check(menu.page.get_node("Settings" + tab).is_visible_in_tree(), "Settings tab works: " + tab)
		check(menu.book.texture == decorated_spread, "Settings keeps the decorated book: " + tab)
	for tale in ["Vikram", "Nachiketa", "Marvi", "Pabuji"]:
		menu._baked_action("controls:" + tale)
		await settle()
		check(menu.page.get_node("Controls" + tale).is_visible_in_tree(), "Controls spread works: " + tale)
	preferences.values.reduced_motion = false
	menu._show("Journey")
	await create_timer(0.16).timeout
	check(menu.book.texture.resource_path.contains("book_turn_"), "The moving leaf uses ornamented artwork")
	await create_timer(0.69).timeout
	check(menu.book.texture == decorated_spread, "Animated page turns settle on the decorated book")
	check(is_instance_valid(heading) and heading.text == "Edited in the scene" and heading.position == edited_position, "Scene edits survive page switches")
	menu._confirm_quit()
	check(is_instance_valid(menu.modal), "Escape confirmation still opens")
	menu._close_modal()
	check(not is_instance_valid(menu.modal), "Confirmation dismisses")
	preferences.values = original
	menu.queue_free()
	await process_frame
	print("BAKED MAIN MENU: %d failures" % failures)
	quit(1 if failures else 0)
