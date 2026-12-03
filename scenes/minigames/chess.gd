class_name ChaturangaTrial
extends Control
## "The Guardian's Board" - Nachiketa's Chaturanga-inspired trial (Katha Reborn).
##
## Self-contained: no autoloads, no other scenes. Add the scene to any CanvasLayer,
## listen to `trial_completed`, then free it. Everything is drawn in code, so
## pieces use the same ink-and-parchment palette as the music trial.
##
## Coordinates are Vector2i(column, row). Row 0 is the TOP row (the exit).

signal trial_completed ## Player reached the exit row and pressed "Continue".
signal attempt_failed  ## No safe moves remain.
signal close_requested ## The host level can resume when the book closes.

enum CloseBehavior { RESUME_LEVEL, KEEP_LEVEL_PAUSED, RETURN_TO_MENU }

@export_group("Book Presentation")
@export var book_texture: Texture2D = preload("res://assets/ui/failure/ornamented_book.png")
@export var use_book_background := true

@export_group("Level Integration")
@export var pause_level_while_open := true
@export var close_behavior: CloseBehavior = CloseBehavior.RESUME_LEVEL
@export var return_to_menu_scene: PackedScene
@export var close_on_victory := true

enum Piece { RAJA, RATHA, ASHVA, GAJA, PADATI }
enum State { PLAYING, WON, LOST }

const GRID := 5
const OPENING = preload("res://scripts/minigames/book_opening.gd")
const CLOSING = preload("res://scripts/minigames/book_closing.gd")
# Centers of the usable paper inside the book atlas borders (1920 x 1080).
const LEFT_PAGE_CENTER := 525.0
const RIGHT_PAGE_CENTER := 1395.0
const BOARD_LEFT := LEFT_PAGE_CENTER - 265.0
const BOOKMARK: Texture2D = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Paper Pack/Sprites/Content/Bookmarks/1.png")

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

