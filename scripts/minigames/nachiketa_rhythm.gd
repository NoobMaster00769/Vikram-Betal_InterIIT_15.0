extends Control
## Standalone scene. The host may connect completed / exit_requested when integrated.
signal completed(accuracy: float)
signal exit_requested

enum Phase { IDLE, LISTEN, COUNT_IN, PLAY, RESULT, COMPLETE }
const INK := Color("302735")
const MUTED := Color("655143")
const RED := Color("913d32")
const GREEN := Color("385b4b")
const OPENING = preload("res://scripts/minigames/book_opening.gd")
const CLOSING = preload("res://scripts/minigames/book_closing.gd")
const NAMES := ["Sa", "Re", "Ga", "Pa", "Dhin", "Na"]
const KEYS := [KEY_A, KEY_S, KEY_D, KEY_J, KEY_K, KEY_L]
const KEY_NAMES := ["A", "S", "D", "J", "K", "L"]
const COLORS := [Color("3e6261"), Color("3e6261"), Color("8c4937"), Color("8c4937"), Color("71552e"), Color("71552e")]
# Every slot is one beat. -1 is an explicit rest, never a note to press.
const PHRASES := [[0, 1, 0, 3], [0, 2, 4, 1, 3, 5], [0, 2, 4, -1, 1, 3, 5, 0]]
const TEMPOS := [64.0, 68.0, 72.0]
const PRECISE_TEMPOS := [76.0, 84.0, 90.0]
var phase: Phase = Phase.IDLE
var round_index := 0
var beat_seconds := 60.0 / 64.0
var elapsed := 0.0
var cue_index := 0
var next_note := 0
var hits := 0
var total_hits := 0
var total_notes := 0
var gentle := true
var canvas: Control
var heading: Label
var status: Label
var feedback: Label
var round_label: Label
var progress_label: Label
var primary: Button
var replay: Button
var timing: Button
var note_buttons: Array[Button] = []
var slots: Array[Panel] = []
var slot_labels: Array[Label] = []
var marks: Array[Label] = []
var sounds: Array[AudioStreamPlayer] = []
var click: AudioStreamPlayer
var beat_bar: Range
var _closed: bool = false
var result_panel: PanelContainer
var result_shade: ColorRect
var continue_button: Button

func _ready() -> void:
	canvas = $BookCanvas
	var left: Control = $BookCanvas/LeftPage
	heading = left.get_node("Heading")
	status = left.get_node("Status")
	feedback = left.get_node("Feedback")
	round_label = left.get_node("RoundLabel")
	progress_label = $BookCanvas/RightPage/ProgressLabel
	primary = left.get_node("ListenButton")
	replay = left.get_node("ReplayButton")
	timing = left.get_node("TimingButton")
	beat_bar = left.get_node("BeatProgress")
	for i in range(8):
		var slot: Panel = left.get_node("Notes/Beat%d" % (i + 1))
		slots.append(slot)
		slot_labels.append(slot.get_node("Note"))
		marks.append(slot.get_node("Key"))
	for i in range(6):
		var instrument: String = ["Bansuri", "Sitar", "Tabla"][i >> 1]
		var button: Button = $BookCanvas/RightPage.get_node(instrument + "/" + NAMES[i] + "Button")
		note_buttons.append(button)
		button.pressed.connect(_press_note.bind(i))
		sounds.append($Audio.get_node(NAMES[i]))
	click = $Audio/Tick
	primary.pressed.connect(_primary)
	replay.pressed.connect(_listen)
	timing.pressed.connect(_toggle_timing)
	left.get_node("CloseButton").pressed.connect(_leave)
	beat_bar.value_changed.connect(_update_progress)
	resized.connect(_fit)
	_fit()
	_show_phrase()
	_update_progress(0)
	primary.grab_focus()
	_build_completion_popup()
	add_child(OPENING.new())

