extends CharacterBody2D
## All attacks resolve on an authored contact frame, once per animation.
const ART := {
	"boss": preload("res://Levels/Level Sprites/Final Boss/final_boss.tscn"),
	"skeleton": preload("res://Levels/Level Sprites/Final Boss/skeleton_summon.tscn"),
	"archer": preload("res://Levels/Level Sprites/Final Boss/skeleton_archer.tscn"),
	"special": preload("res://Levels/Level Sprites/Final Boss/special_summon.tscn")}
const HEALTH_BAR = preload("res://scripts/level/jungle_health_bar.gd")
var summon_bar: Control
var kind: String = "skeleton"
var fight: Node2D
var sprite: AnimatedSprite2D
var health: int = 2
var max_health: int = 2
var state: String = "idle"
var timer: float = 0.8
var facing: float = -1.0
var hit_done: bool = false
var melee_sound_played: bool = false
var hurt: float = 0.0
var impact_pause: float = 0.0
var stagger_resistance: float = 0.0
var charge_repel_clock: float = 0.0
const CHARGE_REPEL_RADIUS := 76.0
const CHARGE_DURATION := 1.6
const HIDDEN_DURATION := 0.65
var knockback_x: float = 0.0
var summon_clock: float = 2.4
var special_turn: bool = false
var landing_point: Vector2
var opening_vanish_finished := false
var art_offset := Vector2.ZERO
var aim: Vector2
var flash: ShaderMaterial
var radius: float = 9.0
const ARCHER_RANGE := 248.0
const SUMMON_SPACING := 210.0
const SUMMON_RECOIL_TIME := 0.42
const SUMMON_MAX_PUSH := 145.0
const LANDING_REACH := 72.0
const BOSS_MAX_HEALTH := 20
const WIDOW_MAX_HEALTH := 16
const BOSS_RECOVERY := 0.8
const WIDOW_RECOVERY := 1.0
const DROP_SOUND := preload("res://assets/audio/combat/special_drop.wav")
const VANISH_SOUND := preload("res://assets/audio/combat/special_vanish.wav")
const CHARGE_SOUND := preload("res://assets/audio/combat/special_charge.wav")
var special_audio := AudioStreamPlayer.new()
var skeleton_steps: AudioStreamPlayer2D
var melee_swing: AudioStreamPlayer2D
var special_steps: AudioStreamPlayer2D
var _body_collider: CollisionShape2D
var _player_collider: CollisionShape2D
var _player_pass_through := false