## Generated pixel-art manuscript pieces, laid out as a 3x2 atlas.
const PIECE_ATLAS = preload("res://assets/minigames/chaturanga/ancient_pieces_pixel.png")
const BOARD_ART = preload("res://assets/minigames/chaturanga/ancient_board_pixel.png")
const PIECE_CELLS := {
	Piece.RAJA: Vector2i(0,0), Piece.RATHA: Vector2i(1,0),
	Piece.ASHVA: Vector2i(2,0), Piece.GAJA: Vector2i(0,1), Piece.PADATI: Vector2i(1,1),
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
var _controller_cell := Vector2i(2, 4)
var _controller_stick_wait := 0.0
var _time := 0.0
var _sprites := {}

var _rules_open := false
var _turning := false
var _turn_texture: Texture2D
var _flip_frames := {}
var _enemy_pending := false
var _moves := 0
var _notice := "Choose a green marker to begin."
var _last_from := Vector2i(-1, -1)
var _last_to := Vector2i(-1, -1)
var _navigation: Control
var _rules_button: Button
var _board_button: Button
var _attempt_serial := 0
var _result_shade: ColorRect
var _completion_emitted := false
var _panel: PanelContainer
var _result_title: Label
var _result_body: Label
var _result_button: Button
var _was_tree_paused := false
var _closed := false
var _page_turn_audio := AudioStreamPlayer.new()
var _position_counts: Dictionary = {}
var _dev_solving: bool = false


var show_level_behind := false

@onready var _move_sound: AudioStreamPlayer = $MoveSound
@onready var _capture_sound: AudioStreamPlayer = $CaptureSound

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pausable_minigame")
	var thunder := get_node_or_null("/root/ThunderAmbience")
	if thunder != null:
		thunder.suspend_for_minigame(self)
	_was_tree_paused = get_tree().paused
	if pause_level_while_open:
		get_tree().paused = true
	_page_turn_audio.stream = preload("res://assets/menu/sounds/paper.wav")
	_page_turn_audio.volume_db = -8.0
	add_child(_page_turn_audio)

	# Fill the parent viewport so the hand-made Control cannot remain 0x0.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for type in PIECE_CELLS:
		var sprite := AtlasTexture.new()
		sprite.atlas = PIECE_ATLAS
		var sprite_cell := Vector2(PIECE_ATLAS.get_width() / 3.0, PIECE_ATLAS.get_height() / 2.0)
		sprite.region = Rect2(Vector2(PIECE_CELLS[type]) * sprite_cell, sprite_cell)
		_sprites[type] = sprite
	_build_navigation()
	_build_result_ui()
	for i in LAYOUTS.size():
		if not _is_solvable(LAYOUTS[i]):
			push_error("ChaturangaTrial: layout %d has no safe route!" % i)
	resized.connect(_fit_controls)
	_fit_controls()
	start(layout_index)
	var opening := OPENING.new()
	opening.show_level_behind = show_level_behind
	add_child(opening)


## Begin (or restart) the trial. Pass -1 for a random layout.
func start(index: int = -1) -> void:
	if index < 0 or index >= LAYOUTS.size():
		index = randi() % LAYOUTS.size()
	_current_index = index
	_load_layout(index)


func _load_layout(index: int) -> void:
	_attempt_serial += 1
	var layout: Dictionary = LAYOUTS[index]
	_enemies = layout["enemies"].duplicate(true)
	_raja = layout["start"]
	_controller_cell = _raja
	_occupied.clear()
	for e in _enemies:
		_occupied[e["pos"]] = true
	_threats = _compute_threats(_enemies)
	_state = State.PLAYING
	_completion_emitted = false
	_enemy_pending = false
	_moves = 0
	_position_counts.clear()
	_record_position()
	_last_from = Vector2i(-1, -1)
	_last_to = Vector2i(-1, -1)
	_notice = "Choose a green marker to begin."
	_panel.hide()
	_result_shade.hide()
	_navigation.show()
	_update_tabs()
	if _input_devices.controller_active: grab_focus.call_deferred()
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
	if (event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction) and _input_devices.accepts(event) and _state == State.PLAYING and not _rules_open and not _closed:
		var step := Vector2i.ZERO
		if event.is_action_pressed("ui_left"): step = Vector2i.LEFT
		elif event.is_action_pressed("ui_right"): step = Vector2i.RIGHT
		elif event.is_action_pressed("ui_up"): step = Vector2i.UP
		elif event.is_action_pressed("ui_down"): step = Vector2i.DOWN
		elif event.is_action_pressed("ui_accept"):
			_try_move(_controller_cell)
			accept_event()
			return
		else: return
		if _controller_stick_wait <= 0:
			_controller_cell = Vector2i(clampi(_controller_cell.x + step.x, 0, GRID - 1), clampi(_controller_cell.y + step.y, 0, GRID - 1))
			_hover = _controller_cell
			_controller_stick_wait = 0.19
			queue_redraw()
		accept_event()
		return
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
	if _state != State.PLAYING or _rules_open or _turning or _enemy_pending or not _in_bounds(target):
		return

	var step := target - _raja
	if maxi(absi(step.x), absi(step.y)) != 1:
		_notice = "The Raja moves just one square at a time."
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
			_notice = "That guardian is protected. Try a green marker."
			return
	else:
		# Red squares are warnings / forbidden destinations, not instant death.
		# The player can always see danger before committing to a move.
		if _threats.has(target):
			_notice = "Watched square. Your move has not been used."
			return

	_input_devices.pulse("hit" if captured_index >= 0 else "select")
	_raja = target
	_controller_cell = target
	_moves += 1
	_notice = "Guardian captured." if captured_index >= 0 else "A guardian is considering its move..."
	if captured_index >= 0:
		_enemies = remaining_enemies
		_rebuild_board_state()
		_capture_sound.play()
	else:
		_move_sound.play()

	if target.y == 0:
		_win()
		return

	# Exactly one guardian takes a turn. The AI is not allowed to make a
	# move that immediately places Nachiketa in check.
	_enemy_pending = true
	var move_attempt: int = _attempt_serial
	await create_tween().tween_interval(0.45).finished
	if _closed or not is_inside_tree() or move_attempt != _attempt_serial or _state != State.PLAYING:
		return
	_enemy_take_turn()
	_enemy_pending = false
	if not _has_player_reply(_enemies):
		_lose()
	elif _record_position():
		return
	else:
		_notice = "Your turn. Follow the green markers."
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

			# Guardians restrict the next move rather than attacking the Raja.
			# If every legal reply is sealed, the trapped-state result explains it.
			if simulated_threats.has(_raja):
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
		_last_from = _enemies[best_enemy]["pos"]
		_last_to = best_target
		_enemies[best_enemy]["pos"] = best_target
		_rebuild_board_state()
		_move_sound.play()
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
	# Prefer pressure near the exit; a sealed position ends the attempt.
	return float(threatened_options * 2 + forward_routes - safe_options * 4)


func _rebuild_board_state() -> void:
	_occupied.clear()
	for enemy in _enemies:
		_occupied[enemy["pos"]] = true
	_threats = _compute_threats(_enemies)


func _win() -> void:
	_input_devices.pulse("success")
	_state = State.WON
	_enemy_pending = false
	_notice = "The way onward is open."
	_show_result("The Trial Is Passed",
			"Nachiketa crosses the board .\nThe way onward opens.", "Continue")


func _position_key() -> String:
	# Compare complete boards on the player's turn. Identical guardians can
	# exchange array order without creating a different position.
	var pieces: Array[String] = []
	for enemy: Dictionary in _enemies:
		var at: Vector2i = enemy["pos"]
		pieces.append("%d:%d:%d" % [enemy["type"], at.x, at.y])
	pieces.sort()
	return "%d:%d|%s" % [_raja.x, _raja.y, ";".join(pieces)]


func _record_position() -> bool:
	var key: String = _position_key()
	var visits: int = int(_position_counts.get(key, 0)) + 1
	_position_counts[key] = visits
	if visits >= 3:
		_lose("Position Repeated Three Times",
			"The same board position has returned three times.\nThis attempt is lost. Try a different route.")
		return true
	return false


func _lose(title: String = "No Safe Moves Remain", reason: String = "The guardians have closed every route.\nThe board is restarting...") -> void:
	if _state != State.PLAYING:
		return
	_state = State.LOST
	attempt_failed.emit()
	var failed_attempt := _attempt_serial
	_show_result(title, reason, "")
	await create_tween().tween_interval(1.8).finished
	if not _closed and _state == State.LOST and _attempt_serial == failed_attempt:
		_load_layout(_current_index)


# --------------------------------------------------------------------------
# Result overlay (real Control nodes, so focus / Enter / gamepad work)
# --------------------------------------------------------------------------

func _build_result_ui() -> void:
	_result_shade = ColorRect.new()
	_result_shade.color = Color(0.055, 0.07, 0.10, 0.62)
	_result_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_shade.hide()
	add_child(_result_shade)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _box(PAPER, COL_GOLD, 3, 0, 32))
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
	_result_title.add_theme_font_size_override("font_size", 44)
	_result_title.add_theme_color_override("font_color", INK)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_result_title)

	_result_body = Label.new()
	_result_body.add_theme_font_override("font", FONT)
	_result_body.add_theme_font_size_override("font_size", 27)
	_result_body.add_theme_color_override("font_color", MUTED)
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_result_body)

	_result_button = Button.new()
	_result_button.custom_minimum_size = Vector2(160, 42)
	_result_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_button.add_theme_font_override("font", FONT)
	_result_button.add_theme_font_size_override("font_size", 27)
	_result_button.add_theme_color_override("font_color", INK)
	_result_button.add_theme_stylebox_override("normal", _box(Color("d2ad82"), COL_BRONZE, 2, 6, 8))
	_result_button.add_theme_stylebox_override("hover", _box(Color("ecd1a7"), COL_SAFFRON, 2, 6, 8))
	_result_button.add_theme_stylebox_override("pressed", _box(Color("b7956f"), COL_GOLD, 2, 6, 8))
	_result_button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), COL_GOLD_LIGHT, 2, 6, 8))
	_result_button.pressed.connect(_on_result_pressed)
	box.add_child(_result_button)