func _update_progress(value: float) -> void:
	var fill: ColorRect = beat_bar.get_node("Fill")
	var track: ColorRect = beat_bar.get_node("Track")
	fill.scale = Vector2.ONE
	fill.size.x = track.size.x * value / 100.0

func _fit() -> void:
	var factor := minf(size.x / 1920.0, size.y / 1080.0)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - Vector2(1920, 1080) * factor) * 0.5

func _show_phrase() -> void:
	var tempo: float = TEMPOS[round_index] if gentle else PRECISE_TEMPOS[round_index]
	beat_seconds = 60.0 / tempo
	round_label.text = "PHRASE %d OF 3   /   %d BPM" % [round_index + 1, tempo]
	var phrase: Array = PHRASES[round_index]
	for i in range(8):
		slots[i].visible = i < phrase.size()
		if i >= phrase.size(): continue
		var n: int = phrase[i]
		slot_labels[i].text = NAMES[n] if n >= 0 else "Rest"
		slot_labels[i].add_theme_color_override("font_color", COLORS[n] if n >= 0 else MUTED)
		marks[i].text = "[%s]" % KEY_NAMES[n] if n >= 0 else "silence"
		_mark_slot(i, "", false)
	beat_bar.value = 0

func _listen() -> void:
	if phase in [Phase.LISTEN, Phase.COUNT_IN, Phase.PLAY]: return
	if _closed or phase == Phase.COMPLETE: return
	_show_phrase()
	hits = 0
	next_note = 0
	cue_index = 0
	elapsed = -beat_seconds
	phase = Phase.LISTEN
	status.text = "Listen to the phrase…"
	feedback.text = "Watch the notes and hear their order.\nYour turn follows a three-beat count-in."
	_set_busy(true)

func _process(delta: float) -> void:
	if phase not in [Phase.LISTEN, Phase.COUNT_IN, Phase.PLAY]: return
	elapsed += delta
	var phrase: Array = PHRASES[round_index]
	if phase == Phase.LISTEN:
		if cue_index < phrase.size() and elapsed >= cue_index * beat_seconds:
			if cue_index > 0: _mark_slot(cue_index - 1, "", false)
			_mark_slot(cue_index, "hear", true)
			if phrase[cue_index] >= 0: _sound(phrase[cue_index])
			cue_index += 1
		beat_bar.value = clampf(elapsed / (phrase.size() * beat_seconds) * 100, 0, 100)
		if elapsed >= phrase.size() * beat_seconds:
			_show_phrase()
			phase = Phase.COUNT_IN
			elapsed = 0
			cue_index = -1
	elif phase == Phase.COUNT_IN:
		var beat := int(elapsed / beat_seconds)
		if beat < 3 and beat != cue_index:
			cue_index = beat
			status.text = "Your turn in… %d" % (3 - beat)
			click.play()
		if elapsed >= 3 * beat_seconds:
			elapsed -= 3 * beat_seconds
			phase = Phase.PLAY
			status.text = "Your turn — follow the notes"
			feedback.text = "Follow the lit notes. One mistake is okay.\nLeave the rest silent." if gentle else "Play each note as its tile lights up.\nLeave the rest silent."
			for b in note_buttons: b.disabled = false
	else:
		beat_bar.value = clampf(elapsed / (phrase.size() * beat_seconds) * 100, 0, 100)
		# Drain misses after a stall rather than leaving the round stuck.
		while next_note < phrase.size() and elapsed > next_note * beat_seconds + _window():
			_mark_slot(next_note, "rest" if phrase[next_note] < 0 else "miss", false)
			next_note += 1
		for i in range(phrase.size()):
			if i >= next_note:
				var active := absf(elapsed - i * beat_seconds) <= _window()
				_mark_slot(i, "now" if active else "", active)
		if elapsed >= phrase.size() * beat_seconds:
			_finish_round()

func _window() -> float:
	return 0.40 if gentle else 0.20

