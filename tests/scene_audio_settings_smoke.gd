extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func check(ok: bool, label: String):
 print(("PASS: " if ok else "FAIL: ") + label)
 if not ok: failures += 1
func run():
 var settings = preload("res://scenes/AudioSettings.tscn").instantiate()
 settings.jump_volume_db = -9.0
 settings.sound_effects_volume_db = -3.0
 settings.master_volume_db = 2.0
 root.add_child(settings)
 var audio := AudioStreamPlayer.new()
 audio.stream = preload("res://assets/audio/castle/marvi_jump.wav")
 audio.volume_db = 27.0
 root.add_child(audio)
 check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(audio.bus)), -10.0), "saved scene sliders apply before first playback")
 check(audio.volume_db == 27.0, "scene mixer preserves authored sound volume")
 settings._play_preview_for_property(&"jump_volume_db")
 check(settings.selected_preview_sound_path.ends_with("marvi_jump.wav"), "inline Jump Play selects the correct sound")
 settings._stop_preview()
 settings._play_preview()
 check(is_instance_valid(settings._preview_player) and settings._preview_player.playing, "Inspector Play starts selected sound")
 check(is_equal_approx(settings._preview_player.volume_db, -18.0), "preview combines actual jump base level with master, effects and sound sliders")
 settings.jump_volume_db = -14.0
 settings._update_preview_volume()
 check(is_equal_approx(settings._preview_player.volume_db, -23.0), "moving sound slider immediately updates preview loudness")
 settings.jump_volume_db = -60.0
 settings._update_preview_volume()
 check(AudioServer.is_bus_mute(AudioServer.get_bus_index(settings._preview_mix_bus)), "mute slider silences preview exactly like game")
 settings._stop_preview()
 check(settings._preview_player == null, "Inspector Stop stops preview")
 settings.jump_volume_db = -60.0
 settings._process(0.0)
 check(AudioServer.is_bus_mute(AudioServer.get_bus_index(audio.bus)), "individual slider at -60 mutes the cue")
 audio.stream = preload("res://assets/audio/hell/lake_water.mp3")
 settings.lake_water_volume_db = -7.0
 settings.ambience_music_volume_db = -2.0
 settings._process(0.0)
 check(str(audio.bus).ends_with("lake_water") and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(audio.bus)), -7.0), "reused player switches to water slider and ambience group")
 settings.scene_audio_level = 3
 var visible: Dictionary = settings.get_property_list().filter(func(property): return property.name == 'third_guard_sword_volume_db')[0]
 check((visible.usage & PROPERTY_USAGE_EDITOR) == 0, "desert Inspector hides Hell-only effects")
 var general: Dictionary = settings.get_property_list().filter(func(property): return property.name == 'jump_volume_db')[0]
 check((general.usage & PROPERTY_USAGE_EDITOR) != 0, "shared jump stays visible in General")
 var fixture := "res://assets/audio/hell/inspector_test_added.wav"
 var original := FileAccess.get_file_as_bytes("res://assets/audio/castle/marvi_jump.wav")
 var output := FileAccess.open(fixture, FileAccess.WRITE)
 output.store_buffer(original)
 output.close()
 settings.scene_audio_level = 2
 var added := settings.get_property_list().filter(func(property): return str(property.name).contains('Inspector Test Added'))
 check(added.size() == 1, "new audio file automatically receives descriptive Inspector slider")
 if not added.is_empty():
  settings.set(added[0].name, -11.0)
  var clip := AudioStreamWAV.load_from_file(fixture)
  clip.take_over_path(fixture)
  audio.stream = clip
  settings._process(0.0)
  check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(audio.bus)), -12.0), "automatic sound slider controls new clip without a code mapping")
 DirAccess.remove_absolute(fixture)
 var packed := PackedScene.new()
 check(packed.pack(settings) == OK, "scene audio settings can be packed")
 var restored = packed.instantiate()
 check(restored.jump_volume_db == -60.0 and restored.lake_water_volume_db == -7.0 and restored.additional_sound_volumes_db.get(fixture) == -11.0, "manual and automatic sliders survive scene serialization")
 restored.free()
 root.remove_child(settings)
 check(not node_added.is_connected(settings._track), "detached level disconnects audio tracking")
 check(settings._players.is_empty() and settings._routes.is_empty() and settings._buses.is_empty(), "detached level clears all removed audio bus state")
 check(audio.bus == &"Master", "suspended level restores persistent sound routing")
 root.add_child(settings)
 check(node_added.is_connected(settings._track), "restored level reconnects audio tracking once")
 settings._process(0.0)
 check(AudioServer.get_bus_index(audio.bus) >= 0, "restored level routes sound through valid fresh buses")
 settings.queue_free()
 await process_frame
 check(audio.bus == &"Master", "scene cleanup restores persistent player routing")
 audio.queue_free()
 for scene_path in ["res://Levels/vikram_main_level.tscn", "res://Levels/hell_level.tscn", "res://Levels/desert_level.tscn", "res://Levels/Castle_Level.tscn", "res://scenes/levels/Level2_Marvi.tscn", "res://scenes/levels/JungleBossArena.tscn"]:
  var scene = load(scene_path).instantiate()
  var node = scene.get_node_or_null("AudioSettings")
  check(node != null, scene_path.get_file() + " includes scene-owned audio Inspector controls")
  scene.free()
 await process_frame
 quit(1 if failures else 0)
