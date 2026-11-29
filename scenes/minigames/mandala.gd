extends Control
## Nachiketa's Mandala Trial
## Rotate every square tile until the complete mandala is restored.
## The book presentation follows the Listening Page typography and palette.

signal completed
signal exit_requested

@export_group("Puzzle")
@export var mandala_texture: Texture2D
@export_range(3, 8, 1) var grid_size: int = 5
@export var scramble_on_start := true
@export var allow_counter_clockwise := true
@export var show_reference_art := true
@export_range(0.05, 0.5, 0.01) var rotation_duration := 0.16

@export_group("Level Integration")
@export var pause_level_while_open := true
@export_enum("Resume Level", "Keep Level Paused", "Return To Menu") var close_behavior := 0
@export var return_to_menu_scene: PackedScene

const INK := Color("302735")
const MUTED := Color("655143")
const RED := Color("913d32")
const GREEN := Color("385b4b")
const GOLD := Color("9c7454")
const BRONZE := Color("a5815c")
const PAPER := Color("dec096")
const NAVY := Color("0e1423")
const FONT: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const BOOK: Texture2D = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Open/4.png")
const BOOK_REGION := Rect2(112, 172, 672, 428)

var canvas: Control
var board_area: Control
var tile_nodes: Array[TextureRect] = []
var tile_steps: Array[int] = []
var tile_tweens: Array[Tween] = []
var cell_size := 0.0
var board_rect := Rect2(220, 320, 540, 540)
var source_square := Rect2()
var moves := 0
var correctly_oriented := 0
var solved := false
var busy := false
var _was_tree_paused := false
var _closed := false
var _hover_cell := Vector2i(-1, -1)
var _rng := RandomNumberGenerator.new()

var heading: Label
var status: Label
var progress_label: Label
var move_label: Label
var feedback: Label
var primary_button: Button
var shuffle_button: Button
var reference_image: TextureRect
var result_panel: PanelContainer
var result_title: Label
var result_body: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_tree_paused = get_tree().paused
	if pause_level_while_open:
		get_tree().paused = true

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()

	canvas = Control.new()
	canvas.size = Vector2(1920, 1080)
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)

	resized.connect(_fit_canvas)
	_fit_canvas()
	_build_book_ui()

	if not mandala_texture:
		push_error("MandalaTrial: assign Mandala Texture in the Inspector.")
		_set_feedback("Assign the mandala image in the Inspector.", RED)
		return

	_prepare_source_region()
	_build_tiles()
	if scramble_on_start:
		_scramble()
	else:
		_update_progress()
	primary_button.grab_focus()


func _fit_canvas() -> void:
	if not is_instance_valid(canvas):
		return
	var factor := minf(size.x / 1920.0, size.y / 1080.0)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - Vector2(1920, 1080) * factor) * 0.5


