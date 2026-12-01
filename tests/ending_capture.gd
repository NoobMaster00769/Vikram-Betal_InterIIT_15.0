extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.size = Vector2i(1920,1080)
	var p: CanvasLayer = load("res://scenes/cutscene/CutscenePlayer.tscn").instantiate()
	root.add_child(p)
	p.play("res://data/boss_defeat.json")
	var r: Node2D = p.renderer
	r.set_process(false)
	if r.fade_tween != null: r.fade_tween.kill()
	if r.bar_tween != null: r.bar_tween.kill()
	r.top_bar.position.y = 0
	r.bottom_bar.position.y = 990
	DirAccess.make_dir_recursive_absolute("res://output/ending")
	for view: Dictionary in [{"scene":0,"t":6.9,"name":"backfire"},{"scene":1,"t":6.5,"name":"release"},{"scene":2,"t":7.5,"name":"tales"},{"scene":3,"t":8.8,"name":"home"}]:
		r.load_scene(int(view.scene))
		r.elapsed = float(view.t)
		r.update_visuals(0)
		r.subtitle.update_time(r.elapsed)
		if r.flash_tween != null: r.flash_tween.kill()
		r.flash_rect.color.a = 0
		r.black.color.a = 0
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://output/ending/"+str(view.name)+".png")
	p.play("res://data/credits.json")
	r = p.renderer
	r.set_process(false)
	r.fade_tween.kill()
	r.elapsed = 20
	r.update_visuals(0)
	r.black.color.a = 0
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://output/ending/credits.png")
	p.stop()
	quit()
