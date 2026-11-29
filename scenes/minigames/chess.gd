class_name ChaturangaTrial
extends Control
## "The Guardian's Board" - Nachiketa's Chaturanga-inspired trial (Katha Reborn).
##
## Self-contained: no autoloads, no other scenes. Add the scene to any CanvasLayer,
## listen to `trial_completed`, then free it. Everything is drawn in code, so
## art can be swapped in later by replacing _draw_piece().
##
## Coordinates are Vector2i(column, row). Row 0 is the TOP row (the exit).

signal trial_completed ## Player reached the exit row and pressed "Continue".
signal attempt_failed  ## Player stepped on a threatened square.
signal close_requested ## The host level can resume when the book closes.

enum CloseBehavior { RESUME_LEVEL, KEEP_LEVEL_PAUSED, RETURN_TO_MENU }

@export_group("Book Presentation")
@export var book_texture: Texture2D = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Open/4.png")
@export var use_book_background := true

@export_group("Level Integration")
@export var pause_level_while_open := true
@export var close_behavior: CloseBehavior = CloseBehavior.RESUME_LEVEL
@export var return_to_menu_scene: PackedScene
@export var close_on_victory := true

enum Piece { RAJA, RATHA, ASHVA, GAJA, PADATI }
enum State { PLAYING, WON, LOST }

const GRID := 5

# Typography and ink palette copied from the supplied NachiketaRhythm reference.
const FONT: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const INK := Color("302735")
const MUTED := Color("655143")
const RED := Color("913d32")
const GREEN := Color("385b4b")
const PAPER := Color("dec096")
const BOOK_REGION := Rect2(112, 172, 672, 428)

const KNIGHT_OFFSETS: Array[Vector2i] = [
	Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1),
	Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1),
]
const GAJA_OFFSETS: Array[Vector2i] = [
	Vector2i(2, 2), Vector2i(2, -2), Vector2i(-2, 2), Vector2i(-2, -2),
]

## Enemy start formations. Every layout is checked for solvability in _ready().
## Rules used: Ratha's line stops at the first piece it meets; Padati face
## DOWN (towards Nachiketa) and threaten the two diagonals in front of them.
const LAYOUTS: Array[Dictionary] = [
	{
		"start": Vector2i(2, 4),
		"enemies": [
			{"type": Piece.RATHA, "pos": Vector2i(3, 2)},
			{"type": Piece.ASHVA, "pos": Vector2i(2, 3)},
			{"type": Piece.GAJA, "pos": Vector2i(0, 0)},
			{"type": Piece.PADATI, "pos": Vector2i(2, 2)},
			{"type": Piece.PADATI, "pos": Vector2i(0, 2)},
		],
	},
	{
		"start": Vector2i(3, 4),
		"enemies": [
			{"type": Piece.RATHA, "pos": Vector2i(4, 0)},
			{"type": Piece.ASHVA, "pos": Vector2i(2, 1)},
			{"type": Piece.GAJA, "pos": Vector2i(2, 0)},
			{"type": Piece.PADATI, "pos": Vector2i(4, 1)},
			{"type": Piece.PADATI, "pos": Vector2i(3, 2)},
		],
	},
	{
		"start": Vector2i(1, 4),
		"enemies": [
			{"type": Piece.RATHA, "pos": Vector2i(0, 2)},
			{"type": Piece.ASHVA, "pos": Vector2i(1, 3)},
			{"type": Piece.GAJA, "pos": Vector2i(2, 0)},
			{"type": Piece.PADATI, "pos": Vector2i(1, 2)},
			{"type": Piece.PADATI, "pos": Vector2i(3, 2)},
		],
	},
	{
		"start": Vector2i(4, 4),
		"enemies": [
			{"type": Piece.RATHA, "pos": Vector2i(4, 1)},
			{"type": Piece.ASHVA, "pos": Vector2i(0, 2)},
			{"type": Piece.GAJA, "pos": Vector2i(2, 1)},
			{"type": Piece.PADATI, "pos": Vector2i(4, 2)},
			{"type": Piece.PADATI, "pos": Vector2i(1, 1)},
		],
	},
]

