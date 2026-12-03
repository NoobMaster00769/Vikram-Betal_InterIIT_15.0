extends CharacterBody2D
## Mounted bandits commit to a pass on flat ground, then brake and re-form.
const GROUND = preload("res://scripts/level/desert_grounding.gd")
const FRAMES = preload("res://scripts/level/desert_animation_frames.gd")
const MOUNTED_COMMITMENT_FRAME := 2
const MOUNTED_CONTACT_FRAME := 3
const MOUNTED_COMMITMENT_SECONDS := 0.12
const MOUNTED_CUE_LEAD_SECONDS := 0.07
const MOUNTED_BANK_CLEARANCE := 16.0
const FOOTING_LOOKAHEAD := 8.0
const MAX_FLAT_STEP := 5.0
const MIN_FLAT_NORMAL := 0.9945 # Cosine of roughly six degrees.
const MOUNTED_CHASE_SPEED := 116.0
const MOUNTED_PASS_DISTANCE := 62.0
const MOUNTED_PASS_CLEARANCE := 18.0
enum Charge { APPROACH, WINDUP, PASS, TURN }
const FOOT_CHASE_SPEED := 85.0
const RETREAT_SPEED := 55.0
const GROUP_SPACING := 36.0
const FOOT_GROUP_LIMIT := 3
const FOOT_GROUP_FRONT := 20.0
const FOOT_GROUP_SPACING := 14.0
const FOOT_GROUP_REACH := 53.0
const HORSE_STEP_SOUNDS := [preload("res://assets/audio/movement/step_horse_1.wav"), preload("res://assets/audio/movement/step_horse_2.wav")]
const HORSE_STEP_RANGE := 360.0
const ENEMY_HOOF_VOLUME_DB := -21.0
const MAX_ENEMY_HOOF_VOICES := 2

@export var skin: String = "Short-Hair"
@export var coat: String = "Deep-Brown"
@export var mounted: bool = true
@export var max_health: int = 75
@export var detection_range: float = 255.0
@export var chase_distance: float = 220.0
var health: int = 75
var stop_left: float = 0.0
var turn_target: float = -1.0
var spawn_point: Vector2
var target: CharacterBody2D
var _has_spotted_player := false
var sprite := AnimatedSprite2D.new()
var facing: float = -1.0
var swing: float = 0.0
var cooldown: float = 0.7
var hit_done: bool = false
var _blade_cued := false
var defeated: bool = false
var hurt_left: float = 0.0
var death_settled: bool = false
var body_shape: CollisionShape2D
var loose_horse: AnimatedSprite2D
var fallen_rider: AnimatedSprite2D
var knockback_x: float = 0.0
var hit_pause: float = 0.0
var suppress_hit_flash := false
var spear_flash_left := 0.0
var spear_flash_strength := 0.0
var hit_material: ShaderMaterial
var grouped_on_foot := false
var swing_reach := 0.0
var charge_phase: Charge = Charge.APPROACH
var _charge_speed := MOUNTED_CHASE_SPEED
var _charge_interval := 0.6
var _pass_end := 0.0
var _pass_collision := false
var _horse_step_players: Array[AudioStreamPlayer2D] = []
var _horse_step_index := 0

func _ready() -> void:
	add_to_group("desert_bandits")
	spawn_point = position
	health = max_health
	target = get_parent().player
	collision_layer = 4
	collision_mask = 23
	GROUND.configure(self)
	floor_snap_length = 14
	floor_max_angle = deg_to_rad(72)
	floor_constant_speed = true
	z_index = 8
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 6
	capsule.height = 32
	body_shape = shape
	shape.shape = capsule
	shape.position.y = -16
	add_child(shape)
	sprite.name = "Animation"
	sprite.position.y = -32 if mounted else -23
	sprite.texture_filter = TEXTURE_FILTER_NEAREST
	sprite.sprite_frames = FRAMES.mounted("res://assets/Pabuji-Mounted-Animations/Bandits/%s/%s" % [skin,coat]) if mounted else FRAMES.foot_bandit(skin)
	if mounted:
		var variation := posmod(get_index(), 3)
		_charge_speed += (variation - 1) * 8.0
		_charge_interval += variation * 0.13
		_time_mounted_windup()
		var recoil_sheet := "bandit-%s-%s-recoil" % [skin.to_lower(), coat.to_lower()]
		var recoil_frames := FRAMES.strip("res://assets/pabuji/mounted_feedback/recoil", [["recoil", recoil_sheet, 25, false]])
		sprite.sprite_frames.add_animation(&"recoil")
		sprite.sprite_frames.set_animation_speed(&"recoil", 25.0)
		sprite.sprite_frames.set_animation_loop(&"recoil", false)
		for index in recoil_frames.get_frame_count(&"recoil"):
			sprite.sprite_frames.add_frame(&"recoil", recoil_frames.get_frame_texture(&"recoil", index))
	hit_material = ShaderMaterial.new()
	hit_material.shader = preload("res://shaders/desert_hit_flash.gdshader")
	sprite.material = hit_material
	add_child(sprite)
	if mounted:
		for index in HORSE_STEP_SOUNDS.size():
			var step := AudioStreamPlayer2D.new()
			step.stream = HORSE_STEP_SOUNDS[index]
			step.volume_db = ENEMY_HOOF_VOLUME_DB
			step.add_to_group("enemy_horse_hoof_audio")
			step.max_distance = HORSE_STEP_RANGE
			step.attenuation = 3.0
			add_child(step)
			_horse_step_players.append(step)
		sprite.frame_changed.connect(_on_horse_step_frame_changed)
	sprite.play("idle")
	sprite.flip_h = true
	sprite.animation_finished.connect(_on_animation_finished)

