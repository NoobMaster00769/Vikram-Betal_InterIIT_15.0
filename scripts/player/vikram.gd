extends CharacterBody2D
## Feet-rooted controller; all speeds are in world pixels per second.
signal impact(strength: float)
signal sword_hit(target: Node)
signal damaged(amount: int)
signal fell

const SKID_MIN_SPEED_RATIO := 0.6
const SKID_PLANT_WINDOW := 0.05
const SKID_CONTACT_X := 10.0
const DASH_DURATION := 0.39
const DASH_FRAME_TIMES := [0.06, 0.04, 0.04, 0.04, 0.04, 0.05, 0.06, 0.06]
# Blade centerlines in 162 px attack cells, relative to the feet. Cyan arcs
# and lightning are drawn into the sheets but are not part of the blade.
const MONUMENT_BLADE_PATHS := [
	[[], [Vector2(-39, -23), Vector2(-57, -16), Vector2(-62, -18)],
		[Vector2(-38, -23), Vector2(-56, -16), Vector2(-61, -18)],
		[Vector2(-22, -33), Vector2(-47, -14), Vector2(-55, -16)],
		[Vector2(4, -43), Vector2(27, -41), Vector2(46, -29)],
		[Vector2(8, -40), Vector2(-1, -46)],
		[Vector2(-7, -12), Vector2(12, -6), Vector2(21, -7)]],
	[[], [],
		[Vector2(-16, -25), Vector2(-24, -48), Vector2(-32, -58)],
		[Vector2(-36, -46), Vector2(-53, -59)],
		[Vector2(-35, -45), Vector2(-53, -60)],
		[Vector2(-35, -45), Vector2(-53, -60)],
		[Vector2(-35, -45), Vector2(-53, -60)]],
]
const JUMP_STANDING_SHEET := preload("res://assets/vikram/rajput/JumpStanding.png")
const JUMP_RUNNING_SHEET := preload("res://assets/vikram/rajput/JumpRunning.png")
const JUMP_LAND_POSE_TIME := 0.055
const VIKRAM_TAKEOFF_CLIP := preload("res://assets/vikram/jump.wav")
const DASH_INVULNERABILITY := 0.20
const DASH_COOLDOWN := 0.42
const GRASS_FOOTSTEP := preload("res://assets/audio/movement/step_grass.wav")
const WOOD_FOOTSTEP := preload("res://assets/audio/movement/step_wood.wav")
const STONE_FOOTSTEP := preload("res://assets/audio/movement/step_stone.wav")

@export var sword_damage: int = 1
@export var run_speed: float = 115.0
@export var acceleration: float = 1050.0
@export var braking: float = 1450.0
@export var jump_speed: float = 250.0
@export var gravity: float = 720.0
@export var coyote_time: float = 0.11
@export var jump_buffer_time: float = 0.14
@export var respawn_y: float = 350.0
@export var dash_enabled := false
@export var sprite_ground_offset := 0.0
@export var use_vikram_jump_cues := false
@export var wood_footsteps := false
@export var quiet_stone_footsteps := false
@export var stone_step_volume_db: float = -25.0
var facing: float = 1.0
var coyote: float = 0.0
var jump_buffer: float = 0.0
var attack_left: float = 0.0
var attack_index: int = 0
var recovering: bool = false
var combo_queued: bool = false
var hit_done: bool = false
var invulnerability: float = 0.0
var hurt_motion: float = 0.0
var _monument_recoil_left := 0.0
var impact_pause: float = 0.0
var spawn_point: Vector2
var cinematic_run_direction := 0.0
var control_enabled: bool = true:
	set(enabled):
		control_enabled = enabled
		if not enabled:
			_dash_requested = false
			_end_dash()
var carrying_betal: bool = false
var normal_frames: SpriteFrames
var carry_frames: SpriteFrames
var betal_transition: bool = false
var dust_clock: float = 0.0
var effects: Array[Dictionary] = []
var struck: Array[Node] = []
var sprite := AnimatedSprite2D.new()
var sound := AudioStreamPlayer.new()
var sword_impact_sound := AudioStreamPlayer.new()
var _jump_sound := preload("res://scripts/player/jump_sound.gd").new()
var footstep_sound := AudioStreamPlayer.new()
var rng := RandomNumberGenerator.new()
var _skid_enabled := true
var _skid_direction := 0.0
var _skid_frame := -1
var dash_left := 0.0
var _dash_requested := false
var _dash_cooldown := 0.0
var _air_dash_spent := false
var _dash_cue: AudioStreamWAV
var _jump_visual: StringName = &""
var _jump_visual_time := 0.0
var _jump_visual_frame := 0

