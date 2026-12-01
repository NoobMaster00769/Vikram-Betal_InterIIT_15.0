extends Control

signal completed
signal exit_requested

enum Phase { READY, COUNTDOWN, PLAY, COMPLETE, CLOSED }
enum Judgment { PENDING, PERFECT, GOOD, MISS }

const CHART = preload("res://data/nachiketa_rhythm_chart.json")
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE_FONT = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const OPENING = preload("res://scripts/minigames/book_opening.gd")
const CLOSING = preload("res://scripts/minigames/book_closing.gd")
const PRACTICE_KEYS := [KEY_A, KEY_S, KEY_G, KEY_J, KEY_K, KEY_L, KEY_H, KEY_D, KEY_F]
const PRACTICE_NOTES := ["sa", "re", "ga", "pa", "dhin", "na", "ma", "dha", "ni"]
const INSTRUMENT_PAGES := ["Bansuri", "Sitar", "Tabla"]
const LANES := ["up", "left", "down", "right"]
const LETTERS := ["W", "A", "S", "D"]
const LETTER_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D]
const SYMBOLS := ["quarter", "eighth", "half", "beamed"]
const COLORS := [Color("80552c"), Color("385b4b"), Color("893f4b"), Color("475578")]
const INK := Color("302735")
const RULE := Color("a5815c")
const MUTED := Color("655143")
const GOLD := Color("845126")
const GREEN := Color("385b4b")
const RED := Color("913d32")
const PERFECT_WINDOW := 0.075
const HIT_WINDOW := 0.23
const COUNT_IN_BEATS := 2
const MIX_RATE := 24000
const SCREEN := Vector2(1920, 1080)
const TRACK := Rect2(0, 0, 560, 309)
const COLUMN := 140.0
const HIT_Y := 247.0
const NOTE_SPEED := 195.0

var show_level_behind := false
var phase := Phase.READY
var notes: Array[Dictionary] = []
var lane_notes: Array[Array] = [[], [], [], []]
var judgments: Array[int] = []
var track_cursor := 0
var beat_seconds := 0.0
var lead_in := 0.0
var elapsed := 0.0
var output_latency := 0.0
var correct := 0
var sequence_completed := false
var reduced_motion := false
var flash_left := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var flash_color := [GOLD, GOLD, GOLD, GOLD]
var flash_text := ["", "", "", ""]
@onready var canvas: Control = $BookCanvas
@onready var lane_canvas: Control = $BookCanvas/LeftPage/PromptLane
@onready var timeline: AudioStreamPlayer = $Audio/Timeline
@onready var status: Label = $BookCanvas/LeftPage/Status
@onready var feedback: Label = $BookCanvas/LeftPage/Feedback
@onready var primary: Button = $BookCanvas/LeftPage/StartButton
@onready var continue_button: Button = $BookCanvas/LeftPage/ContinueButton
@onready var leave_button: Button = $BookCanvas/LeftPage/CloseButton
@onready var correct_bar: ProgressBar = $BookCanvas/CorrectBar
@onready var correct_count: Label = $BookCanvas/CorrectCount
var hit_audio: Dictionary = {}
var miss_audio := AudioStreamPlayer.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var preferences := get_node_or_null("/root/Preferences")
	reduced_motion = preferences != null and bool(preferences.values.get("reduced_motion", false))
	_load_chart()
	_build_ui()
	_build_audio()
	resized.connect(_fit)
	_fit()
	if notes.is_empty():
		status.text = "No playable notes in the chart."
		primary.disabled = true
		return
	_reset_attempt()
	status.text = "Press the matching key at the gold line."
	primary.grab_focus()
	var opening := OPENING.new()
	opening.show_level_behind = show_level_behind
	add_child(opening)

func _load_chart() -> void:
	if not CHART.data is Dictionary or not CHART.data.get("notes") is Array:
		return
	var pattern: Dictionary = CHART.data
	var bpm: Variant = pattern.get("bpm")
	if not (bpm is int or bpm is float) or float(bpm) <= 0.0 or not is_finite(float(bpm)):
		return
	beat_seconds = 60.0 / float(bpm)
	lead_in = COUNT_IN_BEATS * beat_seconds
	for cue in pattern.notes:
		if not cue is Dictionary:
			continue
		var beat: Variant = cue.get("beat")
		var direction := LANES.find(cue.get("lane"))
		var symbol: Variant = cue.get("symbol")
		if not (beat is int or beat is float) or not is_finite(float(beat)) or float(beat) < 0.0:
			continue
		if direction < 0 or symbol not in SYMBOLS:
			continue
		notes.append({"time": float(beat) * beat_seconds, "lane": direction, "symbol": symbol, "sound": cue.get("sound", "sa")})
	notes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time)
	for index in notes.size():
		lane_notes[notes[index].lane].append(index)

