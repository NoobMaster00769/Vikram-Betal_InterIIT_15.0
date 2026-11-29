extends Control
## Standalone scene. The host may connect completed / exit_requested when integrated.
signal completed(accuracy: float)
signal exit_requested

enum Phase { IDLE, LISTEN, COUNT_IN, PLAY, RESULT, COMPLETE }
const INK := Color("302735")
const MUTED := Color("655143")
const RED := Color("913d32")
const GREEN := Color("385b4b")
const PAPER := Color("dec096")
const FONT: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const BOOK: Texture2D = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Open/4.png")
const NAMES := ["Sa", "Re", "Ga", "Pa", "Dhin", "Na"]
const KEYS := [KEY_A, KEY_S, KEY_D, KEY_J, KEY_K, KEY_L]
const KEY_NAMES := ["A", "S", "D", "J", "K", "L"]
const COLORS := [Color("3e6261"), Color("3e6261"), Color("8c4937"), Color("8c4937"), Color("71552e"), Color("71552e")]
const AUDIO := [preload("res://assets/minigames/echoes/audio/sa.wav"), preload("res://assets/minigames/echoes/audio/re.wav"), preload("res://assets/minigames/echoes/audio/ga.wav"), preload("res://assets/minigames/echoes/audio/pa.wav"), preload("res://assets/minigames/echoes/audio/dhin.wav"), preload("res://assets/minigames/echoes/audio/na.wav")]
const TICK: AudioStream = preload("res://assets/minigames/echoes/audio/tick.wav")
# Every slot is one beat. -1 is an explicit rest, never a note to press.
const PHRASES := [[0, 1, 0, 3], [0, 2, 4, 1, 3, 5], [0, 2, 4, -1, 1, 3, 5, 0]]
const TEMPOS := [76.0, 84.0, 90.0]
var phase: Phase = Phase.IDLE
var round_index := 0
var beat_seconds := 60.0 / 76.0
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

func _ready() -> void:
	canvas = Control.new()
	canvas.size = Vector2(1920, 1080)
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(canvas)
	resized.connect(_fit)
	_fit()
	_build_ui()
	for stream: AudioStream in AUDIO:
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -9
		add_child(player)
		sounds.append(player)
	click = AudioStreamPlayer.new()
	click.stream = TICK
	click.volume_db = -16
	add_child(click)
	_show_phrase()
	primary.grab_focus()

func _fit() -> void:
	var factor := minf(size.x / 1920.0, size.y / 1080.0)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - Vector2(1920, 1080) * factor) * 0.5

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.size = Vector2(1920, 1080)
	backdrop.color = Color("0e1423")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(backdrop)
	# Crop the source's transparent surround so the paper fills the viewport.
	var spread := AtlasTexture.new()
	spread.atlas = BOOK
	spread.region = Rect2(112, 172, 672, 428)
	var book := _image(canvas, spread, Rect2(75, 30, 1770, 1020))
	book.stretch_mode = TextureRect.STRETCH_SCALE
	_label(canvas, "N A C H I K E T A   /   T H E   L I S T E N I N G   P A G E", Rect2(185, 130, 650, 32), 21, MUTED)
	heading = _label(canvas, "Listen & echo", Rect2(185, 169, 650, 82), 64, INK, true)
	_label(canvas, "Hear the melody. Let the page guide your hands.", Rect2(185, 253, 650, 38), 25, MUTED)
	_rule(Rect2(212, 307, 596, 1))
	_label(canvas, "The instruments", Rect2(1050, 137, 650, 82), 62, INK, true)
	_label(canvas, "Play the inked notes, or press their letter keys.", Rect2(1050, 229, 650, 38), 25, MUTED)
	_rule(Rect2(1075, 283, 600, 1))
	round_label = _label(canvas, "", Rect2(185, 329, 650, 35), 23, MUTED)
	status = _label(canvas, "First, explore the sounds", Rect2(185, 375, 650, 45), 32, INK)
	for i in range(8):
		var x := 220 + (i % 4) * 148
		var y := 445 + (i / 4) * 115
		var panel := Panel.new()
		panel.position = Vector2(x, y)
		panel.size = Vector2(126, 100)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(panel)
		slots.append(panel)
		slot_labels.append(_label(panel, "", Rect2(0, 10, 126, 42), 37, INK))
		marks.append(_label(panel, "", Rect2(0, 62, 126, 30), 23, MUTED))
	beat_bar = Range.new()
	beat_bar.position = Vector2(230, 681)
	beat_bar.size = Vector2(560, 3)
	beat_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(beat_bar)
	beat_bar.draw.connect(func():
		beat_bar.draw_line(Vector2.ZERO, Vector2(560, 0), Color("a4836055"), 1)
		if beat_bar.value > 0:
			beat_bar.draw_line(Vector2.ZERO, Vector2(560 * beat_bar.value / 100.0, 0), INK, 2)
	)
	beat_bar.value_changed.connect(func(_value: float): beat_bar.queue_redraw())
	feedback = _label(canvas, "Try the six sounds on the facing page.\nThen listen, remember, and echo the phrase.", Rect2(185, 704, 650, 76), 26, MUTED)
	primary = _button(canvas, "Listen to phrase", Rect2(285, 793, 450, 60), _primary)
	primary.add_theme_font_override("font", TITLE)
	primary.add_theme_font_size_override("font_size", 40)
	replay = _button(canvas, "Replay [R]", Rect2(228, 858, 245, 38), _listen)
	timing = _button(canvas, "Gentle timing", Rect2(530, 858, 265, 38), _toggle_timing)
	for instrument in range(3):
		var y := 309 + instrument * 198
		var texture: Texture2D = load("res://assets/minigames/echoes/" + ["bansuri", "sitar", "tabla"][instrument] + ".png")
		_label(canvas, ["I.  Bansuri", "II.  Sitar", "III.  Tabla"][instrument], Rect2(1050, y, 370, 40), 34, INK, true)
		var art := _image(canvas, texture, Rect2(1045, y + 40, 385, 165))
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		for n in range(2):
			var index := instrument * 2 + n
			var b := _button(canvas, NAMES[index] + "\n[" + KEY_NAMES[index] + "]", Rect2(1450 + n * 125, y + 75, 108, 94), _press_note.bind(index))
			b.add_theme_font_size_override("font_size", 30)
			b.add_theme_color_override("font_color", COLORS[index])
			b.tooltip_text = ["Bansuri", "Sitar", "Tabla"][instrument] + " — " + NAMES[index]
			note_buttons.append(b)
		if instrument < 2: _rule(Rect2(1090, y + 195, 545, 1), false)
	progress_label = _label(canvas, "Three phrases. Take your time.", Rect2(1060, 916, 635, 28), 23, MUTED)
	_button(canvas, "Close the page [Esc]", Rect2(342, 911, 335, 32), _leave)