func _ready() -> void:
	if kind == "special":
		special_audio.name = "SpecialMotionSound"
		special_audio.volume_db = -10.0 + preload("res://scripts/combat_audio.gd").BOOST_DB
		special_audio.bus = preload("res://scripts/combat_audio.gd").bus()
		add_child(special_audio)
	add_to_group("jungle_enemies")
	health = BOSS_MAX_HEALTH if kind == "boss" else (WIDOW_MAX_HEALTH if kind == "special" else 2)
	max_health = health
	radius = 13.0 if kind in ["boss", "special"] else 9.0
	collision_layer = 4
	collision_mask = 7
	floor_snap_length = 8
	safe_margin = 0.02
	z_index = 5
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = radius
	capsule.height = 78.0 if kind == "boss" else (46.0 if kind == "special" else 28.0)
	shape.shape = capsule
	shape.position.y = -capsule.height * 0.5
	add_child(shape)
	if kind in ["skeleton", "archer"]:
		_body_collider = shape
		var player: CharacterBody2D = fight.player
		_player_collider = player.shape_owner_get_owner(player.get_shape_owners()[0]) as CollisionShape2D
		get_tree().physics_frame.connect(_update_player_body_collision)
	sprite = ART[kind].instantiate()
	sprite.sprite_frames = sprite.sprite_frames.duplicate()
	for clip: StringName in sprite.sprite_frames.get_animation_names():
		sprite.sprite_frames.set_animation_loop(clip, clip in [&"idle", &"walk", &"run"])
		if clip not in [&"idle", &"walk", &"run"]:
			sprite.sprite_frames.set_animation_speed(clip, 14.0 if kind == "special" else 13.0)
	sprite.scale = Vector2.ONE * (1.5 if kind in ["skeleton", "archer"] else (1.1 if kind == "special" else 1.35))
	sprite.centered = true
	sprite.offset = Vector2.ZERO
	sprite.texture_filter = TEXTURE_FILTER_NEAREST
	flash = ShaderMaterial.new()
	flash.shader = preload("res://shaders/desert_hit_flash.gdshader")
	sprite.material = flash
	add_child(sprite)
	if kind == "special":
		special_steps = AudioStreamPlayer2D.new()
		special_steps.stream = preload("res://assets/audio/combat/special_step.wav")
		special_steps.volume_db = -8.0 + preload("res://scripts/combat_audio.gd").BOOST_DB
		special_steps.bus = preload("res://scripts/combat_audio.gd").bus()
		special_steps.max_distance = 400.0
		special_steps.attenuation = 3.0
		add_child(special_steps)
		sprite.frame_changed.connect(_special_step_frame)
	if kind in ["skeleton", "archer"]:
		skeleton_steps = AudioStreamPlayer2D.new()
		skeleton_steps.name = "SkeletonFootsteps"
		skeleton_steps.stream = preload("res://assets/audio/combat/skeleton_step.wav")
		skeleton_steps.volume_db = -12.0 + preload("res://scripts/combat_audio.gd").BOOST_DB
		skeleton_steps.bus = preload("res://scripts/combat_audio.gd").bus()
		skeleton_steps.max_distance = 320.0
		skeleton_steps.attenuation = 3.0
		add_child(skeleton_steps)
		if kind == "skeleton":
			melee_swing = AudioStreamPlayer2D.new()
			melee_swing.stream = preload("res://assets/audio/combat/skeleton_melee.wav")
			melee_swing.volume_db = -10.0 + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
			melee_swing.bus = preload("res://scripts/combat_audio.gd").bus()
			add_child(melee_swing)
		sprite.frame_changed.connect(_skeleton_step_frame)
	if kind == "boss":
		melee_swing = AudioStreamPlayer2D.new()
		melee_swing.name = "TantrikStaffSwing"
		melee_swing.stream = preload("res://assets/audio/combat/tantrik_staff_swing.wav")
		melee_swing.volume_db = -8.0 + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
		melee_swing.bus = preload("res://scripts/combat_audio.gd").bus()
		add_child(melee_swing)
	sprite.frame_changed.connect(_contact_frame)
	sprite.animation_finished.connect(_animation_done)
	_play("idle")
	if kind != "boss":
		state = "spawn"
		_play("idle" if kind == "special" else "summoned")
		if kind == "special":
			timer = 1.2
			summon_bar = HEALTH_BAR.new()
			summon_bar.summon_style = true
			summon_bar.position = Vector2(-38, -87)
			summon_bar.size = Vector2(76, 22)
			summon_bar.max_value = max_health
			summon_bar.value = health
			add_child(summon_bar)

func _play(clip: String) -> void:
	sprite.play(clip)
	_align_art()
	if kind == "archer":
		queue_redraw()

func _align_art() -> void:
	var cell := Vector2(132, 83)
	var foot := Vector2(55, 82)
	if kind == "skeleton":
		cell = Vector2(44, 24)
		foot = Vector2(24, 24)
	elif kind == "archer":
		cell = Vector2(46, 22)
		foot = Vector2(20, 22)
	elif kind == "special":
		cell = Vector2(188, 90)
		foot = Vector2(84, 90)
	sprite.flip_h = facing < 0
	sprite.position = Vector2((cell.x * 0.5 - foot.x) * facing, cell.y * 0.5 - foot.y) * sprite.scale + art_offset

