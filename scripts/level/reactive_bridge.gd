extends Node2D
## A damped spring drives both the painted deck and its collision surface.
enum EndSupport { BOTH, FREE_RIGHT, FREE_LEFT }

@export_enum("2 Pixels:2", "4 Pixels:4") var plank_strip_width: int = 4
@export var end_support := EndSupport.BOTH
@export var deck_points: PackedVector2Array
@export var use_baked_collision: bool = false
@export var max_sag: float = 1.6

var player: CharacterBody2D
var points: PackedVector2Array
var polygons: Array[CollisionPolygon2D] = []
var strips: Array[Sprite2D] = []
var bases: Array[Vector2] = []
var sag: float = 0.0
var spring_velocity: float = 0.0
var last_frame: int = -1
var loaded_last_frame: bool = false
var base_polygons: Array[PackedVector2Array] = []
var render_pixel_scale: float = 5.0
var creak_sound := AudioStreamPlayer2D.new()
var creak_cooldown := 0.0
var creak_travel := 0.0
var last_load_x := 0.0
var landing_speed := 0.0

func configure(art: TileMapLayer, deck: PackedVector2Array, actor: CharacterBody2D, weight: float, pixels: float = 0.0) -> void:
	player = actor
	creak_sound.name = "BridgeCreak"
	creak_sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	creak_sound.stream = preload("res://assets/audio/environment/bridge_creak.ogg")
	creak_sound.volume_db = -20.0
	creak_sound.max_distance = 550.0
	creak_sound.attenuation = 2.0
	creak_sound.bus = preload("res://scripts/combat_audio.gd").bus()
	add_child(creak_sound)
	points = deck
	max_sag = weight
	render_pixel_scale = pixels if pixels > 0 else get_parent().pixel_scale
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_physics_priority = -10
	var body := get_node_or_null("DeckCollision") as StaticBody2D
	if body == null:
		body = StaticBody2D.new()
		body.name = "DeckCollision"
		add_child(body)
	body.collision_layer = 1
	body.set_meta("footstep_surface", "wood")
	body.collision_mask = 2
	if use_baked_collision:
		# Keep edited/deleted/added polygons exactly as authored in the scene.
		for child: Node in body.get_children():
			if child is CollisionPolygon2D:
				polygons.append(child)
				base_polygons.append(child.polygon.duplicate())
	for i: int in range(0 if use_baked_collision else points.size() - 1):
		var polygon: CollisionPolygon2D
		if i < body.get_child_count():
			polygon = body.get_child(i) as CollisionPolygon2D
		else:
			polygon = CollisionPolygon2D.new()
			var a := points[i]
			var b := points[i + 1]
			polygon.polygon = PackedVector2Array([a, b, b + Vector2(0, 12), a + Vector2(0, 12)])
			body.add_child(polygon)
		polygons.append(polygon)
		base_polygons.append(polygon.polygon.duplicate())
	var strip_width := 2 if name == &"ShortBridgeMotion" else plank_strip_width
	for cell: Vector2i in art.get_used_cells():
		var source := art.tile_set.get_source(art.get_cell_source_id(cell)) as TileSetAtlasSource
		var region := source.get_tile_texture_region(art.get_cell_atlas_coords(cell))
		var flip_h := (art.get_cell_alternative_tile(cell) & TileSetAtlasSource.TRANSFORM_FLIP_H) != 0
		for offset: int in range(0, 16, strip_width):
			var sprite := Sprite2D.new()
			var texture := AtlasTexture.new()
			texture.atlas = source.texture
			var source_x := region.size.x - strip_width - offset if flip_h else offset
			texture.region = Rect2(region.position + Vector2i(source_x, 0), Vector2(strip_width, region.size.y))
			texture.filter_clip = true
			sprite.texture = texture
			sprite.centered = false
			sprite.flip_h = flip_h
			var at := art.position + Vector2(cell * art.tile_set.tile_size) + Vector2(offset, 0)
			# The final short-bridge plank becomes descending, visible treads.
			if name == &"ShortBridgeMotion" and cell.x == 20 and cell.y == 0 :
				at.y = floorf((at.x - 320) * 0.5)
			sprite.position = at
			add_child(sprite)
			strips.append(sprite)
			bases.append(at)
	if name == &"ShortBridgeMotion":
		var atlas: Texture2D = (art.tile_set.get_source(3) as TileSetAtlasSource).texture
		for i: int in range(8):
			var sprite := Sprite2D.new()
			var texture := AtlasTexture.new()
			texture.atlas = atlas
			texture.region = Rect2(64, 272, 2, 5)
			texture.filter_clip = true
			sprite.texture = texture
			sprite.centered = false
			var at := Vector2(336 + i * 2, 8 + i)
			sprite.position = at
			add_child(sprite)
			strips.append(sprite)
			bases.append(at)
	art.hide()
	_update_collision()

