extends Control
signal answered(choice: int)
signal verdict_finished
signal notice_dismissed
const SNAPSHOT = preload("res://scripts/ui/failure_snapshot.gd")
const BOOK_OPENING = preload("res://scripts/minigames/book_opening.gd")
const INK: Color = Color("302735")
const MUTED: Color = Color("655143")
const FONT: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE_FONT: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const SCROLL_REST := Vector2(104, 756)
const SCROLL_SIZE := Vector2(1060, 240)
const LARGE_SCROLL_HEIGHT := 300.0
const DIALOGUE_FONT_SIZE := 28
const LARGE_DIALOGUE_FONT_SIZE := 38
const SCROLL_RISE_TIME := 0.26
const SCROLL_SETTLE_TIME := 0.07
const SCROLL_PULL_TIME := 0.65
const SCROLL_OPEN_SOUND = preload("res://assets/audio/book/dialogue_scroll_open.wav")
const SCROLL_CLOSE_SOUND = preload("res://assets/audio/book/dialogue_scroll_close.wav")
const PACK: String = "res://addons/Super Asset Bundle #2 - Adventure Time v1.5/"
var buttons: Array[Button] = []
var question: Label
var chapter: Label
var note: Label
var question_attempt := 0
var locked: bool = false
var paper_sound: AudioStreamPlayer
var scroll_sound: AudioStreamPlayer
var select_sound: AudioStreamPlayer
var entrance: Tween
var book_art: TextureRect
var page_content: Control
var question_page: Control
var dialogue_box: Control
var scroll_art: Control
var dialogue_padding: MarginContainer
var scroll_width: float = 0.0
var dialogue_revision: int = 0
var response: Label
var continue_button: Button
var verdict_mode: bool = false
var speaker: Label

