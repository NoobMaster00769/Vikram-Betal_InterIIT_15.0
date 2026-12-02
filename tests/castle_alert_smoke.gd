extends SceneTree
var failures := 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: "+label)
	else:
		failures += 1
		push_error("FAIL: "+label)

func run_checks() -> void:
	change_scene_to_file("res://Levels/Castle_Level.tscn")
	await scene_changed
	var level := current_scene
	level.tutorial.close_book()
	var middle: CharacterBody2D = level.get_node("Guards/MiddleHelmet")
	var stairs: CharacterBody2D = level.get_node("Guards/StairPatrol")
	var sentry: CharacterBody2D = level.get_node("Guards/BarrelSentry")
	check(middle.kind=="pagri" and middle.sprite.sprite_frames.get_frame_texture("idle",0).atlas.resource_path.ends_with("guard_pagri.png"),"Middle walkway now uses pagri behavior and artwork")
	check(stairs.kind=="helmet" and stairs.sprite.sprite_frames.get_frame_texture("idle",0).atlas.resource_path.ends_with("guard_helmet.png"),"Stair patrol now uses helmet behavior and artwork")
	check(middle.point_a==Vector2(640,-386) and middle.point_b==Vector2(770,-386) and stairs.point_a==Vector2(531,-210) and stairs.point_b==Vector2(805,-210),"Swapped guards use the authored patrol routes")
	check(sentry.kind=="helmet" and sentry.sprite.sprite_frames.get_frame_texture("idle",0).atlas.resource_path.ends_with("guard_helmet.png"),"The sentry beneath the barrel uses helmet behavior and artwork")
	check(sentry.stationary and sentry.facing==-1 and not sentry.sprite.flip_h and sentry.point_a==Vector2(368,-563),"The helmet sentry stays beneath the barrel and faces left")
	middle.suspicion=0
	check(middle.detection_stage()==0,"No detection mark when unaware")
	middle.suspicion=0.1
	check(middle.detection_stage()==1,"Initial suspicion shows one yellow exclamation")
	middle.suspicion=0.6
	check(middle.detection_stage()==2,"Increasing suspicion shows two orange exclamations")
	middle.suspicion=1
	check(middle.detection_stage()==3,"Caught threshold shows three red exclamations")
	level.caught()
	check(middle.detection_stage()==3,"Caught marks remain visible during the caught animation")
	middle.knock_down()
	check(middle.detection_stage()==0,"Resting guard has no detection marks")
	middle.reset_guard()
	check(middle.detection_stage()==0,"Retry clears exclamation marks")
	print("CASTLE ALERT CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
