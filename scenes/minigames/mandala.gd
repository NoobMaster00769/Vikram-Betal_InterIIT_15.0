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
const MATCH_GLOW := Color("ffc35c")
const MATCH_GLOW_DURATION := 0.55
const SOLVED_GLOW_REST := 0.55
const TURN_SOUND: AudioStream = preload("res://assets/minigames/mandala/mandala-marble-slide.wav")
const MATCH_SOUND: AudioStream = preload("res://assets/minigames/mandala/mandala-marble-slide-tock.wav")
const TOCK_START := 0.29
const GOLD := Color("9c7454")
const BRONZE := Color("a5815c")
const PAPER := Color("dec096")
const NAVY := Color("0e1423")
const FONT: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const BOOK: Texture2D = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Open/4.png")
const BOOK_REGION := Rect2(112, 172, 672, 428)
const OPENING = preload("res://scripts/minigames/book_opening.gd")
const CLOSING = preload("res://scripts/minigames/book_closing.gd")
const BOOKMARK: Texture2D = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Paper Pack/Sprites/Content/Bookmarks/1.png")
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
var correctly_oriented := 0
var solved := false
var busy := false
var _was_tree_paused := false
var _closed := false
var _hover_cell := Vector2i(-1, -1)
var _rng := RandomNumberGenerator.new()

var heading: Label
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
var _glow_texture: GradientTexture2D
var _solved_glow := 0.0
var _turn_audio: Array[AudioStreamPlayer] = []
var _page_turn_audio: AudioStreamPlayer
var reference_image: TextureRect
var result_panel: PanelContainer
var result_title: Label
var result_body: Label
var heritage_page: Control
var reference_page: Control
var reference_open: bool = false
var page_tabs: Array[Button] = []
var _page_turning := false
var _page_flip: TextureRect
var _flip_frames := {}


var show_level_behind := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pausable_minigame")
	var thunder := get_node_or_null("/root/ThunderAmbience")
	if thunder != null:
		thunder.suspend_for_minigame(self)
	_was_tree_paused = get_tree().paused
	if pause_level_while_open:
		get_tree().paused = true

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()
	_page_turn_audio = AudioStreamPlayer.new()
	_page_turn_audio.stream = preload("res://assets/menu/sounds/paper.wav")
	_page_turn_audio.volume_db = -8.0
	add_child(_page_turn_audio)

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
	_build_glow_texture()
	_build_tiles()
	if scramble_on_start:
		_scramble()
	else:
		_update_progress()
	board_area.grab_focus()
	var opening := OPENING.new()
	opening.show_level_behind = show_level_behind
	add_child(opening)


func _process(delta: float) -> void:
	_stick_wait = maxf(0, _stick_wait - delta)
	if is_instance_valid(board_area) and board_area.has_focus() and _input_devices.controller_active and not solved and not busy and not _closed and _stick_wait <= 0:
		var step := Vector2i(int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left")), int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up")))
		if step != Vector2i.ZERO:
			_selected_cell = Vector2i(clampi(_selected_cell.x + step.x, 0, grid_size - 1), clampi(_selected_cell.y + step.y, 0, grid_size - 1))
			_keyboard_selection = true
			_stick_wait = 0.19
			tile_overlay.queue_redraw()
	var redraw := false
	for i in _glow.size():
		if _glow[i] <= 0: continue
		_glow[i] = maxf(0, _glow[i] - delta / MATCH_GLOW_DURATION)
		redraw = true
	if _solved_glow > SOLVED_GLOW_REST:
		_solved_glow = maxf(SOLVED_GLOW_REST, _solved_glow - delta * 0.55)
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
	backdrop.color = OPENING.LEVEL_TINT if show_level_behind else NAVY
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
	#_label(puzzle_page, "NACHIKETA / THE PATTERN PAGE", Rect2(195, 126, 660, 32), 21, MUTED)
	heading = _label(puzzle_page, "The Mandala", Rect2(195, 163, 660, 78), 64, INK, true)
	_rule(Rect2(230, 250, 590, 1))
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
	feedback = _label(puzzle_page, "", Rect2(205, 920, 640, 30), 22, MUTED)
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
	heritage_page = Control.new()
	heritage_page.name = "HeritagePage"
	heritage_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(heritage_page)
	reference_page = Control.new()
	reference_page.name = "ReferencePage"
	reference_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(reference_page)
	_label(reference_page, "Reference & controls", Rect2(1070, 137, 650, 76), 54, INK, true)
	_label(reference_page, "Keep the original design beside your puzzle.", Rect2(1070, 220, 650, 38), 25, MUTED)
	_rule(Rect2(1100, 275, 590, 1), true, reference_page)
	if show_reference_art and mandala_texture:
		reference_image = _image(reference_page, mandala_texture, Rect2(RIGHT_CENTER - 180, 320, 360, 360))
		reference_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_label(reference_page, "THE COMPLETE PATTERN", Rect2(1095, 699, 600, 32), 22, MUTED)
	else:
		_label(reference_page, "Follow each line into the next tile.", Rect2(1095, 440, 600, 70), 27, MUTED)
	_rule(Rect2(1150, 758, 490, 1), true, reference_page)
	_label(reference_page, "Click to turn / right-click to turn back" if allow_counter_clockwise else "Click to turn a tile clockwise", Rect2(1080, 780, 630, 36), 24, GREEN)
	_label(reference_page, "The center stays upright as your anchor.", Rect2(1080, 820, 630, 32), 24, GREEN)
	_label(reference_page, "Arrows select / E turns / Q turns back" if allow_counter_clockwise else "Arrows select / E turns clockwise", Rect2(1080, 860, 630, 30), 22, MUTED)
	_build_heritage_page()
	_build_page_tabs()
	_apply_reference_page(false)
	_build_result_ui()