func _profile(x: float) -> float:
	var fraction := clampf((x - points[0].x) / (points[-1].x - points[0].x), 0, 1)
	if end_support == EndSupport.BOTH:
		return sin(fraction * PI)
	var distance_from_anchor := 1.0 - fraction if end_support == EndSupport.FREE_LEFT else fraction
	return distance_from_anchor * distance_from_anchor

func deck_height(x: float) -> float:
	for i: int in range(points.size() - 1):
		if x <= points[i + 1].x:
			return lerpf(points[i].y, points[i + 1].y, clampf((x - points[i].x) / (points[i + 1].x - points[i].x), 0, 1)) + sag * _profile(x)
	return points[-1].y

func _physics_process(delta: float) -> void:
	creak_cooldown = maxf(0.0, creak_cooldown - delta)
	var x := player.global_position.x
	var after_start := x >= points[0].x if end_support == EndSupport.FREE_LEFT else x > points[0].x + 4
	var before_end := x <= points[-1].x if end_support == EndSupport.FREE_RIGHT else x < points[-1].x - 4
	var loaded := player.is_on_floor() and after_start and before_end and absf(player.position.y - deck_height(x)) < 5
	var target := max_sag * _profile(x) if loaded else 0.0
	if loaded:
		if not loaded_last_frame:
			_play_creak(x, clampf(landing_speed / 450.0, 0.25, 1.0))
			creak_travel = 0.0
		else:
			creak_travel += absf(x - last_load_x)
			if creak_travel >= 10.0 and absf(spring_velocity) > 0.15:
				_play_creak(x, 0.25 + 0.25 * _profile(x))
		landing_speed = 0.0
	else:
		landing_speed = maxf(0.0, player.velocity.y)
	last_load_x = x
	if loaded and not loaded_last_frame:
		spring_velocity += max_sag * 3.5
	if loaded and player.sprite.animation == &"Run" and player.sprite.frame != last_frame and player.sprite.frame in [1, 5]:
		spring_velocity += max_sag * 1.25
	last_frame = player.sprite.frame
	loaded_last_frame = loaded
	spring_velocity += (target - sag) * 65.0 * delta
	spring_velocity *= exp(-2.8 * delta)
	sag = clampf(sag + spring_velocity * delta, -1.5, max_sag + 3.0)
	_update_collision()

func _play_creak(x: float, strength: float) -> void:
	if creak_cooldown > 0.0 or creak_sound.playing:
		return
	creak_sound.global_position = Vector2(x, player.global_position.y)
	creak_sound.volume_db = lerpf(-24.0, -12.0, strength)
	creak_sound.pitch_scale = lerpf(1.08, 0.88, strength)
	creak_sound.play()
	creak_cooldown = 0.65
	creak_travel = 0.0

func _update_collision() -> void:
	for i: int in range(polygons.size()):
		var deformed := base_polygons[i].duplicate()
		for j in deformed.size():
			deformed[j].y += sag * _profile(deformed[j].x)
		polygons[i].polygon = deformed

func _process(_delta: float) -> void:
	var pixels: float = render_pixel_scale
	for i: int in range(strips.size()):
		var at := bases[i]
		at.y += sag * _profile(at.x + strips[i].texture.get_width() * 0.5)
		strips[i].position = (at * pixels).round() / pixels
