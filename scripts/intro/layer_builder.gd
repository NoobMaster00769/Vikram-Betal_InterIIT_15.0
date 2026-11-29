extends RefCounted
## Owns only current-scene nodes, reusable textures, and next-scene requests.
const CUTOUT: Shader = preload("res://shaders/silhouette_cutout.gdshader")
const FOG_SHADER: Shader = preload("res://shaders/fog.gdshader")
const SCREEN: Vector2 = Vector2(1920, 1080)
var cache: Dictionary = {}
var pending: Dictionary = {}
var shared_paths: Dictionary = {}
var records: Array[Dictionary] = []
var fog_records: Array[Dictionary] = []
var glow_records: Array[Dictionary] = []
var anchors: Array[Dictionary] = []
var radial: GradientTexture2D
var noise: NoiseTexture2D
var settings: Dictionary = {}

func configure(config: Dictionary, scenes: Array) -> void:
	settings = config
	var counts: Dictionary = {}
	for scene: Dictionary in scenes:
		for layer: Dictionary in scene_layers(scene):
			var path: String = str(layer.get("path", ""))
			counts[path] = int(counts.get(path, 0)) + 1
	for path: String in counts:
		if counts[path] > 1:
			shared_paths[path] = true
	var gradient: Gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	radial = GradientTexture2D.new()
	radial.gradient = gradient
	radial.width = 128
	radial.height = 128
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.5)
	radial.fill_to = Vector2(1.0, 0.5)
	noise = make_noise(1024, 256)

func make_noise(width: int, height: int) -> NoiseTexture2D:
	var texture: NoiseTexture2D = NoiseTexture2D.new()
	var generator: FastNoiseLite = FastNoiseLite.new()
	generator.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	generator.frequency = 0.009
	texture.noise = generator
	texture.width = width
	texture.height = height
	texture.seamless = true
	return texture

func prefetch(scene: Dictionary) -> void:
	for layer: Dictionary in scene_layers(scene):
		var path: String = str(layer.get("path", ""))
		if cache.has(path) or pending.has(path) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			pending[path] = true

func scene_layers(scene: Dictionary) -> Array:
	var layers: Array = scene.get("layers", []).duplicate()
	for cut: Dictionary in scene.get("cuts", []):
		layers.append_array(cut.get("layers", []))
	return layers

func release() -> void:
	# A skip can finish before the next scene's threaded loads are consumed.
	# Drain those requests so the loader does not retain their textures/jobs.
	for path: String in pending:
		if pending[path] and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)
	pending.clear()
	cache.clear()

func poll() -> void:
	# Keys are retained until the next scene boundary; no temporary keys array per frame.
	for path: String in pending:
		if pending[path] and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			cache[path] = ResourceLoader.load_threaded_get(path)
			pending[path] = false

func texture_for(path: String) -> Texture2D:
	if cache.has(path):
		return cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var texture: Texture2D
	if pending.has(path):
		texture = ResourceLoader.load_threaded_get(path) as Texture2D
		pending.erase(path)
	else:
		texture = load(path) as Texture2D
	if texture != null:
		cache[path] = texture
	return texture

func build(root: Node2D, scene: Dictionary) -> void:
	records.clear()
	fog_records.clear()
	glow_records.clear()
	anchors.clear()
	# Keep shared textures and the incoming scene. Others can be freed immediately.
	var keep: Dictionary = shared_paths.duplicate()
	# A montage retains upcoming cuts for the duration of S6 only.
	for path: String in scene.get("retain_paths", []):
		keep[path] = true
	for layer: Dictionary in scene.get("layers", []):
		keep[str(layer.get("path", ""))] = true
	for path: String in cache.keys():
		if not keep.has(path):
			cache.erase(path)
	for layer: Dictionary in scene.get("layers", []):
		build_layer(root, layer)
	# Do not drop requests for later montage cuts before consuming them.
	for path: String in pending.keys():
		if not keep.has(path):
			if pending[path]:
				ResourceLoader.load_threaded_get(path)
			pending.erase(path)
	for fog: Dictionary in scene.get("fog", []):
		build_fog(root, fog)
	for glow: Dictionary in scene.get("glows", []):
		build_glow(root, glow)
	if scene.has("particles"):
		build_particles(root, scene.particles)