## Optional sprites. Any file that is missing falls back to the vector icon.
const SPRITE_DIR := "res://minigames/chess/"
const SPRITE_FILES := {
	Piece.RAJA: "raja.png", Piece.RATHA: "ratha.png", Piece.ASHVA: "ashva.png",
	Piece.GAJA: "gaja.png", Piece.PADATI: "padati.png",
}

const PIECE_NAMES := {
	Piece.RAJA: "RAJA", Piece.RATHA: "RATHA", Piece.ASHVA: "ASHVA",
	Piece.GAJA: "GAJA", Piece.PADATI: "PADATI",
}

# Palette: dark underworld stone, gold / saffron / ember accents.
const COL_BG := Color("0e1423")
const COL_FRAME := Color("8f6242")
const COL_STONE_A := Color("dec096")
const COL_STONE_B := Color("d2ad82")
const COL_GRID := Color("9c7454")
const COL_BRONZE := Color("a5815c")
const COL_GOLD := Color("71552e")
const COL_GOLD_LIGHT := Color("302735")
const COL_SAFFRON := Color("8c4937")
const COL_EMBER := Color("913d32")
const COL_TEXT := Color("655143")

# Piece glyph shapes in a -1..1 box (scaled at draw time).
const CROWN: Array[Vector2] = [
	Vector2(-1, 0.65), Vector2(-1, -0.4), Vector2(-0.5, 0.1), Vector2(0, -0.8),
	Vector2(0.5, 0.1), Vector2(1, -0.4), Vector2(1, 0.65),
]
const HORSE: Array[Vector2] = [
	Vector2(-0.8, 0.9), Vector2(-0.5, 0.0), Vector2(-0.6, -0.4), Vector2(-0.1, -0.9),
	Vector2(0.0, -0.55), Vector2(0.7, -0.1), Vector2(0.8, 0.3), Vector2(0.3, 0.35),
	Vector2(0.2, 0.9),
]
const PAWN_BODY: Array[Vector2] = [
	Vector2(-0.55, 0.9), Vector2(-0.35, 0.0), Vector2(0.35, 0.0), Vector2(0.55, 0.9),
]

## -1 = pick a random layout each time the trial opens.
@export var layout_index: int = -1

var _state: State = State.PLAYING
var _current_index := 0
var _enemies: Array = []
var _occupied := {}
var _threats := {}
var _raja := Vector2i.ZERO
var _hover := Vector2i(-1, -1)
var _time := 0.0
var _shake := 0.0
var _embers: Array = []
var _sprites := {}

var _panel: PanelContainer
var _result_title: Label
var _result_body: Label
var _result_button: Button
var _was_tree_paused := false
var _closed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_tree_paused = get_tree().paused
	if pause_level_while_open:
		get_tree().paused = true

	# Fill the parent viewport so the hand-made Control cannot remain 0x0.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for type in SPRITE_FILES:
		var path: String = SPRITE_DIR + SPRITE_FILES[type]
		if ResourceLoader.exists(path):
			_sprites[type] = load(path)
	_build_result_ui()
	for i in 28:
		_embers.append(Vector3(randf(), randf(), randf_range(0.02, 0.07)))
	for i in LAYOUTS.size():
		if not _is_solvable(LAYOUTS[i]):
			push_error("ChaturangaTrial: layout %d has no safe route!" % i)
	resized.connect(queue_redraw)
	start(layout_index)


## Begin (or restart) the trial. Pass -1 for a random layout.
func start(index: int = -1) -> void:
	if index < 0 or index >= LAYOUTS.size():
		index = randi() % LAYOUTS.size()
	_current_index = index
	_load_layout(index)


