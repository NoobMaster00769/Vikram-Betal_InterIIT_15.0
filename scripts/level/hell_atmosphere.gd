extends Node2D
## Compatibility-renderer bloom and world-space mist, beneath parchment UI.
const BLOOM: Shader = preload("res://shaders/hell_bloom.gdshader")
const MIST: Shader = preload("res://shaders/hell_mist.gdshader")
var water_regions: Array[Rect2] = []
var lava_regions: Array[Rect2] = []
var pools: Array[Node2D] = []
var fog_materials: Array[ShaderMaterial] = []
var elapsed: float = 0.0
var post_layer: CanvasLayer
var water_materials: Array[ShaderMaterial] = []
var door_glow: Sprite2D
var ripples := PackedVector4Array()
var ripple_cursor: int = 0
var splash_count: int = 0
var wake_count: int = 0
var wake_timer: float = 0.0
var last_boat_position := Vector2.INF
var boat_impact: float = 0.0
var boat_direction: float = -1.0
var lava_audio := AudioStreamPlayer2D.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 8
	for pool in get_parent().get_node("LavaPools").get_children():
		if pool.boat_pool:
			# Boarding puts the hull in front of its passenger; the water must
			# still cover the submerged part of both throughout the voyage.
			pool.z_index = get_parent().player.z_index + 2
		pools.append(pool)
		water_materials.append(pool.lava_material())
		if pool.muddy_water:
			water_regions.append(pool.bounds())
		else:
			lava_regions.append(pool.bounds())
	ripples.resize(8)
	# One nearest-pool voice prevents neighbouring lava pools stacking loops.
	lava_audio.name = "LavaProximitySound"
	lava_audio.process_mode = Node.PROCESS_MODE_PAUSABLE
	var lava_clip := preload("res://assets/audio/environment/lava_loop.mp3").duplicate() as AudioStreamMP3
	lava_clip.loop = true
	lava_audio.stream = lava_clip
	lava_audio.set_meta("audio_source_path", "res://assets/audio/environment/lava_loop.mp3")
	lava_audio.volume_db = -2.0
	lava_audio.max_distance = 420.0
	lava_audio.attenuation = 2.0
	lava_audio.bus = preload("res://scripts/combat_audio.gd").bus()
	add_child(lava_audio)
	for i in 8:
		ripples[i] = Vector4(0, 0, -100, 0)
	if not water_regions.is_empty():
		var pool: Rect2 = water_regions[0]
		for region: Rect2 in water_regions:
			pool = pool.merge(region)
		_add_mist(Rect2(pool.position + Vector2(0, 4), pool.size + Vector2(0, 20)), Color(0.28, 0.38, 0.20), 0.18)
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
		if region.has_point(at):
			return true
	return false

func liquid_contact(at: Vector2, previous: Vector2 = Vector2.INF) -> Vector2:
	for pool in pools:
		var region: Rect2 = pool.bounds()
		if region.has_point(at):
			return Vector2(at.x, region.position.y)
		# Swept feet detect fast falls through a shallow pocket too.
		if previous.is_finite() and previous.y < region.position.y and at.y >= region.position.y and at.y > previous.y:
			var x := lerpf(previous.x, at.x, (region.position.y - previous.y) / (at.y - previous.y))
			if x >= region.position.x and x < region.end.x:
				return Vector2(x, region.position.y)
	return Vector2.INF

func is_muddy(at: Vector2) -> bool:
	for region in water_regions:
		if at.x >= region.position.x and at.x < region.end.x and absf(at.y - region.position.y) < 8:
			return true
	return false

func splash(at: Vector2, strength: float = 1.0) -> void:
	splash_count += 1
	var gentle: bool = get_parent().juice.reduced_motion()
	ripples[ripple_cursor] = Vector4(at.x, at.y, elapsed, 0.0 if gentle else strength)
	ripple_cursor = (ripple_cursor + 1) % 8
	var particles := CPUParticles2D.new()
	particles.position = at
	particles.z_index = 4
	particles.amount = clampi(int(20 * strength), 4, 32)
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector2.UP
	particles.spread = 65
	particles.initial_velocity_min = 30 * strength
	particles.initial_velocity_max = 95 * strength
	particles.gravity = Vector2(0, 230)
	particles.scale_amount_min = 1
	particles.scale_amount_max = 2
	var fade := Gradient.new()
	var color := Color(0.48, 0.62, 0.32) if is_muddy(at) else Color(1.5, 0.55, 0.035)
	fade.set_color(0, color)
	color.a = 0
	fade.set_color(1, color)
	particles.color_ramp = fade
	add_child(particles)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)

func boat_splash(strength: float = 0.3) -> void:
	var boat: Node2D = get_parent().boat
	if boat != null and not water_regions.is_empty():
		for side: float in [-1.0, 1.0]:
			splash(Vector2(boat.global_position.x + side * 22.0, water_regions[0].position.y), strength)

func boat_landing() -> void:
	boat_impact = 1.0
	boat_splash(0.85)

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
	_update_lava_audio()
	if not get_parent().juice.reduced_motion():
		elapsed += delta
	for material: ShaderMaterial in fog_materials:
		material.set_shader_parameter("elapsed", elapsed)
	for material: ShaderMaterial in water_materials:
		material.set_shader_parameter("elapsed", elapsed)
		material.set_shader_parameter("ripples", ripples)
	_update_boat_wake(delta)

func _update_lava_audio() -> void:
	var feet: Vector2 = get_parent().player.global_position
	var nearest := Vector2.INF
	var distance := INF
	for region: Rect2 in lava_regions:
		var at := feet.clamp(region.position, region.end)
		var separation := feet.distance_to(at)
		if separation < distance:
			distance = separation
			nearest = at
	if distance >= lava_audio.max_distance:
		lava_audio.stop()
		return
	lava_audio.global_position = nearest
	if not lava_audio.playing:
		lava_audio.play()

func _update_boat_wake(delta: float) -> void:
	var level := get_parent()
	var boat: Node2D = level.boat
	if boat == null:
		return
	var moving: bool = level.phase == "sailing"
	var travel_x: float = 0.0 if not last_boat_position.is_finite() else boat.global_position.x - last_boat_position.x
	var speed: float = absf(travel_x) / maxf(delta, 0.001)
	if moving and absf(travel_x) > 0.001:
		boat_direction = signf(travel_x)
	last_boat_position = boat.global_position
	boat_impact = maxf(0.0, boat_impact - delta * 0.85)
	var gentle: bool = level.juice.reduced_motion()
	var strength: float = clampf(speed / 90.0, 0, 1) if moving and not gentle else 0.0
	for pool in pools:
		if pool.boat_pool:
			pool.lava_material().set_shader_parameter("boat_x", boat.global_position.x)
			pool.lava_material().set_shader_parameter("boat_strength", strength)
			pool.lava_material().set_shader_parameter("boat_direction", boat_direction)
			pool.lava_material().set_shader_parameter("boat_impact", 0.0 if gentle else boat_impact)
			pool.lava_material().set_shader_parameter("boat_idle", 0.0 if gentle else 0.15)
	wake_timer = maxf(0, wake_timer - delta)
	if moving and speed > 3 and wake_timer <= 0 and not gentle:
		wake_timer = 0.16
		wake_count += 1
		boat_splash(0.22)
