extends Control
## Keep the host paused until the last closing frame has played.
signal finished
const OPENING = preload("res://scripts/minigames/book_opening.gd")
var show_level_behind := false
var elapsed := 0.0
var done := false

func _ready() -> void:
	name = "BookClosing"
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 110
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if show_level_behind:
		OPENING.cover_book(self)
	var preferences := get_node_or_null("/root/Preferences")
	if preferences != null and bool(preferences.values.get("reduced_motion", false)):
		_finish.call_deferred()

func _process(delta: float) -> void:
	elapsed += delta
	if not show_level_behind:
		modulate.a = smoothstep(0.0, 0.10, elapsed)
	if elapsed >= 0.62:
		_finish()
	else:
		queue_redraw()

func _finish() -> void:
	if done:
		return
	done = true
	finished.emit()
	queue_free()

func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), OPENING.LEVEL_TINT if show_level_behind else Color("0e1423"))
	var fit := minf(size.x / 1920.0, size.y / 1080.0)
	draw_set_transform((size - Vector2(1920,1080) * fit) * 0.5, 0, Vector2.ONE * fit)
	var frame := 3 if elapsed < 0.14 else (2 if elapsed < 0.28 else (1 if elapsed < 0.42 else 0))
	var growth := lerpf(1.0, 0.78, smoothstep(0.02, 0.14, elapsed))
	var ratio := 1020.0 / 428.0
	var bounds := Rect2(75, 30 - 76 * ratio, 1770, 512 * ratio)
	bounds.position = Vector2(960,540) + (bounds.position - Vector2(960,540)) * growth
	bounds.size *= growth
	draw_texture_rect_region(OPENING.FRAMES[frame], bounds, Rect2(112,96,672,512), Color(1,1,1,1.0 - smoothstep(0.50,0.62,elapsed)))