func _ready() -> void:
	spawn_point = global_position
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 8.0
	safe_margin = 0.02
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(55.0)
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 6.0
	capsule.height = 36.0
	shape.shape = capsule
	shape.position.y = -18.0
	add_child(shape)
	sprite.name = "Animation"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE
	# Rajput sheets use 162 x 162 cells, with standing soles at pixel 101.
	sprite.position = Vector2(0, -101 + sprite_ground_offset)
	sprite.centered = false
	sprite.offset.x = -81
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for entry: Array in [["Idle", 10, 9.0, true], ["Run", 8, 13.0, true], ["Dash", 8, 8.0 / DASH_DURATION, false], ["Jump", 3, 10.0, false], ["Fall", 3, 10.0, false], ["Attack1", 7, 16.0, false], ["Attack2", 7, 17.0, false], ["Hit", 3, 12.0, false], ["Death", 7, 10.0, false]]:
		var animation := StringName(entry[0])
		frames.add_animation(animation)
		frames.set_animation_speed(animation, 1.0 if animation == &"Dash" else entry[2])
		frames.set_animation_loop(animation, entry[3])
		var sheet_name: String = "Take hit" if animation == &"Hit" else String(animation)
		var sheet: Texture2D = load("res://assets/vikram/rajput/%s.png" % sheet_name)
		for i: int in range(entry[1]):
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(i * 162, 0, 162, 162)
			frames.add_frame(animation, frame, DASH_FRAME_TIMES[i] if animation == &"Dash" else 1.0)
	# Recovery poses return the sword to guard after the complete follow-through.
	for index: int in [1, 2]:
		var recovery := StringName("Recover%d" % index)
		frames.add_animation(recovery)
		frames.set_animation_loop(recovery, false)
		frames.set_animation_speed(recovery, 15.0)
		if index == 1:
			frames.add_frame(recovery, frames.get_frame_texture(&"Attack1", 5))
			frames.add_frame(recovery, frames.get_frame_texture(&"Attack1", 3))
		else:
			frames.add_frame(recovery, frames.get_frame_texture(&"Attack2", 5))
		frames.add_frame(recovery, frames.get_frame_texture(&"Attack1", 0), 1.3)
	_add_jump_sheet(frames, &"JumpStanding", JUMP_STANDING_SHEET)
	_add_jump_sheet(frames, &"JumpRunning", JUMP_RUNNING_SHEET)
	normal_frames = frames
	carry_frames = SpriteFrames.new()
	carry_frames.remove_animation("default")
	for entry: Array in [["Idle",10,9.0,true],["Run",8,13.0,true],["Jump",3,10.0,false],["Fall",3,10.0,false],["Hit",3,12.0,false],["Death",7,10.0,false]]:
		var animation: StringName = StringName(entry[0])
		carry_frames.add_animation(animation)
		carry_frames.set_animation_speed(animation,float(entry[2]))
		carry_frames.set_animation_loop(animation,bool(entry[3]))
		var sheet_name: String = "Take hit" if animation == &"Hit" else String(animation)
		var sheet: Texture2D = load("res://assets/vikram/carry/%s.png" % sheet_name)
		for index: int in range(int(entry[1])):
			var frame: AtlasTexture = AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(index*162,0,162,162)
			carry_frames.add_frame(animation,frame)
	_add_jump_sheet(carry_frames, &"JumpStanding", preload("res://assets/vikram/carry/JumpStanding.png"))
	_add_jump_sheet(carry_frames, &"JumpRunning", preload("res://assets/vikram/carry/JumpRunning.png"))
	var dismount_sheet: Texture2D = load("res://assets/vikram/carry/Dismount.png")
	for animation: StringName in [&"Dismount", &"Mount"]:
		carry_frames.add_animation(animation)
		carry_frames.set_animation_speed(animation,12.0)
		carry_frames.set_animation_loop(animation,false)
		for index: int in range(11):
			var frame: AtlasTexture = AtlasTexture.new()
			frame.atlas = dismount_sheet
			frame.region = Rect2((10-index if animation == &"Mount" else index)*162,0,162,162)
			carry_frames.add_frame(animation,frame)
	sprite.sprite_frames = frames
	add_child(sprite)
	add_child(sound)
	sword_impact_sound.name = "SwordHitSound"
	sword_impact_sound.stream = preload("res://assets/audio/combat/vikram_sword_hit.wav")
	sword_impact_sound.volume_db = -8.0 + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
	sword_impact_sound.bus = preload("res://scripts/combat_audio.gd").bus()
	sword_impact_sound.max_polyphony = 4
	add_child(sword_impact_sound)
	add_child(_jump_sound)
	_setup_footsteps()
	sprite.frame_changed.connect(_align_feet)
	sprite.frame_changed.connect(_on_movement_frame_changed)
	sprite.animation_changed.connect(_align_feet)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("Idle")
	rng.seed = 47
	if dash_enabled:
		_dash_cue = _make_dash_cue()

