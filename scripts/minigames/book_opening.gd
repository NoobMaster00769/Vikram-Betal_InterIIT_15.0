extends Control
## Shared 0.62-second opening. Underlying puzzle state never changes.
const FRAMES: Array[Texture2D] = [
	preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Open/1.png"),
	preload("res://assets/ui/failure/book_open_2.png"),
	preload("res://assets/ui/failure/book_open_3.png"),
	preload("res://assets/ui/failure/ornamented_book.png")
]
const TURN_FRAMES: Array[Texture2D] = [
	FRAMES[3],
	preload("res://assets/ui/failure/book_turn_2.png"),
	preload("res://assets/ui/failure/book_turn_3.png"),
	preload("res://assets/ui/failure/book_turn_4.png"),
	preload("res://assets/ui/failure/book_turn_5.png"),
	preload("res://assets/ui/failure/book_turn_6.png"),
	preload("res://assets/ui/failure/book_turn_7.png"),
	FRAMES[3],
]

static func turn_frames(left: bool) -> Array[Texture2D]:
	var frames := TURN_FRAMES.duplicate()
	if not left:
		frames.reverse()
	return frames

const LEVEL_TINT := Color(0.055, 0.078, 0.137, 0.91)
var show_level_behind := false
var covered_children: Array[CanvasItem] = []
var book_modulate: Color
var elapsed: float = 0.0
var active: bool = true
var focus_before: WeakRef

func _ready() -> void:
	name = "BookOpening"
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner != null:
		focus_before = weakref(focus_owner)
		focus_owner.release_focus()
	if show_level_behind:
		book_modulate = get_parent().self_modulate
		covered_children = cover_book(self)
	var preferences := get_node_or_null("/root/Preferences")
	if preferences != null and bool(preferences.values.get("reduced_motion", false)):
		finish()

func _process(delta: float) -> void:
	elapsed += delta
	if not show_level_behind:
		modulate.a = 1.0 - smoothstep(0.48, 0.62, elapsed)
	if elapsed >= 0.62:
		finish()
	else:
		queue_redraw()

func finish() -> void:
	if not active:
		return
	active = false
	hide()
	if show_level_behind:
		get_parent().self_modulate = book_modulate
		for child in covered_children:
			if is_instance_valid(child):
				child.show()
	if focus_before != null:
		var previous = focus_before.get_ref()
		if is_instance_valid(previous) and previous.is_visible_in_tree():
			previous.grab_focus()
	queue_free()

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if OS.is_debug_build() and (event.keycode == KEY_F2 or event.physical_keycode == KEY_F2):
			finish()
			return
	get_viewport().set_input_as_handled()

static func cover_book(transition: Control) -> Array[CanvasItem]:
	var book := transition.get_parent() as Control
	var covered: Array[CanvasItem] = []
	book.self_modulate.a = 0.0
	for child in book.get_children():
		if child is CanvasItem and child != transition and child.visible:
			child.hide()
			covered.append(child)
	return covered

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), LEVEL_TINT if show_level_behind else Color("0e1423"))
	var fit := minf(size.x / 1920.0, size.y / 1080.0)
	draw_set_transform((size - Vector2(1920,1080) * fit) * 0.5, 0, Vector2.ONE * fit)
	var frame := 0 if elapsed < 0.10 else (1 if elapsed < 0.22 else (2 if elapsed < 0.34 else 3))
	var settle := smoothstep(0.34, 0.48, elapsed)
	var growth := lerpf(0.78, 1.0, settle)
	var ratio := 1020.0 / 428.0
	var bounds := Rect2(75, 30 - 76 * ratio, 1770, 512 * ratio)
	bounds.position = Vector2(960,540) + (bounds.position - Vector2(960,540)) * growth
	bounds.size *= growth
	draw_texture_rect_region(FRAMES[frame], bounds, Rect2(112,96,672,512))
