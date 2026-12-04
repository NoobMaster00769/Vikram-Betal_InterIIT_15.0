extends CharacterBody2D
## Mounted movement uses the existing project keyboard/controller actions.
signal fell
signal died
signal jumped
signal landed(impact_speed: float)
signal health_changed(current: int, maximum: int)
signal dismounted
const GROUND = preload("res://scripts/level/desert_grounding.gd")
const FRAMES = preload("res://scripts/level/desert_animation_frames.gd")
const HORSE_WALK_SOUNDS := [
	preload("res://assets/audio/movement/step_horse_1.wav"),
	preload("res://assets/audio/movement/step_horse_2.wav")
]
const QUICKSAND_STOP_DISTANCE := 32.0
const QUICKSAND_RESCUE_DELAY := 3.5
const REMOUNT_RESCUE_DELAY := 5.0
const MOUNTED_JUMP_BODY := Rect2(-14, -57, 28, 29)
const FOOT_UPPER_BODY := Rect2(-7, -47, 14, 21)
const SPEAR_CONTACT_FIRST := 4
const SPEAR_CONTACT_LAST := 5
const SPEAR_TARGET_MARGIN := 12.0
const SPEAR_STANDING_DAMAGE := 34
const SPEAR_MAX_MOMENTUM_MULTIPLIER := 1.5
const SPEAR_GALLOP_DAMAGE := roundi(SPEAR_STANDING_DAMAGE * SPEAR_MAX_MOMENTUM_MULTIPLIER)
const MAX_CHAINED_ATTACKS := 3
const ATTACK_CHAIN_GRACE := 0.25
const FOOT_ATTACK_RECOVERY := 0.5
const MOUNTED_ATTACK_RECOVERY := 1.55
const SPEAR_TRANSITION_TIME := 0.42
const SPEAR_STANCE_GRACE := 0.32
const SPEAR_IDLE_BLEND_TIME := 0.24
const LEDGE_BACKSTEP_DURATION := 0.45
const LEDGE_BACKSTEP_SPEED := 70.0
@export var max_health: int = 100
@export var foot_speed: float = 90.0
var horse_stop_left: float = 0.0
var turn_target: float = 1.0
@export var water_speed_multiplier: float = 0.48
var health: int = 100
var mounted: bool = true
var dismount_left: float = 0.0
var mount_left: float = 0.0
var horse_trapped: bool = false
var parked_horse_feet: Vector2
@export var mount_distance: float = 42.0
var trapped_horse: AnimatedSprite2D
var trapped_surface_y: float = 0.0
var water_zones: Array[Area2D] = []
var mounted_frames: SpriteFrames
var foot_frames: SpriteFrames
var facing: float = 1.0
var attack_left: float = 0.0
var attack_hit: bool = false
var attack_index: int = 0
var invulnerability: float = 0.0
var hurt_left: float = 0.0
var knockback_x: float = 0.0
var hit_pause: float = 0.0
var attack_buffer: float = 0.0
var attack_elapsed: float = 0.0
var _consecutive_attacks := 0
var _attack_chain_left := 0.0
var _attack_recovery_left := 0.0
var hit_material: ShaderMaterial
var _quicksand_bank_direction := 0.0
var _quicksand_rescue_left := 0.0
var _mounted_jump_shape := RectangleShape2D.new()
var _foot_upper_shape := RectangleShape2D.new()
var _spear_thrust_started := false
var _spear_input_left := 0.0
var _spear_stance := 0.0
var _spear_follow_up := false
var _ledge_release_left := 0.0
var _ledge_release_direction := 0.0
var _horse_step_players: Array[AudioStreamPlayer] = []
var _horse_step_index := 0
var _jump_sound := preload("res://scripts/player/jump_sound.gd").new()
var _quicksand_neigh := AudioStreamPlayer.new()
var _neigh_cooldown := 0.0
var _quicksand_rearing := false
const JUMP_NEIGH_COOLDOWN := 3.0
var _jump_neigh := AudioStreamPlayer.new()
var _jump_neigh_cooldown := 0.0

@export var run_speed: float = 145.0
@export var jump_speed: float = 300.0
@export var gravity: float = 1100.0
var control_enabled: bool = true
var spawn_point: Vector2
var coyote_time: float = 0.0
var jump_buffer: float = 0.0
var _running_foot_jump := false
var _foot_grade: StringName = &""
var _foot_ground_offset := 0.0
var _foot_contact := Vector2.ZERO
var _foot_contact_grade := 0.0
var _has_foot_contact := false
var fall_limit: float = 700.0
var jump_count: int = 0
var dying: bool = false
@onready var sprite: AnimatedSprite2D = $Animation
@onready var _spear_art: Node2D = $Animation/SpearArt
@onready var _upper_body: CollisionShape2D = $UpperBodyCollision
@onready var _mounted_upper_shape: Shape2D = _upper_body.shape
@onready var _mounted_upper_center: Vector2 = _upper_body.position