func _update_player_body_collision() -> void:
	var player: CharacterBody2D = fight.player
	if not is_instance_valid(player) or not is_instance_valid(_player_collider):
		return
	var pass_through := false
	if fight.active and state != "dead":
		var body_top := _body_collider.global_position.y + _body_collider.shape.get_rect().position.y
		# Check before either actor moves. Include the rounded cap so it cannot be a floor.
		pass_through = not player.is_on_floor() and player.global_position.y <= body_top + radius
		if not pass_through and _player_pass_through:
			pass_through = _body_collider.shape.collide(_body_collider.global_transform,
				_player_collider.shape, _player_collider.global_transform)
	if pass_through == _player_pass_through:
		return
	_player_pass_through = pass_through
	if pass_through:
		player.add_collision_exception_with(self)
		add_collision_exception_with(player)
	else:
		player.remove_collision_exception_with(self)
		remove_collision_exception_with(player)

func _physics_process(delta: float) -> void:
	stagger_resistance = maxf(0, stagger_resistance - delta)
	charge_repel_clock = maxf(0, charge_repel_clock - delta)
	if fight.transitioning:
		_align_art()
		return
	if impact_pause > 0:
		impact_pause = maxf(0, impact_pause - delta)
		sprite.speed_scale = 0
		return
	sprite.speed_scale = 1
	if kind == "special" and state == "attack":
		sprite.speed_scale = 0.60 if sprite.frame < 4 else (1.6 if sprite.frame <= 10 else 0.85)
	hurt = maxf(0, hurt - delta)
	flash.set_shader_parameter("flash", clampf(hurt / 0.13, 0, 1))
	if state == "dead":
		if kind == "boss":
			sprite.speed_scale = 0.65
		return
	if not fight.active:
		return
	timer -= delta
	summon_clock -= delta
	var target: CharacterBody2D = fight.player
	var offset := target.global_position - global_position
	if state == "charge":
		_repel_nearby_player()
	velocity.x = 0
	velocity.y = minf(470, velocity.y + 720 * delta)
	if state == "hidden":
		velocity = Vector2.ZERO
		if timer <= 0:
			global_position = landing_point
			sprite.show()
			collision_layer = 4
			collision_mask = 7
			state = "landing"
			fight.landing_warning = true
			hit_done = false
			_play("vanish attack")
			
		return
	if state == "landing":
		velocity = Vector2.ZERO
		return
	if state == "charge" and timer <= 0:
		_begin_vanish()
	elif state == "spawn" and kind == "special" and timer <= 0:
		_idle(0.5)
	elif state == "hurt":
		velocity.x = knockback_x
		if timer <= 0:
			_idle(0.25 if kind == "special" else 0.7)
	elif state == "summon_recoil" and timer <= 0.0:
		_spawn_guard_wave()
	elif state == "idle":
		facing = -1.0 if offset.x < 0 else 1.0
		var reach := 60.0 if kind == "boss" else (48.0 if kind == "special" else 30.0)
		if kind == "boss" and fight.phase == 1 and summon_clock <= 0 and fight.basic_count() == 0 and fight.wave_rest_left <= 0:
			state = "summon_strike"
			fight._play_combat_clip(preload("res://assets/audio/combat/tantrik_charge_boom.wav"), global_position, -8.0)
			hit_done = false
			_play("attack")
		elif kind == "boss" and fight.has_living_summons():
			# Hold the rear line; never walk through the screen to chase Vikram.
			if absf(offset.x) < 190:
				velocity.x = -facing * 60.0
			if absf(offset.x) < reach and timer <= 0:
				_attack("attack")
		elif kind == "special" and timer <= 0 and special_turn:
			begin_charge()
		elif kind == "special" and timer > 0:
			velocity.x = 0 # A planted recovery window lets Vikram punish the attack.
		elif kind == "archer":
			if can_start_archer_shot() and fight.claim_archer_windup(self):
				aim = target.global_position + Vector2(0, -19)
				_attack("attack")
			elif absf(offset.x) < 94.0 and _archer_can_retreat(facing):
				velocity.x = -facing * 42.0
			elif absf(offset.x) > 170.0:
				velocity.x = facing * 46.0
		elif absf(offset.x) <= reach and timer <= 0 and absf(offset.y) < 55:
			_attack("forward attack" if kind == "special" else "attack")
		elif absf(offset.x) > reach - 4:
			velocity.x = facing * (54.0 if kind == "boss" else 72.0)
		_play_movement()
	if kind == "special" and state == "attack" and sprite.frame >= 4 and sprite.frame <= 6:
		velocity.x = facing * 145.0
	if state == "hurt" or (hurt > 0 and kind in ["skeleton", "archer"]):
		velocity.x = knockback_x
	knockback_x = move_toward(knockback_x, 0, 400 * delta)
	if kind in ["boss", "special"] and state != "hurt":
		velocity.x += knockback_x
	# A wide stand-off keeps the two silhouettes readable during melee.
	if absf(offset.y) < 32 and absf(offset.x) < (34 if kind in ["boss", "special"] else 25) and velocity.x * offset.x > 0:
		velocity.x = 0
	if state == "charge":
		velocity.x = 0
		knockback_x = 0
	else:
		velocity.x += fight.separation(self) * 30.0
	move_and_slide()
	global_position.x = clampf(global_position.x, fight.arena_left + radius, fight.arena_right - radius)
	_align_art()
	if kind == "archer" and state == "attack":
		queue_redraw()

