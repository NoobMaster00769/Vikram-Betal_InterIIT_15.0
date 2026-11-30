extends Node2D
## Local feedback only: movement speed, jump physics and terrain stay unchanged.
var player: CharacterBody2D
var camera: Camera2D
var shake: float = 0.0
var shake_clock: float = 0.0
var hoof_timer: float = 0.0
var pose_tween: Tween

func _ready() -> void:
	z_index = 9
	player = get_parent().player
	camera = get_parent().camera
	player.jumped.connect(_on_jump)
	player.landed.connect(_on_land)
	player.died.connect(_on_death)
	player.fell.connect(clear_feedback)

func reduced_motion() -> bool:
	var preferences := get_node_or_null("/root/Preferences")
	return preferences != null and bool(preferences.values.get("reduced_motion", false))

func _process(delta: float) -> void:
	shake_clock += delta
	shake = move_toward(shake, 0.0, delta * 11.0)
	camera.offset = Vector2.ZERO if reduced_motion() else (Vector2(sin(shake_clock * 83.0), cos(shake_clock * 69.0)) * shake).round()

func _physics_process(delta: float) -> void:
	hoof_timer = maxf(0.0, hoof_timer - delta)
	if player.dying or not player.is_on_floor() or absf(player.velocity.x) < 35.0:
		return
	if hoof_timer <= 0.0:
		hoof_timer = 0.14
		var direction := signf(player.velocity.x)
		emit_dust(player.position + Vector2(-direction * 13, -2), 3, 16.0, Vector2(-direction, -0.5))

func add_shake(strength: float) -> void:
	if not reduced_motion():
		shake = minf(3.0, maxf(shake, strength))

func _pose(scale_value: Vector2) -> void:
	if reduced_motion():
		return
	if pose_tween != null:
		pose_tween.kill()
	player.sprite.scale = scale_value
	pose_tween = create_tween()
	pose_tween.tween_property(player.sprite, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_jump() -> void:
	emit_dust(player.position + Vector2(0, -2), 7, 26.0)
	add_shake(0.8)
	_pose(Vector2(0.98, 1.03))

func _on_land(impact_speed: float) -> void:
	if impact_speed < 100.0 or player.dying:
		return
	emit_dust(player.position + Vector2(0, -2), 10, minf(48.0, impact_speed * 0.12))
	add_shake(clampf(impact_speed / 280.0, 0.6, 1.8))
	_pose(Vector2(1.04, 0.96))

func _on_death() -> void:
	add_shake(3.0)
	emit_dust(player.position + Vector2(0, -5), 14, 48.0)

func emit_dust(at: Vector2, amount: int, speed: float, direction: Vector2 = Vector2.UP) -> void:
	if get_child_count() >= 20:
		return
	var dust := CPUParticles2D.new()
	dust.position = at
	dust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dust.amount = amount
	dust.lifetime = 0.36
	dust.one_shot = true
	dust.explosiveness = 1.0
	dust.direction = direction
	dust.spread = 65.0
	dust.initial_velocity_min = speed * 0.4
	dust.initial_velocity_max = speed
	dust.gravity = Vector2(0, 80)
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.0
	var fade := Gradient.new()
	fade.set_color(0, Color(0.82, 0.64, 0.39, 0.7))
	fade.set_color(1, Color(0.82, 0.64, 0.39, 0.0))
	dust.color_ramp = fade
	add_child(dust)
	dust.emitting = true
	dust.finished.connect(dust.queue_free)

func clear_feedback() -> void:
	shake = 0.0
	camera.offset = Vector2.ZERO
	hoof_timer = 0.0
	if pose_tween != null:
		pose_tween.kill()
	player.sprite.scale = Vector2.ONE
	for dust in get_children():
		dust.queue_free()
