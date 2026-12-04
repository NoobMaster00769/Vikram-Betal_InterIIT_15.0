extends TileMapLayer
## Replaces the painted pile only when the player touches it.

@export var skull_atlas_source: int
const WALK_SOUND := preload("res://assets/audio/environment/bones_walk.wav")
const LAND_SOUND := preload("res://assets/audio/environment/bones_landing.wav")
const CONTACT_MARGIN := 9.0
const REFERENCE_CENTERS: Array[Vector2] = [
	Vector2(2, 14), Vector2(8, 14), Vector2(14, 14), Vector2(20, 14),
	Vector2(26, 14), Vector2(32, 14), Vector2(38, 14), Vector2(44, 14),
	Vector2(49, 14), Vector2(13, 12), Vector2(18, 10), Vector2(24, 10),
	Vector2(30, 10), Vector2(39, 11), Vector2(20, 8), Vector2(26, 6), Vector2(31, 7),
]

class Pile:
	var cells: Array[Vector2i] = []
	var artwork: Image
	var origin: Vector2
	var bounds: Rect2
	var atlas_start: int

var _piles: Array[Pile] = []
var _player: CharacterBody2D
var _last_foot: Vector2
var _last_grounded := false
var _has_previous := false
var _active_sounds: Dictionary[AudioStreamPlayer, Rect2] = {}

func _ready() -> void:
	process_physics_priority = 50
	var atlas := tile_set.get_source(skull_atlas_source) as TileSetAtlasSource
	var texture_image := atlas.texture.get_image()
	if texture_image.is_compressed():
		if texture_image.decompress() != OK:
			set_physics_process(false)
			return
	var cells := get_used_cells_by_id(skull_atlas_source)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.y == b.y else a.y < b.y)
	var pile: Pile
	var previous_atlas := Vector2i(-2, -2)
	for cell in cells:
		var coord := get_cell_atlas_coords(cell)
		if coord.x < 11 or coord.x > 14 or coord.y < 2 or coord.y > 3:
			continue
		if pile == null or cell != pile.cells.back() + Vector2i.RIGHT or coord != previous_atlas + Vector2i.RIGHT:
			pile = Pile.new()
			pile.atlas_start = coord.x
			_piles.append(pile)
		pile.cells.append(cell)
		previous_atlas = coord
	for entry in _piles:
		var first := entry.cells[0]
		var size := atlas.texture_region_size
		entry.origin = map_to_local(first) - Vector2(size) * 0.5
		entry.artwork = Image.create_empty(size.x * entry.cells.size(), size.y, false, Image.FORMAT_RGBA8)
		for index in entry.cells.size():
			var region := atlas.get_tile_texture_region(get_cell_atlas_coords(entry.cells[index]))
			entry.artwork.blit_rect(texture_image, region, Vector2i(index * size.x, 0))
		entry.bounds = Rect2(entry.artwork.get_used_rect())
		entry.bounds.position += entry.origin

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_parent().get("player") as CharacterBody2D
		if _player == null:
			_player = get_parent().get_node_or_null("Vikram") as CharacterBody2D
		_has_previous = false
		if _player == null:
			for sound in _active_sounds.keys():
				_stop_bones(sound)
			return
	var foot := to_local(_player.global_position)
	var grounded := _player.is_on_floor()
	var foot_travel := foot.distance_to(_last_foot)
	if _has_previous and foot_travel < 40.0:
		for index in range(_piles.size() - 1, -1, -1):
			var pile := _piles[index]
			var landing_x := _landing_x(pile.bounds, _last_foot, foot, _last_grounded)
			var direction := _landing_direction(pile.bounds, landing_x) if is_finite(landing_x) else (
				_run_direction(pile.bounds, _last_foot, foot, grounded))
			if direction != 2:
				_collapse(pile, direction, landing_x)
				_piles.remove_at(index)
	for sound in _active_sounds.keys():
		if not _active_sounds[sound].has_point(foot):
			_stop_bones(sound)
	_last_foot = foot
	_last_grounded = grounded
	_has_previous = true
	if _piles.is_empty() and _active_sounds.is_empty():
		set_physics_process(false)

func _landing_x(bounds: Rect2, before: Vector2, foot: Vector2, was_grounded: bool) -> float:
	if not was_grounded and foot.y > before.y and before.y <= bounds.position.y and foot.y >= bounds.position.y:
		var crossing_x := lerpf(before.x, foot.x, (bounds.position.y - before.y) / (foot.y - before.y))
		if crossing_x >= bounds.position.x - 5.0 and crossing_x <= bounds.end.x + 5.0:
			return crossing_x
	return INF