func _reset_attempt() -> void:
	correct = 0
	track_cursor = 0
	elapsed = -lead_in
	judgments.resize(notes.size())
	judgments.fill(Judgment.PENDING)
	flash_left.fill(0.0)
	_update_progress()

func _start_round() -> void:
	if notes.is_empty():
		return
	_stop_audio()
	_reset_attempt()
	phase = Phase.COUNTDOWN
	primary.hide()
	continue_button.hide()
	output_latency = AudioServer.get_output_latency()
	timeline.stream = _build_backing()
	timeline.play()
	_advance(-lead_in)

func _clock() -> float:
	return maxf(elapsed, timeline.get_playback_position() + AudioServer.get_time_since_last_mix() - output_latency - lead_in)

func _process(delta: float) -> void:
	var redraw := false
	for lane in LANES.size():
		if flash_left[lane] > 0.0:
			flash_left[lane] = maxf(0.0, flash_left[lane] - delta)
			redraw = true
	if phase in [Phase.COUNTDOWN, Phase.PLAY]:
		_advance(_clock())
	elif redraw:
		lane_canvas.queue_redraw()

func _advance(time: float) -> void:
	elapsed = maxf(elapsed, time)
	if elapsed < 0.0:
		status.text = "Get ready    %d" % maxi(1, ceili(-elapsed / beat_seconds))
	elif phase == Phase.COUNTDOWN:
		phase = Phase.PLAY
		status.text = "Stay on the beat"
	while track_cursor < notes.size() and elapsed - notes[track_cursor].time > HIT_WINDOW:
		if judgments[track_cursor] == Judgment.PENDING:
			judgments[track_cursor] = Judgment.MISS
			_feedback(notes[track_cursor].lane, "Miss", RED)
		track_cursor += 1
	if track_cursor == notes.size() and elapsed >= float(notes.back().time) + 0.55:
		_complete()
	lane_canvas.queue_redraw()

func _press_lane(lane: int) -> void:
	if phase not in [Phase.COUNTDOWN, Phase.PLAY]:
		return
	_advance(_clock())
	if phase not in [Phase.COUNTDOWN, Phase.PLAY]:
		return
	_judge(lane)

func _judge(lane: int) -> void:
	var closest := -1
	var best_delta := INF
	for index: int in lane_notes[lane]:
		if judgments[index] != Judgment.PENDING:
			continue
		var delta := absf(elapsed - notes[index].time)
		if delta <= HIT_WINDOW and delta < best_delta:
			closest = index
			best_delta = delta
	if closest < 0:
		_feedback(lane, "Off beat", RED)
		return
	var on_beat := best_delta <= PERFECT_WINDOW
	judgments[closest] = Judgment.PERFECT if on_beat else Judgment.GOOD
	correct += 1
	_update_progress()
	var audio: AudioStreamPlayer = hit_audio.get(notes[closest].sound, hit_audio["sa"])
	audio.play()
	_feedback(lane, "Perfect" if on_beat else "Good", GREEN)

func _feedback(lane: int, message: String, tint: Color) -> void:
	flash_left[lane] = 0.56
	flash_text[lane] = message
	flash_color[lane] = tint
	if tint == RED and not miss_audio.playing:
		miss_audio.play()
	lane_canvas.queue_redraw()

func _update_progress() -> void:
	correct_count.text = "Correct notes   %d / %d" % [correct, notes.size()]
	correct_bar.max_value = maxi(1, notes.size())
	correct_bar.value = correct

func _complete() -> void:
	_stop_audio()
	phase = Phase.COMPLETE
	sequence_completed = true
	status.text = "Melody complete"
	primary.text = "Replay"
	primary.show()
	continue_button.show()
	continue_button.grab_focus()

func _debug_complete() -> void:
	correct = notes.size()
	_update_progress()
	_complete()