func _time_mounted_windup() -> void:
	var frames := sprite.sprite_frames
	var commitment_weight := frames.get_animation_speed(&"attack") * MOUNTED_COMMITMENT_SECONDS
	# Move time from the first two poses into the raised blade, preserving contact timing.
	var setup_weight := (float(MOUNTED_CONTACT_FRAME) - commitment_weight) / MOUNTED_COMMITMENT_FRAME
	for frame in MOUNTED_COMMITMENT_FRAME:
		frames.set_frame(&"attack", frame, frames.get_frame_texture(&"attack", frame), setup_weight)
	var pose := frames.get_frame_texture(&"attack", MOUNTED_COMMITMENT_FRAME)
	frames.set_frame(&"attack", MOUNTED_COMMITMENT_FRAME, pose, commitment_weight)

func _process(delta: float) -> void:
	if spear_flash_left <= 0.0:
		return
	spear_flash_left = maxf(0.0, spear_flash_left - delta)
	var flash := 0.0 if get_parent().juice.reduced_motion() else spear_flash_strength * spear_flash_left / 0.08
	hit_material.set_shader_parameter("flash", flash)

func _physics_process(delta: float) -> void:
	if defeated:
		if not death_settled:
			velocity = Vector2(0,minf(600.0,velocity.y+1100.0*delta))
			move_and_slide()
			if is_on_floor():
				death_settled = true
				if mounted:
					var horse_sprite := loose_horse if is_instance_valid(loose_horse) else sprite
					GROUND.pose(self, horse_sprite, true, -23.0, 1.0)
				collision_mask = 0
				body_shape.set_deferred("disabled",true)
		return
	if hit_pause > 0.0:
		hit_pause = maxf(0.0,hit_pause-delta)
		sprite.speed_scale = 0.0
		return
	sprite.speed_scale = 1.0
	cooldown = maxf(0.0, cooldown - delta)
	hurt_left = maxf(0.0, hurt_left - delta)
	if not suppress_hit_flash:
		hit_material.set_shader_parameter("flash",clampf((hurt_left-0.14)/0.08,0.0,0.85))
	velocity.y = minf(600.0, velocity.y + 1100 * delta)
	var offset: Vector2 = target.global_position - global_position
	var player_available: bool = not target.dying and target.control_enabled
	if player_available and absf(offset.x) < detection_range and absf(offset.y) < 75.0:
		_has_spotted_player = true
	var active := player_available and _has_spotted_player
	if mounted:
		_step_mounted(delta, offset, active)
	else:
		_step_foot(delta, offset, active)
	sprite.flip_h = facing < 0.0
	move_and_slide()
	GROUND.pose(self, sprite, mounted, -23.0, delta)
	if _pass_collision and charge_phase != Charge.WINDUP and charge_phase != Charge.PASS:
		if absf(target.global_position.x - global_position.x) >= MOUNTED_PASS_CLEARANCE or absf(target.global_position.y - global_position.y) >= 32.0:
			_set_pass_collision(false)