func _ready() -> void:
	collision_mask |= 20
	GROUND.configure(self)
	_mounted_jump_shape.size = MOUNTED_JUMP_BODY.size
	_foot_upper_shape.size = FOOT_UPPER_BODY.size
	hit_material = ShaderMaterial.new()
	hit_material.shader = preload("res://shaders/desert_hit_flash.gdshader")
	sprite.material = hit_material
	spawn_point = global_position
	add_to_group("player")
	mounted_frames = FRAMES.pabuji_mounted()
	foot_frames = FRAMES.on_foot()
	sprite.sprite_frames = mounted_frames
	_spear_art.bind(sprite, mounted_frames)
	health = max_health
	sprite.play("idle")
	for index in HORSE_WALK_SOUNDS.size():
		var hoof_sound := AudioStreamPlayer.new()
		hoof_sound.name = "Hoofsteps%d" % (index + 1)
		hoof_sound.stream = HORSE_WALK_SOUNDS[index]
		hoof_sound.volume_db = -9.0
		add_child(hoof_sound)
		_horse_step_players.append(hoof_sound)
	sprite.frame_changed.connect(_on_movement_frame_changed)
	add_child(_jump_sound)
	jumped.connect(_jump_sound.play)
	_quicksand_neigh.stream = preload("res://assets/audio/movement/horse_quicksand_neigh.wav")
	_quicksand_neigh.volume_db = -10.0
	add_child(_quicksand_neigh)
	_jump_neigh.stream = preload("res://assets/audio/movement/horse_jump_neigh.wav")
	_jump_neigh.volume_db = -13.0
	add_child(_jump_neigh)
	jumped.connect(_play_jump_neigh)
	sprite.animation_finished.connect(_finish_quicksand_rear)
	var listener := AudioListener2D.new()
	add_child(listener)
	listener.make_current()

