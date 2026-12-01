extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.size = Vector2i(1920, 1080)
	var p = load("res://scenes/cutscene/CutscenePlayer.tscn").instantiate()
	root.add_child(p)
	DirAccess.make_dir_recursive_absolute("res://output/cutscene_typography")
	for view: Dictionary in [
		{"file":"intro_opening", "scene":1, "t":3.0, "name":"narrator"},
		{"file":"betal_tree_encounter", "scene":1, "t":6.7, "name":"betal"},
		{"file":"bow_trap", "scene":2, "t":1.7, "name":"vikram"},
		{"file":"bow_trap", "scene":1, "t":3.3, "name":"whisper"},
		{"file":"pabuji_intro", "scene":3, "t":4.9, "name":"messenger"},
		{"file":"betal_tree_encounter", "scene":3, "t":3.8, "name":"title"},
	]:
		p.play("res://data/" + str(view.file) + ".json")
		var r: Node2D = p.renderer
		r.set_process(false)
		r.load_scene(int(view.scene))
		if r.fade_tween != null: r.fade_tween.kill()
		if r.bar_tween != null: r.bar_tween.kill()
		r.top_bar.position.y = 0
		r.bottom_bar.position.y = 990
		r.elapsed = float(view.t)
		# Capture the full-text hold after the adaptive reading-time adjustment.
		if str(view.name) != "title":
			var caption: Dictionary = {}
			for line: Dictionary in r.scene_data.get("subtitles", []):
				if float(line.get("t", 0)) <= float(view.t): caption = line
			if not caption.is_empty():
				var reveal_time: float = float(str(caption.get("text", "")).length()) / float(caption.get("characters_per_second", r.subtitle.speed))
				r.elapsed = float(caption.get("t", 0)) + (reveal_time + 1.0) * r.scene_playback_rate
		r.update_visuals(0)
		r.subtitle.update_time(r.elapsed)
		if r.flash_tween != null: r.flash_tween.kill()
		r.flash_rect.color.a = 0
		r.black.color.a = 0
		await process_frame
		r.subtitle.update_time(r.elapsed)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://output/cutscene_typography/" + str(view.name) + ".png")
	p.stop()
	quit()
