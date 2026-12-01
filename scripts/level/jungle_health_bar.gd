extends Control
## Slim, clipped-corner health with an inset track and eased damage.
var player_style := false
var summon_style := false
var max_value: float = 1.0
var value: float = 1.0:
	set(next):
		if next < value:
			trail_delay = 0.32
		value = next
var trail := 1.0
var trail_delay := 0.0
var initialized := false
var displayed := 1.0
var reduced_motion := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var preferences := get_node_or_null("/root/Preferences")
	reduced_motion = preferences != null and bool(preferences.values.get("reduced_motion", false))

func _process(delta: float) -> void:
	var ratio := clampf(value / maxf(1, max_value), 0, 1)
	if not initialized:
		trail = ratio
		displayed = ratio
		initialized = true
	displayed = ratio if reduced_motion else lerpf(displayed, ratio, 1.0 - exp(-delta * 18))
	trail_delay = maxf(0, trail_delay - delta)
	if reduced_motion or ratio > trail:
		trail = ratio
	elif trail_delay <= 0:
		trail = move_toward(trail, ratio, delta * 0.75)
	queue_redraw()

func _cut_shape(rect: Rect2, cut: float) -> PackedVector2Array:
	var c := minf(cut, minf(rect.size.x, rect.size.y) * 0.49)
	var p := rect.position
	var end := rect.end
	return PackedVector2Array([
		p + Vector2(c, 0), Vector2(end.x - c, p.y),
		Vector2(end.x, p.y + c), Vector2(end.x, end.y - c),
		Vector2(end.x - c, end.y), Vector2(p.x + c, end.y),
		Vector2(p.x, end.y - c), p + Vector2(0, c)])

func _cut_fill(rect: Rect2, tint: Color, cut: float = 3.0) -> void:
	if rect.size.x > 0 and rect.size.y > 0:
		draw_colored_polygon(_cut_shape(rect, cut), tint)

func _draw() -> void:
	var frame := Rect2(Vector2.ZERO, size)
	var accent := Color("b19d77") if player_style else Color("b3937c")
	if summon_style:
		accent = Color("b3a0bf")
	_cut_fill(frame.grow(2), Color(0.025, 0.04, 0.035, 0.8), 6)
	_cut_fill(frame, accent.darkened(0.22), 5)
	_cut_fill(frame.grow(-1), Color("1b2521"), 4)
	var inner := frame.grow(-2 if summon_style else -3)
	_cut_fill(inner, Color("29302a"), 2)
	if trail - displayed > 0.001:
		_cut_fill(Rect2(inner.position, Vector2(inner.size.x * trail, inner.size.y)), Color("f6c577"), 2)
	var fill := Color("c7b998") if player_style else Color("bf5656")
	if summon_style:
		fill = Color("9874b3")
	if player_style and displayed <= 0.25:
		fill = Color("c17b68")
	var width := inner.size.x * displayed
	_cut_fill(Rect2(inner.position, Vector2(width, inner.size.y)), fill, 2)
	if width > 6 and inner.size.y > 2:
		draw_line(inner.position + Vector2(2, 0), inner.position + Vector2(width - 2, 0), fill.lightened(0.17), 1)
	if summon_style:
		return
	var middle := size.y * 0.5
	draw_polyline(PackedVector2Array([Vector2(-5, 3), Vector2(-8, middle), Vector2(-5, size.y - 3)]), Color(accent, 0.65), 1)
	draw_polyline(PackedVector2Array([Vector2(size.x + 5, 3), Vector2(size.x + 8, middle), Vector2(size.x + 5, size.y - 3)]), Color(accent, 0.65), 1)