func _physics_process(delta: float) -> void:
	_jump_neigh_cooldown = maxf(0.0, _jump_neigh_cooldown - delta)
	_neigh_cooldown = maxf(0.0, _neigh_cooldown - delta)
	if dying:
		return
	if hit_pause > 0.0:
		hit_pause = maxf(0.0,hit_pause-delta)
		sprite.speed_scale = 0.0
		return
	sprite.speed_scale = 1.0
	_ledge_release_left = maxf(0.0, _ledge_release_left - delta)
	hurt_left = maxf(0.0,hurt_left-delta)
	attack_buffer = maxf(0.0,attack_buffer-delta)
	_spear_input_left = maxf(0.0, _spear_input_left - delta)
	if attack_left <= 0.0:
		_attack_recovery_left = maxf(0.0, _attack_recovery_left - delta)
		_attack_chain_left = maxf(0.0, _attack_chain_left - delta)
		if _attack_chain_left <= 0.0:
			_consecutive_attacks = 0
	hit_material.set_shader_parameter("flash",clampf((hurt_left-0.14)/0.08,0.0,0.85))
	invulnerability = maxf(0.0, invulnerability - delta)
	sprite.modulate = Color.WHITE
	if control_enabled and Input.is_action_just_pressed("vikram_interact"):
		if not get_parent().has_method("try_interact") or not get_parent().try_interact(self):
			toggle_mount()
	if _quicksand_rescue_left > 0.0 and (dismount_left <= 0.0 or not horse_trapped):
		_quicksand_rescue_left -= delta
		if _quicksand_rescue_left <= 0.0:
			die(true)
			return
	if mount_left > 0.0:
		mount_left = maxf(0.0, mount_left - delta)
		velocity = Vector2.ZERO
		if mount_left <= 0.0:
			_finish_mount()
		return
	if dismount_left > 0.0:
		_set_upper_body(_mounted_upper_shape, _mounted_upper_center)
		dismount_left = maxf(0.0, dismount_left - delta)
		velocity = Vector2.ZERO
		if horse_trapped:
			# Thick daldal supports the horse near its surface during dismount.
			global_position.y = trapped_surface_y + 10.0
		else:
			velocity.y = gravity * delta
			move_and_slide()
		if dismount_left <= 0.0:
			_finish_dismount()
		return
	if control_enabled and Input.is_action_just_pressed("vikram_attack"):
		start_attack()
	if attack_left <= 0.0 and attack_buffer > 0.0:
		start_attack(true)
	var foot_attack_active := not mounted and attack_left > 0.0
	if attack_left > 0.0:
		attack_elapsed += delta
		attack_left = maxf(0.0, attack_left - delta)
		if mounted:
			if sprite.frame >= SPEAR_CONTACT_FIRST and sprite.frame <= SPEAR_CONTACT_LAST:
				if not _spear_thrust_started:
					_spear_thrust_started = true
					var tip: Vector2 = _spear_art.tip_world(facing)
					get_parent().juice.spear_thrust(tip, sprite, facing)
				if not attack_hit:
					attack_hit = _strike()
		elif not attack_hit and sprite.frame >= 2:
			attack_hit = true
			var trail := &"sword_follow_up" if attack_index % 2 == 0 else &"sword_first"
			get_parent().juice.sword_swing(global_position, sprite, facing, trail)
			_strike()
	var supported := not mounted or GROUND.has_support(self)
	if mounted and is_on_floor() and not supported and velocity.y >= 0.0 and hurt_left <= 0.0 and _ledge_release_left <= 0.0:
		_release_caught_ledge()
	var was_grounded := is_on_floor() and supported and _ledge_release_left <= 0.0
	# Rounded edge contacts must not cancel gravity or snap us back to a ledge.
	floor_stop_on_slope = true
	floor_snap_length = 14.0 if supported and _ledge_release_left <= 0.0 else 0.0
	coyote_time = 0.1 if was_grounded else maxf(0.0, coyote_time - delta)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if control_enabled and Input.is_action_just_pressed("vikram_jump"):
		jump_buffer = 0.12
	var direction := Input.get_axis("vikram_left", "vikram_right") if control_enabled else 0.0
	if _ledge_release_left > 0.0:
		direction = 0.0
		jump_buffer = 0.0
	if mounted and attack_left > 0.0 and direction * facing < 0.0:
		direction = 0.0
	if mounted and attack_left > 0.0:
		var desired_attack := _mounted_attack(absf(direction) < 0.01 and absf(velocity.x) < 12.0 and was_grounded)
		if sprite.animation != desired_attack:
			var current_frame := sprite.frame
			var current_progress := sprite.frame_progress
			sprite.play(desired_attack)
			sprite.set_frame_and_progress(current_frame,current_progress)
	var stopping := _update_horse_turn(direction,delta,was_grounded)
	var speed := run_speed if mounted else minf(foot_speed,run_speed * 0.8)
	if not water_zones.is_empty():
		speed *= water_speed_multiplier
	var movement_limit := speed
	var target_x := direction * speed
	# A lunge is a bounded target, never an impulse accumulated each frame.
	if mounted and attack_left > 0.0 and attack_elapsed < 0.10 and was_grounded and jump_buffer <= 0.0 and not stopping and sprite.animation != &"attack_idle":
		target_x = clampf(target_x + facing * 35.0,-movement_limit,movement_limit)
	if hurt_left > 0.0:
		velocity.x = knockback_x
		knockback_x = move_toward(knockback_x,0.0,400.0*delta)
		jump_buffer = 0.0
	elif _ledge_release_left > 0.0:
		var elapsed := LEDGE_BACKSTEP_DURATION - _ledge_release_left
		var ease := smoothstep(0.0, 0.12, elapsed) * smoothstep(0.0, 0.12, _ledge_release_left)
		velocity.x = _ledge_release_direction * LEDGE_BACKSTEP_SPEED * ease
	elif stopping:
		velocity.x = move_toward(velocity.x,0.0,700.0*delta)
		jump_buffer = 0.0
	elif foot_attack_active:
		velocity.x = 0.0
		jump_buffer = 0.0
	else:
		velocity.x = clampf(move_toward(velocity.x,target_x,1000.0*delta),-movement_limit,movement_limit)
	if not was_grounded or hurt_left > 0.0:
		velocity.y += gravity * delta
	else:
		# Climbing changes vertical velocity. Clear it before the next step
		# so the crest cannot launch the horse into an unintended jump.
		velocity.y = 0.0
	var jumped_this_frame := false
	if jump_buffer > 0.0 and coyote_time > 0.0 and control_enabled:
		jump_buffer = 0.0
		if not mounted or _has_mounted_jump_clearance():
			jumped_this_frame = true
			_running_foot_jump = not mounted and (absf(velocity.x) > 8.0 or absf(direction) > 0.1)
			velocity.y = -jump_speed
			coyote_time = 0.0
			jump_count += 1
			_input_devices.pulse("jump")
			jumped.emit()
	if Input.is_action_just_released("vikram_jump") and velocity.y < -125.0:
		velocity.y = -125.0
	if hurt_left <= 0.0 and _ledge_release_left <= 0.0 and not foot_attack_active:
		_keep_combat_space()
		velocity.x = clampf(velocity.x,-movement_limit,movement_limit)
	_check_quicksand_bank(direction, delta, was_grounded and not jumped_this_frame)
	_update_mounted_upper_body(jumped_this_frame or not was_grounded)
	var fall_speed := velocity.y
	move_and_slide()
	if was_grounded and not jumped_this_frame and hurt_left <= 0.0 and not is_on_floor():
		# A ramp can redirect horizontal travel upwards; it must not become a jump.
		velocity.y = maxf(0.0,velocity.y)
		apply_floor_snap()
	if _touching_spikes():
		die.call_deferred()
	var grounded := is_on_floor() and (not mounted or GROUND.has_support(self))
	if grounded:
		_running_foot_jump = false
	if not was_grounded and grounded:
		if fall_speed > 0.0:
			_jump_sound.play()
		_input_devices.pulse("land", clampf(fall_speed / 500.0, 0.25, 1.0))
		landed.emit(maxf(0.0, fall_speed))
	if absf(direction) > 0.01:
		if attack_left <= 0.0 and not stopping and hurt_left <= 0.0:
			facing = signf(direction)
	sprite.flip_h = facing < 0.0
	if not mounted:
		_update_foot_grade(grounded)
	if hurt_left > 0.0:
		sprite.play(&"recoil" if mounted else _foot_clip(&"idle"))
	elif attack_left <= 0.0 and not stopping:
		if _ledge_release_left > 0.0 and is_on_floor():
			# Keep facing the ledge and step away with a slow reversed gait.
			sprite.speed_scale = 0.55
			if _ledge_release_direction * facing < 0.0:
				sprite.play_backwards("run")
			else:
				sprite.play("run")
		elif _quicksand_bank_direction != 0.0:
			sprite.play(&"raise" if _quicksand_rearing else &"idle")
		elif not grounded:
			if mounted:
				sprite.play("raise")
				sprite.set_frame_and_progress(4 if _upper_body.shape == _mounted_jump_shape else 0, 0.0)
				sprite.pause()
			else:
				if _running_foot_jump:
					sprite.play(&"run_jump" if velocity.y < 0.0 else &"run_fall")
				else:
					sprite.play(&"jump" if velocity.y < 0.0 else &"fall")
		else:
			var running := absf(velocity.x) > 5.0
			var resume_gallop := mounted and running and sprite.animation == &"attack"
			if mounted:
				sprite.play(&"run" if running else &"idle")
			else:
				var walking := _foot_grade != &"" or not water_zones.is_empty()
				sprite.play(_foot_clip((&"walk" if walking else &"run") if running else &"idle"))
			if resume_gallop:
				sprite.set_frame_and_progress(2, 0.0)
	_update_spear_pose(delta)
	if mounted:
		GROUND.pose(self,sprite,true,-23.0,delta)
	else:
		_pose_foot(grounded, delta)
	if global_position.y > fall_limit:
		die(false, true)