func vec(value: Array, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	return Vector2(float(value[0]), float(value[1])) if value.size() >= 2 else fallback

func cutout_material(tint: Color, opacity: float = 1.0, additive: bool = false, edge_fade: float = 0.0) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	# Blend mode belongs to the shader; additive rims use a shader variant.
	if additive:
		var shader: Shader = Shader.new()
		shader.code = CUTOUT.code.replace("render_mode unshaded;", "render_mode unshaded, blend_add;")
		material.shader = shader
	else:
		material.shader = CUTOUT
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("opacity", opacity)
	material.set_shader_parameter("edge_fade", edge_fade)
	material.set_shader_parameter("threshold_low", float(settings.get("threshold_low", 0.15)))
	material.set_shader_parameter("threshold_high", float(settings.get("threshold_high", 0.6)))
	return material

func sprite_copy(parent: Node2D, texture: Texture2D, scale_value: Vector2, offset_value: Vector2, material: Material) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.scale = scale_value
	sprite.position = offset_value
	sprite.material = material
	parent.add_child(sprite)
	return sprite

func build_layer(root: Node2D, data: Dictionary) -> void:
	var holder: Node2D = Node2D.new()
	holder.name = str(data.get("id", "Layer"))
	root.add_child(holder)
	var depth: String = str(data.get("depth", "mid"))
	holder.z_index = int(data.get("z", settings.get("depth_z", {}).get(depth, 20)))
	var center: Vector2 = vec(data.get("anchor", [0.5, 0.5])) * SCREEN - SCREEN * 0.5
	var pivot: Vector2 = (vec(data.get("pivot", [0.5, 0.5])) - Vector2(0.5, 0.5)) * SCREEN * float(settings.get("overscan", 1.2)) * float(data.get("scale", 1.0))
	holder.position = center + pivot
	var path: String = str(data.get("path", ""))
	var texture: Texture2D = texture_for(path)
	var brightness: float = float(data.get("brightness", 1.0))
	holder.modulate = Color(brightness, brightness, brightness, 1.0)
	if data.has("color"):
		holder.modulate *= Color(data.color)
	var main_sprite: Sprite2D = null
	if texture == null:
		push_warning("Intro layer missing: " + path)
		var placeholder: ColorRect = ColorRect.new()
		placeholder.position = Vector2(-240, -100)
		placeholder.size = Vector2(480, 200)
		placeholder.color = Color(0.3, 0.12, 0.3, 0.6)
		holder.add_child(placeholder)
		var label: Label = Label.new()
		label.text = "Missing layer: " + holder.name
		label.position = Vector2(-220, -20)
		label.add_theme_font_size_override("font_size", 28)
		holder.add_child(label)
	else:
		var cover: float = maxf(SCREEN.x / texture.get_width(), SCREEN.y / texture.get_height()) * float(settings.get("overscan", 1.2))
		var layer_scale: Vector2 = Vector2.ONE * cover * float(data.get("scale", 1.0))
		var kind: String = str(data.get("type", "cutout"))
		if kind == "glow":
			layer_scale = vec(data.get("size", [580, 145])) / texture.get_size()
		var tint: Color = Color(data.get("tint", settings.get("tints", {}).get(depth, "#000000")))
		if kind == "cutout":
			if data.has("shadow") and depth != "far":
				var shadow: Dictionary = data.shadow
				sprite_copy(holder, texture, layer_scale, -pivot + vec(shadow.get("offset_px", [8, 10])), cutout_material(Color.BLACK, float(shadow.get("opacity", 0.35))))
			if data.has("rim"):
				var rim: Dictionary = data.rim
				sprite_copy(holder, texture, layer_scale, -pivot + vec(rim.get("offset_px", [3, -3])), cutout_material(Color(rim.get("color", "#FF6A2B")), 1.0, true))
		var material: Material = cutout_material(tint, 1.0, false, float(data.get("edge_fade", 0.0))) if kind == "cutout" else null
		if kind == "glow":
			var additive: CanvasItemMaterial = CanvasItemMaterial.new()
			additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			material = additive
		var sprite: Sprite2D = sprite_copy(holder, texture, layer_scale, -pivot, material)
		main_sprite = sprite
		if kind == "glow":
			sprite.modulate = Color(data.get("tint", "#FF6A2B"))
		if data.get("repeat_mirror", false):
			sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
			sprite.region_enabled = true
			sprite.region_rect = Rect2(Vector2.ZERO, texture.get_size() * Vector2(3, 1))
	for child: Node in holder.get_children():
		if child is Sprite2D:
			var sprite: Sprite2D = child as Sprite2D
			sprite.flip_h = bool(data.get("flip_h", false))
			if data.has("clip_x") and sprite.material is ShaderMaterial:
				(sprite.material as ShaderMaterial).set_shader_parameter("clip_x", vec(data.clip_x))
	records.append({"node": holder, "sprite": main_sprite, "base": holder.position, "data": data, "drift": float(data.get("drift", settings.get("drifts", {}).get(depth, 0.0)))})
	if data.get("type", "") == "glow":
		anchors.append({"name": holder.name, "node": holder})

func build_fog(root: Node2D, data: Dictionary) -> void:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = str(data.get("id", "FogBand"))
	sprite.texture = noise
	sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sprite.position = vec(data.get("anchor", [0.5, 0.8])) * SCREEN - SCREEN * 0.5
	sprite.scale = vec(data.get("size", [2400, 400])) / Vector2(1024, 256)
	sprite.z_index = int(data.get("z", 40))
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = FOG_SHADER
	material.set_shader_parameter("opacity", float(data.get("opacity", 0.3)))
	material.set_shader_parameter("tint", Color(data.get("color", "#C9D3D6")))
	sprite.material = material
	root.add_child(sprite)
	fog_records.append({"material": material, "speed": float(data.get("speed", 30.0)), "width": float(data.get("size", [2400, 400])[0])})

func build_glow(root: Node2D, data: Dictionary) -> void:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = str(data.get("id", "Glow"))
	sprite.texture = radial
	sprite.position = vec(data.get("anchor", [0.5, 0.5])) * SCREEN - SCREEN * 0.5
	sprite.scale = vec(data.get("size", [65, 65])) / Vector2(128, 128)
	sprite.modulate = Color(data.get("color", "#3FD0C9"))
	sprite.z_index = int(data.get("z", 60))
	var material: CanvasItemMaterial = CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite.material = material
	root.add_child(sprite)
	var follow: String = str(data.get("follow", ""))
	if not follow.is_empty():
		for record: Dictionary in records:
			if str(record.node.name) == follow:
				root.remove_child(sprite)
				record.node.add_child(sprite)
				sprite.position -= Vector2(record.base)
				sprite.z_as_relative = false
				break
	glow_records.append({"node": sprite, "data": data})
	anchors.append({"name": sprite.name, "node": sprite})

func build_particles(root: Node2D, data: Dictionary) -> void:
	var particles: CPUParticles2D = CPUParticles2D.new()
	particles.name = "Embers"
	particles.amount = mini(60, int(data.get("amount", 24)))
	particles.lifetime = 4.0
	particles.preprocess = 2.0
	particles.texture = radial
	particles.position = vec(data.get("anchor", [0.5, 0.9])) * SCREEN - SCREEN * 0.5
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = vec(data.get("extent", [850, 30]))
	particles.direction = vec(data.get("direction", [0, -1]))
	particles.spread = 22.0
	particles.gravity = vec(data.get("gravity", [6, -9]))
	particles.initial_velocity_min = float(data.get("velocity_min", 25.0))
	particles.initial_velocity_max = float(data.get("velocity_max", 70.0))
	particles.scale_amount_min = 0.015
	particles.scale_amount_max = 0.05
	particles.color = Color(data.get("color", "#FF6A2B"))
	particles.z_index = 70
	root.add_child(particles)
	var follow: String = str(data.get("follow", ""))
	if not follow.is_empty():
		for record: Dictionary in records:
			if str(record.node.name) == follow:
				root.remove_child(particles)
				record.node.add_child(particles)
				particles.position -= Vector2(record.base)
				particles.z_as_relative = false
				break

func update(time: float, fraction: float, direction: float, stepped: float) -> void:
	for record: Dictionary in records:
		var node: Node2D = record.node
		var data: Dictionary = record.data
		node.position = record.base + Vector2(float(record.drift) * direction * (fraction - 0.5), 0)
		# Rebuild the pose each frame; additive gestures must never accumulate.
		node.rotation = 0.0
		if data.has("slide"):
			var slide: Dictionary = data.slide
			node.position += vec(slide.from) * (1.0 - smoothstep(0.0, float(slide.get("duration", 1.5)), time))
		if data.has("bob"):
			var bob: Dictionary = data.bob
			var wave: float = sin(stepped * TAU * float(bob.get("hz", 2.0)) + float(bob.get("phase", 0.0)))
			if bob.has("until"):
				wave *= 1.0 - smoothstep(float(bob.until), float(bob.until) + 0.2, time)
			node.position.y += wave * float(bob.get("px", 6.0))
			node.rotation_degrees = wave * float(bob.get("lean", 0.5))
		if data.has("sway"):
			node.rotation_degrees = sin(stepped * float(data.sway.get("speed", 1.5))) * float(data.sway.get("degrees", 3.0))
		if data.has("rotation_speed"):
			node.rotation_degrees = time * float(data.rotation_speed)
		if data.has("fade_in"):
			node.modulate.a = clampf((time - float(data.fade_in)) / float(data.get("fade_duration", 1.0)), 0, 1)
		if data.has("scroll_speed") and record.sprite != null:
			var sprite: Sprite2D = record.sprite
			sprite.region_rect.position.x = fposmod(time * float(data.scroll_speed), sprite.texture.get_width() * 2.0)
	for record: Dictionary in fog_records:
		(record.material as ShaderMaterial).set_shader_parameter("scroll", time * float(record.speed) / float(record.width))
	for record: Dictionary in glow_records:
		var data: Dictionary = record.data
		var sprite: Sprite2D = record.node
		var pulse: float = (sin(stepped * float(data.get("pulse_speed", 5.0))) + 1.0) * 0.5
		if data.get("flicker", false):
			pulse = fposmod(sin(stepped * 74.31) * 4375.4, 1.0)
		sprite.modulate.a = float(data.get("opacity", 1.0)) * lerpf(float(data.get("pulse_min", 0.7)), 1.0, pulse) * clampf((time - float(data.get("t", 0))) / float(data.get("fade", 0.6)), 0.0, 1.0)
