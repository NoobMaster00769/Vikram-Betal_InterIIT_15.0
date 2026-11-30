extends SceneTree
## Godot --headless --path . --script res://tests/mandala_smoke.gd
var failures := 0
var game: Control

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value: print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _run() -> void:
	game = load("res://scenes/minigames/mandala.tscn").instantiate()
	game.pause_level_while_open = false
	root.add_child(game)
	await process_frame
	check(game.heritage_page.visible and not game.reference_page.visible, "Initial spread shows heritage without overlapping reference content")
	check(game.tile_nodes.size() == 25 and game.correctly_oriented == 1 and game.tile_steps[12] == 0, "The center is upright while the other 24 fragments begin scrambled")
	check(is_equal_approx(game.board_rect.get_center().x, game.LEFT_CENTER), "Board is centered on the left paper")
	check(is_equal_approx(game.reference_image.position.x + game.reference_image.size.x / 2, game.RIGHT_CENTER), "Reference is centered on the right paper")
	check(not game.has_method("_undo") and game.page_tabs.size() == 2, "Reference bookmark is available without legacy undo controls")
	check(game.tile_overlay.get_index() > game.tile_nodes[-1].get_index(), "Tile indicators render above the artwork")
	var before_turn: Array = game.tile_steps.duplicate()
	game._set_reference_open(true)
	check(game._page_turning and not game.puzzle_page.visible, "Bookmark starts a physical page turn")
	while game._page_turning:
		await process_frame
	check(game.reference_open and game.reference_page.visible and not game.heritage_page.visible and game.puzzle_page.visible and game.tile_steps == before_turn and game.moves == 0, "Page turn reveals reference without changing puzzle state")
	await game._set_reference_open(false)
	check(not game.reference_open and game.heritage_page.visible and not game.reference_page.visible, "Reverse page turn restores heritage")
	var initial: int = game.tile_steps[0]
	for i in 7: game._rotate_tile(0, 1)
	await create_timer(0.7).timeout
	check(game.tile_steps[0] == posmod(initial + 7, 4), "Rapid turns preserve the intended orientation")
	check(is_equal_approx(fposmod(game.tile_nodes[0].rotation, TAU), game.tile_steps[0] * PI / 2), "Rapid turns settle at the exact visible angle")
	check(is_equal_approx(game.tile_nodes[0].scale.x, 1.0) and game.tile_nodes[0].modulate == Color.WHITE, "Rotation preserves tile size and settles to the original color")
	check(game.moves == 7, "Rapid turns count every click")
	game._selected_cell = Vector2i.ZERO
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_RIGHT
	game._handle_board_key(key)
	check(game._selected_cell == Vector2i(1, 0), "Arrow key selects the neighbouring tile")
	var previous: int = game.tile_steps[1]
	key.keycode = KEY_E
	game._handle_board_key(key)
	await create_timer(0.7).timeout
	check(game.tile_steps[1] == posmod(previous + 1, 4), "Keyboard rotates the selected tile")
	game.allow_counter_clockwise = false
	key.keycode = KEY_Q
	previous = game.tile_steps[1]
	game._handle_board_key(key)
	check(game.tile_steps[1] == previous, "Counter-clockwise preference is respected")
	game.allow_counter_clockwise = true
	var completions: Array = []
	game.completed.connect(func(): completions.append(true))
	for i in game.tile_steps.size():
		while game.tile_steps[i] != 0: game._rotate_tile(i, 1)
	check(not game.solved, "Completion waits until all tile animations settle")
	await create_timer(0.7).timeout
	check(game.solved and completions.size() == 1, "Restoring all tiles emits completion once")
	check(game.result_panel.visible and game.result_shade.visible and game.continue_button.has_focus(), "Completion panel is readable and keyboard focused")
	check(not game.result_body.text.contains("\\n"), "Completion message uses a real line break")
	check(game.result_shade.z_index > game.tile_overlay.z_index and game.result_panel.z_index > game.result_shade.z_index, "Board and effects stay behind the completion overlay")
	for node in game.puzzle_page.get_children():
		if node is Label:
			check(node.position.y + node.size.y <= 950, "Page text stays inside the bottom paper border: " + node.text)

	game._check_win()
	check(completions.size() == 1, "Repeated checks cannot duplicate completion")
	var exits: Array = []
	game.exit_requested.connect(func(): exits.append(true))
	game.close_book()
	check(exits.is_empty(), "Closing waits for its final frame before returning to host")
	await create_timer(0.7).timeout
	check(exits.size() == 1 and not paused, "Continue preserves the host exit and pause contract")
	# A different board size and reduced-motion preference exercise the other path.
	var prefs := root.get_node("Preferences")
	var previous_motion: bool = prefs.values.reduced_motion
	prefs.values.reduced_motion = true
	game = load("res://scenes/minigames/mandala.tscn").instantiate()
	game.grid_size = 3
	game.pause_level_while_open = false
	root.add_child(game)
	await process_frame
	check(game.heritage_page.visible and not game.reference_page.visible, "Reduced motion starts on a single heritage page")
	game._set_reference_open(true)
	check(game.reference_page.visible and not game.heritage_page.visible, "Reduced motion reference tab hides heritage immediately")
	game._set_reference_open(false)
	check(game.heritage_page.visible and not game.reference_page.visible, "Reduced motion heritage tab hides reference immediately")
	game._rotate_tile(0, 1)
	check(game.tile_nodes.size() == 9 and is_equal_approx(game.tile_nodes[0].rotation, game._target_angles[0]), "Reduced motion applies exact rotations on a 3x3 board")
	game.close_book()
	prefs.values.reduced_motion = previous_motion
	print("Mandala smoke: %d failures" % failures)
	quit(failures)