func _build_heritage_page() -> void:
	_label(heritage_page, "The art of mandala", Rect2(1070,137,650,76), 54, INK, true)
	_label(heritage_page, "ROOTS IN INDIAN SACRED ART", Rect2(1070,220,650,38), 23, GREEN)
	_rule(Rect2(1100,275,590,1), true, heritage_page)
	_label(heritage_page, "A circle with a centre", Rect2(1080,310,630,50), 34, INK, true)
	_label(heritage_page, "Mandala is a Sanskrit word for a circle.\nRooted in India's sacred traditions, these\nimages give spiritual ideas a visual form.", Rect2(1080,375,630,115), 26, INK)
	_rule(Rect2(1150,512,490,1), true, heritage_page)
	_label(heritage_page, "A sacred world", Rect2(1080,535,630,50), 34, INK, true)
	_label(heritage_page, "In Buddhist art, a mandala can represent\nthe cosmos or a deity's sacred dwelling.\nIts geometry guides meditation.", Rect2(1080,600,630,115), 26, INK)
	_rule(Rect2(1150,737,490,1), true, heritage_page)
	_label(heritage_page, "An enduring heritage", Rect2(1080,760,630,50), 34, INK, true)
	_label(heritage_page, "From India, mandala traditions spread\nwith Buddhism across Asia, connecting\nart, ritual and contemplation.", Rect2(1080,825,630,115), 26, INK)


func _build_page_tabs() -> void:
	var navigation := Control.new()
	navigation.name = "PageTabs"
	navigation.z_index = 10
	navigation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(navigation)
	for i in 2:
		var reference := i == 0
		var tab := Button.new()
		tab.name = "ReferenceBookmark" if reference else "MandalaBookmark"
		tab.tooltip_text = "Reference & how to play (F1)" if reference else "Mandala & heritage"
		tab.text = "How to\nPlay" if reference else ""
		tab.position = Vector2(1764,350 + i * 100)
		tab.size = Vector2(120,80)
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.add_theme_font_override("font", FONT if reference else TITLE)
		tab.add_theme_font_size_override("font_size", 18 if reference else 48)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var tab_style := StyleBoxEmpty.new()
			if reference:
				# The artwork's main paper ends above and before its folded tail.
				tab_style.set_content_margin(SIDE_LEFT, 30)
				tab_style.set_content_margin(SIDE_RIGHT, 30)
				tab_style.set_content_margin(SIDE_TOP, 4)
				tab_style.set_content_margin(SIDE_BOTTOM, 20)
			tab.add_theme_stylebox_override(state, tab_style)
		var paper := TextureRect.new()
		paper.name = "Paper"
		paper.texture = BOOKMARK
		paper.position = Vector2(-8,0)
		paper.size = Vector2(160,80)
		paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paper.show_behind_parent = true
		tab.add_child(paper)
		if not reference:
			tab.draw.connect(func() -> void:
				var color := RED if not reference_open else INK
				tab.draw_arc(Vector2(60,32), 18, 0, TAU, 32, color, 2, true)
				tab.draw_arc(Vector2(60,32), 10, 0, TAU, 24, color, 2, true)
				tab.draw_circle(Vector2(60,32), 3, color))
		tab.pressed.connect(_set_reference_open.bind(reference))
		navigation.add_child(tab)
		page_tabs.append(tab)