func _show_result(title: String, body: String, button_text: String) -> void:
	_result_title.text = title
	_result_body.text = body
	_result_button.text = button_text
	_result_button.visible = not button_text.is_empty()
	_result_shade.show()
	_panel.reset_size()
	_panel.modulate.a = 0.0
	_panel.show()
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.35).set_delay(0.25)
	_navigation.visible = _state == State.WON
	_fit_controls()
	_fit_controls.call_deferred()
	if _result_button.visible:
		_result_button.grab_focus()


func _on_result_pressed() -> void:
	if _state == State.WON:
		if _completion_emitted:
			return
		_completion_emitted = true
		trial_completed.emit()
		if close_on_victory:
			close_book()


func _dev_solve() -> void:
	if _closed or _state == State.WON or _dev_solving:
		return
	_dev_solving = true
	# Cancel pending AI turns and automatic failure retries.
	_attempt_serial += 1
	_enemy_pending = false
	while _turning:
		await get_tree().process_frame
		if _closed:
			return
	_rules_open = false
	_turn_texture = null
	_raja = Vector2i(_raja.x, 0)
	_rebuild_board_state()
	_update_tabs()
	_win()
	queue_redraw()
	_dev_solving = false


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _closed: return
	if event is InputEventJoypadButton and _input_devices.accepts(event):
		if event.is_action_pressed("puzzle_rules") and _state != State.LOST:
			_turn_page()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_cancel"):
			close_book()
			get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		if OS.is_debug_build() and is_visible_in_tree() and (event.keycode == KEY_F2 or event.physical_keycode == KEY_F2):
			get_viewport().set_input_as_handled()
			_dev_solve()
		elif event.keycode == KEY_F1 and _state != State.LOST:
			_turn_page()
			get_viewport().set_input_as_handled()


