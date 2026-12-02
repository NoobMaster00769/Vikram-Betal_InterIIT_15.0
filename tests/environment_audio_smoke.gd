extends SceneTree
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func run() -> void:
	var hell = load("res://Levels/hell_level.tscn").instantiate()
	root.add_child(hell)
	current_scene = hell
	hell.tutorial._finish_closing()
	hell.player.set_physics_process(false)
	hell.set_physics_process(false)
	var atmosphere = hell.atmosphere
	var region: Rect2 = atmosphere.lava_regions[0]
	hell.player.global_position = region.position + Vector2(5, -10)
	atmosphere._update_lava_audio()
	check(atmosphere.lava_audio.playing and atmosphere.lava_audio.stream.loop, "nearby lava plays one looping voice")
	check(atmosphere.lava_audio.global_position.distance_to(hell.player.global_position) <= 10.1, "lava source follows nearest pool edge")
	check(atmosphere.lava_audio.process_mode == Node.PROCESS_MODE_PAUSABLE, "lava audio follows gameplay pause")
	hell.player.global_position = Vector2(-5000, -5000)
	atmosphere._update_lava_audio()
	check(not atmosphere.lava_audio.playing, "distant lava is silent")
	hell.queue_free()
	await process_frame
	var desert = load("res://Levels/desert_level.tscn").instantiate()
	root.add_child(desert)
	current_scene = desert
	desert.tutorial._finish_closing()
	desert.player.set_physics_process(false)
	var rider = desert.player
	var mud = desert.get_node("FarWater")
	mud.occupants.append(rider)
	rider.global_position = mud.global_position + Vector2(20, 12)
	rider.velocity = Vector2(30, 0)
	mud._update_mud_audio(0.1)
	rider.global_position.x += 2
	mud._update_mud_audio(0.1)
	check(mud.mud_audio.playing and is_equal_approx(mud.mud_audio.pitch_scale, 0.9), "horse movement in quicksand plays mud cue")
	check(mud.mud_audio.stream.get_length() <= 0.45, "mud recording is trimmed to a short step")
	rider.velocity = Vector2.ZERO
	mud._update_mud_audio(0.1)
	check(not mud.mud_audio.playing, "standing in mud is silent")
	rider.mounted = false
	rider.velocity = Vector2(30, 0)
	mud.mud_cooldown = 0
	mud._update_mud_audio(0.1)
	rider.global_position.x += 2
	mud._update_mud_audio(0.1)
	check(mud.mud_audio.playing and mud.mud_audio.pitch_scale == 1.0, "Pabuji on foot uses the same mud cue")
	mud.occupants.clear()
	mud._update_mud_audio(0.1)
	check(not mud.mud_audio.playing, "leaving quicksand stops the cue")
	mud.occupants.append(rider)
	rider.landed.emit(300.0)
	check(mud.mud_impact.playing and not mud.mud_audio.playing, "quicksand landing plays sharper impact without movement overlap")
	mud.mud_impact.stop()
	rider.landed.emit(300.0)
	check(not mud.mud_impact.playing, "landing cooldown blocks contact jitter repeats")
	mud.impact_cooldown = 0.0
	mud.occupants.clear()
	rider.landed.emit(300.0)
	check(not mud.mud_impact.playing, "dry-ground landings do not trigger mud impact")
	desert.queue_free()
	await process_frame
	print("ENVIRONMENT AUDIO: %d failures" % failures)
	quit(failures)
