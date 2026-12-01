extends SceneTree
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await process_frame

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func f2(pressed: bool = true, echo: bool = false) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_F2
	key.physical_keycode = KEY_F2
	key.pressed = pressed
	key.echo = echo
	Input.parse_input_event(key)
	await frames(2)

func run() -> void:
	var level = load("res://Levels/hell_level.tscn").instantiate()
	root.add_child(level)
	level.tutorial.close_book()
	await frames(3)
	for index in 3:
		level.active_index = index
		level.busy = true
		level.phase = "invitation"
		level.previous_pause = false
		level.pause_owned = true
		level.player.control_enabled = false
		paused = true
		level._open_trial()
		await frames(3)
		var game = level.minigame
		var buttons: int = game.find_children("*", "Button", true, false).size()
		var completions := [0]
		if index == 0:
			game.completed.connect(func() -> void: completions[0] += 1)
			game._rotate_tile(0, 1)
		elif index == 1:
			game.completed.connect(func(_accuracy: float) -> void: completions[0] += 1)
			game._start_round()
		else:
			game.trial_completed.connect(func() -> void: completions[0] += 1)
			var moved := false
			for y in range(-1, 2):
				for x in range(-1, 2):
					var target: Vector2i = game._raja + Vector2i(x, y)
					if not moved and target.y > 0 and game._legal_target(target):
						game._try_move(target)
						moved = true
		await f2(false)
		await f2(true, true)
		check(not level.trial_won, "Trial %d ignores key releases and repeat events" % index)
		await f2()
		check(paused, "F2 works while trial %d holds the level paused" % index)
		if index == 0:
			check(game.solved and game.tile_steps.all(func(v): return v == 0) and game.tile_nodes.all(func(t): return is_zero_approx(t.rotation)), "F2 restores every mandala tile, including an active turn")
		elif index == 1:
			check(game.phase == game.Phase.COMPLETE and game._accuracy() == 1.0 and game.round_index == game.chart.size() - 1, "F2 completes all rhythm phrases with full accuracy")
			check(game.hit_audio.values().all(func(audio): return not audio.playing) and not game.timeline.playing, "Rhythm completion stops demonstration audio")
		else:
			await create_timer(0.6).timeout
			check(game._state == game.State.WON and game._raja.y == 0 and not game._enemy_pending, "F2 wins chess and cancels the pending AI turn")
		await f2(false)
		await f2()
		check(game.find_children("*", "Button", true, false).size() == buttons, "Trial %d adds no developer UI controls" % index)
		if index == 2:
			game._on_result_pressed()
		elif index == 1:
			check(game.result_panel.visible, "Rhythm shows its completion popup")
			game.continue_button.pressed.emit()
		else:
			game.close_book()
		for frame in 540:
			if level.dialogue.visible and not level.dialogue.continue_button.disabled:
				break
			await process_frame
		check(completions[0] == 1 and level.guardians[index].cleared and level.active_index == index + 1, "Trial %d completes once through the normal guardian flow" % index)
		await create_timer(0.7).timeout
		level.dialogue.finish_verdict()
		await frames(2)
		check(not paused and level.player.control_enabled, "Trial %d restores exploration after its normal verdict" % index)
	level.queue_free()
	await frames(2)
	var chess = load("res://scenes/minigames/chess.tscn").instantiate()
	chess.pause_level_while_open = false
	chess.close_on_victory = false
	root.add_child(chess)
	await frames(2)
	chess._turn_page()
	await f2()
	await create_timer(0.7).timeout
	check(chess._state == chess.State.WON and not chess._rules_open and not chess._turning, "F2 also solves chess while the rules page is turning")
	chess.start(0)
	chess._lose()
	await f2()
	await create_timer(1.9).timeout
	check(chess._state == chess.State.WON, "F2 cancels an already scheduled chess failure retry")
	chess.queue_free()
	await frames(2)
	print("MINIGAME DEV SHORTCUTS: %d failures" % failures)
	quit(1 if failures else 0)
