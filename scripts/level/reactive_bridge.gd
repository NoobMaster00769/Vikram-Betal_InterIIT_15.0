extends Node2D
## A damped spring drives both the painted deck and its collision surface.
var player: CharacterBody2D
var points: PackedVector2Array
var polygons: Array[CollisionPolygon2D] = []
var strips: Array[Sprite2D] = []
var bases: Array[Vector2] = []
var sag: float = 0.0
var spring_velocity: float = 0.0
var max_sag: float = 1.6
var last_frame: int = -1
var loaded_last_frame: bool = false

func configure(art: TileMapLayer, deck: PackedVector2Array, actor: CharacterBody2D, weight: float) -> void:
	player = actor
	points = deck
	max_sag = weight
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_physics_priority = -10
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 2
	add_child(body)
	for i: int in range(points.size() - 1):
		var polygon := CollisionPolygon2D.new()
		body.add_child(polygon)
		polygons.append(polygon)
	for cell: Vector2i in art.get_used_cells():
		var source := art.tile_set.get_source(art.get_cell_source_id(cell)) as TileSetAtlasSource
		var region := source.get_tile_texture_region(art.get_cell_atlas_coords(cell))
		var strip_width := 2 if name == &"ShortBridgeMotion" else 4
		for half: int in range(16 / strip_width):
			var sprite := Sprite2D.new()
			var texture := AtlasTexture.new()
			texture.atlas = source.texture
			texture.region = Rect2(region.position + Vector2i(half * strip_width, 0), Vector2(strip_width, region.size.y))
			texture.filter_clip = true
			sprite.texture = texture
			sprite.centered = false
			var at := art.position + Vector2(cell * art.tile_set.tile_size) + Vector2(half * strip_width, 0)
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
	return sin(fraction * PI)

func deck_height(x: float) -> float:
	for i: int in range(points.size() - 1):
		if x <= points[i + 1].x:
			return lerpf(points[i].y, points[i + 1].y, clampf((x - points[i].x) / (points[i + 1].x - points[i].x), 0, 1)) + sag * _profile(x)
	return points[-1].y

func _physics_process(delta: float) -> void:
	var x := player.global_position.x
	var loaded := player.is_on_floor() and x > points[0].x + 4 and x < points[-1].x - 4 and absf(player.position.y - deck_height(x)) < 5
	var target := max_sag * _profile(x) if loaded else 0.0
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

func _update_collision() -> void:
	for i: int in range(polygons.size()):
		var a := points[i] + Vector2(0, sag * _profile(points[i].x))
		var b := points[i + 1] + Vector2(0, sag * _profile(points[i + 1].x))
		polygons[i].polygon = PackedVector2Array([a, b, b + Vector2(0, 12), a + Vector2(0, 12)])

func _process(_delta: float) -> void:
	var pixels: float = get_parent().pixel_scale
	for i: int in range(strips.size()):
		var at := bases[i]
		at.y += sag * _profile(at.x + strips[i].texture.get_width() * 0.5)
		strips[i].position = (at * pixels).round() / pixels
