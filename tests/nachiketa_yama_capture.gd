extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.size = Vector2i(1920, 1080)
	var player = load("res://scenes/cutscene/CutscenePlayer.tscn").instantiate()
	root.add_child(player)
	DirAccess.make_dir_recursive_absolute("res://output/yama_buffalo")
	var views: Array[Dictionary] = []
	for index: int in range(5):
		views.append({"file":"nachiketa_mid", "scene":index, "t":4.5, "name":"scene_%d" % index})
	views.append({"file":"betal_tree_encounter", "scene":2, "cut":2, "t":1.5, "name":"opening_preview"})
	views.append({"file":"boss_defeat", "scene":2, "t":7.5, "name":"finale"})
	for view: Dictionary in views:
		player.play("res://data/%s.json" % view.file)
		var renderer: Node2D = player.renderer
		renderer.set_process(false)
		renderer.load_scene(int(view.scene))
		if view.has("cut"): renderer.load_cut(int(view.cut))
		if renderer.fade_tween != null: renderer.fade_tween.kill()
		if renderer.bar_tween != null: renderer.bar_tween.kill()
		renderer.top_bar.position.y = 0
		renderer.bottom_bar.position.y = 990
		renderer.elapsed = float(view.t) + (renderer.cut_start if view.has("cut") else 0.0)
		renderer.update_visuals(0)
		renderer.subtitle.update_time(renderer.elapsed)
		if renderer.flash_tween != null: renderer.flash_tween.kill()
		renderer.flash_rect.color.a = 0
		renderer.black.color.a = 0
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://output/yama_buffalo/%s.png" % view.name)
	player.stop()
	quit()
