extends Node2D
## Draws the longer spear over the supplied mounted frames at native pixel scale.
const EXTENSION := 14.0
const METAL := [Color("#555b60"), Color("#bec0bb"), Color("#e1ddd0")]
const SHAFT := Color("#b99054")
const SHAFT_SHADOW := Color("#442919")
const DIRECTIONS := {
	&"idle": [Vector2(3,-14)],
	&"run": [Vector2(9,-11)],
	&"attack_idle": [Vector2(3,-14), Vector2(10,-10), Vector2(14,-2), Vector2.RIGHT,
		Vector2.RIGHT, Vector2.RIGHT, Vector2(14,-3), Vector2(3,-14)],
	&"attack": [Vector2(9,-11), Vector2(10,-10), Vector2(14,-2), Vector2.RIGHT,
		Vector2.RIGHT, Vector2.RIGHT, Vector2(14,-3), Vector2(9,-11)],
}
const TRANSITION_GRIPS := {
	&"raise": [Vector2i(-2,12), Vector2i(-1,12), Vector2i(-3,10), Vector2i(-3,8),
		Vector2i(-2,5), Vector2i(-2,5), Vector2i(-3,6), Vector2i(4,11), Vector2i(3,13), Vector2i(3,11)],
	&"stop": [Vector2i(1,11), Vector2i(1,10), Vector2i(1,10), Vector2i(2,8), Vector2i(2,9), Vector2i(3,11)],
}

var _sprite: AnimatedSprite2D
var _mounted_frames: SpriteFrames
var _frames: Dictionary
var _drawing: Dictionary

func bind(sprite: AnimatedSprite2D, frames: SpriteFrames) -> void:
	_sprite = sprite
	_mounted_frames = frames
	use_parent_material = true
	for clip: StringName in DIRECTIONS:
		var pictures: Array[Dictionary] = []
		var first: AtlasTexture = frames.get_frame_texture(clip, 0)
		var sheet := first.atlas.get_image()
		var directions: Array = DIRECTIONS[clip]
		for index in frames.get_frame_count(clip):
			var frame: AtlasTexture = frames.get_frame_texture(clip, index)
			var direction: Vector2 = directions[index % directions.size()].normalized()
			pictures.append(_trace_frame(sheet, Rect2i(frame.region), direction))
		_frames[clip] = pictures
	for clip: StringName in TRANSITION_GRIPS:
		var pictures: Array[Dictionary] = []
		var first: AtlasTexture = frames.get_frame_texture(clip, 0)
		var sheet := first.atlas.get_image()
		var grips: Array = TRANSITION_GRIPS[clip]
		for index in frames.get_frame_count(clip):
			var frame: AtlasTexture = frames.get_frame_texture(clip, index)
			pictures.append(_held_frame(sheet, Rect2i(frame.region), grips[index]))
		_frames[clip] = pictures
	_sprite.frame_changed.connect(_sync_frame)
	_sprite.animation_changed.connect(_sync_frame)
	_sprite.sprite_frames_changed.connect(_sync_frame)
	_sync_frame()

func _trace_frame(sheet: Image, region: Rect2i, direction: Vector2) -> Dictionary:
	var metal_pixels: Array[Vector2i] = []
	var colors := PackedColorArray()
	var center := Vector2i(Vector2(region.size) * 0.5)
	var tip := Vector2i.ZERO
	var socket := Vector2i.ZERO
	var nearest := INF
	var farthest := -INF
	for y in region.size.y:
		for x in region.size.x:
			var pixel := Vector2i(x, y)
			var color := sheet.get_pixelv(region.position + pixel)
			if color not in METAL:
				continue
			var at := pixel - center
			metal_pixels.append(at)
			colors.append(color)
			var depth := Vector2(at).dot(direction)
			if depth < nearest:
				socket = at
				nearest = depth
			if depth > farthest:
				tip = at
				farthest = depth
	if metal_pixels.is_empty():
		return {}
	var shift := Vector2i((direction * EXTENSION).round())
	return {"metal": metal_pixels, "colors": colors, "socket": socket, "shift": shift, "tip": tip + shift}

func _held_frame(sheet: Image, region: Rect2i, grip: Vector2i) -> Dictionary:
	var idle_blade: Dictionary = _frames[&"idle"][0]
	if idle_blade.is_empty():
		return {}
	var axis: Vector2 = DIRECTIONS[&"idle"][0].normalized()
	var butt := grip - Vector2i((axis * 14.0).round())
	var socket := grip + Vector2i((axis * 34.0).round())
	var blade_shift: Vector2i = socket - idle_blade.socket
	var hand: Array[Vector2i] = []
	var hand_colors := PackedColorArray()
	var origin := region.position + Vector2i(32, 32)
	for y in range(-1, 2):
		for x in range(-1, 1):
			var pixel := grip + Vector2i(x, y)
			var color := sheet.get_pixelv(origin + pixel)
			if color.a > 0.0:
				hand.append(pixel)
				hand_colors.append(color)
	return {"metal": idle_blade.metal, "colors": idle_blade.colors, "socket": butt,
		"shift": socket - butt, "blade_shift": blade_shift,
		"tip": idle_blade.tip - idle_blade.shift + blade_shift, "hand": hand, "hand_colors": hand_colors}

func _sync_frame() -> void:
	_drawing = {}
	if _sprite.sprite_frames == _mounted_frames and _frames.has(_sprite.animation):
		var poses: Array[Dictionary] = _frames[_sprite.animation]
		# Godot can emit animation_changed before resetting the previous clip's frame.
		if _sprite.frame < poses.size():
			_drawing = poses[_sprite.frame]
	(_sprite.material as ShaderMaterial).set_shader_parameter("hide_spearhead", not _drawing.is_empty() and DIRECTIONS.has(_sprite.animation))
	queue_redraw()

func _process(_delta: float) -> void:
	scale.x = -1.0 if _sprite.flip_h else 1.0

func tip_world(facing: float) -> Vector2:
	var tip: Vector2 = Vector2(_drawing.get("tip", Vector2i(30, -3))) + Vector2(0.5, 0.5)
	return _sprite.to_global(Vector2(tip.x * facing, tip.y))

func _draw() -> void:
	if _drawing.is_empty():
		return
	var socket: Vector2 = Vector2(_drawing.socket)
	var shift: Vector2 = Vector2(_drawing.shift)
	var steps := int(maxf(absf(shift.x), absf(shift.y)))
	var shaft := PackedVector2Array()
	for step in steps + 1:
		var at := (socket + shift * (float(step) / steps)).round()
		shaft.append(at)
		draw_rect(Rect2(at + Vector2(0, 1), Vector2.ONE), SHAFT_SHADOW)
	for at: Vector2 in shaft:
		draw_rect(Rect2(at, Vector2.ONE), SHAFT)
	var metal: Array[Vector2i] = _drawing.metal
	var colors: PackedColorArray = _drawing.colors
	var blade_shift := Vector2(_drawing.get("blade_shift", shift))
	for index in metal.size():
		draw_rect(Rect2(Vector2(metal[index]) + blade_shift, Vector2.ONE), colors[index])
	if _drawing.has("hand"):
		var hand: Array[Vector2i] = _drawing.hand
		var hand_colors: PackedColorArray = _drawing.hand_colors
		for index in hand.size():
			draw_rect(Rect2(Vector2(hand[index]), Vector2.ONE), hand_colors[index])
