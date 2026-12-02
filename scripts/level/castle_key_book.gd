extends Control
signal closed
signal solved
signal clue_requested
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const PAPER_TEXT_BUTTON = preload("res://scripts/level/paper_text_button.gd")
const TITLE = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const PAPER = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Paper Pack/Sprites/Paper/0.png")
const LOCK_PLATE = preload("res://assets/castle/lock_plate.svg")
const LOCK_REJECT = preload("res://assets/vikram/land.wav")
const LOCK_RELEASE = preload("res://assets/vikram/sword.wav")
const INK = Color("302735")
const BRONZE = Color("9c7454")
const SOCKET_SPACING := 124
const LOCK_CENTER := Vector2(960,445)
const PLATE_WIDTH := 580
const CLUE_TITLE := "Elemental Passkey"
const LOCK_TITLE := "Elemental Lock"
const STAMP_TIME := 0.24
const REJECT_TIME := 0.36
const UNLOCK_TIME := 0.4
const Keys = preload("res://scripts/level/castle_elemental_keys.gd")
@export var animate_feedback: bool = true
var passkey: Array[int] = []
var entered: Array[int] = []
var owned_keys: Array[int] = []
var clue_lines: Array[Label] = []
var key_buttons: Array[Button] = []
var key_icons: Array[TextureRect] = []
var caption: Label
var reopen_hint: Label
var heading: Label
var undo_button: Button
var close_button: Button
var page_button: Button
var paper_image: TextureRect
var page_title: Label
var entry_labels: Array[Label] = []
var previous_pause: bool = false
var owns_pause: bool = false
var clue_owned: bool = false
var clue_mode: bool = false
var locked: bool = false
var paper := AudioStreamPlayer.new()
var select_sound := AudioStreamPlayer.new()
var lock_sound := AudioStreamPlayer.new()
var ink_layer := Control.new()
var stamp_left: float = 0
var unlock_progress: float = 0
var reject_left: float = 0
var rejected_keys: Array[int] = []

