extends Control

signal completed
signal exit_requested

enum Phase { READY, COUNTDOWN, PLAY, COMPLETE, CLOSED }
enum Judgment { PENDING, PERFECT, GOOD, MISS }

const CHART = preload("res://data/nachiketa_rhythm_chart.json")
const SONG_MIXES = [
	preload("res://assets/minigames/echoes/audio/raga/stage_1_mix.tres"),
	preload("res://assets/minigames/echoes/audio/raga/stage_2_mix.tres"),
	preload("res://assets/minigames/echoes/audio/raga/stage_3_mix.tres"),
]
const SONG_HITS = [
	preload("res://assets/minigames/echoes/audio/raga/stage_1_hits.tres"),
	preload("res://assets/minigames/echoes/audio/raga/stage_2_hits.tres"),
	preload("res://assets/minigames/echoes/audio/raga/stage_3_hits.tres"),
]
const HIT_CLIP_BYTES := 37440
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE_FONT = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const OPENING = preload("res://scripts/minigames/book_opening.gd")
const CLOSING = preload("res://scripts/minigames/book_closing.gd")
const PAGE_FLIP_PATH := "res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/Book Page Flip/Style 1/"
const INSTRUMENT_PAGES := ["Bansuri", "Sitar", "Tabla"]
const LETTERS := ["W", "A", "S", "D"]
const LETTER_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D]
const LANE_SOUNDS := [["sa", "re", "dha", "ni"], ["ga", "ma", "pa"], ["tabla_low", "tabla_high"], ["drone_sa", "drone_pa"]]
const LANE_ART := ["Bansuri", "Sitar", "Tabla", "Tanpura"]
const INK := Color("302735")
const RULE := Color("a5815c")
const MUTED := Color("655143")
const GOLD := Color("845126")
const GREEN := Color("385b4b")
const RED := Color("913d32")
const PERFECT_WINDOW := 0.080
const HIT_WINDOW := 0.23
const COUNT_IN_BEATS := 3
const NEXT_STAGE_DELAY := 4.0
const MIX_RATE := 24000
const SCREEN := Vector2(1920, 1080)
const TRACK := Rect2(0, 0, 560, 405)
const COLUMN := 140.0
const HIT_Y := 350.0
const NOTE_ENTRY_Y := 18.0
const PRESS_TIME := 0.12

var show_level_behind := false
var phase := Phase.READY
var stage := 0
var showing_stage_transition := false
var required_hits := 0
var note_speed := 0.0
var notes: Array[Dictionary] = []
var lane_notes: Array[Array] = [[], [], [], []]
var judgments: Array[int] = []
var track_cursor := 0
var beat_seconds := 0.0
var lead_in := 0.0
var note_approach := 0.0
var sequence_duration := 0.0
var elapsed := 0.0
var output_latency := 0.0
var correct := 0
var stage_passed := false
var sequence_passed := false
var success_prompt: Control
var continue_button: Button
var reduced_motion := false
const HIT_FLASH_TIME := 0.46
const MISS_FADE_TIME := 0.34

var flash_left := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var flash_color := [GOLD, GOLD, GOLD, GOLD]
var flash_text := ["", "", "", ""]
var press_left := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var lane_art: Array[Texture2D] = []
var pending_hits: Array[int] = []
@onready var guide: VBoxContainer = $BookCanvas/HowToPlay
@onready var pulse: Control = $BookCanvas/HowToPlay/Pulse
@onready var guide_heading: Label = $BookCanvas/HowToPlay/Heading
@onready var guide_cue: Label = $BookCanvas/HowToPlay/Cue
@onready var closing_note: Label = $BookCanvas/HowToPlay/ClosingNote
@onready var canvas: Control = $BookCanvas
@onready var lane_canvas: Control = $BookCanvas/LeftPage/PromptLane
@onready var timeline: AudioStreamPlayer = $Audio/Timeline
@onready var lead: AudioStreamPlayer = $Audio/Lead
@onready var status: Label = $BookCanvas/LeftPage/Status
@onready var feedback: Label = $BookCanvas/LeftPage/Feedback
@onready var primary: Button = $BookCanvas/LeftPage/StartButton
var hit_audio: Dictionary = {}
var paper_audio := AudioStreamPlayer.new()
var page_flip: TextureRect
var page_turn: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pausable_minigame")
	var preferences := get_node_or_null("/root/Preferences")
	reduced_motion = preferences != null and bool(preferences.values.get("reduced_motion", false))
	_build_audio()
	_load_chart(0)
	_build_ui()
	resized.connect(_fit)
	_fit()
	if notes.is_empty():
		status.text = "No playable notes in the chart."
		primary.disabled = true
		return
	_reset_attempt()
	primary.grab_focus()
	var opening := OPENING.new()
	opening.show_level_behind = show_level_behind
	add_child(opening)

