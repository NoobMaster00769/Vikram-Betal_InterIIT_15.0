extends CharacterBody2D

const GRAVITY := 720.0
const GROUND_MASK := 1
const SWORD_TARGET_LAYER := 4
const STAGGER := &"stagger"
const CombatBurst = preload("res://scripts/level/boss_combat_burst.gd")
const HealthBar = preload("res://scripts/level/combat_health_bar.gd")

@export var max_health: int = 3
@export var move_speed := 135.0
@export var move_animation: StringName = &"run"
@export var attack_animation: StringName = &"attack"
@export var attack_range := 22.0
@export var attack_contact_frame := 5
@export var attack_recovery := 0.45
@export var attack_damage := 1
@export var attack_speed := 1.5
@export var knockback_scale := 1.0
@export var stagger_duration := 0.20
@export var stagger_pose_frame := 1
@export var sword_hurt_region := Rect2i()
@export var artwork_offset := 0.0
@export var health_bar_height := 35.0
@export var health_bar_width := 28.0
@export var health_bar_accent := Color("#c49a60")
@export var show_full_health_bar := false

var health: int
var player: CharacterBody2D
var attack_ready_in := 0.0
var attack_armed := false
var free_on_death := false
var hit_flash: Tween
var meter := HealthBar.new()
var stagger_left := 0.0
var recoil_x := 0.0
var resume_animation: StringName = &"idle"
var resume_frame := 0
var resume_progress := 0.0
var resume_speed := 1.0
static var sprite_sheets: Dictionary = {}

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var spawn_position := position

func _ready() -> void:
	add_to_group(&"vikram_sword_targets")
	health = max_health if visible else 0
	meter.snap(float(health) / max_health)
	if not sprite.sprite_frames.has_animation(STAGGER):
		sprite.sprite_frames = sprite.sprite_frames.duplicate()
		sprite.sprite_frames.add_animation(STAGGER)
		sprite.sprite_frames.add_frame(STAGGER, sprite.sprite_frames.get_frame_texture(&"death", stagger_pose_frame))
	sprite.frame_changed.connect(_on_attack_frame)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play(&"idle")

func activate(target: CharacterBody2D, arrival: StringName = &"summoned", at: Vector2 = Vector2.INF) -> void:
	player = target
	health = max_health
	attack_armed = false
	attack_ready_in = 0.0
	stagger_left = 0.0
	recoil_x = 0.0
	sprite.rotation = 0.0
	sprite.speed_scale = 1.0
	if at.is_finite():
		global_position = at
	else:
		position = spawn_position
	velocity = Vector2.ZERO
	collision_layer = SWORD_TARGET_LAYER
	meter.snap(1.0)
	queue_redraw()
	show()
	_face(player.global_position.x - global_position.x)
	sprite.play(arrival, 3.2 if arrival == &"summoned" else 1.0)
	_spawn_burst(global_position + Vector2(0, -6), Color("#d6a7fa"), health_bar_width * 0.6)

func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if health <= 0 or amount <= 0:
		return
	health = maxi(0, health - amount)
	meter.set_fraction(float(health) / max_health)
	queue_redraw()
	if hit_flash != null:
		hit_flash.kill()
	sprite.self_modulate = Color(1.6, 1.25, 1.08)
	hit_flash = create_tween()
	hit_flash.tween_property(sprite, "self_modulate", Color.WHITE, 0.12)
	_start_stagger(knockback)
	if health == 0:
		attack_armed = false
		sprite.speed_scale = 1.0
		set_deferred("collision_layer", 0)
		sprite.play(&"death", 2.0)