func _build_book_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.size = Vector2(1920, 1080)
	backdrop.color = NAVY
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(backdrop)

	var spread := AtlasTexture.new()
	spread.atlas = BOOK
	spread.region = BOOK_REGION
	var book := _image(canvas, spread, Rect2(75, 30, 1770, 1020))
	book.stretch_mode = TextureRect.STRETCH_SCALE

	_label(canvas, "N A C H I K E T A   /   THE PATTERN PAGE",
			Rect2(175, 126, 660, 32), 21, MUTED)
	heading = _label(canvas, "The Mandala",
			Rect2(175, 163, 660, 78), 64, INK, true)
	_label(canvas, "Restore the sacred pattern, one turn at a time.",
			Rect2(175, 245, 660, 38), 25, MUTED)
	_rule(Rect2(210, 300, 590, 1))

	board_area = Control.new()
	board_area.position = board_rect.position
	board_area.size = board_rect.size
	board_area.mouse_filter = Control.MOUSE_FILTER_STOP
	board_area.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	board_area.draw.connect(_draw_board_overlay)
	board_area.gui_input.connect(_on_board_input)
	canvas.add_child(board_area)

	progress_label = _label(canvas, "0 / 25 tiles aligned",
			Rect2(185, 878, 360, 34), 24, INK)
	move_label = _label(canvas, "TURNS  0",
			Rect2(555, 878, 250, 34), 24, MUTED)
	feedback = _label(canvas, "Turn each tile until its pattern joins the surrounding art.",
			Rect2(175, 918, 665, 42), 22, MUTED)

	_label(canvas, "The art remembers its shape",
			Rect2(1045, 137, 650, 76), 60, INK, true)
	_label(canvas, "Reassemble the image hidden in these fragments.",
			Rect2(1050, 220, 650, 38), 25, MUTED)
	_rule(Rect2(1080, 275, 590, 1))

	_label(canvas, "I.  THE PATTERN",
			Rect2(1070, 305, 600, 40), 30, INK, true)
	if show_reference_art and mandala_texture:
		reference_image = _image(canvas, mandala_texture, Rect2(1205, 360, 300, 300))
		reference_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		reference_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_label(canvas, "A glimpse of the whole mandala",
				Rect2(1110, 667, 490, 30), 20, MUTED)
	else:
		_label(canvas, "Trust the lines. Match each edge to its neighbours.",
				Rect2(1110, 410, 490, 70), 24, MUTED)

	_rule(Rect2(1080, 720, 590, 1))
	_label(canvas, "II.  HOW TO RESTORE IT",
			Rect2(1070, 742, 600, 42), 31, INK, true)
	_label(canvas, "LEFT CLICK     Turn a tile clockwise",
			Rect2(1090, 795, 560, 34), 23, GREEN)
	_label(canvas, "RIGHT CLICK   Turn it counter-clockwise",
			Rect2(1090, 835, 560, 34), 23, GREEN)
	_label(canvas, "Every tile turns in quarter-turns. Align all 25.",
			Rect2(1090, 875, 560, 34), 21, MUTED)

	primary_button = _button(canvas, "Shuffle again", Rect2(1170, 925, 210, 42), _on_shuffle)
	shuffle_button = _button(canvas, "Close the page [Esc]", Rect2(1400, 925, 250, 42), close_book)

	_build_result_ui()


func _prepare_source_region() -> void:
	var w := mandala_texture.get_width()
	var h := mandala_texture.get_height()
	var side := mini(w, h)
	# Use a centred square crop so every 90-degree tile rotation stays square.
	var left := (w - side) * 0.5
	var top := (h - side) * 0.5
	source_square = Rect2(left, top, side, side)
	if w % grid_size != 0 or h % grid_size != 0:
		push_warning("MandalaTrial: texture dimensions are not evenly divisible by grid size; tiles will use a centred square crop.")
	cell_size = board_rect.size.x / float(grid_size)


func _build_tiles() -> void:
	for child in board_area.get_children():
		child.queue_free()
	tile_nodes.clear()
	tile_steps.clear()
	tile_tweens.clear()

	var source_cell := source_square.size.x / float(grid_size)
	for y in range(grid_size):
		for x in range(grid_size):
			var atlas := AtlasTexture.new()
			atlas.atlas = mandala_texture
			atlas.region = Rect2(
				source_square.position.x + x * source_cell,
				source_square.position.y + y * source_cell,
				source_cell,
				source_cell
			)

			var tile := TextureRect.new()
			tile.texture = atlas
			tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tile.stretch_mode = TextureRect.STRETCH_SCALE
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tile.position = Vector2(x, y) * cell_size
			tile.size = Vector2.ONE * cell_size
			tile.pivot_offset = Vector2.ONE * cell_size * 0.5
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			board_area.add_child(tile)
			tile_nodes.append(tile)
			tile_steps.append(0)
			tile_tweens.append(null)
	board_area.queue_redraw()


