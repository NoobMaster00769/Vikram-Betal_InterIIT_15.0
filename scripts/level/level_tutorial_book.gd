extends "res://scripts/level/moral_question_panel.gd"

signal closed

var titles: Array[String]
var lessons: Array[String]
var lesson_details: Array[String]
var location_title: String
var preview_script: Script

var page := 0
var previous_pause := false
var owns_pause := false
var heading: Label
var lesson: Label
var details: Label
var counter: Label
var previous_button: Button
var next_button: Button
var close_button: Button
var preview: Control
var frame: Control
const PAGE_FLIP := PACK + "Updated Paper Book/Sprites/Inventory Book/Book Page Flip/Style 2/"
const FRAME_TIME := 0.06
const CLOSE_FRAMES: Array[Texture2D] = [
	preload(PACK + "Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Close/1.png"),
	preload(PACK + "Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Close/2.png"),
	preload(PACK + "Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Close/3.png"),
	preload(PACK + "Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Close/4.png")
]
var closing := false
var toggle_armed := true
var opened_frame := -1
var flip_left: Array[Texture2D] = []
var flip_right: Array[Texture2D] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tutorial_name := name
	super._ready()
	name = tutorial_name
	var hint := _label("Press Alt to close", Rect2(740, 990, 440, 35), 24)
	hint.name = "TutorialCloseHint"
	hint.add_theme_color_override("font_color", Color("f2dfb8"))
	for index in range(1, 9):
		flip_left.append(load(PAGE_FLIP + "Flip Left/%d.png" % index))
		flip_right.append(load(PAGE_FLIP + "Flip Right/%d.png" % index))

func _build_pages() -> void:
	heading = _label("", Rect2(440, 273, 445, 88), 44, true)
	_ornament(Vector2(465, 374), 395)
	lesson = _label("", Rect2(455, 425, 415, 200), 31)
	lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details = _label("", Rect2(455, 625, 415, 215), 26)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	counter = _label("", Rect2(455, 852, 415, 30), 20)
	_label(location_title, Rect2(1020, 273, 455, 88), 44, true)
	_ornament(Vector2(1045, 374), 395)
	frame = Control.new()
	frame.position = Vector2(1009, 409)
	frame.size = Vector2(477, 349)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.draw.connect(_draw_rangoli_frame)
	add_child(frame)
	preview = preview_script.new()
	preview.position = Vector2(1035, 435)
	preview.size = Vector2(425, 297)
	add_child(preview)
	previous_button = _navigation_button("‹ Back", Rect2(1035, 780, 120, 52), flip.bind(-1))
	next_button = _navigation_button("Next ›", Rect2(1340, 780, 120, 52), flip.bind(1))
	close_button = _navigation_button("Close", Rect2(1183, 836, 130, 46), close_book)

func _draw_rangoli_frame() -> void:
	const INSET := 25.0
	var gold := Color("eec980")
	var brass := Color("a47145")
	var saffron := Color("f6a646")
	var vermilion := Color("bd4c45")
	var peacock := Color("328589")
	var indigo := Color("292441")
	var w := frame.size.x
	var h := frame.size.y
	var bounds := Rect2(Vector2.ZERO, frame.size)
	for y in [0.0, h - INSET]:
		frame.draw_rect(Rect2(0, y, w, INSET), indigo)
	for x in [0.0, w - INSET]:
		frame.draw_rect(Rect2(x, INSET, INSET, h - 2 * INSET), indigo)
	for margin in [1, 4, 20, 24]:
		frame.draw_rect(bounds.grow(-margin), gold if margin in [1, 24] else brass, false, 1)
	for y in [12.5, h - 12.5]:
		for index in range(1, 27):
			_lattice(Vector2(lerpf(20.0, w - 20.0, index / 27.0), y), 0.0, gold, peacock, vermilion)
	for x in [12.5, w - 12.5]:
		for index in range(1, 19):
			_lattice(Vector2(x, lerpf(20.0, h - 20.0, index / 19.0)), PI / 2.0, gold, peacock, vermilion)
	for center in [Vector2(12.5, 12.5), Vector2(w - 12.5, 12.5), Vector2(12.5, h - 12.5), Vector2(w - 12.5, h - 12.5)]:
		frame.draw_circle(center, 11, indigo)
		frame.draw_arc(center, 10.5, 0, TAU, 32, gold, 1.0, true)
		_rosette(center, 8.5, 12, 0.0, vermilion, gold)
		_rosette(center, 5.0, 8, PI / 8.0, peacock, saffron)
		frame.draw_circle(center, 1.6, gold, true, -1.0, true)

func _lattice(center: Vector2, angle: float, gold: Color, peacock: Color, vermilion: Color) -> void:
	for offset in [-3.5, 3.5]:
		var points := PackedVector2Array()
		for step in [Vector2(-10, 0), Vector2(0, -5), Vector2(10, 0), Vector2(0, 5), Vector2(-10, 0)]:
			points.append(center + (step + Vector2(offset, 0)).rotated(angle))
		frame.draw_colored_polygon(points.slice(0, 4), peacock if offset < 0 else vermilion)
		frame.draw_polyline(points, gold, 0.75, true)
	_rosette(center, 4.2, 4, angle + PI / 4.0, Color("d68251"), gold)
	for offset in [-5.5, 5.5]:
		frame.draw_circle(center + Vector2(0, offset).rotated(angle), 0.9, gold)