func can_start_archer_shot() -> bool:
	if state != "idle" or timer > 0.0:
		return false
	var offset: Vector2 = fight.player.global_position - global_position
	var toward := -1.0 if offset.x < 0.0 else 1.0
	return absf(offset.y) < 55.0 and absf(offset.x) <= ARCHER_RANGE and (absf(offset.x) >= 70.0 or not _archer_can_retreat(toward))

func _archer_can_retreat(toward: float) -> bool:
	return global_position.x > fight.arena_left + 20.0 if toward > 0.0 else global_position.x < fight.arena_right - 20.0

func _play_movement() -> void:
	if state != "idle":
		return
	_play(("walk" if kind in ["boss", "special"] else "run") if absf(velocity.x) > 1 else "idle")

func _attack(clip: String) -> void:
	if kind == "special":
		knockback_x = 0
		impact_pause = 0
	state = "attack"
	melee_sound_played = false
	hit_done = false
	velocity.x = 0
	_play(clip)

func begin_charge() -> void:
	knockback_x = 0
	velocity.x = 0
	impact_pause = 0
	state = "charge"
	timer = CHARGE_DURATION
	hit_done = false
	charge_repel_clock = 0
	_play("charge")
	_play_special_motion_sound(CHARGE_SOUND, timer)
	_repel_nearby_player()

func advance_opening_charge(delta: float) -> void:
	# During the transition the director advances just this timer, after the actors.
	timer -= delta
	if timer <= 0.00001:
		_begin_vanish()

func vanish_duration() -> float:
	var frames := sprite.sprite_frames
	if not frames.has_animation(&"vanish"):
		return 0.0
	var duration := 0.0
	for frame in frames.get_frame_count(&"vanish"):
		duration += frames.get_frame_duration(&"vanish", frame)
	return duration / frames.get_animation_speed(&"vanish")

func _begin_vanish() -> void:
	# The warning and contact both use this single grounded target.
	landing_point = fight.ground_point(fight.player.global_position.x)
	opening_vanish_finished = false
	state = "vanishing"
	var duration := vanish_duration()
	if duration > 0.0:
		_play("vanish")
		_play_special_motion_sound(VANISH_SOUND, duration)
	elif not fight.transitioning:
		enter_hidden()

func enter_hidden() -> void:
	sprite.stop()
	sprite.hide()
	collision_layer = 0
	collision_mask = 0
	state = "hidden"
	timer = HIDDEN_DURATION
	# Hidden descent plus the four emergence frames before touchdown.
	_play_special_motion_sound(DROP_SOUND, timer + 4.0 / 14.0)

func _repel_nearby_player() -> void:
	if kind != "special" or state != "charge" or not fight.active or fight.transitioning or charge_repel_clock > 0:
		return
	var target: CharacterBody2D = fight.player
	var offset := target.global_position - global_position
	if not target.control_enabled or absf(offset.x) > CHARGE_REPEL_RADIUS or absf(offset.y) > 65:
		return
	var away := signf(offset.x) if absf(offset.x) > 0.1 else facing
	target.receive_pushback(Vector2(away * 340.0, -75), 0.38)
	charge_repel_clock = 0.5
	fight.event_burst(target.position + Vector2(0, -22), "parry")
	fight._play_combat_clip(preload("res://assets/audio/combat/shield_block.wav"), target.position, -24.0)

