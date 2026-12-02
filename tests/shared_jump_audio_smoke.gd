extends SceneTree
var failures := 0
const CLIP := preload('res://assets/audio/castle/marvi_jump.wav')
func _initialize(): run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func frames(count):
 for i in count:
  await physics_frame
  await process_frame
func jump_and_check(hero, label):
 check(hero.is_on_floor(), label + ' grounded before jump')
 Input.action_press('vikram_jump')
 await frames(2)
 Input.action_release('vikram_jump')
 check(hero.velocity.y < 0 and hero._jump_sound.playing and hero._jump_sound.stream == CLIP, label + ' actual jump uses shared Marvi clip')
 check(hero._jump_sound.pitch_scale == 1.0 and hero._jump_sound.volume_db == -8.0, label + ' keeps shared jump pitch and volume')
func fall_and_check(hero, label):
 hero.position.y -= 55
 hero.velocity = Vector2.ZERO
 hero._jump_sound.stop()
 await frames(3)
 var landed = false
 for i in 90:
  await frames(1)
  if hero.is_on_floor():
   landed = true
   break
 check(landed and hero._jump_sound.playing and hero._jump_sound.stream == CLIP, label + ' falling without jump plays shared cue on landing')
 hero._jump_sound.stop()
 await frames(3)
 check(not hero._jump_sound.playing, label + ' grounded frames do not repeat landing cue')
func run():
 var floor_body := StaticBody2D.new()
 var shape := CollisionShape2D.new()
 var rect := RectangleShape2D.new()
 rect.size = Vector2(1000,20)
 shape.shape = rect
 shape.position.y = 10
 floor_body.add_child(shape)
 root.add_child(floor_body)
 for resource in ['res://scenes/player/Vikram.tscn','res://scenes/player/Marvi.tscn','res://scripts/player/hell_vikram.gd']:
  var loaded = load(resource)
  var hero = loaded.instantiate() if loaded is PackedScene else loaded.new()
  hero.position = Vector2(0,-1)
  root.add_child(hero)
  await frames(8)
  await jump_and_check(hero, resource.get_file())
  check(not hero.sound.playing or hero.sound.stream.resource_path != 'res://assets/vikram/jump.wav', 'legacy jump is never layered')
  await frames(55)
  check(hero.is_on_floor() and not hero.sound.playing, 'landing after jump does not play the legacy player sound')
  await fall_and_check(hero, resource.get_file())
  hero.queue_free()
  await process_frame
 floor_body.queue_free()
 await process_frame
 var desert = load('res://Levels/desert_level.tscn').instantiate()
 root.add_child(desert)
 current_scene = desert
 desert.tutorial.close_book()
 await create_timer(1.2).timeout
 paused = false
 for enemy in desert.bandits: enemy.set_physics_process(false)
 await frames(8)
 await jump_and_check(desert.player, 'Pabuji mounted')
 await frames(65)
 await fall_and_check(desert.player, 'Pabuji mounted')
 desert.player.toggle_mount()
 await frames(65)
 check(not desert.player.mounted, 'Pabuji dismount completes')
 await jump_and_check(desert.player, 'Pabuji on foot')
 await frames(65)
 await fall_and_check(desert.player, 'Pabuji on foot')
 desert.queue_free()
 await process_frame
 print('SHARED JUMP AUDIO: %d failures' % failures)
 quit(1 if failures else 0)