func _add_jump_sheet(frames: SpriteFrames, animation: StringName, sheet: Texture2D) -> void:
	frames.add_animation(animation)
	frames.set_animation_loop(animation, false)
	for index in range(12):
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(index * 162, 0, 162, 162)
		frame.filter_clip = true
		frames.add_frame(animation, frame)

func _unhandled_input(event: InputEvent) -> void:
	if dash_enabled and control_enabled and event.is_action_pressed("player_dash") and not event.is_echo():
		_dash_requested = true
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	_update_effects(delta)
	var dash_requested := _dash_requested
	_dash_requested = false
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	if impact_pause > 0:
		impact_pause = maxf(0, impact_pause - delta)
		sprite.speed_scale = 0
		return
	invulnerability = maxf(0, invulnerability - delta)
	if not control_enabled:
		_monument_recoil_left = 0.0
		_jump_visual = &""
		_clear_skid()
		if cinematic_run_direction != 0.0:
			facing = signf(cinematic_run_direction)
			velocity.x = facing * run_speed
			velocity.y += gravity * delta
			move_and_slide()
			_update_sprite_facing()
			sprite.speed_scale = 1.0
			sprite.play("Run")
		else:
			velocity = Vector2.ZERO
		return
	var grounded := is_on_floor()
	var direction := Input.get_axis("vikram_left", "vikram_right")
	if dash_left > 0.0:
		_move_dash(delta)
		return
	sprite.speed_scale = 1
	if grounded:
		_air_dash_spent = false
	if dash_enabled and dash_requested and _dash_cooldown <= 0.0 and not _air_dash_spent and attack_left <= 0.0 and hurt_motion <= 0.0 and not carrying_betal and not betal_transition:
		_start_dash(direction, grounded)
		_move_dash(delta)
		return
	coyote = coyote_time if grounded else maxf(0, coyote - delta)
	jump_buffer = maxf(0, jump_buffer - delta)
	if Input.is_action_just_pressed("vikram_jump"):
		jump_buffer = jump_buffer_time
	if absf(direction) > 0.1 and attack_left <= 0:
		facing = signf(direction)
	if hurt_motion <= 0 and not carrying_betal and Input.is_action_just_pressed("vikram_attack"):
		if attack_left <= 0:
			_start_attack(1)
		elif recovering or sprite.frame >= 2:
			combo_queued = true
	if jump_buffer > 0 and coyote > 0 and attack_left <= 0 and hurt_motion <= 0:
		_jump_visual = &""
		if sprite.sprite_frames.has_animation(&"JumpStanding") and sprite.sprite_frames.has_animation(&"JumpRunning"):
			# Commit to the takeoff style until landing, even if movement input changes in the air.
			_jump_visual = &"JumpRunning" if absf(velocity.x) > 8.0 or absf(direction) > 0.1 else &"JumpStanding"
			_jump_visual_frame = 1
			_jump_visual_time = 0.0
		_input_devices.pulse("jump")
		velocity.y = -jump_speed * (0.98 if carrying_betal else 1.0)
		jump_buffer = 0.0
		coyote = 0.0
		burst(7, Color("9ea38c"))
		_play_jump_cue(false)
	if Input.is_action_just_released("vikram_jump") and velocity.y < -90 and hurt_motion <= 0:
		velocity.y *= 0.48
	var speed := run_speed
	var rate := acceleration if absf(direction) > 0.05 else braking
	var previous_speed := velocity.x
	if hurt_motion > 0:
		hurt_motion = maxf(0.0, hurt_motion - delta)
		velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
	elif _monument_recoil_left > 0.0:
		_monument_recoil_left = maxf(0.0, _monument_recoil_left - delta)
		velocity.x = move_toward(velocity.x, 0.0, 550.0 * delta)
	elif attack_left > 0:
		# Plant the feet through the swing, queued combo, and recovery.
		velocity.x = 0.0
		jump_buffer = 0.0
	else:
		velocity.x = move_toward(velocity.x, direction * speed, rate * (1.0 if grounded else 0.65) * delta)
	var fall_multiplier := 1.4 if velocity.y > 0 else 1.0
	var apex := 0.65 if absf(velocity.y) < 35 and Input.is_action_pressed("vikram_jump") else 1.0
	velocity.y = minf(velocity.y + gravity * fall_multiplier * apex * delta, 470)
	var fall_speed := velocity.y
	move_and_slide()
	if _skid_enabled:
		_update_skid(direction, previous_speed, grounded)
	if is_on_floor() and not grounded and fall_speed > 0:
		_play_jump_cue(true)
	if is_on_floor() and not grounded and fall_speed > 90:
		burst(clampi(int(fall_speed / 28), 5, 15), Color("b0ad8d"))
		impact.emit(clampf(fall_speed / 170, 0.5, 2.3))
		_input_devices.pulse("land", clampf(fall_speed / 400.0, 0.3, 1.0))
	if attack_left > 0:
		# Animation completion owns the state, never a competing duration timer.
		attack_left = maxf(0.001, attack_left - delta)
	dust_clock -= delta
	if _skid_direction == 0.0 and is_on_floor() and absf(velocity.x) > 70 and dust_clock <= 0:
		dust_clock = 0.13
		burst(2, Color("8d977f"))
	_advance_jump_visual(delta)
	_update_animation()
	if _check_fall_boundary():
		return

