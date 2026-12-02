extends AnimatedSprite2D

const COMBAT_AUDIO = preload("res://scripts/combat_audio.gd")
const STONE_CRACK = preload("res://assets/audio/combat/stone_crack.wav")
const STONE_CRUMBLE = preload("res://assets/audio/combat/stone_crumble.wav")
const SHEET := preload("res://assets/desert_ending/desert_statue_break.png")
const CELL := Vector2i(96, 72)
const FOOT := Vector2i(48, 68)
const ATLAS_ORIGIN := Vector2i(24, 16)
const FRACTURE := [
	Vector2i(55, 24), Vector2i(54, 25), Vector2i(53, 26), Vector2i(52, 26),
	Vector2i(51, 27), Vector2i(51, 28), Vector2i(50, 29), Vector2i(50, 30),
	Vector2i(49, 31), Vector2i(48, 31), Vector2i(47, 32), Vector2i(47, 33),
	Vector2i(46, 34), Vector2i(46, 35), Vector2i(45, 36),
]
const FRACTURE_BRANCH := [
	Vector2i(51, 29), Vector2i(52, 30), Vector2i(53, 31), Vector2i(54, 31),
]
const FRACTURE_SHADOW := Color("#332923")
const FRACTURE_EDGE := Color("#d2bca1")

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
	frame_changed.connect(queue_redraw)
	animation_changed.connect(queue_redraw)
	add_to_group(&"desert_breakable_props")

func _draw() -> void:
	if animation != &"crack" or frame < 5:
		return
	var length := mini(FRACTURE.size(), (frame - 4) * 5)
	for i in range(length):
		var pixel: Vector2 = Vector2(FRACTURE[i] - FOOT)
		draw_rect(Rect2(pixel + Vector2.DOWN, Vector2.ONE), FRACTURE_EDGE)
	for i in range(length):
		draw_rect(Rect2(Vector2(FRACTURE[i] - FOOT), Vector2.ONE), FRACTURE_SHADOW)
	if frame >= 6:
		for pixel in FRACTURE_BRANCH:
			draw_rect(Rect2(Vector2(pixel - FOOT), Vector2.ONE), FRACTURE_SHADOW)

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
			COMBAT_AUDIO.play_prop_impact(self, STONE_CRACK if _damage == 1 else STONE_CRUMBLE, to_local(tip), -8.0)
			return true
	return false