func _update_foot_grade(grounded: bool) -> void:
	var incline := -get_floor_normal().x * facing if grounded else 0.0
	var threshold := 0.38 if _foot_grade == &"" else 0.28
	_foot_grade = &""
	if absf(incline) >= threshold:
		_foot_grade = &"_uphill" if incline > 0.0 else &"_downhill"

func _foot_clip(base: StringName) -> StringName:
	return StringName(String(base) + String(_foot_grade))

func _support_boot() -> Vector2i:
	for clip in FRAMES.SLOPE_CLIPS:
		if sprite.animation == _foot_clip(clip[0]):
			return FRAMES.SLOPE_SOLES[_foot_grade][clip[1] + sprite.frame]
	return Vector2i.ZERO

func _align_support_boot(sole: Vector2i) -> void:
	var boot_x := global_position.x + sole.x * facing
	var ground_y := _foot_contact.y + (boot_x - _foot_contact.x) * _foot_contact_grade
	_foot_ground_offset = clampf(ground_y - global_position.y - sole.y, -10.0, 13.0)
	sprite.position = Vector2(0, -23.0 + roundf(_foot_ground_offset))

func _pose_foot(grounded: bool, delta: float) -> void:
	sprite.rotation = 0.0
	if attack_left > 0.0 and hurt_left <= 0.0:
		var attack := _foot_clip(&"attack_down" if attack_index % 2 == 0 else &"attack")
		if sprite.animation != attack:
			var frame := sprite.frame
			var progress := sprite.frame_progress
			sprite.play(attack)
			sprite.set_frame_and_progress(frame, progress)
	_has_foot_contact = false
	if grounded and _foot_grade != &"":
		var sole := _support_boot()
		if sole != Vector2i.ZERO:
			var at := global_position + Vector2(sole.x * facing, 0)
			var query := PhysicsRayQueryParameters2D.create(at + Vector2.UP * 21, at + Vector2.DOWN * 21, 17)
			query.exclude = [get_rid()]
			var hit := get_world_2d().direct_space_state.intersect_ray(query)
			if not hit.is_empty() and hit.normal.dot(Vector2.UP) >= cos(floor_max_angle):
				_foot_contact = hit.position
				_foot_contact_grade = -hit.normal.x / hit.normal.y
				_has_foot_contact = true
				_align_support_boot(sole)
				return
	_foot_ground_offset = move_toward(_foot_ground_offset, 0.0, delta * 170.0) if grounded else 0.0
	sprite.position = Vector2(0, -23.0 + roundf(_foot_ground_offset))

func _update_spear_pose(delta: float) -> void:
	var recovering := mounted and attack_left <= 0.0 and _attack_recovery_left > 0.0
	var keep_stance := mounted and (attack_left > 0.0 or recovering or _spear_input_left > 0.0)
	_spear_stance = move_toward(_spear_stance, 1.0 if keep_stance else 0.0, delta / SPEAR_IDLE_BLEND_TIME)
	var lowered := 0.0
	if recovering:
		var elapsed := MOUNTED_ATTACK_RECOVERY - _attack_recovery_left
		lowered = smoothstep(0.0, SPEAR_TRANSITION_TIME, minf(elapsed, _attack_recovery_left))
	_spear_art.set_stance(_spear_stance, lowered, _spear_follow_up)

func _reset_spear_pose() -> void:
	_spear_input_left = 0.0
	_spear_stance = 0.0
	_spear_follow_up = false
	_spear_art.set_stance(0.0, 0.0, false)

