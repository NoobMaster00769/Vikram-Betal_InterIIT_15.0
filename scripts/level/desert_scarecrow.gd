extends AnimatedSprite2D

signal struck(at: Vector2, direction: Vector2, ground_y: float, toppled: bool)

const COMBAT_AUDIO = preload("res://scripts/combat_audio.gd")
const SNAP = preload("res://assets/audio/combat/scarecrow_snap.wav")
const COLLAPSE = preload("res://assets/audio/combat/scarecrow_collapse.wav")
const ART = preload("res://scripts/level/desert_scarecrow_art.gd")
const CELL_SIZE := Vector2i(160, 88)
const GROUND_ANCHOR := Vector2i(64, 76)
const ATLAS_ORIGIN := Vector2i(19, 12)
const ATLAS_PATCH := Rect2i(18, 12, 4, 4)

static var _shared_frames: SpriteFrames
static var _hit_masks: Array[BitMap] = []

var _stage := 0

static func replace_tiles(layer: TileMapLayer, source: int, on_struck: Callable) -> void:
	var origins := layer.get_used_cells_by_id(source, ATLAS_ORIGIN, 0)
	for origin in origins:
		for y in range(ATLAS_PATCH.position.y, ATLAS_PATCH.end.y):
			for x in range(ATLAS_PATCH.position.x, ATLAS_PATCH.end.x):
				var atlas := Vector2i(x, y)
				var cell := origin + atlas - ATLAS_ORIGIN
				if layer.get_cell_source_id(cell) == source and layer.get_cell_atlas_coords(cell) == atlas:
					layer.erase_cell(cell)
		var scarecrow := new()
		var cell_center := layer.map_to_local(origin)
		scarecrow.position = cell_center + Vector2(9, 56)
		scarecrow.struck.connect(on_struck)
		layer.add_child(scarecrow)

func _ready() -> void:
	if _shared_frames == null:
		_build_frames()
	sprite_frames = _shared_frames
	centered = false
	offset = -Vector2(GROUND_ANCHOR)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	animation = &"break_arm"
	add_to_group(&"desert_scarecrows")

static func _build_frames() -> void:
	_shared_frames = SpriteFrames.new()
	_shared_frames.remove_animation(&"default")
	_add_transition(&"break_arm", ART.BREAK_ARM, 10)
	_add_transition(&"topple", ART.TOPPLE, 11)

static func _add_transition(clip: StringName, png: String, count: int) -> void:
	var sheet := Image.new()
	var error := sheet.load_png_from_buffer(Marshalls.base64_to_raw(png))
	assert(error == OK)
	var texture := ImageTexture.create_from_image(sheet)
	_shared_frames.add_animation(clip)
	_shared_frames.set_animation_loop(clip, false)
	_shared_frames.set_animation_speed(clip, 12.0)
	for column in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(column * CELL_SIZE.x, 0), Vector2(CELL_SIZE))
		atlas.filter_clip = true
		_shared_frames.add_frame(clip, atlas)
	# Keep the airborne/ground debris out of the spear target.
	var standing := sheet.get_region(Rect2i(44, 0, 49, GROUND_ANCHOR.y - 13))
	var mask := BitMap.new()
	mask.create_from_image_alpha(standing)
	_hit_masks.append(mask)

func strike_with_spear(tip: Vector2, direction: Vector2) -> bool:
	if _stage >= 2 or is_playing():
		return false
	var mask := _hit_masks[_stage]
	var origin := Vector2i(44, 0)
	# Check the actual spearhead against opaque pixels in this damage state.
	for distance in range(5):
		var sample := to_local(tip - direction * distance) + Vector2(GROUND_ANCHOR)
		var pixel := Vector2i(sample.floor()) - origin
		if Rect2i(Vector2i.ZERO, mask.get_size()).has_point(pixel) and mask.get_bitv(pixel):
			play(&"break_arm" if _stage == 0 else &"topple")
			set_frame_and_progress(1, 0.0)
			_stage += 1
			COMBAT_AUDIO.play_prop_impact(self, SNAP if _stage == 1 else COLLAPSE, to_local(tip), -8.0)
			struck.emit(tip - direction * distance, direction, global_position.y, _stage == 2)
			return true
	return false
