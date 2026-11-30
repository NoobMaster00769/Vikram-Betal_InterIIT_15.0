extends Control
signal closed
signal solved
signal clue_requested
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const PAPER = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Paper Pack/Sprites/Paper/0.png")
const INK = Color("302735")
const BRONZE = Color("9c7454")
const NAMES: Array[String] = ["Crimson", "Indigo", "Jade", "Gold"]
const COLOURS: Array[Color] = [Color("a34539"),Color("40588c"),Color("48745a"),Color("8b631f")]
const CODE: Array[int] = [3,0,2,1]
@export var animate_feedback: bool = true
var entered: Array[int] = []
var slots: Array[Label] = []
var clue_lines: Array[Label] = []
var colour_buttons: Array[Button] = []
var caption: Label
var heading: Label
var hint: Label
var confirm: Button
var undo_button: Button
var close_button: Button
var page_button: Button
var paper_image: TextureRect
var page_title: Label
var colour_labels: Array[Label] = []
var previous_pause: bool = false
var owns_pause: bool = false
var clue_owned: bool = false
var clue_mode: bool = false
var locked: bool = false
var paper := AudioStreamPlayer.new()
var select_sound := AudioStreamPlayer.new()
var ink_layer := Control.new()
var stamp_left: float = 0
var unlock_progress: float = 0

func _ready() -> void:
	name = "CastleColourBook"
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
	page_title = _label("Stolen seals",Rect2(685,170,550,85),52,true)
	page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading = page_title
	for i: int in range(4):
		clue_lines.append(_label("",Rect2(935,360+i*125,265,75),32))
	hint = _label("",Rect2(725,575,470,140),28)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i: int in range(4):
		slots.append(_label("",Rect2(775+i*110,435,40,40),22))
	for i: int in range(4):
		var button := _button("",Rect2(765+(i%2)*230,520+(i/2)*130,160,110))
		button.tooltip_text = "%d · %s" % [i+1,NAMES[i]]
		button.accessibility_name = NAMES[i]
		button.pressed.connect(enter_colour.bind(i))
		var label := _label(NAMES[i],Rect2(745+(i%2)*230,625+(i/2)*130,200,40),25)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color",COLOURS[i])
		colour_labels.append(label)
		colour_buttons.append(button)
	caption = _label("",Rect2(685,810,550,40),25)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm = _button("Unlock",Rect2(730,855,220,50))
	confirm.pressed.connect(submit)
	undo_button = _button("Undo",Rect2(1030,855,200,50))
	undo_button.pressed.connect(undo)
	close_button = _button("Close",Rect2(850,900,220,55))
	close_button.pressed.connect(close_book)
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