func _on_movement_frame_changed() -> void:
	if not mounted and _has_foot_contact and _foot_grade != &"":
		var sole := _support_boot()
		if sole != Vector2i.ZERO:
			_align_support_boot(sole)
	if sprite.animation != &"run" or sprite.frame not in [1, 5]:
		return
	if not mounted or not is_on_floor() or absf(velocity.x) < 5.0 or hurt_left > 0.0:
		return
	var hoof_sound := _horse_step_players[_horse_step_index]
	_horse_step_index = (_horse_step_index + 1) % _horse_step_players.size()
	hoof_sound.play()

func _release_caught_ledge() -> void:
	# Clear the terrain we caught, even when facing into it after a short jump.
	var away := 0.0
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		if contact.get_normal().y < -0.2:
			var offset := global_position.x - contact.get_position().x
			# A checkpoint move may leave the previous frame's contacts cached.
			var height := contact.get_position().y - global_position.y
			if absf(offset) > 16.0 or height < -60.0 or height > 4.0:
				continue
			# Rounded bodies also touch real ramps off-center; those are safe footing.
			var surface_point := contact.get_position() + Vector2(-signf(offset) * 0.5, 0.0)
			var ray := PhysicsRayQueryParameters2D.create(surface_point + Vector2.UP * 4.0, surface_point + Vector2.DOWN * 4.0, 17)
			ray.exclude = [get_rid()]
			var surface := get_world_2d().direct_space_state.intersect_ray(ray)
			if not surface.is_empty() and absf(surface.normal.x) > 0.05 and surface.normal.dot(Vector2.UP) >= cos(floor_max_angle):
				continue
			away = -facing
			if absf(offset) > 0.1:
				away = signf(offset)
			elif absf(contact.get_normal().x) > 0.1:
				away = signf(contact.get_normal().x)
			break
	if is_zero_approx(away):
		return
	# Normal collision movement performs an eased backstep over several frames.
	_ledge_release_direction = away
	_ledge_release_left = LEDGE_BACKSTEP_DURATION
	coyote_time = 0.0
	jump_buffer = 0.0
	floor_snap_length = 0.0

func _update_mounted_upper_body(airborne: bool) -> void:
	if not mounted:
		return
	if airborne:
		if _upper_body.shape == _mounted_jump_shape:
			return
		var center := MOUNTED_JUMP_BODY.get_center()
		if _has_upper_body_clearance(_mounted_jump_shape, center, global_position):
			_set_upper_body(_mounted_jump_shape, center)
			return
	_set_upper_body(_mounted_upper_shape, _mounted_upper_center)

func _set_upper_body(shape: Shape2D, center: Vector2) -> void:
	if _upper_body.shape != shape:
		_upper_body.shape = shape
		_upper_body.position = center

func _has_mounted_jump_clearance() -> bool:
	var rise := jump_speed * jump_speed / (2.0 * gravity)
	return _has_upper_body_clearance(_mounted_jump_shape, MOUNTED_JUMP_BODY.get_center(), global_position, Vector2.UP * rise)

func _has_upper_body_clearance(shape: Shape2D, center: Vector2, feet: Vector2, motion := Vector2.ZERO) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, feet + center)
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var space := get_world_2d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		return false
	if motion.is_zero_approx():
		return true
	query.motion = motion
	return space.cast_motion(query)[0] >= 1.0

func _check_quicksand_bank(direction: float, delta: float, grounded: bool) -> void:
	var previous_bank_direction := _quicksand_bank_direction
	_quicksand_bank_direction = 0.0
	if not mounted or not control_enabled or not grounded or hurt_left > 0.0 or not water_zones.is_empty():
		return
	var travel := velocity.x * delta
	if previous_bank_direction != 0.0 and direction * previous_bank_direction >= 0.0:
		# Stay at the bank with the reins released, leaving time to dismount.
		travel = previous_bank_direction * run_speed * delta
	if is_zero_approx(travel):
		return
	for pool in get_tree().get_nodes_in_group(&"desert_quicksand"):
		if pool.blocks_bank_approach(global_position, travel, QUICKSAND_STOP_DISTANCE):
			velocity.x = 0.0
			if direction * travel >= 0.0:
				_quicksand_bank_direction = signf(travel)
				if previous_bank_direction == 0.0:
					_warn_quicksand()
			return

func _warn_quicksand() -> void:
	if _neigh_cooldown > 0.0:
		return
	_neigh_cooldown = 5.0
	_jump_neigh.stop()
	_quicksand_rearing = true
	sprite.speed_scale = 1.0
	sprite.stop()
	sprite.play(&"raise")
	sprite.set_frame_and_progress(0, 0.0)
	_quicksand_neigh.play()

func _play_jump_neigh() -> void:
	if not mounted or _jump_neigh_cooldown > 0.0 or _quicksand_neigh.playing:
		return
	_jump_neigh_cooldown = JUMP_NEIGH_COOLDOWN
	_jump_neigh.play()

func _finish_quicksand_rear() -> void:
	if sprite.animation == &"raise" and _quicksand_rearing:
		_quicksand_rearing = false
		if _quicksand_bank_direction != 0.0:
			sprite.play(&"idle")