func _load_layout(index: int) -> void:
	var layout: Dictionary = LAYOUTS[index]
	_enemies = layout["enemies"].duplicate(true)
	_raja = layout["start"]
	_occupied.clear()
	for e in _enemies:
		_occupied[e["pos"]] = true
	_threats = _compute_threats(_enemies)
	_state = State.PLAYING
	_panel.hide()
	queue_redraw()


# --------------------------------------------------------------------------
# Rules (static so they can be unit-tested without a scene)
# --------------------------------------------------------------------------

static func _in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < GRID and c.y >= 0 and c.y < GRID


static func _compute_threats(enemies: Array) -> Dictionary:
	var occupied := {}
	for e in enemies:
		occupied[e["pos"]] = true
	var threats := {}
	for e in enemies:
		var p: Vector2i = e["pos"]
		match e["type"]:
			Piece.RATHA:
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = p + d
					while _in_bounds(q):
						threats[q] = true
						if occupied.has(q):
							break # the line is blocked by the piece it meets
						q += d
			Piece.ASHVA:
				for d in KNIGHT_OFFSETS:
					if _in_bounds(p + d):
						threats[p + d] = true
			Piece.GAJA:
				for d in GAJA_OFFSETS:
					if _in_bounds(p + d):
						threats[p + d] = true
			Piece.PADATI:
				for dx in [-1, 1]:
					var q: Vector2i = p + Vector2i(dx, 1)
					if _in_bounds(q):
						threats[q] = true
	return threats


## Breadth-first search over safe, unoccupied squares (8 directions).
static func _is_solvable(layout: Dictionary) -> bool:
	var enemies: Array = layout["enemies"]
	var threats := _compute_threats(enemies)
	var blocked := {}
	for e in enemies:
		blocked[e["pos"]] = true
	var start_pos: Vector2i = layout["start"]
	if threats.has(start_pos) or blocked.has(start_pos):
		return false
	var frontier: Array[Vector2i] = [start_pos]
	var seen := {start_pos: true}
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		if cur.y == 0:
			return true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var n := cur + Vector2i(dx, dy)
				if _in_bounds(n) and not seen.has(n) and not threats.has(n) and not blocked.has(n):
					seen[n] = true
					frontier.append(n)
	return false


# --------------------------------------------------------------------------
# Input
# --------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion:
		var c := _cell_at(motion.position)
		if c != _hover:
			_hover = c
		return
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_try_move(_cell_at(click.position))
		accept_event()


func _try_move(target: Vector2i) -> void:
	if _state != State.PLAYING or not _in_bounds(target):
		return

	var step := target - _raja
	if maxi(absi(step.x), absi(step.y)) != 1:
		return

	# A guardian can be captured if Nachiketa moves onto it and no OTHER
	# guardian protects that square. This is the player's main tactical tool.
	var captured_index := -1
	for i in _enemies.size():
		if _enemies[i]["pos"] == target:
			captured_index = i
			break

	var remaining_enemies: Array = _enemies.duplicate(true)
	if captured_index >= 0:
		remaining_enemies.remove_at(captured_index)
		var remaining_threats := _compute_threats(remaining_enemies)
		if remaining_threats.has(target):
			return # The guardian is defended; do not allow an impossible trade.
	else:
		# Red squares are warnings / forbidden destinations, not instant death.
		# The player can always see danger before committing to a move.
		if _threats.has(target):
			return

	_raja = target
	if captured_index >= 0:
		_enemies = remaining_enemies
		_rebuild_board_state()

	if target.y == 0:
		_win()
		return

	# Exactly one guardian takes a turn. The AI is not allowed to make a
	# move that immediately places Nachiketa in check.
	_enemy_take_turn()
	queue_redraw()