func _ready() -> void:
	add_to_group("cursor_overlay")
	name = "BetalQuestion"
	size = Vector2(1920,1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var dim: ColorRect = ColorRect.new()
	dim.size = size
	dim.color = Color(.025,.025,.04,.78)
	add_child(dim)
	book_art = _image(self, "", Rect2(153.6,-105.8,1612.8,1296))
	book_art.texture = BOOK_OPENING.FRAMES.back()
	_build_pages()
	question_page = Control.new()
	question_page.name = "QuestionBook"
	question_page.size = size
	question_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var book_nodes: Array[Node] = get_children()
	add_child(question_page)
	page_content = Control.new()
	page_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book_art.reparent(question_page)
	question_page.add_child(page_content)
	for child: Node in book_nodes:
		if child != dim and child != book_art:
			child.reparent(page_content)
	dim.reparent(question_page)
	question_page.move_child(dim, 0)
	_build_dialogue_box()
	paper_sound = AudioStreamPlayer.new()
	paper_sound.stream = preload("res://assets/menu/sounds/paper.wav")
	paper_sound.volume_db = -8
	add_child(paper_sound)
	scroll_sound = AudioStreamPlayer.new()
	scroll_sound.name = "DialogueScrollSound"
	scroll_sound.stream = SCROLL_OPEN_SOUND
	scroll_sound.volume_db = -13.0
	scroll_sound.bus = preload("res://scripts/combat_audio.gd").bus()
	add_child(scroll_sound)
	select_sound = AudioStreamPlayer.new()
	select_sound.stream = preload("res://assets/menu/sounds/select.wav")
	select_sound.volume_db = -15
	add_child(select_sound)
	hide()

func _build_pages() -> void:
	chapter = _label("",Rect2(442,270,440,90),47,true)
	_ornament(Vector2(465,374),395)
	_label("Betal asks…",Rect2(445,404,430,55),35,true)
	question = _label("",Rect2(452,485,420,280),32)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label("Consider the heart of the tale.",Rect2(450,792,425,50),25)
	_label("—  I  —",Rect2(440,852,445,30),20)
	_label("Your answer",Rect2(1045,270,455,90),52,true)
	_ornament(Vector2(1070,374),395)
	_label("What does the story teach?",Rect2(1060,404,425,55),25)
	for index: int in range(2):
		var button: Button = Button.new()
		button.name = "Choice%d" % (index+1)
		button.position = Vector2(1070,480+index*190)
		button.size = Vector2(405,165)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font",FONT)
		button.add_theme_font_size_override("font_size",28)
		for state: String in ["normal","hover","pressed","focus","disabled"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.add_theme_color_override("font_color",INK)
		for state: String in ["hover","pressed","focus"]:
			button.add_theme_color_override("font_"+state+"_color",Color("853c2c"))
		add_child(button)
		var marker: TextureRect = _image(button,PACK+"Paper Pack/Sprites/Content/Bookmarks/16.png",Rect2(-38,64,54,35))
		marker.hide()
		button.focus_entered.connect(marker.show)
		button.focus_exited.connect(func() -> void:
			if not button.is_hovered(): marker.hide()
		)
		button.mouse_entered.connect(func() -> void:
			if locked or button.disabled:
				return
			button.grab_focus()
			marker.show()
			select_sound.play()
		)
		button.mouse_exited.connect(func() -> void:
			if not button.has_focus(): marker.hide()
		)
		button.pressed.connect(choose.bind(index))
		buttons.append(button)

	_label("—  II  —",Rect2(1047,852,450,30),20)
	note = _label("",Rect2(440,990,1040,42),24)
	note.add_theme_color_override("font_color",Color("c9af85"))

func _build_dialogue_box() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(SNAPSHOT.HUD_GROUP)
	dialogue_box = Control.new()
	dialogue_box.name = "BetalDialogueBox"
	dialogue_box.position = SCROLL_REST
	dialogue_box.size = SCROLL_SIZE
	dialogue_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialogue_box)
	scroll_art = Control.new()
	scroll_art.name = "ScrollArt"
	scroll_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_box.add_child(scroll_art)
	scroll_art.draw.connect(_draw_scroll)
	dialogue_padding = MarginContainer.new()
	dialogue_padding.name = "DialoguePadding"
	dialogue_padding.size = SCROLL_SIZE
	dialogue_padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		dialogue_padding.add_theme_constant_override("margin_" + side, 56)
	dialogue_padding.add_theme_constant_override("margin_top", 28)
	dialogue_padding.add_theme_constant_override("margin_bottom", 40)
	dialogue_box.add_child(dialogue_padding)
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "DialogueContent"
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_padding.add_child(column)
	speaker = _label("Betal", Rect2(), 32, true)
	speaker.reparent(column, false)
	speaker.custom_minimum_size.y = 40
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	speaker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	response = _label("", Rect2(), DIALOGUE_FONT_SIZE)
	response.reparent(column, false)
	response.size_flags_vertical = Control.SIZE_EXPAND_FILL
	response.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	response.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	response.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	response.size.x = SCROLL_SIZE.x - 112
	var footer: HBoxContainer = HBoxContainer.new()
	footer.name = "DialogueFooter"
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(footer)
	continue_button = Button.new()
	continue_button.custom_minimum_size = Vector2(160,34)
	continue_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	continue_button.text = "Enter >"
	continue_button.add_theme_font_override("font",FONT)
	continue_button.add_theme_font_size_override("font_size",23)
	continue_button.add_theme_color_override("font_color",INK)
	continue_button.add_theme_color_override("font_focus_color",Color("853c2c"))
	continue_button.add_theme_color_override("font_hover_color",Color("853c2c"))
	continue_button.add_theme_color_override("font_disabled_color", INK)
	for state: String in ["normal","hover","pressed","focus","disabled"]:
		continue_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	continue_button.pressed.connect(finish_verdict)
	footer.add_child(continue_button)
	dialogue_box.hide()

func _draw_scroll() -> void:
	var left := 18.0
	var right := left + scroll_width
	if scroll_width > 0.0:
		scroll_art.draw_rect(Rect2(left, 16, scroll_width, 208), Color("805030"))
		scroll_art.draw_rect(Rect2(left, 20, scroll_width, 200), Color("edbf8d"))
		var stitch := Color("aa754b")
		for y: float in [25.0, 215.0]:
			scroll_art.draw_line(Vector2(left, y - 5), Vector2(right, y - 5), Color("d4a370"), 2.0)
			scroll_art.draw_line(Vector2(left, y + 5), Vector2(right, y + 5), Color("d4a370"), 2.0)
			var rim_y := y - 9.0 if y < 100.0 else y + 9.0
			scroll_art.draw_rect(Rect2(left, rim_y - 4, scroll_width, 8), Color("815034"))
			scroll_art.draw_rect(Rect2(left, rim_y - 3, scroll_width, 5), Color("c68b48"))
			scroll_art.draw_rect(Rect2(left, rim_y - 2, scroll_width, 2), Color("f0cb80"))
			for x: int in range(36, floori(right - 10.0), 16):
				var at := Vector2(x, y)
				_scroll_stitch(at, Vector2(6, 3), stitch)
				_scroll_stitch(at + Vector2(8, 0), Vector2(2, 2), Color("f7d8a5"))
		if scroll_width > 84.0:
			for x: float in [left + 13.0, right - 13.0]:
				for y: float in [40.0, 200.0]:
					_scroll_flower(Vector2(x, y), stitch, Color("f0cd93"))
		_draw_scroll_roller(right)
	_draw_scroll_roller(left)

func _draw_scroll_roller(center: float) -> void:
	scroll_art.draw_rect(Rect2(center - 14, 10, 28, 220), Color("422a25"))
	scroll_art.draw_rect(Rect2(center - 11, 10, 22, 220), Color("865132"))
	scroll_art.draw_rect(Rect2(center - 7, 10, 8, 220), Color("a67140"))
	scroll_art.draw_rect(Rect2(center - 5, 10, 3, 220), Color("c69055"))
	scroll_art.draw_line(Vector2(center, 22), Vector2(center, 219), Color("70412d"), 2.0)
	for y: int in range(36, 219, 28):
		_scroll_flower(Vector2(center, y), Color("d6a05d"), Color("f1c781"))
	for y: float in [13.0, 227.0]:
		var cap := Vector2(center, y)
		scroll_art.draw_colored_polygon(PackedVector2Array([
			cap + Vector2(-12, -10), cap + Vector2(12, -10),
			cap + Vector2(19, -6), cap + Vector2(21, 0),
			cap + Vector2(19, 6), cap + Vector2(12, 10),
			cap + Vector2(-12, 10), cap + Vector2(-19, 6),
			cap + Vector2(-21, 0), cap + Vector2(-19, -6),
		]), Color("513226"))
		scroll_art.draw_rect(Rect2(center - 17, y - 6, 34, 11), Color("ad713b"))
		scroll_art.draw_rect(Rect2(center - 19, y - 3, 38, 5), Color("d19a50"))
		scroll_art.draw_rect(Rect2(center - 14, y - 5, 25, 2), Color("f4d48e"))

func _scroll_stitch(at: Vector2, radius: Vector2, thread: Color) -> void:
	scroll_art.draw_colored_polygon(PackedVector2Array([
		at - Vector2(radius.x, 0), at - Vector2(0, radius.y),
		at + Vector2(radius.x, 0), at + Vector2(0, radius.y),
	]), thread)

func _scroll_flower(at: Vector2, thread: Color, highlight: Color) -> void:
	for side: float in [-1.0, 1.0]:
		_scroll_stitch(at + Vector2(side * 4, 0), Vector2(4, 2), thread)
		_scroll_stitch(at + Vector2(0, side * 5), Vector2(2, 4), thread)
	_scroll_stitch(at, Vector2(2, 2), highlight)

func _set_scroll_width(width: float) -> void:
	scroll_width = width
	scroll_art.queue_redraw()

func _open_dialogue_scroll() -> void:
	scroll_sound.stop()
	var open_width := SCROLL_SIZE.x - 36.0
	var rest := SCROLL_REST - Vector2(0, dialogue_box.size.y - SCROLL_SIZE.y)
	if _reduced_motion():
		dialogue_box.position = rest
		_set_scroll_width(open_width)
		_play_scroll_sound(SCROLL_OPEN_SOUND, -13.0)
		dialogue_padding.show()
		return
	dialogue_padding.hide()
	dialogue_box.position = Vector2(SCROLL_REST.x, _scroll_exit_y())
	_set_scroll_width(0.0)
	entrance = _scroll_tween()
	entrance.tween_property(dialogue_box, "position:y", rest.y, SCROLL_RISE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	entrance.tween_interval(SCROLL_SETTLE_TIME)
	entrance.tween_callback(_play_scroll_sound.bind(SCROLL_OPEN_SOUND, -13.0))
	entrance.tween_method(_set_scroll_width, 0.0, open_width, SCROLL_PULL_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	entrance.tween_callback(dialogue_padding.show)

func _play_scroll_sound(clip: AudioStream, gain: float) -> void:
	scroll_sound.stream = clip
	scroll_sound.volume_db = gain
	scroll_sound.play()

func _scroll_tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)

func _scroll_exit_y() -> float:
	return maxf(size.y, get_viewport_rect().size.y) + 8.0

func _close_dialogue_scroll(on_closed: Callable) -> void:
	if entrance != null:
		entrance.kill()
	dialogue_padding.hide()
	_play_scroll_sound(SCROLL_CLOSE_SOUND, -16.0)
	if _reduced_motion():
		on_closed.call()
		return
	entrance = _scroll_tween()
	if scroll_width > 0.0:
		var rewind_time := 0.36 * scroll_width / (SCROLL_SIZE.x - 36.0)
		entrance.tween_method(_set_scroll_width, scroll_width, 0.0, rewind_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	entrance.tween_property(dialogue_box, "position:y", _scroll_exit_y(), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	entrance.tween_callback(on_closed)

func dismiss_notice() -> void:
	if visible and dialogue_box.visible and not verdict_mode:
		_close_dialogue_scroll(hide)

func _label(value: String, bounds: Rect2, font_size: int, heading: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = value
	label.position = bounds.position
	label.size = bounds.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",TITLE_FONT if heading else FONT)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func _image(parent: Node, path: String, bounds: Rect2) -> TextureRect:
	var art: TextureRect = TextureRect.new()
	if not path.is_empty():
		art.texture = load(path)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.position = bounds.position
	art.size = bounds.size
	art.modulate = Color(.79,.75,.7)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art

func _ornament(at: Vector2, width: float) -> void:
	var art: Control = Control.new()
	art.position = at
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	art.draw.connect(func() -> void:
		var color: Color = Color("8d7053")
		art.draw_line(Vector2.ZERO,Vector2(width/2-18,0),color,2)
		art.draw_line(Vector2(width/2+18,0),Vector2(width,0),color,2)
		art.draw_colored_polygon(PackedVector2Array([Vector2(width/2-7,0),Vector2(width/2,-6),Vector2(width/2+7,0),Vector2(width/2,6)]),color)
	)

func present(story: Dictionary, retry: bool = false) -> void:
	if is_in_group(SNAPSHOT.LIVE_NOTICE_GROUP):
		remove_from_group(SNAPSHOT.LIVE_NOTICE_GROUP)
	dialogue_revision += 1
	verdict_mode = false
	dialogue_box.hide()
	question_page.show()
	chapter.text = story.title
	question.text = story.question
	question_attempt = question_attempt + 1 if retry else 1
	locked = false
	for index: int in range(buttons.size()):
		buttons[index].text = "%d.  %s" % [index+1,story.choices[index]]
		buttons[index].disabled = false
		buttons[index].show()
	note.text = "The same question awaits. Consider the choice made in the tale." if retry else "Press 1 or 2 to answer, or use ↑ ↓ and Enter."
	if question_attempt == 2:
		note.text = str(story.get("retry_hint", note.text))
	_play_opening()

func _play_opening() -> void:
	show()
	paper_sound.play()
	if entrance != null:
		entrance.kill()
	modulate.a = 1.0
	if _reduced_motion():
		_finish_opening()
		return
	locked = true
	page_content.hide()
	book_art.texture = BOOK_OPENING.FRAMES[0]
	entrance = create_tween()
	for index in range(1, BOOK_OPENING.FRAMES.size()):
		entrance.tween_interval(0.12)
		entrance.tween_callback(book_art.set_texture.bind(BOOK_OPENING.FRAMES[index]))
	entrance.tween_callback(_finish_opening)

func _reduced_motion() -> bool:
	var preferences := get_node_or_null("/root/Preferences")
	return preferences != null and bool(preferences.values.get("reduced_motion", false))

func _finish_opening() -> void:
	book_art.texture = BOOK_OPENING.FRAMES.back()
	page_content.show()
	locked = false
	buttons[0].grab_focus()

func choose(index: int) -> void:
	if locked or not visible or index < 0 or index >= buttons.size():
		return
	locked = true
	for button: Button in buttons:
		button.disabled = true
	paper_sound.play()
	answered.emit(index)

func present_verdict(story: Dictionary, correct: bool) -> void:
	_input_devices.pulse("success" if correct else "error")
	present_dialogue("Betal", str(story.correct_response if correct else story.wrong_response))

func _show_dialogue(speaker_name: String, message: String) -> void:
	dialogue_revision += 1
	if entrance != null: entrance.kill()
	modulate.a = 1
	show()
	speaker.text = speaker_name
	question_page.hide()
	dialogue_box.show()
	for button: Button in buttons:
		button.hide()
	var preferences := get_node_or_null("/root/Preferences")
	var large: bool = preferences != null and bool(preferences.values.large_subtitles)
	var scroll_height := LARGE_SCROLL_HEIGHT if large else SCROLL_SIZE.y
	dialogue_box.size.y = scroll_height
	dialogue_padding.size.y = scroll_height
	scroll_art.scale.y = scroll_height / SCROLL_SIZE.y
	response.add_theme_font_size_override("font_size", LARGE_DIALOGUE_FONT_SIZE if large else DIALOGUE_FONT_SIZE)
	response.text = message
	response.show()
	_resize_dialogue_scroll.call_deferred()
	_open_dialogue_scroll()

func _resize_dialogue_scroll() -> void:
	var revision := dialogue_revision
	await get_tree().create_timer(1.05, true, false, true).timeout
	if revision != dialogue_revision or not visible or not is_instance_valid(dialogue_padding):
		return
	var height := maxf(LARGE_SCROLL_HEIGHT if _large_dialogue() else SCROLL_SIZE.y, response.get_minimum_size().y + 158.0)
	dialogue_box.size.y = height
	dialogue_padding.size.y = height
	scroll_art.scale.y = height / SCROLL_SIZE.y
	dialogue_box.position.y = SCROLL_REST.y - (height - SCROLL_SIZE.y)

func _large_dialogue() -> bool:
	var preferences := get_node_or_null("/root/Preferences")
	return preferences != null and bool(preferences.values.large_subtitles)

func present_notice(speaker_name: String, message: String) -> void:
	add_to_group(SNAPSHOT.LIVE_NOTICE_GROUP)
	_show_dialogue(speaker_name, message)
	verdict_mode = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	continue_button.show()
	continue_button.text = "Enter >"
	continue_button.disabled = false

func present_dialogue(speaker_name: String, message: String, auto_continue_seconds: float = 0.0) -> void:
	if is_in_group(SNAPSHOT.LIVE_NOTICE_GROUP):
		remove_from_group(SNAPSHOT.LIVE_NOTICE_GROUP)
	_show_dialogue(speaker_name, message)
	var revision := dialogue_revision
	verdict_mode = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	continue_button.show()
	continue_button.text = "Enter >"
	continue_button.disabled = true
	note.text = "Read Betal’s words, then continue."
	# Do not let the answer's click or held Enter dismiss the response.
	var ready_delay := 0.6 if _reduced_motion() else SCROLL_RISE_TIME + SCROLL_SETTLE_TIME + SCROLL_PULL_TIME
	await get_tree().create_timer(ready_delay, true, false, true).timeout
	if revision != dialogue_revision or not verdict_mode or not visible:
		return
	continue_button.disabled = false
	continue_button.grab_focus()
	continue_button.text = "Enter >"
	if auto_continue_seconds > 0.0:
		await get_tree().create_timer(auto_continue_seconds, false, false, true).timeout
		if revision == dialogue_revision and verdict_mode and visible:
			finish_verdict()

func finish_verdict() -> void:
	if continue_button.disabled:
		return
	if not verdict_mode:
		if is_in_group(SNAPSHOT.LIVE_NOTICE_GROUP):
			continue_button.disabled = true
			dismiss_notice()
			notice_dismissed.emit()
		return
	verdict_mode = false
	continue_button.disabled = true
	_close_dialogue_scroll(_finish_dialogue_close)

func _finish_dialogue_close() -> void:
	hide()
	verdict_finished.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if dialogue_box.visible and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			finish_verdict()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_1,KEY_2]:
			if question_page.visible:
				choose(event.keycode-KEY_1)
			get_viewport().set_input_as_handled()

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
