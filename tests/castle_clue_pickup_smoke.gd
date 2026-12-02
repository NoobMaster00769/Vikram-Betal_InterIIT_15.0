extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("run_checks")

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame
		await process_frame

func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		failures += 1
		push_error(message)

func run_checks() -> void:
	change_scene_to_file("res://Levels/Castle_Level.tscn")
	await scene_changed
	var level: Node2D = current_scene
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	for guard: CharacterBody2D in level.guards:
		guard.set_physics_process(false)
	var watchman: CharacterBody2D = level.get_node("Guards/DoorWatchman")
	var page: Node2D = level.get_node("CluePage")
	level.player.global_position = watchman.global_position+Vector2(16,0)
	level.player.velocity = Vector2.ZERO
	await frames(10)
	level._choose_interaction()
	check(level.target == watchman, "Clue guard offers a takedown")
	level.interact()
	# Alternate presses throughout the attack and well after the paper lands.
	for i in range(45):
		Input.action_press("vikram_interact")
		await frames(1)
		Input.action_release("vikram_interact")
		await frames(1)
	check(watchman.resting and page.visible, "Spamming E knocks down the guard and leaves the paper in the world")
	check(not level.clue_pickup_ready and not level.clue_in_flight and not level.clue_page_collected and level.elemental_keys.is_empty(), "Attack spam cannot add the page or keys to inventory")
	var landing: Vector2 = watchman.global_position+Vector2(9,-12)
	check(page.global_position.is_equal_approx(landing), "Paper completes its fall before pickup")
	Input.action_press("vikram_interact")
	await frames(35)
	check(page.visible and not level.clue_pickup_ready, "Holding E cannot arm or collect the page")
	level.target = page
	level.interact()
	check(page.visible and not level.clue_in_flight, "Pickup validates readiness even if the target was already selected")
	Input.action_release("vikram_interact")
	await frames(30)
	level._choose_interaction()
	check(level.clue_pickup_ready and level.target == page, "Releasing E reveals the separate pickup interaction")
	check(not level.clue_page_collected, "Releasing E alone does not collect the page")
	Input.action_press("vikram_interact")
	await frames(1)
	Input.action_release("vikram_interact")
	check(level.clue_in_flight and not page.visible, "A fresh E press starts the intended pickup flight")
	await create_timer(1.0).timeout
	check(level.clue_page_collected and level.elemental_keys.size() == 4, "Normal pickup still awards the page and four keys")
	if level.clue_viewer.visible:
		level.clue_viewer.close_book()
	print("CASTLE CLUE PICKUP CHECKS: %d failures" % failures)
	quit(1 if failures else 0)