func _enemy_take_turn() -> void:
	if _enemies.is_empty() or _state != State.PLAYING:
		return

	var best_score := -1.0e20
	var best_enemy := -1
	var best_target := Vector2i(-1, -1)

	for enemy_index in _enemies.size():
		var enemy: Dictionary = _enemies[enemy_index]
		for target in _get_enemy_moves(enemy_index):
			# The enemy may reposition or obstruct, but cannot simply move onto
			# Nachiketa and end the puzzle in one arbitrary AI decision.
			if target == _raja:
				continue

			var simulated: Array = _enemies.duplicate(true)
			simulated[enemy_index]["pos"] = target
			var simulated_threats := _compute_threats(simulated)

			# Never select a move that leaves the Raja under attack.
			# Threats are still meaningful: they restrict the player's next move.
			if simulated_threats.has(_raja):
				continue
			# Do not let the moving guardian create a forced dead end.
			# At least one legal Raja move (including a safe capture) must remain.
			if not _has_player_reply(simulated):
				continue

			var score := _position_pressure_score(simulated)
			var old_pos: Vector2i = enemy["pos"]
			var old_distance := absi(old_pos.x - _raja.x) + absi(old_pos.y - _raja.y)
			var new_distance := absi(target.x - _raja.x) + absi(target.y - _raja.y)
			score += float(old_distance - new_distance) * 0.25

			if score > best_score:
				best_score = score
				best_enemy = enemy_index
				best_target = target

	if best_enemy >= 0:
		_enemies[best_enemy]["pos"] = best_target
		_rebuild_board_state()
		queue_redraw()



func _has_player_reply(enemies: Array) -> bool:
	var threats := _compute_threats(enemies)
	var occupied := {}
	for enemy in enemies:
		occupied[enemy["pos"]] = true

	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var target := _raja + Vector2i(dx, dy)
			if not _in_bounds(target):
				continue

			if not occupied.has(target):
				if not threats.has(target):
					return true
				continue

			# A capture is legal only when no remaining guardian defends it.
			var remaining: Array = enemies.duplicate(true)
			for i in range(remaining.size() - 1, -1, -1):
				if remaining[i]["pos"] == target:
					remaining.remove_at(i)
					break
			if not _compute_threats(remaining).has(target):
				return true

	return false