func _set_reference_open(value: bool) -> void:
	if _page_turning or _closed or value == reference_open:
		return
	_page_turning = true
	_page_turn_audio.play()
	if not _reduced_motion():
		var direction := "Flip Right" if value else "Flip Left"
		if not _flip_frames.has(direction):
			var frames: Array[Texture2D] = []
			for i in range(1,10):
				frames.append(load("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/Book Page Flip/Style 1/" + direction + "/%d.png" % i))
			_flip_frames[direction] = frames
		_page_flip = TextureRect.new()
		_page_flip.name = "PageTurn"
		_page_flip.z_index = 9
		_page_flip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_page_flip.position = Vector2(75, 30 - 32.0 * 1020.0 / 428.0)
		_page_flip.size = Vector2(1770, 460.0 * 1020.0 / 428.0)
		_page_flip.mouse_filter = Control.MOUSE_FILTER_STOP
		canvas.add_child(_page_flip)
		puzzle_page.hide()
		heritage_page.hide()
		reference_page.hide()
		for frame in _flip_frames[direction]:
			var atlas := AtlasTexture.new()
			atlas.atlas = frame
			atlas.region = Rect2(112,140,672,460)
			_page_flip.texture = atlas
			await create_tween().tween_interval(0.05).finished
			if _closed:
				break
		_page_flip.queue_free()
		_page_flip = null
	_apply_reference_page(value)
	_page_turning = false
	if not _closed and not solved and is_instance_valid(board_area):
		board_area.grab_focus()


func _apply_reference_page(value: bool) -> void:
	reference_open = value
	puzzle_page.show()
	reference_page.visible = value
	heritage_page.visible = not value
	for i in page_tabs.size():
		var active := (i == 0) == value
		page_tabs[i].add_theme_color_override("font_color", RED if active else INK)
		page_tabs[i].get_node("Paper").modulate = Color.WHITE if active else Color(0.88,0.83,0.77)
		page_tabs[i].queue_redraw()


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


func _build_glow_texture() -> void:
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.24, 0.60, 1.0])
	falloff.colors = PackedColorArray([Color("fff5d2"), Color("ffd681c0"), Color("ffc35c48"), Color("ffc35c00")])
	_glow_texture = GradientTexture2D.new()
	_glow_texture.width = 128
	_glow_texture.height = 128
	_glow_texture.gradient = falloff
	_glow_texture.fill = GradientTexture2D.FILL_RADIAL
	_glow_texture.fill_from = Vector2(0.5, 0.5)
	_glow_texture.fill_to = Vector2(1.0, 0.5)


func _build_tiles() -> void:
	for child in board_area.get_children():
		child.queue_free()
	tile_nodes.clear()
	tile_steps.clear()
	tile_tweens.clear()
	_target_angles.clear()
	_glow.clear()
	_turn_audio.clear()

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
			var cue := AudioStreamPlayer.new()
			tile_cell.add_child(cue)
			_turn_audio.append(cue)
			tile_nodes.append(tile)
			tile_steps.append(0)
			tile_tweens.append(null)
			_target_angles.append(0.0)
			_glow.append(0.0)
	tile_overlay = Control.new()
	tile_overlay.size = board_area.size
	tile_overlay.z_index = 2
	tile_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tile_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_overlay.draw.connect(_draw_board_overlay)
	board_area.add_child(tile_overlay)
	tile_overlay.queue_redraw()


func _is_center_tile(index: int) -> bool:
	var low := (grid_size - 1) >> 1
	var high := grid_size >> 1
	var x := index % grid_size
	var y := index / grid_size
	return x >= low and x <= high and y >= low and y <= high


func _scramble() -> void:
	solved = false
	busy = false
	_solved_glow = 0.0
	for i in tile_nodes.size():
		var steps := 0 if _is_center_tile(i) else _rng.randi_range(1, 3)
		tile_steps[i] = steps
		_glow[i] = 0.0
		_target_angles[i] = deg_to_rad(steps * 90.0)
		tile_nodes[i].rotation = deg_to_rad(steps * 90.0)
	_update_progress()
	_set_feedback("", MUTED)
	heading.text = "The Mandala"
	if is_instance_valid(result_panel):
		result_panel.hide()


