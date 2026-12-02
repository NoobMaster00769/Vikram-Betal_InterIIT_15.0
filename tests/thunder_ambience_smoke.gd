extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func run():
 var thunder = root.get_node('ThunderAmbience')
 check(thunder.audio.playing and thunder.audio.stream.loop, 'thunder starts globally and loops')
 check(thunder.audio.volume_db == -14.0, 'thunder rumble is 8 dB louder')
 check(absf(thunder.audio.stream.get_length() - 16.0) < 0.1, 'thunder uses the trimmed 16 second rumble')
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
 print('THUNDER AMBIENCE: %d failures' % failures)
 quit(1 if failures else 0)
