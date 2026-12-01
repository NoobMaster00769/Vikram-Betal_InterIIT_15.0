@tool
extends Node2D
## Repeating parallax textures that cover the camera viewport.
const SCROLL := [0.08, 0.2, 0.4, 0.65]
const OVERSCAN := 8.0
var sway_materials: Array[ShaderMaterial] = []

func _ready() -> void:
	for layer: Node2D in get_children():
		var sprite: Sprite2D = layer.get_node("Forest")
		var sway := ShaderMaterial.new()
		sway.shader = preload("res://shaders/forest_sway.gdshader")
		var index := layer.get_index()
		sway.set_shader_parameter("strength", [0.0, 0.0010, 0.0018, 0.0025][index])
		sway.set_shader_parameter("phase", float(index) * 0.7)
		sway.set_shader_parameter("motion_scale", 0.0 if Engine.is_editor_hint() else 1.0)
		sprite.material = sway
		sway_materials.append(sway)
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		align_to_camera(camera)

func _process(_delta: float) -> void:
	var preferences := get_node_or_null("/root/Preferences")
	var reduced: bool = Engine.is_editor_hint() or (preferences != null and bool(preferences.values.get("reduced_motion", false)))
	for sway: ShaderMaterial in sway_materials:
		sway.set_shader_parameter("motion_scale", 0.0 if reduced else 1.0)
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		align_to_camera(camera)

func align_to_camera(camera: Camera2D) -> void:
	var extent := get_viewport_rect().size / camera.zoom
	var center := camera.get_screen_center_position()
	align_to_view(extent, center)

func align_to_view(extent: Vector2, center: Vector2) -> void:
	var left := center.x - extent.x * 0.5
	var top := center.y - extent.y * 0.5
	for i: int in range(get_child_count()):
		var layer: Node2D = get_child(i)
		var sprite: Sprite2D = layer.get_node("Forest")
		var texture_size := sprite.texture.get_size()
		var factor := (extent.y + OVERSCAN * 2.0) / texture_size.y
		var tile_width := texture_size.x * factor
		var anchor: float = center.x * (1.0 - SCROLL[i])
		var start := floorf((left - anchor) / tile_width) * tile_width + anchor
		# Draw one quad per layer. The sway shader wraps UV.x inside the quad,
		# so pixel snapping cannot separate adjacent tiles.
		var repeats := ceilf(extent.x / tile_width) + 3.0
		sprite.region_rect = Rect2(Vector2.ZERO, Vector2(texture_size.x * repeats, texture_size.y))
		sprite.region_enabled = true
		sprite.scale = Vector2.ONE * factor
		sprite.position = Vector2(start - tile_width, top - OVERSCAN)
