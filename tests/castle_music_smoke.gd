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
	var level = load("res://Levels/Castle_Level.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await settle()
	var music = level.background_music
	check(not music.playing, "opening tutorial keeps castle music silent")
	level.tutorial._finish_closing()
	await settle()
	check(music.playing and not music.stream_paused and music.stream.loop, "gameplay starts looping castle music")
	var bus_index = AudioServer.get_bus_index(music.bus)
	check(str(music.bus).begins_with("SceneAudio_") and not AudioServer.is_bus_mute(bus_index), "music routes through BackgroundMusic controls")
	var settings = root.get_node("AncientRagaMusic").get_child(0).get_node("BackgroundMusic")
	settings.additional_sound_volumes_db[music.SOURCE] = -60.0
	await settle()
	check(AudioServer.is_bus_mute(bus_index), "castle volume control mutes track")
	settings.additional_sound_volumes_db[music.SOURCE] = 0.0
	root.get_node("PauseMenu").open()
	await settle()
	check(music.stream_paused, "Escape pauses castle music")
	var position: float = music.get_playback_position()
	await create_timer(0.15).timeout
	check(absf(music.get_playback_position() - position) < 0.08, "Escape preserves playback position")
	root.get_node("PauseMenu").resume()
	await settle()
	check(not music.stream_paused, "resume restores castle music")
	level.tutorial_in_flight = false
	level.open_tutorial()
	await settle()
	check(music.stream_paused and not root.get_node("AncientRagaMusic").player.playing, "reopened tutorial has no background music")
	level.tutorial._finish_closing()
	await settle()
	var game := Control.new()
	game.add_to_group("pausable_minigame")
	level.add_child(game)
	await settle()
	check(music.stream_paused, "visible minigame silences track even without tree pause")
	game.queue_free()
	await settle()
	check(not music.stream_paused, "closing minigame resumes track")
	level.modal_open = true
	await settle()
	check(music.stream_paused, "castle puzzle and clue overlays silence track")
	level.queue_free()
	await settle()
	print("CASTLE MUSIC: %d failures" % failures)
	quit(failures)
