extends AnimatedSprite2D

const SHEET := preload("res://assets/desert_ending/desert_statue_break.png")
const CELL := Vector2i(96, 72)
const FOOT := Vector2i(48, 68)
const ATLAS_ORIGIN := Vector2i(24, 16)

static var _frames: SpriteFrames
static var _masks: Array[BitMap] = []
var _damage := 0

static func replace_tiles(layer: TileMapLayer, source: int) -> void:
	for origin in layer.get_used_cells_by_id(source, ATLAS_ORIGIN, 0):
		for y in range(4):
			for x in range(2):
				var offset := Vector2i(x, y)
				var cell := origin + offset
				if layer.get_cell_source_id(cell) == source and layer.get_cell_atlas_coords(cell) == ATLAS_ORIGIN + offset:
					layer.erase_cell(cell)
		var statue := new()
		statue.position = layer.map_to_local(origin) + Vector2(8, 56)
		layer.add_child(statue)

func _ready() -> void:
	if _frames == null:
		_build_frames()
	sprite_frames = _frames
	centered = false
	offset = -Vector2(FOOT)
	texture_filter = TEXTURE_FILTER_NEAREST
	animation = &"crack"
	add_to_group(&"desert_breakable_props")

static func _build_frames() -> void:
	_frames = SpriteFrames.new()
	_frames.remove_animation(&"default")
	var image := SHEET.get_image()
	for row in range(2):
		var clip := &"crack" if row == 0 else &"crumble"
		_frames.add_animation(clip)
		_frames.set_animation_loop(clip, false)
		_frames.set_animation_speed(clip, 14.0)
		for index in range(8 if row == 0 else 12):
			var cell := AtlasTexture.new()
			cell.atlas = SHEET
			cell.region = Rect2(Vector2(index * CELL.x, row * CELL.y), Vector2(CELL))
			cell.filter_clip = true
			_frames.add_frame(clip, cell)
		var mask := BitMap.new()
		mask.create_from_image_alpha(image.get_region(Rect2i(0, row * CELL.y, CELL.x, CELL.y)))
		_masks.append(mask)

func strike_with_spear(tip: Vector2, direction: Vector2) -> bool:
	if _damage >= 2 or is_playing():
		return false
	var mask := _masks[_damage]
	for distance in range(5):
		var pixel := Vector2i((to_local(tip - direction * distance) + Vector2(FOOT)).floor())
		if Rect2i(Vector2i.ZERO, CELL).has_point(pixel) and mask.get_bitv(pixel):
			play(&"crack" if _damage == 0 else &"crumble")
			set_frame_and_progress(1, 0.0)
			_damage += 1
			return true
	return false