func _ready() -> void:
	name = "CastleKeyBook"
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2(1920,1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var dim := ColorRect.new()
	dim.size = size
	dim.color = Color(0.025,0.025,0.04,0.82)
	add_child(dim)
	var book := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = PAPER
	atlas.region = Rect2(147,21,170,210)
	book.texture = atlas
	book.position = Vector2(500,40)
	book.size = Vector2(920,1000)
	book.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(book)
	paper_image = book
	ink_layer.size = size
	ink_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink_layer.draw.connect(_draw_ink)
	add_child(ink_layer)
	page_title = _label(CLUE_TITLE,Rect2(685,170,550,85),52,true)
	page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading = page_title
	for i: int in range(Keys.NAMES.size()):
		var line := _label("",Rect2(920,365+i*105,265,72),36)
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		clue_lines.append(line)
		var entry_x := LOCK_CENTER.x+(i-1.5)*SOCKET_SPACING-52
		var entry := _label("",Rect2(entry_x,465,104,32),21)
		entry.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		entry.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		entry.add_theme_color_override("font_color",Color("f3dabb"))
		entry_labels.append(entry)
	for i: int in range(Keys.NAMES.size()):
		var button := _button(Keys.NAMES[i],Rect2(745+(i%2)*230,545+(i/2)*112,200,86),false)
		button.add_theme_font_size_override("font_size",25)
		for state: String in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			button.add_theme_color_override(state,Keys.COLOURS[i])
		for state: String in ["normal","hover","pressed","focus","disabled"]:
			var spacing := StyleBoxEmpty.new()
			spacing.content_margin_left = 68
			spacing.content_margin_right = 12
			button.add_theme_stylebox_override(state,spacing)
		var icon := TextureRect.new()
		icon.texture = Keys.ICONS[i]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(20,17)
		icon.size = Vector2(52,52)
		icon.pivot_offset = icon.size*0.5
		button.add_child(icon)
		key_icons.append(icon)
		button.accessibility_name = Keys.NAMES[i]+" key"
		button.pressed.connect(enter_key.bind(i))
		key_buttons.append(button)
	caption = _label("",Rect2(685,810,550,40),25)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reopen_hint = _label("Press Tab to open again",Rect2(720,780,480,38),25)
	reopen_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	undo_button = _button("Undo",Rect2(LOCK_CENTER.x-100,855,200,50))
	undo_button.add_theme_color_override("font_disabled_color",Color("80684f"))
	undo_button.pressed.connect(undo)
	close_button = _button("Close",Rect2(850,900,220,55))
	close_button.pressed.connect(close_book)
	close_button.add_theme_color_override("font_hover_color",Color("67301e"))
	close_button.add_theme_color_override("font_hover_pressed_color",Color("67301e"))
	page_button = preload("res://scripts/level/page_icon_button.gd").new()
	page_button.position = Vector2(575,125)
	page_button.size = Vector2(64,72)
	add_child(page_button)
	page_button.pressed.connect(func(): clue_requested.emit())
	paper.stream = preload("res://assets/menu/sounds/paper.wav")
	paper.volume_db = -12
	add_child(paper)
	select_sound.stream = preload("res://assets/menu/sounds/select.wav")
	select_sound.volume_db = -20
	add_child(select_sound)
	lock_sound.volume_db = -19
	add_child(lock_sound)
	hide()

func _label(value: String,rect: Rect2,font_size: int,title: bool = false) -> Label:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font",TITLE if title else FONT)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func _button(value: String,rect: Rect2,underline_on_highlight := true) -> Button:
	var button := PAPER_TEXT_BUTTON.new()
	button.underline_on_highlight = true
	button.text = value
	button.position = rect.position
	button.size = rect.size
	for event: String in ["mouse_entered","mouse_exited","focus_entered","focus_exited"]:
		button.connect(event,ink_layer.queue_redraw)
	add_child(button)
	return button

func present(as_clue: bool,has_page: bool,sequence: Array[int],inventory: Array[int] = [],first_view: bool = false) -> void:
	clue_mode = as_clue
	clue_owned = has_page
	passkey = sequence.duplicate()
	owned_keys = inventory.duplicate()
	locked = false
	unlock_progress = 0
	stamp_left = 0
	reject_left = 0
	rejected_keys.clear()
	entered.clear()
	for i: int in range(clue_lines.size()):
		clue_lines[i].visible = clue_mode and clue_owned
		clue_lines[i].text = Keys.NAMES[passkey[i]] if clue_lines[i].visible else ""
		if clue_lines[i].visible:
			clue_lines[i].add_theme_color_override("font_color",Keys.COLOURS[passkey[i]])
	page_title.text = CLUE_TITLE if clue_mode else LOCK_TITLE
	paper_image.position = Vector2(620,70) if clue_mode else Vector2(500,40)
	paper_image.size = Vector2(680,940) if clue_mode else Vector2(920,1000)
	caption.text = "Place the keys in order." if clue_owned else "Find the watchman's page."
	caption.visible = not clue_mode
	reopen_hint.visible = clue_mode and clue_owned and first_view
	caption.add_theme_color_override("font_color",INK)
	for i in range(key_buttons.size()):
		key_buttons[i].visible = not clue_mode
		key_buttons[i].disabled = not clue_owned or i not in owned_keys
		key_icons[i].scale = Vector2.ONE
		key_icons[i].modulate.a = 0.45 if key_buttons[i].disabled else 1.0
	page_button.visible = not clue_mode and clue_owned
	undo_button.visible = not clue_mode
	close_button.text = "Close"
	close_button.position = Vector2(850,850) if clue_mode else Vector2(1160,125)
	close_button.size = Vector2(220,55) if clue_mode else Vector2(150,40)
	_refresh_slots()
	previous_pause = get_tree().paused
	owns_pause = true
	get_tree().paused = true
	show()
	paper.play()
	(close_button if clue_mode or owned_keys.is_empty() else key_buttons[owned_keys[0]]).grab_focus()

func enter_key(index: int) -> void:
	if not visible or locked or clue_mode or not clue_owned or index not in owned_keys or entered.size()>=passkey.size():
		return
	reject_left = 0
	rejected_keys.clear()
	_input_devices.pulse("select")
	entered.append(index)
	stamp_left = STAMP_TIME if animate_feedback else 0
	select_sound.pitch_scale = 0.86 + entered.size()*0.11
	select_sound.play()
	if entered.size() == passkey.size():
		_check_sequence()
	else:
		_update_progress_caption()
		_refresh_slots()

func undo() -> void:
	if not locked and not entered.is_empty():
		entered.pop_back()
		stamp_left = 0
		_update_progress_caption()
		select_sound.pitch_scale = 0.8
		select_sound.play()
		_refresh_slots()

func _update_progress_caption() -> void:
	caption.add_theme_color_override("font_color",INK)
	if entered.is_empty():
		caption.text = "Place the keys in order."
	else:
		caption.text = "Place the remaining keys."

func _refresh_slots() -> void:
	for i in range(entry_labels.size()):
		var filled := not clue_mode and i<entered.size()
		entry_labels[i].visible = filled
		entry_labels[i].text = Keys.NAMES[entered[i]] if filled else ""
	undo_button.disabled = locked or entered.is_empty()
	ink_layer.queue_redraw()

func _check_sequence() -> void:
	if entered != passkey:
		_input_devices.pulse("error")
		caption.text = "Wrong order. Try again."
		caption.add_theme_color_override("font_color",Color("913d32"))
		if animate_feedback:
			rejected_keys = entered.duplicate()
			reject_left = REJECT_TIME
		entered.clear()
		stamp_left = 0
		lock_sound.stream = LOCK_REJECT
		lock_sound.pitch_scale = 0.86
		lock_sound.play()
		_refresh_slots()
	else:
		locked = true
		_input_devices.pulse("success")
		caption.text = "Unlocked."
		caption.add_theme_color_override("font_color",Keys.COLOURS[Keys.Element.PRITHVI])
		stamp_left = 0
		lock_sound.stream = LOCK_RELEASE
		lock_sound.pitch_scale = 0.72
		lock_sound.play()
		for button in key_buttons:
			button.disabled = true
		_refresh_slots()
		if animate_feedback:
			await get_tree().create_timer(UNLOCK_TIME).timeout
		close_book(true)
		solved.emit()

func close_book(force: bool = false) -> void:
	if (locked and not force) or not visible:
		return
	hide()
	reopen_hint.hide()
	for line in clue_lines:
		line.hide()
		line.text = ""
	if owns_pause:
		get_tree().paused = previous_pause
	owns_pause = false
	closed.emit()

func _input(event: InputEvent) -> void:
	if visible and not locked and _input_devices.accepts(event) and event is InputEventJoypadButton:
		if event.is_action_pressed("ui_cancel"): close_book()
		elif event.is_action_pressed("puzzle_undo"): undo()
		elif event.is_action_pressed("clue_book"):
			if clue_mode: close_book()
			elif clue_owned: clue_requested.emit()
		else: return
		get_viewport().set_input_as_handled()
		return
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1: enter_key(Keys.Element.AGNI)
		KEY_2: enter_key(Keys.Element.JAL)
		KEY_3: enter_key(Keys.Element.PRITHVI)
		KEY_4: enter_key(Keys.Element.VAYU)
		KEY_BACKSPACE: undo()
		KEY_TAB:
			if clue_mode: close_book()
			elif clue_owned and not locked: clue_requested.emit()
		KEY_ESCAPE:
			if not locked: close_book()
		_: return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:
		return
	if not clue_mode:
		for i in range(key_buttons.size()):
			var highlighted: bool = (key_buttons[i].has_focus() or (key_buttons[i].is_hovered() and not _input_devices.controller_active)) and not key_buttons[i].disabled
			var target_scale := 1.26 if highlighted else 1.0
			key_icons[i].scale = Vector2.ONE*move_toward(key_icons[i].scale.x,target_scale,delta*2.8)
	if stamp_left>0 or reject_left>0 or (locked and unlock_progress<1):
		stamp_left = maxf(0,stamp_left-delta)
		reject_left = maxf(0,reject_left-delta)
		unlock_progress = move_toward(unlock_progress,1,delta/UNLOCK_TIME) if locked else 0.0
		ink_layer.queue_redraw()

func _draw_ink() -> void:
	ink_layer.draw_line(Vector2(770,275),Vector2(945,275),BRONZE,1.5,true)
	ink_layer.draw_line(Vector2(975,275),Vector2(1150,275),BRONZE,1.5,true)
	ink_layer.draw_colored_polygon(PackedVector2Array([Vector2(960,269),Vector2(966,275),Vector2(960,281),Vector2(954,275)]),BRONZE)
	if clue_mode and clue_owned:
		for i in range(passkey.size()):
			var at := Vector2(860,401+i*105)
			_draw_key(at,passkey[i],72)
			if i<passkey.size()-1:
				ink_layer.draw_line(at+Vector2(0,38),at+Vector2(0,65),BRONZE,1.5,true)
				ink_layer.draw_polyline(PackedVector2Array([at+Vector2(-5,60),at+Vector2(0,66),at+Vector2(5,60)]),BRONZE,1.5,true)
	elif not clue_mode:
		_draw_lock()
		for button in key_buttons:
			if button.has_focus() and not button.disabled:
				ink_layer.draw_rect(button.get_rect().grow(5), Color(0.95, 0.77, 0.43, 0.25))
				ink_layer.draw_rect(button.get_rect().grow(5), Color("913d32"), false, 3.0)
	if close_button.has_focus() or (close_button.is_hovered() and not _input_devices.controller_active):
		ink_layer.draw_set_transform(close_button.get_rect().get_center(),0,Vector2(1,0.36))
		for radius: float in [69,58,47,37]:
			ink_layer.draw_circle(Vector2.ZERO,radius,Color(1.0,0.87,0.56,0.22),true,-1.0,true)
		ink_layer.draw_set_transform(Vector2.ZERO)

func _draw_key(at: Vector2,index: int,extent: float,tint: Color = Color.WHITE) -> void:
	var bounds := Rect2(at-Vector2.ONE*extent*0.5,Vector2.ONE*extent)
	ink_layer.draw_texture_rect(Keys.ICONS[index],bounds,false,tint)

func _draw_lock() -> void:
	var reject := reject_left/REJECT_TIME
	var shake := sin((1.0-reject)*TAU*3.0)*reject*14.0
	var center := LOCK_CENTER+Vector2(shake,0)
	var release := 1.0-pow(1.0-unlock_progress,3.0) if animate_feedback else float(locked)
	ink_layer.draw_set_transform(center+Vector2(-12,-28)*release,-0.24*release)
	var shackle := PackedVector2Array([Vector2(-62,-35),Vector2(-62,-72)])
	for i in range(1,24):
		shackle.append(Vector2(0,-72)+Vector2.from_angle(PI+PI*i/24.0)*62)
	shackle.append(Vector2(62,-72))
	shackle.append(Vector2(62,-35))
	ink_layer.draw_polyline(shackle,Color("3b302d"),18,true)
	ink_layer.draw_polyline(shackle,Color("967e62").lerp(Color("d9b477"),release),10,true)
	ink_layer.draw_polyline(shackle,Color("bc9f76").lerp(Color("f5d795"),release),3,true)
	ink_layer.draw_set_transform(Vector2.ZERO)
	var plate_size := Vector2(PLATE_WIDTH,LOCK_PLATE.get_height())
	var plate_tint := Color.WHITE.lerp(Color("ef9285"),reject*0.7).lerp(Color("ffdfaa"),release)
	ink_layer.draw_texture_rect(LOCK_PLATE,Rect2(center-plate_size*0.5,plate_size),false,plate_tint)

	var display_keys := rejected_keys if reject_left>0 else entered
	for i in range(passkey.size()):
		var at := center+Vector2((i-1.5)*SOCKET_SPACING,-12)
		var socket_tint := Color("918078")
		if i==entered.size() and not owned_keys.is_empty():
			socket_tint = Color("d7b483")
		if reject_left>0:
			socket_tint = socket_tint.lerp(Color("e97b69"),reject)
		elif locked:
			socket_tint = socket_tint.lerp(Color("f8d797"),release)
		ink_layer.draw_circle(at,34,Color("413936"),true,-1,true)
		ink_layer.draw_arc(at,34,0,TAU,32,socket_tint,2,true)
		if i<display_keys.size():
			var seating := stamp_left/STAMP_TIME if i==entered.size()-1 else 0.0
			var key_tint := Color(1,1,1,reject) if reject_left>0 else Color.WHITE
			_draw_key(at-Vector2(0,10*seating),display_keys[i],64+16*seating,key_tint)

func _exit_tree() -> void:
	if owns_pause:
		get_tree().paused = previous_pause

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
