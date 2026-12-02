extends Control
const KEY_FONT: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
const PAPER: String = "res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Content/5 Holders/"
const INK: Color = Color("302735")
var fade: Tween
var requested: bool = false
var content: MarginContainer
var caption: Label
var paper_pieces: Array[TextureRect] = []

func _ready() -> void:
	name = "BookInteractionPrompt"
	size = Vector2(190,50)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	content = MarginContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left","right"]:
		content.add_theme_constant_override("margin_"+side,14)
	for side: String in ["top","bottom"]:
		content.add_theme_constant_override("margin_"+side,8)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",10)
	content.add_child(row)
	var badge: PanelContainer = PanelContainer.new()
	badge.name = "KeyBadge"
	badge.custom_minimum_size = Vector2(32,32)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("d1ba92")
	style.border_color = Color("866346")
	style.set_border_width_all(1)
	badge.add_theme_stylebox_override("panel",style)
	var key: Label = make_label("E")
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(key)
	key.minimum_size_changed.connect(_fit_content.call_deferred)
	row.add_child(badge)
	caption = make_label("Hear Betal")
	caption.name = "Caption"
	row.add_child(caption)
	for index: int in range(3):
		var paper: TextureRect = TextureRect.new()
		paper.texture = load(PAPER+str(19+index)+".png")
		paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		paper.position = Vector2(0.0 if index == 0 else (24.0 if index == 1 else size.x-24.0),0)
		paper.size = Vector2(size.x-48.0 if index == 1 else 24.0,size.y)
		paper.modulate = Color(.79,.75,.7)
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(paper)
		paper_pieces.append(paper)
	add_child(content)
	content.size = size
	_fit_content.call_deferred()
	modulate.a = 0
	hide()

func set_caption(value: String) -> void:
	if caption.text == value:
		return
	caption.text = value
	_fit_content.call_deferred()

func _fit_content() -> void:
	size = content.get_combined_minimum_size().ceil()
	content.size = size
	for index: int in range(paper_pieces.size()):
		paper_pieces[index].position = Vector2(0.0 if index == 0 else (24.0 if index == 1 else size.x-24.0),0)
		paper_pieces[index].size = Vector2(size.x-48.0 if index == 1 else 24.0,size.y)

func follow_world(target: Node2D, offset: Vector2 = Vector2(45,-46)) -> void:
	var screen_position: Vector2 = target.get_global_transform_with_canvas() * offset
	var bounds: Vector2 = get_viewport_rect().size
	position = (screen_position-Vector2(size.x*.5,size.y)).clamp(Vector2(24,24),bounds-size-Vector2(24,24)).round()

func make_label(text_value: String) -> Label:
	var node: Label = Label.new()
	node.text = text_value
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font",KEY_FONT)
	node.add_theme_font_size_override("font_size",26)
	node.add_theme_color_override("font_color",INK)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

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