func _load_chart(stage_index: int) -> void:
	stage = stage_index
	var pattern: Dictionary = CHART.data.stages[stage]
	status.text = "Stage %d" % (stage + 1)
	required_hits = int(pattern.target)
	note_speed = float(pattern.speed)
	beat_seconds = 60.0 / float(pattern.bpm)
	lead_in = NEXT_STAGE_DELAY if stage > 0 else COUNT_IN_BEATS * beat_seconds
	note_approach = (HIT_Y - NOTE_ENTRY_Y) / note_speed
	sequence_duration = note_approach + float(pattern.beats) * beat_seconds
	notes.clear()
	for lane in lane_notes:
		lane.clear()
	var hit_pcm: PackedByteArray = SONG_HITS[stage].data
	for cue_index in pattern.notes.size():
		var cue: Array = pattern.notes[cue_index]
		var lane := LETTERS.find(cue[1])
		var sound: String = cue[2]
		var time := note_approach + float(cue[0]) * beat_seconds
		if lane < 0 or sound not in LANE_SOUNDS[lane] or time < note_approach or time + HIT_WINDOW >= sequence_duration:
			continue
		var start: int = cue_index * HIT_CLIP_BYTES
		var voice := _pcm_stream(hit_pcm.slice(start, start + HIT_CLIP_BYTES))
		notes.append({"time": time, "lane": lane, "sound": sound, "voice": voice})
	notes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time)
	for index in notes.size():
		var note := notes[index]
		var next_time: float = notes[index + 1].time if index + 1 < notes.size() else sequence_duration
		var interval := next_time - float(note.time)
		note.beats = interval / beat_seconds
		lane_notes[note.lane].append(index)

func _reset_attempt() -> void:
	correct = 0
	stage_passed = false
	sequence_passed = false
	track_cursor = 0
	elapsed = -lead_in
	judgments.resize(notes.size())
	judgments.fill(Judgment.PENDING)
	flash_left.fill(0.0)
	press_left.fill(0.0)

func _start_round(from_clear: bool = false) -> void:
	if notes.is_empty():
		return
	success_prompt.hide()
	_stop_audio()
	_reset_attempt()
	showing_stage_transition = from_clear
	phase = Phase.COUNTDOWN
	_update_guide()
	primary.hide()
	timeline.stream = SONG_MIXES[stage]
	output_latency = AudioServer.get_output_latency()
	timeline.play()
	_advance(-lead_in)

func _clock() -> float:
	return maxf(elapsed, timeline.get_playback_position() + AudioServer.get_time_since_last_mix() - output_latency - lead_in)

func _process(delta: float) -> void:
	var redraw := false
	for lane in LETTERS.size():
		if press_left[lane] > 0.0:
			press_left[lane] = maxf(0.0, press_left[lane] - delta)
			redraw = true
		if flash_left[lane] > 0.0:
			flash_left[lane] = maxf(0.0, flash_left[lane] - delta)
			redraw = true
	if phase in [Phase.COUNTDOWN, Phase.PLAY]:
		_advance(_clock())
	elif redraw:
		lane_canvas.queue_redraw()

func _advance(time: float) -> void:
	elapsed = maxf(elapsed, time)
	if elapsed >= 0.0 and phase == Phase.COUNTDOWN:
		phase = Phase.PLAY
		showing_stage_transition = false
		_update_guide()
	_play_due_hits()
	while track_cursor < notes.size() and elapsed - notes[track_cursor].time > HIT_WINDOW:
		if judgments[track_cursor] == Judgment.PENDING:
			judgments[track_cursor] = Judgment.MISS
		track_cursor += 1
	if track_cursor == notes.size() and elapsed >= sequence_duration:
		_complete()
	lane_canvas.queue_redraw()
	pulse.queue_redraw()

