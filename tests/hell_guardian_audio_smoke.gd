extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func run():
 var hell = load('res://Levels/hell_level.tscn').instantiate()
 var expected = ['blood_king_slash.wav','heavy_slicer_slash.wav','lord_of_flames_slash_4.wav']
 for i in 3:
  var guardian = hell.get_node('Demon %d' % (i+1))
  guardian.get_parent().remove_child(guardian)
  root.add_child(guardian)
  var audio = guardian.get_node('Whoosh') if i == 1 else guardian.get_node('AttackSound')
  var strike_frame = 5 if i == 1 else 3
  check(audio.stream != null and audio.stream.resource_path.ends_with(expected[i]), 'guardian %d uses requested clip' % (i+1))
  check(not audio.playing, 'guardian %d is silent while idle' % (i+1))
  check(audio.volume_db == 4.0, 'guardian %d sword sound uses increased volume' % (i+1))
  for attempt in 2:
   var starts: Array = []
   var capture = func():
    if audio.playing and starts.is_empty(): starts.append(guardian.sprite.frame)
   guardian.sprite.frame_changed.connect(capture)
   guardian.attack()
   check(not audio.playing, 'guardian %d has no premature windup audio' % (i+1))
   await create_timer(0.40).timeout
   check(starts.size() == 1 and starts[0] == strike_frame, 'guardian %d attack %d starts audio exactly on strike frame %d' % [i+1,attempt+1,strike_frame])
   guardian.sprite.frame_changed.disconnect(capture)
   await create_timer(0.9).timeout
   check(guardian.sprite.animation == &'idle' and not audio.playing, 'guardian %d completes attack and sound without looping' % (i+1))
  guardian.allow_passage()
  check(not audio.playing, 'guardian %d stops attack audio on passage' % (i+1))
  guardian.queue_free()
  await process_frame
 hell.free()
 print('HELL GUARDIAN AUDIO: %d failures' % failures)
 quit(1 if failures else 0)