func _touching_spikes() -> bool:
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		var collider := contact.get_collider() as Node
		if collider != null and collider.is_in_group(&"desert_spikes"):
			return true
		var ground := collider as TileMapLayer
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
	_jump_sound.stop()
	_jump_neigh.stop()
	_jump_neigh_cooldown = 0.0
	_quicksand_rearing = false
	_neigh_cooldown = 0.0
	_quicksand_neigh.stop()
	_input_devices.pulse("mount")
	mounted = true
	_ledge_release_left = 0.0
	_ledge_release_direction = 0.0
	_set_upper_body(_mounted_upper_shape, _mounted_upper_center)
	_quicksand_bank_direction = 0.0
	_quicksand_rescue_left = 0.0
	horse_stop_left = 0.0
	hurt_left = 0.0
	knockback_x = 0.0
	hit_pause = 0.0
	attack_buffer = 0.0
	_consecutive_attacks = 0
	_attack_chain_left = 0.0
	_attack_recovery_left = 0.0
	_reset_spear_pose()
	sprite.speed_scale = 1.0
	hit_material.set_shader_parameter("flash",0.0)
	dismount_left = 0.0
	mount_left = 0.0
	horse_trapped = false
	attack_left = 0.0
	health = max_health
	invulnerability = 1.0
	water_zones.clear()
	if is_instance_valid(trapped_horse):
		trapped_horse.queue_free()
	trapped_horse = null
	sprite.sprite_frames = mounted_frames
	sprite.rotation = 0.0
	sprite.offset = Vector2.ZERO
	health_changed.emit(health, max_health)
	if get_parent().has_method("reset_bandits"):
		get_parent().reset_bandits()
	global_position = spawn_point
	velocity = Vector2.ZERO
	coyote_time = 0.0
	jump_buffer = 0.0
	sprite.rotation = 0.0
	sprite.position = Vector2(0, -32)
	fell.emit()

func die(quicksand_failure: bool = false, fell_off_trail: bool = false) -> void:
	if dying or not control_enabled or FailureController.owns_gameplay() or (FailureController.enabled and get_tree().paused):
		return
	dying = true
	_input_devices.pulse("death")
	_quicksand_rescue_left = 0.0
	control_enabled = false
	velocity = Vector2.ZERO
	hit_pause = 0.0
	hurt_left = 0.0
	attack_left = 0.0
	attack_buffer = 0.0
	sprite.speed_scale = 1.0
	hit_material.set_shader_parameter("flash",0.0)
	if quicksand_failure:
		sprite.play(&"idle")
	else:
		if not mounted:
			sprite.rotation = 0.0
			sprite.position = Vector2(0,-31)
		sprite.play(&"death")
		died.emit()
	if get_parent().has_method("recover_player"):
		var recovered: bool = await get_parent().recover_player(self, quicksand_failure, fell_off_trail)
		if not recovered or not dying:
			return
	else:
		await get_tree().create_timer(0.35).timeout
		respawn()
	finish_death_recovery()

func finish_death_recovery() -> void:
	sprite.modulate = Color.WHITE
	sprite.play("idle")
	dying = false
	control_enabled = true

func enter_water(zone: Area2D) -> void:
	if dying:
		return
	if not water_zones.has(zone):
		water_zones.append(zone)
	if mounted and dismount_left <= 0.0:
		_warn_quicksand()
		if zone.mounted_fall_fails_rescue:
			_quicksand_rescue_left = QUICKSAND_RESCUE_DELAY
		trapped_surface_y = zone.global_position.y + 2.0
		_begin_dismount(true)

func can_dismount_at_quicksand() -> bool:
	return mounted and _quicksand_bank_direction != 0.0 and _can_toggle_mount()

func _can_toggle_mount() -> bool:
	return not dying and control_enabled and dismount_left <= 0.0 and mount_left <= 0.0 and horse_stop_left <= 0.0 and hurt_left <= 0.0 and attack_left <= 0.0 and is_on_floor() and (not mounted or (GROUND.has_support(self) and _ledge_release_left <= 0.0))

