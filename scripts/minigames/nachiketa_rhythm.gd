extends Control

signal completed
signal exit_requested

enum Phase { READY, PLAY, COMPLETE, CLOSED }
enum Judgment { PENDING, HOLDING, PERFECT, GOOD, MISS }

const CHART = preload("res://data/nachiketa_rhythm_chart.json")
const SONG_MIXES = [
	preload("res://assets/audio/indian_classical/yaman/backing.tres"),
	preload("res://assets/audio/indian_classical/kafi/backing.tres"),
	preload("res://assets/audio/indian_classical/bhairav/backing.tres"),
]
const SONG_HITS = [
	preload("res://assets/audio/indian_classical/yaman/notes.tres"),
	preload("res://assets/audio/indian_classical/kafi/notes.tres"),
	preload("res://assets/audio/indian_classical/bhairav/notes.tres"),
]
const INSTRUMENT_PREVIEWS = preload("res://assets/audio/indian_classical/instrument_previews.tres")
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE_FONT = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const OPENING = preload("res://scripts/minigames/book_opening.gd")
const CLOSING = preload("res://scripts/minigames/book_closing.gd")
const INSTRUMENT_PAGES := ["Bansuri", "Sitar", "Tabla"]
const LETTERS := ["W", "A", "S", "D"]
const LETTER_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D]
const ARROW_KEYS := [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
const KEY_LABELS := ["W/↑", "A/←", "S/↓", "D/→"]
const DRONE_ART := preload("res://assets/minigames/echoes/tanpura.png")
const LANE_ART := ["Bansuri", "Sitar", "Tabla", "Tanpura"]
const INK := Color("302735")
const RULE := Color("a5815c")
const MUTED := Color("655143")
const GOLD := Color("845126")
const GREEN := Color("385b4b")
const RED := Color("913d32")
const LANE_INKS := [Color("476653"), Color("8c4338"), Color("885723"), Color("665172")]
const MIX_RATE := 24000
const SCREEN := Vector2(1920, 1080)
const TRACK := Rect2(0, 0, 560, 405)
const COLUMN := 140.0
const HIT_Y := 350.0
const NOTE_ENTRY_Y := 18.0
const PRESS_TIME := 0.12

@export_range(0.02, 0.15, 0.005) var perfect_window := 0.10
@export_range(0.08, 0.25, 0.005) var hit_window := 0.20
const HOLD_RELEASE_GRACE := 0.16
const BACKING_GAIN_DB := -11.0
const PERFORMANCE_HEADROOM_DB := -4.0
# Full, correct performances measured near -24 LUFS, above the gameplay bed.
# Keep the backing audible when notes are missed; trim only the foreground.
const STAGE_LEAD_TRIM_DB := [-10.0, -8.0, -8.0]
const PREVIEW_GAIN_DB := {
	"sa": -12.0, "re": -12.0, "dha": -12.0, "ni": -12.0,
	"ga": -5.0, "ma": -5.0, "pa": -5.0,
	"drone_sa": -8.0, "drone_pa": -8.0,
	"dhin": -11.5, "na": -8.0, "te": -4.0,
}
# Bansuri, Sitar, Tabla, and the occasional Tanpura pluck.
const LANE_GAIN_DB := [0.0, 3.5, 4.5, 3.0]
@export_range(3.0, 4.0, 0.05) var note_travel_duration := 3.25

var show_level_behind := false
var phase := Phase.READY
var stage := 0
var required_hits := 0
var note_speed := 0.0
var notes: Array[Dictionary] = []
var lane_notes: Array[Array] = [[], [], [], []]
var judgments: Array[int] = []
var track_cursor := 0
var beat_seconds := 0.0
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
var active_holds: Dictionary = {}
var last_wrong_note := -1.0
@onready var guide: VBoxContainer = $BookCanvas/HowToPlay
@onready var pulse: Control = $BookCanvas/HowToPlay/Pulse
@onready var guide_heading: Label = $BookCanvas/HowToPlay/Heading
@onready var guide_cue: Label = $BookCanvas/HowToPlay/Cue
@onready var closing_note: Label = $BookCanvas/HowToPlay/ClosingNote
@onready var canvas: Control = $BookCanvas
@onready var lane_canvas: Control = $BookCanvas/LeftPage/PromptLane
@onready var note_canvas: Control = $BookCanvas/LeftPage/PromptLane/NoteClip/Notes
@onready var instruments: VBoxContainer = $BookCanvas/HowToPlay/Instruments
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
	var thunder := get_node_or_null("/root/ThunderAmbience")
	if thunder != null:
		thunder.suspend_for_minigame(self)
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
	required_hits = int(pattern.target)
	beat_seconds = 60.0 / float(pattern.bpm)
	note_approach = float(pattern.approach_beats) * beat_seconds
	note_speed = (HIT_Y - NOTE_ENTRY_Y) / note_travel_duration
	sequence_duration = SONG_MIXES[stage].get_length()
	notes.clear()
	for lane in lane_notes:
		lane.clear()
	var hit_pcm: PackedByteArray = SONG_HITS[stage].data
	for cue: Dictionary in pattern.notes:
		var lane := LETTERS.find(cue.lane)
		var time := note_approach + float(cue.beat) * beat_seconds
		var duration := float(cue.duration) * beat_seconds
		var start := int(cue.offset)
		var end := start + int(cue.bytes)
		if lane < 0 or time < note_approach or end > hit_pcm.size() or end <= start:
			continue
		var voice := _pcm_stream(hit_pcm.slice(start, end))
		lane_notes[lane].append(notes.size())
		notes.append({"time": time, "lane": lane, "pitch": int(cue.pitch), "voice": voice,
			"beats": float(cue.duration), "duration": duration, "hold": cue.type == "hold"})
	_update_status()

func _update_status() -> void:
	var raga: String = CHART.data.stages[stage].raga
	status.text = "Stage %d · %s" % [stage + 1, raga]

func _reset_attempt() -> void:
	correct = 0
	last_wrong_note = -1.0
	stage_passed = false
	sequence_passed = false
	track_cursor = 0
	elapsed = 0.0
	judgments.resize(notes.size())
	judgments.fill(Judgment.PENDING)
	flash_left.fill(0.0)
	press_left.fill(0.0)
	_update_status()

func _start_round() -> void:
	if notes.is_empty():
		return
	success_prompt.hide()
	_stop_audio()
	_reset_attempt()
	controller_lane_down.fill(false)
	keyboard_keys_down.clear()
	phase = Phase.PLAY
	_set_round_focus(true)
	_update_guide()
	primary.hide()
	timeline.volume_db = BACKING_GAIN_DB + PERFORMANCE_HEADROOM_DB
	lead.volume_db = PERFORMANCE_HEADROOM_DB + STAGE_LEAD_TRIM_DB[stage]
	timeline.stream = SONG_MIXES[stage]
	output_latency = AudioServer.get_output_latency()
	# Show the first tile before the backing starts without shifting musical onsets.
	elapsed = minf(0.0, note_approach - note_travel_duration)
	if elapsed == 0.0:
		timeline.play()
	_advance(elapsed)

func _clock() -> float:
	if elapsed < 0.0:
		return elapsed
	return maxf(elapsed, timeline.get_playback_position() + AudioServer.get_time_since_last_mix() - output_latency)

func _process(delta: float) -> void:
	_poll_bumpers()
	var redraw := false
	for lane in LETTERS.size():
		if press_left[lane] > 0.0:
			press_left[lane] = maxf(0.0, press_left[lane] - delta)
			redraw = true
		if flash_left[lane] > 0.0:
			flash_left[lane] = maxf(0.0, flash_left[lane] - delta)
			redraw = true
	if phase == Phase.PLAY:
		if elapsed < 0.0:
			_advance(minf(0.0, elapsed + delta))
			if elapsed == 0.0:
				timeline.play()
		else:
			_advance(_clock())
	elif redraw:
		lane_canvas.queue_redraw()

func _advance(time: float) -> void:
	elapsed = maxf(elapsed, time)
	# A bumper already held as a long note arrives must activate that note.
	# Do not require a second button-down edge at the hit line.
	for lane: int in [0, 3]:
		if not controller_lane_down[lane] or active_holds.has(lane): continue
		for index: int in lane_notes[lane]:
			if judgments[index] != Judgment.PENDING: continue
			var note := notes[index]
			if note.hold and elapsed >= float(note.time) and elapsed <= float(note.time) + hit_window:
				_begin_hold(index, elapsed-float(note.time) <= perfect_window)
			break
	_play_due_hits()
	while track_cursor < notes.size() and elapsed - notes[track_cursor].time > hit_window:
		if judgments[track_cursor] == Judgment.PENDING:
			_miss(track_cursor)
		track_cursor += 1
	for lane: int in active_holds.keys():
		var hold: Dictionary = active_holds[lane]
		var note := notes[int(hold.index)]
		if elapsed >= float(note.time) + float(note.duration):
			_finish_hold(lane, true)
	lane_canvas.queue_redraw()
	pulse.queue_redraw()

func _press_lane(lane: int) -> void:
	_advance(_clock())
	if phase != Phase.PLAY:
		return
	press_left[lane] = PRESS_TIME
	if active_holds.has(lane): return
	if lane in [0, 3] and controller_lane_down[lane]:
		for index: int in lane_notes[lane]:
			if judgments[index] != Judgment.PENDING: continue
			if notes[index].hold and elapsed < float(notes[index].time) - hit_window:
				return
			break
	_judge(lane)

func _begin_hold(index: int, perfect: bool) -> void:
	var lane: int = notes[index].lane
	judgments[index] = Judgment.HOLDING
	active_holds[lane] = {"index": index, "perfect": perfect, "voice_id": -1}
	_feedback(lane, "Hold", GOLD, HIT_FLASH_TIME)
	if index not in pending_hits: pending_hits.append(index)

func _release_lane(lane: int) -> void:
	if not active_holds.has(lane):
		return
	_advance(_clock())
	if active_holds.has(lane):
		var note := notes[int(active_holds[lane].index)]
		_finish_hold(lane, elapsed + HOLD_RELEASE_GRACE >= float(note.time) + float(note.duration))

func _judge(lane: int) -> void:
	var closest := -1
	var best_delta := INF
	for index: int in lane_notes[lane]:
		var delta := absf(elapsed - float(notes[index].time))
		if judgments[index] == Judgment.PENDING and delta <= hit_window and delta < best_delta:
			closest = index
			best_delta = delta
	if closest < 0:
		if elapsed - last_wrong_note >= 0.16:
			last_wrong_note = elapsed
			_feedback(lane, _missed_press_text(lane), RED, HIT_FLASH_TIME)
		return
	var perfect := best_delta <= perfect_window
	if notes[closest].hold:
		_begin_hold(closest, perfect)
	else:
		_record_hit(closest, perfect)
	if closest not in pending_hits: pending_hits.append(closest)
	_play_due_hits()

func _missed_press_text(lane: int) -> String:
	# Avoid giving timing advice for a distant note or for one already scored.
	var closest := -1
	var offset := hit_window + beat_seconds * 0.5
	for index: int in lane_notes[lane]:
		var delta := elapsed - float(notes[index].time)
		if absf(delta) < absf(offset):
			closest = index
			offset = delta
	if closest >= 0:
		if offset < 0.0 and judgments[closest] == Judgment.PENDING:
			return "Too early"
		if offset > 0.0 and judgments[closest] == Judgment.MISS:
			return "Too late"
	return "No note"

func _finish_hold(lane: int, success: bool) -> void:
	var hold: Dictionary = active_holds[lane]
	active_holds.erase(lane)
	if success:
		_record_hit(hold.index, hold.perfect)
	else:
		pending_hits.erase(hold.index)
		if hold.voice_id >= 0 and lead.playing:
			var voices := lead.get_stream_playback() as AudioStreamPlaybackPolyphonic
			voices.stop_stream(hold.voice_id)
		_miss(hold.index, "Hold longer", HIT_FLASH_TIME)

func _miss(index: int, message: String = "Miss", duration: float = MISS_FADE_TIME) -> void:
	judgments[index] = Judgment.MISS
	_feedback(notes[index].lane, message, RED, duration)

func _record_hit(index: int, perfect: bool) -> void:
	_input_devices.pulse("note", 1.0 if perfect else 0.65)
	judgments[index] = Judgment.PERFECT if perfect else Judgment.GOOD
	correct += 1
	_feedback(notes[index].lane, "Perfect!" if perfect else "Good", GOLD if perfect else GREEN, HIT_FLASH_TIME)

# Early hits are queued for their musical onset. Late hits get the sampled attack immediately.
func _play_due_hits() -> void:
	var mix_time := elapsed + output_latency
	for queue_index in range(pending_hits.size() - 1, -1, -1):
		var index := pending_hits[queue_index]
		var note := notes[index]
		if mix_time < float(note.time):
			continue
		pending_hits.remove_at(queue_index)
		var perfect: bool = judgments[index] == Judgment.PERFECT
		var held: bool = active_holds.has(note.lane) and active_holds[note.lane].index == index
		if held:
			perfect = active_holds[note.lane].perfect
		var voice_id := _play_voice(note.voice, float(LANE_GAIN_DB[note.lane]) + (0.0 if perfect else -2.0))
		if held:
			active_holds[note.lane].voice_id = voice_id

func _play_voice(voice: AudioStreamWAV, volume: float) -> int:
	if not lead.playing:
		lead.play()
	var voices := lead.get_stream_playback() as AudioStreamPlaybackPolyphonic
	return voices.play_stream(voice, 0.0, volume)

func _feedback(lane: int, message: String, tint: Color, duration: float) -> void:
	flash_left[lane] = duration
	flash_text[lane] = message
	flash_color[lane] = tint
	lane_canvas.queue_redraw()

func _complete() -> void:
	_stop_audio()
	phase = Phase.COMPLETE
	_set_round_focus(false)
	stage_passed = correct >= required_hits
	_input_devices.pulse("success" if stage_passed else "error")
	sequence_passed = stage_passed and stage == CHART.data.stages.size() - 1
	_show_help(true)
	_update_guide()
	if sequence_passed:
		primary.hide()
		success_prompt.show()
		continue_button.grab_focus()
	else:
		primary.text = "Next Rag" if stage_passed else "Retry"
		primary.show()
		primary.grab_focus()

func _on_primary_pressed() -> void:
	if phase in [Phase.READY, Phase.COMPLETE] and not sequence_passed:
		if stage_passed:
			_load_chart(stage + 1)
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

var controller_lane_down := [false, false, false, false]
var keyboard_keys_down: Dictionary = {}

func _poll_bumpers() -> void:
	var device: int = _input_devices.active_device
	if phase != Phase.PLAY or device not in Input.get_connected_joypads() or Preferences.values.input_mode == "Keyboard": return
	for lane: int in [0, 3]:
		var down: bool = Input.is_joy_button_pressed(device, _input_devices.RHYTHM_BUTTONS[lane])
		if down == controller_lane_down[lane]: continue
		controller_lane_down[lane] = down
		if down: _press_lane(lane)
		else: _release_lane(lane)

var round_focus_modes: Dictionary = {}

func _set_round_focus(playing: bool) -> void:
	if playing:
		for button: Node in find_children("*", "BaseButton", true, false):
			if not round_focus_modes.has(button): round_focus_modes[button] = button.focus_mode
			button.release_focus()
			button.focus_mode = Control.FOCUS_NONE
	else:
		for button: BaseButton in round_focus_modes:
			if is_instance_valid(button): button.focus_mode = round_focus_modes[button]
		round_focus_modes.clear()
	$BookCanvas/HelpTab.disabled = playing
	$BookCanvas/HeritageTab.disabled = playing

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and _input_devices.accepts(event):
		if event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			get_viewport().set_input_as_handled()
			return
	if event is InputEventJoypadButton and _input_devices.accepts(event) and phase != Phase.CLOSED:
		var lane: int = _input_devices.RHYTHM_BUTTONS.find(event.button_index)
		if phase == Phase.PLAY and lane >= 0:
			if event.pressed != controller_lane_down[lane]:
				controller_lane_down[lane] = event.pressed
				if event.pressed: _press_lane(lane)
				else: _release_lane(lane)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_Y:
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventKey or event.echo or phase == Phase.CLOSED:
		return
	var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	var lane := LETTER_KEYS.find(key)
	if lane < 0:
		lane = ARROW_KEYS.find(key)
	if not event.pressed:
		if phase == Phase.PLAY and lane >= 0:
			keyboard_keys_down.erase(key)
			if not keyboard_keys_down.has(LETTER_KEYS[lane]) and not keyboard_keys_down.has(ARROW_KEYS[lane]):
				_release_lane(lane)
			get_viewport().set_input_as_handled()
		return
	if key == KEY_F2 and OS.is_debug_build() and not notes.is_empty() and not sequence_passed:
		_debug_complete()
	elif key == KEY_R and not notes.is_empty() and not stage_passed:
		_start_round()
	elif phase == Phase.PLAY and lane >= 0:
		var was_down := keyboard_keys_down.has(LETTER_KEYS[lane]) or keyboard_keys_down.has(ARROW_KEYS[lane])
		keyboard_keys_down[key] = true
		if not was_down:
			_press_lane(lane)
	else:
		return
	get_viewport().set_input_as_handled()

func _build_audio() -> void:
	paper_audio.stream = preload("res://assets/menu/sounds/paper.wav")
	paper_audio.volume_db = -8
	add_child(paper_audio)
	paper_audio.play()
	timeline.finished.connect(func():
		if phase == Phase.PLAY:
			_advance(sequence_duration)
			_complete()
	)
	for audio in $Audio.get_children():
		if audio == timeline or audio == lead:
			continue
		var key := String(audio.name).to_lower()
		hit_audio[key] = audio
		if CHART.data.previews.has(key):
			var region: Dictionary = CHART.data.previews[key]
			var start := int(region.offset)
			audio.stream = _pcm_stream(INSTRUMENT_PREVIEWS.data.slice(start, start + int(region.bytes)))
			audio.volume_db = PREVIEW_GAIN_DB.get(key, -8.0)
	lead.stream = AudioStreamPolyphonic.new()
	lead.volume_db = PERFORMANCE_HEADROOM_DB + STAGE_LEAD_TRIM_DB[stage]

func _stop_audio() -> void:
	timeline.stop()
	lead.stop()
	pending_hits.clear()
	active_holds.clear()
	for audio: AudioStreamPlayer in hit_audio.values():
		audio.stop()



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
	note_canvas.draw.connect(_draw_notes)
	for instrument in INSTRUMENT_PAGES:
		var artwork: TextureRect = instruments.get_node(instrument + "/Row/Artwork")
		lane_art.append(artwork.texture)
	lane_art.append(DRONE_ART)
	feedback.hide()
	pulse.draw.connect(_draw_pulse)
	_update_guide()
	_show_help(false)
	primary.pressed.connect(_on_primary_pressed)
	_build_success_prompt()
	_input_devices.confine_page_tab_focus([$BookCanvas/HelpTab, $BookCanvas/HeritageTab])
	for instrument in INSTRUMENT_PAGES:
		for child in instruments.get_node(instrument).find_children("*", "Button", true, false):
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
	$BookCanvas/HeritagePage.hide()

	page_turn = create_tween()
	var frames := OPENING.turn_frames(direction == "Flip Left")
	for index in frames.size():
		var texture := frames[index]
		if index == 0:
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
	$BookCanvas/HeritagePage.visible = not show_help
	$BookCanvas/HowToPlay.visible = show_help

func _update_guide() -> void:
	var complete := phase == Phase.COMPLETE
	guide_heading.text = "How to Play"
	guide_cue.text = "Hit tiles at the gold line with W/↑, A/←, S/↓ or D/→.\nHold the key until a long tile’s tail clears."
	guide_cue.visible = not complete
	if complete:
		guide_heading.text = "Stage %d cleared" % (stage + 1) if stage_passed else "Try the melody again"
	closing_note.text = "Select Retry for another attempt."
	if sequence_passed:
		closing_note.text = "All stages cleared."
	elif stage_passed:
		closing_note.text = "Select Next Rag when you’re ready."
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
	for index in LETTERS.size():
		var center := COLUMN * (index + 0.5)
		var accent: Color = LANE_INKS[index]
		_draw_lane_ornament(center, accent)
		var flare := flash_left[index] / HIT_FLASH_TIME
		if flare > 0.0:
			var wash := Rect2(center - 55.0, HIT_Y - 30.0, 110.0, 30.0)
			var light_ink := RED if flash_color[index] == RED else Color("ffebbd")
			lane_canvas.draw_rect(wash, Color(light_ink, (0.16 if light_ink == RED else 0.36) * flare * flare))
		var press := press_left[index] / PRESS_TIME
		var strike := Vector2(center, HIT_Y)
		lane_canvas.draw_line(strike - Vector2(53, 0), strike + Vector2(53, 0), GOLD, 2.5, true)
		for side in [-1.0, 1.0]:
			_draw_flower(strike + Vector2(side * 55, 0), 6.0, accent)
		if press > 0.0 or flare > 0.0:
			var light := maxf(press, flare * flare)
			lane_canvas.draw_line(strike - Vector2(42, 0), strike + Vector2(42, 0), Color("ffe4ab", light), 4 + 2 * flare, true)
		var key_dip := 0.0 if reduced_motion else press * 4.0
		_center_text((_input_devices.rhythm_button(index) if _input_devices.controller_active else KEY_LABELS[index]), strike + Vector2(0, 26 + key_dip), 25, INK.lerp(GOLD, press))
		_draw_lane_icon(index, center, flare, press)
	note_canvas.queue_redraw()
	for index in LETTERS.size():
		var center := COLUMN * (index + 0.5)
		var tint: Color = flash_color[index]
		var flare := flash_left[index] / HIT_FLASH_TIME
		if flare > 0.0:
			var rise := 0.0 if reduced_motion else 20.0 * (1.0 - flare)
			if not reduced_motion and flash_text[index] in ["Perfect!", "Good"]:
				var petals := 6 if flash_text[index] == "Perfect!" else 4
				for petal in petals:
					var angle := PI + PI * (petal + 1) / (petals + 1)
					var ray := Vector2.from_angle(angle)
					var spark := Vector2(center, HIT_Y) + ray * (22.0 + 44.0 * (1.0 - flare))
					_draw_petal(spark, ray, 6.0, Color(GOLD.lerp(LANE_INKS[index], 0.4), flare))
			_center_text(flash_text[index], Vector2(center, HIT_Y - 20 - rise), 23, Color(tint, minf(1.0, flare * 2.5)))

func _draw_lane_ornament(center: float, accent: Color) -> void:
	var frame := PackedVector2Array([
		Vector2(center - 62, HIT_Y + 33), Vector2(center - 62, 26),
		Vector2(center - 51, 15), Vector2(center - 20, 15), Vector2(center, 3),
		Vector2(center + 20, 15), Vector2(center + 51, 15),
		Vector2(center + 62, 26), Vector2(center + 62, HIT_Y + 33),
	])
	lane_canvas.draw_colored_polygon(frame, Color(accent, 0.064))
	lane_canvas.draw_polyline(frame, Color(accent, 0.55), 1.5, true)
	lane_canvas.draw_line(frame[0], frame[-1], Color(accent, 0.55), 1.5, true)
	for side: float in [-1.0, 1.0]:
		var rail := center + side * 57.0
		lane_canvas.draw_line(Vector2(rail, 31), Vector2(rail, HIT_Y - 12), Color(accent, 0.22), 1.0, true)
		for y in range(45, 335, 24):
			var tip := Vector2(rail, y)
			_draw_petal(tip, Vector2(-side, -1).normalized(), 5.5, Color(accent, 0.36))
			_draw_petal(tip, Vector2(side, -1).normalized(), 4.5, Color(accent, 0.25))
	# Keep the floral crest outside the note's entry path.
	_draw_flower(Vector2(center - 36, 24), 7.0, Color(accent, 0.62))
	_draw_flower(Vector2(center + 36, 24), 7.0, Color(accent, 0.62))

func _draw_flower(at: Vector2, radius: float, ink: Color) -> void:
	for petal in 6:
		_draw_petal(at, Vector2.from_angle(petal * TAU / 6.0), radius, ink)
	lane_canvas.draw_circle(at, 1.7, GOLD, true, -1.0, true)

func _draw_petal(at: Vector2, direction: Vector2, length: float, ink: Color, target: Control = null) -> void:
	var shoulder := at + direction * length * 0.51
	var blade := direction.orthogonal() * length * 0.29
	var surface := target if target != null else lane_canvas
	surface.draw_colored_polygon(PackedVector2Array([
		at, shoulder + blade, at + direction * length, shoulder - blade,
	]), ink)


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
	if phase != Phase.PLAY:
		return
	var previous := track_cursor - 1
	while previous >= 0:
		var missed := notes[previous]
		var age := elapsed - float(missed.time) - hit_window
		if age >= MISS_FADE_TIME:
			break
		if judgments[previous] == Judgment.MISS:
			var x := COLUMN * (int(missed.lane) + 0.5)
			var y := HIT_Y + hit_window * note_speed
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
		if note.hold:
			_draw_hold_tail(x, y, note.duration)
		_draw_music_tile(Vector2(x, y), note.beats)
	for lane: int in active_holds:
		var note := notes[int(active_holds[lane].index)]
		var remaining := maxf(0.0, float(note.time) + float(note.duration) - elapsed)
		_draw_hold_tail(COLUMN * (lane + 0.5), HIT_Y, remaining)

func _draw_hold_tail(x: float, y: float, duration: float) -> void:
	var end := maxf(4.0, y - duration * note_speed)
	note_canvas.draw_line(Vector2(x, end), Vector2(x, y), Color(GOLD, 0.48), 7.0, true)
	note_canvas.draw_line(Vector2(x, end), Vector2(x, y), GOLD, 2.0, true)

func _draw_music_tile(center: Vector2, beats: float, ink: Color = INK) -> void:
	var tile := PackedVector2Array([
		center + Vector2(-22, 0), center + Vector2(-14, -16), center + Vector2(14, -16),
		center + Vector2(22, 0), center + Vector2(14, 16), center + Vector2(-14, 16),
	])
	note_canvas.draw_colored_polygon(tile, Color(Color("ffe1a7"), ink.a))
	tile.append(tile[0])
	note_canvas.draw_polyline(tile, Color(GOLD, ink.a), 1.6, true)
	for side in [-1.0, 1.0]:
		_draw_petal(center + Vector2(side * 13, 0), Vector2(side, 0), 4.5, Color(RED, ink.a), note_canvas)
	var head := center + Vector2(-4, 7)
	note_canvas.draw_set_transform(head, -0.35, Vector2(1.35, 1.0))
	if beats >= 1.5:
		note_canvas.draw_circle(Vector2.ZERO, 5.5, ink, false, 2.5, true)
	else:
		note_canvas.draw_circle(Vector2.ZERO, 5.5, ink, true, -1.0, true)
	note_canvas.draw_set_transform(Vector2.ZERO)
	var stem_bottom := head + Vector2(6, -1)
	var stem_top := stem_bottom - Vector2(0, 20)
	note_canvas.draw_line(stem_bottom, stem_top, ink, 2.5, true)
	if beats < 0.99:
		note_canvas.draw_polyline(PackedVector2Array([
			stem_top, stem_top + Vector2(7, 6), stem_top + Vector2(9, 12)
		]), ink, 2.5, true)

func _center_text(value: String, at: Vector2, font_size: int, tint: Color) -> void:
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	lane_canvas.draw_string(FONT, at - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
