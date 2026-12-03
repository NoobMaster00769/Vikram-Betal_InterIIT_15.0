extends Node2D
## A continuous cover rotation and page curls that end on the authored menu art.
const PAPER: Texture2D = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/Book Open and Close/Style 2/Open/4.png")
const COVER := preload("res://assets/menu/splash/chronicle_cover.svg")
const TURN := preload("res://shaders/startup_page_turn.gdshader")
const SERIF := preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const LORA := preload("res://assets/fonts/Lora.ttf")
const STORY_INK := preload("res://shaders/startup_story_ink.gdshader")
const STORY_PAGES := preload("res://scripts/menu/book_story_pages.gd")
const HINGE := Vector2(960, 220)
const PAGE_SIZE := Vector2(595.8, 748.8)
const PAGE_COUNT := 16

var cover: MeshInstance2D
var sheets: Array[MeshInstance2D] = []
var left_paper: Sprite2D
var right_paper: Sprite2D
var menu: Control
var left_faces: Array[Texture2D] = []
var right_faces: Array[Texture2D] = []
var sheet_amounts: Array[float] = []
var page_viewports: Array[SubViewport] = []
var cover_viewport: SubViewport
var left_texture: AtlasTexture
var right_texture: AtlasTexture
var turn_mesh: ArrayMesh

func _ready() -> void:
	left_texture = _crop(Rect2(118, 181, 330, 416))
	right_texture = _crop(Rect2(448, 181, 331, 416))
	turn_mesh = _grid()
	right_paper = _make_paper(right_texture, HINGE)
	left_paper = _make_paper(left_texture, HINGE - Vector2(594, 0))
	left_paper.hide()
	_make_story_pages()
	left_paper.texture = left_faces[0]
	right_paper.texture = right_faces[0]
	left_paper.scale = Vector2(594.0 / 600.0, 748.8 / 756.0)
	right_paper.scale = Vector2(595.8 / 600.0, 748.8 / 756.0)
	left_paper.modulate = Color.WHITE
	right_paper.modulate = Color.WHITE
	_make_cover_texture()
	cover = _sheet(cover_viewport.get_texture(), right_faces[0], true)
	for i in PAGE_COUNT:
		var sheet := _sheet(left_faces[i], right_faces[i + 1], false)
		sheet.z_index = i + 1
		# Slightly different lifts separate the thin leaves during the fast riffle.
		sheet.material.set_shader_parameter("lift", 88.0 + float(i % 4) * 12.0)
		sheet.hide()
		sheets.append(sheet)
		sheet_amounts.append(0.0)
	set_opening(0.0)

func _make_story_pages() -> void:
	# Every front and reverse is a separate illustration. Number the spreads
	# backwards to the menu, and print each once for both opening and closing.
	for i in PAGE_COUNT:
		left_faces.append(_story_page(_roman(34 - i * 2), STORY_PAGES.SPREADS[i][0], true))
		right_faces.append(_story_page(_roman(35 - i * 2), STORY_PAGES.SPREADS[i][1], false))
	left_faces.append(_menu_page(true))
	right_faces.append(_menu_page(false))

func _roman(number: int) -> String:
	var result := ""
	for entry in [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]:
		while number >= entry[0]:
			result += entry[1]
			number -= entry[0]
	return result

func _page_viewport(left: bool) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = "IllustratedPage%d" % page_viewports.size()
	viewport.size = Vector2i(600, 756)
	viewport.disable_3d = true
	viewport.gui_disable_input = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	page_viewports.append(viewport)
	var paper := TextureRect.new()
	paper.texture = left_texture if left else right_texture
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.size = Vector2(600, 756)
	paper.modulate = Color(0.79, 0.75, 0.7)
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport.add_child(paper)
	return viewport

