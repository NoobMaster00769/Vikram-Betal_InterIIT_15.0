extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func check(ok: bool, label: String):
 print(("PASS: " if ok else "FAIL: ") + label)
 if not ok: failures += 1
func run():
 var second = load("res://scenes/levels/heavy_slicer.tscn").instantiate()
 root.add_child(second)
 second.attack()
 second.sprite.set_frame_and_progress(5,0)
 check(second.whoosh.playing, "second guardian plays actual Whoosh on slash frame")
 check(second.whoosh.volume_db == 4.0 and second.whoosh.bus == &"CombatEffects" and second.whoosh.attenuation == 1.0, "second guardian sword uses restored baseline volume")
 var third = load("res://scenes/levels/lord_of_flames.tscn").instantiate()
 root.add_child(third)
 third.attack()
 third.sprite.set_frame_and_progress(third.attack_sound_frame,0)
 check(third._attack_audio.playing, "third guardian sword plays on authored frame")
 check(third._attack_audio.volume_db == 4.0 and third._attack_audio.attenuation == 1.0, "third guardian sword uses restored baseline volume and attenuation")
 second.queue_free()
 third.queue_free()
 await process_frame
 quit(1 if failures else 0)