func _on_horse_step_frame_changed() -> void:
	if defeated or hit_pause > 0.0 or hurt_left > 0.0:
		return
	if sprite.animation != &"run" or sprite.frame not in [1, 5] or not is_on_floor() or absf(velocity.x) < 8.0:
		return
	if not is_instance_valid(target) or global_position.distance_to(target.global_position) > HORSE_STEP_RANGE:
		return
	# Keep the player's horse in front. Limit enemy tails across the whole fight.
	var active_voices := 0
	for voice: Node in get_tree().get_nodes_in_group("enemy_horse_hoof_audio"):
		if voice.get_parent() != self and voice.playing:
			active_voices += 1
	if active_voices >= MAX_ENEMY_HOOF_VOICES:
		return
	for voice: AudioStreamPlayer2D in _horse_step_players:
		voice.stop()
	var step := _horse_step_players[_horse_step_index]
	_horse_step_index = (_horse_step_index + 1) % _horse_step_players.size()
	step.play()

func _step_mounted(delta: float, offset: Vector2, active: bool) -> void:
	var toward := signf(offset.x) if absf(offset.x) > 0.5 else facing
	if hurt_left > 0.0:
		velocity.x = knockback_x
		knockback_x = move_toward(knockback_x, 0.0, 450.0 * delta)
		sprite.play(&"recoil")
	elif charge_phase == Charge.TURN:
		stop_left = maxf(0.0, stop_left - delta)
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
		if _pass_collision and absf(offset.x) < MOUNTED_PASS_CLEARANCE:
			velocity.x = facing * 32.0
		if stop_left <= 0.0:
			charge_phase = Charge.APPROACH
			velocity.x = 0.0
			sprite.play(&"idle")
	elif charge_phase == Charge.WINDUP or charge_phase == Charge.PASS:
		velocity.x = move_toward(velocity.x, facing * _charge_speed, 720.0 * delta)
		swing = maxf(0.0, swing - delta)
		if charge_phase == Charge.WINDUP:
			_update_charge_cue()
			if sprite.frame >= MOUNTED_CONTACT_FRAME:
				charge_phase = Charge.PASS
				get_parent().juice.sword_swing(global_position, sprite, facing, &"bandit_mounted")
		if charge_phase == Charge.PASS and not hit_done and swing > 0.0 and sprite.frame <= MOUNTED_CONTACT_FRAME + 1:
			var ahead := offset.x * facing
			if active and absf(offset.y) < 36.0 and ahead >= -8.0 and ahead <= 42.0 and _has_clear_strike():
				hit_done = true
				target.take_damage(14, facing)
		var reached_exit := (global_position.x - _pass_end) * facing >= 0.0
		if not target.mounted and offset.x * facing < 26.0:
			reached_exit = true
		if reached_exit or not active:
			_brake_after_pass()
		elif swing <= 0.0:
			sprite.play(&"run")
	else:
		var traffic := _mounted_traffic(offset) if active else Vector2i.ZERO
		var waiting_gap := 65.0 + traffic.x * GROUP_SPACING
		var gap := absf(offset.x)
		var windup_range := 35.0 + _charge_speed * 0.20
		var intent := 0.0
		if not _has_spotted_player and absf(position.x - spawn_point.x) > chase_distance:
			intent = signf(spawn_point.x - position.x) * RETREAT_SPEED
		var can_commit := active and traffic == Vector2i.ZERO and cooldown <= 0.0
		if active:
			if can_commit and gap <= windup_range and absf(offset.y) < 36.0 and _has_clear_strike() and _can_travel_mount(toward, delta):
				facing = toward
				charge_phase = Charge.WINDUP
				_pass_end = target.global_position.x + facing * MOUNTED_PASS_DISTANCE
				swing = float(sprite.sprite_frames.get_frame_count(&"attack")) / sprite.sprite_frames.get_animation_speed(&"attack")
				hit_done = false
				_blade_cued = false
				_set_pass_collision(target.mounted)
				sprite.play(&"attack")
				intent = toward * _charge_speed
			elif gap > (windup_range if can_commit else waiting_gap):
				intent = toward * _charge_speed * (1.0 if can_commit else 0.62)
			elif gap < waiting_gap - 12.0 and (traffic != Vector2i.ZERO or cooldown > 0.0):
				intent = -toward * RETREAT_SPEED
		if charge_phase == Charge.APPROACH:
			facing = signf(intent) if not active and not is_zero_approx(intent) else toward
		velocity.x = move_toward(velocity.x, intent, 720.0 * delta)
		if charge_phase == Charge.APPROACH:
			if velocity.x * facing < -1.0:
				sprite.play_backwards(&"run")
			else:
				sprite.play(&"run" if absf(velocity.x) > 1.0 else &"idle")
	if target.dying:
		_set_pass_collision(false)
	if not is_zero_approx(velocity.x) and not _can_travel_mount(signf(velocity.x), delta):
		velocity.x = 0.0
		knockback_x = 0.0
		if charge_phase == Charge.WINDUP or charge_phase == Charge.PASS:
			_brake_after_pass()
		elif charge_phase == Charge.APPROACH and hurt_left <= 0.0:
			sprite.play(&"idle")