func _press_note(index: int) -> void:
	if _closed or phase == Phase.COMPLETE: return
	if phase in [Phase.LISTEN, Phase.COUNT_IN]: return
	_sound(index)
	if phase != Phase.PLAY: return
	var phrase: Array = PHRASES[round_index]
	if next_note >= phrase.size(): return
	var error := elapsed - next_note * beat_seconds
	if absf(error) > _window():
		feedback.text = "A little early — wait for the lit tile."
		return
	var correct: bool = phrase[next_note] == index
	if correct:
		hits += 1
		feedback.text = "In harmony!" if absf(error) < 0.13 else "Matched — keep the rhythm."
	else:
		feedback.text = "Keep this beat silent." if phrase[next_note] < 0 else "Listen for %s on this beat." % NAMES[phrase[next_note]]
	_mark_slot(next_note, "good" if correct else "wrong", false)
	next_note += 1

func _finish_round() -> void:
	if _closed or phase == Phase.COMPLETE: return
	phase = Phase.RESULT
	_set_busy(false)
	var count := 0
	for n: int in PHRASES[round_index]:
		if n >= 0: count += 1
	# Gentle play forgives one missed/wrong note or one broken rest.
	var mistakes := count - hits + int(_rest_failed())
	var passed := mistakes <= (1 if gentle else 0)
	status.text = "%d / %d notes matched" % [hits, count]
	if passed:
		total_hits += hits
		total_notes += count
		if round_index == PHRASES.size() - 1:
			phase = Phase.COMPLETE
			heading.text = "In harmony"
			status.text = "Every phrase restored!"
			feedback.text = "You listened, remembered, and replied.\nThe page holds your melody."
			primary.hide()
			_set_busy(true)
			progress_label.text = "All 3 phrases complete"
			completed.emit(float(total_hits) / maxi(total_notes, 1))
			_show_completion_popup()
		else:
			feedback.text = "A beautiful echo. Ready for the next phrase?"
			primary.text = "Next phrase"
			progress_label.text = "%d / 3 phrases restored" % (round_index + 1)
	else:
		feedback.text = "Try again — one mistake is okay.\nThere is no limit on retries." if gentle else "Listen again, then echo every note.\nThere is no limit on retries."
		primary.text = "Try this phrase again"

func _rest_failed() -> bool:
	for i in range(PHRASES[round_index].size()):
		if PHRASES[round_index][i] < 0 and marks[i].text == "wrong": return true
	return false

func _primary() -> void:
	if _closed or phase == Phase.COMPLETE: return
	if phase == Phase.RESULT and primary.text == "Next phrase": round_index += 1
	if phase == Phase.COMPLETE: heading.text = "Listen & echo"
	_listen()

func _toggle_timing() -> void:
	gentle = not gentle
	timing.text = "Gentle timing" if gentle else "Precise timing"
	_show_phrase()

func _set_busy(value: bool) -> void:
	primary.disabled = value
	replay.disabled = value
	timing.disabled = value
	for b in note_buttons: b.disabled = value

func _mark_slot(index: int, result: String, active: bool) -> void:
	var border := INK if active else Color("a58765")
	if result == "good": border = GREEN
	elif result in ["wrong", "miss"]: border = RED
	var ink_mark := _style(Color("805b3217") if active else Color.TRANSPARENT, border, 0)
	ink_mark.border_width_bottom = 3 if active else 1
	slots[index].add_theme_stylebox_override("panel", ink_mark)
	marks[index].text = result if not result.is_empty() else ("[%s]" % KEY_NAMES[PHRASES[round_index][index]] if PHRASES[round_index][index] >= 0 else "silence")
	marks[index].add_theme_color_override("font_color", border)

func _sound(index: int) -> void:
	sounds[index].play()
	# A short ink flash, with no movement, also supports reduced-motion preferences.
	var button := note_buttons[index]
	button.modulate = Color("fff0ce")
	create_tween().tween_property(button, "modulate", Color.WHITE, 0.18)

