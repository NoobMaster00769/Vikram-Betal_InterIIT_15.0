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
	check(game.get_node("BookCanvas/BookSpread").visible and game.get_node("BookCanvas/HowToPlay").is_visible_in_tree() and not game.get_node("BookCanvas/RightPage").is_visible_in_tree(), "The original book opens on How to Play")
	game.get_node("BookCanvas/HelpTab").pressed.emit()
	check(game.get_node("BookCanvas/HowToPlay").is_visible_in_tree(), "Original How to Play tab opens")
	await process_frame
	await process_frame
	for instrument in ["Bansuri", "Sitar", "Tabla"]:
		var image: TextureRect = game.guide.get_node(instrument + "/Artwork")
		check(image.size.x >= 220 and image.get_global_rect().position.x == game.guide.get_global_rect().position.x, "%s guide illustration is larger and left aligned" % instrument)
	game.get_node("BookCanvas/InstrumentsTab").pressed.emit()
	check(game.page_flip != null and game.paper_audio.playing and not game.guide.visible, "Rhythms starts an animated turn with the paper sound")
	check(not game.lane_canvas.is_visible_in_tree() and not game.correct_count.visible and not game.correct_bar.visible, "Both pages and the score are hidden during the turn")
	while game.page_turn != null:
		await process_frame
	check(game.get_node("BookCanvas/RightPage").is_visible_in_tree(), "The turn reveals Rhythms while the tree is paused")
	check(game.lane_canvas.is_visible_in_tree() and game.correct_count.visible and game.correct_bar.visible, "The left page and score return after the turn")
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
	game.get_node("BookCanvas/HelpTab").pressed.emit()
	check(game.page_flip != null and game.paper_audio.playing, "How to Play starts the reverse turn with sound")
	while game.page_turn != null:
		await process_frame
	check(game.guide.visible and not instruments.visible, "The reverse turn restores How to Play")
	game.reduced_motion = true
	game.get_node("BookCanvas/InstrumentsTab").pressed.emit()
	check(instruments.visible and game.page_turn == null and game.paper_audio.playing, "Reduced motion switches tabs immediately with sound")
	game.get_node("BookCanvas/HelpTab").pressed.emit()
	game.reduced_motion = false
	var action_rect: Rect2 = game.primary.get_global_rect()
	check(game.primary.position == Vector2(100, 615) and game.primary.text == "Start", "Start uses the original action slot")
	check(not game.canvas.has_node("CloseButton"), "The book has no on-page Close action")
	for tab_name in ["HelpTab", "InstrumentsTab"]:
		var tab: Button = game.canvas.get_node(tab_name)
		var paper: TextureRect = tab.get_node("Paper")
		var style := tab.get_theme_stylebox("normal")
		var available: float = tab.size.x - style.get_minimum_size().x
		var font := tab.get_theme_font("font")
		var font_size := tab.get_theme_font_size("font_size")
		check(paper.get_global_rect().end.x <= game.canvas.get_global_rect().end.x, "%s bookmark stays inside the canvas" % tab_name)
		for line in tab.text.split("\n"):
			check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= available, "%s label fits its bookmark" % tab_name)
	check(game.notes.size() == 12, "One authored sequence contains twelve notes")
	var duration: float = game.lead_in + game.sequence_duration
	check(duration >= 10.0 and duration <= 12.0, "Countdown and melody fit the requested duration")
	for index in range(1, game.notes.size()):
		check(game.notes[index].time - game.notes[index - 1].time >= 0.8, "Each beat has one note")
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
	game._advance(game.sequence_duration)
	check(game.phase == game.Phase.COMPLETE and game.primary.text == "Retry" and game.primary.get_global_rect() == action_rect, "Fewer than eight hits changes the same button to Retry")
	check(game.correct_count.text == "Correct notes 2 / 12    ·    Target 8 / 12", "The book shows hits and the eight-note target")
	game.primary.pressed.emit()
	check(game.phase == game.Phase.COUNTDOWN and game.correct == 0, "Retry resets the note progress")
	for index in range(8):
		var note: Dictionary = game.notes[index]
		game._advance(note.time)
		game._judge(note.lane)
	check(not game.primary.visible, "Eight hits do not expose Complete before the final beat")
	var completions := [0]
	var exits := [0]
	game.completed.connect(func(): completions[0] += 1)
	game.exit_requested.connect(func(): exits[0] += 1)
	game._advance(game.sequence_duration)
	check(not game.primary.visible and game.success_prompt.visible and game.continue_button.has_focus(), "Passing opens the centered Continue prompt")
	game.continue_button.pressed.emit()
	await create_timer(0.75).timeout
	check(completions[0] == 1 and exits[0] == 1, "Continue commits the trial once")
	print("RHYTHM CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
