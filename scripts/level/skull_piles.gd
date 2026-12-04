extends TileMapLayer
## Replaces the painted pile only when the player touches it.

@export var skull_atlas_source: int
@export var large_skull_atlas_source := -1
const WALK_SOUND := preload("res://assets/audio/environment/bones_walk.wav")
const LAND_SOUND := preload("res://assets/audio/environment/bones_landing.wav")
const CONTACT_MARGIN := 9.0
const REFERENCE_CENTERS: Array[Vector2] = [
	Vector2(2, 14), Vector2(8, 14), Vector2(14, 14), Vector2(20, 14),
	Vector2(26, 14), Vector2(32, 14), Vector2(38, 14), Vector2(44, 14),
	Vector2(49, 14), Vector2(13, 12), Vector2(18, 10), Vector2(24, 10),
	Vector2(30, 10), Vector2(39, 11), Vector2(20, 8), Vector2(26, 6), Vector2(31, 7),
]

const LARGE_SKULL_ROWS := [
	[Vector2i.ZERO, Vector2i.ZERO, Vector2i(3, 7), Vector2i(2, 7), Vector2i(2, 8), Vector2i(1, 8), Vector2i(1, 8), Vector2i(1, 8), Vector2i(2, 7)],
	[Vector2i.ZERO, Vector2i(9, 12), Vector2i(8, 12), Vector2i(7, 13), Vector2i(7, 13), Vector2i(7, 13), Vector2i(7, 13), Vector2i(8, 12), Vector2i(8, 12)],
	[Vector2i(13, 16), Vector2i(13, 18), Vector2i(12, 18), Vector2i(12, 19), Vector2i(12, 19), Vector2i(12, 19), Vector2i(12, 19), Vector2i(13, 19), Vector2i(13, 18)],
	[Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i(20, 23), Vector2i(20, 26), Vector2i(19, 27), Vector2i(20, 28), Vector2i(20, 28)],
]

class Pile:
	var cells: Array[Vector2i] = []
	var artwork: Image
	var origin: Vector2
	var bounds: Rect2
	var atlas_start: int
	var large := false
	var debris_bounds := Rect2()
	var debris_contact := true

var _piles: Array[Pile] = []
var _debris: Array[Pile] = []
var _player: CharacterBody2D
var _last_foot: Vector2
var _last_grounded := false
var _has_previous := false
var _active_sounds: Dictionary[AudioStreamPlayer, Rect2] = {}

func _ready() -> void:
	process_physics_priority = 50
	_collect_piles(skull_atlas_source, false)
	if large_skull_atlas_source >= 0:
		_collect_piles(large_skull_atlas_source, true)

func _collect_piles(source: int, large: bool) -> void:
	var atlas := tile_set.get_source(source) as TileSetAtlasSource
	var texture_image := atlas.texture.get_image()
	if texture_image.is_compressed():
		if texture_image.decompress() != OK:
			set_physics_process(false)
			return
	var cells := get_used_cells_by_id(source)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.y == b.y else a.y < b.y)
	var first_new_pile := _piles.size()
	var pile: Pile
	var previous_atlas := Vector2i(-2, -2)
	for cell in cells:
		var coord := get_cell_atlas_coords(cell)
		var matches := (coord.y == 20 and coord.x >= 13 and coord.x <= 14) if large else (
			coord.x >= 11 and coord.x <= 14 and coord.y >= 2 and coord.y <= 3)
		if not matches:
			continue
		if pile == null or cell != pile.cells.back() + Vector2i.RIGHT or coord != previous_atlas + Vector2i.RIGHT:
			pile = Pile.new()
			pile.atlas_start = coord.x
			pile.large = large
			_piles.append(pile)
		pile.cells.append(cell)
		previous_atlas = coord
	for pile_index in range(first_new_pile, _piles.size()):
		var entry := _piles[pile_index]
		var first := entry.cells[0]
		var size := atlas.texture_region_size
		entry.origin = map_to_local(first) - Vector2(size) * 0.5
		entry.artwork = Image.create_empty(size.x * entry.cells.size(), size.y, false, Image.FORMAT_RGBA8)
		for index in entry.cells.size():
			var region := atlas.get_tile_texture_region(get_cell_atlas_coords(entry.cells[index]))
			entry.artwork.blit_rect(texture_image, region, Vector2i(index * size.x, 0))
		var visible := entry.artwork.get_used_rect()
		if large:
			# The sword above the pile is static decoration, not landing height.
			visible = visible.intersection(Rect2i(0, 7, entry.artwork.get_width(), size.y - 7))
		entry.bounds = Rect2(visible)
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
	for pile in _debris:
		if not pile.debris_bounds.has_point(foot):
			pile.debris_contact = false
		elif not pile.debris_contact and grounded and _has_previous and foot_travel < 40.0:
			if absf(foot.x - _last_foot.x) > 0.01 or not _last_grounded:
				for sound in _active_sounds.keys():
					var sound_bounds: Rect2 = _active_sounds[sound]
					if sound_bounds == pile.bounds.grow(CONTACT_MARGIN) or sound_bounds == pile.debris_bounds.grow(CONTACT_MARGIN):
						_stop_bones(sound)
				_play_bones(pile.debris_bounds, not _last_grounded)
				pile.debris_contact = true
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
	if _piles.is_empty() and _debris.is_empty() and _active_sounds.is_empty():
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
	if pile.large:
		_jostle_large_skulls(pile, direction, is_finite(landing_x))
		_debris.append(pile)
		return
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
					_extend_debris(pile, sprite.position.x, rect.size.x)
					continue
		_extend_debris(pile, sprite.position.x + side * travel, rect.size.x)
		var delay: float = distance_from_hit * 0.002
		var tween := sprite.create_tween().set_parallel(true).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tween.tween_property(sprite, "position:x", sprite.position.x + side * travel, 0.42).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(sprite, "position:y", sprite.position.y + ground_gap, 0.22).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	_debris.append(pile)

