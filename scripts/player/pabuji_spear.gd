extends Node2D
## One straight native-resolution shaft per pose. The rendered endpoint is also the hit-test tip.
const SHAFT := Color("#785638")
const TIP := Color("#c5c4b8")
const SPEAR_POSES := {
	&"idle": [
		[Vector2(9, -1), Vector2(15, -32)],
		[Vector2(8, -1), Vector2(14, -32)],
		[Vector2(8, -1), Vector2(14, -32)],
		[Vector2(8, -1), Vector2(14, -32)],
		[Vector2(9, -1), Vector2(15, -32)],
	],
	&"run": [
		[Vector2(10, 0), Vector2(28, -25)],
		[Vector2(11, 0), Vector2(29, -25)],
		[Vector2(11, 0), Vector2(29, -25)],
		[Vector2(10, 1), Vector2(28, -24)],
		[Vector2(9, 1), Vector2(27, -24)],
		[Vector2(9, 0), Vector2(27, -25)],
	],
	&"attack_idle": [
		[Vector2(9, -1), Vector2(15, -32)],
		[Vector2(6, -2), Vector2(25, -24)],
		[Vector2(6, 0), Vector2(29, -7)],
		[Vector2(8, -1), Vector2(38, -3)],
		[Vector2(14, -2), Vector2(44, -3)],
		[Vector2(14, -2), Vector2(44, -3)],
		[Vector2(9, 0), Vector2(40, -7)],
		[Vector2(9, -1), Vector2(15, -32)],
	],
	&"attack": [
		[Vector2(10, 0), Vector2(28, -25)],
		[Vector2(8, -2), Vector2(27, -24)],
		[Vector2(8, 0), Vector2(31, -7)],
		[Vector2(8, 0), Vector2(39, -2)],
		[Vector2(14, -1), Vector2(44, -2)],
		[Vector2(14, -2), Vector2(44, -3)],
		[Vector2(10, 0), Vector2(41, -7)],
		[Vector2(11, 0), Vector2(29, -25)],
	],
	&"down_idle": [
		[Vector2(9, -1), Vector2(14, -28)],
		[Vector2(6, -4), Vector2(20, -27)],
		[Vector2(4, -6), Vector2(31, -17)],
		[Vector2(10, -6), Vector2(25, 11)],
		[Vector2(13, 5), Vector2(20, 27)],
		[Vector2(12, 5), Vector2(18, 27)],
		[Vector2(9, 0), Vector2(26, 15)],
		[Vector2(9, -1), Vector2(14, -28)],
	],
	&"down": [
		[Vector2(10, 0), Vector2(25, -22)],
		[Vector2(8, -4), Vector2(22, -27)],
		[Vector2(6, -6), Vector2(33, -17)],
		[Vector2(11, -5), Vector2(26, 12)],
		[Vector2(13, 6), Vector2(20, 28)],
		[Vector2(12, 5), Vector2(18, 27)],
		[Vector2(10, 0), Vector2(27, 15)],
		[Vector2(11, 0), Vector2(26, -22)],
	],
	&"recoil": [
		[Vector2(9, -1), Vector2(15, -32)],
		[Vector2(8, -1), Vector2(15, -32)],
		[Vector2(7, -1), Vector2(15, -32)],
		[Vector2(8, -1), Vector2(15, -32)],
		[Vector2(8, -1), Vector2(15, -32)],
		[Vector2(9, -1), Vector2(15, -32)],
	],
}
const TRANSITION_GRIPS := {
	&"raise": [Vector2i(-2,12), Vector2i(-1,12), Vector2i(-3,10), Vector2i(-3,8),
		Vector2i(-2,5), Vector2i(-2,5), Vector2i(-3,6), Vector2i(4,11), Vector2i(3,13), Vector2i(3,11)],
	&"stop": [Vector2i(1,11), Vector2i(1,10), Vector2i(1,10), Vector2i(2,8), Vector2i(2,9), Vector2i(3,11)],
}

var _sprite: AnimatedSprite2D
var _mounted_frames: SpriteFrames
var _drawing: Dictionary

func bind(sprite: AnimatedSprite2D, frames: SpriteFrames) -> void:
	_sprite = sprite
	_mounted_frames = frames
	use_parent_material = true
	_sprite.frame_changed.connect(_sync_frame)
	_sprite.animation_changed.connect(_sync_frame)
	_sprite.sprite_frames_changed.connect(_sync_frame)
	_sync_frame()

func _sync_frame() -> void:
	_drawing = {}
	if _sprite.sprite_frames == _mounted_frames:
		var clip := _sprite.animation
		var index := _sprite.frame
		if SPEAR_POSES.has(clip) and index < SPEAR_POSES[clip].size():
			var pose: Array = SPEAR_POSES[clip][index]
			_drawing = {"grip": pose[0], "tip": pose[1]}
		elif TRANSITION_GRIPS.has(clip) and index < TRANSITION_GRIPS[clip].size():
			var grip := Vector2(TRANSITION_GRIPS[clip][index])
			_drawing = {"grip": grip, "tip": grip + Vector2(8, -37)}
	queue_redraw()

func _process(_delta: float) -> void:
	scale.x = -1.0 if _sprite.flip_h else 1.0

func tip_world(facing: float) -> Vector2:
	var tip: Vector2 = _drawing.get("tip", Vector2(30, -3))
	return _sprite.to_global(Vector2((tip.x + 0.5) * facing, tip.y + 0.5))

func grip_world(facing: float) -> Vector2:
	var grip: Vector2 = _drawing.get("grip", Vector2(8, -3))
	return _sprite.to_global(Vector2((grip.x + 0.5) * facing, grip.y + 0.5))

func _draw() -> void:
	if _drawing.is_empty():
		return
	var grip: Vector2 = _drawing.grip
	var tip: Vector2 = _drawing.tip
	var axis := grip.direction_to(tip)
	var butt := (grip - axis * 16.0).round()
	var length := tip - butt
	var steps := int(maxf(absf(length.x), absf(length.y)))
	for step in range(steps + 1):
		var point := (butt + length * (float(step) / steps)).round()
		if point == grip:
			continue
		draw_rect(Rect2(point, Vector2.ONE), TIP if step >= steps - 2 else SHAFT)
	var blade_base := (tip - axis * 2.0).round()
	var blade_edge := Vector2(-axis.y, axis.x).round()
	draw_rect(Rect2(blade_base + blade_edge, Vector2.ONE), TIP)
