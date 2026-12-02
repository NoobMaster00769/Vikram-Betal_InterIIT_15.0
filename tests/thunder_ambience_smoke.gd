extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func run():
 var thunder = root.get_node('ThunderAmbience')
 check(not thunder.audio.playing, 'thunder stays silent outside Hell')
 var hell = load('res://Levels/hell_level.tscn').instantiate()
 root.add_child(hell)
 current_scene = hell
 check(thunder.audio.process_mode == Node.PROCESS_MODE_ALWAYS and not thunder.audio.stream_paused, "thunder remains audible during the opening tutorial pause")
 hell.tutorial.close_book()
 await create_timer(1.2).timeout
 paused = false
 hell.set_physics_process(false)
 hell.player.set_physics_process(false)
 check(thunder.audio.playing and thunder.audio.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, 'entering actual Hell level starts looping thunder')
 check(thunder.audio.volume_db == -11.0, 'thunder base volume is raised by another 3 dB')
 check(thunder.audio.stream.get_length() < 8.0 and thunder.audio.stream.get_length() > 7.0, 'thunder loop trims soft gaps to less than eight seconds')
 for path in ['res://scenes/minigames/mandala.tscn','res://scenes/minigames/NachiketaRhythm.tscn','res://scenes/minigames/chess.tscn']:
  var game = load(path).instantiate()
  root.add_child(game)
  check(thunder.audio.stream_paused, path.get_file() + ' immediately silences thunder')
  await create_timer(0.08).timeout
  check(thunder.audio.stream_paused, 'thunder remains silent throughout minigame')
  game.queue_free()
  await process_frame
  paused = false
  check(not thunder.audio.stream_paused and thunder.audio.playing, 'thunder resumes after minigame closes')
 var first := Node.new()
 var second := Node.new()
 root.add_child(first)
 root.add_child(second)
 thunder.suspend_for_minigame(first)
 thunder.suspend_for_minigame(second)
 first.queue_free()
 await process_frame
 check(thunder.audio.stream_paused, 'overlapping minigames keep thunder muted')
 second.queue_free()
 await process_frame
 check(not thunder.audio.stream_paused, 'last closing minigame restores ambience')
 root.remove_child(hell)
 check(not thunder.audio.playing, 'leaving Hell stops thunder immediately')
 hell.free()
 var standalone = load('res://scenes/minigames/chess.tscn').instantiate()
 root.add_child(standalone)
 standalone.queue_free()
 await process_frame
 paused = false
 check(not thunder.audio.playing, 'closing a standalone minigame outside Hell cannot start thunder')
 print('THUNDER AMBIENCE: %d failures' % failures)
 quit(1 if failures else 0)