func _scramble() -> void:
	solved = false
	busy = false
	moves = 0
	for i in tile_nodes.size():
		var steps := _rng.randi_range(1, 3)
		tile_steps[i] = steps
		tile_nodes[i].rotation = deg_to_rad(steps * 90.0)
	_update_progress()
	_set_feedback("The pattern is scattered. Turn the fragments to restore it.", MUTED)
	heading.text = "The Mandala"
	primary_button.text = "Shuffle again"
	if is_instance_valid(result_panel):
		result_panel.hide()


func _on_shuffle() -> void:
	if busy:
		return
	_scramble()


func _on_board_input(event: InputEvent) -> void:
	if solved or busy:
		return
	if event is InputEventMouseMotion:
		var cell := _cell_from_position(event.position)
		if cell != _hover_cell:
			_hover_cell = cell
			board_area.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var cell := _cell_from_position(event.position)
		if cell.x < 0:
			return
		var index := cell.y * grid_size + cell.x
		if event.button_index == MOUSE_BUTTON_LEFT:
			_rotate_tile(index, 1)
			board_area.accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and allow_counter_clockwise:
			_rotate_tile(index, -1)
			board_area.accept_event()


func _cell_from_position(pos: Vector2) -> Vector2i:
	if pos.x < 0 or pos.y < 0 or pos.x >= board_area.size.x or pos.y >= board_area.size.y:
		return Vector2i(-1, -1)
	return Vector2i(int(pos.x / cell_size), int(pos.y / cell_size))


func _rotate_tile(index: int, direction: int) -> void:
	if index < 0 or index >= tile_nodes.size() or busy:
		return
	moves += 1
	tile_steps[index] = posmod(tile_steps[index] + direction, 4)

	var tile := tile_nodes[index]
	if tile_tweens[index] and tile_tweens[index].is_running():
		tile_tweens[index].kill()
	var target_angle := deg_to_rad(float(tile_steps[index]) * 90.0)
	# Animate the shortest visible quarter-turn, while storing the true orientation.
	var current_angle := tile.rotation
	var delta_angle := target_angle - fposmod(current_angle, TAU)
	if direction > 0:
		delta_angle = PI * 0.5
	else:
		delta_angle = -PI * 0.5
	var tween := create_tween()
	tile_tweens[index] = tween
	tile.modulate = Color("fff0ce")
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(tile, "rotation", current_angle + delta_angle, rotation_duration)
	tween.parallel().tween_property(tile, "modulate", Color.WHITE, rotation_duration * 1.25)
	tween.parallel().tween_property(tile, "scale", Vector2(1.045, 1.045), rotation_duration * 0.45)
	tween.tween_property(tile, "scale", Vector2.ONE, rotation_duration * 0.55)
	tween.finished.connect(_after_tile_turn)
	_update_progress()


func _after_tile_turn() -> void:
	if solved:
		return
	_check_win()


func _update_progress() -> void:
	correctly_oriented = 0
	for step in tile_steps:
		if step == 0:
			correctly_oriented += 1
	for i in tile_nodes.size():
		if tile_steps[i] == 0:
			tile_nodes[i].modulate = Color("f3e2c5")
		elif not (tile_tweens.size() > i and tile_tweens[i] and tile_tweens[i].is_running()):
			tile_nodes[i].modulate = Color.WHITE
	if is_instance_valid(progress_label):
		progress_label.text = "%d / %d tiles aligned" % [correctly_oriented, tile_steps.size()]
	if is_instance_valid(move_label):
		move_label.text = "TURNS  %d" % moves


func _check_win() -> void:
	for step in tile_steps:
		if step != 0:
			return
	solved = true
	heading.text = "A pattern restored"
	_set_feedback("Every fragment has found its place.", GREEN)
	primary_button.text = "Play again"
	completed.emit()
	_show_result()


func _show_result() -> void:
	result_title.text = "The Mandala Is Whole"
	result_body.text = "The scattered pattern returns to harmony.\\nThe way onward is revealed."
	result_panel.show()
	result_panel.modulate.a = 0.0
	create_tween().tween_property(result_panel, "modulate:a", 1.0, 0.28)


