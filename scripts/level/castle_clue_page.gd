extends Node2D
var clock: float = 0
func _process(delta: float) -> void:
	if visible:
		clock += delta
		queue_redraw()
func _draw() -> void:
	var offset := Vector2(0,sin(clock*2.5)*1.3)
	draw_circle(offset,12,Color(0.88,0.69,0.35,0.08))
	draw_rect(Rect2(offset+Vector2(-6,-8),Vector2(12,16)),Color("6b5037"))
	draw_rect(Rect2(offset+Vector2(-5,-7),Vector2(10,14)),Color("e7d2aa"))
	for i: int in range(3):
		draw_line(offset+Vector2(-3,-3+i*3),offset+Vector2(3,-3+i*3),Color("765c44"),1)