func _start_dash(direction: float, grounded: bool) -> void:
	if not dash_enabled: return
	_jump_visual = &""
	_input_devices.pulse("dash")
	if absf(direction) > 0.1:
		facing = signf(direction)
	_clear_skid()
	jump_buffer = 0.0
	coyote = 0.0
	dash_left = DASH_DURATION
	_dash_cooldown = DASH_COOLDOWN
	_air_dash_spent = not grounded
	sprite.flip_h = facing < 0.0
	sprite.modulate.a = 1.0
	sprite.speed_scale = 1.0
	sprite.play(&"Dash")
	sprite.set_frame_and_progress(0, 0.0)
	sound.stream = _dash_cue
	sound.bus = &"Master"
	sound.volume_db = -18.0
	sound.pitch_scale = 1.0
	preload("res://scripts/combat_audio.gd").refresh_route(sound)
	sound.play()

func _move_dash(delta: float) -> void:
	var elapsed := DASH_DURATION - dash_left
	var launch := smoothstep(0.0, 0.06, elapsed)
	var settle := smoothstep(0.08, 0.27, elapsed)
	var burst_speed := facing * run_speed * lerpf(lerpf(1.0, 3.45, launch), 1.0, settle)
	var recovery := smoothstep(0.27, DASH_DURATION, elapsed)
	var exit_speed := Input.get_axis("vikram_left", "vikram_right") * run_speed
	velocity.x = lerpf(burst_speed, exit_speed, recovery)
	var fall_multiplier := 1.4 if velocity.y > 0 else 1.0
	var apex := 0.65 if absf(velocity.y) < 35 and Input.is_action_pressed("vikram_jump") else 1.0
	velocity.y = minf(velocity.y + gravity * fall_multiplier * apex * delta, 470)
	var landing_from_dash := use_vikram_jump_cues and not is_on_floor() and velocity.y > 0.0
	move_and_slide()
	if landing_from_dash and is_on_floor():
		_play_jump_cue(true)
	if _check_fall_boundary():
		return
	# The last recovery pose must finish; a separate physics timer must not cut it.
	dash_left = maxf(0.001, dash_left - delta)

func _check_fall_boundary() -> bool:
	var level := get_parent()
	if global_position.y <= respawn_y:
		if level.has_method("observe_player_fall"):
			level.observe_player_fall()
		return false
	if not level.has_method("present_player_fall") or not level.present_player_fall():
		respawn()
	return true

func _dash_is_invulnerable() -> bool:
	return dash_left > 0.0 and DASH_DURATION - dash_left < DASH_INVULNERABILITY

func _end_dash() -> void:
	if dash_left <= 0.0:
		return
	dash_left = 0.0
	velocity.x = clampf(velocity.x, -run_speed, run_speed)

func _make_dash_cue() -> AudioStreamWAV:
	return preload("res://assets/audio/combat/vikram_dash.wav")