func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F2 or event.physical_keycode == KEY_F2):
		get_viewport().set_input_as_handled()
		_dev_solve()

func _dev_solve() -> void:
	if phase == Phase.COMPLETE or _closed:
		return
	for audio in sounds:
		audio.stop()
	click.stop()
	round_index = PHRASES.size() - 1
	_show_phrase()
	total_notes = 0
	for phrase in PHRASES:
		for note in phrase:
			if note >= 0:
				total_notes += 1
	hits = 0
	for i in PHRASES[round_index].size():
		var note: int = PHRASES[round_index][i]
		if note >= 0:
			hits += 1
		_mark_slot(i, "good" if note >= 0 else "rest", false)
	total_notes -= hits
	total_hits = total_notes
	next_note = PHRASES[round_index].size()
	beat_bar.value = 100
	_finish_round()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: int = event.physical_keycode
	if key == KEY_ESCAPE:
		_leave()
	elif key == KEY_R:
		_listen()
	else:
		var index := KEYS.find(key)
		if index < 0: return
		_press_note(index)
	get_viewport().set_input_as_handled()

func _build_completion_popup() -> void:
	result_shade = ColorRect.new()
	result_shade.size = Vector2(1920,1080)
	result_shade.color = Color(0.055,0.07,0.10,0.62)
	result_shade.z_index = 20
	result_shade.hide()
	canvas.add_child(result_shade)
	result_panel = PanelContainer.new()
	result_panel.position = Vector2(620,380)
	result_panel.custom_minimum_size = Vector2(680,280)
	result_panel.z_index = 21
	var paper := _style(Color("dec096"), Color("71552e"), 3)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		paper.set_content_margin(side, 28)
	result_panel.add_theme_stylebox_override("panel", paper)
	result_panel.hide()
	canvas.add_child(result_panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	result_panel.add_child(box)
	var title := Label.new()
	title.text = "The Rhythm Is Restored"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", preload("res://assets/menu/fonts/GrenzeGotisch.ttf"))
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", INK)
	box.add_child(title)
	var body := Label.new()
	body.text = "All three phrases are complete.\nThe way onward is open."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_override("font", preload("res://assets/menu/fonts/PixelifySans.ttf"))
	body.add_theme_font_size_override("font_size", 27)
	body.add_theme_color_override("font_color", MUTED)
	box.add_child(body)
	continue_button = Button.new()
	continue_button.text = "Continue"
	continue_button.custom_minimum_size = Vector2(160,44)
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	continue_button.add_theme_font_override("font", preload("res://assets/menu/fonts/PixelifySans.ttf"))
	continue_button.add_theme_font_size_override("font_size", 27)
	continue_button.add_theme_color_override("font_color", INK)
	continue_button.add_theme_stylebox_override("normal", _style(Color("d2ad82"), Color("a5815c"), 2))
	continue_button.add_theme_stylebox_override("hover", _style(Color("ecd1a7"), Color("8c4937"), 2))
	continue_button.add_theme_stylebox_override("pressed", _style(Color("b7956f"), Color("71552e"), 2))
	continue_button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, INK, 2))
	continue_button.pressed.connect(_leave)
	box.add_child(continue_button)

func _show_completion_popup() -> void:
	result_shade.show()
	result_panel.show()
	continue_button.grab_focus()

func _leave() -> void:
	if _closed:
		return
	_closed = true
	phase = Phase.IDLE
	for player in sounds: player.stop()
	click.stop()
	var opening := get_node_or_null("BookOpening")
	if opening != null:
		opening.finish()
	var closing := CLOSING.new()
	add_child(closing)
	await closing.finished
	exit_requested.emit()
	# Standalone fallback; an integrated host handles the signal itself.
	if exit_requested.get_connections().is_empty():
		get_tree().change_scene_to_file("res://scenes/menu/MainMenu.tscn")

func _style(fill: Color, border: Color, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.content_margin_left = 5
	style.content_margin_right = 5
	return style