func close_book() -> void:
	if _closed:
		return
	_closed = true
	var opening := get_node_or_null("BookOpening")
	if opening != null:
		opening.finish()
	var closing := CLOSING.new()
	closing.show_level_behind = show_level_behind
	add_child(closing)
	await closing.finished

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
	_controller_stick_wait = maxf(0, _controller_stick_wait - delta)
	if has_focus() and _input_devices.controller_active and _state == State.PLAYING and not _rules_open and not _closed and _controller_stick_wait <= 0:
		var step := Vector2i(int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left")), int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up")))
		if step != Vector2i.ZERO:
			_controller_cell = Vector2i(clampi(_controller_cell.x + step.x, 0, GRID - 1), clampi(_controller_cell.y + step.y, 0, GRID - 1))
			_hover = _controller_cell
			_controller_stick_wait = 0.19
	_time += delta
	_board_button.disabled = _enemy_pending
	_rules_button.disabled = _enemy_pending
	queue_redraw()


func _scale_factor() -> float:
	return minf(size.x / 1920.0, size.y / 1080.0)


func _origin() -> Vector2:
	return (size - Vector2(1920, 1080) * _scale_factor()) * 0.5


func _board_rect() -> Rect2:
	return Rect2(_origin() + Vector2(BOARD_LEFT, 315) * _scale_factor(), Vector2(530, 530) * _scale_factor())