func _start_stagger(knockback: Vector2) -> void:
	var impulse := knockback
	if impulse.is_zero_approx():
		var away := -1.0 if not sprite.flip_h else 1.0
		if is_instance_valid(player) and not is_equal_approx(global_position.x, player.global_position.x):
			away = signf(global_position.x - player.global_position.x)
		impulse = Vector2(away * 88.0, -46.0)
	recoil_x = impulse.x * knockback_scale
	velocity.y = impulse.y * knockback_scale
	stagger_left = stagger_duration
	sprite.rotation = signf(recoil_x) * 0.16
	if health <= 0 or sprite.animation == STAGGER:
		return
	attack_armed = false
	if _resume_after_hit(sprite.animation):
		resume_animation = sprite.animation
		resume_frame = sprite.frame
		resume_progress = sprite.frame_progress
		resume_speed = sprite.get_playing_speed()
	else:
		if sprite.animation != &"idle" and sprite.animation != move_animation:
			attack_ready_in = maxf(attack_ready_in, attack_recovery)
		resume_animation = &"idle"
		resume_frame = 0
		resume_progress = 0.0
		resume_speed = 1.0
	sprite.play(STAGGER)
	sprite.pause()

func _resume_after_hit(animation: StringName) -> bool:
	return animation == &"summoned"

func _on_stagger_finished() -> void:
	sprite.play(resume_animation, resume_speed)
	sprite.set_frame_and_progress(resume_frame, resume_progress)

func _update_hit_reaction(delta: float) -> bool:
	if stagger_left <= 0.0:
		return false
	_move_on_ground(recoil_x, delta)
	recoil_x = move_toward(recoil_x, 0.0, 680.0 * knockback_scale * delta)
	stagger_left = maxf(0.0, stagger_left - delta)
	sprite.rotation = signf(recoil_x) * 0.16 * stagger_left / stagger_duration
	if stagger_left == 0.0 and health > 0:
		_on_stagger_finished()
	return true

func blade_touches_sprite(pixels: PackedVector2Array) -> bool:
	if health <= 0 or not is_visible_in_tree() or not get_collision_layer_value(3) or pixels.is_empty():
		return false
	if global_position.distance_squared_to(pixels[0]) > 150.0 * 150.0:
		return false
	var texture: AtlasTexture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) as AtlasTexture
	if texture == null:
		return false
	var region := Rect2i(texture.region)
	var bounds := Rect2i(Vector2i.ZERO, region.size)
	if sword_hurt_region.has_area():
		bounds = bounds.intersection(sword_hurt_region)
	if not sprite_sheets.has(texture.atlas):
		sprite_sheets[texture.atlas] = texture.atlas.get_image()
	var sheet: Image = sprite_sheets[texture.atlas]
	var inverse := sprite.global_transform.affine_inverse()
	var mirror := Vector2(-1.0 if sprite.flip_h else 1.0, 1.0)
	# Project a one-pixel sword cell into the enemy's frame, including sprite scale and recoil tilt.
	var half_x := inverse.basis_xform(Vector2(0.5, 0.0)) * mirror
	var half_y := inverse.basis_xform(Vector2(0.0, 0.5)) * mirror
	var extent := half_x.abs() + half_y.abs()
	var side_x := half_y.orthogonal()
	var side_y := half_x.orthogonal()
	var limit_x := absf(half_x.dot(side_x)) + 0.5 * (absf(side_x.x) + absf(side_x.y))
	var limit_y := absf(half_y.dot(side_y)) + 0.5 * (absf(side_y.x) + absf(side_y.y))
	for world_pixel in pixels:
		var center := (inverse * world_pixel - sprite.offset) * mirror + Vector2(region.size) * 0.5
		var first := Vector2i((center - extent).floor())
		var last := Vector2i((center + extent).ceil())
		var candidates := bounds.intersection(Rect2i(first, last - first))
		for y in range(candidates.position.y, candidates.end.y):
			for x in range(candidates.position.x, candidates.end.x):
				var pixel := Vector2i(x, y)
				if sheet.get_pixelv(region.position + pixel).a < 0.5:
					continue
				var gap := Vector2(pixel) + Vector2(0.5, 0.5) - center
				if absf(gap.dot(side_x)) < limit_x and absf(gap.dot(side_y)) < limit_y:
					return true
	return false

