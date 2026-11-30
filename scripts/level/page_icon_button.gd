extends Button
## A small paper keepsake, with the four seal inks visible on its face.
func _ready() -> void:
	text = ""
	tooltip_text = "Read clue page (Tab)"
	accessibility_name = "Read clue page"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for event: String in ["mouse_entered","mouse_exited","focus_entered","focus_exited"]:
		connect(event,queue_redraw)
	resized.connect(queue_redraw)

func _draw() -> void:
	draw_set_transform(size*0.5)
	var outline := PackedVector2Array([Vector2(-18,-25),Vector2(8,-25),Vector2(20,-13),Vector2(20,25),Vector2(-18,25),Vector2(-18,-25)])
	draw_colored_polygon(outline+PackedVector2Array(),Color("72523a"))
	draw_colored_polygon(PackedVector2Array([Vector2(-16,-23),Vector2(7,-23),Vector2(18,-12),Vector2(18,23),Vector2(-16,23)]),Color("eed3a2"))
	draw_colored_polygon(PackedVector2Array([Vector2(7,-23),Vector2(7,-12),Vector2(18,-12)]),Color("b9986c"))
	for i: int in range(4):
		var tint: Color = [Color("8b631f"),Color("a34539"),Color("48745a"),Color("40588c")][i]
		draw_circle(Vector2(-8,-6+i*7),2,tint)
		draw_line(Vector2(-2,-6+i*7),Vector2(11,-6+i*7),tint,1.4,true)
	if is_hovered() or has_focus():
		draw_arc(Vector2.ZERO,31,0,TAU,40,Color("c9a36d"),1.5,true)
	draw_set_transform(Vector2.ZERO)
