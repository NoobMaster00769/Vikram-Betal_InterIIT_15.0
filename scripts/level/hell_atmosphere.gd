extends Node2D
## Compatibility-renderer bloom and world-space mist, beneath parchment UI.
const BLOOM: Shader = preload("res://shaders/hell_bloom.gdshader")
const MIST: Shader = preload("res://shaders/hell_mist.gdshader")
const WATER: Shader = preload("res://shaders/hell_water.gdshader")
var water_regions: Array[Rect2] = []
var fog_materials: Array[ShaderMaterial] = []
var elapsed: float = 0.0
var post_layer: CanvasLayer
var water_materials: Array[ShaderMaterial] = []
var door_glow: Sprite2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 8
	var juice: Node = get_parent().juice
	for liquid: AnimatedSprite2D in juice.liquids:
		var texture: Texture2D = liquid.sprite_frames.get_frame_texture(liquid.animation, 0)
		var source: Texture2D = (texture as AtlasTexture).atlas if texture is AtlasTexture else texture
		var sheet: String = source.resource_path.get_file()
		if sheet in ["water1.png", "water2.png"]:
			# Transparent padding is not water. The opaque sheet starts about
			# eleven pixels below its cell's top, depending on the sheet.
			var used: Rect2i = texture.get_image().get_used_rect()
			var origin: Vector2 = liquid.offset - (texture.get_size() * 0.5 if liquid.centered else Vector2.ZERO)
			var local_bounds: Rect2 = Rect2(origin + Vector2(used.position), Vector2(used.size))
			var world_bounds: Rect2 = liquid.global_transform * local_bounds
			water_regions.append(world_bounds)
			_add_water_wobble(liquid, world_bounds)
		else:
			# Heat haze under the lava spill; it never covers the dialogue.
			_add_mist(Rect2(liquid.global_position + Vector2(-46, 32), Vector2(92, 76)), Color(0.65, 0.23, 0.06), 0.12)
	if not water_regions.is_empty():
		var pool: Rect2 = water_regions[0]
		for region: Rect2 in water_regions:
			pool = pool.merge(region)
		_add_mist(Rect2(pool.position + Vector2(0, 4), pool.size + Vector2(0, 32)), Color(0.5, 0.7, 0.63), 0.38)
	post_layer = CanvasLayer.new()
	post_layer.name = "HellBloom"
	post_layer.layer = 40
	add_child(post_layer)
	var post: ColorRect = ColorRect.new()
	post.name = "LavaAndPlantGlow"
	post.size = Vector2(1920, 1080)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = BLOOM
	post.material = material
	post_layer.add_child(post)

func is_in_water(at: Vector2) -> bool:
	for region: Rect2 in water_regions:
		if at.x >= region.position.x and at.x <= region.end.x and at.y >= region.position.y and at.y <= 608:
			return true
	return false

func _add_water_wobble(liquid: AnimatedSprite2D, bounds: Rect2) -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = WATER
	material.set_shader_parameter("world_left", bounds.position.x)
	material.set_shader_parameter("world_width", bounds.size.x)
	liquid.material = material
	water_materials.append(material)
	liquid.frame_changed.connect(_sync_water_frame.bind(liquid, material))
	_sync_water_frame(liquid, material)

func _sync_water_frame(liquid: AnimatedSprite2D, material: ShaderMaterial) -> void:
	var texture: Texture2D = liquid.sprite_frames.get_frame_texture(liquid.animation, liquid.frame)
	if texture is AtlasTexture:
		var frame: AtlasTexture = texture as AtlasTexture
		var sheet_size: Vector2 = frame.atlas.get_size()
		var start: Vector2 = frame.region.position / sheet_size
		var span: Vector2 = frame.region.size / sheet_size
		material.set_shader_parameter("frame_uv", Vector4(start.x, start.y, span.x, span.y))

func add_door_glow(door: AnimatedSprite2D) -> void:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	gradient.colors = PackedColorArray([Color(0.7, 0.3, 1, 0.3), Color(0.5, 0.16, 0.9, 0.14), Color(0.3, 0.08, 0.7, 0)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	door_glow = Sprite2D.new()
	door_glow.name = "DoorGlow"
	door_glow.texture = texture
	door_glow.scale = Vector2(0.75, 0.9)
	door_glow.modulate.a = 0.25
	var additive: CanvasItemMaterial = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	door_glow.material = additive
	add_child(door_glow)
	door_glow.global_position = door.global_position

func brighten_door() -> void:
	if door_glow != null:
		create_tween().tween_property(door_glow, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)

func _add_mist(bounds: Rect2, tint: Color, opacity: float) -> void:
	var fog: ColorRect = ColorRect.new()
	fog.name = "LowMist"
	fog.position = bounds.position
	fog.size = bounds.size
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = MIST
	material.set_shader_parameter("mist_color", tint)
	material.set_shader_parameter("opacity", opacity)
	fog.material = material
	add_child(fog)
	fog_materials.append(material)

func _process(delta: float) -> void:
	if not get_parent().juice.reduced_motion():
		elapsed += delta
	for material: ShaderMaterial in fog_materials:
		material.set_shader_parameter("elapsed", elapsed)
	for material: ShaderMaterial in water_materials:
		material.set_shader_parameter("elapsed", elapsed)
