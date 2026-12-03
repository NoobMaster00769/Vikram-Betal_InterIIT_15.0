extends Control
## Print the live spreads once, then curl their front and reverse around the spine.
const TURN := preload("res://shaders/startup_page_turn.gdshader")
const LEFT := Rect2(366, 220, 594, 748.8)
const RIGHT := Rect2(960, 220, 595.8, 748.8)
const SPREAD_SIZE := Vector2(1920, 1080)
const DURATION := 0.52

var outgoing: SubViewport
var incoming: SubViewport
var sheet: MeshInstance2D
var forward := true
var prepared := false

func play(menu: Control, which: String) -> void:
	name = "MenuPageTurn"
	size = SPREAD_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 10
	forward = which != "Journey"
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	# Move the actual controls through the printing viewports. Duplicating them
	# would lose procedural draw callbacks (including the Input illustration).
	var content: Control = menu.page
	var parent := content.get_parent()
	var index := content.get_index()
	var at := content.position
	content.modulate.a = 1.0
	outgoing = _print_viewport(menu.book)
	content.reparent(outgoing, false)
	await _printed()
	outgoing.render_target_update_mode = SubViewport.UPDATE_DISABLED
	queue_redraw()
	incoming = _print_viewport(menu.book)
	content.reparent(incoming, false)
	menu._render(which)
	await _printed()
	incoming.render_target_update_mode = SubViewport.UPDATE_DISABLED
	content.reparent(parent, false)
	parent.move_child(content, index)
	content.position = at
	content.hide()
	sheet = MeshInstance2D.new()
	sheet.name = "PrintedTurningLeaf"
	sheet.position = Vector2(960, 220)
	sheet.mesh = _grid()
	var ink := ShaderMaterial.new()
	ink.shader = TURN
	ink.set_shader_parameter("front_texture", outgoing.get_texture())
	ink.set_shader_parameter("back_texture", incoming.get_texture())
	ink.set_shader_parameter("front_region", _region(RIGHT if forward else LEFT))
	ink.set_shader_parameter("back_region", _region(LEFT if forward else RIGHT))
	ink.set_shader_parameter("front_width", RIGHT.size.x if forward else LEFT.size.x)
	ink.set_shader_parameter("back_width", LEFT.size.x if forward else RIGHT.size.x)
	ink.set_shader_parameter("paper_tint", Color.WHITE)
	ink.set_shader_parameter("direction", 1.0 if forward else -1.0)
	ink.set_shader_parameter("leaf_fraction", 387.0 / 416.0)
	ink.set_shader_parameter("page_height", 696.6)
	ink.set_shader_parameter("lift", 80.0)
	sheet.material = ink
	add_child(sheet)
	prepared = true
	queue_redraw()
	var tween := create_tween()
	tween.tween_method(func(amount: float): ink.set_shader_parameter("progress", amount), 0.0, 1.0, DURATION)
	await tween.finished
	hide()
	content.show()

func _print_viewport(book: TextureRect) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SPREAD_SIZE)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	viewport.add_child(book.duplicate(0))
	return viewport

func _printed() -> void:
	# The dummy headless renderer emits no frame_post_draw signal.
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw

func _region(bounds: Rect2) -> Vector4:
	return Vector4(bounds.position.x / SPREAD_SIZE.x, bounds.position.y / SPREAD_SIZE.y,
		bounds.size.x / SPREAD_SIZE.x, bounds.size.y / SPREAD_SIZE.y)

func _draw() -> void:
	if not is_instance_valid(outgoing): return
	if not prepared:
		draw_texture(outgoing.get_texture(), Vector2.ZERO)
		return
	# Keep both exposed pages printed underneath the moving leaf.
	draw_texture_rect_region(outgoing.get_texture(), LEFT if forward else RIGHT, LEFT if forward else RIGHT)
	draw_texture_rect_region(incoming.get_texture(), RIGHT if forward else LEFT, RIGHT if forward else LEFT)

func _grid() -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	const COLUMNS := 48
	const ROWS := 8
	for y in ROWS + 1:
		for x in COLUMNS + 1:
			var uv := Vector2(float(x) / COLUMNS, float(y) / ROWS)
			vertices.append(uv * RIGHT.size)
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