func _press_lane(lane: int) -> void:
	if phase != Phase.PLAY:
		return
	_advance(_clock())
	if phase != Phase.PLAY:
		return
	press_left[lane] = PRESS_TIME
	lane_canvas.queue_redraw()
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
		return
	var on_beat := best_delta <= PERFECT_WINDOW
	judgments[closest] = Judgment.PERFECT if on_beat else Judgment.GOOD
	correct += 1
	pending_hits.append(closest)
	_play_due_hits()
	_feedback(lane, "Perfect!" if on_beat else "Good", GREEN, HIT_FLASH_TIME)

# Early keypresses arm the cue. Late keypresses join its remaining tail
# instead of replaying an attack behind the original recording.
func _play_due_hits() -> void:
	var mix_time := elapsed + output_latency
	for queue_index in range(pending_hits.size() - 1, -1, -1):
		var note := notes[pending_hits[queue_index]]
		var offset := mix_time - float(note.time)
		if offset < 0.0:
			continue
		pending_hits.remove_at(queue_index)
		if not lead.playing:
			lead.play()
		var voices := lead.get_stream_playback() as AudioStreamPlaybackPolyphonic
		voices.play_stream(note.voice, offset)

func _feedback(lane: int, message: String, tint: Color, duration: float) -> void:
	flash_left[lane] = duration
	flash_text[lane] = message
	flash_color[lane] = tint
	lane_canvas.queue_redraw()

func _complete() -> void:
	_stop_audio()
	phase = Phase.COMPLETE
	stage_passed = correct >= required_hits
	sequence_passed = stage_passed and stage == CHART.data.stages.size() - 1
	_show_help(true)
	if stage_passed and not sequence_passed:
		_load_chart(stage + 1)
		_start_round(true)
		return
	_update_guide()
	if sequence_passed:
		primary.hide()
		success_prompt.show()
		continue_button.grab_focus()
	else:
		primary.text = "Retry"
		primary.show()
		primary.grab_focus()

func _on_primary_pressed() -> void:
	if phase in [Phase.READY, Phase.COMPLETE] and not sequence_passed:
		_start_round()

func _debug_complete() -> void:
	_load_chart(CHART.data.stages.size() - 1)
	_reset_attempt()
	correct = notes.size()
	judgments.fill(Judgment.PERFECT)
	_complete()

func _leave() -> void:
	if phase == Phase.CLOSED:
		return
	phase = Phase.CLOSED
	_cancel_page_turn()
	success_prompt.hide()
	_stop_audio()
	var opening := get_node_or_null("BookOpening")
	if opening != null:
		opening.finish()
	paper_audio.play()
	var closing := CLOSING.new()
	closing.show_level_behind = show_level_behind
	add_child(closing)
	await closing.finished
	var standalone := exit_requested.get_connections().is_empty()
	if sequence_passed:
		completed.emit()
	exit_requested.emit()
	if standalone:
		get_tree().change_scene_to_file("res://scenes/menu/MainMenu.tscn")

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or phase == Phase.CLOSED:
		return
	var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == KEY_F2 and OS.is_debug_build() and not notes.is_empty() and not sequence_passed:
		_debug_complete()
	elif key == KEY_R and not notes.is_empty() and not sequence_passed and not showing_stage_transition:
		_start_round()
	elif phase == Phase.PLAY:
		var lane := LETTER_KEYS.find(key)
		if lane < 0:
			return
		_press_lane(lane)
	else:
		return
	get_viewport().set_input_as_handled()

func _build_audio() -> void:
	paper_audio.stream = _synthesize_paper()
	paper_audio.volume_db = -12
	add_child(paper_audio)
	paper_audio.play()
	timeline.finished.connect(func():
		if phase in [Phase.COUNTDOWN, Phase.PLAY]:
			_advance(timeline.stream.get_length() - lead_in)
	)
	for audio in $Audio.get_children():
		if audio != timeline and audio != lead:
			hit_audio[String(audio.name).to_lower()] = audio
	lead.stream = AudioStreamPolyphonic.new()

func _stop_audio() -> void:
	timeline.stop()
	lead.stop()
	pending_hits.clear()
	for audio: AudioStreamPlayer in hit_audio.values():
		audio.stop()

