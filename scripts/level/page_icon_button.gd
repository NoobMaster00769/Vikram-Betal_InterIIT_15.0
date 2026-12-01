extends Button

const PAGE_TEXTURE = preload("res://assets/castle/clue_page.svg")

func _ready() -> void:
	tooltip_text = "Read clue page (Tab)"
	accessibility_name = "Read clue page"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for event: String in ["mouse_entered","mouse_exited","focus_entered","focus_exited"]:
		connect(event,queue_redraw)
	resized.connect(queue_redraw)

func _draw() -> void:
	var center := size*0.5
	var paper_size := PAGE_TEXTURE.get_size()*0.72
	draw_texture_rect(PAGE_TEXTURE,Rect2(center-paper_size*0.5,paper_size),false)
	if is_hovered() or has_focus():
		draw_arc(center,31,0,TAU,40,Color("c9a36d"),1.5,true)
