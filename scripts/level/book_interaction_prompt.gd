extends Control
const FONT: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const KEY_FONT: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
const PAPER: String = "res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Content/5 Holders/"
const INK: Color = Color("302735")
var fade: Tween
var requested: bool = false

func _ready() -> void:
	name = "BookInteractionPrompt"
	size = Vector2(238,54)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for index: int in range(3):
		var paper: TextureRect = TextureRect.new()
		paper.texture = load(PAPER+str(19+index)+".png")
		paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		paper.position = Vector2(0 if index == 0 else (30 if index == 1 else 208),0)
		paper.size = Vector2(178 if index == 1 else 30,54)
		paper.modulate = Color(.79,.75,.7)
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(paper)
	var badge: Panel = Panel.new()
	badge.position = Vector2(15,10)
	badge.size = Vector2(33,33)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("d1ba92")
	style.border_color = Color("866346")
	style.set_border_width_all(1)
	badge.add_theme_stylebox_override("panel",style)
	add_child(badge)
	label("E",Vector2(15,10),Vector2(33,33),25,KEY_FONT,true)
	label("Hear Betal",Vector2(60,6),Vector2(163,42),29,FONT)
	modulate.a = 0
	hide()

func follow_world(target: Node2D) -> void:
	var screen_position: Vector2 = target.get_global_transform_with_canvas() * Vector2(-65,-46)
	var bounds: Vector2 = get_viewport_rect().size
	position = (screen_position-Vector2(size.x*.5,size.y)).clamp(Vector2(24,24),bounds-size-Vector2(24,24)).round()

func label(text_value: String, at: Vector2, extent: Vector2, font_size: int, font: Font, centered: bool = false) -> void:
	var node: Label = Label.new()
	node.text = text_value
	node.position = at
	node.size = extent
	node.add_theme_font_override("font",font)
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",INK)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(node)

func set_available(available: bool) -> void:
	if requested == available:
		return
	requested = available
	if fade != null:
		fade.kill()
	if available:
		show()
	fade = create_tween()
	fade.tween_property(self,"modulate:a",1.0 if available else 0.0,.16)
	if not available:
		fade.tween_callback(hide)
