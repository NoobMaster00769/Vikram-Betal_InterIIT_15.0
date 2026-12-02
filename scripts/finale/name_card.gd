extends Control
var title: Label
var glow: Sprite2D
var data: Dictionary = {}
var variants: Array[String] = []

func configure(config: Dictionary, radial: Texture2D, font: Font) -> void:
	data = config
	variants.clear()
	for spacing: String in ["   ", "  ", " ", ""]:
		variants.append(spacing.join(str(data.get("title", "THE TANTRIK")).split("")))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow = Sprite2D.new()
	glow.texture = radial
	glow.position = Vector2(960, 520)
	glow.scale = Vector2(9, 1.8)
	glow.modulate = Color("ff6a2b")
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = blend
	add_child(glow)
	title = Label.new()
	title.position = Vector2(140, 440)
	title.size = Vector2(1640, 180)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", int(data.get("font_size", 96)))
	title.add_theme_color_override("font_color", Color("fff1d6"))
	title.add_theme_color_override("font_outline_color", Color("121019"))
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.add_theme_constant_override("shadow_offset_y", 5)
	add_child(title)
	visible = false

func update_time(time: float) -> void:
	var local: float = time - float(data.get("t", 11.4))
	visible = bool(data.get("enabled", true)) and local >= 0 and local < float(data.get("duration", 1.2))
	if not visible: return
	title.text = variants[0 if local < .15 else (1 if local < .3 else (2 if local < .5 else 3))]
	modulate.a = clampf(local / .12, 0, 1)
	glow.modulate.a = .35 * (1.0 - clampf(local / 1.5, 0, 1))
