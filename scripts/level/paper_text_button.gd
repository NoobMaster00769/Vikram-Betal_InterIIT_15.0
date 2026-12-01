extends Button

const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const INK := Color("302735")
const ACTIVE_INK := Color("913d32")
var underline_on_highlight := true

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_font_override("font", FONT)
	add_theme_font_size_override("font_size", 30)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_color_override("font_color", INK)
	for state in ["hover", "pressed", "focus"]:
		add_theme_color_override("font_" + state + "_color", ACTIVE_INK)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func _draw() -> void:
	if underline_on_highlight and not disabled and (is_hovered() or has_focus()):
		var baseline := size.y * 0.5 + minf(18.0, size.y * 0.42)
		draw_line(Vector2(35, baseline), Vector2(size.x - 35, baseline), ACTIVE_INK, 1.4, true)
