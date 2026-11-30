extends CharacterBody2D
## Feet-rooted controller; all speeds are in world pixels per second.
signal impact(strength: float)
signal sword_hit(target: Node)
signal health_changed(current: int, capacity: int)

const HIT_STAGGER_DURATION := 0.13
const ATTACK_INPUT_BUFFER := 0.21
const SwordFrames = preload("res://scripts/player/vikram_sword_frames.gd")
const CLEAN_SWORD_SHADER = preload("res://scripts/player/vikram_clean_sword.gdshader")

@export var run_speed: float = 115.0
@export var acceleration: float = 1050.0
@export var braking: float = 1450.0
@export var jump_speed: float = 250.0
@export var gravity: float = 720.0
@export var coyote_time: float = 0.11
@export var jump_buffer_time: float = 0.14
@export var respawn_y: float = 350.0
@export var max_health: int = 20
var health: int
var facing: float = 1.0
var coyote: float = 0.0
var jump_buffer: float = 0.0
var attack_left: float = 0.0
var attack_index: int = 0
var recovering: bool = false
var combo_queued: bool = false
var hit_stagger_left := 0.0
var attack_input_left := 0.0
var invulnerability: float = 0.0
var spawn_point: Vector2
var control_enabled: bool = true
var carrying_betal: bool = false
var normal_frames: SpriteFrames
var carry_frames: SpriteFrames
var betal_transition: bool = false
var dust_clock: float = 0.0
var effects: Array[Dictionary] = []
var struck: Array[Node] = []
var sword_masks: Dictionary
var clean_sword_material := ShaderMaterial.new()
var sprite := AnimatedSprite2D.new()
var sound := AudioStreamPlayer.new()
var hit_sound := AudioStreamPlayer.new()
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	health = max_health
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
	clean_sword_material.shader = CLEAN_SWORD_SHADER
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for entry: Array in [["Idle", 10, 9.0, true], ["Run", 8, 13.0, true], ["Jump", 3, 10.0, false], ["Fall", 3, 10.0, false], ["Hit", 3, 12.0, false], ["Death", 7, 12.0, false]]:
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
	sword_masks = SwordFrames.add_attacks(frames)
	for index: int in [1, 2]:
		var recovery := StringName("Recover%d" % index)
		frames.add_animation(recovery)
		frames.set_animation_loop(recovery, false)
		frames.set_animation_speed(recovery, 15.0)
		frames.add_frame(recovery, frames.get_frame_texture(&"Attack1", 2))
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
	add_child(hit_sound)
	hit_sound.stream = preload("res://assets/demons/heavy_slicer/slash.wav")
	hit_sound.volume_db = -17.0
	sprite.frame_changed.connect(_align_feet)
	sprite.animation_changed.connect(_align_feet)
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("Idle")
	rng.seed = 47