func _step_foot(_delta: float, offset: Vector2, active: bool) -> void:
	var foot_rank := _foot_group_rank(offset) if active else -1
	grouped_on_foot = foot_rank >= 0
	if hurt_left > 0.0:
		velocity.x = knockback_x
		knockback_x = move_toward(knockback_x, 0.0, 450.0 * _delta)
		sprite.play(&"idle")
		return
	velocity.x = 0.0
	if swing > 0.0:
		swing = maxf(0.0, swing - _delta)
		if not hit_done and sprite.frame >= 2:
			hit_done = true
			get_parent().juice.sword_swing(global_position, sprite, facing, &"bandit_foot")
			if active and absf(offset.x) < swing_reach and absf(offset.y) < 40 and offset.x * facing > -8 and _has_clear_strike():
				target.take_damage(10, facing)
	elif active:
		facing = -1.0 if offset.x < 0 else 1.0
		var approach_distance := 37.0
		var start_reach := 40.0
		if grouped_on_foot:
			approach_distance = FOOT_GROUP_FRONT + mini(foot_rank, FOOT_GROUP_LIMIT - 1) * FOOT_GROUP_SPACING
			start_reach = approach_distance + 3.0
		var in_strike_range := absf(offset.x) <= start_reach and absf(offset.y) < 32
		var incoming_attack: bool = target.attack_left > 0.0 and target.facing * offset.x < 0.0
		var waiting_behind := maxi(0, foot_rank - FOOT_GROUP_LIMIT + 1) if grouped_on_foot else _allies_ahead(offset)
		if waiting_behind > 0:
			_hold_group_spacing(absf(offset.x), waiting_behind)
		elif cooldown > 0.0 and incoming_attack and absf(offset.x) < 64 and absf(offset.y) < 30:
			velocity.x = -facing * RETREAT_SPEED
		elif in_strike_range and cooldown <= 0.0 and _has_clear_strike() and (not grouped_on_foot or _foot_group_can_swing()):
			swing = float(sprite.sprite_frames.get_frame_count(&"attack")) / sprite.sprite_frames.get_animation_speed(&"attack")
			swing_reach = FOOT_GROUP_REACH if grouped_on_foot else 45.0
			cooldown = swing + 0.28
			hit_done = false
			sprite.play(&"attack")
		elif absf(offset.x) > approach_distance:
			velocity.x = facing * FOOT_CHASE_SPEED
			if grouped_on_foot and foot_rank > 0:
				velocity.x *= 0.82
	var minimum_gap := FOOT_GROUP_FRONT - 2.0 if grouped_on_foot else 28.0
	if absf(offset.y) < 28.0 and absf(offset.x) < minimum_gap and velocity.x * offset.x > 0.0:
		velocity.x = 0.0
	if not is_zero_approx(velocity.x) and not _has_flat_footing(velocity.x * _delta):
		velocity.x = 0.0
	if swing <= 0.0:
		if velocity.x * facing < -1.0:
			sprite.play_backwards(&"run")
		else:
			sprite.play(&"run" if absf(velocity.x) > 1 else &"idle")

func _update_charge_cue() -> void:
	if not _blade_cued and sprite.frame == MOUNTED_COMMITMENT_FRAME:
		var remaining := (1.0 - sprite.frame_progress) * MOUNTED_COMMITMENT_SECONDS
		if remaining <= MOUNTED_CUE_LEAD_SECONDS:
			_blade_cued = true
			get_parent().juice.sword_ready(global_position)

func _brake_after_pass() -> void:
	charge_phase = Charge.TURN
	stop_left = float(sprite.sprite_frames.get_frame_count(&"stop")) / sprite.sprite_frames.get_animation_speed(&"stop")
	swing = 0.0
	cooldown = maxf(cooldown, stop_left + _charge_interval)
	sprite.play(&"stop")

func is_passing_player() -> bool:
	return _pass_collision

