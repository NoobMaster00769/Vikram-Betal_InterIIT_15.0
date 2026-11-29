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
@export_range(0.05, 0.5, 0.01) var rotation_duration := 0.30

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
const LEFT_CENTER := 525.0
const RIGHT_CENTER := 1395.0

var canvas: Control
var board_area: Control
var tile_nodes: Array[TextureRect] = []
var tile_steps: Array[int] = []
var tile_tweens: Array[Tween] = []
var cell_size := 0.0
var board_rect := Rect2(LEFT_CENTER - 270, 320, 540, 540)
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
var progress_label: Label
var feedback: Label
var puzzle_page: Control
var tile_overlay: Control
var book_image: TextureRect
var result_shade: ColorRect
var continue_button: Button
var progress_fill: ColorRect
var _selected_cell := Vector2i.ZERO
var _keyboard_selection := false
var _target_angles: Array[float] = []
var _glow: Array[float] = []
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
	board_area.grab_focus()


func _process(delta: float) -> void:
	var redraw := false
	for i in _glow.size():
		if _glow[i] <= 0: continue
		_glow[i] = maxf(0, _glow[i] - delta * 3.5)
		redraw = true
	if redraw and is_instance_valid(tile_overlay): tile_overlay.queue_redraw()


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
	book_image = _image(canvas, spread, Rect2(75, 30, 1770, 1020))
	book_image.stretch_mode = TextureRect.STRETCH_SCALE
	puzzle_page = Control.new()
	puzzle_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(puzzle_page)
	_label(puzzle_page, "NACHIKETA / THE PATTERN PAGE", Rect2(195, 126, 660, 32), 21, MUTED)
	heading = _label(puzzle_page, "The Mandala", Rect2(195, 163, 660, 78), 64, INK, true)
	_label(puzzle_page, "Restore the sacred pattern, one turn at a time.", Rect2(195, 245, 660, 38), 25, MUTED)
	_rule(Rect2(230, 300, 590, 1))
	board_area = Control.new()
	board_area.position = board_rect.position
	board_area.size = board_rect.size
	board_area.mouse_filter = Control.MOUSE_FILTER_STOP
	board_area.focus_mode = Control.FOCUS_ALL
	board_area.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	board_area.gui_input.connect(_on_board_input)
	board_area.mouse_exited.connect(func():
		_hover_cell = Vector2i(-1, -1)
		if is_instance_valid(tile_overlay): tile_overlay.queue_redraw())
	puzzle_page.add_child(board_area)
	progress_label = _label(puzzle_page, "", Rect2(255, 878, 540, 32), 25, INK)
	feedback = _label(puzzle_page, "Turn the fragments to restore the pattern.", Rect2(205, 920, 640, 30), 22, MUTED)
	var track := ColorRect.new()
	track.position = Vector2(255, 868)
	track.size = Vector2(540, 4)
	track.color = Color(GOLD, 0.35)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	puzzle_page.add_child(track)
	progress_fill = ColorRect.new()
	progress_fill.size = Vector2(0, 4)
	progress_fill.color = GREEN
	progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(progress_fill)
	_label(puzzle_page, "The art remembers its shape", Rect2(1070, 137, 650, 76), 54, INK, true)
	_label(puzzle_page, "Every fragment already has its place.", Rect2(1070, 220, 650, 38), 25, MUTED)
	_rule(Rect2(1100, 275, 590, 1))
	if show_reference_art and mandala_texture:
		reference_image = _image(puzzle_page, mandala_texture, Rect2(RIGHT_CENTER - 180, 320, 360, 360))
		reference_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_label(puzzle_page, "THE COMPLETE PATTERN", Rect2(1095, 699, 600, 32), 22, MUTED)
	else:
		_label(puzzle_page, "Follow each line into the next tile.", Rect2(1095, 440, 600, 70), 27, MUTED)
	_rule(Rect2(1150, 758, 490, 1))
	_label(puzzle_page, "Click to turn / right-click to turn back" if allow_counter_clockwise else "Click to turn a tile clockwise", Rect2(1080, 780, 630, 36), 24, GREEN)
	_label(puzzle_page, "Green corners mark aligned tiles.", Rect2(1080, 820, 630, 32), 24, GREEN)
	_label(puzzle_page, "Arrows select / E turns / Q turns back" if allow_counter_clockwise else "Arrows select / E turns clockwise", Rect2(1080, 860, 630, 30), 22, MUTED)
	_build_result_ui()


