extends CharacterBody2D
## Feet-rooted controller; all speeds are in world pixels per second.
signal impact(strength: float)
signal sword_hit(target: Node)
signal damaged(amount: int)
signal fell

const SKID_MIN_SPEED_RATIO := 0.6
const SKID_PLANT_WINDOW := 0.05
const SKID_CONTACT_X := 10.0
const DASH_DURATION := 0.20
const DASH_COOLDOWN := 0.42
const DASH_GHOST_LIFE := 0.21
const DASH_TRAIL_COLOR := Color("75beb0")
const DASH_HIGHLIGHT := Color("f5dfae")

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
var impact_pause: float = 0.0
var spawn_point: Vector2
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
var rng := RandomNumberGenerator.new()
var _skid_enabled := true
var _skid_direction := 0.0
var _skid_frame := -1
var dash_left := 0.0
var _dash_requested := false
var _dash_cooldown := 0.0
var _air_dash_spent := false
var _dash_exit_y := 0.0
var _dash_trail_distance := 0.0
var _dash_reduced_motion := false
var _dash_cue: AudioStreamWAV
var _dash_sprite_scale := Vector2.ONE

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
	sprite.position = Vector2(0, -101)
	sprite.centered = false
	sprite.offset.x = -81
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for entry: Array in [["Idle", 10, 9.0, true], ["Run", 8, 13.0, true], ["Jump", 3, 10.0, false], ["Fall", 3, 10.0, false], ["Attack1", 7, 16.0, false], ["Attack2", 7, 17.0, false], ["Hit", 3, 12.0, false]]:
		var animation := StringName(entry[0])
		frames.add_animation(animation)
		frames.set_animation_speed(animation, entry[2])
		frames.set_animation_loop(animation, entry[3])
		var sheet_name: String = "Take hit" if animation == &"Hit" else String(animation)
		var sheet: Texture2D = load("res://assets/vikram/rajput/%s.png" % sheet_name)
		for i: int in range(entry[1]):
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(i * 162, 0, 162, 162)
			frames.add_frame(animation, frame)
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
	sprite.frame_changed.connect(_align_feet)
	sprite.animation_changed.connect(_align_feet)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("Idle")
	rng.seed = 47
	if dash_enabled:
		_dash_cue = _make_dash_cue()

func _unhandled_key_input(event: InputEvent) -> void:
	if not dash_enabled or not control_enabled or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_SHIFT and event.location == KEY_LOCATION_LEFT:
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
		velocity = Vector2.ZERO
		_clear_skid()
		return
	var grounded := is_on_floor()
	var direction := Input.get_axis("vikram_left", "vikram_right")
	if dash_left > 0.0:
		_move_dash(delta)
		return
	sprite.speed_scale = 1
	if grounded:
		_air_dash_spent = false
	if dash_requested and _dash_cooldown <= 0.0 and not _air_dash_spent and attack_left <= 0.0 and hurt_motion <= 0.0 and not carrying_betal and not betal_transition:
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
		velocity.y = -jump_speed
		jump_buffer = 0.0
		coyote = 0.0
		burst(7, Color("9ea38c"))
		_play_sound("jump", -21)
	if Input.is_action_just_released("vikram_jump") and velocity.y < -90 and hurt_motion <= 0:
		velocity.y *= 0.48
	var speed := run_speed
	var rate := acceleration if absf(direction) > 0.05 else braking
	var previous_speed := velocity.x
	if hurt_motion > 0:
		hurt_motion = maxf(0.0, hurt_motion - delta)
		velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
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
	if is_on_floor() and not grounded and fall_speed > 90:
		burst(clampi(int(fall_speed / 28), 5, 15), Color("b0ad8d"))
		impact.emit(clampf(fall_speed / 170, 0.5, 2.3))
		_play_sound("land", -19)
	if attack_left > 0:
		# Animation completion owns the state, never a competing duration timer.
		attack_left = maxf(0.001, attack_left - delta)
	dust_clock -= delta
	if _skid_direction == 0.0 and is_on_floor() and absf(velocity.x) > 70 and dust_clock <= 0:
		dust_clock = 0.13
		burst(2, Color("8d977f"))
	_update_animation()
	if global_position.y > respawn_y:
		respawn()

