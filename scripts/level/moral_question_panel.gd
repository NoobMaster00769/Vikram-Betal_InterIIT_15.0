extends Control
signal answered(choice: int)
signal verdict_finished
const BOOK_OPENING = preload("res://scripts/minigames/book_opening.gd")
const INK: Color = Color("302735")
const MUTED: Color = Color("655143")
const FONT: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE_FONT: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const PACK: String = "res://addons/Super Asset Bundle #2 - Adventure Time v1.5/"
var buttons: Array[Button] = []
var question: Label
var chapter: Label
var note: Label
var locked: bool = false
var paper_sound: AudioStreamPlayer
var select_sound: AudioStreamPlayer
var entrance: Tween
var book_art: TextureRect
var page_content: Control
var question_page: Control
var dialogue_box: Control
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
	_label("Your answer",Rect2(1020,270,455,90),52,true)
	_ornament(Vector2(1045,374),395)
	_label("What does the story teach?",Rect2(1030,404,425,55),25)
	for index: int in range(2):
		var button: Button = Button.new()
		button.name = "Choice%d" % (index+1)
		button.position = Vector2(1042,480+index*190)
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
			marker.show()
			select_sound.play()
		)
		button.mouse_exited.connect(func() -> void:
			if not button.has_focus(): marker.hide()
		)
		button.pressed.connect(choose.bind(index))
		buttons.append(button)

	_label("—  II  —",Rect2(1020,852,450,30),20)
	note = _label("",Rect2(440,990,1040,42),24)
	note.add_theme_color_override("font_color",Color("c9af85"))

func _build_dialogue_box() -> void:
	dialogue_box = Control.new()
	dialogue_box.name = "BetalDialogueBox"
	dialogue_box.position = Vector2(430,756)
	dialogue_box.size = Vector2(1060,240)
	add_child(dialogue_box)
	var paper: String = PACK+"Updated Paper Book/Sprites/Content/5 Holders/"
	for index: int in range(3):
		var bounds: Rect2 = [Rect2(0,0,36,240),Rect2(36,0,988,240),Rect2(1024,0,36,240)][index]
		var piece: TextureRect = _image(dialogue_box,paper+str(19+index)+".png",bounds)
		var cropped: AtlasTexture = AtlasTexture.new()
		cropped.atlas = piece.texture
		cropped.region = Rect2(0,4,32,23)
		piece.texture = cropped
	var padding: MarginContainer = MarginContainer.new()
	padding.name = "DialoguePadding"
	padding.size = dialogue_box.size
	padding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		padding.add_theme_constant_override("margin_" + side, 36)
	padding.add_theme_constant_override("margin_top", 28)
	padding.add_theme_constant_override("margin_bottom", 40)
	dialogue_box.add_child(padding)
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "DialogueContent"
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padding.add_child(column)
	speaker = _label("Betal", Rect2(), 32, true)
	speaker.reparent(column, false)
	speaker.custom_minimum_size.y = 40
	speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	speaker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	response = _label("", Rect2(), 28)
	response.reparent(column, false)
	response.size_flags_vertical = Control.SIZE_EXPAND_FILL
	response.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	response.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	response.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var footer: HBoxContainer = HBoxContainer.new()
	footer.name = "DialogueFooter"
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(footer)
	continue_button = Button.new()
	continue_button.custom_minimum_size = Vector2(160,34)
	continue_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	continue_button.text = "Continue >"
	continue_button.add_theme_font_override("font",FONT)
	continue_button.add_theme_font_size_override("font_size",23)
	continue_button.add_theme_color_override("font_color",INK)
	continue_button.add_theme_color_override("font_focus_color",Color("853c2c"))
	continue_button.add_theme_color_override("font_hover_color",Color("853c2c"))
	for state: String in ["normal","hover","pressed","focus","disabled"]:
		continue_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	continue_button.pressed.connect(finish_verdict)
	footer.add_child(continue_button)
	dialogue_box.hide()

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
	verdict_mode = false
	dialogue_box.hide()
	question_page.show()
	chapter.text = story.title
	question.text = story.question
	locked = false
	for index: int in range(buttons.size()):
		buttons[index].text = "%d.  %s" % [index+1,story.choices[index]]
		buttons[index].disabled = false
		buttons[index].show()
	note.text = "The same question awaits. Consider the choice made in the tale." if retry else "Press 1 or 2 to answer, or use ↑ ↓ and Enter."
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
	if entrance != null: entrance.kill()
	modulate.a = 1
	show()
	speaker.text = speaker_name
	paper_sound.play()
	question_page.hide()
	dialogue_box.show()
	for button: Button in buttons:
		button.hide()
	response.text = message
	response.show()

func present_notice(speaker_name: String, message: String) -> void:
	_show_dialogue(speaker_name, message)
	verdict_mode = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	continue_button.hide()
	continue_button.disabled = true

func present_dialogue(speaker_name: String, message: String, auto_continue_seconds: float = 0.0) -> void:
	_show_dialogue(speaker_name, message)
	verdict_mode = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	continue_button.visible = auto_continue_seconds <= 0.0
	continue_button.text = "..."
	continue_button.disabled = true
	note.text = "Read Betal’s words, then continue."
	if auto_continue_seconds > 0.0:
		note.text = ""
		await get_tree().create_timer(auto_continue_seconds, false).timeout
		if verdict_mode and visible:
			continue_button.disabled = false
			finish_verdict()
		return
	# Do not let the answer's click or held Enter dismiss the response.
	await get_tree().create_timer(.6).timeout
	if not verdict_mode or not visible:
		return
	continue_button.disabled = false
	continue_button.grab_focus()
	continue_button.text = "Enter >"

func finish_verdict() -> void:
	if not verdict_mode or continue_button.disabled:
		return
	verdict_mode = false
	continue_button.disabled = true
	paper_sound.play()
	hide()
	verdict_finished.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_1,KEY_2]:
			if not verdict_mode:
				choose(event.keycode-KEY_1)
			get_viewport().set_input_as_handled()

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