func _leave() -> void:
	if phase == Phase.CLOSED:
		return
	phase = Phase.CLOSED
	_stop_audio()
	var opening := get_node_or_null("BookOpening")
	if opening != null:
		opening.finish()
	var closing := CLOSING.new()
	closing.show_level_behind = show_level_behind
	add_child(closing)
	await closing.finished
	var standalone := exit_requested.get_connections().is_empty()
	if sequence_completed:
		completed.emit()
	exit_requested.emit()
	if standalone:
		get_tree().change_scene_to_file("res://scenes/menu/MainMenu.tscn")

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or phase == Phase.CLOSED:
		return
	var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == KEY_ESCAPE:
		_leave()
	elif key == KEY_F2 and OS.is_debug_build() and not notes.is_empty() and phase != Phase.COMPLETE:
		_debug_complete()
	elif key == KEY_R and not notes.is_empty():
		_start_round()
	elif phase in [Phase.COUNTDOWN, Phase.PLAY]:
		var lane := LETTER_KEYS.find(key)
		if lane < 0:
			return
		_press_lane(lane)
	elif phase in [Phase.READY, Phase.COMPLETE] and key in PRACTICE_KEYS:
		_play_instrument(PRACTICE_NOTES[PRACTICE_KEYS.find(key)])
	else:
		return
	get_viewport().set_input_as_handled()

func _build_audio() -> void:
	timeline.finished.connect(func():
		if phase in [Phase.COUNTDOWN, Phase.PLAY]:
			_advance(timeline.stream.get_length() - lead_in)
	)
	for audio in $Audio.get_children():
		if audio != timeline:
			hit_audio[String(audio.name).to_lower()] = audio
	miss_audio.stream = preload("res://assets/minigames/echoes/audio/tick.wav")
	miss_audio.pitch_scale = 0.55
	miss_audio.volume_db = -13
	add_child(miss_audio)

func _stop_audio() -> void:
	timeline.stop()
	miss_audio.stop()
	for audio: AudioStreamPlayer in hit_audio.values():
		audio.stop()