func _update_skid(direction: float, previous_speed: float, was_grounded: bool) -> void:
	if not was_grounded or not is_on_floor() or absf(direction) <= 0.1 or attack_left > 0 or invulnerability > 0.72 or betal_transition:
		_clear_skid()
		return
	if _skid_direction * direction > 0.0:
		_clear_skid()
	if _skid_direction == 0.0:
		if previous_speed * direction >= 0.0 or absf(previous_speed) <= run_speed * SKID_MIN_SPEED_RATIO:
			return
		_skid_direction = signf(previous_speed)
	var outgoing_speed := velocity.x * _skid_direction
	# Start the contact pose near zero so the hold ends with the natural reversal.
	if _skid_frame < 0 and outgoing_speed > 0.0 and outgoing_speed <= acceleration * SKID_PLANT_WINDOW:
		_skid_frame = 2 if sprite.frame < 4 else 6
		dust_clock = 0.13
		burst(2, Color("b0ad8d"), _skid_direction)

func _clear_skid() -> void:
	if _skid_frame >= 0:
		sprite.speed_scale = 1.0
	_skid_direction = 0.0
	_skid_frame = -1

func _update_sprite_facing() -> void:
	sprite.flip_h = facing < 0

func _advance_jump_visual(delta: float) -> void:
	if _jump_visual == &"":
		return
	if betal_transition or hurt_motion > 0.0 or invulnerability > 0.72 or attack_left > 0.0:
		_jump_visual = &""
		return
	if is_on_floor():
		if _jump_visual_frame < 10:
			_jump_visual_frame = 10
			_jump_visual_time = 0.0
		elif _jump_visual_time >= JUMP_LAND_POSE_TIME:
			_jump_visual_time = 0.0
			_jump_visual_frame += 1
			if _jump_visual_frame >= 12:
				_jump_visual = &""
	elif velocity.y < 0.0:
		var rise_time := jump_speed / gravity
		_jump_visual_frame = mini(5, 1 + floori(_jump_visual_time / (rise_time / 5.0)))
	else:
		if _jump_visual_frame < 6:
			_jump_visual_time = 0.0
		var fall_time := jump_speed / (gravity * 1.2)
		_jump_visual_frame = mini(9, 6 + floori(_jump_visual_time / (fall_time / 4.0)))
	_jump_visual_time += delta

func _update_animation() -> void:
	if betal_transition or dash_left > 0.0:
		return
	_update_sprite_facing()
	var animation := "Idle"
	if hurt_motion > 0 or invulnerability > 0.72:
		animation = "Hit"
	elif attack_left > 0:
		animation = ("Recover%d" if recovering else "Attack%d") % attack_index
	elif _jump_visual != &"":
		# Physics selects the frame, so the apex and landing do not depend on clip playback time.
		if sprite.animation != _jump_visual:
			sprite.play(_jump_visual)
		sprite.speed_scale = 0.0
		sprite.set_frame_and_progress(_jump_visual_frame, 0.0)
		return
	elif not is_on_floor():
		animation = "Jump" if velocity.y < 0 else "Fall"
	elif _skid_direction != 0.0:
		animation = "Run"
		if velocity.x * _skid_direction <= 0.0:
			_clear_skid()
			sprite.stop()
		else:
			sprite.flip_h = _skid_direction < 0.0
	elif absf(velocity.x) > 8:
		animation = "Run"
	sprite.speed_scale = clampf(absf(velocity.x) / run_speed, 0.7, 1.5) if animation == "Run" else 1.0
	if _skid_frame >= 0:
		sprite.speed_scale = 0.0
	sprite.play(animation)
	if _skid_frame >= 0:
		sprite.set_frame_and_progress(_skid_frame, 0.0)
	sprite.modulate.a = 0.55 if invulnerability > 0 and sin(invulnerability * 55) > 0 else 1.0

func _start_attack(index: int) -> void:
	_input_devices.pulse("swing")
	if carrying_betal or betal_transition or hurt_motion > 0 or dash_left > 0.0:
		return
	_clear_skid()
	attack_index = index
	attack_left = 7.0 / (16.0 if index == 1 else 17.0)
	recovering = false
	combo_queued = false
	hit_done = false
	struck.clear()
	sprite.stop()
	sprite.play("Attack%d" % index)
	if is_on_floor():
		velocity.x = 0.0
	_play_sound("sword", -8)
	# Suppress the generic arc when the sword is already lined up for a clang.
	for deflector in get_tree().get_nodes_in_group(&"sword_deflectors"):
		for blade: Array in MONUMENT_BLADE_PATHS[index - 1]:
			if deflector.blade_contact(global_position, facing, blade) != null:
				return
	effects.append({"kind": "slash", "pos": global_position + Vector2(facing * 8, -18), "life": 0.20, "max": 0.20, "face": facing})