func _extend_debris(pile: Pile, left: float, width: float) -> void:
	# Track the final horizontal footprint at the walkable floor, not the old tiles.
	var strip := Rect2(left - 5.0, pile.bounds.end.y - 9.0, width + 10.0, 18.0)
	pile.debris_bounds = pile.debris_bounds.merge(strip) if pile.debris_bounds.has_area() else strip

func _jostle_large_skulls(pile: Pile, direction: int, landing: bool) -> void:
	var base := pile.artwork.duplicate() as Image
	var sprites: Array[Sprite2D] = []
	for index in LARGE_SKULL_ROWS.size():
		var piece := Image.create_empty(base.get_width(), base.get_height(), false, Image.FORMAT_RGBA8)
		for row in LARGE_SKULL_ROWS[index].size():
			var span: Vector2i = LARGE_SKULL_ROWS[index][row]
			for atlas_x in range(span.x + 209, span.y + 209):
				var x := atlas_x - pile.atlas_start * 16
				var y: int = row + 7
				if x >= 0 and x < base.get_width():
					piece.set_pixel(x, y, base.get_pixel(x, y))
					base.set_pixel(x, y, Color.TRANSPARENT)
		sprites.append(_add_large_skull_piece(piece, pile.origin))
	for cell in pile.cells:
		erase_cell(cell)
	_extend_debris(pile, pile.bounds.position.x, pile.bounds.size.x)
	var remainder := _add_large_skull_piece(base, pile.origin)
	if remainder != null:
		for sprite in sprites:
			if sprite != null:
				move_child(remainder, sprite.get_index())
				break
	for index in sprites.size():
		var sprite := sprites[index]
		if sprite == null:
			continue
		var start := sprite.position
		var tween := sprite.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tween.tween_interval(float(index) * 0.012)
		if landing:
			# Each skull reacts individually and stays within the original cluster.
			var peak_x: int = [1, -2, 1, 2][index]
			var end_x: int = [-1, 1, 0, 1][index]
			var lift: int = [1, 2, 2, 1][index]
			_extend_debris(pile, start.x + end_x, sprite.texture.get_width())
			tween.tween_property(sprite, "position", start + Vector2(peak_x, -lift), 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tween.tween_property(sprite, "position", start + Vector2(end_x, 0), 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		else:
			var travel := float(direction * (2 + index))
			_extend_debris(pile, start.x + travel, sprite.texture.get_width())
			var settle := float(1 if index == 1 or index == 2 else 0)
			tween.tween_property(sprite, "position", start + Vector2(travel, settle), 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

func _add_large_skull_piece(art: Image, origin: Vector2) -> Sprite2D:
	var region := art.get_used_rect()
	if not region.has_area():
		return null
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture = ImageTexture.create_from_image(art.get_region(region))
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = origin + Vector2(region.position)
	add_child(sprite)
	return sprite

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
