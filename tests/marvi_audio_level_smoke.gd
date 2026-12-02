extends SceneTree
var failures := 0
var level
var heard := {}
func _initialize():
 run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func frames(count):
 for i in count:
  await physics_frame
  await process_frame
  for node in level.find_children('*','AudioStreamPlayer',true,false):
   if node.playing and node.stream:
    heard[node.stream.resource_path] = true
func has_clip(name):
 return heard.has('res://assets/audio/castle/'+name+'.wav')
func run():
 level = load('res://scenes/levels/Level2_Marvi.tscn').instantiate()
 root.add_child(level)
 current_scene = level
 level.tutorial.close_book()
 await create_timer(1.2).timeout
 paused = false
 level.modal_open = false
 for guard in level.guards: guard.set_physics_process(false)
 var hero = level.player
 await frames(12)
 var alert_guard = level.guards[0]
 alert_guard.suspicion = 0.49
 level._update_guard_alert_voice()
 check(not hero._alert_voice.playing, 'single exclamation does not start groan')
 alert_guard.suspicion = 0.55
 level._update_guard_alert_voice()
 check(hero._alert_voice.playing, 'double exclamation starts groan immediately')
 await frames(5)
 var alert_position: float = hero._alert_voice.get_playback_position()
 level._update_guard_alert_voice()
 check(hero._alert_voice.get_playback_position() >= alert_position, 'persistent double alert does not restart groan')
 alert_guard.suspicion = 0.49
 level._update_guard_alert_voice()
 check(not hero._alert_voice.playing, 'dropping below double exclamation stops groan immediately')
 alert_guard.suspicion = 0
 check(hero.is_on_floor(), 'Marvi starts grounded in actual level')
 Input.action_press('vikram_jump')
 await frames(2)
 Input.action_release('vikram_jump')
 check(has_clip('marvi_jump') and hero.velocity.y < 0, 'actual jump input launches Marvi and starts supplied jump audio')
 await frames(65)
 check(not heard.has('res://assets/vikram/jump.wav') and not heard.has('res://assets/vikram/land.wav'), 'Marvi jump and landing do not play legacy synthetic cues')
 Input.action_press('vikram_right')
 await frames(20)
 Input.action_release('vikram_right')
 check(heard.has('res://assets/audio/movement/step_stone.wav'), 'actual walking input plays stone footsteps')
 hero.position = Vector2(123,-19)
 hero.velocity = Vector2.ZERO
 await frames(10)
 Input.action_press('vikram_interact')
 await frames(2)
 Input.action_release('vikram_interact')
 await frames(16)
 check(has_clip('guard_knockdown'), 'actual takedown input plays guard impact audio at contact')
 await frames(40)
 var lever = level.levers[0]
 var direction = -1.0 if lever.push_direction < 0 else 1.0
 hero.position = lever.global_position + Vector2(-direction*26,12)
 hero.velocity = Vector2.ZERO
 await frames(12)
 Input.action_press('vikram_interact')
 await frames(2)
 Input.action_release('vikram_interact')
 await frames(120)
 check(has_clip('lever'), 'actual lever input plays metal sound during pull')
 check(has_clip('barrel_smash'), 'released barrel plays supplied wood smash on impact')
 var barrel = level.boxes[1]
 var victim = level.guards[1]
 victim.reset_guard()
 victim.set_physics_process(false)
 barrel.reset_box()
 barrel.position = victim.global_position + Vector2(0,-60)
 barrel.release()
 heard.erase('res://assets/audio/castle/guard_knockdown.wav')
 await frames(35)
 check(victim.resting and has_clip('guard_knockdown'), 'falling barrel contact knocks guard down and plays hit audio')
 var catcher = level.get_node('Guards/DoorWatchman')
 catcher.reset_guard()
 hero.position = catcher.global_position + Vector2(catcher.facing*18,0)
 hero.velocity = Vector2.ZERO
 hero.action_left = 0
 hero.takedown_target = null
 catcher.suspicion = 0.6
 level._update_guard_alert_voice()
 await frames(5)
 var before_catch: float = hero._alert_voice.get_playback_position()
 catcher.set_physics_process(true)
 await frames(4)
 check(hero._alert_voice.get_playback_position() >= before_catch, 'capture continues alert groan without restarting')
 catcher.suspicion = 0
 level._update_guard_alert_voice()
 check(hero._alert_voice.playing, 'capture allows groan to continue after alert disappears')
 check(has_clip('marvi_caught_groan'), 'level capture flow plays fourth groan')
 check(hero.caught_animation, 'capture voice matches caught animation')
 await frames(48)
 check(not hero._alert_voice.playing, 'captured groan finishes naturally')
 check(not AudioServer.is_bus_mute(0) and AudioServer.get_bus_volume_db(0) > -40, 'master audio is audible in current preferences')
 level.queue_free()
 await process_frame
 print('MARVI LEVEL AUDIO: %d failures' % failures)
 quit(1 if failures else 0)
