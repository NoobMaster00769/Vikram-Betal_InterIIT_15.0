extends Control
## Draw only while the hold progress changes.
var progress: float = 0.0:
	set(value):
		progress = value
		queue_redraw()

func _draw() -> void:
	if progress <= 0.0:
		return
	draw_arc(Vector2(42, 42), 26, -PI / 2.0, TAU * progress - PI / 2.0, 48, Color("e8dcc3"), 4.0, true)