func _story_page(number: String, scene: Dictionary, left: bool) -> Texture2D:
	var viewport := _page_viewport(left)
	viewport.set_meta("story_art", scene.art)
	viewport.set_meta("story_title", scene.title)
	_page_label(viewport, "F R O M   T H E   C H R O N I C L E", Rect2(45, 62, 510, 32), 16, LORA, Color("796044"))
	_page_label(viewport, scene.title, Rect2(40, 113, 520, 78), 43, SERIF, Color("443039"))
	var layers: Array[String] = []
	if scene.has("setting"):
		layers.append(scene.setting)
	layers.append(scene.art)
	if scene.has("companion"):
		layers.append(scene.companion)
	for i in layers.size():
		var image := TextureRect.new()
		image.texture = load("res://assets/%s.png" % layers[i])
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.position = Vector2(59, 240)
		image.size = Vector2(482, 272)
		image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var ink := ShaderMaterial.new()
		ink.shader = STORY_INK
		var background: bool = scene.has("setting") and i == 0
		ink.set_shader_parameter("ink_color", Color("493c3c") if background else Color("302735"))
		ink.set_shader_parameter("density", 0.46 if background else 0.88)
		image.material = ink
		viewport.add_child(image)
	var marks := Control.new()
	viewport.add_child(marks)
	marks.draw.connect(func():
		var color := Color(0.42, 0.3, 0.22, 0.5)
		for y in [210.0, 548.0]:
			marks.draw_line(Vector2(82, y), Vector2(267, y), color, 1.0, true)
			marks.draw_line(Vector2(333, y), Vector2(518, y), color, 1.0, true)
			marks.draw_colored_polygon(PackedVector2Array([Vector2(300, y - 4), Vector2(306, y), Vector2(300, y + 4), Vector2(294, y)]), color)
		# Short marginal pen strokes make the leaves feel authored, even in motion.
		for row in 3:
			marks.draw_line(Vector2(113 + row * 14, 642 + row * 12), Vector2(486 - row * 23, 642 + row * 12), Color(0.4, 0.29, 0.22, 0.16), 1.0)
	)
	_page_label(viewport, scene.caption, Rect2(45, 570, 510, 44), 19, LORA, Color("68503f"))
	_page_label(viewport, number, Rect2(220, 697, 160, 28), 18, LORA, Color("70553e"))
	return viewport.get_texture()

func _page_label(parent: Node, text: String, bounds: Rect2, font_size: int, font: Font, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = bounds.position
	label.size = bounds.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)

func _menu_page(left: bool) -> Texture2D:
	var viewport := _page_viewport(left)
	if is_instance_valid(menu):
		# Print the actual Journey spread onto the last leaf. At rest it matches
		# the live menu exactly, so the illustrated-to-interactive swap has no cut.
		var copy: Control = menu.page.get_node("Journey").duplicate(0)
		copy.visible = true
		copy.modulate = Color.WHITE
		copy.scale = Vector2(600.0 / (594.0 if left else 595.8), 756.0 / 748.8)
		copy.position = -Vector2(366.0 if left else 960.0, 220.0) * copy.scale
		for control: Control in copy.find_children("*", "Control", true, false):
			control.focus_mode = Control.FOCUS_NONE
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE
			# Printed button copies must not retain references to live focus marks.
			if control.has_meta("menu_marker"):
				control.remove_meta("menu_marker")
		viewport.add_child(copy)
	return viewport.get_texture()

