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

func run() -> void:
	var scene = load("res://Levels/desert_level.tscn").instantiate()
	for marker in scene.get_node("EnemySpawns").get_children():
		marker.enabled = false
	root.add_child(scene)
	current_scene = scene
	await frames(20)
	var player = scene.player
	for animation in player.mounted_frames.get_animation_names():
		var texture = player.mounted_frames.get_frame_texture(animation,0)
		check(texture.atlas.resource_path.begins_with("res://assets/pabuji/updated/mounted/") and texture.region.size == Vector2(64,64), "%s uses the updated mounted sheet at native frame size" % animation)
	var initial: Vector2 = player.position
	player.start_attack()
	check(player.sprite.animation == "attack_idle", "Stationary mounted attacks use the supplied idle-horse variant")
	await frames(10)
	check(player.position.distance_to(initial) < 0.5, "Stationary mounted attacks do not make the horse slide")
	Input.action_press("vikram_right")
	await frames(3)
	check(player.sprite.animation == "attack" and player.velocity.x > 0, "Moving during a mounted attack switches to the galloping variant")
	Input.action_release("vikram_right")
	await frames(45)
	player.toggle_mount()
	check(player.sprite.sprite_frames.get_frame_texture("dismount",0).atlas.resource_path.ends_with("updated/mounted/MountOff.png"), "Dismount uses the revised Pabuji-MountOff strip")
	await frames(45)
	check(not player.mounted and player.trapped_horse.sprite_frames.get_frame_texture("idle",0).atlas.resource_path.ends_with("updated/horse/Idle.png"), "Parked horse uses the matching updated horse art")
	check(player.foot_frames.get_frame_texture("idle",0).atlas.resource_path == "res://assets/pabuji/updated/on_foot/Idle.png", "On-foot animations use the newly supplied pack")
	player.toggle_mount()
	await frames(45)
	check(player.mounted and player.trapped_horse == null, "Updated mount animation returns to the mounted controller")
	print("UPDATED PABUJI ANIMATIONS: %d failure(s)" % failures)
	quit(1 if failures else 0)