func _button(value: String,rect: Rect2) -> Button:
	var button := Button.new()
	button.text = value
	button.position = rect.position
	button.size = rect.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",FONT)
	button.add_theme_font_size_override("font_size",30)
	for state: String in ["normal","hover","pressed","focus","disabled"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	button.add_theme_color_override("font_color",INK)
	for state: String in ["hover","pressed","focus"]:
		button.add_theme_color_override("font_"+state+"_color",Color("913d32"))
	for event: String in ["mouse_entered","mouse_exited","focus_entered","focus_exited"]:
		button.connect(event,ink_layer.queue_redraw)
	add_child(button)
	return button

func present(as_clue: bool,has_page: bool) -> void:
	clue_mode = as_clue
	clue_owned = has_page
	locked = false
	unlock_progress = 0
	stamp_left = 0
	entered.clear()
	for i: int in range(4):
		clue_lines[i].visible = clue_mode
		clue_lines[i].text = NAMES[CODE[i]] if clue_owned else ""
		clue_lines[i].add_theme_color_override("font_color",COLOURS[CODE[i]])
	hint.text = ""
	page_title.text = "Stolen seals" if clue_mode else "The gate"
	paper_image.position = Vector2(620,70) if clue_mode else Vector2(500,40)
	paper_image.size = Vector2(680,940) if clue_mode else Vector2(920,1000)
	caption.text = ""
	caption.visible = not clue_mode
	caption.add_theme_color_override("font_color",INK)
	for button: Button in colour_buttons:
		button.visible = not clue_mode
	for label: Label in colour_labels:
		label.visible = not clue_mode
	page_button.visible = not clue_mode and clue_owned
	confirm.visible = not clue_mode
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
	(close_button if clue_mode else colour_buttons[0]).grab_focus()

func enter_colour(index: int) -> void:
	if locked or clue_mode or entered.size()>=4:
		return
	entered.append(index)
	stamp_left = 0.28 if animate_feedback else 0
	caption.text = ""
	select_sound.play()
	_refresh_slots()

func undo() -> void:
	if not locked and not entered.is_empty():
		entered.pop_back()
		_refresh_slots()

func _refresh_slots() -> void:
	ink_layer.queue_redraw()

func submit() -> void:
	if locked or clue_mode:
		return
	caption.add_theme_color_override("font_color",Color("913d32"))
	if not clue_owned:
		caption.text = "Find the page first."
	elif entered.size()!=4:
		caption.text = "Four seals."
	elif entered!=CODE:
		caption.text = "Wrong order — try again."
		entered.clear()
		_refresh_slots()
	else:
		locked = true
		caption.text = "Unlocked."
		caption.add_theme_color_override("font_color",COLOURS[2])
		paper.play()
		ink_layer.queue_redraw()
		await get_tree().create_timer(0.8).timeout
		close_book(true)
		solved.emit()

func close_book(force: bool = false) -> void:
	if (locked and not force) or not visible:
		return
	hide()
	if owns_pause:
		get_tree().paused = previous_pause
	owns_pause = false
	closed.emit()

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1: enter_colour(0)
		KEY_2: enter_colour(1)
		KEY_3: enter_colour(2)
		KEY_4: enter_colour(3)
		KEY_BACKSPACE: undo()
		KEY_ENTER: submit()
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
	if stamp_left>0 or (locked and unlock_progress<1):
		stamp_left = maxf(0,stamp_left-delta)
		unlock_progress = move_toward(unlock_progress,1,delta*2.5) if locked else 0.0
		ink_layer.queue_redraw()

func _draw_ink() -> void:
	for x: float in [960]:
		ink_layer.draw_line(Vector2(x-190,275),Vector2(x-15,275),BRONZE,1.5,true)
		ink_layer.draw_line(Vector2(x+15,275),Vector2(x+190,275),BRONZE,1.5,true)
		ink_layer.draw_colored_polygon(PackedVector2Array([Vector2(x,269),Vector2(x+6,275),Vector2(x,281),Vector2(x-6,275)]),BRONZE)
	if clue_mode and clue_owned:
		for i: int in range(4):
			var at := Vector2(860,397+i*125)
			_seal(at,CODE[i],1.0,false)
			if i<3:
				ink_layer.draw_line(at+Vector2(0,45),at+Vector2(0,72),BRONZE,1.4,true)
				ink_layer.draw_polyline(PackedVector2Array([at+Vector2(-5,67),at+Vector2(0,73),at+Vector2(5,67)]),BRONZE,1.4,true)
	if not clue_mode:
		_draw_lock(Vector2(960,430),1.0)
	if not clue_mode:
		for i: int in range(4):
			var at := Vector2(795+i*110,455)
			if i<entered.size():
				_seal(at,entered[i],0.59,false)
				if i==entered.size()-1 and stamp_left>0:
					var progress := 1.0-stamp_left/0.28
					ink_layer.draw_arc(at,28+progress*12,0,TAU,32,Color(COLOURS[entered[i]],(1-progress)*0.5),2,true)
			else:
				ink_layer.draw_arc(at,24,0,TAU,36,Color(BRONZE,0.6),1.2,true)
		for i: int in range(4):
			_seal(colour_buttons[i].get_rect().get_center(),i,1.15,colour_buttons[i].is_hovered() or colour_buttons[i].has_focus())
	for button: Button in [confirm,undo_button,close_button]:
		if button.visible and (button.is_hovered() or button.has_focus()):
			var rect := button.get_rect()
			ink_layer.draw_line(rect.position+Vector2(35,rect.size.y-6),rect.end-Vector2(35,6),Color("913d32"),1.4,true)

func _draw_lock(at: Vector2,scale_factor: float) -> void:
	ink_layer.draw_set_transform(at,0,Vector2.ONE*scale_factor)
	var lift := unlock_progress*25 if animate_feedback else (25.0 if locked else 0.0)
	var metal := COLOURS[2] if locked else BRONZE
	# Hand-inked shackle and a long brass plate for the four seal sockets.
	ink_layer.draw_arc(Vector2(0,-84-lift),62,PI,TAU,32,metal,4,true)
	ink_layer.draw_line(Vector2(-62,-84-lift),Vector2(-62,-40-lift),metal,4,true)
	ink_layer.draw_line(Vector2(62,-84-lift),Vector2(62,-40-lift),metal,4,true)
	var plate := PackedVector2Array([Vector2(-205,-35),Vector2(-189,-48),Vector2(189,-48),Vector2(205,-35),Vector2(205,60),Vector2(190,73),Vector2(-190,73),Vector2(-205,60)])
	ink_layer.draw_colored_polygon(plate,Color(metal,0.07))
	ink_layer.draw_polyline(plate+PackedVector2Array([plate[0]]),metal,2,true)
	for x: float in [-190,190]:
		for y: float in [-30,55]:
			ink_layer.draw_circle(Vector2(x,y),2.5,metal)
	if clue_mode:
		ink_layer.draw_circle(Vector2(0,3),11,metal)
		ink_layer.draw_colored_polygon(PackedVector2Array([Vector2(-5,9),Vector2(5,9),Vector2(10,35),Vector2(-10,35)]),metal)
	ink_layer.draw_set_transform(Vector2.ZERO)

func _seal(at: Vector2,index: int,scale_factor: float,highlight: bool) -> void:
	ink_layer.draw_set_transform(at,0,Vector2.ONE*scale_factor)
	var colour := COLOURS[index]
	var edge := PackedVector2Array()
	for i: int in range(25):
		var angle := TAU*i/24.0
		edge.append(Vector2(cos(angle),sin(angle))*(37+sin(i*2.3)*1.8))
	ink_layer.draw_colored_polygon(edge,Color(colour,0.13 if not highlight else 0.24))
	ink_layer.draw_polyline(edge,Color(colour,0.75),1.5,true)
	ink_layer.draw_arc(Vector2.ZERO,32,0,TAU,40,Color(colour,0.45),1,true)
	if highlight:
		ink_layer.draw_arc(Vector2.ZERO,42,-0.45,PI*1.2,32,colour,1.6,true)
	match index:
		0: # Flame.
			ink_layer.draw_colored_polygon(PackedVector2Array([Vector2(0,-24),Vector2(5,-9),Vector2(13,-15),Vector2(20,4),Vector2(14,19),Vector2(0,24),Vector2(-15,17),Vector2(-20,3),Vector2(-10,-13),Vector2(-9,2)]),colour)
			ink_layer.draw_polyline(PackedVector2Array([Vector2(-4,15),Vector2(1,3),Vector2(5,14)]),Color("dfb78c"),2.5,true)
		1: # Crescent and a star.
			ink_layer.draw_arc(Vector2(-2,-1),21,0.7,TAU-0.7,32,colour,5,true)
			ink_layer.draw_colored_polygon(PackedVector2Array([Vector2(15,-14),Vector2(18,-6),Vector2(25,-3),Vector2(18,0),Vector2(15,8),Vector2(12,0),Vector2(5,-3),Vector2(12,-6)]),colour)
		2: # Leaf.
			ink_layer.draw_colored_polygon(PackedVector2Array([Vector2(0,-24),Vector2(15,-11),Vector2(18,4),Vector2(12,17),Vector2(0,24),Vector2(-12,17),Vector2(-18,4),Vector2(-15,-11)]),colour)
			ink_layer.draw_line(Vector2(0,-15),Vector2(0,27),Color("dfb78c"),2,true)
			for y: float in [-5,5,15]:
				ink_layer.draw_line(Vector2(0,y),Vector2(-9,y-8),Color("dfb78c"),1.5,true)
		3: # Sun.
			ink_layer.draw_circle(Vector2.ZERO,13,colour)
			for i: int in range(8):
				var direction := Vector2.from_angle(TAU*i/8.0)
				ink_layer.draw_line(direction*18,direction*26,colour,3,true)
	ink_layer.draw_set_transform(Vector2.ZERO)

func _exit_tree() -> void:
	if owns_pause:
		get_tree().paused = previous_pause
