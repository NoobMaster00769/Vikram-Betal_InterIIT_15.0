extends Node2D
## Betal trails Vikram's movement after the reveal and waits at the arena entry.
const FOLLOW_OFFSET := Vector2(-96.0, -64.0)
const FOLLOW_DELAY := 0.5
const INITIAL_FLIGHT_SPEED := 145.0
const FLIGHT_SHEET := preload("res://assets/betal/Betaal-Flying-Away.png")
const HOVER_SHEET := preload("res://assets/betal/Betaal-Floating-Idle.png")

var follow_target: CharacterBody2D
var hover_anchor := Vector2.ZERO
var clock := 0.0
var sprite := AnimatedSprite2D.new()
var _flag_history: Array[Vector2] = []
var _next_flag := 0
var _approaching_flag := true
var _in_flight := false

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
	set_physics_process(is_instance_valid(follow_target))
	if is_instance_valid(follow_target):
		_flag_history.resize(maxi(1, roundi(FOLLOW_DELAY * Engine.physics_ticks_per_second)))
		_flag_history.fill(follow_target.position + FOLLOW_OFFSET)
		sprite.flip_h = true

func _add_animation(frames: SpriteFrames, animation: StringName, sheet: Texture2D, fps: float) -> void:
	frames.add_animation(animation)
	frames.set_animation_speed(animation, fps)
	frames.set_animation_loop(animation, true)
	for index: int in range(8):
		var texture := AtlasTexture.new()
		texture.atlas = sheet
		texture.region = Rect2(index * 162, 0, 162, 162)
		frames.add_frame(animation, texture)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(follow_target):
		return
	# Replay the flag's position half a second later, including reversals and stops.
	var flag := _flag_history[_next_flag]
	_flag_history[_next_flag] = follow_target.position + FOLLOW_OFFSET
	_next_flag = (_next_flag + 1) % _flag_history.size()

	var previous := hover_anchor
	if _approaching_flag:
		hover_anchor = hover_anchor.move_toward(flag, INITIAL_FLIGHT_SPEED * delta)
		_approaching_flag = not hover_anchor.is_equal_approx(flag)
	else:
		hover_anchor = flag
	var movement := hover_anchor - previous
	_in_flight = movement.length_squared() > 0.0001
	if absf(movement.x) > 0.01:
		sprite.flip_h = movement.x < 0.0

func _process(delta: float) -> void:
	var preferences := get_node_or_null("/root/Preferences")
	var reduced: bool = preferences != null and bool(preferences.values.get("reduced_motion", false))
	var animation: StringName = &"flight"
	if is_instance_valid(follow_target):
		animation = &"flight" if _in_flight else &"hover"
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