func _physics_process(delta: float) -> void:
	_update_effects(delta)
	invulnerability = maxf(0, invulnerability - delta)
	attack_input_left = maxf(0.0, attack_input_left - delta)
	if health <= 0:
		velocity.x = move_toward(velocity.x, 0.0, braking * delta)
		velocity.y = minf(velocity.y + gravity * delta, 470.0)
		move_and_slide()
		return
	if not control_enabled:
		velocity = Vector2.ZERO
		attack_input_left = 0.0
		jump_buffer = 0.0
		return
	var grounded := is_on_floor()
	coyote = coyote_time if grounded else maxf(0, coyote - delta)
	jump_buffer = maxf(0, jump_buffer - delta)
	if Input.is_action_just_pressed("vikram_jump"):
		jump_buffer = jump_buffer_time + hit_stagger_left
	if not carrying_betal and Input.is_action_just_pressed("vikram_attack"):
		attack_input_left = ATTACK_INPUT_BUFFER
	if hit_stagger_left > 0.0:
		_move_after_hit(delta)
		return
	var direction := Input.get_axis("vikram_left", "vikram_right")
	if recovering and not combo_queued and attack_input_left <= 0.0:
		if absf(direction) > 0.1 or jump_buffer > 0.0:
			attack_left = 0.0
			recovering = false
	if absf(direction) > 0.1 and attack_left <= 0:
		facing = signf(direction)
	if not carrying_betal and attack_input_left > 0.0:
		attack_input_left = 0.0
		if attack_left <= 0:
			_start_attack(1)
		elif recovering:
			_start_attack(2 if attack_index == 1 else 1)
		else:
			combo_queued = true
	if jump_buffer > 0 and coyote > 0 and attack_left <= 0:
		velocity.y = -jump_speed
		jump_buffer = 0.0
		coyote = 0.0
		burst(7, Color("9ea38c"))
		_play_sound("jump", -21)
	if Input.is_action_just_released("vikram_jump") and velocity.y < -90:
		velocity.y *= 0.48
	var speed := run_speed
	var rate := acceleration if absf(direction) > 0.05 else braking
	if attack_left > 0:
		# Let the swing carry Vikram forward briefly while keeping the attack facing fixed.
		var lunge := (40.0 if attack_index == 2 else 34.0) if grounded and not recovering and sprite.frame <= 1 else 0.0
		velocity.x = facing * lunge
	else:
		velocity.x = move_toward(velocity.x, direction * speed, rate * (1.0 if grounded else 0.65) * delta)
	var fall_multiplier := 1.4 if velocity.y > 0 else 1.0
	var apex := 0.65 if absf(velocity.y) < 35 and Input.is_action_pressed("vikram_jump") else 1.0
	velocity.y = minf(velocity.y + gravity * fall_multiplier * apex * delta, 470)
	var fall_speed := velocity.y
	move_and_slide()
	if is_on_floor() and not grounded and fall_speed > 90:
		burst(clampi(int(fall_speed / 28), 5, 15), Color("b0ad8d"))
		impact.emit(clampf(fall_speed / 170, 0.5, 2.3))
		_play_sound("land", -19)
	if attack_left > 0:
		# Animation completion owns the state, never a competing duration timer.
		attack_left = maxf(0.001, attack_left - delta)
	dust_clock -= delta
	if is_on_floor() and absf(velocity.x) > 70 and dust_clock <= 0:
		dust_clock = 0.13
		burst(2, Color("8d977f"))
	_update_animation()
	_check_sword_contact()
	if global_position.y > respawn_y:
		respawn()

func _move_after_hit(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 560.0 * delta)
	velocity.y = minf(velocity.y + gravity * delta, 470.0)
	move_and_slide()
	_update_animation()
	hit_stagger_left = maxf(0.0, hit_stagger_left - delta)
	if global_position.y > respawn_y:
		respawn()

func _update_animation() -> void:
	if betal_transition:
		return
	sprite.flip_h = facing < 0
	var animation := "Idle"
	if hit_stagger_left > 0.0:
		animation = "Hit"
	elif attack_left > 0:
		animation = ("Recover%d" if recovering else "Attack%d") % attack_index
	elif not is_on_floor():
		animation = "Jump" if velocity.y < 0 else "Fall"
	elif absf(velocity.x) > 8:
		animation = "Run"
	if animation.begins_with("Attack"):
		sprite.speed_scale = 1.15
	elif animation.begins_with("Recover"):
		sprite.speed_scale = 1.62
	else:
		sprite.speed_scale = clampf(absf(velocity.x) / run_speed, 0.7, 1.5) if animation == "Run" else 1.0
	sprite.play(animation)
	sprite.material = clean_sword_material if attack_left > 0.0 else null
	sprite.modulate.a = 0.55 if invulnerability > 0 and sin(invulnerability * 55) > 0 else 1.0

