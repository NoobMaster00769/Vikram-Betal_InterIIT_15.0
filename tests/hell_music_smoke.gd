extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		failures += 1

func run() -> void:
	var level = load("res://Levels/hell_level.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await process_frame
	check(not level.background_music.playing, "opening tutorial does not start the march")
	check(not root.get_node("AncientRagaMusic").player.playing, "tutorial has no raga music")
	level.tutorial._finish_closing()
	await process_frame
	await process_frame
	check(level.background_music.playing and not level.background_music.stream_paused, "closing tutorial starts march")
	check(level.background_music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "march loops")
	var storm = level.get_node("HellBackground")
	check(storm.get_script() != null and storm.storm_sprites.size() == 21, "lightning controller is present on actual Hell scene")
	var frame_before: int = storm.storm_sprites[0].frame
	await create_timer(0.3).timeout
	check(storm.storm_sprites[0].frame != frame_before, "lightning animation advances during gameplay")
	var pause_menu = root.get_node("PauseMenu")
	pause_menu.open()
	await process_frame
	await process_frame
	check(level.background_music.stream_paused, "Escape menu suspends march")
	pause_menu.resume()
	await process_frame
	await process_frame
	check(not level.background_music.stream_paused, "closing Escape menu resumes march")
	level._open_tutorial()
	await process_frame
	await process_frame
	check(level.background_music.stream_paused and not root.get_node("AncientRagaMusic").player.playing, "reopened tutorial has no background music")
	level.tutorial._finish_closing()
	await process_frame
	for index: int in range(3):
		level.active_index = index
		level.busy = true
		level.previous_pause = false
		level.pause_owned = true
		paused = true
		level._open_trial()
		await process_frame
		await process_frame
		check(level.background_music.stream_paused, "trial %d suspends march" % index)
		level._on_trial_closed()
		level._resume_level()
		await process_frame
		await process_frame
		check(level.background_music.playing and not level.background_music.stream_paused, "trial %d returns to march" % index)
	level.queue_free()
	await process_frame
	check(root.get_node("AncientRagaMusic").player.playing == false, "tutorial teardown does not start music")
	print("HELL MUSIC: %d failures" % failures)
	quit(failures)
