extends Control

signal completed(accuracy: float)
signal exit_requested

enum Phase { IDLE, LISTEN, COUNT_IN, PLAY, RESULT, COMPLETE }
enum Judgment { PENDING, HIT, WRONG, MISS }
enum Direction { UP, LEFT, DOWN, RIGHT }
enum Note { SA, RE, GA, PA, DHIN, NA, MA, DHA, NI, TE }

const OPENING = preload("res://scripts/minigames/book_opening.gd")
const CLOSING = preload("res://scripts/minigames/book_closing.gd")
const PIXEL_FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const INK := Color("302735")
const MUTED := Color("655143")
const RULE := Color("a5815c")
const RED := Color("913d32")
const GREEN := Color("385b4b")
const GOLD := Color("845126")
const NAMES := ["Sa", "Re", "Ga", "Pa", "Dhin", "Na", "Ma", "Dha", "Ni"]
const INSTRUMENTS := ["Bansuri", "Sitar", "Tabla"]
const NOTE_INSTRUMENTS := [0, 0, 1, 1, 2, 2, 1, 0, 0]
const INSTRUMENT_COLORS := [Color("3e6261"), Color("8c4937"), Color("71552e")]
const WASD_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D]
const ARROW_KEYS := [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
const KEY_NAMES := ["W", "A", "S", "D"]
const DIRECTION_NAMES := ["Up", "Left", "Down", "Right"]
# The chart chooses the sound when a direction covers more than one note.
const NOTE_DIRECTIONS := [
	Direction.UP, Direction.LEFT, Direction.DOWN, Direction.RIGHT, Direction.DOWN,
	Direction.LEFT, Direction.UP, Direction.LEFT, Direction.RIGHT,
]
const PREVIEW_NOTES := [Note.SA, Note.RE, Note.GA, Note.PA]
const REST := -1

# Adapted from Popley, The Music of India, appendix III, pp. 157–158.
# Each cue gives its beat offset and the note to play. See SOURCES.md.
const PHRASES := [
	# Mālsarī, two lines from the Astāi reduced to a four-beat backing.
	[
		Vector2(0, Note.SA), Vector2(1, Note.GA), Vector2(2, Note.GA), Vector2(3, Note.PA),
		Vector2(4, Note.PA), Vector2(5, Note.GA), Vector2(6, Note.SA), Vector2(7, REST),
	],
	# Bilāval, characteristic phrase and a short answer.
	[
		Vector2(0, Note.SA), Vector2(1, Note.GA), Vector2(1.5, Note.PA),
		Vector2(2, Note.MA), Vector2(3, Note.GA), Vector2(3.5, Note.RE),
		Vector2(4, Note.GA), Vector2(4.5, Note.RE), Vector2(5, Note.SA),
		Vector2(6, Note.DHIN), Vector2(6.5, Note.NA), Vector2(7, REST),
		Vector2(8, Note.PA), Vector2(8.5, Note.MA), Vector2(9, Note.GA),
		Vector2(10, Note.RE), Vector2(11, Note.SA),
	],
	# Bilāval, extended passage with a return to the characteristic phrase.
	[
		Vector2(0, Note.SA), Vector2(0.5, Note.GA), Vector2(1, Note.PA), Vector2(1.5, Note.MA),
		Vector2(2, Note.GA), Vector2(2.5, Note.RE), Vector2(3, Note.SA), Vector2(3.5, Note.GA),
		Vector2(4, Note.PA), Vector2(4.5, Note.DHA), Vector2(5, Note.NI),
		Vector2(6, Note.DHA), Vector2(6.5, Note.PA), Vector2(7, Note.MA),
		Vector2(8, Note.GA), Vector2(8.5, Note.RE), Vector2(9, Note.SA),
		Vector2(10, Note.PA), Vector2(10.5, Note.DHA), Vector2(11, Note.PA),
		Vector2(12, Note.MA), Vector2(12.5, Note.GA), Vector2(13, Note.RE),
		Vector2(13.5, Note.GA), Vector2(14, Note.RE), Vector2(15, REST),
		Vector2(16, Note.SA), Vector2(16.5, Note.GA), Vector2(17, Note.PA), Vector2(17.5, Note.DHA),
		Vector2(18, Note.NI), Vector2(18.5, Note.DHA), Vector2(19, Note.PA), Vector2(19.5, Note.MA),
		Vector2(20, Note.GA), Vector2(20.5, Note.RE), Vector2(21, Note.GA),
		Vector2(21.5, Note.RE), Vector2(22, Note.SA),
	],
]
const MELODY_NAMES := ["Mālsarī", "Bilāval", "Bilāval"]
const PHRASE_LENGTHS := [8, 12, 24]
const TEMPOS := [68.0, 72.0, 96.0]
const PRECISE_TEMPOS := [84.0, 90.0, 100.0]
const CYCLE_BEATS := 4
const MIX_RATE := 24000
const PREROLL := 0.35
const HIT_X := 106.0
const BEAT_SPACING := 183.0

var phase: Phase = Phase.IDLE
var round_index := 0
var gentle := true
var beat_seconds := 60.0 / TEMPOS[0]
var phase_beat := 0.0
var audible_time := 0.0
var output_latency := 0.0
var heard_cues := 0
var next_cue := 0
var hits := 0
var rest_errors := 0
var last_miss_beat := -INF
var judgments: Array[Judgment] = []
var best_hits: Array[int] = [-1, -1, -1]
var note_buttons: Array[Button] = []
var sounds: Array[AudioStreamPlayer] = []
var button_flashes: Array[Tween] = []
var sample_data: Array[PackedByteArray] = []
var _closed := false
var result_panel: PanelContainer
var result_shade: ColorRect
var continue_button: Button
var result_body: Label

@onready var canvas: Control = $BookCanvas
@onready var lane: Control = $BookCanvas/LeftPage/PromptLane
@onready var cycle: Control = $BookCanvas/LeftPage/BeatCycle
@onready var heading: Label = $BookCanvas/LeftPage/Heading
@onready var round_label: Label = $BookCanvas/LeftPage/RoundLabel
@onready var status: Label = $BookCanvas/LeftPage/Status
@onready var feedback: Label = $BookCanvas/LeftPage/Feedback
@onready var primary: Button = $BookCanvas/LeftPage/ListenButton
@onready var replay: Button = $BookCanvas/LeftPage/ReplayButton
@onready var timing: Button = $BookCanvas/LeftPage/TimingButton
@onready var close_button: Button = $BookCanvas/LeftPage/CloseButton
@onready var practice_credit: Label = $BookCanvas/RightPage/PracticeCredit
@onready var timeline: AudioStreamPlayer = $Audio/Timeline

func _ready() -> void:
	for index in NAMES.size():
		var instrument: String = INSTRUMENTS[NOTE_INSTRUMENTS[index]]
		var button: Button = $BookCanvas/RightPage.get_node(instrument + "/" + NAMES[index] + "Button")
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		button.pressed.connect(_press_note.bind(index))
		note_buttons.append(button)
		button_flashes.append(null)
		var player: AudioStreamPlayer = $Audio.get_node(NAMES[index])
		sounds.append(player)
		sample_data.append((player.stream as AudioStreamWAV).data)
	sample_data.append(($Audio/Te.stream as AudioStreamWAV).data)
	primary.pressed.connect(_primary)
	replay.pressed.connect(_listen)
	timing.pressed.connect(_toggle_timing)
	close_button.pressed.connect(_leave)
	lane.draw.connect(_draw_lane)
	cycle.draw.connect(_draw_cycle)
	timeline.finished.connect(_on_timeline_finished)
	resized.connect(_fit)
	_fit()
	_show_phrase()
	_build_completion_popup()
	primary.grab_focus()
	add_child(OPENING.new())

func _fit() -> void:
	var book_size := Vector2(1920, 1080)
	var factor := minf(size.x / book_size.x, size.y / book_size.y)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - book_size * factor) * 0.5

