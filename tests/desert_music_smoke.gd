extends SceneTree
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		failures += 1

func settle() -> void:
	await process_frame
	await process_frame

func run() -> void:
	var level = load("res://Levels/desert_level.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await settle()
	var music = level.background_music
	check(not music.playing, "opening tutorial stays silent")
	level.tutorial._finish_closing()
	await settle()
	check(music.playing and not music.stream_paused and music.stream.loop, "Pabuji gameplay starts looping music")
	var started_at: float = music.get_playback_position()
	await create_timer(0.25).timeout
	check(music.get_playback_position() > started_at, "music voice actually advances after opening tutorial")
	music.stop()
	await settle()
	check(music.playing and not music.stream_paused, "gameplay recovers a stopped music voice")
	check(music.volume_db == -6.0, "shared gameplay mix keeps music audible")
	var idx = AudioServer.get_bus_index(music.bus)
	check(str(music.bus).begins_with("SceneAudio_") and not AudioServer.is_bus_mute(idx), "Pabuji BGM is routed and unmuted")
	var settings = root.get_node("AncientRagaMusic").get_child(0).get_node("BackgroundMusic")
	settings.set("additional_sounds/Pabuji Rescue Volume Db", -60.0)
	await settle()
	check(AudioServer.is_bus_mute(idx), "Pabuji volume slider controls the track")
	settings.set("additional_sounds/Pabuji Rescue Volume Db", 0.0)
	root.get_node("PauseMenu").open()
	await settle()
	check(music.stream_paused, "Escape suspends music")
	var pos: float = music.get_playback_position()
	await create_timer(0.15).timeout
	check(absf(pos - music.get_playback_position()) < 0.08, "pause preserves position")
	root.get_node("PauseMenu").resume()
	await settle()
	check(not music.stream_paused, "Escape resume restores music")
	level.tutorial.open_book()
	await settle()
	check(music.stream_paused and not root.get_node("AncientRagaMusic").player.playing, "reopened tutorial stays silent")
	level.tutorial._finish_closing()
	await settle()
	var game := Control.new()
	game.add_to_group("pausable_minigame")
	level.add_child(game)
	await settle()
	check(music.stream_paused, "minigame suspends music without requiring tree pause")
	game.queue_free()
	await settle()
	check(not music.stream_paused, "closing minigame resumes music")
	level.completed = true
	await settle()
	check(music.stream_paused, "completion silences gameplay score")
	level.queue_free()
	await settle()
	print("DESERT MUSIC: %d failures" % failures)
	quit(failures)
