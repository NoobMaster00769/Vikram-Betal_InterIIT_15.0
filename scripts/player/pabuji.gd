extends CharacterBody2D
## Mounted movement uses the existing project keyboard/controller actions.
signal fell
signal died
signal jumped
signal landed(impact_speed: float)

@export var run_speed: float = 145.0
@export var jump_speed: float = 300.0
@export var gravity: float = 1100.0
var control_enabled: bool = true
var spawn_point: Vector2
var coyote_time: float = 0.0
var jump_buffer: float = 0.0
var fall_limit: float = 700.0
var jump_count: int = 0
var dying: bool = false
@onready var sprite: AnimatedSprite2D = $Animation

func _ready() -> void:
	spawn_point = global_position
	add_to_group("player")
	sprite.play("idle")

func _physics_process(delta: float) -> void:
	if dying:
		return
	var was_grounded := is_on_floor()
	coyote_time = 0.1 if is_on_floor() else maxf(0.0, coyote_time - delta)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if control_enabled and Input.is_action_just_pressed("vikram_jump"):
		jump_buffer = 0.12
	var direction := Input.get_axis("vikram_left", "vikram_right") if control_enabled else 0.0
	velocity.x = move_toward(velocity.x, direction * run_speed, 1000.0 * delta)
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		# Climbing changes vertical velocity. Clear it before the next step
		# so the crest cannot launch the horse into an unintended jump.
		velocity.y = 0.0
	if jump_buffer > 0.0 and coyote_time > 0.0 and control_enabled:
		velocity.y = -jump_speed
		jump_buffer = 0.0
		coyote_time = 0.0
		jump_count += 1
		jumped.emit()
	if Input.is_action_just_released("vikram_jump") and velocity.y < -125.0:
		velocity.y = -125.0
	var fall_speed := velocity.y
	move_and_slide()
	if _touching_spikes():
		die.call_deferred()
	if not was_grounded and is_on_floor():
		landed.emit(maxf(0.0, fall_speed))
	if absf(velocity.x) > 1.0:
		sprite.flip_h = velocity.x < 0.0
	if not is_on_floor():
		# The stock pack has no mounted jump: hold its rearing pose in air.
		sprite.play("raise")
		sprite.set_frame_and_progress(4, 0.0)
		sprite.pause()
	else:
		sprite.play("run" if absf(velocity.x) > 5.0 else "idle")
	# Pivot around the hooves so the horizontal stock sprite follows the
	# ground instead of leaving its hind legs suspended above a slope.
	var ground_angle := get_floor_normal().angle() + PI * 0.5 if is_on_floor() else 0.0
	sprite.rotation = lerp_angle(sprite.rotation, ground_angle, minf(1.0, delta * 18.0))
	sprite.position = Vector2(0, -32 * sprite.scale.y).rotated(sprite.rotation)
	if global_position.y > fall_limit:
		die()

func _touching_spikes() -> bool:
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		var ground := contact.get_collider() as TileMapLayer
		if ground == null or ground.tile_set.get_custom_data_layer_by_name("lethal") < 0:
			continue
		# Physics bodies can contain a merged quadrant of tiles. Resolve the
		# actual contact point rather than the body's quadrant origin.
		var cell := ground.local_to_map(ground.to_local(contact.get_position() - contact.get_normal() * 0.5))
		var tile := ground.get_cell_tile_data(cell)
		if tile != null and bool(tile.get_custom_data("lethal")):
			return true
	return false

func respawn() -> void:
	global_position = spawn_point
	velocity = Vector2.ZERO
	coyote_time = 0.0
	jump_buffer = 0.0
	sprite.rotation = 0.0
	sprite.position = Vector2(0, -32)
	fell.emit()

func die() -> void:
	if dying or not control_enabled:
		return
	dying = true
	control_enabled = false
	velocity = Vector2.ZERO
	sprite.pause()
	died.emit()
	if get_parent().has_method("recover_player"):
		await get_parent().recover_player(self)
	else:
		await get_tree().create_timer(0.35).timeout
		respawn()
	sprite.modulate = Color.WHITE
	sprite.play("idle")
	dying = false
	control_enabled = true
