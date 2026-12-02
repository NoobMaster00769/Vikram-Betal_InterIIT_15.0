extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func run():
 change_scene_to_file('res://scenes/levels/JungleBossArena.tscn')
 await scene_changed
 paused = false
 var fight = current_scene.boss_fight
 var hero = current_scene.player
 var special = fight.spawn_enemy('special',fight.ground_point(hero.position.x+120))
 special.set_physics_process(false)
 special.begin_charge()
 check(special.special_audio.playing and special.special_audio.stream == special.CHARGE_SOUND, 'charge starts supplied electricity intro immediately')
 check(absf(special.special_audio.stream.get_length()/special.special_audio.pitch_scale - 1.6) < 0.001, 'charge audio fits full 1.6 second telegraph')
 special.state = 'vanishing'
 special._play('vanish')
 special._play_special_motion_sound(special.VANISH_SOUND,float(special.sprite.sprite_frames.get_frame_count('vanish'))/14.0)
 check(special.special_audio.playing and special.special_audio.stream == special.VANISH_SOUND,'vanish starts supplied sound with animation')
 var saw_drop := false
 for i in 100:
  await physics_frame
  await process_frame
  if special.state == 'hidden':
   saw_drop = special.special_audio.stream == special.DROP_SOUND and special.special_audio.playing
   break
 check(saw_drop,'vanishing completion starts descent sound')
 var duration: float = special.DROP_SOUND.get_length()/special.special_audio.pitch_scale
 check(absf(duration-(0.65+4.0/14.0)) < 0.001,'drop audible duration fits descent through contact frame')
 special.state = 'landing'
 special.hit_done = false
 special._play('vanish attack')
 special.sprite.set_frame_and_progress(4,0)
 check(not special.special_audio.playing,'landing contact stops drop sound exactly')
 fight.active = true
 fight.transitioning = false
 special._attack('forward attack')
 special.sprite.set_frame_and_progress(3,0)
 special._contact_frame()
 check(not special.melee_sound_played, 'special slash waits for swing frame')
 special.sprite.set_frame_and_progress(4,0)
 special._contact_frame()
 check(special.melee_sound_played and special.special_audio.playing and special.special_audio.stream.resource_path.ends_with('lord_of_flames_slash_4.wav'), 'special forward swing plays chosen fourth flame slash at frame four')
 special.special_audio.stop()
 special._contact_frame()
 check(not special.special_audio.playing, 'same swing cannot restart slash sound')
 var tantrik = fight.boss
 tantrik.set_physics_process(false)
 tantrik._attack('attack')
 tantrik.sprite.set_frame_and_progress(8,0)
 tantrik._contact_frame()
 check(not tantrik.melee_swing.playing, 'tantrik sound waits for staff contact')
 tantrik.sprite.set_frame_and_progress(9,0)
 tantrik._contact_frame()
 check(tantrik.melee_swing.playing and tantrik.melee_swing.stream.resource_path.ends_with('tantrik_staff_swing.wav'), 'tantrik plays second P1B whoosh on contact frame')
 tantrik.melee_swing.stop()
 tantrik._contact_frame()
 check(not tantrik.melee_swing.playing, 'tantrik staff sound plays once per swing')
 hero._play_sound('sword', -8.0)
 check(hero.sound.stream.resource_path.ends_with('vikram_sword_hit.wav') and hero.sound.playing, 'normal sword swing uses the same lightning whip effect')
 hero._start_dash(1.0,true)
 var enemy = fight.spawn_enemy('skeleton', hero.global_position + Vector2(35,0))
 enemy.set_physics_process(false)
 enemy.state = 'idle'
 enemy.sprite.play('run')
 enemy.global_position = hero.global_position + Vector2(35,0)
 await physics_frame
 await process_frame
 enemy.global_position = fight.ground_point(hero.global_position.x + 50)
 for i in 4:
  enemy.velocity = Vector2(40,80)
  enemy.move_and_slide()
  await physics_frame
 fight.active = true
 fight.transitioning = false
 enemy.sprite.set_frame_and_progress(1,0)
 enemy._skeleton_step_frame()
 check(enemy.skeleton_steps.playing, 'moving grounded skeleton plays supplied step on contact frame')
 enemy.skeleton_steps.stop()
 enemy.state = 'attack'
 enemy._skeleton_step_frame()
 check(not enemy.skeleton_steps.playing, 'attacking skeleton does not play walking footsteps')
 hero.struck.clear()
 hero._sword_query(Rect2(-100,-100,200,150))
 check(hero.sword_impact_sound.playing and hero.sword_impact_sound.stream.resource_path.ends_with('vikram_sword_hit.wav'), 'sword contact plays supplied lightning whip')
 check(hero.sound.stream.resource_path.ends_with('vikram_dash.wav') and hero.sound.playing,'dash starts supplied zoom sound')
 check(absf(hero.sound.stream.get_length()-hero.DASH_DURATION)<0.01,'zoom clip matches dash duration')
 var judgment = preload('res://scripts/level/betal_judgment.gd').new()
 current_scene.add_child(judgment)
 judgment.play(hero)
 judgment.animation.set_frame_and_progress(2,0)
 var deaths := root.get_children().filter(func(node): return node is AudioStreamPlayer and str(node.name).begins_with('SharedDeathSound'))
 check(not deaths.is_empty() and deaths[-1].playing, 'Betal judgment impact immediately plays shared death voice')
 var count_before := deaths.size()
 judgment._on_frame_changed()
 check(root.get_children().filter(func(node): return node is AudioStreamPlayer and str(node.name).begins_with('SharedDeathSound')).size() == count_before, 'Betal death voice does not duplicate on same frame')
 var voice = deaths[-1]
 judgment.queue_free()
 await process_frame
 check(is_instance_valid(voice) and voice.playing, 'death voice survives judgment cleanup')
 current_scene.queue_free()
 await process_frame
 print('MOTION AUDIO: %d failures' % failures)
 quit(1 if failures else 0)