func _rule(bounds: Rect2, ornament: bool = true) -> void:
	var rule := Control.new()
	rule.position = bounds.position
	rule.size = bounds.size
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(rule)
	rule.draw.connect(func():
		var w := bounds.size.x
		var color := Color("9c7454")
		rule.draw_line(Vector2.ZERO, Vector2(w, 0), color, 1)
		if ornament:
			var center := Vector2(w * 0.5, 0)
			rule.draw_colored_polygon(PackedVector2Array([center + Vector2(-6, 0), center + Vector2(0, -5), center + Vector2(6, 0), center + Vector2(0, 5)]), color)
	)

func _show_phrase() -> void:
	beat_seconds = 60.0 / TEMPOS[round_index]
	round_label.text = "PHRASE %d OF 3   /   %d BPM" % [round_index + 1, TEMPOS[round_index]]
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
	if phase == Phase.COMPLETE:
		round_index = 0
		total_hits = 0
		total_notes = 0
		heading.text = "Listen & echo"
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
			feedback.text = "Play each note as its tile lights up.\nLeave the rest silent."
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
	return 0.32 if gentle else 0.20

func _press_note(index: int) -> void:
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
	phase = Phase.RESULT
	_set_busy(false)
	var count := 0
	for n: int in PHRASES[round_index]:
		if n >= 0: count += 1
	var passed := hits == count and not _rest_failed()
	status.text = "%d / %d notes matched" % [hits, count]
	if passed:
		total_hits += hits
		total_notes += count
		if round_index == PHRASES.size() - 1:
			phase = Phase.COMPLETE
			heading.text = "In harmony"
			status.text = "Every phrase restored!"
			feedback.text = "You listened, remembered, and replied.\nThe page holds your melody."
			primary.text = "Play again"
			progress_label.text = "All 3 phrases complete"
			completed.emit(float(total_hits) / maxi(total_notes, 1))
		else:
			feedback.text = "A beautiful echo. Ready for the next phrase?"
			primary.text = "Next phrase"
			progress_label.text = "%d / 3 phrases restored" % (round_index + 1)
	else:
		feedback.text = "Listen again, then echo every note.\nThere is no limit on retries."
		primary.text = "Try this phrase again"

func _rest_failed() -> bool:
	for i in range(PHRASES[round_index].size()):
		if PHRASES[round_index][i] < 0 and marks[i].text == "wrong": return true
	return false

func _primary() -> void:
	if phase == Phase.RESULT and primary.text == "Next phrase": round_index += 1
	if phase == Phase.COMPLETE: heading.text = "Listen & echo"
	_listen()

func _toggle_timing() -> void:
	gentle = not gentle
	timing.text = "Gentle timing" if gentle else "Precise timing"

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

func _leave() -> void:
	phase = Phase.IDLE
	for player in sounds: player.stop()
	click.stop()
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

func _label(parent: Node, text: String, bounds: Rect2, font_size: int, color: Color, title: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.position = bounds.position
	label.size = bounds.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", TITLE if title else FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, bounds: Rect2, action: Callable, _dark: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.position = bounds.position
	button.size = bounds.size
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", RED)
	button.add_theme_color_override("font_focus_color", RED)
	button.add_theme_color_override("font_disabled_color", MUTED)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := _style(Color.TRANSPARENT, Color("a5815c"), 0)
		style.border_width_bottom = 1
		if state in ["hover", "focus", "pressed"]:
			style.border_color = RED
			style.border_width_bottom = 2
		if state == "pressed": style.bg_color = Color("805b3217")
		if state == "disabled": style.border_color = Color("a5815c60")
		button.add_theme_stylebox_override(state, style)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _image(parent: Node, texture: Texture2D, bounds: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = texture
	image.position = bounds.position
	image.size = bounds.size
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image