## Generate destinations for one enemy. Other enemies block its movement.
func _get_enemy_moves(enemy_index: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var enemy: Dictionary = _enemies[enemy_index]
	var origin: Vector2i = enemy["pos"]
	var occupied := {}
	for i in _enemies.size():
		if i != enemy_index:
			occupied[_enemies[i]["pos"]] = true

	match enemy["type"]:
		Piece.RATHA:
			for direction in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
				var target: Vector2i = origin + direction
				while _in_bounds(target):
					if occupied.has(target):
						break
					result.append(target)
					if target == _raja:
						break
					target += direction
		Piece.ASHVA:
			for offset in KNIGHT_OFFSETS:
				var target: Vector2i = origin + offset
				if _in_bounds(target) and not occupied.has(target):
					result.append(target)
		Piece.GAJA:
			for offset in GAJA_OFFSETS:
				var target: Vector2i = origin + offset
				if _in_bounds(target) and not occupied.has(target):
					result.append(target)
		Piece.PADATI:
			var forward: Vector2i = origin + Vector2i.DOWN
			if _in_bounds(forward) and not occupied.has(forward) and forward != _raja:
				result.append(forward)
			for dx in [-1, 1]:
				var capture_square: Vector2i = origin + Vector2i(dx, 1)
				if _in_bounds(capture_square) and capture_square == _raja:
					result.append(capture_square)
	return result


## Prefer positions that cover escape squares and reduce safe adjacent choices.
func _position_pressure_score(enemies: Array) -> float:
	var threats := _compute_threats(enemies)
	var occupied := {}
	for enemy in enemies:
		occupied[enemy["pos"]] = true

	var safe_options := 0
	var threatened_options := 0
	var forward_routes := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var square: Vector2i = _raja + Vector2i(dx, dy)
			if not _in_bounds(square) or occupied.has(square):
				continue
			if threats.has(square):
				threatened_options += 1
				if dy < 0:
					forward_routes += 1
			else:
				safe_options += 1
	# Gentle pressure: guardians prefer to narrow routes, but should not
	# instantly seal every neighbouring square.
	return float(threatened_options * 2 + forward_routes - safe_options * 4)


func _rebuild_board_state() -> void:
	_occupied.clear()
	for enemy in _enemies:
		_occupied[enemy["pos"]] = true
	_threats = _compute_threats(_enemies)


func _win() -> void:
	_state = State.WON
	_show_result("The Trial Is Passed",
			"Nachiketa crosses the board unseen.\nThe way onward opens.", "Continue")


func _lose() -> void:
	_state = State.LOST
	attempt_failed.emit()
	_shake = 10.0
	create_tween().tween_property(self, "_shake", 0.0, 0.45)
	_show_result("Nachiketa Has Fallen",
			"A guardian's gaze found him.\nSeek another path.", "Try Again")


# --------------------------------------------------------------------------
# Result overlay (real Control nodes, so focus / Enter / gamepad work)
# --------------------------------------------------------------------------

func _build_result_ui() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _box(Color(0.04, 0.025, 0.02, 0.95), COL_GOLD, 2, 10, 26))
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.hide()
	add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_panel.add_child(box)

	_result_title = Label.new()
	_result_title.add_theme_font_override("font", TITLE)
	_result_title.add_theme_font_size_override("font_size", 34)
	_result_title.add_theme_color_override("font_color", INK)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_result_title)

	_result_body = Label.new()
	_result_body.add_theme_font_override("font", FONT)
	_result_body.add_theme_font_size_override("font_size", 22)
	_result_body.add_theme_color_override("font_color", MUTED)
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_result_body)

	_result_button = Button.new()
	_result_button.custom_minimum_size = Vector2(160, 42)
	_result_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_button.add_theme_font_override("font", FONT)
	_result_button.add_theme_color_override("font_color", INK)
	_result_button.add_theme_stylebox_override("normal", _box(Color("2a1608"), COL_BRONZE, 2, 6, 8))
	_result_button.add_theme_stylebox_override("hover", _box(Color("4a2608"), COL_SAFFRON, 2, 6, 8))
	_result_button.add_theme_stylebox_override("pressed", _box(Color("1a0d05"), COL_GOLD, 2, 6, 8))
	_result_button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), COL_GOLD_LIGHT, 2, 6, 8))
	_result_button.pressed.connect(_on_result_pressed)
	box.add_child(_result_button)


func _show_result(title: String, body: String, button_text: String) -> void:
	_result_title.text = title
	_result_body.text = body
	_result_button.text = button_text
	_panel.modulate.a = 0.0
	_panel.show()
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.35).set_delay(0.25)
	_result_button.grab_focus()


func _on_result_pressed() -> void:
	if _state == State.WON:
		trial_completed.emit()
		if close_on_victory:
			close_book()
	else:
		_load_layout(_current_index)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_book()
		get_viewport().set_input_as_handled()


func close_book() -> void:
	if _closed:
		return
	_closed = true

	match close_behavior:
		CloseBehavior.RESUME_LEVEL:
			if pause_level_while_open:
				get_tree().paused = _was_tree_paused
		CloseBehavior.KEEP_LEVEL_PAUSED:
			get_tree().paused = true
		CloseBehavior.RETURN_TO_MENU:
			get_tree().paused = false
			if return_to_menu_scene:
				get_tree().change_scene_to_packed(return_to_menu_scene)
			else:
				push_warning("Assign Return To Menu Scene in the Inspector.")
				close_requested.emit()
				queue_free()
				return

	close_requested.emit()
	queue_free()


