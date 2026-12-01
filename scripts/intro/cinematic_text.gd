extends Control
## Build glyphs once, then animate spacing without reshaping text every frame.
var entries: Array[Dictionary] = []

func configure(data: Array, fallback_font: Font) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	entries.clear()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item: Dictionary in data:
		var font: Font = fallback_font
		var font_path: String = str(item.get("font", ""))
		if not font_path.is_empty() and ResourceLoader.exists(font_path):
			font = load(font_path) as Font
		if font == null:
			font = ThemeDB.fallback_font
		var font_size: int = int(item.get("font_size", 72))
		var content: String = str(item.get("text", ""))
		var group: Control = Control.new()
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.name = str(item.get("id", "CinematicText"))
		add_child(group)
		var glyphs: Array[Label] = []
		var glow_glyphs: Array[Label] = []
		var widths: PackedFloat32Array = PackedFloat32Array()
		var width: float = 0.0
		for character: String in content:
			var advance: float = font.get_string_size(character, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			widths.append(advance)
			width += advance
			if item.has("glow_color"):
				var glow: Label = glyph(group, character, font, font_size, Color(item.glow_color))
				glow.add_theme_color_override("font_outline_color", Color(item.glow_color))
				glow.add_theme_constant_override("outline_size", int(item.get("glow_size", 8)))
				var blend: CanvasItemMaterial = CanvasItemMaterial.new()
				blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
				glow.material = blend
				glow.modulate.a = 0.25
				glow_glyphs.append(glow)
			# Bright parchment lettering remains readable over fire, sky and silhouettes.
			var label: Label = glyph(group, character, font, font_size, Color("fff1d6"))
			glyphs.append(label)
		var anchor: Array = item.get("anchor", [0.5, 0.5])
		group.position = Vector2(float(anchor[0]) * 1920, float(anchor[1]) * 1080 - font.get_height(font_size) * 0.5)
		entries.append({"group": group, "data": item, "glyphs": glyphs, "glows": glow_glyphs, "widths": widths, "width": width})
	update_time(0.0)

func glyph(parent: Control, character: String, font: Font, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = character
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("121019"))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 4)
	parent.add_child(label)
	return label

func update_time(time: float) -> void:
	for entry: Dictionary in entries:
		var data: Dictionary = entry.data
		var elapsed: float = time - float(data.get("t", 0.0))
		var group: Control = entry.group
		group.visible = elapsed >= 0.0
		group.modulate.a = clampf(elapsed / maxf(0.01, float(data.get("fade_in", 0.3))), 0.0, 1.0)
		if data.has("fade_out_at"):
			group.modulate.a *= 1.0 - clampf((time - float(data.fade_out_at)) / float(data.get("fade_out", 0.3)), 0.0, 1.0)
		var progress: float = smoothstep(0.0, float(data.get("spacing_duration", 1.5)), elapsed)
		var gap: float = lerpf(float(data.get("spacing_from", 0.0)), float(data.get("spacing_to", 0.0)), progress)
		var count: int = entry.glyphs.size()
		var x: float = -(float(entry.width) + gap * maxi(0, count - 1)) * 0.5
		for index: int in range(count):
			(entry.glyphs[index] as Label).position.x = x
			if not entry.glows.is_empty():
				(entry.glows[index] as Label).position.x = x
			x += float(entry.widths[index]) + gap
