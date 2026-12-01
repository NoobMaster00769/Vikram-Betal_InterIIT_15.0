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
	game.get_node("BookCanvas/RightPage/Bansuri/Row/Sounds/SaButton").pressed.emit()
	check(game.hit_audio["sa"].playing, "Original instrument button still previews its sound")
	await process_frame
	await process_frame
	var instruments: Control = game.get_node("BookCanvas/RightPage")
	var last_bottom: float = instruments.get_node("Heading").get_global_rect().end.y
	check(game.correct_bar.get_global_rect().end.y < instruments.get_node("Heading").get_global_rect().position.y, "Progress bar sits above the page title")
	for instrument in ["Bansuri", "Sitar", "Tabla"]:
		var section: Control = instruments.get_node(instrument)
		var art: Control = section.get_node("Row/Artwork")
		var sounds: Control = section.get_node("Row/Sounds")
		check(last_bottom < section.get_global_rect().position.y and not art.get_global_rect().intersects(sounds.get_global_rect()), "%s artwork and sounds have separate space" % instrument)
		last_bottom = section.get_global_rect().end.y
	check(game.notes.size() == 8, "One authored sequence contains eight notes")
	var duration: float = game.lead_in + game.notes.back().time + 0.55
	check(duration >= 10.0 and duration <= 12.0, "Countdown and melody fit the requested duration")
	for index in range(1, game.notes.size()):
		check(game.notes[index].time - game.notes[index - 1].time >= 1.2, "Notes are spaced at least 1.2 seconds apart")
	check(game.LETTERS == ["W", "A", "S", "D"], "WASD matches Up, Left, Down, Right")
	game.primary.pressed.emit()
	check(game.phase == game.Phase.COUNTDOWN and game.timeline.playing, "Start begins the audio countdown")
	game._advance(0.0)
	press(KEY_UP)
	await process_frame
	await process_frame
	check(game.correct == 0, "Arrow keys do not match chart notes")
	press(KEY_W)
	await process_frame
	await process_frame
	check(game.correct == 1 and game.flash_color[0] == game.GREEN, "W hits Up and flashes green")
	game._advance(float(game.notes[1].time) + 0.12)
	press(KEY_S)
	await process_frame
	await process_frame
	check(game.correct == 2 and game.flash_color[2] == game.GREEN, "A valid S hit also flashes green")
	game._advance(float(game.notes.back().time) + 0.60)
	check(game.phase == game.Phase.COMPLETE and game.primary.text == "Replay" and game.continue_button.visible, "The melody finishes even with missed notes")
	check(game.correct_count.text == "Correct notes   2 / 8", "The book retains only the correct-note progress")
	game.primary.pressed.emit()
	check(game.phase == game.Phase.COUNTDOWN and game.correct == 0, "Replay resets the note progress")
	var completions := [0]
	var exits := [0]
	game.completed.connect(func(): completions[0] += 1)
	game.exit_requested.connect(func(): exits[0] += 1)
	press(KEY_ESCAPE)
	await create_timer(0.75).timeout
	check(completions[0] == 1 and exits[0] == 1, "Esc closes once and preserves the finished trial after replay")
	print("RHYTHM CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