func _rosette(center: Vector2, radius: float, count: int, angle: float, fill: Color, highlight: Color) -> void:
	for index in range(count):
		var axis := Vector2.RIGHT.rotated(angle + TAU * index / count)
		var side := axis.orthogonal() * radius * minf(0.32, PI / count * 0.72)
		var petal := PackedVector2Array([center, center + axis * radius * 0.6 + side, center + axis * radius, center + axis * radius * 0.6 - side])
		frame.draw_colored_polygon(petal, fill)
		frame.draw_line(center + axis * radius * 0.38, center + axis * radius, highlight, 0.7, true)

func _build_dialogue_box() -> void:
	pass

func _navigation_button(caption: String, bounds: Rect2, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = bounds.position
	button.size = bounds.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 28)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_focus_color", Color("853c2c"))
	button.add_theme_color_override("font_hover_color", Color("853c2c"))
	button.add_theme_color_override("font_disabled_color", Color(INK, 0.35))
	button.mouse_entered.connect(func():
		if not button.disabled:
			select_sound.play()
	)
	button.pressed.connect(action)
	add_child(button)
	return button

func open_book() -> void:
	toggle_armed = not Input.is_action_pressed("tutorial_book")
	opened_frame = Engine.get_process_frames()
	if visible or closing:
		return
	_raga_music().play_bed()
	get_node("TutorialCloseHint").show()
	paper_sound.stream = preload("res://assets/menu/sounds/paper.wav")
	paper_sound.volume_db = -8
	previous_pause = get_tree().paused
	owns_pause = true
	get_tree().paused = true
	_show_page()
	_play_opening()

func _show_page() -> void:
	heading.text = titles[page]
	lesson.text = lessons[page]
	details.text = lesson_details[page]
	counter.text = "%d / %d" % [page + 1, titles.size()]
	previous_button.disabled = page == 0
	next_button.text = "Done" if page == titles.size() - 1 else "Next ›"
	preview.show_lesson(page, _reduced_motion())

func flip(direction: int) -> void:
	if not visible or locked or page + direction < 0:
		return
	if page + direction == titles.size():
		close_book()
		return
	paper_sound.play()
	if _reduced_motion():
		page += direction
		_finish_opening()
		return
	locked = true
	page_content.hide()
	var frames := flip_left if direction > 0 else flip_right
	book_art.texture = frames[0]
	entrance = create_tween()
	for index in range(1, frames.size()):
		entrance.tween_interval(FRAME_TIME)
		entrance.tween_callback(book_art.set_texture.bind(frames[index]))
	entrance.tween_interval(FRAME_TIME)
	entrance.tween_callback(func():
		page += direction
		_finish_opening()
	)

func _finish_opening() -> void:
	book_art.texture = BOOK_OPENING.FRAMES.back()
	_show_page()
	page_content.show()
	locked = false
	next_button.grab_focus()

func close_book() -> void:
	if not visible or closing:
		return
	if entrance != null:
		entrance.kill()
	closing = true
	locked = true
	page_content.hide()
	get_node("TutorialCloseHint").hide()
	paper_sound.stop()
	if _reduced_motion():
		_finish_closing()
		return
	book_art.texture = CLOSE_FRAMES[0]
	entrance = create_tween()
	for index in range(1, CLOSE_FRAMES.size()):
		entrance.tween_interval(0.12)
		entrance.tween_callback(book_art.set_texture.bind(CLOSE_FRAMES[index]))
	entrance.tween_interval(0.12)
	entrance.tween_callback(_finish_closing)

func _finish_closing() -> void:
	hide()
	_restore_pause()
	closing = false
	locked = false
	_raga_music().stop_bed()
	closed.emit()

func _restore_pause() -> void:
	if owns_pause:
		get_tree().paused = previous_pause
		owns_pause = false

func _exit_tree() -> void:
	_restore_pause()
	_raga_music().stop_bed()

func _input(event: InputEvent) -> void:
	if visible and event.is_action_released("tutorial_book"):
		toggle_armed = true
		get_viewport().set_input_as_handled()
		return
	if visible and _input_devices.accepts(event) and not event.is_echo():
		if event.is_action_pressed("tutorial_book") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
			get_viewport().set_input_as_handled()
			if event.is_action_pressed("tutorial_book"):
				if not toggle_armed or Engine.get_process_frames() <= opened_frame + 1:
					return
				toggle_armed = false
			close_book()
			return
		if event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_DPAD_LEFT: flip(-1)
			elif event.button_index == JOY_BUTTON_DPAD_RIGHT: flip(1)
			else: return
			get_viewport().set_input_as_handled()
			return
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ALT or event.physical_keycode == KEY_ALT:
		get_viewport().set_input_as_handled()
		close_book()
		return
	match event.keycode:
		KEY_ESCAPE: close_book()
		KEY_LEFT, KEY_A: flip(-1)
		KEY_RIGHT, KEY_D: flip(1)
		_: return
	get_viewport().set_input_as_handled()

func _unhandled_key_input(_event: InputEvent) -> void:
	pass

# Resolve at runtime so a newly added autoload does not break loaded scripts.
func _raga_music() -> Node:
	var music := get_tree().root.get_node_or_null("AncientRagaMusic")
	if music == null:
		music = preload("res://scripts/menu/ancient_raga_music.gd").new()
		music.name = "AncientRagaMusic"
		get_tree().root.add_child(music)
	return music
