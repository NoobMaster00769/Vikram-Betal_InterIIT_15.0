extends Control
signal opened
signal retry_chosen

enum RetryPhase { NONE, ZOOM, REFOCUS, BRUSH, MATCHED, DISSOLVE }

const Snapshot := preload("res://scripts/ui/failure_snapshot.gd")
const MESSAGE_PATH := "res://data/failure_messages.json"
const GENERIC := {"title": "The Tale Pauses", "message": "Take a breath. The story can continue."}
const PAGE_SIZE := Vector2(1920, 1080)
const BOOK_OPENING := preload("res://scripts/minigames/book_opening.gd")
const OPEN_FRAMES := BOOK_OPENING.FRAMES
const STOCK_OPEN_BOOK := preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Open/4.png")
const PAPER_SOUND := preload("res://assets/menu/sounds/paper.wav")
const OPEN_DURATION := 0.40
const STORY_TURN_DURATION := 0.68
const ZOOM_DURATION := 0.62
const SOFTEN_START := 0.13
const FOCUS_SWITCH := 0.30
const FOCUS_RESTORED := 0.55
const BRUSH_DURATION := 1.10
const DISSOLVE_DURATION := 0.16
const COVER_OVERSCAN := 1.015
const CAMERA_APPROACH := 1.12
const BOOK_PULLBACK := 0.92

static var _plain_failure_frames: Dictionary[int, Texture2D] = {}

var retry_phase := RetryPhase.NONE
var retry_progress := 0.0
var _messages: Dictionary = {}
var _arming := false
var _camera_push := 0.0
var _sequence: Tween
var _reduced_motion := false
var _animated_retry := false
var _zoom_time := 0.0
var _zoom_progress := 0.0
var _phase_time := 0.0
var _initial_drawing := 1.0
var _spawn_preview := false
var _story_ornaments := false
@onready var view: Control = $View
@onready var canvas: Control = $View/Canvas
@onready var book: TextureRect = $View/Canvas/Book
@onready var tome_cover: TextureRect = $View/Canvas/TomeCover
@onready var art: Control = $View/Canvas/Art
@onready var border: Panel = $View/Canvas/Art/Frame
@onready var page_ornament: TextureRect = $View/Canvas/Book/PageOrnament
@onready var reveal: Control = $View/Canvas/Art/Illustration
@onready var title: Label = $View/Canvas/Title
@onready var message: Label = $View/Canvas/Message
@onready var retry: Button = $View/Canvas/Retry

func _ready() -> void:
	var authored: Variant = JSON.parse_string(FileAccess.get_file_as_string(MESSAGE_PATH))
	if authored is Dictionary:
		_messages = authored
	retry.pressed.connect(func(): retry_chosen.emit())
	resized.connect(_fit_page)
	_fit_page()