func _start_attack(index: int) -> void:
	if carrying_betal or betal_transition:
		return
	attack_index = index
	var clip := StringName("Attack%d" % index)
	attack_left = float(sprite.sprite_frames.get_frame_count(clip)) / sprite.sprite_frames.get_animation_speed(clip)
	recovering = false
	combo_queued = false
	struck.clear()
	sprite.stop()
	sprite.play(clip)
	if is_on_floor():
		velocity.x = 0.0
	_play_sound("sword", -18)

func _check_sword_contact() -> void:
	if carrying_betal or recovering or attack_left <= 0.0 or not sword_masks.has(sprite.animation):
		return
	var pixels: PackedVector2Array = sword_masks[sprite.animation][sprite.frame]
	var world_pixels := PackedVector2Array()
	for pixel in pixels:
		var x := SwordFrames.CELL_SIZE.x - pixel.x if sprite.flip_h else pixel.x
		world_pixels.append(sprite.to_global(Vector2(x, pixel.y) + sprite.offset))
	for target in get_tree().get_nodes_in_group(&"vikram_sword_targets"):
		if target not in struck and target.blade_touches_sprite(world_pixels):
			_hit_with_sword(target)

func _hit_with_sword(target: Node2D) -> void:
	struck.append(target)
	var direction := signf(target.global_position.x - global_position.x)
	target.take_damage(1, Vector2((facing if direction == 0.0 else direction) * 140, -62))
	hit_sound.pitch_scale = rng.randf_range(0.87, 1.12)
	hit_sound.play()
	sword_hit.emit(target)
	impact.emit(2.9)

func take_damage(amount: int = 1, knockback: Vector2 = Vector2.ZERO) -> void:
	if invulnerability > 0 or health <= 0 or amount <= 0 or not control_enabled:
		return
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	invulnerability = 1.0
	attack_left = 0
	recovering = false
	combo_queued = false
	hit_stagger_left = HIT_STAGGER_DURATION
	velocity = knockback if not knockback.is_zero_approx() else Vector2(-facing * 76.0, -48.0)
	burst(5 + amount, Color("#e89670"))
	_play_sound("land", -16)
	impact.emit(2.5 + amount * 0.38)
	if health == 0:
		sprite.modulate.a = 1.0
		sprite.speed_scale = 1.0
		sprite.material = null
		sprite.play(&"Death")
	else:
		_update_animation()

func respawn() -> void:
	if health != max_health:
		health = max_health
		health_changed.emit(health, max_health)
	global_position = spawn_point
	velocity = Vector2.ZERO
	attack_left = 0
	recovering = false
	jump_buffer = 0
	coyote = 0
	combo_queued = false
	hit_stagger_left = 0.0
	attack_input_left = 0.0
	invulnerability = 0.8
	impact.emit(1.0)

func _align_feet() -> void:
	# Keep each grounded frame's actual sole at the physics body's foot.
	var bottom := 101.0
	if sprite.animation == &"Run":
		bottom = [101.0, 100.0, 101.0, 101.0, 101.0, 101.0, 99.0, 101.0][sprite.frame]
	sprite.position.y = -bottom

func _on_animation_finished() -> void:
	if sprite.animation == &"Death" and health <= 0:
		respawn()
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
	attack_left = 0
	attack_index = 0
	recovering = false
	combo_queued = false
	attack_input_left = 0.0
	struck.clear()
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

func burst(count: int, tint: Color) -> void:
	for i: int in range(count):
		var lifetime := rng.randf_range(0.18, 0.38)
		effects.append({"kind": "dust", "pos": global_position + Vector2(rng.randf_range(-5, 5), -2), "vel": Vector2(rng.randf_range(-35, 35) - velocity.x * 0.1, rng.randf_range(-38, -12)), "life": lifetime, "max": lifetime, "color": tint})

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

func _play_sound(cue: String, volume: float) -> void:
	sound.stream = load("res://assets/vikram/%s.wav" % cue)
	sound.volume_db = volume
	sound.pitch_scale = rng.randf_range(0.94, 1.06)
	sound.play()
