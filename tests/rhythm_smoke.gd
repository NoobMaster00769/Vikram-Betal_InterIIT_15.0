extends SceneTree
## Standalone: Godot --headless --path . --script res://tests/rhythm_smoke.gd
var failures := 0
var game: Control
var completed_count := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, description: String) -> void:
	if value: print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _run() -> void:
	game = load("res://scenes/minigames/NachiketaRhythm.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.completed.connect(func(_accuracy: float): completed_count += 1)
	check(game.note_buttons.size() == 6 and game.sounds.size() == 6, "Six playable notes and audio cues")
	check(game.slots[0].visible and not game.slots[4].visible, "Only current phrase notes are shown")
	game._listen()
	game._press_note(0)
	check(game.hits == 0 and game.next_note == 0, "Input locked during demonstration")
	advance_to_play()
	game._process(10)
	check(game.phase == game.Phase.RESULT and game.hits == 0, "Missed phrase finishes and offers retry")
	game._primary()
	check(game.round_index == 0, "Retry preserves current phrase")
	advance_to_play()
	game._press_note(1)
	check(game.hits == 0 and game.marks[0].text == "wrong", "Wrong instrument is rejected")
	game._process(10)
	for round_number in range(3):
		game._primary()
		advance_to_play()
		var phrase: Array = game.PHRASES[game.round_index]
		for i in range(phrase.size()):
			game.elapsed = i * game.beat_seconds
			game._process(0)
			if phrase[i] >= 0:
				var event := InputEventKey.new()
				event.physical_keycode = game.KEYS[phrase[i]]
				event.pressed = true
				game._unhandled_key_input(event)
		game._process(game.beat_seconds * 2)
		if round_number < 2:
			check(not game.result_panel.visible, "Earlier phrases keep the completion popup hidden")
		check(game.hits == phrase.filter(func(n): return n >= 0).size(), "Phrase %d matches via keyboard with correct rhythm" % (round_number + 1))
	check(game.phase == game.Phase.COMPLETE and completed_count == 1, "All phrases emit completion once")
	var auto_exits: Array = []
	game.exit_requested.connect(func(): auto_exits.append(true))
	check(not game.primary.visible and auto_exits.is_empty(), "Completion hides replay and holds the final message")
	check(game.result_panel.visible and game.result_shade.visible and game.continue_button.has_focus(), "Third rhythm shows a focused Continue popup")
	await create_timer(1.4).timeout
	check(auto_exits.is_empty() and not game._closed, "Completion waits for Continue instead of returning automatically")
	game.continue_button.pressed.emit()
	game.continue_button.pressed.emit()
	await create_timer(0.7).timeout
	check(auto_exits.size() == 1, "Continue closes the book and returns exactly once")
	game.queue_free()
	await process_frame
	game = load("res://scenes/minigames/NachiketaRhythm.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game._primary()
	check(game.note_buttons[0].disabled, "Instrument UI locks during demonstration")
	game.phase = game.Phase.RESULT
	game._toggle_timing()
	check(is_equal_approx(game._window(), .2), "Precise timing changes hit window")
	# Silent beat must also be respected.
	game.round_index = 2
	game._listen()
	advance_to_play()
	for i in range(8):
		game.elapsed = i * game.beat_seconds
		game._process(0)
		game._press_note(maxi(game.PHRASES[2][i], 0))
	game._process(2)
	check(game.phase == game.Phase.RESULT and game._rest_failed(), "Playing on a rest requires a retry")
	# Gentle mode accepts slower reactions and one mistake without removing rhythm.
	game._toggle_timing()
	game.round_index = 0
	game._listen()
	advance_to_play()
	check(is_equal_approx(game.beat_seconds, 60.0 / 64.0), "Gentle mode uses the slower tempo")
	for i in range(4):
		game.elapsed = i * game.beat_seconds + .38
		game._process(0)
		if i != 1: game._press_note(game.PHRASES[0][i])
	game._process(2)
	check(game.hits == 3 and game.primary.text == "Next phrase", "Gentle mode accepts late notes and passes with one miss")
	game._listen()
	advance_to_play()
	for i in range(2):
		game.elapsed = i * game.beat_seconds
		game._process(0)
		game._press_note(game.PHRASES[0][i])
	game._process(10)
	check(game.primary.text == "Try this phrase again", "Multiple misses still require a retry")
	var exits: Array[bool] = []
	game.exit_requested.connect(func(): exits.append(true))
	game._leave()
	await create_timer(0.7).timeout
	check(exits.size() == 1, "Host can handle exit without a scene change")
	print("Rhythm smoke: %d failures" % failures)
	quit(failures)

func advance_to_play() -> void:
	game._process(20)
	check(game.phase == game.Phase.COUNT_IN, "Demonstration transitions to count-in")
	game._process(game.beat_seconds * 3)
	check(game.phase == game.Phase.PLAY, "Count-in transitions to player input")
