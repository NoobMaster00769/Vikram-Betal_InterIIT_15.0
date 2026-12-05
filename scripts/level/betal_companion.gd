extends Node2D
## Betal trails Vikram's movement after the reveal and waits at the arena entry.
const FOLLOW_OFFSET_X := -96.0
const FOLLOW_DELAY := 0.5
const INITIAL_FLIGHT_SPEED := 145.0
const FLIGHT_SHEET := preload("res://assets/betal/Betaal-Flying-Away.png")
const HOVER_SHEET := preload("res://assets/betal/Betaal-Floating-Idle.png")

var follow_target: CharacterBody2D
var hover_anchor := Vector2.ZERO
var clock := 0.0
var sprite := AnimatedSprite2D.new()
var _flag_history: Array[float] = []
var _next_flag := 0
var _approaching_flag := true
var _in_flight := false

func _ready() -> void:
	z_index = 9
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = hover_anchor
	sprite.centered = false
	sprite.scale = Vector2.ONE * 0.75
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, &"flight", FLIGHT_SHEET, 6.0)
	_add_animation(frames, &"hover", HOVER_SHEET, 8.0)
	sprite.sprite_frames = frames
	add_child(sprite)
	var following := is_instance_valid(follow_target)
	set_physics_process(following)
	if following:
		_flag_history.resize(maxi(1, roundi(FOLLOW_DELAY * Engine.physics_ticks_per_second)))
		_flag_history.fill(follow_target.position.x + FOLLOW_OFFSET_X)
		sprite.flip_h = true
	_update_animation()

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
	# Replay the horizontal trail while keeping the height set at spawn.
	var flag_x := _flag_history[_next_flag]
	_flag_history[_next_flag] = follow_target.position.x + FOLLOW_OFFSET_X
	_next_flag = (_next_flag + 1) % _flag_history.size()

	var previous_x := hover_anchor.x
	if _approaching_flag:
		hover_anchor.x = move_toward(hover_anchor.x, flag_x, INITIAL_FLIGHT_SPEED * delta)
		_approaching_flag = not is_equal_approx(hover_anchor.x, flag_x)
	else:
		hover_anchor.x = flag_x
	var movement_x := hover_anchor.x - previous_x
	_in_flight = absf(movement_x) > 0.01
	if _in_flight:
		sprite.flip_h = movement_x < 0.0

func _update_animation() -> void:
	var animation := &"flight" if is_instance_valid(follow_target) and _in_flight else &"hover"
	var origin := Vector2(-81, -77) if animation == &"hover" else Vector2(-79 if sprite.flip_h else -83, -84)
	sprite.position = origin * 0.75
	if sprite.animation != animation or not sprite.is_playing():
		sprite.play(animation)

func _process(delta: float) -> void:
	var preferences := get_node_or_null("/root/Preferences")
	var reduced: bool = preferences != null and bool(preferences.values.get("reduced_motion", false))
	_update_animation()
	if reduced:
		sprite.pause()
		position = hover_anchor
	else:
		clock += delta
		position = hover_anchor + Vector2(0, sin(clock * 2) * 2.5)
