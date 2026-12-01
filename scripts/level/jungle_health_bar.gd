extends Control
## Continuous health with eased fill, a delayed damage trail, and brief impact glow.
var player_style := false
var max_value: float = 1.0
var value: float = 1.0:
	set(next):
		if next < value:
			trail_delay = 0.28
			hit_pulse = 1.0
		value = next
var trail := 1.0
var trail_delay := 0.0
var initialized := false
var displayed := 1.0
var hit_pulse := 0.0
var clock := 0.0
var reduced_motion := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var preferences := get_node_or_null("/root/Preferences")
	reduced_motion = preferences != null and bool(preferences.values.get("reduced_motion", false))

func _process(delta: float) -> void:
	clock += delta
	hit_pulse = maxf(0, hit_pulse - delta * 3.2)
	var ratio := clampf(value / maxf(1, max_value), 0, 1)
	if not initialized:
		trail = ratio
		displayed = ratio
		initialized = true
	displayed = ratio if reduced_motion else lerpf(displayed, ratio, 1.0 - exp(-delta * 18))
	trail_delay = maxf(0, trail_delay - delta)
	if ratio > trail:
		trail = ratio
	elif trail_delay <= 0:
		trail = move_toward(trail, ratio, delta * 0.85)
	queue_redraw()

func _draw() -> void:
	var ratio := clampf(value / maxf(1, max_value), 0, 1)
	var gold := Color("b49a62")
	var inner := Rect2(3, 3, maxf(0, size.x - 6), maxf(0, size.y - 6))
	if player_style:
		_draw_player(inner, ratio)
	else:
		draw_rect(Rect2(Vector2(-3, -3), size + Vector2(6, 6)), Color(0.02, 0.025, 0.02, 0.8))
		draw_rect(Rect2(Vector2.ZERO, size), gold, false, 1)
		draw_rect(inner, Color("1c211d"))
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * trail, inner.size.y)), Color("c7a26c"))
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * ratio, inner.size.y)), Color("9b463f"))
		draw_line(inner.position, inner.position + Vector2(inner.size.x * ratio, 0), Color("de9674"), 1)
		for x: float in [-9.0, size.x + 9.0]:
			var middle := Vector2(x, size.y * 0.5)
			draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -4), middle + Vector2(4, 0), middle + Vector2(0, 4), middle + Vector2(-4, 0)]), gold)

func _pill(rect: Rect2, tint: Color) -> void:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var radius := minf(rect.size.y, rect.size.x) * 0.5
	draw_rect(Rect2(rect.position + Vector2(radius, 0), Vector2(maxf(0, rect.size.x - radius * 2), rect.size.y)), tint)
	draw_circle(rect.position + Vector2(radius, rect.size.y * 0.5), radius, tint, true, -1, true)
	draw_circle(rect.position + Vector2(rect.size.x - radius, rect.size.y * 0.5), radius, tint, true, -1, true)

func _draw_player(inner: Rect2, ratio: float) -> void:
	var fill := Color("e5ac4f") if ratio > 0.25 else Color("e3664c")
	if hit_pulse > 0 and not reduced_motion:
		_pill(Rect2(Vector2(-4, -4), size + Vector2(8, 8)), Color(1, 0.5, 0.23, hit_pulse * 0.18))
	_pill(Rect2(Vector2(-1, -1), size + Vector2(2, 2)), Color("967b43"))
	_pill(Rect2(Vector2.ZERO, size), Color("0e1b19"))
	_pill(inner, Color("283029"))
	_pill(Rect2(inner.position, Vector2(inner.size.x * maxf(trail, displayed), inner.size.y)), Color("a74d30"))
	var fluid_width := inner.size.x * displayed
	_pill(Rect2(inner.position, Vector2(fluid_width, inner.size.y)), fill)
	if fluid_width > 12:
		_pill(Rect2(inner.position + Vector2(3, 2), Vector2(fluid_width - 6, inner.size.y * 0.33)), Color(1, 0.91, 0.59, 0.52))
		var shimmer := 0.5 if reduced_motion else 0.45 + sin(clock * 3) * 0.12
		draw_line(inner.position + Vector2(fluid_width - 4, 4), inner.position + Vector2(fluid_width - 4, inner.size.y - 4), Color(1, 0.95, 0.7, shimmer), 1.4, true)
