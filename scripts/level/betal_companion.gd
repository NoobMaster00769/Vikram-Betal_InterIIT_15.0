extends Node2D
## After the reveal Betal leads Vikram; in battle he waits at the entry.
const GUIDE_LEAD := 96.0
const GUIDE_SPEED := 145.0
const TURN_DELAY := 0.18
const FLIGHT_SHEET := preload("res://assets/betal/Betaal-Flying-Away.png")
const HOVER_SHEET := preload("res://assets/betal/Betaal-Floating-Idle.png")

var follow_target: CharacterBody2D
var guiding := false
var guide_destination := Vector2.ZERO
var hover_anchor := Vector2.ZERO
var clock := 0.0
var sprite := AnimatedSprite2D.new()
var _guide_direction := -1.0
var _requested_direction := -1.0
var _turn_time := 0.0

func _ready() -> void:
	z_index = 9
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = hover_anchor
	sprite.centered = false
	sprite.position = Vector2(-83, -84) * 0.75
	sprite.scale = Vector2.ONE * 0.75
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, &"flight", FLIGHT_SHEET, 6.0)
	_add_animation(frames, &"hover", HOVER_SHEET, 8.0)
	sprite.sprite_frames = frames
	add_child(sprite)
	sprite.play(&"flight")

func _add_animation(frames: SpriteFrames, animation: StringName, sheet: Texture2D, fps: float) -> void:
	frames.add_animation(animation)
	frames.set_animation_speed(animation, fps)
	frames.set_animation_loop(animation, true)
	for index: int in range(8):
		var texture := AtlasTexture.new()
		texture.atlas = sheet
		texture.region = Rect2(index * 162, 0, 162, 162)
		frames.add_frame(animation, texture)

func guide_to(destination: Vector2) -> void:
	guide_destination = destination
	guiding = true

func _process(delta: float) -> void:
	var preferences := get_node_or_null("/root/Preferences")
	var reduced: bool = preferences != null and bool(preferences.values.get("reduced_motion", false))
	var animation: StringName = &"flight"
	if is_instance_valid(follow_target):
		if guiding:
			animation = _update_guide(delta)
		else:
			var desired := follow_target.position + Vector2(-28 * follow_target.facing, -64)
			hover_anchor = desired if reduced else hover_anchor.lerp(desired, 1.0 - exp(-delta * 7))
			sprite.flip_h = follow_target.facing < 0
		var origin := Vector2(-81, -77) if animation == &"hover" else Vector2(-79 if sprite.flip_h else -83, -84)
		sprite.position = origin * 0.75
	if sprite.animation != animation or not sprite.is_playing():
		sprite.play(animation)
	if reduced:
		sprite.pause()
		position = hover_anchor
	else:
		clock += delta
		position = hover_anchor + Vector2(0, sin(clock * 2) * 2.5)

func _update_guide(delta: float) -> StringName:
	var player_speed := follow_target.get_real_velocity().x if follow_target.control_enabled else 0.0
	var player_direction := signf(player_speed) if absf(player_speed) > 1.0 else 0.0
	if player_direction != 0.0 and player_direction != _requested_direction:
		_requested_direction = player_direction
		_turn_time = TURN_DELAY
	if _requested_direction != _guide_direction:
		_turn_time = move_toward(_turn_time, 0.0, delta)
		if _turn_time == 0.0:
			_guide_direction = _requested_direction

	var lead_x := follow_target.position.x + _guide_direction * GUIDE_LEAD
	if _guide_direction < 0.0:
		lead_x = maxf(lead_x, guide_destination.x)
	# Hold position if chasing the old lead would make Betal fly backward mid-turn.
	if _requested_direction != _guide_direction and (lead_x - hover_anchor.x) * _guide_direction < 0.0:
		lead_x = hover_anchor.x
	var previous_x := hover_anchor.x
	hover_anchor = hover_anchor.move_toward(Vector2(lead_x, guide_destination.y - 64), GUIDE_SPEED * delta)
	sprite.flip_h = _guide_direction < 0.0
	if absf(hover_anchor.x - previous_x) > 0.01 or player_direction == _guide_direction:
		return &"flight"
	return &"hover"