func _reduced_motion() -> bool:
	var prefs := get_node_or_null("/root/Preferences")
	return prefs != null and bool(prefs.get("values").get("reduced_motion", false))


func _prepare_source_region() -> void:
	var w := mandala_texture.get_width()
	var h := mandala_texture.get_height()
	var side := mini(w, h)
	# Use a centred square crop so every 90-degree tile rotation stays square.
	var left := (w - side) * 0.5
	var top := (h - side) * 0.5
	source_square = Rect2(left, top, side, side)
	cell_size = board_rect.size.x / float(grid_size)


func _build_tiles() -> void:
	for child in board_area.get_children():
		child.queue_free()
	tile_nodes.clear()
	tile_steps.clear()
	tile_tweens.clear()
	_target_angles.clear()
	_glow.clear()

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

			# Keep the rotating artwork inside its own fixed-size square.
			var tile_cell := Control.new()
			tile_cell.position = Vector2(x, y) * cell_size
			tile_cell.size = Vector2.ONE * cell_size
			tile_cell.clip_contents = true
			tile_cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			board_area.add_child(tile_cell)
			var tile := TextureRect.new()
			tile.texture = atlas
			tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tile.stretch_mode = TextureRect.STRETCH_SCALE
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tile.position = Vector2.ZERO
			tile.size = Vector2.ONE * cell_size
			tile.pivot_offset = Vector2.ONE * cell_size * 0.5
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile_cell.add_child(tile)
			tile_nodes.append(tile)
			tile_steps.append(0)
			tile_tweens.append(null)
			_target_angles.append(0.0)
			_glow.append(0.0)
	tile_overlay = Control.new()
	tile_overlay.size = board_area.size
	tile_overlay.z_index = 2
	tile_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_overlay.draw.connect(_draw_board_overlay)
	board_area.add_child(tile_overlay)
	tile_overlay.queue_redraw()


func _scramble() -> void:
	solved = false
	busy = false
	moves = 0
	for i in tile_nodes.size():
		var steps := _rng.randi_range(1, 3)
		tile_steps[i] = steps
		_target_angles[i] = deg_to_rad(steps * 90.0)
		tile_nodes[i].rotation = deg_to_rad(steps * 90.0)
	_update_progress()
	_set_feedback("Turn the fragments. Let the lines guide you.", MUTED)
	heading.text = "The Mandala"
	if is_instance_valid(result_panel):
		result_panel.hide()


func _on_board_input(event: InputEvent) -> void:
	if solved or busy: return
	if event is InputEventKey:
		if _handle_board_key(event): board_area.accept_event()
	elif event is InputEventMouseMotion:
		_hover_cell = _cell_from_position(event.position)
		_keyboard_selection = false
		tile_overlay.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var cell := _cell_from_position(event.position)
		if cell.x < 0: return
		_selected_cell = cell
		_keyboard_selection = false
		board_area.grab_focus()
		var index := cell.y * grid_size + cell.x
		if event.button_index == MOUSE_BUTTON_LEFT:
			_rotate_tile(index, 1)
			board_area.accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and allow_counter_clockwise:
			_rotate_tile(index, -1)
			board_area.accept_event()


