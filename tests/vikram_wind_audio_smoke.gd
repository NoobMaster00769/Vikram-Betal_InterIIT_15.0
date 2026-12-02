extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func check(ok, label):
 print(('PASS: ' if ok else 'FAIL: ') + label)
 if not ok: failures += 1
func run():
 var level = load('res://Levels/vikram_main_level.tscn').instantiate()
 root.add_child(level)
 current_scene = level
 var air = level.get_node('TreeAtmosphere')
 air.set_process(false)
 air.wind_direction = 1.0
 air._update_wind_audio(false)
 check(air.wind_audio.playing and air.wind_audio.stream.loop, 'visible Vikram breeze starts looping supplied wind')
 air.wind_direction = 0.0
 air._update_wind_audio(false)
 check(not air.wind_audio.playing, 'no wind means no wind audio')
 air.wind_direction = -1.0
 air._update_wind_audio(false)
 check(air.wind_audio.playing, 'reversed wind plays supplied sound')
 air._update_wind_audio(true)
 check(not air.wind_audio.playing, 'disabled wind effect silences audio')
 air._update_wind_audio(false)
 root.remove_child(level)
 check(not air.wind_audio.playing, 'leaving Vikram level stops wind immediately')
 level.free()
 paused = false
 check(root.find_children('WindSound','AudioStreamPlayer',true,false).is_empty(), 'wind player does not persist into other levels')
 print('VIKRAM WIND AUDIO: %d failures' % failures)
 quit(1 if failures else 0)