func present(message_id: StringName, snapshot: Snapshot.Frame, reduced_motion: bool, use_ink: bool) -> void:
	_reduced_motion = reduced_motion
	border.self_modulate.a = 0.0
	border.get_node("Inner").hide()
	border.get_node("PortraitOrnament").show()
	var copy: Dictionary = _messages.get(str(message_id), _messages.get("generic", GENERIC))
	title.text = copy.get("title", GENERIC.title)
	message.text = copy.get("message", GENERIC.message)
	retry.text = copy.get("retry", "Retry")
	canvas.show()
	if reduced_motion:
		_open_contents(snapshot, true, use_ink)
		return
	_set_content_visible(false, false)
	_open_frame(0.0)
	_sequence = create_tween()
	_sequence.tween_method(_open_frame, 0.0, 1.0, OPEN_DURATION)
	_sequence.tween_callback(_open_contents.bind(snapshot, false, use_ink))
	if snapshot != null and use_ink:
		_sequence.tween_method(_set_camera_push, 0.0, 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_sequence.tween_interval(maxf(0.0, reveal.DURATION - 0.32))
		_sequence.tween_method(_set_camera_push, 1.0, 0.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func play_story_opening(crop: Rect2, subject: Vector2, reduced_motion: bool) -> void:
	_story_ornaments = true
	_set_content_visible(false, false)
	if reduced_motion:
		_fold_story_book(1.0)
	else:
		_fold_story_book(0.0)
		tome_cover.modulate.a = 0.0
		var opening := create_tween()
		opening.tween_property(tome_cover, "modulate:a", 1.0, 0.20)
		opening.tween_callback(_play_paper)
		opening.tween_method(_fold_story_book, 0.0, 1.0, STORY_TURN_DURATION)
		await opening.finished
	if not crop.has_area() or not reveal.can_draw_spawn():
		await _fade_book()
		return
	$DestinationCopy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_set_content_visible(false, true)
	reveal.draw_spawn(book, crop, subject, reduced_motion)
	if reduced_motion:
		await get_tree().create_timer(0.55).timeout
		await _fade_book()
		return
	await get_tree().create_timer(reveal.DURATION + 0.18).timeout
	reveal.finish()
	_spawn_preview = true
	_animated_retry = true
	retry_phase = RetryPhase.REFOCUS
	while retry_phase != RetryPhase.MATCHED:
		await get_tree().process_frame
		advance_retry(get_process_delta_time(), true, subject)
	begin_dissolve()
	while advance_dissolve(get_process_delta_time()) < 1.0:
		await get_tree().process_frame

func play_story_closing(photo: Snapshot.Frame, reduced_motion: bool) -> void:
	_story_ornaments = true
	_fold_story_book(1.0)
	_set_content_visible(false, photo != null)
	if photo != null:
		reveal.start(photo, reduced_motion, true)
		await get_tree().create_timer(0.62 if reduced_motion else reveal.DURATION + 0.32).timeout
		reveal.finish()
	if reduced_motion:
		_set_content_visible(false, false)
		_fold_story_book(0.0)
	else:
		_play_paper()
		var closing := create_tween()
		closing.tween_property(art, "modulate:a", 0.0, 0.16)
		closing.parallel().tween_method(_fold_story_book, 1.0, 0.0, STORY_TURN_DURATION)
		await closing.finished
	var settle := create_tween()
	settle.tween_interval(0.30)
	settle.tween_property(tome_cover, "modulate:a", 0.0, 0.20)
	settle.parallel().tween_property($Backdrop, "color", Color.BLACK, 0.20)
	await settle.finished

func _fade_book() -> void:
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.25)
	await fade.finished

func _fold_story_book(progress: float) -> void:
	var paper_visible := smoothstep(0.16, 0.30, progress)
	tome_cover.visible = paper_visible < 1.0
	tome_cover.modulate.a = 1.0 - paper_visible
	tome_cover.scale.x = lerpf(1.0, 0.045, smoothstep(0.0, 0.29, progress))
	book.visible = paper_visible > 0.0
	book.modulate.a = paper_visible
	var page_angle := clampf(inverse_lerp(0.24, 1.0, progress), 0.0, 1.0)
	book.texture = _failure_book_texture(mini(int(page_angle * OPEN_FRAMES.size()), OPEN_FRAMES.size() - 1))
	page_ornament.visible = _story_ornaments and page_angle >= 0.75
	page_ornament.modulate.a = smoothstep(0.75, 0.95, page_angle)

func _play_paper() -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = PAPER_SOUND
	sound.volume_db = -11.0
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()

func _open_frame(progress: float) -> void:
	var frame_index := mini(int(progress * OPEN_FRAMES.size()), OPEN_FRAMES.size() - 1)
	book.texture = _failure_book_texture(frame_index)
	$Backdrop.modulate.a = smoothstep(0.0, 1.0, progress)

static func _failure_book_texture(frame_index: int) -> Texture2D:
	if frame_index == 0:
		return OPEN_FRAMES[0]
	if not _plain_failure_frames.has(frame_index):
		var base_texture := STOCK_OPEN_BOOK if frame_index == OPEN_FRAMES.size() - 1 else OPEN_FRAMES[frame_index]
		var paper := base_texture.get_image()
		# The stock book prints are baked into flat parchment. Keep the binding
		# and page edges, and give the retry shader the same cleaned open texture.
		var first_leaf: Rect2i = [
			Rect2i(374, 162, 65, 350),
			Rect2i(196, 136, 235, 407),
			Rect2i(136, 192, 295, 367),
		][frame_index - 1]
		var second_leaf := Rect2i(paper.get_width() - first_leaf.end.x, first_leaf.position.y, first_leaf.size.x, first_leaf.size.y)
		var parchment := Color("eebd8a")
		if frame_index == OPEN_FRAMES.size() - 1:
			paper.fill_rect(first_leaf, parchment)
			paper.fill_rect(second_leaf, parchment)
		else:
			var printed_ink := Color("ca8e61").to_rgba32()
			for leaf: Rect2i in [first_leaf, second_leaf]:
				for y in range(leaf.position.y, leaf.end.y):
					for x in range(leaf.position.x, leaf.end.x):
						if paper.get_pixel(x, y).to_rgba32() == printed_ink:
							paper.set_pixel(x, y, parchment)
		_plain_failure_frames[frame_index] = ImageTexture.create_from_image(paper)
	return _plain_failure_frames[frame_index]

func _open_contents(snapshot: Snapshot.Frame, reduced_motion: bool, use_ink: bool) -> void:
	_open_frame(1.0)
	_set_content_visible(true, snapshot != null)
	if snapshot != null:
		reveal.start(snapshot, reduced_motion, use_ink)
	_arming = true
	opened.emit()

func _set_content_visible(show_copy: bool, show_art: bool) -> void:
	page_ornament.visible = show_copy or (_story_ornaments and book.visible)
	title.visible = show_copy
	message.visible = show_copy
	retry.visible = show_copy
	art.visible = show_art
	reveal.visible = show_art

func begin_retry() -> void:
	_arming = false
	retry.disabled = true
	retry.release_focus()
	if _sequence != null and _sequence.is_valid():
		_sequence.kill()
	_sequence = null
	_initial_drawing = reveal.drawing_progress()
	_animated_retry = not _reduced_motion and reveal.can_animate_retry()
	retry_phase = RetryPhase.ZOOM
	if not _animated_retry:
		reveal.finish()

func use_stationary_retry() -> void:
	if retry_phase == RetryPhase.ZOOM:
		_animated_retry = false
		reveal.finish()
		reveal.focus_death(1.0)

func advance_retry(delta: float, destination_ready: bool, subject: Vector2) -> void:
	if retry_phase == RetryPhase.ZOOM:
		if not _animated_retry:
			if destination_ready:
				retry_phase = RetryPhase.MATCHED
			return
		_advance_zoom(delta, FOCUS_SWITCH if destination_ready else SOFTEN_START)
		reveal.focus_death(1.0 - smoothstep(SOFTEN_START, FOCUS_SWITCH, _zoom_time))
		if _zoom_time >= FOCUS_SWITCH:
			# Both prints show the same bare paper at the fastest part of the zoom.
			$DestinationCopy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
			reveal.begin_respawn(book)
			reveal.compose_respawn(1.0, 0.0, subject)
			reveal.release_death_source()
			retry_phase = RetryPhase.REFOCUS
		return
	if not destination_ready:
		return
	if retry_phase == RetryPhase.REFOCUS:
		_advance_zoom(delta, ZOOM_DURATION)
		if _spawn_preview:
			reveal.set_spawn_framing(smoothstep(0.18, 0.98, _zoom_progress))
		else:
			reveal.compose_respawn(1.0, smoothstep(FOCUS_SWITCH, FOCUS_RESTORED, _zoom_time), subject)
		if _zoom_time >= ZOOM_DURATION:
			retry_phase = RetryPhase.BRUSH
			reveal.sound_brush_progress(0.0)
	elif retry_phase == RetryPhase.BRUSH:
		_phase_time += delta
		retry_progress = minf(_phase_time / BRUSH_DURATION, 1.0)
		reveal.sound_brush_progress(retry_progress)
		reveal.compose_respawn(1.0 - retry_progress, 1.0, subject)
		if retry_progress >= 1.0:
			retry_phase = RetryPhase.MATCHED

func _advance_zoom(delta: float, limit: float) -> void:
	_zoom_time = maxf(_zoom_time, minf(_zoom_time + delta, limit))
	var copy_alpha := 1.0 - smoothstep(0.0, 0.18, _zoom_time)
	for item: Control in [title, message, retry]:
		item.modulate.a = copy_alpha
	_zoom_progress = smoothstep(0.0, ZOOM_DURATION, _zoom_time)
	_fit_page()
	page_ornament.modulate.a = 1.0 - smoothstep(0.12, FOCUS_SWITCH, _zoom_time)
	border.modulate.a = 1.0 - smoothstep(FOCUS_SWITCH, ZOOM_DURATION, _zoom_time)
	reveal.finish_for_retry(minf(_zoom_time / 0.18, 1.0), _initial_drawing)

func begin_dissolve() -> void:
	retry_phase = RetryPhase.DISSOLVE
	_phase_time = 0.0
	if _animated_retry:
		$Backdrop.hide()
		book.hide()
		border.hide()

func advance_dissolve(delta: float) -> float:
	_phase_time += delta
	var progress := smoothstep(0.0, DISSOLVE_DURATION, _phase_time)
	if _animated_retry:
		reveal.fade_respawn(1.0 - progress)
	else:
		modulate.a = 1.0 - progress
	return progress

func show_recovery_error() -> void:
	title.text = "The Tale Couldnâ€™t Resume"
	message.text = "Open the pause book to leave this attempt."
	retry.text = "Pause Options"
	retry_phase = RetryPhase.NONE
	_camera_push = 0.0
	_fit_page()
	reveal.finish()
	reveal.focus_death(1.0)
	for item: Control in [title, message, retry]:
		item.modulate.a = 1.0
	page_ornament.modulate.a = 1.0
	border.modulate.a = 1.0
	_arming = true

func skip_illustration() -> void:
	if _sequence != null and _sequence.is_valid():
		_sequence.kill()
	reveal.finish()
	_set_camera_push(0.0)

func _process(_delta: float) -> void:
	# The original press must be released before the Retry button takes focus.
	if not _arming or Input.is_action_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_arming = false
	retry.disabled = false
	retry.grab_focus()

func _set_camera_push(progress: float) -> void:
	_camera_push = progress
	_fit_page()

func _fit_page() -> void:
	var factor := minf(size.x / PAGE_SIZE.x, size.y / PAGE_SIZE.y)
	var zoom := lerpf(1.0, 1.32, _camera_push)
	var aim := (PAGE_SIZE * 0.5).lerp(Vector2(787, 529), _camera_push)
	var initial_scale := factor * zoom
	var progress := 0.0 if retry_phase == RetryPhase.NONE else _zoom_progress
	var screen_center := size * 0.5
	var art_center: Vector2 = art.get_transform() * (reveal.position + reveal.size * 0.5)
	var initial_art_center := screen_center + (art_center - aim) * initial_scale
	var target := initial_art_center.lerp(screen_center, progress)
	var rotation := -art.rotation * 0.5 * progress
	var camera_scale := lerpf(1.0, CAMERA_APPROACH, progress)
	var book_scale := lerpf(1.0, BOOK_PULLBACK, progress)
	var cover := maxf(size.x / reveal.size.x, size.y / reveal.size.y) * COVER_OVERSCAN / art.scale.x
	var page_scale := lerpf(initial_scale, cover / (CAMERA_APPROACH * BOOK_PULLBACK), progress) * book_scale
	# The view pans through the inverse of the camera turn.
	view.pivot_offset = screen_center
	view.rotation = rotation
	view.scale = Vector2.ONE * camera_scale
	canvas.rotation = rotation
	canvas.scale = Vector2.ONE * page_scale
	var target_in_view := view.get_transform().affine_inverse() * target
	canvas.position = target_in_view - (art_center * page_scale).rotated(rotation)