func _cell_at(pos: Vector2) -> Vector2i:
	var rect := _board_rect()
	if not rect.has_point(pos):
		return Vector2i(-1, -1)
	var c := (pos - rect.position) / (rect.size.x / GRID)
	return Vector2i(int(c.x), int(c.y))


func _legal_target(target: Vector2i) -> bool:
	var step := target - _raja
	if not _in_bounds(target) or maxi(absi(step.x), absi(step.y)) != 1:
		return false
	var remaining: Array = _enemies.filter(func(e): return e["pos"] != target)
	return not _compute_threats(remaining).has(target)


func _build_navigation() -> void:
	_navigation = Control.new()
	_navigation.z_index = 2
	_navigation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_navigation)
	_rules_button = _paper_tab("How to play", Vector2(1764, 350), true)
	_board_button = _paper_tab("Board", Vector2(1764, 450), false)
	_input_devices.confine_page_tab_focus([_rules_button, _board_button])
	_update_tabs()


func _paper_tab(text: String, at: Vector2, rules: bool) -> Button:
	var button := Button.new()
	button.name = "RulesBookmark" if rules else "BoardBookmark"
	button.tooltip_text = text
	button.text = "How to\nPlay" if rules else ""
	button.position = at
	button.size = Vector2(120, 80)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", FONT if rules else TITLE)
	button.add_theme_font_size_override("font_size", 18 if rules else 48)
	for state in ["hover", "focus", "pressed"]:
		button.add_theme_color_override("font_" + state + "_color", RED)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var tab_style := StyleBoxEmpty.new()
		if rules:
			tab_style.set_content_margin(SIDE_LEFT, 30)
			tab_style.set_content_margin(SIDE_RIGHT, 30)
			tab_style.set_content_margin(SIDE_TOP, 4)
			tab_style.set_content_margin(SIDE_BOTTOM, 20)
		button.add_theme_stylebox_override(state, tab_style)
	var paper := TextureRect.new()
	paper.name = "Paper"
	paper.texture = BOOKMARK
	paper.position = Vector2(-8, 0)
	paper.size = Vector2(160, 80)
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.show_behind_parent = true
	button.add_child(paper)
	if not rules:
		button.draw.connect(func():
			var ink := RED if not _rules_open or button.is_hovered() or button.has_focus() else INK
			var points := PackedVector2Array()
			for point in CROWN: points.append(Vector2(60, 28) + point * 17)
			button.draw_colored_polygon(points, ink)
			button.draw_rect(Rect2(43, 44, 34, 5), ink))
	button.pressed.connect(func():
		if _rules_open != rules: _turn_page()
		elif not rules and _input_devices.controller_active and _state == State.PLAYING: grab_focus())
	button.mouse_entered.connect(button.queue_redraw)
	button.mouse_exited.connect(button.queue_redraw)
	button.focus_entered.connect(button.queue_redraw)
	button.focus_exited.connect(button.queue_redraw)
	_navigation.add_child(button)
	return button


func _update_tabs() -> void:
	for tab in [_board_button, _rules_button]:
		var active: bool = (tab == _rules_button) == _rules_open
		tab.add_theme_color_override("font_color", RED if active else INK)
		tab.get_node("Paper").modulate = Color.WHITE if active else Color(0.80, 0.75, 0.68)
		tab.position.x = 1764 if active else 1754
		tab.queue_redraw()


func _fit_controls() -> void:
	_navigation.scale = Vector2.ONE * _scale_factor()
	_navigation.position = _origin()
	_panel.scale = Vector2.ONE * _scale_factor()
	_panel.position = size * 0.5 - _panel.size * _scale_factor() * 0.5