func _landing_direction(bounds: Rect2, hit_x: float) -> int:
	var third := bounds.size.x / 3.0
	if hit_x < bounds.position.x + third:
		return -1
	if hit_x > bounds.end.x - third:
		return 1
	return 0

func _run_direction(bounds: Rect2, before: Vector2, foot: Vector2, grounded: bool) -> int:
	var reach := 5.0
	if grounded and absf(foot.y - bounds.end.y) <= 9.0:
		if foot.x > before.x and before.x < bounds.end.x and foot.x + reach >= bounds.position.x:
			return 1
		if foot.x < before.x and before.x > bounds.position.x and foot.x - reach <= bounds.end.x:
			return -1
	return 2

func _collapse(pile: Pile, direction: int, landing_x: float = INF) -> void:
	_play_bones(pile.bounds, is_finite(landing_x))
	var visible_rect := pile.artwork.get_used_rect()
	var parts: Array[Image] = []
	for center in REFERENCE_CENTERS:
		parts.append(Image.create_empty(pile.artwork.get_width(), pile.artwork.get_height(), false, Image.FORMAT_RGBA8))
	var reference_offset := Vector2(pile.atlas_start * 16 - 182, 0)
	for y in range(visible_rect.position.y, visible_rect.end.y):
		for x in range(visible_rect.position.x, visible_rect.end.x):
			var color := pile.artwork.get_pixel(x, y)
			if color.a == 0.0:
				continue
			var point := Vector2(x, y) + reference_offset
			var nearest := 0
			var distance := INF
			for index in REFERENCE_CENTERS.size():
				var offset := point - REFERENCE_CENTERS[index]
				var score := offset.x * offset.x + offset.y * offset.y * 1.4
				if score < distance:
					nearest = index
					distance = score
			parts[nearest].set_pixel(x, y, color)
	for cell in pile.cells:
		erase_cell(cell)
	for index in parts.size():
		var part := parts[index]
		var rect := part.get_used_rect()
		if not rect.has_area():
			continue
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture = ImageTexture.create_from_image(part.get_region(rect))
		sprite.position = pile.origin + Vector2(rect.position)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)
		var relative_x: float = rect.get_center().x - visible_rect.get_center().x
		var side := float(direction) if direction != 0 else (-1.0 if relative_x < 0.0 else 1.0)
		var distance_from_hit: float = absf(relative_x) if direction == 0 else (
			rect.get_center().x if direction > 0 else visible_rect.end.x - rect.get_center().x)
		var travel := 10.0 + float((index * 13) % 23)
		var ground_gap: float = visible_rect.end.y - rect.end.y
		if direction == 0:
			# Let the outside spread while upper pieces near the center settle into the join.
			travel = absf(relative_x) * (0.44 if ground_gap <= 2.0 else 0.24)
			if absf(relative_x) < 5.0 and ground_gap > 2.0:
				travel *= 0.25
		if is_finite(landing_x):
			distance_from_hit = absf(pile.origin.x + rect.get_center().x - landing_x)
			if direction != 0:
				# The near edge gives way while the far side stays piled up.
				var distance_ratio := distance_from_hit / visible_rect.size.x
				var strength := clampf((0.60 - distance_ratio) / 0.31, 0.0, 1.0)
				travel = (13.0 + float((index * 7) % 10)) * strength
				ground_gap *= strength
				if strength == 0.0:
					continue
		var delay: float = distance_from_hit * 0.002
		var tween := sprite.create_tween().set_parallel(true).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tween.tween_property(sprite, "position:x", sprite.position.x + side * travel, 0.42).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(sprite, "position:y", sprite.position.y + ground_gap, 0.22).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _play_bones(bounds: Rect2, landing: bool) -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = LAND_SOUND if landing else WALK_SOUND
	sound.bus = preload("res://scripts/combat_audio.gd").bus()
	sound.volume_db = -7.0 if landing else -12.0
	add_child(sound)
	_active_sounds[sound] = bounds.grow(CONTACT_MARGIN)
	sound.finished.connect(_stop_bones.bind(sound))
	sound.play()

func _stop_bones(sound: AudioStreamPlayer) -> void:
	_active_sounds.erase(sound)
	sound.stop()
	sound.queue_free()
