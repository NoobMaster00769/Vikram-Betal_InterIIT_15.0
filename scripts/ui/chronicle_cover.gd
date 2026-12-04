extends SubViewport
## The printed cover shared by the main-menu opening and the victory close.

const COVER := preload("res://assets/menu/splash/chronicle_cover.svg")
const SERIF := preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const LORA := preload("res://assets/fonts/Lora.ttf")

func _ready() -> void:
	size = Vector2i(600, 756)
	transparent_bg = true
	disable_3d = true
	render_target_update_mode = UPDATE_ONCE
	var art := TextureRect.new()
	art.texture = COVER
	# The back cover's binding is on the right; lettering stays readable.
	art.flip_h = true
	art.size = Vector2(size)
	add_child(art)
	_cover_label("Katha", Rect2(85, 204, 430, 103), 86, SERIF)
	_cover_label("Chakra", Rect2(85, 290, 430, 83), 68, SERIF)
	_cover_label("A world in every tale", Rect2(80, 590, 440, 40), 17, LORA)
	_cover_label("A chronicle of promises & spirits", Rect2(80, 629, 440, 32), 14, LORA)

func _cover_label(text: String, bounds: Rect2, font_size: int, font: Font) -> void:
	var label := Label.new()
	label.text = text
	label.position = bounds.position
	label.size = bounds.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("d9bd83"))
	label.add_theme_color_override("font_shadow_color", Color("1c1523"))
	label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(label)
