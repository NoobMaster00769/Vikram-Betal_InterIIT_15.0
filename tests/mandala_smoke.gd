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
	check(game._page_turn_audio.playing and game._page_turn_audio.stream.resource_path == "res://assets/menu/sounds/paper.wav", "Bookmark plays the main menu paper cue")
	while game._page_turning:
		await process_frame
	check(game.reference_open and game.reference_page.visible and not game.heritage_page.visible and game.puzzle_page.visible and game.tile_steps == before_turn, "Page turn reveals reference without changing puzzle state")
	await game._set_reference_open(false)
	check(not game.reference_open and game.heritage_page.visible and not game.reference_page.visible, "Reverse page turn restores heritage")
	while game.tile_steps[0] != 1: game._rotate_tile(0, -1)
	for i in 7: game._rotate_tile(0, 1)
	await create_timer(0.7).timeout
	check(game.tile_steps[0] == 0, "Rapid turns cannot overshoot the matching orientation")
	check(is_equal_approx(game.tile_nodes[0].rotation, TAU), "Rapid turns settle at the exact visible angle")
	check(is_equal_approx(game.tile_nodes[0].scale.x, 1.0) and game.tile_nodes[0].modulate == Color.WHITE, "Rotation preserves tile size and settles to the original color")
	while game.tile_steps[1] != 1: game._rotate_tile(1, -1)
	game._selected_cell = Vector2i.ZERO
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_RIGHT
	game._handle_board_key(key)
	check(game._selected_cell == Vector2i(1, 0), "Arrow key selects the neighbouring tile")
	var previous: int = game.tile_steps[1]
	key.keycode = KEY_E
	game._handle_board_key(key)
	var slide: AudioStreamPlayer = game._turn_audio[1]
	var turn: Tween = game.tile_tweens[1]
	check(slide.playing and slide.stream == game.TURN_SOUND, "An ordinary turn starts the slide cue")
	await turn.finished
	check(absf(turn.get_total_elapsed_time() - slide.stream.get_length() / slide.pitch_scale) < 0.05, "The ordinary turn matches the slide duration")
	check(game.tile_steps[1] == posmod(previous + 1, 4), "Keyboard rotates the selected tile")
	game.allow_counter_clockwise = false
	key.keycode = KEY_Q
	previous = game.tile_steps[1]
	game._handle_board_key(key)
	check(game.tile_steps[1] == previous, "Counter-clockwise preference is respected")
	game.allow_counter_clockwise = true
	while game.tile_steps[2] != 1: game._rotate_tile(2, -1)
	game._rotate_tile(2, -1)
	var match_cue: AudioStreamPlayer = game._turn_audio[2]
	var match_turn: Tween = game.tile_tweens[2]
	check(not game.solved and match_cue.playing and match_cue.stream == game.MATCH_SOUND, "A matching tile plays the tock cue before the board is solved")
	check(is_zero_approx(game._glow[2]), "A matching tile waits until it finishes turning to glow")
	await match_turn.finished
	check(absf(match_turn.get_total_elapsed_time() - match_cue.stream.get_length() / match_cue.pitch_scale) < 0.05, "The matching turn matches the slide and tock duration")
	check(game._glow[2] > 0.0, "A matching tile glows when it settles")
	var aligned_angle: float = game.tile_nodes[2].rotation
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.position = Vector2(2.5, 0.5) * game.cell_size
	for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		click.button_index = button
		game._on_board_input(click)
	for turn_key in [KEY_E, KEY_Q]:
		key.keycode = turn_key
		game._handle_board_key(key)
	check(game.tile_steps[2] == 0 and is_equal_approx(game.tile_nodes[2].rotation, aligned_angle), "A settled tile ignores mouse and keyboard turns")
	var completions: Array = []
	game.completed.connect(func(): completions.append(true))
	for i in game.tile_steps.size():
		while game.tile_steps[i] != 0: game._rotate_tile(i, 1)
	check(not game.solved, "Completion waits until all tile animations settle")
	var final_turn: Tween = game.tile_tweens[-1]
	var final_cue: AudioStreamPlayer = game._turn_audio[-1]
	check(final_cue.playing and final_cue.stream == game.MATCH_SOUND, "The final tile also plays its own match cue")
	await final_turn.finished
	check(game.solved and completions.size() == 1, "Restoring all tiles emits completion once")
	check(game._glow[3] > 0.0, "Newly matched tiles still glow as the result appears")
	check(game.result_panel.visible and game.result_shade.visible and game.continue_button.has_focus(), "Completion panel is readable and keyboard focused")
	check(game._solved_glow > 0.0 and absf(game.result_panel.get_rect().get_center().x - 960.0) < 1.0, "The completed board glows beneath the centered result panel")
	check(not game.result_body.text.contains("\\n"), "Completion message uses a real line break")
	check(game.result_shade.z_index > game.tile_overlay.z_index and game.result_panel.z_index > game.result_shade.z_index, "Board and effects stay behind the completion overlay")
	for node in game.puzzle_page.get_children():
		if node is Label:
			check(node.position.y + node.size.y <= 950, "Page text stays inside the bottom paper border: " + node.text)

	game._check_win()
	check(completions.size() == 1, "Repeated checks cannot duplicate completion")
	await create_timer(0.9).timeout
	check(is_zero_approx(game._glow[3]) and game._solved_glow >= game.SOLVED_GLOW_REST, "The full board keeps glowing after the tile effects fade")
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
	check(game._page_turn_audio.playing, "Reduced motion still plays the page turn cue")
	game._set_reference_open(false)
	check(game.heritage_page.visible and not game.reference_page.visible, "Reduced motion heritage tab hides reference immediately")
	game._rotate_tile(0, 1)
	check(game.tile_nodes.size() == 9 and is_equal_approx(game.tile_nodes[0].rotation, game._target_angles[0]), "Reduced motion applies exact rotations on a 3x3 board")
	while game.tile_steps[0] != 0: game._rotate_tile(0, 1)
	check(game._glow[0] > 0.0, "Reduced motion gives immediate feedback on a matching tile")
	check(game._turn_audio[0].playing and game._turn_audio[0].stream == game.MATCH_SOUND, "Reduced motion plays the match cue")
	game._rotate_tile(0, -1)
	check(game.tile_steps[0] == 0, "Reduced motion locks matching tiles immediately")
	await create_timer(0.65).timeout
	check(is_zero_approx(game._glow[0]), "Match glow fades out")
	game.close_book()
	prefs.values.reduced_motion = previous_motion
	print("Mandala smoke: %d failures" % failures)
	quit(failures)