func _set_pass_collision(enabled: bool) -> void:
	if enabled == _pass_collision:
		return
	_pass_collision = enabled
	if enabled:
		add_collision_exception_with(target)
		target.add_collision_exception_with(self)
	else:
		remove_collision_exception_with(target)
		target.remove_collision_exception_with(self)

func _can_travel_mount(direction: float, delta: float) -> bool:
	if is_on_wall() and get_wall_normal().x * direction < -0.6:
		return false
	var travel := direction * _charge_speed * delta
	for pool in get_tree().get_nodes_in_group(&"desert_quicksand"):
		if pool.blocks_bank_approach(global_position, travel, MOUNTED_BANK_CLEARANCE):
			return false
	return _has_flat_footing(travel)

func _mounted_traffic(offset: Vector2) -> Vector2i:
	var traffic := Vector2i.ZERO
	for ally in get_parent().bandits:
		if ally == self or not ally.mounted or ally.defeated or not ally.is_physics_processing():
			continue
		var ally_offset: Vector2 = target.global_position - ally.global_position
		if absf(ally_offset.y) >= 32.0:
			continue
		if ally.charge_phase == Charge.WINDUP or ally.charge_phase == Charge.PASS:
			traffic.y = 1
		if ally_offset.x * offset.x > 0.0 and absf(ally_offset.x) <= absf(offset.x):
			if absf(ally_offset.x) < absf(offset.x) or ally.get_instance_id() < get_instance_id():
				traffic.x += 1
	return traffic

func _allies_ahead(offset: Vector2) -> int:
	var count := 0
	for ally in get_parent().bandits:
		if ally == self or ally.defeated or not ally.is_physics_processing():
			continue
		var ally_offset: Vector2 = target.global_position - ally.global_position
		if absf(ally_offset.y) >= 32.0 or ally_offset.x * offset.x <= 0.0:
			continue
		if absf(ally_offset.x) < absf(offset.x) or (is_equal_approx(ally_offset.x, offset.x) and ally.get_instance_id() < get_instance_id()):
			count += 1
	return count

func _foot_group_rank(offset: Vector2) -> int:
	var rank := 0
	var has_partner := false
	for ally in get_parent().bandits:
		if ally == self or ally.defeated or ally.mounted or not ally.is_physics_processing():
			continue
		var other: Vector2 = target.global_position - ally.global_position
		if absf(other.y) >= 32.0 or absf(other.x) > 120.0:
			continue
		has_partner = true
		if other.x * offset.x > 0.0 and (absf(other.x) < absf(offset.x) or (is_equal_approx(other.x, offset.x) and ally.get_instance_id() < get_instance_id())):
			rank += 1
	return rank if has_partner else -1

func _foot_group_can_swing() -> bool:
	var attackers := 0
	for ally in get_parent().bandits:
		if ally != self and not ally.mounted and not ally.defeated and ally.is_physics_processing() and ally.swing > 0.0:
			attackers += 1
	return attackers < FOOT_GROUP_LIMIT

func _hold_group_spacing(gap: float, rank: int) -> void:
	var spacing := 44.0 + rank * GROUP_SPACING
	if gap > spacing + 6.0:
		velocity.x = facing * FOOT_CHASE_SPEED * 0.7
	elif gap < spacing - 6.0:
		velocity.x = -facing * RETREAT_SPEED