func _show_phrase() -> void:
	var tempo: float = TEMPOS[round_index] if gentle else PRECISE_TEMPOS[round_index]
	beat_seconds = 60.0 / tempo
	round_label.text = "PHRASE %d OF %d  /  %d BEATS  /  %d BPM" % [
		round_index + 1, PHRASES.size(), PHRASE_LENGTHS[round_index], tempo,
	]
	practice_credit.text = "%s (Popley) · Original four-beat backing" % MELODY_NAMES[round_index]
	lane.queue_redraw()
	cycle.queue_redraw()

func _is_running() -> bool:
	return phase in [Phase.LISTEN, Phase.COUNT_IN, Phase.PLAY]

func _primary() -> void:
	if _closed or _is_running() or phase == Phase.COMPLETE:
		return
	if phase == Phase.RESULT and best_hits[round_index] >= 0:
		round_index += 1
	_listen()

func _listen() -> void:
	if _closed or phase == Phase.COMPLETE:
		return
	timeline.stop()
	for player in sounds:
		player.stop()
	_show_phrase()
	heard_cues = 0
	next_cue = 0
	hits = 0
	rest_errors = 0
	last_miss_beat = -INF
	judgments.clear()
	judgments.resize(PHRASES[round_index].size())
	judgments.fill(Judgment.PENDING)
	audible_time = 0.0
	phase_beat = -PREROLL / beat_seconds
	phase = Phase.LISTEN
	status.text = "Listen to the phrase"
	_set_feedback("Hear the notes and the repeating tabla cycle.\nA four-beat count-in follows.")
	_set_controls()
	timeline.stream = _build_timeline()
	output_latency = AudioServer.get_output_latency()
	timeline.play()