func _synthesize_paper() -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(roundi(MIX_RATE * 0.28) * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 81
	var previous := 0.0
	for index in data.size() >> 1:
		var time := float(index) / MIX_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var envelope := sin(PI * time / 0.28) * (0.65 + 0.35 * sin(TAU * 17.0 * time))
		data.encode_s16(index * 2, roundi(10500.0 * envelope * (0.55 * noise + 0.45 * previous)))
		previous = noise
	return _pcm_stream(data)

func _pcm_stream(data: PackedByteArray) -> AudioStreamWAV:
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
	lane_canvas.size = Vector2(TRACK.size.x, TRACK.end.y + 55.0)
	lane_canvas.clip_contents = true
	lane_canvas.draw.connect(_draw_tracks)
	for instrument in LANE_ART:
		var artwork: TextureRect = guide.get_node(instrument + "/Artwork")
		lane_art.append(artwork.texture)
	feedback.hide()
	pulse.draw.connect(_draw_pulse)
	_update_guide()
	_show_help(true)
	primary.pressed.connect(_on_primary_pressed)
	_build_success_prompt()
	for instrument in INSTRUMENT_PAGES:
		for child in $BookCanvas/RightPage.get_node(instrument).find_children("*", "Button", true, false):
			if child is Button:
				child.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
				child.pressed.connect(_play_instrument.bind(String(child.name).trim_suffix("Button").to_lower()))

func _build_success_prompt() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.055, 0.07, 0.10, 0.36)
	shade.size = SCREEN
	shade.z_index = 20
	canvas.add_child(shade)
	success_prompt = shade
	var panel := PanelContainer.new()
	panel.position = Vector2(620, 400)
	panel.custom_minimum_size = Vector2(680, 280)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f0c99b")
	paper.border_color = Color("8f6242")
	paper.set_border_width_all(3)
	paper.set_corner_radius_all(10)
	paper.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", paper)
	shade.add_child(panel)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	var title := Label.new()
	title.text = "The Melody Is Restored"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", INK)
	column.add_child(title)
	var body := Label.new()
	body.text = "All three stages are complete.\nThe way onward is revealed."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_override("font", FONT)
	body.add_theme_font_size_override("font_size", 25)
	body.add_theme_color_override("font_color", MUTED)
	column.add_child(body)
	continue_button = Button.new()
	continue_button.name = "Continue"
	continue_button.text = "Continue"
	continue_button.custom_minimum_size = Vector2(220, 48)
	continue_button.add_theme_font_override("font", FONT)
	continue_button.add_theme_font_size_override("font_size", 27)
	continue_button.add_theme_color_override("font_color", INK)
	var styles := {
		"normal": [Color("d2ad82"), Color("a5815c")],
		"hover": [Color("ecd1a7"), Color("8c4937")],
		"pressed": [Color("b7956f"), Color("71552e")],
		"focus": [Color.TRANSPARENT, INK],
	}
	for state in styles:
		var style := StyleBoxFlat.new()
		style.bg_color = styles[state][0]
		style.border_color = styles[state][1]
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		style.set_content_margin_all(8)
		continue_button.add_theme_stylebox_override(state, style)
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(continue_button)
	continue_button.pressed.connect(_leave)
	success_prompt.hide()

func _turn_page(show_help: bool) -> void:
	if phase == Phase.CLOSED or page_turn != null or guide.visible == show_help:
		return
	if reduced_motion:
		_show_help(show_help)
		return

	var direction := "Flip Left" if show_help else "Flip Right"
	var spread: TextureRect = $BookCanvas/BookSpread
	var frame := AtlasTexture.new()
	frame.region = Rect2(112, 140, 672, 460)
	var scale_y := spread.size.y / 428.0
	page_flip = TextureRect.new()
	page_flip.name = "PageTurn"
	page_flip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	page_flip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_flip.position = spread.position - Vector2(0, 32 * scale_y)
	page_flip.size = Vector2(spread.size.x, frame.region.size.y * scale_y)
	page_flip.texture = frame
	canvas.add_child(page_flip)
	canvas.move_child(page_flip, spread.get_index() + 1)
	$BookCanvas/LeftPage.hide()
	guide.hide()
	$BookCanvas/RightPage.hide()

	page_turn = create_tween()
	for index in range(1, 10):
		var texture := load(PAGE_FLIP_PATH + "%s/%d.png" % [direction, index]) as Texture2D
		if index == 1:
			frame.atlas = texture
		else:
			page_turn.tween_callback(frame.set_atlas.bind(texture))
		page_turn.tween_interval(0.05)
	page_turn.tween_callback(_show_help.bind(show_help, false))
	paper_audio.play()

