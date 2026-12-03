extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	failures += int(not ok)

func press(key: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func run() -> void:
	var game = load("res://scenes/minigames/NachiketaRhythm.tscn").instantiate()
	root.add_child(game)
	paused = true
	var opening = game.get_node_or_null("BookOpening")
	if opening != null:
		opening.finish()
	check(game.get_node("BookCanvas/BookSpread").visible and game.get_node("BookCanvas/HowToPlay").is_visible_in_tree() and not game.get_node("BookCanvas/HeritagePage").is_visible_in_tree(), "The original book opens on How to Play")
	game.get_node("BookCanvas/HelpTab").pressed.emit()
	check(game.get_node("BookCanvas/HowToPlay").is_visible_in_tree(), "Original How to Play tab opens")
	await process_frame
	await process_frame
	var instruments: Control = game.get_node("BookCanvas/HowToPlay/Instruments")
	var heritage: Control = game.get_node("BookCanvas/HeritagePage")
	check(instruments.is_visible_in_tree(), "Instrument previews appear on How to Play")
	instruments.get_node("Bansuri/Row/Sounds/SaButton").pressed.emit()
	check(game.hit_audio["sa"].playing, "The relocated instrument button still previews its sound")
	var clip: Control = game.note_canvas.get_parent()
	check(clip.clip_contents and clip.position.y > game.NOTE_ENTRY_Y and clip.position.y + game.note_canvas.position.y == 0.0, "The dome clips notes without shifting the timing coordinates")
	game.get_node("BookCanvas/HeritageTab").pressed.emit()
	check(game.page_flip != null and game.paper_audio.playing and not game.guide.visible, "Raga starts an animated turn with the paper sound")
	check(not game.lane_canvas.is_visible_in_tree(), "The lanes are hidden during the page turn")
	while game.page_turn != null:
		await process_frame
	check(game.get_node("BookCanvas/HeritagePage").is_visible_in_tree(), "The turn reveals the cultural note while the tree is paused")
	check(game.lane_canvas.is_visible_in_tree(), "The lanes return after the turn")
	check(not instruments.is_visible_in_tree(), "The cultural note replaces the instrument previews on the second page")
	game.get_node("BookCanvas/HelpTab").pressed.emit()
	check(game.page_flip != null and game.paper_audio.playing, "How to Play starts the reverse turn with sound")
	while game.page_turn != null:
		await process_frame
	await process_frame
	check(game.guide.visible and instruments.is_visible_in_tree() and not heritage.visible, "The reverse turn restores How to Play")
	var last_bottom: float = instruments.get_node("Heading").get_global_rect().end.y
	check(not game.canvas.has_node("CorrectCount") and not game.canvas.has_node("CorrectBar"), "The score header and progress bar are absent")
	for instrument in ["Bansuri", "Sitar", "Tabla"]:
		var section: Control = instruments.get_node(instrument)
		var art: Control = section.get_node("Row/Artwork")
		var sounds: Control = section.get_node("Row/Sounds")
		check(last_bottom < section.get_global_rect().position.y and not art.get_global_rect().intersects(sounds.get_global_rect()), "%s artwork and sounds have separate space" % instrument)
		last_bottom = section.get_global_rect().end.y
	check(last_bottom <= (game.canvas.get_global_transform() * Vector2(0, 930)).y, "The instrument guide fits the right page")
	game.reduced_motion = true
	game.get_node("BookCanvas/HeritageTab").pressed.emit()
	check(heritage.visible and game.page_turn == null and game.paper_audio.playing, "Reduced motion switches tabs immediately with sound")
	game.get_node("BookCanvas/HelpTab").pressed.emit()
	game.reduced_motion = false
	var action_rect: Rect2 = game.primary.get_global_rect()
	check(game.primary.position == Vector2(225, 730) and game.primary.text == "Start" and game.primary.get_theme_stylebox("normal") is StyleBoxEmpty, "Start uses the Undo text style in the lower action slot")
	check(game.lane_canvas.position.y + game.lane_canvas.size.y < game.primary.position.y and game.HIT_Y > 320.0, "The longer falling lanes and icons fit above the action")
	check(not game.canvas.has_node("CloseButton"), "The book has no on-page Close action")
	for tab_name in ["HelpTab", "HeritageTab"]:
		var tab: Button = game.canvas.get_node(tab_name)
		var paper: TextureRect = tab.get_node("Paper")
		var style := tab.get_theme_stylebox("normal")
		var available: float = tab.size.x - style.get_minimum_size().x
		var font := tab.get_theme_font("font")
		var font_size := tab.get_theme_font_size("font_size")
		check(paper.get_global_rect().end.x <= game.canvas.get_global_rect().end.x, "%s bookmark stays inside the canvas" % tab_name)
		for line in tab.text.split("\n"):
			check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= available, "%s label fits its bookmark" % tab_name)
	check(game.notes.size() == 26 and game.status.text == "Stage 1 · Raga Yaman", "Yaman opens with a sparse named chart")
	check(game.LETTERS == ["W", "A", "S", "D"] and game.lane_art.size() == 4 and game.LANE_ART == ["Bansuri", "Sitar", "Tabla", "Tanpura"], "WASD keeps all four instrument illustrations")
	game.primary.pressed.emit()
	check(game.phase == game.Phase.PLAY and not game.timeline.playing and game.elapsed < 0.0, "The first tile enters during the visual lead-in")
	var backing: AudioStreamWAV = game.timeline.stream
	check(backing.stereo and backing == game.SONG_MIXES[0] and backing.data.decode_s16(3500) != 0, "Yaman has audible stereo backing from the start")
	check(is_equal_approx((game.notes[0].time - game.elapsed) * game.note_speed, game.HIT_Y - game.NOTE_ENTRY_Y), "The first note starts at the top of the lane")
	game._process(-game.elapsed)
	check(game.timeline.playing and game.elapsed == 0.0, "Backing starts at audio time zero after the visual lead-in")
	var first_note_time := float(game.notes[0].time)
	game._advance(first_note_time - game.hit_window - 0.06)
	game._judge(0)
	check(game.correct == 0 and game.flash_text[0] == "Too early" and game.judgments[0] == game.Judgment.PENDING, "An early press gives direction and leaves the note playable")
	game._advance(first_note_time + game.hit_window + 0.06)
	check(game.judgments[0] == game.Judgment.MISS and not game.lead.playing and game.timeline.playing, "Misses leave a lead gap while the backing continues")
	game._judge(0)
	check(game.correct == 0 and game.flash_text[0] == "Too late", "A late press gives direction without awarding a hit")
	game._start_round()
	game._process(-game.elapsed)
	await create_timer(0.25).timeout
	if DisplayServer.get_name() != "headless" or OS.get_cmdline_args().find("--fixed-fps") == -1:
		check(game.elapsed > 0.0, "Audio playback advances the live chart clock")
	game._advance(float(game.notes[0].time) - 0.06)
	press(KEY_UP)
	await process_frame
	await process_frame
	check(game.correct == 1 and game.flash_text[0] == "Perfect!", "A near-onset Up Arrow hit scores Perfect")
	press(KEY_UP, false)
	game._advance(game.notes[0].time)
	check(game.lead.playing and game.notes[0].pitch == 73, "The first tile plays the supplied MIDI pitch as a Bansuri voice")
	press(KEY_A)
	await process_frame
	await process_frame
	check(game.correct == 1 and game.flash_text[1] == "No note", "A press with no nearby note gives neutral feedback without a hit")
	press(KEY_A, false)
	game._advance(float(game.notes[1].time) + 0.12)
	game._judge(game.notes[1].lane)
	check(game.correct == 2 and game.flash_text[0] == "Good", "A hit 120 ms late can score Good")
	var hold_index: int = game.notes.find_custom(func(note): return note.hold)
	var hold: Dictionary = game.notes[hold_index]
	game._advance(hold.time)
	var arrow_keys := [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
	var letter_keys := [KEY_W, KEY_A, KEY_S, KEY_D]
	press(arrow_keys[hold.lane])
	await process_frame
	check(game.judgments[hold_index] == game.Judgment.HOLDING, "A held note begins at its authored onset")
	press(letter_keys[hold.lane])
	press(arrow_keys[hold.lane], false)
	await process_frame
	check(game.judgments[hold_index] == game.Judgment.HOLDING, "Either keyboard key can keep the lane held")
	press(letter_keys[hold.lane], false)
	await process_frame
	check(game.judgments[hold_index] == game.Judgment.MISS, "Early release cuts the held note and records a miss")
	check(game.flash_text[hold.lane] == "Hold longer", "Early release tells the player to hold the note longer")
	game.timeline.finished.emit()
	check(game.phase == game.Phase.COMPLETE and game.primary.text == "Retry" and game.primary.get_global_rect() == action_rect, "A failed stage reuses the existing Retry slot")
	game.primary.pressed.emit()
	check(game.phase == game.Phase.PLAY and game.correct == 0, "Retry restarts the same stage and clears the hit count")
	var completions := [0]
	var exits := [0]
	game.completed.connect(func(): completions[0] += 1)
	game.exit_requested.connect(func(): exits[0] += 1)
	var ragas := ["Raga Yaman", "Raga Kafi", "Raga Bhairav"]
	var counts := [26, 29, 31]
	for stage in range(3):
		game._process(-game.elapsed)
		check(game.stage == stage and game.phase == game.Phase.PLAY and game.timeline.stream == game.SONG_MIXES[stage] and ragas[stage] in game.status.text, "Stage %d starts with its own backing and raga name" % (stage + 1))
		check(game.notes.size() == counts[stage] and game.required_hits < game.notes.size() * 0.67, "Stage %d permits missed notes and increases density gradually" % (stage + 1))
		check(absf(game.sequence_duration - (18.0 * game.beat_seconds + 10.28)) < 0.001 and is_equal_approx(game.notes[0].time, 3.0 * game.beat_seconds) and is_equal_approx(game.note_travel_duration, 3.25), "Ten seconds of extra music, preserved first onset, and 3.25 seconds of travel")
		var prior := -1.0
		var drone_notes := 0
		for note: Dictionary in game.notes:
			if note.lane == 3:
				drone_notes += 1
			check(float(note.time) - prior >= (0.70 if stage == 0 else 0.32), "A single lane has enough time to reach the next note")
			prior = note.time
			game._advance(note.time)
			game._judge(note.lane)
			if note.hold:
				game._advance(float(note.time) + float(note.duration))
		check(drone_notes == 1 and game.correct == game.notes.size(), "Tap and hold judgments complete the stage with one optional drone accent")
		game._advance(game.sequence_duration)
		check(game.phase == game.Phase.PLAY and not game.primary.visible, "The stage waits for the audio finish signal")
		game.timeline.finished.emit()
		if stage < 2:
			await process_frame
			check(game.stage == stage and game.phase == game.Phase.COMPLETE and not game.timeline.playing and game.primary.text == "Next Rag" and not game.guide_cue.visible, "Results wait for Next Rag")
			game.primary.pressed.emit()
	check(not game.primary.visible and game.success_prompt.visible and game.continue_button.has_focus() and not game.guide_cue.visible, "Clearing all stages opens the existing Continue prompt")
	game.continue_button.pressed.emit()
	await create_timer(0.75).timeout
	check(completions[0] == 1 and exits[0] == 1, "Continue commits the trial once")
	print("RHYTHM CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
