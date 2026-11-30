extends "res://scripts/level/final_boss_enemy.gd"

const CHARGE := &"charge"
const VANISH := &"vanish"
const VANISH_ATTACK := &"vanish attack"
const SPIT := &"spit attack"
const SPIT_RANGE := 95.0
const SPIT_DAMAGE := 2
const SPIT_RED := Color("#ff4949")
const VANISH_THRESHOLDS := [60, 30]
const VANISH_DAMAGE := 3
const VANISH_RADIUS := 26.0
const VANISH_COLOR := Color("#d9a0f5")

var spit_hit := false
var spit_next := false
var spit_spans: Array[PackedVector3Array] = []
var spit_hitbox := RectangleShape2D.new()
var vanish_count := 0
var vanish_locked := false
var vanish_contact := false
var vanish_target: Vector2

func _ready() -> void:
	super._ready()
	_build_spit_mask()

func _resume_after_hit(animation: StringName) -> bool:
	return animation in [CHARGE, VANISH, VANISH_ATTACK] or super._resume_after_hit(animation)

func _physics_process(delta: float) -> void:
	if _update_hit_reaction(delta):
		return
	if health <= 0 or not is_instance_valid(player):
		return
	queue_redraw()
	var to_player := player.global_position - global_position
	match sprite.animation:
		CHARGE, attack_animation:
			_move_on_ground(0.0, delta)
		SPIT:
			_move_on_ground(0.0, delta)
			_check_spit_contact()
		VANISH:
			if not vanish_locked:
				_lock_vanish_target()
			_move_on_ground(0.0, delta)
		VANISH_ATTACK:
			_move_on_ground(0.0, delta)
			if not vanish_contact and sprite.frame >= 1:
				vanish_contact = true
				_vanish_impact()
		_:
			_choose_attack(to_player, delta)

func _choose_attack(to_player: Vector2, delta: float) -> void:
	_face(to_player.x)
	attack_ready_in = maxf(0.0, attack_ready_in - delta)
	if attack_ready_in > 0.0:
		_move_on_ground(0.0, delta)
		return
	if vanish_count < VANISH_THRESHOLDS.size() and health * 100 <= max_health * VANISH_THRESHOLDS[vanish_count]:
		vanish_count += 1
		_spawn_burst(global_position + Vector2(0, -22), VANISH_COLOR, 23.0)
		sprite.play(CHARGE, 4.0)
		_move_on_ground(0.0, delta)
	elif not spit_next and _in_attack_range(to_player):
		_start_attack(to_player.x)
		_move_on_ground(0.0, delta)
	elif spit_next and to_player.length_squared() <= SPIT_RANGE * SPIT_RANGE:
		spit_hit = false
		sprite.play(SPIT, 2.8)
		_move_on_ground(0.0, delta)
	else:
		_move_on_ground(signf(to_player.x) * move_speed, delta)
		sprite.play(move_animation if absf(get_real_velocity().x) > 1.0 else &"idle", 2.0)

func _build_spit_mask() -> void:
	var first: AtlasTexture = sprite.sprite_frames.get_frame_texture(SPIT, 0)
	var sheet := first.atlas.get_image()
	for frame in range(sprite.sprite_frames.get_frame_count(SPIT)):
		var texture: AtlasTexture = sprite.sprite_frames.get_frame_texture(SPIT, frame)
		var region := Rect2i(texture.region)
		var pixels := PackedVector3Array()
		# The glob leaves the mouth in frames 3–8. Crop out the creature's red markings and floor streaks.
		if frame >= 3 and frame <= 8:
			for y in range(64, 76):
				var start := -1
				for x in range(120, region.size.x + 1):
					var red := x < region.size.x and sheet.get_pixelv(region.position + Vector2i(x, y)).is_equal_approx(SPIT_RED)
					if red and start < 0:
						start = x
					elif not red and start >= 0:
						var width := x - start
						var center := Vector2(start + width * 0.5, y + 0.5) - Vector2(region.size) * 0.5
						pixels.append(Vector3(center.x, center.y, width))
						start = -1
		spit_spans.append(pixels)

func _check_spit_contact() -> void:
	if spit_hit or not player.control_enabled or player.invulnerability > 0.0:
		return
	var pixels := spit_spans[sprite.frame]
	if pixels.is_empty():
		return
	var direction := -1.0 if sprite.flip_h else 1.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.collision_mask = player.collision_layer
	query.shape = spit_hitbox
	var space := get_world_2d().direct_space_state
	for span in pixels:
		spit_hitbox.size = Vector2(span.z, 1.0)
		var center := Vector2(direction * span.x, span.y) + sprite.offset
		query.transform = sprite.global_transform * Transform2D(0.0, center)
		for collision in space.intersect_shape(query, 4):
			if collision.collider == player:
				spit_hit = true
				player.take_damage(SPIT_DAMAGE, Vector2(direction * 90.0, -65.0))
				return

func _lock_vanish_target() -> void:
	var mark := player.global_position
	var floor_ray := PhysicsRayQueryParameters2D.create(mark - Vector2(0, 14), mark + Vector2(0, 68), GROUND_MASK)
	var ground := get_world_2d().direct_space_state.intersect_ray(floor_ray)
	vanish_target = ground.position if not ground.is_empty() and ground.normal.y < -0.5 else global_position
	vanish_locked = true

func _vanish_impact() -> void:
	_spawn_burst(vanish_target, VANISH_COLOR, VANISH_RADIUS, true)
	player.impact.emit(3.8)
	var difference := player.global_position - vanish_target
	if player.control_enabled and absf(difference.x) <= VANISH_RADIUS and absf(difference.y) <= 20.0:
		var direction := -1.0 if difference.x < 0.0 else 1.0
		player.take_damage(VANISH_DAMAGE, Vector2(direction * 145.0, -105.0))

func _on_animation_finished() -> void:
	match sprite.animation:
		CHARGE:
			collision_layer = 0
			vanish_locked = false
			sprite.play(VANISH, 5.0)
		VANISH:
			if vanish_locked:
				global_position = vanish_target
			collision_layer = SWORD_TARGET_LAYER
			velocity = Vector2.ZERO
			_face(player.global_position.x - global_position.x)
			vanish_contact = false
			sprite.play(VANISH_ATTACK, 4.5)
		SPIT:
			spit_next = false
			attack_ready_in = attack_recovery
			sprite.play(&"idle")
		VANISH_ATTACK:
			attack_ready_in = attack_recovery
			sprite.play(&"idle")
		_:
			if sprite.animation == attack_animation:
				spit_next = true
			super._on_animation_finished()

func _draw() -> void:
	super._draw()
	if health <= 0:
		return
	if vanish_locked and (sprite.animation == VANISH or (sprite.animation == VANISH_ATTACK and not vanish_contact)):
		var at := to_local(vanish_target)
		var windup := float(sprite.frame) / 9.0 if sprite.animation == VANISH else 1.0
		draw_set_transform(at, 0.0, Vector2(1.0, 0.23))
		draw_circle(Vector2.ZERO, VANISH_RADIUS, Color("#923bc850"))
		draw_arc(Vector2.ZERO, VANISH_RADIUS, 0.0, TAU, 32, VANISH_COLOR, 2.0)
		draw_arc(Vector2.ZERO, lerpf(VANISH_RADIUS, 5.0, windup), 0.0, TAU, 28, Color("#fff3ff"), 1.5)
		draw_set_transform(Vector2.ZERO)