func can_mount() -> bool:
	if mounted or not _can_toggle_mount() or not is_instance_valid(trapped_horse) or horse_trapped or not water_zones.is_empty():
		return false
	var horse_feet := parked_horse_feet
	if global_position.distance_to(horse_feet) > mount_distance or absf(global_position.y - horse_feet.y) > 18.0:
		return false
	var ray := PhysicsRayQueryParameters2D.create(global_position + Vector2(0,-20), horse_feet + Vector2(0,-20), 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty() and _has_upper_body_clearance(_mounted_upper_shape, _mounted_upper_center, horse_feet)

func toggle_mount() -> void:
	if not _can_toggle_mount():
		return
	if mounted:
		var level := get_parent()
		if level.has_method("has_living_mounted_bandits") and level.has_living_mounted_bandits():
			_quicksand_rescue_left = REMOUNT_RESCUE_DELAY
		_begin_dismount(not water_zones.is_empty())
	elif can_mount():
		_quicksand_rescue_left = 0.0
		global_position = parked_horse_feet
		velocity = Vector2.ZERO
		jump_buffer = 0.0
		facing = -1.0 if trapped_horse.flip_h else 1.0
		trapped_horse.visible = false
		_set_upper_body(_mounted_upper_shape, _mounted_upper_center)
		sprite.sprite_frames = mounted_frames
		sprite.position = Vector2(0, GROUND.MOUNTED_GROUND_OFFSET)
		sprite.rotation = 0.0
		sprite.flip_h = facing < 0.0
		sprite.play("mount")
		mount_left = 0.6

func _begin_dismount(in_daldal: bool) -> void:
	horse_stop_left = 0.0
	_quicksand_bank_direction = 0.0
	horse_trapped = in_daldal
	attack_left = 0.0
	jump_buffer = 0.0
	velocity = Vector2.ZERO
	if horse_trapped:
		global_position.y = trapped_surface_y + 10.0
	dismount_left = 0.6
	sprite.rotation = 0.0
	sprite.position = Vector2(0,-32 if horse_trapped else GROUND.MOUNTED_GROUND_OFFSET)
	_input_devices.pulse("mount")
	sprite.play("dismount")
	trapped_horse = AnimatedSprite2D.new()
	trapped_horse.name = "TrappedHorse" if horse_trapped else "ParkedHorse"
	trapped_horse.sprite_frames = FRAMES.strip("res://assets/pabuji/updated/horse", [["idle","Idle",6,true]])
	trapped_horse.position = global_position + Vector2(0,-32)
	trapped_horse.flip_h = facing < 0.0
	trapped_horse.z_index = 7
	trapped_horse.texture_filter = TEXTURE_FILTER_NEAREST
	trapped_horse.visible = false
	get_parent().add_child(trapped_horse)
	trapped_horse.play("idle")

func _finish_mount() -> void:
	_input_devices.pulse("mount")
	mounted = true
	_consecutive_attacks = 0
	_attack_chain_left = 0.0
	_attack_recovery_left = 0.0
	_reset_spear_pose()
	horse_trapped = false
	if is_instance_valid(trapped_horse):
		trapped_horse.queue_free()
	trapped_horse = null
	sprite.play("idle")

func exit_water(zone: Area2D) -> void:
	water_zones.erase(zone)

func _finish_dismount() -> void:
	mounted = false
	_foot_grade = &""
	_foot_ground_offset = 0.0
	_consecutive_attacks = 0
	_attack_chain_left = 0.0
	_attack_recovery_left = 0.0
	_reset_spear_pose()
	_set_upper_body(_foot_upper_shape, FOOT_UPPER_BODY.get_center())
	parked_horse_feet = global_position
	trapped_horse.global_position = global_position + Vector2(0,-32)
	if horse_trapped:
		trapped_horse.global_position.y = trapped_surface_y + 10.0 - 32.0
	else:
		trapped_horse.rotation = get_floor_normal().angle() + PI * 0.5
		trapped_horse.global_position = global_position + Vector2(0, GROUND.MOUNTED_GROUND_OFFSET).rotated(trapped_horse.rotation)
	trapped_horse.visible = true
	sprite.sprite_frames = foot_frames
	sprite.offset = Vector2.ZERO
	# Saffron stock uses 64x48 cells with soles at y=47.
	sprite.position = Vector2(0,-23)
	sprite.play("idle")
	dismounted.emit()

func _mounted_attack(stationary: bool) -> StringName:
	return &"attack_idle" if stationary else &"attack"

func start_attack(buffered: bool = false) -> void:
	if mounted and not buffered:
		_spear_input_left = SPEAR_STANCE_GRACE
	if dying or not control_enabled or dismount_left > 0.0 or mount_left > 0.0 or horse_stop_left > 0.0 or hurt_left > 0.0 or _attack_recovery_left > 0.0:
		return
	if attack_left > 0.0:
		if attack_left <= 0.18:
			attack_buffer = attack_left + 0.12
		return
	_input_devices.pulse("swing")
	attack_buffer = 0.0
	attack_elapsed = 0.0
	_attack_chain_left = ATTACK_CHAIN_GRACE
	_consecutive_attacks += 1
	if _consecutive_attacks == MAX_CHAINED_ATTACKS:
		_attack_recovery_left = MOUNTED_ATTACK_RECOVERY if mounted else FOOT_ATTACK_RECOVERY
	attack_index += 1
	var animation := "attack" if attack_index % 2 == 1 else "attack_down"
	if mounted:
		_spear_follow_up = _spear_stance > 0.0
		animation = _mounted_attack(is_on_floor() and absf(velocity.x) < 12.0)
		_spear_thrust_started = false
	else:
		animation = String(_foot_clip(StringName(animation)))
	attack_left = 0.0
	var fps := sprite.sprite_frames.get_animation_speed(animation)
	for index in sprite.sprite_frames.get_frame_count(animation):
		attack_left += sprite.sprite_frames.get_frame_duration(animation, index) / fps
	attack_hit = false
	sprite.play(animation)

func mounted_spear_damage(momentum: float) -> int:
	return roundi(SPEAR_STANDING_DAMAGE * lerpf(1.0, SPEAR_MAX_MOMENTUM_MULTIPLIER, clampf(momentum, 0.0, 1.0)))

func _strike() -> bool:
	var damaged := false
	var reach := 49.0
	var damage := 25
	var tip := Vector2.ZERO
	var momentum := 0.0
	if mounted:
		tip = _spear_art.tip_world(facing)
		damaged = _strike_desert_prop(tip)
		reach = (tip.x - global_position.x) * facing + SPEAR_TARGET_MARGIN

		if is_on_floor():
			# Sample real forward travel, not requested velocity, slopes, or airborne motion.
			momentum = clampf(get_real_velocity().x * facing / run_speed, 0.0, 1.0)
		damage = mounted_spear_damage(momentum)
	var rear_reach := 0.0 if mounted else -9.0
	var origin := sprite.to_global(Vector2(facing * 8, -3)) if mounted else global_position + Vector2(0,-20)
	for enemy in get_tree().get_nodes_in_group("desert_bandits"):
		var offset: Vector2 = enemy.global_position - global_position
		var in_reach := absf(offset.x) <= reach and offset.x * facing >= rear_reach and absf(offset.y) < 42.0
		if in_reach:
			var ray := PhysicsRayQueryParameters2D.create(origin, enemy.global_position + Vector2(0, -20), 1)
			if get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
				var pause := lerpf(0.035, 0.06, momentum) if mounted else 0.04
				if enemy.take_damage(damage, facing, mounted, pause, momentum):
					damaged = true
					if mounted:
						get_parent().juice.mounted_spear_hit(tip, facing, momentum)
					if not get_parent().juice.reduced_motion():
						hit_pause = maxf(hit_pause, pause)
	if damaged: _input_devices.pulse("hit")
	return damaged

func _strike_desert_prop(tip: Vector2) -> bool:
	var props := get_tree().get_nodes_in_group(&"desert_scarecrows")
	props.append_array(get_tree().get_nodes_in_group(&"desert_breakable_props"))
	if props.is_empty():
		return false
	var grip := sprite.to_global(Vector2(facing * 8, -3))
	var direction := Vector2(facing, 0).rotated(sprite.global_rotation)
	var ray := PhysicsRayQueryParameters2D.create(grip, tip, 1)
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return false
	for prop in props:
		if prop.strike_with_spear(tip, direction):
			get_parent().juice.combat_hit(tip, facing, false, false)
			if not get_parent().juice.reduced_motion():
				hit_pause = maxf(hit_pause, 0.04)
			return true
	return false

func take_damage(amount: int, from_direction: float = 0.0) -> bool:
	if dying or not control_enabled or invulnerability > 0.0 or dismount_left > 0.0 or mount_left > 0.0:
		return false
	_input_devices.pulse("desert_hurt")
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	invulnerability = 0.8
	hurt_left = 0.24
	attack_left = 0.0
	attack_buffer = 0.0
	horse_stop_left = 0.0
	var away := signf(from_direction) if from_direction != 0 else -facing
	knockback_x = away * (195.0 if mounted else 220.0)
	velocity = Vector2(knockback_x,-65.0)
	var feedback = get_parent().juice
	if feedback != null:
		feedback.combat_hit(global_position + Vector2(0,-24),away,true)
		if not feedback.reduced_motion():
			hit_pause = 0.04
	if health <= 0:
		die()
	return true

func _keep_combat_space() -> void:
	for enemy in get_tree().get_nodes_in_group("desert_bandits"):
		if enemy.defeated or enemy.is_passing_player():
			continue
		var offset: Vector2 = enemy.global_position-global_position
		var gap := 36.0 if mounted or enemy.mounted else 25.0
		if enemy.grouped_on_foot:
			gap = enemy.FOOT_GROUP_FRONT
		if absf(offset.y) < 25.0 and absf(offset.x) < gap:
			var away := -signf(offset.x) if absf(offset.x) > 0.1 else -facing
			if velocity.x * away < 0.0:
				velocity.x = 0.0
			if absf(offset.x) < gap-3.0:
				velocity.x = away * minf(90.0,(gap-absf(offset.x))*9.0)

func _update_horse_turn(direction: float, delta: float, grounded: bool) -> bool:
	if hurt_left > 0.0:
		return false
	if not mounted:
		horse_stop_left = 0.0
		return false
	if horse_stop_left <= 0.0 and grounded and attack_left <= 0.0 and direction * facing < 0.0 and absf(velocity.x) > 8.0:
		horse_stop_left = float(mounted_frames.get_frame_count("stop")) / mounted_frames.get_animation_speed("stop")
		turn_target = direction
		if absf(velocity.x) >= run_speed * 0.5 and water_zones.is_empty():
			get_parent().juice.mounted_brake(global_position, signf(velocity.x))
		sprite.play("stop")
	if horse_stop_left > 0.0:
		if direction != 0.0:
			turn_target = direction
		horse_stop_left = maxf(0.0,horse_stop_left-delta)
		if horse_stop_left <= 0.0:
			velocity.x = 0.0
			facing = turn_target
			return false
		return true
	return false

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
