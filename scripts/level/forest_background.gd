@tool
extends Node2D
## Repeating parallax textures that cover the camera viewport.
const SCROLL := [0.08, 0.2, 0.4, 0.65]
const OVERSCAN := 8.0
const BIRD_FRAMES := [
	["##...##", ".##.##.", "..###..", "...##.."],
	[".......", "##...##", ".#####.", "...##.."],
	["..###..", ".#####.", "##.#.##", "......."],
	[".......", "##...##", ".#####.", "...##.."],
]
var sway_materials: Array[ShaderMaterial] = []
var sway_time := 0.0
var storm_backlight: Sprite2D
var storm_birds: Node2D
var bird_age := 0.0
var storm_origin_x := 0.0

func _ready() -> void:
	for layer: Node2D in get_children():
		var sprite: Sprite2D = layer.get_node("Forest")
		var sway := ShaderMaterial.new()
		sway.shader = preload("res://shaders/forest_sway.gdshader")
		var index := layer.get_index()
		sway.set_shader_parameter("strength", [0.0, 0.0010, 0.0018, 0.0025][index])
		sway.set_shader_parameter("phase", float(index) * 0.7)
		sway.set_shader_parameter("motion_scale", 0.0 if Engine.is_editor_hint() else 1.0)
		sway.set_shader_parameter("ritual_tint", 0.0)
		sprite.material = sway
		sway_materials.append(sway)
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		align_to_camera(camera)

func _process(delta: float) -> void:
	var preferences := get_node_or_null("/root/Preferences")
	var reduced: bool = Engine.is_editor_hint() or (preferences != null and bool(preferences.values.get("reduced_motion", false)))
	if not reduced:
		sway_time += delta
	for sway: ShaderMaterial in sway_materials:
		sway.set_shader_parameter("motion_scale", 0.0 if reduced else 1.0)
		sway.set_shader_parameter("sway_time", sway_time)
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		align_to_camera(camera)

func align_to_camera(camera: Camera2D) -> void:
	var extent := get_viewport_rect().size / camera.zoom
	var center := camera.get_screen_center_position()
	align_to_view(extent, center)

func set_ritual_tint(amount: float) -> void:
	for sway: ShaderMaterial in sway_materials:
		sway.set_shader_parameter("ritual_tint", amount)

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
	if is_instance_valid(storm_backlight) and storm_backlight.visible:
		storm_backlight.position = Vector2(storm_origin_x, top + extent.y * 0.38).round()

func setup_entrance_storm() -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.59, 0.65, 0.63, 0.34), Color(0.40, 0.51, 0.53, 0.0)])
	var glow := GradientTexture2D.new()
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 520
	glow.height = 220
	storm_backlight = Sprite2D.new()
	storm_backlight.name = "StormBacklight"
	storm_backlight.texture = glow
	storm_backlight.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	storm_backlight.hide()
	$DistantMist.add_child(storm_backlight)
	storm_birds = Node2D.new()
	storm_birds.name = "TreelineBirds"
	storm_birds.draw.connect(_draw_storm_birds)
	storm_birds.hide()
	$FarTrees.add_child(storm_birds)

func show_entrance_storm(origin_x: float, near: float, middle: float, age: float, light: float) -> void:
	storm_origin_x = origin_x
	sway_materials[3].set_shader_parameter("impact_x", origin_x)
	sway_materials[3].set_shader_parameter("impact_bend", near * 0.017)
	sway_materials[2].set_shader_parameter("impact_x", origin_x)
	sway_materials[2].set_shader_parameter("impact_bend", middle * 0.017)
	storm_backlight.visible = light > 0.0
	storm_backlight.modulate.a = light
	bird_age = age
	storm_birds.visible = age >= 0.40 and age < 2.12
	if storm_birds.visible:
		storm_birds.queue_redraw()

func clear_entrance_storm() -> void:
	sway_materials[3].set_shader_parameter("impact_bend", 0.0)
	sway_materials[2].set_shader_parameter("impact_bend", 0.0)
	storm_backlight.hide()
	storm_birds.hide()

func _draw_storm_birds() -> void:
	var tree_sprite: Sprite2D = $FarTrees/Forest
	var treeline := tree_sprite.position.y + tree_sprite.texture.get_height() * tree_sprite.scale.y * 0.43
	for flock in 2:
		var direction := -1.0 if flock == 0 else 1.0
		for bird in (5 if flock == 0 else 4):
			var age := bird_age - 0.40 - flock * 0.26 - bird * 0.035
			if age < 0.0 or age > 1.42:
				continue
			var x := storm_origin_x + direction * (64.0 + bird * 11.0 + age * (74.0 - bird * 3.0))
			var y := treeline - age * (49.0 + bird * 2.0) + (bird % 3) * 5.0
			var at := Vector2(x, y).round()
			var frame: Array = BIRD_FRAMES[(floori(age * 13.0) + bird * 3) % BIRD_FRAMES.size()]
			var tint := Color(0.13, 0.19, 0.18, 0.89 * (1.0 - smoothstep(0.95, 1.42, age)))
			for row in frame.size():
				for column in frame[row].length():
					if frame[row][column] == "#":
						storm_birds.draw_rect(Rect2(at + Vector2(column, row), Vector2.ONE), tint)