static func _box(bg: Color, border: Color, border_w: int, radius: int, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


# --------------------------------------------------------------------------
# Drawing
# --------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	for i in _embers.size():
		var e: Vector3 = _embers[i]
		e.y -= e.z * delta
		e.x += sin(_time * 1.5 + i) * 0.0004
		if e.y < 0.0:
			e = Vector3(randf(), 1.0, e.z)
		_embers[i] = e
	queue_redraw()


func _board_rect() -> Rect2:
	# Keep the board within the usable area of the left page.
	var side := minf(size.x * 0.30, size.y * 0.445)
	var left := size.x * 0.155
	var top := size.y * 0.305
	return Rect2(Vector2(left, top), Vector2(side, side))


func _cell_at(pos: Vector2) -> Vector2i:
	var rect := _board_rect()
	if not rect.has_point(pos):
		return Vector2i(-1, -1)
	var c := (pos - rect.position) / (rect.size.x / GRID)
	return Vector2i(int(c.x), int(c.y))


func _draw() -> void:
	# Match the reference: navy surround and a cropped region of the book atlas.
	draw_rect(Rect2(Vector2.ZERO, size), Color("0e1423"))
	if use_book_background and book_texture:
		var book_rect := Rect2(
			Vector2(size.x * 75.0 / 1920.0, size.y * 30.0 / 1080.0),
			Vector2(size.x * 1770.0 / 1920.0, size.y * 1020.0 / 1080.0)
		)
		draw_texture_rect_region(book_texture, book_rect, BOOK_REGION, Color.WHITE, false)

	for i in _embers.size():
		var e: Vector3 = _embers[i]
		var a := 0.035 + 0.07 * absf(sin(_time * 2.0 + i))
		draw_circle(Vector2(e.x * size.x, e.y * size.y), 1.0 + e.z * 18.0, Color(1.0, 0.5, 0.12, a))

	var rect := _board_rect()
	var cell := rect.size.x / GRID
	var font: Font = FONT
	_draw_text_blocks(rect)

	if _shake > 0.01:
		draw_set_transform(Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake)

	draw_rect(rect.grow(10.0), COL_FRAME)
	draw_rect(rect.grow(10.0), COL_BRONZE, false, 3.0)

	for y in GRID:
		for x in GRID:
			var c := Vector2i(x, y)
			var r := Rect2(rect.position + Vector2(x, y) * cell, Vector2(cell, cell))
			draw_rect(r, COL_STONE_A if (x + y) % 2 == 0 else COL_STONE_B)
			if y == 0:
				draw_rect(r, Color(COL_SAFFRON, 0.16))
			if _threats.has(c) and not _occupied.has(c):
				var pulse := 0.34 + 0.08 * sin(_time * 3.0 + x + y)
				draw_rect(r, Color(COL_EMBER, pulse))
				var m := cell * 0.28
				draw_line(r.position + Vector2(m, m), r.end - Vector2(m, m), Color(COL_EMBER, 0.5), 2.0)
				draw_line(r.position + Vector2(r.size.x - m, m), r.position + Vector2(m, r.size.y - m), Color(COL_EMBER, 0.5), 2.0)
			draw_rect(r, COL_GRID, false, 2.0)
			if y == 0 and not _occupied.has(c):
				_draw_exit_chevron(r)

	# Exit row border
	var pulse_a := 0.7 + 0.3 * sin(_time * 2.5)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, cell)), Color(COL_GOLD, pulse_a), false, 3.0)

	# Hover + reachable squares
	if _state == State.PLAYING:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var n := _raja + Vector2i(dx, dy)
				if (dx == 0 and dy == 0) or not _in_bounds(n) or _occupied.has(n):
					continue
				var nr := Rect2(rect.position + Vector2(n) * cell, Vector2(cell, cell))
				if n == _hover:
					draw_rect(nr.grow(-3.0), COL_GOLD_LIGHT, false, 3.0)
				else:
					draw_circle(nr.get_center() + Vector2(0, cell * 0.32), cell * 0.04, Color(COL_GOLD, 0.6))

	for e in _enemies:
		var p: Vector2i = e["pos"]
		_draw_piece(font, e["type"], rect.position + (Vector2(p) + Vector2(0.5, 0.5)) * cell, cell, false)

	var raja_center := rect.position + (Vector2(_raja) + Vector2(0.5, 0.5)) * cell
	var ring_col := COL_EMBER if _state == State.LOST else Color(COL_GOLD_LIGHT, 0.9)
	if _state != State.WON:
		draw_arc(raja_center + Vector2(0, -cell * 0.06), cell * (0.44 if _sprites.has(Piece.RAJA) else 0.34) + 6.0 + 2.0 * sin(_time * 4.0), 0.0, TAU, 48, ring_col, 3.0, true)
	_draw_piece(font, Piece.RAJA, raja_center, cell, true)
	draw_set_transform(Vector2.ZERO)