func _handle_board_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo or solved: return false
	var step := Vector2i.ZERO
	match event.keycode:
		KEY_LEFT: step = Vector2i.LEFT
		KEY_RIGHT: step = Vector2i.RIGHT
		KEY_UP: step = Vector2i.UP
		KEY_DOWN: step = Vector2i.DOWN
		KEY_E, KEY_SPACE: _rotate_tile(_selected_cell.y * grid_size + _selected_cell.x, 1)
		KEY_Q:
			if allow_counter_clockwise: _rotate_tile(_selected_cell.y * grid_size + _selected_cell.x, -1)
		_: return false
	_selected_cell = Vector2i(clampi(_selected_cell.x + step.x, 0, grid_size - 1), clampi(_selected_cell.y + step.y, 0, grid_size - 1))
	_keyboard_selection = true
	tile_overlay.queue_redraw()
	return true


func _cell_from_position(pos: Vector2) -> Vector2i:
	if pos.x < 0 or pos.y < 0 or pos.x >= board_area.size.x or pos.y >= board_area.size.y:
		return Vector2i(-1, -1)
	return Vector2i(int(pos.x / cell_size), int(pos.y / cell_size))


func _rotate_tile(index: int, direction: int) -> void:
	if index < 0 or index >= tile_nodes.size() or busy or solved: return
	moves += 1
	tile_steps[index] = posmod(tile_steps[index] + direction, 4)
	_set_feedback("Tile aligned. The pattern is taking shape." if tile_steps[index] == 0 else "Follow the lines into the next tile.", GREEN if tile_steps[index] == 0 else MUTED)
	_target_angles[index] += direction * PI * 0.5
	var tile := tile_nodes[index]
	if tile_tweens[index] and tile_tweens[index].is_running(): tile_tweens[index].kill()
	if _reduced_motion():
		tile.rotation = _target_angles[index]
		tile.scale = Vector2.ONE
		_update_progress()
		_after_tile_turn(index)
		return
	var tween := create_tween()
	tile_tweens[index] = tween
	tile.z_index = 1
	_glow[index] = 1.0
	var turn_time := maxf(rotation_duration, 0.20)
	# Resist the initial push, accelerate through the turn, then seat with recoil.
	# Only the angle and ink change; the fixed cell clips the rotating artwork.
	var wind_up := tile.rotation - direction * deg_to_rad(3.0)
	var landing := _target_angles[index] + direction * deg_to_rad(3.0)
	var recoil := _target_angles[index] - direction * deg_to_rad(1.0)
	tween.tween_property(tile, "rotation", wind_up, 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(tile, "rotation", landing, turn_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(tile, "modulate", Color("ffe4b6"), turn_time)
	tween.tween_callback(func():
		_glow[index] = 1.0
		tile_overlay.queue_redraw())
	tween.tween_property(tile, "rotation", recoil, 0.055).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(tile, "rotation", _target_angles[index], 0.075).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(tile, "modulate", Color.WHITE, 0.075)
	tween.finished.connect(_after_tile_turn.bind(index))
	_update_progress()


func _after_tile_turn(index: int) -> void:
	tile_nodes[index].rotation = _target_angles[index]
	tile_nodes[index].z_index = 0
	tile_nodes[index].scale = Vector2.ONE
	tile_nodes[index].modulate = Color.WHITE
	_glow[index] = 0.0 if _reduced_motion() else 0.8
	_update_progress()
	if solved: return
	for tween in tile_tweens:
		if tween and tween.is_running(): return
	_check_win()


func _update_progress() -> void:
	correctly_oriented = 0
	for step in tile_steps:
		if step == 0:
			correctly_oriented += 1
	if is_instance_valid(progress_label):
		progress_label.text = "%d / %d tiles aligned   /   %d turns" % [correctly_oriented, tile_steps.size(), moves]
	if is_instance_valid(progress_fill): progress_fill.size.x = 540.0 * correctly_oriented / maxi(1, tile_steps.size())
	if is_instance_valid(tile_overlay): tile_overlay.queue_redraw()


func _check_win() -> void:
	if solved or tile_steps.is_empty(): return
	for tween in tile_tweens:
		if tween and tween.is_running(): return
	for step in tile_steps:
		if step != 0:
			return
	solved = true
	heading.text = "A pattern restored"
	_set_feedback("Every fragment has found its place.", GREEN)
	completed.emit()
	_show_result()


func _show_result() -> void:
	result_title.text = "The Mandala Is Whole"
	result_body.text = "The scattered pattern returns to harmony.\nThe way onward is revealed."
	result_shade.show()
	result_panel.show()
	continue_button.grab_focus()
	result_panel.modulate.a = 0.0
	create_tween().tween_property(result_panel, "modulate:a", 1.0, 0.28)


func _build_result_ui() -> void:
	result_shade = ColorRect.new()
	result_shade.size = Vector2(1920, 1080)
	result_shade.color = Color(0.055, 0.07, 0.10, 0.62)
	result_shade.hide()
	result_shade.z_index = 20
	canvas.add_child(result_shade)
	result_panel = PanelContainer.new()
	result_panel.position = Vector2(620, 370)
	result_panel.size = Vector2(680, 300)
	result_panel.add_theme_stylebox_override("panel", _panel_style(Color("f0c99b"), BRONZE, 3, 10, 22))
	result_panel.hide()
	result_panel.z_index = 21
	canvas.add_child(result_panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	result_panel.add_child(box)

	result_title = _label(box, "", Rect2(0, 0, 630, 65), 48, INK, true)
	result_body = _label(box, "", Rect2(0, 0, 630, 90), 25, MUTED)
	continue_button = _button(box, "Continue", Rect2(0, 0, 220, 48), close_book)
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _draw_board_overlay() -> void:
	var full := Rect2(Vector2.ZERO, board_area.size)
	tile_overlay.draw_rect(full.grow(5.0), Color("8f6242"), false, 9.0)
	tile_overlay.draw_rect(full.grow(6.0), Color("d2ad82"), false, 3.0)
	for y in range(grid_size):
		for x in range(grid_size):
			var r := Rect2(Vector2(x, y) * cell_size, Vector2.ONE * cell_size)
			tile_overlay.draw_rect(r, Color(0.95, 0.82, 0.62, 0.18), false, 1.0)
			var index := y * grid_size + x
			if not solved and _glow[index] > 0:
				var pulse := GREEN if tile_steps[index] == 0 else Color("fff0ce")
				tile_overlay.draw_rect(r.grow(-3), Color(pulse, _glow[index]), false, 3)
				if tile_steps[index] == 0:
					var center := r.get_center()
					var radius := cell_size * (0.28 + (1.0 - _glow[index]) * 0.18)
					for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
						tile_overlay.draw_line(center + direction * radius, center + direction * (radius + 6), Color(pulse, _glow[index]), 2)
	if not solved:
		for i in tile_steps.size():
			if tile_steps[i] != 0: continue
			var at := Vector2(i % grid_size, floori(float(i) / grid_size)) * cell_size + Vector2(5, 5)
			tile_overlay.draw_line(at, at + Vector2(14, 0), GREEN, 3)
			tile_overlay.draw_line(at, at + Vector2(0, 14), GREEN, 3)
		var selected := _selected_cell if _keyboard_selection else _hover_cell
		if selected.x >= 0:
			var r := Rect2(Vector2(selected) * cell_size, Vector2.ONE * cell_size)
			tile_overlay.draw_rect(r.grow(-3.0), Color("fff0ce"), false, 3.0)
	tile_overlay.draw_rect(full, Color("6d4930"), false, 3.0)


func _set_feedback(message: String, color: Color) -> void:
	if is_instance_valid(feedback):
		feedback.text = message
		feedback.add_theme_color_override("font_color", color)


func _rule(bounds: Rect2, ornament: bool = true, parent: Control = null) -> void:
	var rule := Control.new()
	rule.position = bounds.position
	rule.size = bounds.size
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(puzzle_page if parent == null else parent).add_child(rule)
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
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
		elif _handle_board_key(event):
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