func _contact_frame() -> void:
	if kind == "boss" and state == "attack" and sprite.frame >= 9 and not melee_sound_played and fight.active and not fight.transitioning:
		melee_sound_played = true
		melee_swing.play()
	if kind == "special" and state == "attack" and sprite.frame >= 4 and not melee_sound_played and fight.active and not fight.transitioning:
		melee_sound_played = true
		special_audio.stop()
		special_audio.stream = preload("res://assets/audio/hell/lord_of_flames_slash_4.wav")
		special_audio.volume_db = -10.0 + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
		special_audio.pitch_scale = 1.0
		special_audio.play()
	if kind == "skeleton" and state == "attack" and sprite.frame == 5 and not hit_done and fight.active and not fight.transitioning:
		melee_swing.play()
	if kind == "special" and state == "landing" and sprite.frame >= 4:
		special_audio.stop()
	if hit_done or not fight.active or fight.transitioning:
		return
	var contact := 9 if kind == "boss" else 5
	if state == "summon_strike" and sprite.frame >= contact:
		hit_done = true
		_summon_pushback()
	elif state in ["attack", "landing"] and sprite.frame >= (4 if state == "landing" else contact):
		hit_done = true
		if kind == "archer":
			fight.fire_arrow(global_position + Vector2(facing * 15, -23), aim)
		else:
			var origin: Vector2 = landing_point if state == "landing" else global_position
			var offset: Vector2 = fight.player.global_position - origin
			var reach := LANDING_REACH if state == "landing" else (86.0 if kind == "special" else (72.0 if kind == "boss" else 37.0))
			fight.attack_sweep(global_position + Vector2(facing * 40, -22), facing, kind == "special")
			if absf(offset.x) <= reach and absf(offset.y) < 45 and (state == "landing" or offset.x * facing >= -8):
				var away := signf(offset.x) if absf(offset.x) > 0.1 else facing
				fight.player.take_damage(2 if kind in ["boss", "special"] else 1, Vector2(away * (330 if kind in ["boss", "special"] else 160), -100))
		if state == "landing":
			special_audio.stop()
			fight.event_burst(landing_point, "slam")
			fight.landing_warning = false

func _skeleton_step_frame() -> void:
	if state != "idle" or not fight.active or fight.transitioning or impact_pause > 0.0:
		return
	if sprite.animation != &"run" or not is_on_floor() or absf(velocity.x) < 1.0:
		return
	var half_cycle := maxi(1, sprite.sprite_frames.get_frame_count(&"run") / 2)
	if sprite.frame == 1 or sprite.frame == 1 + half_cycle:
		skeleton_steps.play()

func _special_step_frame() -> void:
	if state != "idle" or sprite.animation != &"walk" or not is_on_floor() or absf(velocity.x) < 1.0 or not fight.active or fight.transitioning:
		return
	var half_cycle := maxi(1, sprite.sprite_frames.get_frame_count(&"walk") / 2)
	if sprite.frame == 1 or sprite.frame == 1 + half_cycle:
		special_steps.play()

func _summon_pushback() -> void:
	fight._play_combat_clip(preload("res://assets/audio/combat/tantrik_staff_ground_slam.wav"), global_position, -8.0)
	var target: CharacterBody2D = fight.player
	var offset: Vector2 = target.global_position - global_position
	var distance := minf(SUMMON_MAX_PUSH, SUMMON_SPACING - absf(offset.x))
	if distance <= 0.0 or absf(offset.y) >= 55.0 or offset.x * facing < -8.0:
		fight.attack_sweep(global_position + Vector2(facing * 40, -22), facing, true)
		_spawn_guard_wave()
		return
	var impact_at := target.position + Vector2(0, -22)
	fight.attack_sweep(impact_at, facing, true)
	# Offset Vikram's recoil braking so the space created matches the formation.
	var speed := distance / SUMMON_RECOIL_TIME + 260.0 * SUMMON_RECOIL_TIME * 0.5
	target.receive_pushback(Vector2(facing * speed, -75.0), SUMMON_RECOIL_TIME)
	fight.event_burst(impact_at, "parry")
	if target.hurt_motion > 0.0:
		state = "summon_recoil"
		timer = target.hurt_motion + target.impact_pause
	else:
		_spawn_guard_wave()

