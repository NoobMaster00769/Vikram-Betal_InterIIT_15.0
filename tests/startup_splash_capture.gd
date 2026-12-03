extends SceneTree
## Render selected startup moments using Godot itself, without an export.
const OUTPUT := "res://output/splash/"

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	root.get_node("Preferences").values.reduced_motion = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.size = Vector2i(1280, 720)
	var menu: Control = load("res://scenes/menu/Startup.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	var splash := menu.get_node("MenuCanvas/StartupSplash")
	splash.set_process(false)
	await RenderingServer.frame_post_draw
	for i in splash.book_rig.page_viewports.size():
		var viewport: SubViewport = splash.book_rig.page_viewports[i]
		viewport.get_texture().get_image().save_png(OUTPUT + "page_%02d.png" % i)
	for frame: Dictionary in [
		{"time": 3.0, "name": "01_title_and_devices"},
		{"time": 5.25, "name": "02_devices"},
		{"time": 6.8, "name": "03_closed_cover"},
		{"time": 8.3, "name": "04_cover_opening"},
		{"time": 9.15, "name": "05_illustrated_spread"},
		{"time": 9.95, "name": "06_flying_pages"},
		{"time": 10.93, "name": "07_final_turn"},
		{"time": 11.349, "name": "08_printed_menu"},
		{"time": 12.1, "name": "09_live_menu"},
	]:
		splash.elapsed = frame.time
		splash._sample(frame.time)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUTPUT + frame.name + ".png")
		print("CAPTURED: ", frame.name)
	splash._finish()
	await process_frame
	var departure: Control = load("res://scripts/menu/book_departure.gd").new()
	menu.canvas.add_child(departure)
	departure.start(menu)
	departure.set_process(false)
	for frame: Dictionary in [
		{"time": 0.0, "name": "10_begin_menu"},
		{"time": 1.15, "name": "11_begin_riffle"},
		{"time": 2.95, "name": "12_begin_closing"},
		{"time": 3.6, "name": "13_begin_closed"},
		{"time": 4.0, "name": "14_begin_fading"},
		{"time": 4.35, "name": "15_begin_black"},
	]:
		departure._sample(frame.time)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUTPUT + frame.name + ".png")
		print("CAPTURED: ", frame.name)
	menu.queue_free()
	await process_frame
	quit()