func sword_parry_active() -> bool:
	return control_enabled and not carrying_betal and attack_left > 0 and not recovering and sprite.animation in [&"Attack1", &"Attack2"] and sprite.frame >= 2 and sprite.frame <= 5

func sword_parry_rect() -> Rect2:
	return Rect2(global_position + Vector2(5 if facing > 0 else -49, -41), Vector2(44, 38))

func sword_sweep_rect() -> Rect2:
	# Sheet coordinates relative to the feet (81, 101). Windup is inactive;
	# the rear arc and follow-through become live only as the blade reaches them.
	var sweep := Rect2(4, -43, 48, 40)
	if attack_index == 1 and sprite.frame in [1, 2, 3]:
		sweep = Rect2(-62, -50, 66, 47)
	elif attack_index == 2:
		match sprite.frame:
			2: sweep = Rect2(-59, -61, 114, 61)
			3: sweep = Rect2(-55, -61, 58, 61)
			4: sweep = Rect2(-68, -70, 119, 70)
			5: sweep = Rect2(-53, -61, 63, 61)
			6: sweep = Rect2(-77, -77, 119, 77)
	if facing < 0:
		sweep.position.x = -sweep.end.x
	return sweep

func _check_monument_contact() -> void:
	var blade: Array = MONUMENT_BLADE_PATHS[attack_index - 1][sprite.frame]
	if blade.is_empty():
		return
	var blade_origin := sprite.global_position + Vector2(0, 101)
	for deflector in get_tree().get_nodes_in_group(&"sword_deflectors"):
		if deflector in struck:
			continue
		var point: Variant = deflector.blade_contact(blade_origin, facing, blade)
		if point == null:
			continue
		struck.append(deflector)
		var side := signf(deflector.global_position.x - global_position.x)
		if side == 0.0:
			side = facing
		_clear_slash_effects()
		deflector.deflect_sword(point, side)
		_input_devices.pulse("hit")
		velocity = Vector2(-side * 88.0, -24.0)
		_monument_recoil_left = 0.16

func _sword_query(sweep: Rect2 = Rect2()) -> void:
	if carrying_betal:
		return
	var query := PhysicsShapeQueryParameters2D.new()
	var box := RectangleShape2D.new()
	if sweep.size == Vector2.ZERO:
		sweep = Rect2(Vector2(facing * 28 - 24, -43), Vector2(48, 40))
	box.size = sweep.size
	query.shape = box
	query.transform = Transform2D(0, global_position + sweep.get_center())
	query.collision_mask = 4
	query.collide_with_areas = true
	query.exclude = [get_rid()]
	for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query):
		var target: Node = result.collider
		if target in struck:
			continue
		struck.append(target)
		if target.has_method("take_damage"):
			var away := signf((target as Node2D).global_position.x - global_position.x)
			target.take_damage(sword_damage, Vector2((away if away != 0 else facing) * 100, -50))
		_input_devices.pulse("hit")
		sword_hit.emit(target)
		if not target.is_in_group(&"forest_breakable_props"):
			sword_impact_sound.play()
		impact.emit(1.4)

func receive_pushback(impulse: Vector2, duration: float = 0.38) -> void:
	# Physical repulsion is independent of damage immunity and costs no health.
	if not control_enabled or _dash_is_invulnerable():
		return
	_end_dash()
	attack_left = 0
	recovering = false
	combo_queued = false
	jump_buffer = 0
	coyote = 0
	velocity = impulse
	hurt_motion = duration
	impact_pause = 0.025
	sprite.play("Hit")
	impact.emit(1.8)

func take_damage(amount: int = 1, knockback: Vector2 = Vector2.ZERO, heavy_recoil: bool = true) -> void:
	if invulnerability > 0 or _dash_is_invulnerable() or _failure_locked():
		return
	_end_dash()
	invulnerability = 1.0
	attack_left = 0
	recovering = false
	combo_queued = false
	_clear_skid()
	velocity = knockback
	hurt_motion = 0.44 if amount >= 2 and heavy_recoil else 0.28
	jump_buffer = 0
	coyote = 0
	if amount >= 2 and heavy_recoil and absf(velocity.x) > 0:
		velocity.x = signf(velocity.x) * maxf(absf(velocity.x), 310.0)
	sprite.play("Hit")
	_input_devices.pulse("hurt")
	damaged.emit(amount)
	impact.emit(2.0)

func _failure_locked() -> bool:
	var failure := get_node_or_null("/root/FailureController")
	return failure != null and failure.owns_gameplay()