func _has_clear_strike() -> bool:
	var ray := PhysicsRayQueryParameters2D.create(global_position + Vector2(0,-20), target.global_position + Vector2(0,-20),1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _has_flat_footing(travel: float) -> bool:
	if not is_on_floor():
		return false
	# Read the terrain surface, so a capsule at a tile seam does not look like a ramp.
	# Only solid terrain counts. The wading shelf can catch a fall but is not a route.
	var ahead := global_position + Vector2(travel + signf(travel) * FOOTING_LOOKAHEAD, 0.0)
	var query := PhysicsRayQueryParameters2D.create(ahead - Vector2(0, MAX_FLAT_STEP), ahead + Vector2(0, MAX_FLAT_STEP), 1)
	var ground := get_world_2d().direct_space_state.intersect_ray(query)
	return not ground.is_empty() and ground.normal.dot(Vector2.UP) >= MIN_FLAT_NORMAL

func take_damage(amount: int, direction: float = 0.0, spear_hit: bool = false, pause: float = 0.04, momentum: float = 0.0) -> bool:
	if defeated:
		return false
	health = maxi(0, health - amount)
	hurt_left = lerpf(0.24, 0.32, momentum)
	charge_phase = Charge.APPROACH
	swing = 0.0
	stop_left = 0.0
	cooldown = maxf(cooldown,0.5)
	var away := signf(direction) if direction != 0.0 else -facing
	knockback_x = away * ((170.0 if mounted else 210.0) + momentum * 25.0)
	velocity.x = knockback_x
	if mounted and health > 0:
		sprite.play(&"recoil")
		sprite.set_frame_and_progress(0, 0.0)
	suppress_hit_flash = spear_hit
	spear_flash_left = 0.0
	if spear_hit:
		spear_flash_strength = lerpf(0.45, 0.70, momentum)
		if health > 0 and not get_parent().juice.reduced_motion():
			spear_flash_left = 0.08
		hit_material.set_shader_parameter("flash", spear_flash_strength if spear_flash_left > 0.0 else 0.0)
	else:
		hit_material.set_shader_parameter("flash", 0.0 if get_parent().juice.reduced_motion() else 0.85)
		get_parent().juice.combat_hit(global_position + Vector2(0,-24),away,false)
	if not get_parent().juice.reduced_motion():
		hit_pause = pause
	if health == 0:
		get_parent().juice.enemy_defeated(global_position + Vector2(0, -24), away)
		preload("res://scripts/combat_audio.gd").play_death(self)
		_set_pass_collision(false)
		defeated = true
		death_settled = false
		# Remove this body from every fighter's collision mask immediately.
		collision_layer = 0
		collision_mask = 17
		hit_pause = 0.0
		hit_material.set_shader_parameter("flash",0.0)
		sprite.rotation = 0
		sprite.speed_scale = 1.0
		sprite.play("death")
		if not mounted:
			sprite.position = Vector2(0,-31)
		else:
			GROUND.pose(self, sprite, true, -23.0, 1.0)
		velocity = Vector2.ZERO
	return true

func reset() -> void:
	_has_spotted_player = false
	_set_pass_collision(false)
	charge_phase = Charge.APPROACH
	position = spawn_point
	velocity = Vector2.ZERO
	defeated = false
	grouped_on_foot = false
	death_settled = false
	collision_layer = 4
	collision_mask = 23
	body_shape.set_deferred("disabled",false)
	if is_instance_valid(loose_horse):
		loose_horse.queue_free()
	if is_instance_valid(fallen_rider):
		fallen_rider.queue_free()
	loose_horse = null
	fallen_rider = null
	sprite.visible = true
	sprite.scale = Vector2.ONE
	visible = true
	health = max_health
	hurt_left = 0.0
	hit_pause = 0.0
	knockback_x = 0.0
	spear_flash_left = 0.0
	suppress_hit_flash = false
	sprite.speed_scale = 1.0
	hit_material.set_shader_parameter("flash",0.0)
	stop_left = 0.0
	swing = 0.0
	cooldown = 0.7
	sprite.modulate = Color.WHITE
	sprite.play("idle")

func _on_animation_finished() -> void:
	if not defeated or sprite.animation != "death" or not mounted or is_instance_valid(loose_horse):
		return
	loose_horse = AnimatedSprite2D.new()
	loose_horse.name = "LooseHorse"
	loose_horse.texture_filter = TEXTURE_FILTER_NEAREST
	loose_horse.sprite_frames = FRAMES.strip("res://assets/Pabuji-Mounted-Animations/Horses/%s" % coat,[["run","Run",12,true]])
	loose_horse.flip_h = facing < 0.0
	add_child(loose_horse)
	loose_horse.play("run")
	GROUND.pose(self, loose_horse, true, -23.0, 1.0)
	fallen_rider = AnimatedSprite2D.new()
	fallen_rider.name = "FallenRider"
	fallen_rider.texture_filter = TEXTURE_FILTER_NEAREST
	fallen_rider.sprite_frames = FRAMES.foot_bandit(skin)
	fallen_rider.position = Vector2(-facing*24,-31)
	fallen_rider.flip_h = facing < 0.0
	fallen_rider.z_index = -1
	add_child(fallen_rider)
	fallen_rider.play("death")
	fallen_rider.set_frame_and_progress(fallen_rider.sprite_frames.get_frame_count("death")-1,0)
	fallen_rider.pause()
	sprite.visible = false
	var exit_horse := loose_horse.create_tween()
	exit_horse.tween_property(loose_horse, "position:x", loose_horse.position.x + facing * 100.0, 1.0)
	exit_horse.parallel().tween_property(loose_horse, "modulate:a", 0.0, 0.25).set_delay(0.75)
	exit_horse.tween_callback(loose_horse.hide)