func _spawn_guard_wave() -> void:
	state = "summoning"
	fight.summon_pair()
	_play("summon")

func _animation_done() -> void:
	match state:
		"dead":
			if kind == "boss":
				fight.boss_death_finished = true
			else:
				queue_free()
		"vanishing":
			if sprite.animation != &"vanish":
				return
			if fight.transitioning:
				opening_vanish_finished = true
			elif fight.active:
				enter_hidden()
		"charge": pass # Hold the charge pose until the full telegraph time expires.
		"attack", "landing":
			special_turn = state != "landing"
			if state == "landing":
				_idle(WIDOW_RECOVERY + 0.2)
			else:
				_idle(WIDOW_RECOVERY if kind == "special" else (BOSS_RECOVERY if kind == "boss" else 0.65))
		"summoning":
			summon_clock = 6.0
			_idle(1.2)
		"spawn": _idle(0.6)

func _idle(delay: float) -> void:
	state = "idle"
	timer = delay
	_play("idle")

func _play_special_motion_sound(clip: AudioStream, duration: float) -> void:
	special_audio.volume_db = -10.0 + (preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB if clip == CHARGE_SOUND else preload("res://scripts/combat_audio.gd").BOOST_DB)
	special_audio.stop()
	special_audio.stream = clip
	special_audio.pitch_scale = clip.get_length() / maxf(duration, 0.01)
	preload("res://scripts/combat_audio.gd").refresh_route(special_audio)
	special_audio.play()

func is_stagger_protected() -> bool:
	return kind == "special" and (state in ["attack", "charge", "vanishing", "landing"] or stagger_resistance > 0)

func take_damage(amount: int = 1, impulse: Vector2 = Vector2.ZERO) -> void:
	if kind == "special" and state == "charge":
		return
	if state in ["dead", "hidden", "entrance"] or fight.transitioning or hurt > 0:
		return
	if kind == "boss" and fight.phase == 1 and not fight.can_enter_phase_two():
		# The guard screen must be cleared before the second half of the fight.
		amount = mini(amount, maxi(0, health - (max_health >> 1)))
		if amount <= 0:
			fight.event_burst(global_position + Vector2(0, -26), "parry")
			return
	health = maxi(0, health - amount)
	hurt = 0.18
	flash.set_shader_parameter("flash", 1.0)
	var protected := is_stagger_protected()
	knockback_x = 0.0 if protected else impulse.x * (0.8 if kind == "boss" else 1.65)
	fight.confirmed_hit(self, global_position + Vector2(0, -26), kind in ["boss", "special"], amount)
	if kind in ["skeleton", "archer", "special"] and not protected:
		if kind == "special":
			stagger_resistance = 2.2
			fight.landing_warning = false
		state = "hurt"
		timer = 0.32
		_play("idle")
	if kind == "boss" and health > 0 and health <= (max_health >> 1) and fight.phase == 1:
		fight.begin_phase_two()
	if health <= 0:
		die()

func die() -> void:
	if state == "dead":
		return
	state = "dead"
	if kind in ["skeleton", "archer"]:
		skeleton_steps.stop()
		preload("res://scripts/combat_audio.gd").play_death(self)
	elif kind == "boss":
		melee_swing.stop()
		preload("res://scripts/combat_audio.gd").play_death(self)
	if kind == "special":
		special_steps.stop()
		special_audio.stop()
		preload("res://scripts/combat_audio.gd").play_death(self)
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	sprite.show()
	_play("death")
	if kind != "boss":
		fight.event_burst(global_position, "death")
	fight.combatant_defeated(self)
	if kind == "boss":
		impact_pause = 0.12
		fight.finish(true)
	elif kind == "special":
		fight.landing_warning = false

func _process(_delta: float) -> void:
	if summon_bar != null:
		summon_bar.visible = not fight.transitioning and state not in ["dead", "hidden"]
		summon_bar.value = health