func respawn(play_death_rumble: bool = true) -> void:
	var failure := get_node_or_null("/root/FailureController")
	if failure != null:
		failure.discard_fall(self)
	if play_death_rumble and not has_method("begin_guardian_block"):
		preload("res://scripts/combat_audio.gd").play_death(self)
	if play_death_rumble and not has_method("begin_guardian_block"):
		_input_devices.pulse("death")
	_end_dash()
	_dash_requested = false
	_dash_cooldown = 0.0
	_air_dash_spent = false
	_jump_visual = &""
	_clear_skid()
	fell.emit()
	global_position = spawn_point
	velocity = Vector2.ZERO
	attack_left = 0
	recovering = false
	jump_buffer = 0
	coyote = 0
	combo_queued = false
	invulnerability = 0.8
	hurt_motion = 0.0
	impact_pause = 0.0
	impact.emit(1.0)

func _align_feet() -> void:
	# Keep each grounded frame's actual sole at the physics body's foot.
	var bottom := 101.0
	if sprite.animation == &"Run":
		bottom = [101.0, 100.0, 101.0, 101.0, 101.0, 101.0, 99.0, 101.0][sprite.frame]
	elif sprite.animation == &"Dash":
		bottom = [100.0, 101.0, 102.0, 101.0, 102.0, 102.0, 101.0, 101.0][sprite.frame]
	sprite.position.y = -bottom + sprite_ground_offset
	if attack_left > 0 and not recovering and sprite.animation == StringName("Attack%d" % attack_index):
		var contact_frame := 1 if attack_index == 1 else 2
		if sprite.frame >= contact_frame:
			hit_done = true
			_check_monument_contact()
			_sword_query(sword_sweep_rect())

func _setup_footsteps() -> void:
	footstep_sound.name = "Footsteps"
	footstep_sound.stream = WOOD_FOOTSTEP if wood_footsteps else GRASS_FOOTSTEP
	footstep_sound.volume_db = -15.0
	add_child(footstep_sound)

func _on_movement_frame_changed() -> void:
	if sprite.animation not in [&"Run", &"run"] or sprite.frame not in [1, 5]:
		return
	if not is_on_floor() or absf(velocity.x) < 8.0 or attack_left > 0.0 or hurt_motion > 0.0:
		return
	var surface := _movement_surface_underfoot()
	if surface == &"wood":
		footstep_sound.stream = WOOD_FOOTSTEP
	elif surface == &"stone" and quiet_stone_footsteps:
		footstep_sound.stream = STONE_FOOTSTEP
		footstep_sound.volume_db = stone_step_volume_db
		preload("res://scripts/combat_audio.gd").refresh_route(footstep_sound)
		footstep_sound.play()
		return
	elif surface == &"grass":
		footstep_sound.stream = GRASS_FOOTSTEP
	else:
		return
	footstep_sound.volume_db = -15.0
	preload("res://scripts/combat_audio.gd").refresh_route(footstep_sound)
	footstep_sound.play()

func _movement_surface_underfoot() -> StringName:
	if wood_footsteps and not quiet_stone_footsteps:
		return &"wood"
	for index in get_slide_collision_count():
		var contact := get_slide_collision(index)
		if contact.get_normal().y > -0.5:
			continue
		var collider := contact.get_collider() as Node
		if collider == null:
			continue
		var path := str(collider.get_path()).to_lower()
		var label := str(collider.name).to_lower()
		if collider is CollisionObject2D and collider.get_parent() is Node:
			label += "/" + str(collider.get_parent().name).to_lower()
		var surface := str(collider.get_meta("footstep_surface", "")).to_lower()
		if surface == "wood" or "bridge" in path or "bridge" in label or "ledge" in label or "wood" in label:
			return &"wood"
		if quiet_stone_footsteps:
			return &"stone"
		if surface == "grass" or "grass" in label or "terraincollision" in path:
			return &"grass"
	return &"stone" if quiet_stone_footsteps else &""

func _on_animation_finished() -> void:
	if sprite.animation == &"Dash" and dash_left > 0.0:
		_end_dash()
		_update_animation()
		return
	if carrying_betal:
		return
	if attack_left <= 0:
		return
	if not recovering:
		if combo_queued:
			_start_attack(2 if attack_index == 1 else 1)
		else:
			recovering = true
			sprite.play("Recover%d" % attack_index)
	elif combo_queued:
		_start_attack(1)
	else:
		attack_left = 0
		recovering = false
		_update_animation()

