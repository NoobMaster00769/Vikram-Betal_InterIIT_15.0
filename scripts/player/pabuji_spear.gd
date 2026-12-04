@tool
extends Node2D
## One straight native-resolution shaft per pose. The rendered endpoint is also the hit-test tip.
const SHAFT := Color("#785638")
const TIP := Color("#c5c4b8")
const COMBAT_READY_ANGLE := deg_to_rad(-16.0)
const LOWERED_ANGLE := deg_to_rad(17.0)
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
		[Vector2(5, 0), Vector2(29, -7)],
		[Vector2(8, -1), Vector2(38, -3)],
		[Vector2(14, -2), Vector2(44, -3)],
		[Vector2(14, -2), Vector2(44, -3)],
		[Vector2(9, 0), Vector2(40, -7)],
		[Vector2(9, -1), Vector2(15, -32)],
	],
	&"attack": [
		[Vector2(10, 0), Vector2(28, -25)],
		[Vector2(8, -2), Vector2(27, -24)],
		[Vector2(7, 0), Vector2(31, -7)],
		[Vector2(8, 0), Vector2(39, -2)],
		[Vector2(14, -1), Vector2(44, -2)],
		[Vector2(14, -2), Vector2(44, -3)],
		[Vector2(10, 0), Vector2(41, -7)],
		[Vector2(11, 0), Vector2(29, -25)],
	],
	&"recoil": [
		[Vector2(9, -1), Vector2(15, -32)],
		[Vector2(7, -1), Vector2(15, -32)],
		[Vector2(6, -1), Vector2(15, -32)],
		[Vector2(7, -1), Vector2(15, -32)],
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
var _stance_amount := 0.0
var _lowered_amount := 0.0
var _follow_up := false

func _ready() -> void:
	if Engine.is_editor_hint():
		var preview := get_parent() as AnimatedSprite2D
		bind(preview, preview.sprite_frames)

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
	if Engine.is_editor_hint() or _sprite.sprite_frames == _mounted_frames:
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
	if not is_instance_valid(_sprite):
		return
	scale.x = -1.0 if _sprite.flip_h else 1.0

func set_stance(amount: float, lowered: float, follow_up: bool) -> void:
	if is_equal_approx(_stance_amount, amount) and is_equal_approx(_lowered_amount, lowered) and _follow_up == follow_up:
		return
	_stance_amount = amount
	_lowered_amount = lowered
	_follow_up = follow_up
	queue_redraw()

func tip_world(facing: float) -> Vector2:
	var tip: Vector2 = _drawing.get("tip", Vector2(30, -3))
	return _sprite.to_global(Vector2((tip.x + 0.5) * facing, tip.y + 0.5))

func _draw() -> void:
	if _drawing.is_empty():
		return
	var grip: Vector2 = _drawing.grip
	var tip: Vector2 = _drawing.tip
	var stance := _stance_amount
	if _sprite.animation in [&"attack", &"attack_idle"]:
		# Keep the authored thrust and hit frames. Blend only its entry and exit poses.
		match _sprite.frame:
			0: stance = stance if _follow_up else 0.0
			1: stance = stance * 0.4 if _follow_up else 0.0
			6: stance *= 0.4
			7: pass
			_: stance = 0.0
	if stance > 0.0:
		var shaft := tip - grip
		var ready_angle := lerpf(COMBAT_READY_ANGLE, LOWERED_ANGLE, _lowered_amount)
		var angle := lerp_angle(shaft.angle(), ready_angle, stance)
		tip = grip + Vector2.from_angle(angle) * shaft.length()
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
