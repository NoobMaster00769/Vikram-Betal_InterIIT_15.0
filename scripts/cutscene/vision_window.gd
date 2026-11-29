extends Node2D
const Builder = preload("res://scripts/intro/layer_builder.gd")
var data: Dictionary = {}
var viewport: SubViewport
var inner_world: Node2D
var inner_builder: RefCounted
var mask: ShaderMaterial
var rings: Array[Line2D] = []
var openness: float = 0.0
var zoom_from: float = 1.0
var zoom_to: float = 1.1

func configure(config: Dictionary, settings: Dictionary) -> void:
	data = config
	var zooms: Array = data.get("zoom", [1,1.1])
	zoom_from = float(zooms[0])
	zoom_to = float(zooms[1])
	name = str(data.get("id", "VisionWindow"))
	var anchor: Array = data.get("anchor", [.5,.46])
	position = Vector2(float(anchor[0])*1920-960, float(anchor[1])*1080-540)
	z_index = 55
	var radius: float = float(data.get("radius_px", 300))
	viewport = SubViewport.new()
	viewport.name = "VisionViewport"
	viewport.size = Vector2i(768,768)
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	inner_world = Node2D.new()
	inner_world.position = Vector2(384,384)
	viewport.add_child(inner_world)
	var mood: CanvasModulate = CanvasModulate.new()
	mood.color = Color(data.get("grade", "#FFE6C8"))
	viewport.add_child(mood)
	inner_builder = Builder.new()
	inner_builder.configure(settings, [data.get("scene", {})])
	inner_builder.build(inner_world, data.get("scene", {}))
	var display: TextureRect = TextureRect.new()
	display.position = Vector2(-radius,-radius)
	display.size = Vector2(radius*2,radius*2)
	display.texture = viewport.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask = ShaderMaterial.new()
	mask.shader = preload("res://shaders/circle_mask.gdshader")
	display.material = mask
	add_child(display)
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for index: int in range(2):
		var ring: Line2D = Line2D.new()
		ring.width = 12 if index == 0 else 3
		ring.default_color = Color("3fd0c9")
		ring.material = blend
		ring.closed = true
		for point: int in range(96):
			var angle: float = TAU * point / 96.0
			ring.add_point(Vector2(cos(angle),sin(angle))*radius)
		add_child(ring)
		rings.append(ring)
	update_time(0,0)

func update_time(time: float, stepped: float) -> void:
	openness = clampf((time - float(data.get("open_time", .2))) / float(data.get("open_duration", .8)), 0, 1)
	if data.has("close_time"):
		openness *= 1.0 - clampf((time - float(data.close_time)) / float(data.get("close_duration", .5)), 0, 1)
	mask.set_shader_parameter("openness", openness)
	visible = openness > 0.001
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	inner_world.scale = Vector2.ONE * (768.0/1080.0) * lerpf(zoom_from,zoom_to,clampf(time / float(data.get("push_duration", 5)),0,1))
	inner_builder.update(time,clampf(time/5.0,0,1),1,stepped)
	for index: int in range(rings.size()):
		rings[index].scale = Vector2.ONE * openness
		rings[index].modulate.a = openness * (.75 + .25*sin(stepped*3)) * (.18 if index == 0 else .9)
