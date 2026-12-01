extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	failures += int(not ok)

func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)

func run() -> void:
	var game = load("res://scenes/minigames/NachiketaRhythm.tscn").instantiate()
	root.add_child(game)
	paused = true
	var opening = game.get_node_or_null("BookOpening")
	if opening != null:
		opening.finish()
	check(game.get_node("BookCanvas/BookSpread").visible and game.get_node("BookCanvas/RightPage/Tabla").is_visible_in_tree(), "Original book spread and instruments are visible")
	game.get_node("BookCanvas/HelpTab").pressed.emit()
	check(game.get_node("BookCanvas/HowToPlay").is_visible_in_tree(), "Original How to Play tab opens")
	game.get_node("BookCanvas/InstrumentsTab").pressed.emit()
	game.get_node("BookCanvas/RightPage/Bansuri/SaButton").pressed.emit()
	check(game.hit_audio["sa"].playing, "Original instrument button still previews its sound")
	check(game.chart.size() == 3 and game.notes.size() == 7, "Playable phrases load from the authored chart")
	check(game.LANES == ["up", "down", "left", "right"], "Four lanes follow the requested order")
	game.primary.pressed.emit()
	check(game.phase == game.Phase.COUNTDOWN and game.timeline.playing, "Start begins a three-beat audio countdown")
	game._advance(0.0)
	press(KEY_W)
	await process_frame
	await process_frame
	check(game.perfect == 1 and game.combo == 1 and game.flash_text[0] == "Perfect", "W matches the first Up note and gives immediate feedback")
	game._advance(float(game.notes[1].time) + 0.10)
	press(KEY_DOWN)
	await process_frame
	await process_frame
	check(game.good == 1 and game.combo == 2, "Arrow input inside the outer window gives Good")
	press(KEY_LEFT)
	await process_frame
	await process_frame
	check(game.strays == 1 and game.combo == 0 and game.flash_text[2] == "Off beat", "An off-beat press resets combo without consuming a different lane")
	game._advance(float(game.notes[2].time) + game._hit_window() + 0.01)
	check(game.misses == 1 and game.judgments[2] == game.Judgment.MISS, "A note that passes the window registers Miss")
	game._advance(float(game.notes.back().time) + 0.65)
	check(game.phase == game.Phase.RESULT and not game.passed and game.primary.text == "Retry phrase", "A failed run can retry")
	game.primary.pressed.emit()
	check(game.perfect == 0 and game.misses == 0 and game.strays == 0, "Retry resets the attempt")

	# Override a single attempt to exercise overlapping windows and a same-time chord.
	var overlap: Array[Dictionary] = [
		{"time": 0.0, "lane": 0, "symbol": "quarter", "sound": "sa"},
		{"time": 0.18, "lane": 0, "symbol": "eighth", "sound": "sa"},
		{"time": 0.18, "lane": 1, "symbol": "half", "sound": "ga"},
	]
	game.notes = overlap
	var overlap_lanes: Array[Array] = [[0, 1], [2], [], []]
	game.lane_notes = overlap_lanes
	game._reset_attempt()
	game._advance(0.12)
	game._judge(0)
	game._judge(1)
	check(game.judgments == [game.Judgment.PENDING, game.Judgment.PERFECT, game.Judgment.PERFECT], "Closest pending note wins and simultaneous lanes resolve independently")

	game._prepare_round()
	for round_number in game.chart.size():
		game._start_round()
		for note in game.notes:
			game._advance(note.time)
			game._judge(note.lane)
		game._advance(float(game.notes.back().time) + 0.6)
		if round_number < game.chart.size() - 1:
			check(game.primary.text == "Next phrase", "A cleared phrase offers the next chart")
			game._primary_action()
	check(game.phase == game.Phase.COMPLETE and game.result_panel.visible and game.continue_button.has_focus(), "Final result presents centered Continue")
	var accuracy := [-1.0]
	var exits := [0]
	game.completed.connect(func(value: float): accuracy[0] = value)
	game.exit_requested.connect(func(): exits[0] += 1)
	game.continue_button.pressed.emit()
	game.continue_button.pressed.emit()
	await create_timer(0.70).timeout
	check(accuracy[0] == 1.0 and exits[0] == 1, "Continue commits perfect accuracy and exits once")
	print("RHYTHM CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