func _draw_text_blocks(rect: Rect2) -> void:
	# Match the Pixelify body text, Grenze Gotisch headings and muted ink palette.
	var fs := clampi(int(size.y * 0.027), 15, 29)
	var title_fs := int(fs * 1.75)
	var left_x := size.x * 0.105
	var left_w := size.x * 0.36
	var right_x := size.x * 0.565
	var right_w := size.x * 0.34

	draw_string(TITLE, Vector2(left_x, size.y * 0.265), "The Guardian's Board",
			HORIZONTAL_ALIGNMENT_CENTER, left_w, title_fs, INK)
	draw_string(FONT, Vector2(left_x, rect.position.y - 10.0), "EXIT",
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(fs * 0.58), RED)
	draw_string(FONT, Vector2(left_x, rect.end.y + size.y * 0.045),
			"Guide Nachiketa to the other side.",
			HORIZONTAL_ALIGNMENT_CENTER, left_w, int(fs * 0.82), MUTED)
	draw_string(FONT, Vector2(left_x, rect.end.y + size.y * 0.078),
			"Red squares are watched by the guardians.",
			HORIZONTAL_ALIGNMENT_CENTER, left_w, int(fs * 0.72), RED)

	draw_string(TITLE, Vector2(right_x, size.y * 0.285), "The Guardians",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, title_fs, INK)
	draw_string(FONT, Vector2(right_x, size.y * 0.335), "Ratha  ·  Ashva  ·  Gaja  ·  Padati",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 0.78), MUTED)

	draw_string(TITLE, Vector2(right_x, size.y * 0.425), "Your move",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 1.15), INK)
	draw_string(FONT, Vector2(right_x, size.y * 0.465), "Move one square in any direction.",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 0.78), MUTED)
	draw_string(FONT, Vector2(right_x, size.y * 0.495), "Capture an unguarded guardian by landing on it.",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 0.70), GREEN)

	draw_string(TITLE, Vector2(right_x, size.y * 0.535), "The guardians' turn",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 1.15), INK)
	draw_string(FONT, Vector2(right_x, size.y * 0.575), "Only the most useful guardian moves.",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 0.78), MUTED)
	draw_string(FONT, Vector2(right_x, size.y * 0.61), "The others hold their positions.",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 0.78), MUTED)
	draw_string(FONT, Vector2(right_x, size.y * 0.645), "Red squares are unsafe; they do not end your turn.",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 0.66), RED)

	var status_text := "Find a safe route to the exit."
	if _state == State.WON:
		status_text = "The way onward is open."
	elif _state == State.LOST:
		status_text = "A guardian has found you."
	draw_string(FONT, Vector2(right_x, size.y * 0.705), status_text,
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 0.92), INK)
	draw_string(FONT, Vector2(right_x, size.y * 0.765), "ESC  ·  CLOSE BOOK",
			HORIZONTAL_ALIGNMENT_CENTER, right_w, int(fs * 0.78), MUTED)