func _build_result_ui() -> void:
	result_panel = PanelContainer.new()
	result_panel.position = Vector2(620, 370)
	result_panel.size = Vector2(680, 300)
	result_panel.add_theme_stylebox_override("panel", _panel_style(Color("f0c99b"), BRONZE, 3, 10, 22))
	result_panel.hide()
	canvas.add_child(result_panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	result_panel.add_child(box)

	result_title = _label(box, "", Rect2(0, 0, 630, 65), 48, INK, true)
	result_body = _label(box, "", Rect2(0, 0, 630, 90), 25, MUTED)
	var done := _button(box, "Continue", Rect2(0, 0, 220, 48), close_book)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _draw_board_overlay() -> void:
	var full := Rect2(Vector2.ZERO, board_area.size)
	board_area.draw_rect(full.grow(9.0), Color("8f6242"))
	board_area.draw_rect(full.grow(6.0), Color("d2ad82"), false, 3.0)
	for y in range(grid_size):
		for x in range(grid_size):
			var r := Rect2(Vector2(x, y) * cell_size, Vector2.ONE * cell_size)
			board_area.draw_rect(r, Color(0.95, 0.82, 0.62, 0.08), false, 1.0)
	if _hover_cell.x >= 0 and not solved:
		var r := Rect2(Vector2(_hover_cell) * cell_size, Vector2.ONE * cell_size)
		board_area.draw_rect(r.grow(-3.0), Color("fff0ce"), false, 3.0)
	board_area.draw_rect(full, Color("6d4930"), false, 3.0)


func _set_feedback(message: String, color: Color) -> void:
	if is_instance_valid(feedback):
		feedback.text = message
		feedback.add_theme_color_override("font_color", color)


func _rule(bounds: Rect2, ornament: bool = true) -> void:
	var rule := Control.new()
	rule.position = bounds.position
	rule.size = bounds.size
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(rule)
	rule.draw.connect(func():
		var w := bounds.size.x
		rule.draw_line(Vector2.ZERO, Vector2(w, 0), GOLD, 1.0)
		if ornament:
			var center := Vector2(w * 0.5, 0)
			rule.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-6, 0), center + Vector2(0, -5),
				center + Vector2(6, 0), center + Vector2(0, 5)
			]), GOLD)
	)


func _label(parent: Node, text: String, bounds: Rect2, font_size: int,
		color: Color, title: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.position = bounds.position
	label.size = bounds.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", TITLE if title else FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, bounds: Rect2, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = bounds.position
	button.size = bounds.size
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", RED)
	button.add_theme_color_override("font_focus_color", RED)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := _panel_style(Color.TRANSPARENT, BRONZE, 1, 3, 5)
		style.border_width_bottom = 1
		if state in ["hover", "focus", "pressed"]:
			style.border_color = RED
			style.border_width_bottom = 2
		if state == "pressed":
			style.bg_color = Color("805b3217")
		button.add_theme_stylebox_override(state, style)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _image(parent: Node, texture: Texture2D, bounds: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = texture
	image.position = bounds.position
	image.size = bounds.size
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image


func _panel_style(fill: Color, border: Color, width: int, radius: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_book()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R and not busy and not solved:
			_scramble()
			get_viewport().set_input_as_handled()


func close_book() -> void:
	if _closed:
		return
	_closed = true
	match close_behavior:
		0: # Resume the exact host-level pause state from when the book opened.
			if pause_level_while_open:
				get_tree().paused = _was_tree_paused
		1:
			get_tree().paused = true
		2:
			get_tree().paused = false
			if return_to_menu_scene:
				get_tree().change_scene_to_packed(return_to_menu_scene)
				return
			push_warning("MandalaTrial: assign Return To Menu Scene in the Inspector.")
			exit_requested.emit()
			queue_free()
			return
	exit_requested.emit()
	queue_free()