func set_carrying_betal(enabled: bool) -> void:
	if carrying_betal == enabled:
		return
	_dash_requested = false
	_end_dash()
	_clear_skid()
	attack_left = 0
	attack_index = 0
	recovering = false
	combo_queued = false
	hit_done = false
	struck.clear()
	_clear_slash_effects()
	sprite.play("Idle")
	_jump_visual = &""
	carrying_betal = enabled
	sprite.sprite_frames = carry_frames if enabled else normal_frames
	_align_feet()
	_update_animation()

func _clear_slash_effects() -> void:
	for index: int in range(effects.size()-1,-1,-1):
		if effects[index].kind == "slash":
			effects.remove_at(index)
	queue_redraw()

func betal_release_point() -> Vector2:
	# Betal's torso in the last dismount cell, relative to Vikram's feet.
	return global_position + Vector2(-20 * facing, -53 + sprite_ground_offset)

func play_betal_transition(mounting: bool) -> void:
	var restore_controls: bool = control_enabled
	control_enabled = false
	velocity = Vector2.ZERO
	_clear_skid()
	set_carrying_betal(true)
	betal_transition = true
	sprite.flip_h = facing < 0
	sprite.speed_scale = 1.0
	sprite.modulate.a = 1.0
	sprite.play(&"Mount" if mounting else &"Dismount")
	await sprite.animation_finished
	betal_transition = false
	set_carrying_betal(mounting)
	sprite.play("Idle")
	control_enabled = restore_controls

func snap_visual_to_pixels(pixel_scale: float) -> void:
	_align_feet()
	var foot_offset := sprite.position.y
	# Snap the rendered sprite, leaving the physics body's continuous movement intact.
	sprite.position.x = roundf(global_position.x * pixel_scale) / pixel_scale - global_position.x
	sprite.position.y = roundf((global_position.y + foot_offset) * pixel_scale) / pixel_scale - global_position.y

func burst(count: int, tint: Color, skid_direction: float = 0.0) -> void:
	for i: int in range(count):
		var lifetime := rng.randf_range(0.18, 0.38)
		var offset_x := rng.randf_range(-5, 5)
		var speed_x := rng.randf_range(-35, 35) - velocity.x * 0.1
		var speed_y := rng.randf_range(-38, -12)
		if skid_direction != 0.0:
			offset_x = SKID_CONTACT_X * skid_direction + offset_x * 0.4
			speed_x = (24.0 + absf(speed_x) * 0.6) * skid_direction
			speed_y *= 0.55
		effects.append({"kind": "dust", "pos": global_position + Vector2(offset_x, -2), "vel": Vector2(speed_x, speed_y), "life": lifetime, "max": lifetime, "color": tint})

func _update_effects(delta: float) -> void:
	for i: int in range(effects.size() - 1, -1, -1):
		effects[i].life -= delta
		if effects[i].life <= 0:
			effects.remove_at(i)
		elif effects[i].kind == "dust":
			effects[i].pos += effects[i].vel * delta
			effects[i].vel.y += 85 * delta
	queue_redraw()

func _draw() -> void:
	for effect: Dictionary in effects:
		var alpha: float = effect.life / effect.max
		var at := to_local(effect.pos)
		if effect.kind == "dust":
			var tint: Color = effect.color
			tint.a = alpha * 0.65
			draw_rect(Rect2(at, Vector2.ONE * (1 + alpha)), tint)
		elif effect.kind == "slash":
			var center: float = 0.0 if effect.face > 0 else PI
			draw_arc(at, 23, center - 1.0, center + 1.0, 14, Color(1, 0.83, 0.48, alpha * 0.8), 1.3, true)

func _play_jump_cue(landing: bool) -> void:
	if use_vikram_jump_cues:
		_jump_sound.stream = _jump_sound.CLIP if landing else VIKRAM_TAKEOFF_CLIP
		_jump_sound.volume_db = -8.0 if landing else -21.0
	_jump_sound.play()

func _play_sound(cue: String, volume: float) -> void:
	if cue == "sword":
		sound.stream = preload("res://assets/audio/combat/vikram_sword_hit.wav")
		sound.volume_db = volume + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
		sound.bus = preload("res://scripts/combat_audio.gd").bus()
		sound.pitch_scale = 1.0
		preload("res://scripts/combat_audio.gd").refresh_route(sound)
		sound.play()
		return
	sound.bus = &"Master"
	sound.stream = load("res://assets/vikram/%s.wav" % cue)
	sound.volume_db = volume
	sound.pitch_scale = rng.randf_range(0.94, 1.06)
	preload("res://scripts/combat_audio.gd").refresh_route(sound)
	sound.play()

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