func _turn_page() -> void:
	if _turning or _enemy_pending or _state == State.LOST:
		return
	var browsing_tabs := get_viewport().gui_get_focus_owner() in [_rules_button, _board_button]
	_turning = true
	_page_turn_audio.play()
	if _state == State.WON:
		_panel.hide()
		_result_shade.hide()
	_navigation.hide()
	var preferences := get_node_or_null("/root/Preferences")
	var reduced := preferences != null and bool(preferences.get("values").get("reduced_motion", false))
	if not reduced:
		var direction := "Flip Left" if _rules_open else "Flip Right"
		if not _flip_frames.has(direction):
			_flip_frames[direction] = OPENING.turn_frames(direction == "Flip Left")
		for frame in _flip_frames[direction]:
			_turn_texture = frame
			queue_redraw()
			await create_tween().tween_interval(0.055).finished
	_turn_texture = null
	_rules_open = not _rules_open
	_update_tabs()
	_turning = false
	_navigation.show()
	if _state == State.WON and not _rules_open:
		_result_shade.show()
		_panel.modulate.a = 1.0
		_panel.show()
		_result_button.grab_focus()
	else:
		(self if _input_devices.controller_active and not _rules_open and not browsing_tabs else (_rules_button if _rules_open else _board_button)).grab_focus()
	queue_redraw()


func _line(text: String, x: float, y: float, width: float, fs: int = 28, color: Color = MUTED, heading: bool = false) -> void:
	text = _input_devices.adapt_text(text)
	var center := LEFT_PAGE_CENTER if x < 960 else RIGHT_PAGE_CENTER
	draw_string(TITLE if heading else FONT, Vector2(center - width * 0.5, y), text, HORIZONTAL_ALIGNMENT_CENTER, width, fs, color)


func _ornament(x: float, y: float, width: float) -> void:
	var mid := LEFT_PAGE_CENTER if x < 960 else RIGHT_PAGE_CENTER
	x = mid - width * 0.5
	draw_line(Vector2(x, y), Vector2(mid - 16, y), COL_BRONZE, 2)
	draw_line(Vector2(mid + 16, y), Vector2(x + width, y), COL_BRONZE, 2)
	_poly([Vector2(-7, 0), Vector2(0, -6), Vector2(7, 0), Vector2(0, 6)], Vector2(mid, y), 1, COL_BRONZE)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), OPENING.LEVEL_TINT if show_level_behind else COL_BG)
	draw_set_transform(_origin(), 0, Vector2.ONE * _scale_factor())
	if use_book_background and book_texture:
		draw_texture_rect_region(book_texture, Rect2(75, 30, 1770, 1020), BOOK_REGION)
	if _turning:
		if _turn_texture:
			draw_texture_rect_region(_turn_texture, Rect2(75, 30 - 32.0 * 1020.0 / 428.0, 1770, 460.0 * 1020.0 / 428.0), Rect2(112, 140, 672, 460))
		draw_set_transform(Vector2.ZERO)
		return
	if _rules_open:
		_draw_rules()
	else:
		_draw_board_page()
	draw_set_transform(Vector2.ZERO)


func _draw_ancient_board(rect: Rect2) -> void:
	# Keep the generated border slim while preserving the exact clickable 5x5 grid.
	# Nine regions avoid scaling the painted frame into the playable cells.
	var source_edges := [0.0, 60.0, 1194.0, 1254.0]
	var target_x := [rect.position.x - 14, rect.position.x, rect.end.x, rect.end.x + 14]
	var target_y := [rect.position.y - 14, rect.position.y, rect.end.y, rect.end.y + 14]
	for y in 3:
		for x in 3:
			var target := Rect2(target_x[x], target_y[y], target_x[x+1] - target_x[x], target_y[y+1] - target_y[y])
			var source := Rect2(source_edges[x], source_edges[y], source_edges[x+1] - source_edges[x], source_edges[y+1] - source_edges[y])
			draw_texture_rect_region(BOARD_ART, target, source)


