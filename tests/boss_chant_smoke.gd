extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func run():
 for won in [false,true]:
  var level = load('res://scenes/levels/JungleBossArena.tscn').instantiate()
  level.boss_test_mode = true
  level.boss_story_entry = false
  level.boss_retry_entry = false
  root.add_child(level)
  current_scene = level
  var fight = level.boss_fight
  paused = false
  fight.start()
  await process_frame
  check(fight.active and fight.fight_chant.playing, 'fight starts supplied chant')
  check(fight.fight_chant.stream.loop, 'chant loops throughout combat')
  var position: float = fight.fight_chant.get_playback_position()
  fight.start()
  check(fight.fight_chant.get_playback_position() >= position, 'repeated start does not restart chant')
  fight.summon_pair()
  check(fight.summon_sound.playing and fight.summon_sound.stream == fight.NORMAL_SUMMON_SOUND, 'normal wave spawn plays spell 09 once')
  var skeleton = fight.get_tree().get_nodes_in_group('jungle_enemies').filter(func(actor): return actor.kind == 'skeleton')[0]
  skeleton.die()
  var bone_audio := false
  for node in fight.get_children():
   if node is AudioStreamPlayer2D and node.playing and node.stream.resource_path.ends_with('skeleton_death.wav'): bone_audio = true
  check(bone_audio, 'selected bone crack plays on skeleton death')
  fight.summon_sound.stop()
  fight.wave_rest_left = 0
  for actor in get_nodes_in_group("jungle_enemies"):
   if actor != fight.boss:
    actor.state = "dead"
  fight.guard_waves_cleared = fight.REQUIRED_GUARD_WAVES
  fight.begin_phase_two()
  fight._physics_process(fight.PHASE_RITUAL_TIME)
  check(fight.summon_sound.playing and fight.summon_sound.stream == fight.SPECIAL_SUMMON_SOUND, 'special summoning ritual starts spell 02')
  var widow = fight.spawn_enemy('special', fight.ground_point(fight.player.position.x + 100))
  widow.die()
  var wail_audio := false
  for node in fight.get_children():
   if node is AudioStreamPlayer2D and node.playing and node.stream.resource_path.ends_with('special_death.wav'):
    wail_audio = node.stream.get_length() <= 1.51
  check(wail_audio, 'special summon death starts trimmed 6C wail, at most 1.5 seconds')
  var spell_position: float = fight.summon_sound.get_playback_position()
  fight._physics_process(0.01)
  check(fight.summon_sound.get_playback_position() >= spell_position, 'special ritual does not restart spell each frame')
  check(fight.fight_chant.playing, 'phase transition keeps chant playing')
  if won:
   fight.boss.die()
  else:
   fight.finish(false)
  var human_audio := false
  for node in fight.get_children():
   if node is AudioStreamPlayer2D and node.playing and node.stream.resource_path.ends_with('human_death.wav'): human_audio = true
  check(human_audio, 'human death plays for tantrik' if won else 'human death plays for Vikram defeat')
  check(not fight.summon_sound.playing, 'fight ending stops summoning spell')
  check(not fight.fight_chant.playing, 'victory stops chant' if won else 'defeat stops chant')
  level.queue_free()
  await process_frame
 print('BOSS CHANT: %d failures' % failures)
 quit(1 if failures else 0)