func _toggle_timing() -> void:
	if _closed or _is_running() or phase == Phase.COMPLETE:
		return
	gentle = not gentle
	timing.text = "Gentle timing" if gentle else "Precise timing"
	_show_phrase()
	var description := "Gentle has a wider hit window and allows one mistake."
	if not gentle:
		description = "Precise moves faster and requires every note."
	_set_feedback(description)

func _set_controls() -> void:
	var finished := phase == Phase.COMPLETE
	primary.disabled = _is_running() or finished
	replay.disabled = finished
	timing.disabled = _is_running() or finished
	for button in note_buttons:
		button.disabled = phase == Phase.LISTEN or finished

# Bake all scheduled audio into one stream. Demo notes, count-in, and the
# player's backing beat land on sample boundaries even if a frame is dropped.
func _build_timeline() -> AudioStreamWAV:
	var length: int = PHRASE_LENGTHS[round_index]
	var play_start := length + CYCLE_BEATS
	var total_beats := play_start + length
	var mix := PackedFloat32Array()
	mix.resize(_sample_at(total_beats) + MIX_RATE)
	var backing := [Note.DHIN, Note.NA, Note.TE, Note.NA]
	var gains := [0.66, 0.28, 0.32, 0.34]
	for beat in range(total_beats + 1):
		var position := beat % CYCLE_BEATS
		var gain: float = gains[position]
		if beat >= length and beat < play_start:
			gain *= 1.18
		_mix_sample(mix, backing[position], _sample_at(beat), gain)
	for cue: Vector2 in PHRASES[round_index]:
		if cue.y >= 0:
			_mix_sample(mix, int(cue.y), _sample_at(cue.x), 1.0)
	var pcm := PackedByteArray()
	pcm.resize(mix.size() * 2)
	for frame in mix.size():
		pcm.encode_s16(frame * 2, roundi(clampf(mix[frame], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = pcm
	return stream

func _sample_at(beat: float) -> int:
	return roundi((PREROLL + beat * beat_seconds) * MIX_RATE)

func _mix_sample(mix: PackedFloat32Array, index: int, offset: int, gain: float) -> void:
	var pcm := sample_data[index]
	for frame in range(pcm.size() >> 1):
		mix[offset + frame] += pcm.decode_s16(frame * 2) * (gain / 32768.0)

func _song_time() -> float:
	# The mix clock leads the speaker. Use the audible position for visuals
	# and input, and ignore small backwards jumps between mix callbacks.
	var mixed := timeline.get_playback_position() + AudioServer.get_time_since_last_mix()
	audible_time = maxf(audible_time, mixed - output_latency)
	return audible_time

func _process(_delta: float) -> void:
	if _is_running():
		_advance(_song_time())

func _on_timeline_finished() -> void:
	if _is_running():
		_advance(timeline.stream.get_length())

func _advance(time: float) -> void:
	var length: int = PHRASE_LENGTHS[round_index]
	var beat := (time - PREROLL) / beat_seconds
	var chart: Array = PHRASES[round_index]
	if beat < length:
		phase_beat = beat
		while heard_cues < chart.size() and chart[heard_cues].x <= phase_beat:
			var cue: Vector2 = chart[heard_cues]
			if cue.y >= 0:
				_flash(int(cue.y))
			heard_cues += 1
	elif beat < length + CYCLE_BEATS:
		if phase != Phase.COUNT_IN:
			phase = Phase.COUNT_IN
			_set_controls()
			_set_feedback("Match each arrow as it reaches the marker.\nUse WASD or the arrow keys.")
		phase_beat = beat - length - CYCLE_BEATS
		status.text = "Your turn in %d" % ceili(-phase_beat)
	else:
		if phase != Phase.PLAY:
			phase = Phase.PLAY
			status.text = "Echo the phrase"
			_set_controls()
		phase_beat = beat - length - CYCLE_BEATS
		_expire_cues(chart)
		# Show and sound the return to sam at the end of the phrase.
		if phase_beat >= length + 0.30:
			_finish_round()
	lane.queue_redraw()
	cycle.queue_redraw()

func _window(chart: Array, cue_index: int) -> float:
	var limit := 0.40 if gentle else 0.20
	var beat: float = chart[cue_index].x
	if cue_index > 0:
		limit = minf(limit, (beat - chart[cue_index - 1].x) * beat_seconds * 0.48)
	if cue_index + 1 < chart.size():
		limit = minf(limit, (chart[cue_index + 1].x - beat) * beat_seconds * 0.48)
	return limit

func _expire_cues(chart: Array) -> void:
	while next_cue < chart.size():
		var cue: Vector2 = chart[next_cue]
		if (phase_beat - cue.x) * beat_seconds <= _window(chart, next_cue):
			break
		if cue.y >= 0:
			judgments[next_cue] = Judgment.MISS
			last_miss_beat = cue.x
			_set_feedback("Missed %s [%s]" % [NAMES[int(cue.y)], _direction_label(int(cue.y))], RED)
		next_cue += 1

func _press_note(index: int, direction: int = -1) -> void:
	if _closed or phase == Phase.COMPLETE:
		return
	if _is_running():
		_advance(_song_time())
	if phase == Phase.LISTEN or phase == Phase.COMPLETE:
		return

	var chart: Array = PHRASES[round_index]
	if phase == Phase.COUNT_IN and -phase_beat * beat_seconds > _window(chart, 0):
		return
	var is_player_turn := phase in [Phase.COUNT_IN, Phase.PLAY]
	if direction >= 0 and is_player_turn and next_cue < chart.size():
		var upcoming_note := int(chart[next_cue].y)
		if upcoming_note >= 0 and NOTE_DIRECTIONS[upcoming_note] == direction:
			index = upcoming_note
	sounds[index].play()
	_flash(index)
	if not is_player_turn:
		if phase == Phase.IDLE:
			var instrument: String = INSTRUMENTS[NOTE_INSTRUMENTS[index]]
			_set_feedback("%s · %s [%s]\nSelect Listen to phrase when ready." % [
				instrument, NAMES[index], _direction_label(index),
			])
		return
	if next_cue >= chart.size():
		if (phase_beat - last_miss_beat) * beat_seconds <= 0.65:
			_set_feedback("Too late · the prompt passed the marker.", RED)
		return

	var cue: Vector2 = chart[next_cue]
	var error := (phase_beat - cue.x) * beat_seconds
	if error < -_window(chart, next_cue):
		if phase_beat - last_miss_beat < cue.x - phase_beat:
			_set_feedback("Too late · the prompt passed the marker.", RED)
		else:
			_set_feedback("Too early · wait for the marker.", RED)
		return

	var expected := int(cue.y)
	if expected == index:
		hits += 1
		judgments[next_cue] = Judgment.HIT
		var on_beat := 0.105 if gentle else 0.075
		if absf(error) <= on_beat:
			_set_feedback("On beat!", GREEN)
		else:
			_set_feedback("Early · matched" if error < 0 else "Late · matched", GOLD)
	else:
		judgments[next_cue] = Judgment.WRONG
		if expected < 0:
			rest_errors += 1
			_set_feedback("Rest · leave this beat silent.", RED)
		else:
			_set_feedback("Wrong key · look for %s [%s]." % [NAMES[expected], _direction_label(expected)], RED)
	next_cue += 1
	lane.queue_redraw()

func _finish_round() -> void:
	timeline.stop()
	phase = Phase.RESULT
	var note_count := _note_count(round_index)
	var passed := note_count - hits + rest_errors <= (1 if gentle else 0)
	if passed:
		best_hits[round_index] = maxi(hits, best_hits[round_index])
	status.text = "%d / %d notes matched" % [hits, note_count]
	if best_hits[round_index] >= 0:
		if round_index == PHRASES.size() - 1:
			_complete_phrases()
		else:
			primary.text = "Next phrase"
			_set_feedback("Phrase restored." if passed else "Your previous pass is saved.", GREEN)
	else:
		primary.text = "Try this phrase again"
		_set_feedback("Try again. Gentle allows one mistake." if gentle else "Try again and match every cue.")
	_set_controls()
	if phase == Phase.RESULT:
		primary.grab_focus()

func _complete_phrases() -> void:
	phase = Phase.COMPLETE
	heading.text = "In harmony"
	status.text = "All three phrases restored"
	_set_feedback("You listened, remembered, and replied.")
	primary.hide()
	_show_completion_popup()
	_set_controls()
	lane.queue_redraw()
	cycle.queue_redraw()

func _note_count(index: int) -> int:
	var count := 0
	for cue: Vector2 in PHRASES[index]:
		count += int(cue.y >= 0)
	return count

func _accuracy() -> float:
	var total := 0
	var matched := 0
	for index in PHRASES.size():
		total += _note_count(index)
		matched += maxi(0, best_hits[index])
	return float(matched) / total

func _set_feedback(message: String, color: Color = MUTED) -> void:
	feedback.text = message
	feedback.add_theme_color_override("font_color", color)

func _flash(index: int) -> void:
	var button := note_buttons[index]
	if button_flashes[index] != null:
		button_flashes[index].kill()
	button.modulate = Color("fff0ce")
	var flash := create_tween()
	button_flashes[index] = flash
	flash.tween_property(button, "modulate", Color.WHITE, 0.18)

func _draw_lane() -> void:
	var active := _is_running()
	var width := lane.size.x
	var chart: Array = PHRASES[round_index]
	lane.draw_rect(Rect2(0, 18, width, 111), Color("805b3212"))
	for y in [18.0, 129.0]:
		lane.draw_line(Vector2(0, y), Vector2(width, y), RULE)
	if active:
		var marker := Rect2(HIT_X - 40, 24, 80, 99)
		lane.draw_rect(marker, Color("84512625"))
		lane.draw_rect(marker, GOLD, false, 2.0)
		_draw_center(lane, "HIT HERE", HIT_X, 151, 19, GOLD)
		var first_tick := maxi(0, floori(phase_beat * 2.0) - 1)
		var end_tick: int = PHRASE_LENGTHS[round_index] * 2
		for tick in range(first_tick, end_tick + 1):
			var x := HIT_X + (tick * 0.5 - phase_beat) * BEAT_SPACING
			if x < 0 or x > width:
				continue
			var top := 116.0 if tick % 2 == 0 else 122.0
			if tick % (CYCLE_BEATS * 2) == 0:
				lane.draw_line(Vector2(x, 19), Vector2(x, 128), Color("84512663"), 2)
			else:
				lane.draw_line(Vector2(x, top), Vector2(x, 128), RULE)
		for index in chart.size():
			var cue: Vector2 = chart[index]
			var x := HIT_X + (cue.x - phase_beat) * BEAT_SPACING
			if x >= 35.0 and x <= width - 35.0:
				_draw_cue(cue, x, judgments[index])
	else:
		var spacing := width / mini(chart.size(), 4)
		for index in mini(chart.size(), 4):
			var judgment := Judgment.PENDING if phase == Phase.IDLE else judgments[index]
			_draw_cue(chart[index], spacing * (index + 0.5), judgment)

func _draw_cue(cue: Vector2, x: float, judgment: Judgment) -> void:
	var note := int(cue.y)
	var ink: Color = INSTRUMENT_COLORS[NOTE_INSTRUMENTS[note]] if note >= 0 else MUTED
	var bounds := Rect2(x - 33, 34, 66, 75)
	var fill := Color("ebc08e")
	if judgment == Judgment.HIT:
		ink = GREEN
		fill = Color("d6c89b")
	elif judgment in [Judgment.WRONG, Judgment.MISS]:
		ink = RED
		fill = Color("e8ad88")
	lane.draw_rect(bounds, fill)
	lane.draw_rect(bounds, ink, false, 2.0)
	if note >= 0:
		_draw_arrow(Vector2(x, 58), NOTE_DIRECTIONS[note], ink)
	else:
		_draw_center(lane, "–", x, 70, 35, ink)
	_draw_center(lane, NAMES[note] if note >= 0 else "Rest", x, 96, 20, ink)

func _draw_arrow(center: Vector2, direction: int, ink: Color) -> void:
	var points := PackedVector2Array([
		Vector2(0, -16), Vector2(15, -1), Vector2(6, -1), Vector2(6, 13),
		Vector2(-6, 13), Vector2(-6, -1), Vector2(-15, -1),
	])
	var rotation := -direction * PI / 2.0
	for index in points.size():
		points[index] = center + points[index].rotated(rotation)
	lane.draw_colored_polygon(points, ink)

func _direction_label(note: int) -> String:
	var direction: int = NOTE_DIRECTIONS[note]
	return "%s / %s" % [KEY_NAMES[direction], DIRECTION_NAMES[direction]]

func _draw_cycle() -> void:
	var beat := -1
	if _is_running() and (phase != Phase.LISTEN or phase_beat >= 0):
		beat = posmod(floori(phase_beat), CYCLE_BEATS)
	for index in CYCLE_BEATS:
		var x := cycle.size.x * (index + 0.5) / CYCLE_BEATS
		var ink := GOLD if index == 0 else MUTED
		var ring := Rect2(x - 48, 4, 96, 39)
		if index == beat:
			cycle.draw_rect(ring, ink)
			ink = Color("ffe4b4")
		else:
			cycle.draw_rect(ring, RULE, false, 1.0)
		var caption := "1 · SAM" if index == 0 else str(index + 1)
		_draw_center(cycle, caption, x, 31, 22, ink)

func _draw_center(target: Control, value: String, x: float, baseline: float, font_size: int, color: Color) -> void:
	var width := PIXEL_FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	target.draw_string(PIXEL_FONT, Vector2(x - width * 0.5, baseline), value,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _input(event: InputEvent) -> void:
	if _closed or phase == Phase.COMPLETE or not is_visible_in_tree():
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if OS.is_debug_build() and (event.keycode == KEY_F2 or event.physical_keycode == KEY_F2):
		get_viewport().set_input_as_handled()
		timeline.stop()
		for player in sounds:
			player.stop()
		for index in PHRASES.size():
			best_hits[index] = _note_count(index)
		round_index = PHRASES.size() - 1
		_show_phrase()
		judgments.resize(PHRASES[round_index].size())
		judgments.fill(Judgment.HIT)
		_complete_phrases()
		return

	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	var direction := WASD_KEYS.find(key)
	if direction < 0:
		direction = ARROW_KEYS.find(key)
	if direction >= 0:
		# Handle arrows before the focused button can consume them for navigation.
		get_viewport().set_input_as_handled()
		_press_note(PREVIEW_NOTES[direction], direction)

func _unhandled_key_input(event: InputEvent) -> void:
	if _closed or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	match key:
		KEY_ESCAPE:
			_leave()
		KEY_R:
			_listen()
		_:
			return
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
	result_body = Label.new()
	result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_body.add_theme_font_override("font", PIXEL_FONT)
	result_body.add_theme_font_size_override("font_size", 27)
	result_body.add_theme_color_override("font_color", MUTED)
	box.add_child(result_body)
	continue_button = Button.new()
	continue_button.name = "ContinueButton"
	continue_button.text = "Continue"
	continue_button.custom_minimum_size = Vector2(160,44)
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	continue_button.add_theme_font_override("font", PIXEL_FONT)
	continue_button.add_theme_font_size_override("font_size", 27)
	continue_button.add_theme_color_override("font_color", INK)
	continue_button.add_theme_stylebox_override("normal", _style(Color("d2ad82"), Color("a5815c"), 2))
	continue_button.add_theme_stylebox_override("hover", _style(Color("ecd1a7"), Color("8c4937"), 2))
	continue_button.add_theme_stylebox_override("pressed", _style(Color("b7956f"), Color("71552e"), 2))
	continue_button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, INK, 2))
	continue_button.pressed.connect(_continue_trial)
	box.add_child(continue_button)

func _show_completion_popup() -> void:
	result_body.text = "All three phrases are complete.\n%d%% of notes matched." % roundi(_accuracy() * 100.0)
	result_shade.show()
	result_panel.show()
	continue_button.grab_focus()

func _continue_trial() -> void:
	if phase != Phase.COMPLETE or _closed:
		return
	_leave(true)

func _leave(commit_completion: bool = false) -> void:
	if _closed:
		return
	_closed = true
	phase = Phase.IDLE
	for player in sounds: player.stop()
	timeline.stop()
	var opening := get_node_or_null("BookOpening")
	if opening != null:
		opening.finish()
	var closing := CLOSING.new()
	add_child(closing)
	await closing.finished
	var standalone := exit_requested.get_connections().is_empty()
	if commit_completion:
		completed.emit(_accuracy())
	exit_requested.emit()
	if standalone:
		get_tree().change_scene_to_file("res://scenes/menu/MainMenu.tscn")

func _style(fill: Color, border: Color, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.content_margin_left = 5
	style.content_margin_right = 5
	return style