func _draw_exit_chevron(r: Rect2) -> void:
	var cx := r.get_center().x
	var top := r.position.y + r.size.y * 0.1
	var s := r.size.x * 0.07
	var pts := PackedVector2Array([Vector2(cx - s, top + s * 1.4), Vector2(cx + s, top + s * 1.4), Vector2(cx, top)])
	draw_colored_polygon(pts, Color(COL_GOLD, 0.8))


func _draw_piece(_font: Font, type: int, at: Vector2, cell: float, is_player: bool) -> void:
	var font: Font = FONT
	var c := at + Vector2(0, -cell * 0.06)
	var rad := cell * 0.34
	var ring := COL_GOLD if is_player else COL_EMBER
	var fill := Color("3b2a10") if is_player else Color("2d1210")
	var glyph := COL_GOLD_LIGHT if is_player else Color("eca27c")
	var s := rad * 0.62

	if _sprites.has(type):
		var box := cell * 0.80
		draw_circle(c, box * 0.46, Color(0, 0, 0, 0.35)) # soft shadow for contrast
		draw_texture_rect(_sprites[type], Rect2(c - Vector2(box, box) * 0.5, Vector2(box, box)), false)
		draw_string(font, at + Vector2(-cell * 0.5, cell * 0.46), PIECE_NAMES[type],
				HORIZONTAL_ALIGNMENT_CENTER, cell, maxi(int(cell * 0.12), 9), Color(ring, 0.95))
		return

	draw_circle(c, rad, fill)
	draw_arc(c, rad, 0.0, TAU, 40, ring, 2.5, true)

	match type:
		Piece.RAJA:
			_poly(CROWN, c + Vector2(0, -s * 0.1), s, glyph)
			draw_rect(Rect2(c + Vector2(-s, s * 0.78), Vector2(s * 2.0, s * 0.22)), glyph)
			draw_circle(c + Vector2(0, -s * 0.95), s * 0.12, COL_SAFFRON)
		Piece.RATHA:
			draw_rect(Rect2(c + Vector2(-s * 0.7, -s * 0.3), Vector2(s * 1.4, s * 1.2)), glyph)
			for bx in [-0.7, -0.18, 0.35]:
				var w := 0.35 if bx != -0.18 else 0.36
				draw_rect(Rect2(c + Vector2(s * bx, -s * 0.8), Vector2(s * w, s * 0.5)), glyph)
		Piece.ASHVA:
			_poly(HORSE, c, s, glyph)
			draw_circle(c + Vector2(s * 0.12, -s * 0.3), s * 0.08, fill)
		Piece.GAJA:
			draw_circle(c + Vector2(-s * 0.75, -s * 0.2), s * 0.3, glyph)
			draw_circle(c + Vector2(s * 0.75, -s * 0.2), s * 0.3, glyph)
			draw_circle(c + Vector2(0, -s * 0.15), s * 0.55, glyph)
			draw_polyline(PackedVector2Array([c + Vector2(0, s * 0.2), c + Vector2(0, s * 0.65), c + Vector2(s * 0.35, s * 0.9)]), glyph, s * 0.22, true)
			draw_line(c + Vector2(-s * 0.35, s * 0.15), c + Vector2(-s * 0.55, s * 0.6), COL_GOLD_LIGHT, 2.0)
			draw_line(c + Vector2(s * 0.35, s * 0.15), c + Vector2(s * 0.55, s * 0.6), COL_GOLD_LIGHT, 2.0)
		Piece.PADATI:
			draw_circle(c + Vector2(0, -s * 0.45), s * 0.35, glyph)
			_poly(PAWN_BODY, c, s, glyph)

	draw_string(font, at + Vector2(-cell * 0.5, cell * 0.44), PIECE_NAMES[type],
			HORIZONTAL_ALIGNMENT_CENTER, cell, maxi(int(cell * 0.12), 9), Color(ring, 0.95))


func _poly(pts: Array[Vector2], center: Vector2, s: float, col: Color) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(center + p * s)
	draw_colored_polygon(out, col)