func _start_dash(direction: float, grounded: bool) -> void:
	if absf(direction) > 0.1:
		facing = signf(direction)
	_clear_skid()
	jump_buffer = 0.0
	coyote = 0.0
	dash_left = DASH_DURATION
	_dash_cooldown = DASH_COOLDOWN
	_air_dash_spent = not grounded
	_dash_exit_y = 0.0 if grounded else clampf(velocity.y, -90.0, 140.0)
	_dash_reduced_motion = Preferences.values.reduced_motion
	sprite.flip_h = facing < 0.0
	sprite.modulate.a = 1.0
	sprite.play(&"Run")
	sprite.set_frame_and_progress(3, 0.0)
	sprite.pause()
	_dash_sprite_scale = sprite.scale
	_dash_trail_distance = 0.0
	_add_dash_ghost(sprite.global_position, 1.0)
	if not _dash_reduced_motion:
		_dash_burst(global_position + Vector2(0, -9 if grounded else -24), -facing, true)
		if grounded:
			burst(7, Color("b0ad8d"), facing)
	sound.stream = _dash_cue
	sound.volume_db = -18.0
	sound.pitch_scale = 1.0
	sound.play()

func _move_dash(delta: float) -> void:
	var progress := 1.0 - dash_left / DASH_DURATION
	var ease_out := smoothstep(0.30, 1.0, progress)
	var stretch := 1.0 if _dash_reduced_motion else lerpf(1.13, 1.0, ease_out)
	sprite.scale = _dash_sprite_scale * Vector2(stretch, 1.0)
	var trail_start := sprite.global_position
	velocity = Vector2(facing * run_speed * lerpf(3.45, 1.0, ease_out), 0.0)
	move_and_slide()
	var trail_end := sprite.global_position
	var distance := trail_start.distance_to(trail_end)
	var spacing := 23.0 if _dash_reduced_motion else 9.0
	var sample_distance := spacing - _dash_trail_distance
	# Sample the actual path so the ghosts stay evenly spaced as the dash slows.
	while sample_distance <= distance:
		_add_dash_ghost(trail_start.lerp(trail_end, sample_distance / distance), stretch)
		sample_distance += spacing
	_dash_trail_distance = fposmod(_dash_trail_distance + distance, spacing)
	if global_position.y > respawn_y:
		respawn()
		return
	var hit_wall := is_on_wall() and get_wall_normal().x * facing < 0.0
	if dash_left <= delta + 0.0001 or hit_wall:
		if not _dash_reduced_motion:
			if hit_wall:
				_dash_burst(global_position + Vector2(6.0 * facing, -19), -facing, false)
			elif is_on_floor():
				burst(4, Color("b0ad8d"), facing)
		_end_dash()
		_update_animation()
	else:
		dash_left -= delta

func _end_dash() -> void:
	if dash_left <= 0.0:
		return
	dash_left = 0.0
	sprite.scale = _dash_sprite_scale
	velocity.x = clampf(velocity.x, -run_speed, run_speed)
	velocity.y = 0.0 if is_on_floor() else _dash_exit_y

func _add_dash_ghost(origin: Vector2, stretch: float) -> void:
	effects.append({"kind": "dash_ghost", "pos": origin, "life": DASH_GHOST_LIFE, "max": DASH_GHOST_LIFE,
		"face": facing, "stretch": stretch, "texture": sprite.sprite_frames.get_frame_texture(&"Run", 3), "quiet": _dash_reduced_motion})

func _dash_burst(origin: Vector2, direction: float, launching: bool) -> void:
	for i in range(5 if launching else 3):
		var life := rng.randf_range(0.12, 0.22)
		var speed := Vector2(direction * rng.randf_range(45.0, 125.0), rng.randf_range(-36.0, 12.0))
		effects.append({"kind": "dash_streak", "pos": origin + Vector2(0, -i * 3), "vel": speed,
			"life": life, "max": life, "face": direction, "length": rng.randf_range(9.0, 23.0)})