func _cancel_page_turn() -> void:
	if page_turn != null:
		page_turn.kill()
		page_turn = null
		page_flip.hide()
		page_flip.queue_free()
		page_flip = null
		$BookCanvas/LeftPage.show()

func _show_help(show_help: bool, play_sound: bool = true) -> void:
	_cancel_page_turn()
	if play_sound and paper_audio.is_inside_tree() and guide.visible != show_help:
		paper_audio.play()
	$BookCanvas/RightPage.visible = not show_help
	$BookCanvas/HowToPlay.visible = show_help

func _update_guide() -> void:
	var complete := phase == Phase.COMPLETE
	guide_heading.text = "How to Play"
	guide_cue.text = "Hit tiles at the gold line with W, A, S, or D.\nEach tile plays the next note of the melody."
	if complete:
		guide_heading.text = "Stage %d cleared" % (stage + 1) if stage_passed else "Try the melody again"
		guide_cue.text = "%d of %d tiles hit.\n%d needed to clear this stage." % [correct, notes.size(), required_hits]
	closing_note.text = "Select Retry for another attempt."
	if sequence_passed:
		closing_note.text = "All stages cleared."
	closing_note.visible = complete
	pulse.queue_redraw()

func _draw_pulse() -> void:
	var active := phase == Phase.PLAY and beat_seconds > 0.0
	var beat := (elapsed - note_approach) / beat_seconds if active else 0.0
	var step := posmod(floori(beat), 4)
	var breath := 1.0 - smoothstep(0.0, 0.85, fposmod(beat, 1.0))
	var middle := pulse.size * 0.5
	pulse.draw_line(middle - Vector2(120, 0), middle + Vector2(120, 0), Color(RULE, 0.6), 1.0)
	for index in range(4):
		var center := middle + Vector2((index - 1.5) * 55, 0)
		var current := active and index == step
		var radius := 7.0 + (5.0 * breath if current and not reduced_motion else 0.0)
		var ink := GOLD if current else Color(RULE, 0.64)
		var points := PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)])
		pulse.draw_colored_polygon(points, ink)

func _play_instrument(sound: String) -> void:
	if phase in [Phase.READY, Phase.COMPLETE]:
		hit_audio[sound].play()

func _draw_tracks() -> void:
	if showing_stage_transition and phase == Phase.COUNTDOWN:
		_draw_stage_transition()
		return
	for index in range(1, LETTERS.size()):
		var x := COLUMN * index
		lane_canvas.draw_line(Vector2(x, 4), Vector2(x, HIT_Y + 30), Color(RULE, 0.28), 1.5, true)
	for index in LETTERS.size():
		var center := COLUMN * (index + 0.5)
		var flare := flash_left[index] / HIT_FLASH_TIME
		if flare > 0.0:
			var wash := Rect2(center - COLUMN * 0.5 + 4.0, 4.0, COLUMN - 8.0, HIT_Y - 4.0)
			lane_canvas.draw_rect(wash, Color("ffebbd", 0.54 * flare * flare))
		var press := press_left[index] / PRESS_TIME
		var strike := Vector2(center, HIT_Y)
		lane_canvas.draw_line(strike - Vector2(53, 0), strike + Vector2(53, 0), GOLD, 2.5, true)
		if press > 0.0 or flare > 0.0:
			var light := maxf(press, flare * flare)
			lane_canvas.draw_line(strike - Vector2(42, 0), strike + Vector2(42, 0), Color("ffe4ab", light), 4 + 2 * flare, true)
		var key_dip := 0.0 if reduced_motion else press * 4.0
		_center_text(LETTERS[index], strike + Vector2(0, 26 + key_dip), 25, INK.lerp(GOLD, press))
		_draw_lane_icon(index, center, flare, press)
	if phase == Phase.PLAY:
		_draw_notes()
	for index in LETTERS.size():
		var center := COLUMN * (index + 0.5)
		var tint: Color = flash_color[index]
		var flare := flash_left[index] / HIT_FLASH_TIME
		if flare > 0.0:
			var rise := 0.0 if reduced_motion else 20.0 * (1.0 - flare)
			if not reduced_motion:
				var sweep := 23.0 + 37.0 * (1.0 - flare)
				for side in [-1.0, 1.0]:
					var spark := Vector2(center + side * sweep, HIT_Y - 7.0 - rise * 0.65)
					lane_canvas.draw_line(spark + Vector2(-4 * side, 3), spark + Vector2(4 * side, -3), Color(GOLD, flare), 2, true)
			_center_text(flash_text[index], Vector2(center, HIT_Y - 20 - rise), 23, Color(tint, minf(1.0, flare * 2.5)))

