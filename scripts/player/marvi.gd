extends "res://scripts/player/vikram.gd"
## Marvi movement, jump voice and capture voice use the shared movement controller.
signal retry_requested
const JUMP_VOICE := preload("res://assets/audio/castle/marvi_jump.wav")
const CAUGHT_VOICE := preload("res://assets/audio/castle/marvi_caught_groan.wav")
var _voice := AudioStreamPlayer.new()
var _alert_voice := AudioStreamPlayer.new()
var _guard_alert_active := false
var hidden_in_cover: bool = false
var sneaking: bool = false
var action_left: float = 0.0
var caught_animation: bool = false
var action_clip: StringName = &"push_start"
var takedown_target: CharacterBody2D
var takedown_contact: bool = false

func _ready() -> void:
	dash_enabled = false
	_skid_enabled = false
	spawn_point = global_position
	add_to_group("player")
	# Visuals, collision and animation resources are authored in Marvi.tscn.
	sprite.free()
	sound.free()
	sprite = $Animation
	sound = $Sound
	add_child(_voice)
	_alert_voice.name = "GuardAlertVoice"
	_alert_voice.stream = CAUGHT_VOICE
	_alert_voice.volume_db = -8.0
	add_child(_alert_voice)
	quiet_stone_footsteps = true
	var listener := AudioListener2D.new()
	add_child(listener)
	listener.make_current()
	_setup_footsteps()
	sprite.frame_changed.connect(_on_movement_frame_changed)
	sprite.play("idle")
	facing = 1
	rng.seed = 93

func _physics_process(delta: float) -> void:
	sneaking = Input.is_action_pressed("player_sneak")
	if hidden_in_cover and (Input.get_axis("vikram_left","vikram_right") != 0 or Input.is_action_just_pressed("vikram_jump")):
		set_hidden(false)
	action_left = maxf(0,action_left-delta) if not caught_animation else 10.0
	if is_instance_valid(takedown_target) and not takedown_contact and action_left <= 0.30:
		takedown_contact = true
		_input_devices.pulse("hit")
		takedown_target.knock_down()
	if action_left <= 0:
		takedown_target = null
	control_enabled = not hidden_in_cover and action_left <= 0
	var saved_speed := run_speed
	if sneaking:
		run_speed = 46.0
	super._physics_process(delta)
	run_speed = saved_speed
	if action_left > 0 and sprite.animation != action_clip:
		sprite.play(action_clip)

func _update_animation() -> void:
	sprite.flip_h = facing < 0
	sprite.modulate = Color(0.58,0.70,0.75,0.48) if hidden_in_cover else Color.WHITE
	var clip := "idle"
	if not is_on_floor():
		clip = "jump" if velocity.y < 0 else "fall"
	elif absf(velocity.x) > 8:
		clip = "run"
	sprite.speed_scale = 0.55 if sneaking and clip == "run" else 1.0
	sprite.play(clip)

func _start_attack(_index: int) -> void:
	pass

func _align_feet() -> void:
	sprite.position = Vector2.ZERO

func set_hidden(value: bool) -> void:
	hidden_in_cover = value
	z_index = 5 if value else 7
	velocity = Vector2.ZERO
	control_enabled = not value
	_update_animation()

func perform_interaction(direction: float) -> void:
	set_hidden(false)
	facing = direction
	action_clip = &"push_start"
	action_left = 0.38
	velocity = Vector2.ZERO
	sprite.speed_scale = 1.0
	sprite.flip_h = facing < 0
	sprite.play(action_clip)

func play_caught() -> void:
	if caught_animation:
		return
	# Preserve the alert's playback position when detection becomes capture.
	set_guard_alert_voice(true)
	_voice.stop()
	set_hidden(false)
	_input_devices.pulse("hurt")
	caught_animation = true
	takedown_target = null
	action_clip = &"caught"
	action_left = 10.0
	velocity = Vector2.ZERO
	sprite.speed_scale = 1
	sprite.play(action_clip)

func perform_takedown(guard: CharacterBody2D) -> void:
	perform_interaction(signf(guard.global_position.x-global_position.x))
	action_clip = &"back_attack"
	action_left = 8.0/14.0
	takedown_target = guard
	takedown_contact = false
	guard.turn_wait = action_left+0.1
	sprite.play(action_clip)

func respawn() -> void:
	retry_requested.emit()

func set_guard_alert_voice(active: bool) -> void:
	if caught_animation or active == _guard_alert_active:
		return
	_guard_alert_active = active
	if active:
		_alert_voice.play()
	else:
		_alert_voice.stop()

func reset_guard_alert_voice() -> void:
	_guard_alert_active = false
	_alert_voice.stop()

func _draw() -> void:
	draw_set_transform(Vector2(0,-1),0,Vector2(1,0.24))
	draw_circle(Vector2.ZERO,8,Color(0.02,0.02,0.04,0.25))
	draw_set_transform(Vector2.ZERO)
	super._draw()

func _play_sound(cue: String, volume: float) -> void:
	if cue == "jump":
		_voice.stream = JUMP_VOICE
		_voice.volume_db = -8.0
		_voice.play()
	elif cue == "land":
		# Marvi uses the supplied jump clip without the old synthetic landing cue.
		return
	else:
		super._play_sound(cue, volume)