func _make_dash_cue() -> AudioStreamWAV:
	const MIX_RATE := 24000
	const SAMPLE_COUNT := 4320
	var noise := RandomNumberGenerator.new()
	noise.seed = 813
	var samples := PackedByteArray()
	samples.resize(SAMPLE_COUNT * 2)
	var filtered := 0.0
	for i in SAMPLE_COUNT:
		var progress := float(i) / SAMPLE_COUNT
		filtered = lerpf(filtered, noise.randf_range(-1.0, 1.0), lerpf(0.42, 0.12, progress))
		var envelope := smoothstep(0.0, 0.14, progress) * pow(1.0 - progress, 1.5)
		samples.encode_s16(i * 2, int(filtered * envelope * 24500))
	var cue := AudioStreamWAV.new()
	cue.format = AudioStreamWAV.FORMAT_16_BITS
	cue.mix_rate = MIX_RATE
	cue.data = samples
	return cue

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

func _update_animation() -> void:
	if betal_transition or dash_left > 0.0:
		return
	sprite.flip_h = facing < 0
	var animation := "Idle"
	if hurt_motion > 0 or invulnerability > 0.72:
		animation = "Hit"
	elif attack_left > 0:
		animation = ("Recover%d" if recovering else "Attack%d") % attack_index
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
	_play_sound("sword", -18)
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
		sword_hit.emit(target)
		impact.emit(1.4)

func receive_pushback(impulse: Vector2, duration: float = 0.38) -> void:
	# Physical repulsion is independent of damage immunity and costs no health.
	if not control_enabled or dash_left > 0.0:
		return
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
	if invulnerability > 0 or dash_left > 0.0:
		return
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
	damaged.emit(amount)
	impact.emit(2.0)

func respawn() -> void:
	_end_dash()
	_dash_requested = false
	_dash_cooldown = 0.0
	_air_dash_spent = false
	for i in range(effects.size() - 1, -1, -1):
		if effects[i].kind in ["dash_ghost", "dash_streak"]:
			effects.remove_at(i)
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
	sprite.position.y = -bottom
	if attack_left > 0 and not recovering and sprite.animation == StringName("Attack%d" % attack_index):
		var contact_frame := 1 if attack_index == 1 else 2
		if sprite.frame >= contact_frame:
			hit_done = true
			_sword_query(sword_sweep_rect())

func _on_animation_finished() -> void:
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
	for index: int in range(effects.size()-1,-1,-1):
		if effects[index].kind == "slash":
			effects.remove_at(index)
	sprite.play("Idle")
	carrying_betal = enabled
	sprite.sprite_frames = carry_frames if enabled else normal_frames
	_align_feet()
	_update_animation()

func betal_release_point() -> Vector2:
	# Betal's torso in the last dismount cell, relative to Vikram's feet.
	return global_position+Vector2(-20*facing,-53)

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
		elif effects[i].kind == "dash_streak":
			effects[i].pos += effects[i].vel * delta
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
		elif effect.kind == "dash_ghost":
			var texture: Texture2D = effect.texture
			var face: float = effect.face
			var tint := DASH_TRAIL_COLOR.lerp(DASH_HIGHLIGHT, smoothstep(0.62, 1.0, alpha))
			draw_set_transform(at, 0.0, Vector2(face * effect.stretch, 1.0))
			draw_texture_rect(texture, Rect2(Vector2(-81, 0), texture.get_size()), false, Color(tint, alpha * alpha * (0.24 if effect.quiet else 0.58)))
			draw_set_transform(Vector2.ZERO)
		elif effect.kind == "dash_streak":
			var length: float = effect.length * alpha
			var tail := at - Vector2(effect.face * length, 0)
			draw_colored_polygon(PackedVector2Array([tail, at + Vector2(0, -alpha), at + Vector2(effect.face * 2.0, 0), at + Vector2(0, alpha)]), Color(DASH_HIGHLIGHT, alpha * 0.75))

func _play_sound(cue: String, volume: float) -> void:
	sound.stream = load("res://assets/vikram/%s.wav" % cue)
	sound.volume_db = volume
	sound.pitch_scale = rng.randf_range(0.94, 1.06)
	sound.play()
