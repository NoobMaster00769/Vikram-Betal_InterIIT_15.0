extends SceneTree
## Godot --headless --path . --script res://tests/chess_smoke.gd
var failures := 0
var game: Control

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, description: String) -> void:
	if value:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _run() -> void:
	game = load("res://scenes/minigames/chess.tscn").instantiate()
	game.pause_level_while_open = false
	root.add_child(game)
	await process_frame
	game.set_process(false)
	for i in game.LAYOUTS.size():
		game.start(i)
		check(game._has_player_reply(game._enemies), "Layout %d starts with a legal move" % i)
		var route := _find_route()
		check(not route.is_empty(), "Layout %d can be won against moving guardians" % i)
		game.start(i)
		for target in route:
			await game._try_move(target)
		check(game._state == game.State.WON, "Layout %d completes through the real turn flow" % i)

	game.start(0)
	var original: Vector2i = game._raja
	game._turn_page()
	check(game._page_turn_audio.playing and game._page_turn_audio.stream.resource_path == "res://assets/menu/sounds/paper.wav", "A chess page turn starts the shared paper sound")
	while game._turning:
		await process_frame
	game._try_move(original + Vector2i.LEFT)
	check(game._rules_open and game._raja == original, "Rules spread locks board input")
	await game._turn_page()
	check(game._raja == original and game._moves == 0, "Returning preserves the board")

	game._enemies = [{"type": game.Piece.RATHA, "pos": Vector2i(0, 2)}]
	game._raja = Vector2i(2, 3)
	game._rebuild_board_state()
	await game._try_move(Vector2i(2, 2))
	check(game._raja == Vector2i(2, 3) and game._moves == 0, "Watched destination never costs a turn")
	check(game._notice.contains("Watched"), "Blocked move explains why")

	game._enemies = [{"type": game.Piece.PADATI, "pos": Vector2i(2, 2)}]
	game._rebuild_board_state()
	check(game._legal_target(Vector2i(2, 2)), "Unguarded capture is highlighted")
	game._enemies.append({"type": game.Piece.RATHA, "pos": Vector2i(0, 2)})
	game._rebuild_board_state()
	check(not game._legal_target(Vector2i(2, 2)), "Defended capture has no legal marker")
	await game._try_move(Vector2i(2, 2))
	check(game._raja == Vector2i(2, 3) and game._enemies.size() == 2, "Defended capture is rejected")
	game._enemies.remove_at(1)
	game._rebuild_board_state()
	await game._try_move(Vector2i(2, 2))
	check(game._enemies.is_empty() and game._moves == 1, "Safe capture removes guardian and finishes turn")

	# A confined corner has no safe replies, even including captures.
	game._raja = Vector2i(0, 4)
	game._enemies = [{"type": game.Piece.RATHA, "pos": Vector2i(1, 0)}, {"type": game.Piece.RATHA, "pos": Vector2i(4, 3)}]
	game._rebuild_board_state()
	check(not game._has_player_reply(game._enemies), "Trapped position is detected")
	var losses: Array = []
	game.attempt_failed.connect(func(): losses.append(true))
	game._lose()
	check(game._state == game.State.LOST and losses.size() == 1 and game._result_title.text.contains("No Safe"), "Defeat gives a clear reason and emits failure")
	check(not game._result_button.visible, "Failure requires no retry button")
	await create_timer(2.0).timeout
	check(game._state == game.State.PLAYING and game._moves == 0 and game._navigation.visible, "Failure automatically restores the same playable board")
	check(game._navigation.get_child_count() == 2 and game._board_button.tooltip_text == "Board" and game._rules_button.tooltip_text == "How to play", "Navigation contains only the two icon bookmarks")

	# No guardians are needed to demonstrate the two-square loop through
	# actual player moves and completed guardian turns.
	game._enemies = []
	game._raja = Vector2i(3, 4)
	game._rebuild_board_state()
	game._position_counts.clear()
	game._record_position()
	var loss_count: int = losses.size()
	await game._try_move(Vector2i(4, 4))
	await game._try_move(Vector2i(3, 4))
	check(game._state == game.State.PLAYING, "Second occurrence of a position remains playable")
	var before_invalid: Dictionary = game._position_counts.duplicate()
	await game._try_move(Vector2i(0, 0))
	check(game._position_counts == before_invalid, "Invalid clicks never count as repetitions")
	await game._try_move(Vector2i(4, 4))
	await game._try_move(Vector2i(3, 4))
	check(game._state == game.State.LOST and losses.size() == loss_count + 1, "Third occurrence loses and emits failure once")
	check(game._result_title.text.contains("Repeated Three") and not game._result_button.visible, "Repetition loss explains the reason and auto-retries")
	await create_timer(2.0).timeout
	check(game._state == game.State.PLAYING and game._position_counts.size() == 1 and game._position_counts.values()[0] == 1, "Retry clears repetition history and counts the starting board once")
	var original_key: String = game._position_key()
	game._enemies.reverse()
	check(game._position_key() == original_key, "Repetition ignores guardian array order")
	game._enemies.pop_back()
	check(game._position_key() != original_key, "Captures create a different position")
	game.start(0)
	game._enemies[0]["pos"] += Vector2i.RIGHT
	check(game._position_key() != original_key, "A guardian move creates a different position")
	game.start(0)

	game.close_on_victory = false
	game._enemies = []
	game._raja = Vector2i(2, 1)
	game._rebuild_board_state()
	await game._try_move(Vector2i(2, 0))
	check(game._state == game.State.WON and not game._enemy_pending, "Far edge wins before the guardians reply")
	check(game._navigation.visible and not game._rules_button.disabled, "Info bookmark stays available on the victory screen")
	await game._turn_page()
	check(game._rules_open and not game._panel.visible and not game._result_shade.visible, "Victory info opens a readable rules spread")
	check(game._state == game.State.WON, "Reading victory info keeps the completed board")
	await game._turn_page()
	check(not game._rules_open and game._panel.visible and game._result_shade.visible, "Returning from info restores victory and Continue")
	var wins: Array = []
	game.trial_completed.connect(func(): wins.append(true))
	game._on_result_pressed()
	check(wins.size() == 1, "Continue keeps host completion integration")
	game._on_result_pressed()
	check(wins.size() == 1, "Repeated Continue does not duplicate completion")
	game.close_book()
	await create_timer(0.7).timeout
	check(not paused, "Closing restores the host pause state")
	print("Chess smoke: %d failures" % failures)
	quit(failures)

func _find_route() -> Array:
	# Explore actual deterministic guardian replies, including captures.
	var frontier: Array = [{"raja": game._raja, "enemies": game._enemies.duplicate(true), "path": []}]
	var seen := {}
	while not frontier.is_empty() and seen.size() < 12000:
		var state: Dictionary = frontier.pop_front()
		game._raja = state.raja
		game._enemies = state.enemies.duplicate(true)
		var key := str(game._raja) + str(game._enemies)
		if seen.has(key): continue
		seen[key] = true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				game._raja = state.raja
				game._enemies = state.enemies.duplicate(true)
				var target: Vector2i = game._raja + Vector2i(dx, dy)
				if not game._legal_target(target): continue
				var path: Array = state.path.duplicate()
				path.append(target)
				if target.y == 0: return path
				game._enemies = game._enemies.filter(func(e): return e.pos != target)
				game._raja = target
				game._enemy_take_turn()
				frontier.append({"raja": game._raja, "enemies": game._enemies.duplicate(true), "path": path})
	return []
