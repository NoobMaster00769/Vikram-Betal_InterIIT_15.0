extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame
		await process_frame

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: "+label)
	else:
		failures += 1
		push_error("FAIL: "+label)

func wait_for_scene(path: String) -> bool:
	for i: int in range(300):
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await frames(1)
	return false

func run_checks() -> void:
	change_scene_to_file("res://scenes/menu/MainMenu.tscn")
	await scene_changed
	for i: int in range(120):
		if not current_scene.busy:
			break
		await frames(1)
	current_scene._begin()
	if not await wait_for_scene("res://scenes/intro/IntroSequence.tscn"):
		check(false,"Main menu starts the opening intro")
		quit(1)
		return
	current_scene.finish()
	if not await wait_for_scene("res://Levels/vikram_main_level.tscn"):
		check(false,"Opening intro loads the playable forest")
		quit(1)
		return
	await frames(90)
	var level: Node2D = current_scene
	var player: CharacterBody2D = level.player
	check(player.is_on_floor() and player.position.x > level.left_edge and player.position.x < level.right_edge,"Menu and intro spawn Vikram on the current starting bank")
	check(player.is_visible_in_tree() and player.sprite.is_visible_in_tree() and player.control_enabled,"Vikram is visible and controllable")
	var camera_rect := Rect2(level.camera.get_screen_center_position()-root.get_visible_rect().size/level.camera.zoom*0.5,root.get_visible_rect().size/level.camera.zoom)
	check(camera_rect.has_point(player.global_position+Vector2(0,-20)),"Camera includes Vikram at spawn")
	player.position.y = 500
	await frames(30)
	check(player.is_on_floor() and player.position.distance_to(player.spawn_point)<1,"Falling respawns Vikram on the same safe bank")
	var encounter: Node = level.get_node("BetalTreeEncounter")
	check(level.get_node("Shrine") is Marker2D and encounter.shrine_point == level.get_node("Shrine").global_position,"Invisible shrine marker preserves the story destination")
	encounter.completed = true
	encounter._capture_betal()
	player.global_position = encounter.shrine_point
	await frames(60)
	check(encounter.busy and encounter.cutscene.sequence_id == "nachiketa_intro","Story trigger still starts Nachiketa without shrine artwork")
	print("FOREST START CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