func _crop(region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = PAPER
	atlas.region = region
	return atlas

func _make_paper(texture: Texture2D, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = at
	sprite.scale = Vector2.ONE * 1.8
	sprite.modulate = Color(0.79, 0.75, 0.7)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	return sprite

func _make_cover_texture() -> void:
	cover_viewport = SubViewport.new()
	cover_viewport.name = "CoverLettering"
	cover_viewport.size = Vector2i(600, 756)
	cover_viewport.transparent_bg = true
	cover_viewport.disable_3d = true
	cover_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(cover_viewport)
	var art := TextureRect.new()
	art.texture = COVER
	# The back cover's binding is on the right; lettering stays readable.
	art.flip_h = true
	art.size = Vector2(600, 756)
	cover_viewport.add_child(art)
	_cover_label("Kathā", Rect2(85, 204, 430, 103), 86, SERIF)
	_cover_label("Reborn", Rect2(85, 290, 430, 83), 68, SERIF)
	_cover_label("TALES BEYOND THE NIGHT", Rect2(80, 590, 440, 40), 17, LORA)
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
	cover_viewport.add_child(label)

func _sheet(front: Texture2D, back: Texture2D, is_cover: bool) -> MeshInstance2D:
	var sheet := MeshInstance2D.new()
	sheet.position = HINGE
	sheet.mesh = turn_mesh
	var mat := ShaderMaterial.new()
	mat.shader = TURN
	# AtlasTexture regions are not applied when bound as shader uniforms. Supply
	# cropped image textures so each face samples only its own parchment page.
	mat.set_shader_parameter("front_texture", _shader_texture(front))
	mat.set_shader_parameter("back_texture", _shader_texture(back))
	mat.set_shader_parameter("is_cover", is_cover)
	mat.set_shader_parameter("paper_tint", Color.WHITE)
	mat.set_shader_parameter("direction", -1.0)
	mat.set_shader_parameter("front_width", 594.0)
	mat.set_shader_parameter("back_width", 595.8)
	if not is_cover:
		# Only the top paper leaf flies. Keep the thick bound page stack on
		# the stationary book instead of duplicating it onto every moving leaf.
		mat.set_shader_parameter("leaf_fraction", 387.0 / 416.0)
		mat.set_shader_parameter("page_height", 696.6)
	mat.set_shader_parameter("lift", 74.0 if is_cover else 112.0)
	sheet.material = mat
	add_child(sheet)
	return sheet

func _shader_texture(texture: Texture2D) -> Texture2D:
	if texture is AtlasTexture:
		return ImageTexture.create_from_image(texture.get_image())
	return texture

func _grid() -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	const COLUMNS := 48
	const ROWS := 8
	for y in ROWS + 1:
		for x in COLUMNS + 1:
			var uv := Vector2(float(x) / COLUMNS, float(y) / ROWS)
			vertices.append(uv * PAGE_SIZE)
			uvs.append(uv)
	for y in ROWS:
		for x in COLUMNS:
			var a := y * (COLUMNS + 1) + x
			indices.append_array(PackedInt32Array([a, a + 1, a + COLUMNS + 1, a + 1, a + COLUMNS + 2, a + COLUMNS + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func set_opening(amount: float) -> void:
	# Open from the back: the cover lifts off the left-hand stack and rotates
	# right, matching the reverse riffle that travels toward the first page.
	left_paper.visible = true
	right_paper.visible = amount >= 1.0
	cover.visible = amount < 1.0
	cover.material.set_shader_parameter("progress", clampf(amount, 0.0, 1.0))

func set_sheet(index: int, amount: float) -> void:
	var sheet := sheets[index]
	sheet_amounts[index] = amount
	sheet.visible = amount > 0.0 and amount < 1.0
	sheet.material.set_shader_parameter("progress", clampf(amount, 0.0, 1.0))
	var left_index := 0
	var right_index := 0
	for i in PAGE_COUNT:
		if sheet_amounts[i] > 0.0:
			left_index = i + 1
		if sheet_amounts[i] >= 1.0:
			right_index = i + 1
	left_paper.texture = left_faces[left_index]
	right_paper.texture = right_faces[right_index]

func set_framing(amount: float) -> void:
	var settled := smoothstep(0.0, 1.0, amount)
	scale = Vector2.ONE * lerpf(0.78, 1.0, settled)
	# Keep the closed book centered, then land exactly on the baked menu.
	position = Vector2(960, 540) * (Vector2.ONE - scale)
	position.x += 297.0 * scale.x * (1.0 - settled)
	position.y -= 18.0 * (1.0 - settled)