func _physics_process(delta: float) -> void:
	if _update_hit_reaction(delta):
		return
	if health <= 0 or not is_instance_valid(player):
		return

	var to_player := player.global_position - global_position
	if sprite.animation == attack_animation or sprite.animation == &"summoned":
		_move_on_ground(0.0, delta)
		return

	attack_ready_in = maxf(0.0, attack_ready_in - delta)
	_face(to_player.x)
	if _in_attack_range(to_player):
		_move_on_ground(0.0, delta)
		if attack_ready_in <= 0.0:
			_start_attack(to_player.x)
		return

	# Slow the last step so a pursuit never needs to run through Vikram.
	var distance_to_cover := maxf(0.0, absf(to_player.x) - attack_range + 2.0)
	var speed_x := signf(to_player.x) * minf(move_speed, distance_to_cover / delta)
	_move_on_ground(speed_x, delta)
	if absf(get_real_velocity().x) > 1.0:
		sprite.play(move_animation, 2.0)
	else:
		sprite.play(&"idle")

func _start_attack(direction: float) -> void:
	_face(direction)
	attack_armed = true
	sprite.play(attack_animation, attack_speed)

func _on_attack_frame() -> void:
	if stagger_left > 0.0 or not attack_armed or sprite.animation != attack_animation or sprite.frame < attack_contact_frame:
		return
	attack_armed = false
	if not is_instance_valid(player) or not player.control_enabled:
		return
	var to_player := player.global_position - global_position
	var direction := -1.0 if sprite.flip_h else 1.0
	if to_player.x * direction >= 0.0 and _in_attack_range(to_player, 5.0):
		player.take_damage(attack_damage, Vector2(direction * 125.0, -85.0))

func _on_animation_finished() -> void:
	if sprite.animation == &"death":
		if free_on_death:
			queue_free()
		else:
			hide()
		return
	attack_armed = false
	if sprite.animation == attack_animation:
		attack_ready_in = attack_recovery
	sprite.play(&"idle")

func _in_attack_range(to_player: Vector2, extra_reach: float = 0.0) -> bool:
	return absf(to_player.x) <= attack_range + extra_reach and absf(to_player.y) <= 22.0

func _move_on_ground(speed_x: float, delta: float) -> void:
	# Look ahead for ground so retreating and pursuing enemies stay out of pits.
	if is_on_floor() and not is_zero_approx(speed_x):
		var ahead := global_position + Vector2(signf(speed_x) * 8.0, 0.0)
		var ground := PhysicsRayQueryParameters2D.create(ahead - Vector2(0, 8), ahead + Vector2(0, 24), GROUND_MASK)
		if get_world_2d().direct_space_state.intersect_ray(ground).is_empty():
			speed_x = 0.0
	velocity.x = speed_x
	velocity.y += GRAVITY * delta
	move_and_slide()

func _face(direction: float) -> void:
	if not is_zero_approx(direction):
		sprite.flip_h = direction < 0.0
		sprite.position.x = -artwork_offset if sprite.flip_h else artwork_offset

func _process(delta: float) -> void:
	if meter.advance(delta):
		queue_redraw()

func _draw() -> void:
	if meter.trail_fraction <= 0.0 or (health == max_health and not show_full_health_bar):
		return
	var height := 4.0 if show_full_health_bar else 2.5
	var bar := Rect2(-health_bar_width * 0.5, -health_bar_height, health_bar_width, height)
	HealthBar.draw_meter(self, bar, meter.fill_fraction, meter.trail_fraction, health_bar_accent, Color("#c58474"))

func _spawn_burst(at: Vector2, tint: Color, radius: float, ground_impact := false) -> void:
	var burst := CombatBurst.new()
	burst.tint = tint
	burst.radius = radius
	burst.ground_impact = ground_impact
	get_parent().add_child(burst)
	burst.global_position = at