func _on_board_input(event: InputEvent) -> void:
	if solved or busy: return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction:
		if _handle_board_controller(event): board_area.accept_event()
	elif event is InputEventKey:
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
	if index < 0 or index >= tile_nodes.size() or busy or solved or _closed: return
	if tile_steps[index] == 0: return
	_input_devices.pulse("select")
	tile_steps[index] = posmod(tile_steps[index] + direction, 4)
	if tile_steps[index] != 0:
		_set_feedback("Follow the lines into the next tile.", MUTED)
	_target_angles[index] += direction * PI * 0.5
	var tile := tile_nodes[index]
	if tile_tweens[index] and tile_tweens[index].is_running(): tile_tweens[index].kill()
	var matched := tile_steps[index] == 0
	var reduced_motion := _reduced_motion()
	var cue := _turn_audio[index]
	cue.stop()
	cue.stream = MATCH_SOUND if matched else TURN_SOUND
	cue.volume_db = -9.0 if matched else -13.0
	var slide_time := maxf(rotation_duration, 0.05)
	cue.pitch_scale = TURN_SOUND.get_length() / slide_time
	preload("res://scripts/combat_audio.gd").refresh_route(cue)
	cue.play(TOCK_START if matched and reduced_motion else 0.0)
	if reduced_motion:
		tile.rotation = _target_angles[index]
		_after_tile_turn(index)
		return
	var tween := create_tween()
	tile_tweens[index] = tween
	tile.z_index = 1
	var turn_time := cue.stream.get_length() / cue.pitch_scale
	var wind_up_time := slide_time * 0.12
	var impact_time := slide_time if matched else slide_time * 0.85
	var settle_time := turn_time - impact_time
	# Resist the initial push, accelerate through the turn, then seat with recoil.
	var wind_up := tile.rotation - direction * deg_to_rad(3.0)
	var landing := _target_angles[index]
	if not matched:
		landing += direction * deg_to_rad(3.0)
	var recoil := _target_angles[index] - direction * deg_to_rad(1.0)
	tween.tween_property(tile, "rotation", wind_up, wind_up_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(tile, "rotation", landing, impact_time - wind_up_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(tile, "modulate", Color("ffe4b6"), impact_time - wind_up_time)
	tween.tween_property(tile, "rotation", recoil, settle_time * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(tile, "rotation", _target_angles[index], settle_time * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(tile, "modulate", Color.WHITE, settle_time * 0.6)
	tween.finished.connect(_after_tile_turn.bind(index))
	_update_progress()


func _after_tile_turn(index: int) -> void:
	tile_nodes[index].rotation = _target_angles[index]
	tile_nodes[index].z_index = 0
	tile_nodes[index].scale = Vector2.ONE
	tile_nodes[index].modulate = Color.WHITE
	if tile_steps[index] == 0:
		_glow[index] = 1.0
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
	if is_instance_valid(progress_fill): progress_fill.size.x = 540.0 * correctly_oriented / maxi(1, tile_steps.size())
	if is_instance_valid(tile_overlay): tile_overlay.queue_redraw()


func _check_win() -> void:
	if solved or _closed or tile_steps.is_empty(): return
	for tween in tile_tweens:
		if tween and tween.is_running(): return
	for step in tile_steps:
		if step != 0:
			return
	_input_devices.pulse("success")
	solved = true
	_solved_glow = SOLVED_GLOW_REST if _reduced_motion() else 1.0
	tile_overlay.queue_redraw()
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
	result_shade.modulate.a = 0.0
	result_panel.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(result_shade, "modulate:a", 1.0, 0.28)
	tween.tween_property(result_panel, "modulate:a", 1.0, 0.28)


func _build_result_ui() -> void:
	result_shade = ColorRect.new()
	result_shade.size = Vector2(1920, 1080)
	result_shade.color = Color(0.055, 0.07, 0.10, 0.36)
	result_shade.hide()
	result_shade.z_index = 20
	canvas.add_child(result_shade)
	result_panel = PanelContainer.new()
	result_panel.position = Vector2(620, 380)
	result_panel.custom_minimum_size = Vector2(680, 280)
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
	var reduced_motion := _reduced_motion()
	tile_overlay.draw_rect(full.grow(5.0), Color("8f6242"), false, 9.0)
	tile_overlay.draw_rect(full.grow(6.0), Color("d2ad82"), false, 3.0)
	for y in range(grid_size):
		for x in range(grid_size):
			var r := Rect2(Vector2(x, y) * cell_size, Vector2.ONE * cell_size)
			if not solved:
				tile_overlay.draw_rect(r, Color(0.95, 0.82, 0.62, 0.18), false, 1.0)
			var index := y * grid_size + x
			var glow := _glow[index]
			if glow > 0.0:
				_draw_match_glow(r.get_center(), glow, reduced_motion)
	if not solved:
		var selected := _selected_cell if _keyboard_selection else _hover_cell
		if selected.x >= 0:
			var r := Rect2(Vector2(selected) * cell_size, Vector2.ONE * cell_size)
			tile_overlay.draw_rect(r.grow(-3.0), Color("fff0ce"), false, 3.0)
	tile_overlay.draw_rect(full, Color("6d4930"), false, 3.0)
	if _solved_glow > 0.0:
		tile_overlay.draw_rect(full, Color(MATCH_GLOW, _solved_glow * 0.20))
		var halo := full.grow(full.size.x * 0.24)
		tile_overlay.draw_texture_rect(_glow_texture, halo, false, Color(1.0, 1.0, 1.0, _solved_glow * 0.52))
		tile_overlay.draw_rect(full.grow(3.0), Color(1.0, 0.78, 0.42, _solved_glow * 0.40), false, 10.0, true)
		tile_overlay.draw_rect(full.grow(3.0), Color(1.0, 0.93, 0.68, _solved_glow), false, 2.0, true)


func _draw_match_glow(center: Vector2, glow: float, reduced_motion: bool) -> void:
	var radius := cell_size * lerpf(0.60, 0.48, glow)
	var halo := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	tile_overlay.draw_texture_rect(_glow_texture, halo, false, Color(1.0, 1.0, 1.0, glow * 0.66))
	if reduced_motion: return
	var travel := 1.0 - glow * glow
	for spark in range(8):
		var direction := Vector2.from_angle(TAU * (spark + 0.35) / 8.0)
		var distance := cell_size * lerpf(0.22, 0.49 + (spark % 3) * 0.05, travel)
		var point := center + direction * distance + Vector2.UP * cell_size * 0.09 * travel
		var spark_radius := (1.7 + (spark % 3) * 0.5) * lerpf(0.45, 1.0, glow)
		tile_overlay.draw_circle(point, spark_radius * 2.3, Color(MATCH_GLOW, glow * 0.18), true, -1.0, true)
		tile_overlay.draw_circle(point, spark_radius, Color(1.0, 0.95, 0.74, glow), true, -1.0, true)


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


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not _closed and event is InputEventJoypadButton and _input_devices.accepts(event):
		if event.is_action_pressed("puzzle_rules"):
			_set_reference_open(not reference_open)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_cancel"):
			close_book()
			get_viewport().set_input_as_handled()
	if OS.is_debug_build() and is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F2 or event.physical_keycode == KEY_F2):
		get_viewport().set_input_as_handled()
		_dev_solve()


func _dev_solve() -> void:
	if solved or _closed or tile_nodes.is_empty():
		return
	_stop_turn_audio()
	for i in tile_nodes.size():
		if tile_tweens[i] != null:
			tile_tweens[i].kill()
			tile_tweens[i] = null
		tile_steps[i] = 0
		_glow[i] = 0.0
		_target_angles[i] = 0.0
		tile_nodes[i].rotation = 0.0
		tile_nodes[i].scale = Vector2.ONE
		tile_nodes[i].modulate = Color.WHITE
		tile_nodes[i].z_index = 0
	busy = false
	_update_progress()
	tile_overlay.queue_redraw()
	_check_win()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			_set_reference_open(not reference_open)
			get_viewport().set_input_as_handled()
		elif _handle_board_key(event):
			get_viewport().set_input_as_handled()


func close_book() -> void:
	if _closed:
		return
	_closed = true
	_stop_turn_audio()
	var opening := get_node_or_null("BookOpening")
	if opening != null:
		opening.finish()
	var closing := CLOSING.new()
	closing.show_level_behind = show_level_behind
	add_child(closing)
	await closing.finished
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


func _stop_turn_audio() -> void:
	for cue in _turn_audio:
		cue.stop()

func _handle_board_controller(event: InputEvent) -> bool:
	if not _input_devices.accepts(event) or solved or busy or _closed: return false
	var step := Vector2i.ZERO
	if event.is_action_pressed("ui_left"): step = Vector2i.LEFT
	elif event.is_action_pressed("ui_right"): step = Vector2i.RIGHT
	elif event.is_action_pressed("ui_up"): step = Vector2i.UP
	elif event.is_action_pressed("ui_down"): step = Vector2i.DOWN
	elif event.is_action_pressed("ui_accept"): _rotate_tile(_selected_cell.y * grid_size + _selected_cell.x, 1)
	elif event.is_action_pressed("puzzle_reverse") and allow_counter_clockwise: _rotate_tile(_selected_cell.y * grid_size + _selected_cell.x, -1)
	else: return false
	if step != Vector2i.ZERO:
		if _stick_wait > 0: return true
		_stick_wait = 0.19
	_selected_cell = Vector2i(clampi(_selected_cell.x + step.x, 0, grid_size - 1), clampi(_selected_cell.y + step.y, 0, grid_size - 1))
	_keyboard_selection = true
	tile_overlay.queue_redraw()
	return true

var _stick_wait := 0.0

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