func _draw_board_page() -> void:
	_line("The Guardian's Board", 230, 215, 640, 48, INK, true)
	_ornament(300, 240, 500)
	_line("Move your king to the opposite end", 230, 290, 640, 32, GREEN)
	var rect := Rect2(BOARD_LEFT, 315, 530, 530)
	var cell := 106.0
	_draw_ancient_board(rect)
	for y in GRID:
		for x in GRID:
			var c := Vector2i(x, y)
			var r := Rect2(rect.position + Vector2(c) * cell, Vector2.ONE * cell)
			if _threats.has(c):
				draw_rect(r.grow(-2), Color(RED, 0.17))
				# Small corner hatching marks watched terrain, never a move marker.
				for i in 3:
					var offset := float(i * 7)
					draw_line(r.position + Vector2(5 + offset, 5), r.position + Vector2(5, 5 + offset), Color(RED, 0.6), 2)
			if c == _last_from or c == _last_to:
				draw_rect(r.grow(-5), Color(COL_GOLD, 0.7), false, 3)
			if y == 0: _draw_exit_chevron(r)
			if _state == State.PLAYING and _legal_target(c):
				draw_rect(r.grow(-5), Color(GREEN, 0.16 if c != _hover else 0.30))
				draw_rect(r.grow(-5), GREEN, false, 3)
				if not _occupied.has(c):
					draw_circle(r.get_center(), 9, GREEN)
			if _input_devices.controller_active and c == _controller_cell and not _rules_open:
				draw_rect(r.grow(-4), Color("edc87a"), false, 4.0)
	for e in _enemies:
		var pos: Vector2i = e["pos"]
		_draw_piece(FONT, e["type"], rect.position + (Vector2(pos) + Vector2.ONE * 0.5) * cell, cell, false)
		if _legal_target(pos):
			draw_arc(rect.position + (Vector2(pos) + Vector2.ONE * 0.5) * cell + Vector2(0, -cell * 0.06), cell * 0.40, 0, TAU, 48, GREEN, 4, true)
	_draw_piece(FONT, Piece.RAJA, rect.position + (Vector2(_raja) + Vector2.ONE * 0.5) * cell, cell, true)
	_line("YOU / RAJA    ·    ONE SQUARE, ANY DIRECTION", 245, 895, 610, 23, INK)
	_line("—  I  —", 250, 967, 600, 23, MUTED)
	_line("Why this trial?", 1020, 215, 630, 43, GREEN, true)
	_ornament(1100, 250, 470)
	_line("A tempting move can leave your king exposed.", 1020, 299, 630, 24, INK)
	_line("Yama’s offer of wealth and pleasure leaves", 1020, 334, 630, 24, INK)
	_line("Nachiketa’s question about death unanswered.", 1020, 369, 630, 24, INK)
	_ornament(1100, 409, 470)
	_line("The legacy of chaturanga", 1020, 467, 630, 34, INK, true)
	var units := [Piece.RATHA, Piece.GAJA, Piece.ASHVA, Piece.PADATI]
	for i in units.size():
		var center := Vector2(1185 + i * 140, 551)
		_draw_piece(FONT, units[i], center, 96, false)
	_line("Chariots, elephants, cavalry, infantry.", 1020, 630, 630, 25, INK)
	_line("Four divisions of an ancient Indian army.", 1010, 665, 650, 24, INK)
	_line("This early Indian board game travelled to Persia", 1010, 720, 650, 24, INK)
	_line("as shatranj, an ancestor of chess.", 1000, 755, 670, 24, INK)
	_line("TURN %02d   /   %s" % [_moves + 1, "GUARDIANS" if _enemy_pending else "YOUR MOVE"], 1070, 825, 530, 24, GREEN)
	_line(_notice, 1000, 885, 670, 23, INK)