func _draw_stage_transition() -> void:
	var center := Vector2(TRACK.size.x * 0.5, HIT_Y * 0.52)
	var opacity := 1.0 if reduced_motion else smoothstep(0.0, 0.25, elapsed + lead_in)
	_center_text("Stage %d cleared" % stage, center - Vector2(0, 27), 42, Color(INK, opacity))
	var gold_ink := Color(GOLD, opacity * 0.75)
	lane_canvas.draw_line(center - Vector2(110, 0), center + Vector2(110, 0), gold_ink, 1.0, true)
	lane_canvas.draw_colored_polygon(PackedVector2Array([
		center - Vector2(0, 6), center + Vector2(6, 0),
		center + Vector2(0, 6), center - Vector2(6, 0),
	]), gold_ink)
	_center_text("Next  ·  Stage %d" % (stage + 1), center + Vector2(0, 40), 27, Color(MUTED, opacity))

func _draw_lane_icon(index: int, center: float, flare: float, press: float) -> void:
	var art := lane_art[index]
	var at := Vector2(center, TRACK.end.y + 27)
	var art_size := art.get_size()
	var fit := minf(96.0 / art_size.x, 43.0 / art_size.y)
	var pop := 1.0 if reduced_motion else 1.0 + 0.24 * flare * flare - 0.05 * press
	var icon_size := art_size * fit * pop
	if flare > 0.0:
		lane_canvas.draw_circle(at, 22.0, Color("f8d78e", 0.48 * flare))
	lane_canvas.draw_texture_rect(art, Rect2(at - icon_size / 2.0, icon_size), false, Color.WHITE.lerp(Color("ffd783"), flare * 0.5))

func _draw_notes() -> void:
	var previous := track_cursor - 1
	while previous >= 0:
		var missed := notes[previous]
		var age := elapsed - float(missed.time) - HIT_WINDOW
		if age >= MISS_FADE_TIME:
			break
		if judgments[previous] == Judgment.MISS:
			var x := COLUMN * (int(missed.lane) + 0.5)
			var y := HIT_Y + HIT_WINDOW * note_speed
			if not reduced_motion:
				y += age * 35.0
			_draw_music_tile(Vector2(x, y), missed.beats, Color(MUTED, 1.0 - smoothstep(0.0, MISS_FADE_TIME, age)))
		previous -= 1
	for index in range(track_cursor, notes.size()):
		var note := notes[index]
		var y := HIT_Y - (float(note.time) - elapsed) * note_speed
		if y < NOTE_ENTRY_Y - 0.001:
			break
		if judgments[index] != Judgment.PENDING:
			continue
		var x := TRACK.position.x + COLUMN * (int(note.lane) + 0.5)
		_draw_music_tile(Vector2(x, y), note.beats)

func _draw_music_tile(center: Vector2, beats: float, ink: Color = INK) -> void:
	var head := center + Vector2(-4, 7)
	lane_canvas.draw_set_transform(head, -0.35, Vector2(1.35, 1.0))
	if beats >= 1.5:
		lane_canvas.draw_circle(Vector2.ZERO, 5.5, ink, false, 2.5, true)
	else:
		lane_canvas.draw_circle(Vector2.ZERO, 5.5, ink, true, -1.0, true)
	lane_canvas.draw_set_transform(Vector2.ZERO)
	var stem_bottom := head + Vector2(6, -1)
	var stem_top := stem_bottom - Vector2(0, 20)
	lane_canvas.draw_line(stem_bottom, stem_top, ink, 2.5, true)
	if beats < 0.99:
		lane_canvas.draw_polyline(PackedVector2Array([
			stem_top, stem_top + Vector2(7, 6), stem_top + Vector2(9, 12)
		]), ink, 2.5, true)

func _center_text(value: String, at: Vector2, font_size: int, tint: Color) -> void:
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	lane_canvas.draw_string(FONT, at - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
