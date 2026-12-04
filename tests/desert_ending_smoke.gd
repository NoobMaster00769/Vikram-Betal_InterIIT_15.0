extends SceneTree
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		failures += 1

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("TEMP").path_join(name+".png")
	root.get_texture().get_image().save_png(path)
	print("CAPTURE: "+path)

func run() -> void:
	var level = load("res://Levels/desert_level.tscn").instantiate()
	level.return_to_betal_on_completion = false
	for marker in level.get_node("EnemySpawns").get_children():
		marker.enabled = false
	root.add_child(level)
	current_scene = level
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	await frames(20)
	var player = level.player
	var ending = level.ending
	var lever = level.get_node("Lever")
	var preferences = root.get_node("Preferences")
	var reduced: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = false
	check(ending.cage_window.visible and is_zero_approx(ending.cage.rotation_degrees) and not level.completed, "Cows begin inside the closed cage")
	var cows: int = 0
	var coats: Dictionary = {}
	for cow in ending.get_children():
		if cow.has_method("_process") and cow.get("coat") != null:
			cows += 1
			coats[cow.coat] = true
			check(cow.sprite.animation == "idle" and cow.sprite.sprite_frames.get_frame_count("eat") == 9, "Cow has idle and grazing animation frames")
			cow.cycle = 0
			cow._process(1.0 / 60.0)
			check(cow.sprite.animation == "eat", "Cow naturally switches to eating")
	check(cows == 9 and coats.size() == 2, "The final cage contains nine cows with two coat colors")
	check(ending.cows.all(func(cow): return cow.position.x > ending.cage_window.position.x and cow.position.x < ending.cage_window.position.x + ending.cage_window.size.x), "All cows start between the cage walls")
	check(not level.has_node("TrackCage") and not level.has_node("RidgeCage") and not level.get_node("PabujiHUD").get_children().any(func(node): return node is Label and node.text.begins_with("Cattle rescued")), "There is one cattle stop and no rescue counter")
	check(not lever.try_pull(player), "The lever cannot be pulled remotely")
	player.position = Vector2(level.finish_x,-98)
	player.velocity = Vector2.ZERO
	await frames(15)
	check(not level.completed, "Walking to the level boundary does not skip the ending")
	player.position = Vector2(4030,-98)
	player.velocity = Vector2.ZERO
	await frames(15)
	check(lever.can_interact(player) and lever.prompt.requested, "Lever shows a nearby interaction prompt")
	check(lever.art.material is ShaderMaterial and lever.art.animation == &"pull"
		and lever.art.sprite_frames.get_frame_count(&"pull") == 15
		and not lever.art.sprite_frames.get_animation_loop(&"pull"), "Lever has the outlined 15-frame one-shot pull animation")
	await capture("desert_ending_before")
	var completion_events := [0]
	level.level_completed.connect(func(): completion_events[0] += 1)
	Input.action_press("vikram_interact")
	for i in range(120):
		if ending.active:
			break
		await frames(1)
	Input.action_release("vikram_interact")
	check(lever.used and ending.active and player.mounted and player.dismount_left == 0, "Holding E pulls the lever without dismounting Pabuji")
	check(not level.completed and not player.control_enabled, "Controls lock during the reveal and completion waits for it")
	check(lever.art.is_playing(), "Pulling the lever starts the animation")
	await frames(35)
	check(ending.cage_window.visible and ending.cage.rotation_degrees > 0 and ending.cage.rotation_degrees < 90, "Front gate swings outward and up")
	var pivot: Vector2 = ending.cage.pivot_offset
	check((ending.cage.get_transform() * pivot).is_equal_approx(pivot) and is_equal_approx(ending.hinge_pin.rotation_degrees, ending.cage.rotation_degrees), "Hinge stays anchored and its pin turns with the gate")
	var all_grounded := true
	for tick in 100:
		await frames(1)
		if ending.cows.any(func(cow): return cow.walking_out):
			all_grounded = all_grounded and ending.cows.all(func(cow): return is_zero_approx(cow.position.y))
	check(ending.cows.any(func(cow): return cow.walking_out and cow.sprite.animation == &"walk") and not level.completed, "The rescue camera holds as the cows walk out")
	var camera_position: Vector2 = level.camera.position
	for tick in 300:
		await frames(1)
		all_grounded = all_grounded and ending.cows.all(func(cow): return is_zero_approx(cow.position.y))
		if level.completed:
			break
	check(all_grounded, "The herd settles before its first step and stays grounded through the exit")
	check(level.completed and ending.completed and is_equal_approx(ending.cage.rotation_degrees, 90.0) and ending.cows_through_gate == 2, "Rescue completes when the first two cows clear the open gate")
	check(ending.cows.any(func(cow): return cow.walking_out) and level.camera.position == camera_position, "The herd keeps moving after completion while the camera holds")
	check(lever.art.frame == 14 and not lever.art.is_playing(), "Lever holds the fully pulled pose")
	check(completion_events[0] == 1 and not lever.try_pull(player), "Ending is one-shot and cannot replay")
	await capture("desert_ending_after")
	preferences.values.reduced_motion = reduced
	print("DESERT ENDING: %d failure(s)" % failures)
	quit(1 if failures else 0)
