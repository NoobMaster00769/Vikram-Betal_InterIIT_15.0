extends SceneTree
var failures := 0
func _initialize():
 run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func run():
 for file in ['step_grass','step_wood','step_stone','step_stone_guard','step_horse_1','step_horse_2']:
  var clip = load('res://assets/audio/movement/' + file + '.wav')
  check(clip != null and clip.get_length() > 0.03 and clip.get_length() <= 0.31, file + ' is a short playable step')
 var neigh = load('res://assets/audio/movement/horse_quicksand_neigh.wav')
 check(neigh != null and neigh.get_length() > 0, 'neigh imports as playable PCM')
 var floor_body := StaticBody2D.new()
 floor_body.name = 'TerrainCollision'
 var shape := CollisionShape2D.new()
 var rect := RectangleShape2D.new()
 rect.size = Vector2(400,20)
 shape.shape = rect
 shape.position.y = 10
 floor_body.add_child(shape)
 root.add_child(floor_body)
 var hero = load('res://scripts/player/hell_vikram.gd').new()
 root.add_child(hero)
 hero.set_physics_process(false)
 hero.position = Vector2(0,-1)
 for i in 4:
  hero.velocity = Vector2(30,60)
  hero.move_and_slide()
  await physics_frame
 check(hero.is_on_floor(), 'Nachiketa stands on test stone')
 check(hero._movement_surface_underfoot() == &'stone', 'Nachiketa stone does not select grass')
 hero.sprite.play('Run')
 hero.sprite.set_frame_and_progress(1,0)
 hero.velocity.x = 30
 hero._on_movement_frame_changed()
 check(hero.footstep_sound.stream == hero.STONE_FOOTSTEP, 'Nachiketa stone plays quiet stone clip')
 check(is_equal_approx(hero.footstep_sound.volume_db, 5.4), 'Nachiketa compensates quiet stone source to match wood loudness')
 floor_body.set_meta('footstep_surface','wood')
 check(hero._movement_surface_underfoot() == &'wood', 'wood metadata overrides stone fallback')
 hero._on_movement_frame_changed()
 check(hero.footstep_sound.stream == hero.WOOD_FOOTSTEP, 'Nachiketa wooden bridge plays wood clip')
 check(is_equal_approx(hero.footstep_sound.volume_db, -15.0), 'wood footstep retains reference volume')
 floor_body.remove_meta('footstep_surface')
 floor_body.name = 'UpperWoodenLedge'
 check(hero._movement_surface_underfoot() == &'wood', 'wooden ledge recognized')
 hero.queue_free()
 await process_frame
 var marvi = load('res://scenes/player/Marvi.tscn').instantiate()
 root.add_child(marvi)
 marvi.set_physics_process(false)
 check(marvi.quiet_stone_footsteps, 'Marvi uses quiet stone configuration')
 check(marvi.get_viewport().get_audio_listener_2d().get_parent() == marvi, 'NPC proximity listener follows Marvi')
 marvi._play_sound("jump", -21.0)
 check(marvi._jump_sound.playing and marvi._jump_sound.stream == load("res://assets/audio/castle/marvi_jump.wav"), 'Marvi jump plays supplied voice')
 marvi.play_caught()
 check(marvi._alert_voice.playing and marvi._alert_voice.stream == marvi.CAUGHT_VOICE, 'guard catch plays fourth groan immediately')
 marvi.queue_free()
 await process_frame
 var desert = load('res://Levels/desert_level.tscn').instantiate()
 root.add_child(desert)
 current_scene = desert
 paused = false
 var rider = desert.player
 check(rider.get_viewport().get_audio_listener_2d().get_parent() == rider, 'desert NPC proximity listener follows Pabuji')
 check(is_equal_approx(rider._horse_step_players[0].volume_db, -9.0), 'Pabuji hoofsteps raised by 4 dB')
 rider.jumped.emit()
 check(rider._jump_neigh.playing and rider._jump_neigh_cooldown == 3.0, 'mounted jump starts neigh immediately')
 rider._jump_neigh_cooldown = 2.0
 rider.jumped.emit()
 check(rider._jump_neigh_cooldown == 2.0, 'rapid jump skips neigh without extending cooldown')
 rider._jump_neigh.stop()
 rider._jump_neigh_cooldown = 0.0
 rider.mounted = false
 rider.jumped.emit()
 check(not rider._jump_neigh.playing, 'on-foot jump does not neigh')
 rider.mounted = true
 rider.set_physics_process(false)
 rider._quicksand_bank_direction = 1.0
 rider.sprite.play("raise")
 rider.sprite.pause()
 rider._warn_quicksand()
 check(rider.sprite.animation == &"raise" and rider.sprite.is_playing() and rider.sprite.frame == 0, "quicksand trigger restarts rear and sound together even after paused jump pose")
 check(rider._quicksand_neigh.playing and rider._neigh_cooldown > 0, 'quicksand warning starts neigh with cooldown')
 rider._neigh_cooldown = 3.0
 rider._warn_quicksand()
 check(rider._neigh_cooldown == 3.0, 'repeated quicksand warning does not restart cooldown')
 await create_timer(1.2).timeout
 check(not rider._quicksand_rearing and rider.sprite.animation == &"idle" and rider.sprite.is_playing(), "quicksand rear finishes into animated idle instead of freezing")
 var mounted_count := 0
 for enemy in desert.bandits:
  if enemy.mounted:
   mounted_count += 1
   check(enemy._horse_step_players.size() == 2 and enemy._horse_step_players[0].max_distance == 360.0 and enemy._horse_step_players[0].attenuation == 3.0, 'mounted bandit has both hoof clips with stronger proximity fade')
 check(mounted_count > 0, 'desert mounted bandits instantiated')
 desert.queue_free()
 await process_frame
 paused = false
 var castle = load('res://Levels/Castle_Level.tscn').instantiate()
 root.add_child(castle)
 current_scene = castle
 paused = false
 for guard in castle.guards:
  check(guard._step_audio.max_distance == 300.0 and guard._step_audio.attenuation == 3.0, 'castle guard retains stronger distance attenuation')
  check(guard._step_audio.stream == load('res://assets/audio/movement/step_stone_guard.wav'), 'castle guard uses loud stone impact')
 var test_guard = castle.guards[0]
 test_guard.set_physics_process(false)
 var saved_player_position: Vector2 = castle.player.global_position
 castle.player.global_position = test_guard.global_position + Vector2(30, 0)
 test_guard._update_step_floor_volume()
 var same_floor_db: float = test_guard._step_audio.volume_db
 check(is_equal_approx(same_floor_db, -3.0), 'same floor retains normal proximity volume')
 castle.player.global_position = test_guard.global_position + Vector2(30, 170)
 test_guard._update_step_floor_volume()
 check(test_guard._step_audio.volume_db <= same_floor_db - 27.0, 'other floor footsteps are at least 27 dB quieter')
 castle.player.global_position = test_guard.global_position + Vector2(30, -170)
 test_guard._update_step_floor_volume()
 check(test_guard._step_audio.volume_db <= same_floor_db - 27.0, 'floor muffling works above and below Marvi')
 castle.player.global_position = saved_player_position
 castle.queue_free()
 await process_frame
 floor_body.queue_free()
 await process_frame
 print('MOVEMENT AUDIO: %d failures' % failures)
 quit(1 if failures else 0)
