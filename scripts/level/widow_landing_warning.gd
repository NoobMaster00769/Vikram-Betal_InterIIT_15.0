extends RefCounted
## A low, ember-lined scorch mark with bright edges at the hit zone limits.

static func draw_on(canvas: CanvasItem, origin: Vector2, reach: float) -> void:
	var center := origin.round() + Vector2(0, -8)
	var ash := Color("391c23")
	var ember := Color("c85242")
	var hot := Color("ff955e")
	# Draw in whole-pixel bands so the edges match the arena sprites.
	for y in range(-6, 8):
		var radius := roundf(reach * sqrt(1.0 - pow(float(y) / 8.0, 2.0)))
		var start := center + Vector2(-radius, y)
		canvas.draw_rect(Rect2(start, Vector2(radius * 2.0, 1)), Color(ash, 0.43))
		for x in [-radius, radius - 2.0]:
			canvas.draw_rect(Rect2(center + Vector2(x, y), Vector2(2, 1)), Color(ember, 0.86))
	for index in range(21):
		var x := roundf(lerpf(-reach + 5.0, reach - 5.0, index / 20.0))
		var rim := roundf(7.0 * sqrt(1.0 - pow(x / reach, 2.0)))
		var y := rim if index % 3 != 1 else -rim
		var width := 2 + index % 4
		canvas.draw_rect(Rect2(center + Vector2(x, y), Vector2(width, 1)), ember)
		if index % 3 == 0:
			canvas.draw_rect(Rect2(center + Vector2(x, y - 2), Vector2(2, 1)), hot)
	for side in [-1, 1]:
		var edge := origin.round() + Vector2(side * (reach - 3.0), -7)
		canvas.draw_rect(Rect2(edge, Vector2(2, 5)), hot)
		canvas.draw_rect(Rect2(edge + Vector2(-side * 2, -3), Vector2(2, 2)), ember)
