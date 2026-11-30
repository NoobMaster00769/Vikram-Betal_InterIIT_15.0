extends "res://scripts/player/vikram.gd"
## Shares Vikram's acceleration, buffered jump, coyote time and landing effects.
signal retry_requested
var hidden_in_cover: bool = false
var sneaking: bool = false
var action_left: float = 0.0

func _ready() -> void:
	spawn_point = global_position
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 8.0
	safe_margin = 0.02
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(55)
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 6
	capsule.height = 47
	shape.shape = capsule
	shape.position.y = -23.5
	add_child(shape)
	sprite.name = "Animation"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.sprite_frames = preload("res://assets/marvi/Marvi-SpriteFrames.tres")
	sprite.offset = Vector2(0,-28)
	add_child(sprite)
	add_child(sound)
	sprite.play("idle")
	facing = 1
	rng.seed = 93

func _physics_process(delta: float) -> void:
	sneaking = Input.is_physical_key_pressed(KEY_SHIFT)
	if hidden_in_cover and (Input.get_axis("vikram_left","vikram_right") != 0 or Input.is_action_just_pressed("vikram_jump")):
		set_hidden(false)
	action_left = maxf(0,action_left-delta)
	control_enabled = not hidden_in_cover and action_left <= 0
	var saved_speed := run_speed
	if sneaking:
		run_speed = 46.0
	super._physics_process(delta)
	run_speed = saved_speed
	if action_left > 0:
		sprite.play("push_start")

func _update_animation() -> void:
	sprite.flip_h = facing < 0
	sprite.modulate = Color(0.58,0.70,0.75,0.48) if hidden_in_cover else Color.WHITE
	var clip := "idle"
	if not is_on_floor():
		clip = "jump" if velocity.y < 0 else "fall"
	elif absf(velocity.x) > 8:
		clip = "run"
	sprite.speed_scale = 0.55 if sneaking and clip == "run" else 1.0
	sprite.play(clip)

func _start_attack(_index: int) -> void:
	pass

func _align_feet() -> void:
	sprite.position = Vector2.ZERO

func set_hidden(value: bool) -> void:
	hidden_in_cover = value
	velocity = Vector2.ZERO
	control_enabled = not value
	_update_animation()

func perform_interaction(direction: float) -> void:
	set_hidden(false)
	facing = direction
	action_left = 0.38
	velocity = Vector2.ZERO
	sprite.speed_scale = 1.0
	sprite.flip_h = facing < 0
	sprite.play("push_start")

func respawn() -> void:
	retry_requested.emit()

func _draw() -> void:
	draw_set_transform(Vector2(0,-1),0,Vector2(1,0.24))
	draw_circle(Vector2.ZERO,8,Color(0.02,0.02,0.04,0.25))
	draw_set_transform(Vector2.ZERO)
	super._draw()
