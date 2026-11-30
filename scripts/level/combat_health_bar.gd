extends RefCounted

const DAMAGE_HOLD := 0.32

var target := 1.0
var fill_fraction := 1.0
var trail_fraction := 1.0
var hold_left := 0.0

func snap(fraction: float) -> void:
	target = fraction
	fill_fraction = fraction
	trail_fraction = fraction
	hold_left = 0.0

func set_fraction(fraction: float) -> void:
	if fraction >= target:
		snap(fraction)
		return
	trail_fraction = maxf(trail_fraction, fill_fraction)
	target = fraction
	hold_left = DAMAGE_HOLD

func advance(delta: float) -> bool:
	if fill_fraction == target and trail_fraction == target:
		return false
	fill_fraction = _ease(fill_fraction, target, 24.0, delta)
	hold_left = maxf(0.0, hold_left - delta)
	if hold_left == 0.0:
		trail_fraction = maxf(fill_fraction, _ease(trail_fraction, target, 6.5, delta))
	return true

func _ease(value: float, goal: float, rate: float, delta: float) -> float:
	var next := lerpf(value, goal, 1.0 - exp(-rate * delta))
	return goal if absf(next - goal) < 0.001 else next

static func draw_meter(canvas: CanvasItem, rect: Rect2, fraction: float, trail: float, accent: Color, fill: Color) -> void:
	var edge := maxf(0.65, rect.size.y * 0.12)
	canvas.draw_rect(rect.grow(edge * 2.0), Color("#141719d8"))
	canvas.draw_rect(rect.grow(edge), accent.darkened(0.36))
	canvas.draw_rect(rect, Color("#27282b"))
	var loss := Rect2(rect.position + Vector2(rect.size.x * fraction, 0), Vector2(rect.size.x * (trail - fraction), rect.size.y))
	if loss.size.x > 0.0:
		canvas.draw_rect(loss, Color("#d94f55"))
	var inner := rect
	inner.size.x *= fraction
	if inner.size.x > 0.0:
		canvas.draw_rect(inner, fill)
		var light := inner
		light.size.y = maxf(0.65, rect.size.y * 0.24)
		canvas.draw_rect(light, fill.lightened(0.16))
