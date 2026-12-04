extends Button

const PAGE_TEXTURE = preload("res://assets/castle/clue_page.svg")

var icon_art: Texture2D = PAGE_TEXTURE
var icon_scale := 0.72
var icon_caption := "Read clue page (Tab)"
var icon_accessibility := "Read clue page"
var flying_to_slot := false

func _ready() -> void:
	tooltip_text = icon_caption
	accessibility_name = icon_accessibility
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for event: String in ["mouse_entered","mouse_exited","focus_entered","focus_exited"]:
		connect(event,queue_redraw)
	resized.connect(queue_redraw)

func _draw() -> void:
	var center := size*0.5
	var paper_size := icon_art.get_size()*icon_scale
	draw_texture_rect(icon_art,Rect2(center-paper_size*0.5,paper_size),false)
	if is_hovered() or has_focus():
		draw_arc(center,31,0,TAU,40,Color("c9a36d"),1.5,true)
