extends SceneTree

var failures := 0
const AUDIO = preload("res://scripts/combat_audio.gd")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func gain(player: Node) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(player.bus))

func run() -> void:
	var settings = preload("res://scenes/AudioSettings.tscn").instantiate()
	root.add_child(settings)
	var persistent = root.get_node("AncientRagaMusic").get_child(0)
	var music = persistent.get_node("BackgroundMusic")
	var menu = root.get_node("AncientRagaMusic").player
	check(music._background_path(menu.get_meta("audio_source_path", menu.stream.resource_path)), "current menu score belongs to background controls")
	check(is_equal_approx(gain(menu), 0.0), "current menu score receives no legacy 20 dB boost")
	music.set("additional_sounds/Menu And Tutorial Volume Db", -60.0)
	music._process(0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(menu.bus)), "menu slider mutes the current source")
	music.set("additional_sounds/Menu And Tutorial Volume Db", 0.0)
	music._process(0.0)

	var late := AudioStreamPlayer.new()
	root.add_child(late)
	late.stream = preload("res://assets/audio/castle/marvi_jump.wav")
	settings._process(0.0)
	check(str(late.bus).ends_with("jump"), "player assigned a stream after entering the tree is discovered")
	settings.jump_volume_db = -60.0
	AUDIO.refresh_route(late)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(late.bus)), "late stream obeys mute before playback")
	settings.jump_volume_db = 2.5
	late.stream = preload("res://assets/audio/combat/special_drop.wav")
	AUDIO.refresh_route(late)
	check(str(late.bus).ends_with("special_drop") and not AudioServer.is_bus_mute(AudioServer.get_bus_index(late.bus)), "reused player changes from muted jump to its own cue before playback")
	late.stream = preload("res://assets/audio/mixed/marvi_intro.ogg")
	AUDIO.refresh_route(late)
	check(persistent._routes.has(late) and not str(late.bus).begins_with(settings._prefix), "changing to a cinematic hands routing to persistent controls")
	check(is_equal_approx(gain(late), -1.0), "cinematic gets its measured gain exactly once")
	late.stream = preload("res://assets/menu/sounds/paper.wav")
	AUDIO.refresh_route(late)
	persistent.additional_sound_volumes_db[late.stream.resource_path] = -60.0
	persistent._process(0.0)
	check(persistent._routes.has(late) and AudioServer.is_bus_mute(AudioServer.get_bus_index(late.bus)), "page-turn mix works through persistent controls in menus and levels")
	persistent.additional_sound_volumes_db[late.stream.resource_path] = 9.5
	late.stream = preload("res://assets/audio/combat/vikram_sword_hit.wav")
	AUDIO.refresh_route(late)
	check(str(late.bus).ends_with("vikram_sword_lightning") and is_equal_approx(gain(late), -2.0), "changing back to gameplay uses local effects controls")

	var score = preload("res://scripts/intro/intro_score_player.gd").new()
	root.add_child(score)
	score.configure({"path": "res://assets/audio/mixed/marvi_intro.ogg", "volume_db": -1.0})
	check(score.voices.all(func(voice): return str(voice.bus).begins_with(persistent._prefix)), "both cinematic crossfade voices route before first playback")
	music.selected_preview_sound_path = "res://assets/audio/castle/stealth_in_the_woods.mp3"
	music._play_preview()
	check(is_equal_approx(music._preview_player.volume_db, -15.5), "background preview includes gameplay player's -6 dB base gain")
	music._stop_preview()
	music.selected_preview_sound_path = "res://assets/audio/intro/scary_temple_ambience.mp3"
	music._play_preview()
	check(is_equal_approx(music._preview_player.volume_db, -15.0), "cemetery preview uses calibrated playback gain and the shared forest slider")
	music._stop_preview()
	var final_limiter := AudioServer.get_bus_effect(0, 0) as AudioEffectLimiter
	check(final_limiter != null and final_limiter.ceiling_db <= -1.0, "master limits the sum including minigames and uncategorized sounds")
	score.queue_free()
	late.queue_free()
	settings.queue_free()
	await process_frame
	print("AUDIO MIX: %d failures" % failures)
	quit(1 if failures else 0)