func _build_backing() -> AudioStreamWAV:
	var duration := lead_in + float(notes.back().time) + 0.85
	var samples := PackedFloat32Array()
	samples.resize(ceili(duration * MIX_RATE))
	var cycle := ["dhin", "na", "te", "na"]
	for pulse in range(floori(duration / beat_seconds) + 1):
		var beat := pulse - COUNT_IN_BEATS
		var accent := posmod(beat, cycle.size()) == 0
		var sound: AudioStreamWAV = hit_audio[cycle[posmod(beat, cycle.size())]].stream
		var start := roundi(pulse * beat_seconds * MIX_RATE)
		var gain := 0.51 if accent else 0.29
		var pcm := sound.data
		var count := mini(pcm.size() >> 1, samples.size() - start)
		for index in count:
			samples[start + index] += pcm.decode_s16(index * 2) * gain
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for index in samples.size():
		data.encode_s16(index * 2, roundi(clampf(samples[index], -32767, 32767)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = data
	return stream

func _fit() -> void:
	var fit := minf(size.x / SCREEN.x, size.y / SCREEN.y)
	canvas.scale = Vector2.ONE * fit
	canvas.position = (size - SCREEN * fit) * 0.5

func _build_ui() -> void:
	if show_level_behind:
		$BookCanvas/Backdrop.color = OPENING.LEVEL_TINT
	lane_canvas.size = TRACK.size
	lane_canvas.clip_contents = true
	lane_canvas.draw.connect(_draw_tracks)
	feedback.hide()
	primary.position.y = 615
	continue_button.position.y = 683
	primary.pressed.connect(_start_round)
	continue_button.pressed.connect(_leave)
	continue_button.hide()
	leave_button.pressed.connect(_leave)
	for instrument in INSTRUMENT_PAGES:
		for child in $BookCanvas/RightPage.get_node(instrument).find_children("*", "Button", true, false):
			if child is Button:
				child.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
				child.pressed.connect(_play_instrument.bind(String(child.name).trim_suffix("Button").to_lower()))

func _show_help(show_help: bool) -> void:
	$BookCanvas/RightPage.visible = not show_help
	$BookCanvas/HowToPlay.visible = show_help

func _play_instrument(sound: String) -> void:
	if phase in [Phase.READY, Phase.COMPLETE]:
		hit_audio[sound].play()

func _draw_tracks() -> void:
	lane_canvas.draw_rect(TRACK, Color("bf936e"))
	for index in LANES.size():
		var left := TRACK.position.x + COLUMN * index
		var center := left + COLUMN / 2
		var flare := flash_left[index] / 0.56
		var tint: Color = flash_color[index]
		lane_canvas.draw_rect(Rect2(left + 2, TRACK.position.y + 3, COLUMN - 4, TRACK.size.y - 6), Color("dab386") if index % 2 == 0 else Color("d3a97b"))
		if not reduced_motion and flare > 0.0:
			lane_canvas.draw_rect(Rect2(left + 2, HIT_Y - 130, COLUMN - 4, 158), Color(tint, flare * 0.22))
		if phase in [Phase.COUNTDOWN, Phase.PLAY]:
			_draw_beats(left)
		_center_text(LANES[index].capitalize(), Vector2(center, 29), 25, INK)
		var receptor := Rect2(center - 39, HIT_Y - 18, 78, 36)
		lane_canvas.draw_rect(receptor, Color("f0c99b").lerp(tint, flare * 0.42))
		lane_canvas.draw_rect(receptor, RULE.lerp(tint, flare), false, 3)
		lane_canvas.draw_line(Vector2(left + 9, HIT_Y), Vector2(receptor.position.x, HIT_Y), GOLD, 3)
		lane_canvas.draw_line(Vector2(receptor.end.x, HIT_Y), Vector2(left + COLUMN - 9, HIT_Y), GOLD, 3)
		_center_text(LETTERS[index], Vector2(center, HIT_Y - 24), 24, INK)
		if flare > 0.0:
			var rise := 0.0 if reduced_motion else 26.0 * (1.0 - flare)
			_center_text(flash_text[index], Vector2(center, 295 - rise * 0.2), 23, Color(tint, minf(1.0, flare * 2.5)))
	if phase in [Phase.COUNTDOWN, Phase.PLAY]:
		_draw_notes()
	lane_canvas.draw_rect(TRACK, Color("98664c"), false, 2)

func _draw_beats(left: float) -> void:
	var beat := floori(elapsed / beat_seconds)
	for offset in range(4):
		var y := HIT_Y - ((beat + offset) * beat_seconds - elapsed) * NOTE_SPEED
		if y >= 49 and y <= HIT_Y:
			lane_canvas.draw_line(Vector2(left + 6, y), Vector2(left + COLUMN - 6, y), Color(0.82, 0.63, 0.46, 0.19), 1)

func _draw_notes() -> void:
	for index in range(track_cursor, notes.size()):
		var note := notes[index]
		var y := HIT_Y - (float(note.time) - elapsed) * NOTE_SPEED
		if y < 61:
			break
		if judgments[index] != Judgment.PENDING or y > HIT_Y + 31:
			continue
		var x := TRACK.position.x + COLUMN * (int(note.lane) + 0.5)
		_draw_glyph(Vector2(x, y), note.symbol, COLORS[note.lane])

func _draw_glyph(at: Vector2, symbol: String, tint: Color) -> void:
	lane_canvas.draw_set_transform(at, 0.0, Vector2.ONE * 0.64)
	var head := Vector2(-7, 0)
	lane_canvas.draw_circle(head, 12, tint, true, -1.0, true)
	if symbol == "half":
		lane_canvas.draw_circle(head, 6, Color("dab386"), true, -1.0, true)
	lane_canvas.draw_line(head + Vector2(10, 0), head + Vector2(10, -36), tint, 4, true)
	if symbol == "eighth":
		lane_canvas.draw_polyline(PackedVector2Array([head + Vector2(10, -36), head + Vector2(22, -26), head + Vector2(23, -17)]), tint, 4, true)
	elif symbol == "beamed":
		lane_canvas.draw_circle(head + Vector2(24, -4), 9, tint, true, -1.0, true)
		lane_canvas.draw_line(head + Vector2(31, -4), head + Vector2(31, -39), tint, 4, true)
		lane_canvas.draw_line(head + Vector2(10, -36), head + Vector2(31, -39), tint, 5, true)

	lane_canvas.draw_set_transform(Vector2.ZERO)

func _center_text(value: String, at: Vector2, font_size: int, tint: Color) -> void:
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	lane_canvas.draw_string(FONT, at - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
