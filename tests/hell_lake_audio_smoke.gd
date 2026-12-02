extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func frames(count):
 for i in count:
  await physics_frame
  await process_frame
func run():
 var level = load('res://Levels/hell_level.tscn').instantiate()
 root.add_child(level)
 current_scene = level
 level.tutorial.close_book()
 while level.tutorial.closing: await process_frame
 paused = false
 level.set_physics_process(false)
 await frames(8)
 check(not level.lake_ambience.playing, 'lake remains silent on upper floor')
 check(level.lake_ambience.stream.loop and level.lake_ambience.process_mode == Node.PROCESS_MODE_PAUSABLE, 'lake loops and follows game pause')
 for guardian in level.guardians: guardian.allow_passage()
 level.active_index = 3
 level.player.position = Vector2(353,288)
 level.player.velocity = Vector2.ZERO
 await frames(12)
 check(level.player.is_on_floor() and level.lake_ambience.playing, 'landing on final floor starts lake ambience')
 var before: float = level.lake_ambience.get_playback_position()
 await frames(8)
 check(level.lake_ambience.get_playback_position() >= before, 'exploration does not restart lake audio every frame')
 level.player.position = Vector2(704,464)
 level.player.velocity = Vector2.ZERO
 await frames(8)
 level._update_boat_prompt()
 level.boat_departed.connect(func(): pass)
 check(level.try_board_boat(), 'real boat interaction starts boarding')
 var observed := {}
 var unexpected_stop := false
 for i in 900:
  await physics_frame
  await process_frame
  observed[level.phase] = true
  if level.phase in ['boarding','sailing','disembarking','door_opening'] and not level.lake_ambience.playing:
   unexpected_stop = true
  if level.phase == 'departed': break
 check(observed.has('sailing') and observed.has('disembarking') and observed.has('door_opening'), 'real crossing reaches other shore and opens gate')
 check(not unexpected_stop, 'lake continues throughout boarding crossing disembark and gate approach')
 check(level.door_opened and not level.lake_ambience.playing, 'entering far gate stops lake ambience')
 level._update_lake_ambience()
 check(not level.lake_ambience.playing, 'lake does not restart after gate entry')
 level.queue_free()
 await process_frame
 print('LAKE AMBIENCE: %d failures' % failures)
 quit(1 if failures else 0)