func _draw_rules() -> void:
	_line("How to play", 250, 218, 600, 54, INK, true)
	_ornament(300, 258, 500)
	_line("Reach the other side", 220, 345, 660, 52, GREEN, true)
	_line("Move your Raja (YOU) to any safe", 245, 395, 610, 27)
	_line("square in the top row to win.", 245, 431, 610, 27)
	_ornament(345, 474, 410)
	_line("Green dot: move one square.", 245, 540, 610, 27)
	_line("Green ring: capture a guardian.", 245, 597, 610, 27)
	_line("Red hatching: avoid that square.", 245, 654, 610, 27, RED)
	_line("A guardian moves after each turn.", 245, 735, 610, 24, MUTED)
	_line("Know the guardians", 1060, 220, 550, 49, INK, true)
	_ornament(1100, 250, 470)
	var types := [Piece.RATHA, Piece.ASHVA, Piece.GAJA, Piece.PADATI]
	var descriptions := [["Ratha / Chariot", "Straight lines; pieces block its path."], ["Ashva / Horse", "An L-shaped leap: two, then one."], ["Gaja / Elephant", "Leaps exactly two squares diagonally."], ["Padati / Foot soldier", "Steps down; watches diagonally down."]]
	for i in types.size():
		var y := 390.0 + i * 120
		_draw_piece(FONT, types[i], Vector2(RIGHT_PAGE_CENTER - 260, y + 8), 90, false)
		_line(descriptions[i][0], 1190, y, 400, 33, INK, true)
		_line(descriptions[i][1], 1160, y + 38, 470, 22)
		_draw_movement(types[i], Vector2(RIGHT_PAGE_CENTER + 290, y + 5))
	_line("Capture only when no other guardian", 1050, 865, 570, 25, GREEN)
	_line("protects the destination square.", 1050, 896, 570, 25, GREEN)


func _draw_movement(type: int, center: Vector2) -> void:
	for y in range(-2, 3):
		for x in range(-2, 3):
			var r := Rect2(center + Vector2(x, y) * 13 - Vector2.ONE * 6, Vector2.ONE * 12)
			draw_rect(r, Color(COL_GRID, 0.35), false, 1)
			var watched := false
			match type:
				Piece.RATHA: watched = (x == 0 or y == 0) and Vector2i(x, y) != Vector2i.ZERO
				Piece.ASHVA: watched = KNIGHT_OFFSETS.has(Vector2i(x, y))
				Piece.GAJA: watched = GAJA_OFFSETS.has(Vector2i(x, y))
				Piece.PADATI: watched = absi(x) == 1 and y == 1
			if watched: draw_circle(r.get_center(), 3, RED)
			if x == 0 and y == 0: draw_rect(r.grow(-2), INK)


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
	var fill := Color("f5dfb2") if is_player else Color("53372f")
	var glyph := INK if is_player else Color("edc49a")
	var s := rad * 0.62

	if _sprites.has(type):
		var box := cell * 0.80
		if is_player:
			draw_arc(c, cell * 0.43, 0, TAU, 48, GREEN, 2, true)
		draw_texture_rect(_sprites[type], Rect2(c - Vector2(box, box) * 0.5, Vector2(box, box)), false)
		draw_string(font, at + Vector2(-cell * 0.5, cell * 0.46), "YOU" if is_player else PIECE_NAMES[type],
				HORIZONTAL_ALIGNMENT_CENTER, cell, maxi(int(cell * 0.14), 11), INK)
		return

	draw_circle(c + Vector2(2, 4), rad + 2, Color(COL_FRAME, 0.4))
	draw_circle(c, rad, fill)
	if is_player:
		draw_arc(c, rad + 5, 0, TAU, 48, GREEN, 3, true)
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

	draw_string(font, at + Vector2(-cell * 0.5, cell * 0.44), "YOU" if is_player else PIECE_NAMES[type],
			HORIZONTAL_ALIGNMENT_CENTER, cell, maxi(int(cell * 0.15), 11), INK)


func _poly(pts: Array[Vector2], center: Vector2, s: float, col: Color) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(center + p * s)
	draw_colored_polygon(out, col)

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
