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
	for instrument in ["Bansuri", "Sitar", "Tabla", "Tanpura"]:
		var image: TextureRect = game.guide.get_node(instrument + "/Artwork")
		check(image.size.x >= 220 and image.get_global_rect().position.x == game.guide.get_global_rect().position.x, "%s guide illustration is larger and left aligned" % instrument)
	game.get_node("BookCanvas/InstrumentsTab").pressed.emit()
	check(game.page_flip != null and game.paper_audio.playing and not game.guide.visible, "Rhythms starts an animated turn with the paper sound")
	check(not game.lane_canvas.is_visible_in_tree(), "The lanes are hidden during the page turn")
	while game.page_turn != null:
		await process_frame
	check(game.get_node("BookCanvas/RightPage").is_visible_in_tree(), "The turn reveals Rhythms while the tree is paused")
	check(game.lane_canvas.is_visible_in_tree(), "The lanes return after the turn")
	game.get_node("BookCanvas/RightPage/Bansuri/Row/Sounds/SaButton").pressed.emit()
	check(game.hit_audio["sa"].playing, "Original instrument button still previews its sound")
	await process_frame
	await process_frame
	var instruments: Control = game.get_node("BookCanvas/RightPage")
	var last_bottom: float = instruments.get_node("Heading").get_global_rect().end.y
	check(not game.canvas.has_node("CorrectCount") and not game.canvas.has_node("CorrectBar"), "The score header and progress bar are absent")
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
	check(game.primary.position == Vector2(225, 730) and game.primary.text == "Start" and game.primary.get_theme_stylebox("normal") is StyleBoxEmpty, "Start uses the Undo text style in the lower action slot")
	check(game.lane_canvas.position.y + game.lane_canvas.size.y < game.primary.position.y and game.HIT_Y > 320.0, "The longer falling lanes and icons fit above the action")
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
	check(game.notes.size() == 20, "Stage one contains twenty matched onsets")
	var duration: float = game.lead_in + game.sequence_duration
	check(duration >= 20.0 and duration <= 25.0 and game.note_speed == 150.0, "Stage one has a longer readable approach and complete phrases")
	for index in range(1, game.notes.size()):
		check(game.notes[index].time - game.notes[index - 1].time >= 0.8, "Each beat has one note")
	check(game.LETTERS == ["W", "A", "S", "D"] and game.lane_art.size() == 4 and game.LANE_ART == ["Bansuri", "Sitar", "Tabla", "Tanpura"], "WASD has four instrument illustrations")
	game.primary.pressed.emit()
	check(game.phase == game.Phase.COUNTDOWN and game.timeline.playing, "Start begins the audio countdown")
	var backing: AudioStreamWAV = game.timeline.stream
	check(backing.data.decode_s16(3500) != 0, "The audio clock track has audible backing")
	check(backing == game.SONG_MIXES[0], "The timeline plays the first edited song passage")
	game._advance(float(game.notes[0].time) + game.HIT_WINDOW + 0.01)
	check(game.judgments[0] == game.Judgment.MISS and not game.lead.playing and game.timeline.playing, "A missed tile leaves the lead silent while the groove continues")
	game._start_round()
	await create_timer(0.25).timeout
	check(game.elapsed > -game.lead_in, "Playback advances the chart clock during the countdown")
	game._advance(float(game.notes[0].time) - 0.07)
	press(KEY_UP)
	await process_frame
	await process_frame
	check(game.correct == 0, "Arrow keys do not match chart notes")
	press(KEY_W)
	await process_frame
	await process_frame
	check(game.correct == 1 and game.pending_hits.size() == 1 and not game.lead.playing, "An early press scores immediately and queues audio for the song onset")
	game._advance(game.notes[0].time)
	var lead_note: AudioStreamWAV = game.notes[0].voice
	check(lead_note.data == game.SONG_HITS[0].data.slice(0, game.HIT_CLIP_BYTES), "The first tile uses the cue extracted at the matching timestamp")
	var offset := roundi((game.lead_in + float(game.notes[0].time)) * game.MIX_RATE)
	var backing_pcm := backing.data
	var lead_pcm := lead_note.data
	var miss_energy := 0.0
	var hit_energy := 0.0
	for sample in range(1800, 7200):
		var dry := float(backing_pcm.decode_s16((offset + sample) * 2))
		var restored := dry + float(lead_pcm.decode_s16(sample * 2))
		miss_energy += dry * dry
		hit_energy += restored * restored
	check(hit_energy > 2.0 * miss_energy, "A hit audibly restores energy missing from the backing")
	check(game.correct == 1 and game.flash_text[0] == "Perfect!" and game.lead.playing and not game.hit_audio["sa"].playing, "W plays the song lead and flashes Perfect")
	press(KEY_A)
	await process_frame
	await process_frame
	check(game.correct == 1 and game.press_left[1] > 0.0 and game.flash_left[1] == 0.0, "An empty lane responds without a penalty")
	game._advance(float(game.notes[1].time) + 0.12)
	press(KEY_A)
	await process_frame
	await process_frame
	check(game.correct == 2 and game.flash_text[1] == "Good", "A late sitar hit is still Good")
	game._advance(game.sequence_duration)
	check(game.phase == game.Phase.COMPLETE and game.primary.text == "Retry" and game.primary.get_global_rect() == action_rect, "An incomplete stage changes the same button to Retry")
	game.primary.pressed.emit()
	check(game.phase == game.Phase.COUNTDOWN and game.correct == 0, "Retry resets the note progress")
	for index in range(game.required_hits):
		var note: Dictionary = game.notes[index]
		game._advance(note.time)
		game._judge(note.lane)
	check(not game.primary.visible, "Enough hits do not expose Complete before the final beat")
	var completions := [0]
	var exits := [0]
	game.completed.connect(func(): completions[0] += 1)
	game.exit_requested.connect(func(): exits[0] += 1)
	var first_speed: float = game.note_speed
	var first_beat: float = game.beat_seconds
	game._advance(game.sequence_duration)
	check(not game.primary.visible and not game.success_prompt.visible and game.phase == game.Phase.COUNTDOWN and game.showing_stage_transition, "Clearing stage one shows the transition into stage two automatically")
	check(game.lead_in == 4.0 and game.status.text == "Stage 2" and game.timeline.playing, "Stage two counts down for four seconds on the audio clock")
	game._advance(-1.0)
	check(game.phase == game.Phase.COUNTDOWN and game.status.text == "Stage 2", "The heading stays Stage 2 during the lane countdown")
	game._advance(0.0)
	check(game.phase == game.Phase.PLAY and not game.showing_stage_transition, "Stage two begins without confirmation and clears the transition")
	check(is_equal_approx(game.notes[0].time * game.note_speed, game.HIT_Y - game.NOTE_ENTRY_Y), "The first note enters at the top when the hidden delay ends")
	check(game.stage == 1 and game.note_speed > first_speed and absf(game.beat_seconds - first_beat) < 0.025, "Stage two scrolls faster and follows the recording tempo")
	check(game.notes.size() == 23 and game.note_speed == 166.0, "Stage two has twenty-three tiles and a modest speed increase")
	check(game.sequence_duration >= 20.0 and game.sequence_duration <= 25.0, "Stage two fits the requested duration")
	check(game.timeline.stream == game.SONG_MIXES[1], "Stage two uses its own passage of the same recording")
	for index in range(1, game.notes.size()):
		check(game.notes[index].time - game.notes[index - 1].time >= 0.37, "Stage two gives readable spacing between single-key hits")
	for index in range(game.notes.size()):
		var note: Dictionary = game.notes[index]
		game._advance(note.time)
		game._judge(note.lane)
	game._advance(game.sequence_duration)
	check(game.stage == 2 and game.showing_stage_transition and game.lead_in == 4.0 and not game.success_prompt.visible, "Clearing stage two automatically introduces stage three")
	check(game.note_speed == 174.0 and game.notes.size() == 25, "Stage three adds a modest speed increase and two more notes")
	check(game.sequence_duration >= 20.0 and game.sequence_duration <= 25.0, "Stage three fits the requested duration")
	for index in range(1, game.notes.size()):
		check(game.notes[index].time - game.notes[index - 1].time >= 0.37, "Stage three keeps readable spacing between single-key hits")
	for note: Dictionary in game.notes:
		game._advance(note.time)
		game._judge(note.lane)
	game._advance(game.sequence_duration)
	check(not game.primary.visible and game.success_prompt.visible and game.continue_button.has_focus(), "Clearing all three stages opens the Continue prompt")
	check(game.success_prompt.find_children("*", "Button", true, false) == [game.continue_button] and completions[0] == 0, "The completion panel only offers Continue")
	game.continue_button.pressed.emit()
	await create_timer(0.75).timeout
	check(completions[0] == 1 and exits[0] == 1, "Continue commits the trial once")
	print("RHYTHM CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
