extends "res://scripts/player/vikram.gd"
## Hell-only appearance and noncombat movement for Nachiketa.
const SHEETS: String = "res://assets/vikram/cream_sash/"
# 2/3 sprite * 3/4 actor * 4x camera = exactly 2 screen pixels per texel
# at the authored viewport, instead of the previous uneven 1.92-pixel scale.
const ART_SCALE: float = 2.0 / 3.0
var cream_ready: bool = false
var left_frames: SpriteFrames
var guardian_knockback_left: float = 0.0
var guardian_knockback_braking: float = 900.0

func begin_guardian_knockback(push: Vector2, duration: float, braking: float) -> void:
	guardian_knockback_left = duration
	guardian_knockback_braking = braking
	control_enabled = false
	jump_buffer = 0.0
	coyote = 0.0
	velocity = push

func cancel_guardian_knockback() -> void:
	guardian_knockback_left = 0.0

func _physics_process(delta: float) -> void:
	if guardian_knockback_left <= 0:
		super._physics_process(delta)
		return
	if get_parent().juice.freeze_owned:
		return
	guardian_knockback_left = maxf(0, guardian_knockback_left - delta)
	_update_effects(delta)
	velocity.x = move_toward(velocity.x, 0.0, guardian_knockback_braking * delta)
	velocity.y = minf(velocity.y + gravity * 1.4 * delta, 470.0)
	move_and_slide()
	sprite.play("Block" if is_on_floor() else "Fall")

func _ready() -> void:
	dash_enabled = false
	_skid_enabled = false
	quiet_stone_footsteps = true
	# Stone source RMS is 20.4 dB below wood; compensate to match wood at -15 dB.
	stone_step_volume_db = 5.4
	super._ready()
	normal_frames = _build_frames(SHEETS)
	left_frames = _build_frames(SHEETS + "left/")
	cream_ready = true
	sprite.sprite_frames = left_frames if facing < 0 else normal_frames
	sprite.scale = Vector2.ONE * ART_SCALE
	sprite.offset = Vector2(-64, 0)
	sprite.play("Idle")
	_align_feet()

func _build_frames(sheet_dir: String) -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	_add_sheet(frames, sheet_dir, "Idle", "Idle", [0, 1, 2, 3, 4, 5], 8, true)
	_add_sheet(frames, sheet_dir, "Run", "Run", [0, 1, 2, 3, 4, 5, 6, 7], 13, true)
	_add_sheet(frames, sheet_dir, "Jump", "Jump", [3, 4, 5], 10, false)
	_add_sheet(frames, sheet_dir, "Fall", "Jump", [6, 7, 8], 10, false)
	# Keep seven attack slots and the original contact frames (4 / 2).
	_add_sheet(frames, sheet_dir, "Attack1", "Attack_1", [0, 0, 1, 1, 2, 3, 3], 16, false)
	_add_sheet(frames, sheet_dir, "Attack2", "Attack_2", [0, 0, 1, 1, 2, 2, 2], 17, false)
	_add_sheet(frames, sheet_dir, "Recover1", "Attack_1", [3, 1, 0], 15, false)
	frames.set_frame("Recover1", 2, frames.get_frame_texture("Recover1", 2), 1.3)
	_add_sheet(frames, sheet_dir, "Recover2", "Attack_2", [2, 0], 15, false)
	frames.set_frame("Recover2", 1, frames.get_frame_texture("Recover2", 1), 1.3)
	_add_sheet(frames, sheet_dir, "Hit", "Hurt", [0, 1, 2], 12, false)
	_add_sheet(frames, sheet_dir, "Block", "Shield", [0, 1], 12, false)
	_add_sheet(frames, sheet_dir, "Death", "Dead", [0, 1, 2], 10, false)
	_add_cream_jump_sheet(frames, sheet_dir, "JumpStanding", [0, 0, 1, 1, 2, 2, 3, 3, 4, 5])
	frames.add_frame("JumpStanding", frames.get_frame_texture("Idle", 0))
	frames.add_frame("JumpStanding", frames.get_frame_texture("Idle", 0))
	_add_cream_jump_sheet(frames, sheet_dir, "JumpRunning", [0, 0, 1, 1, 2, 2, 2, 3, 3, 4, 5])
	frames.add_frame("JumpRunning", frames.get_frame_texture("Run", 0))
	return frames

func _add_cream_jump_sheet(frames: SpriteFrames, sheet_dir: String, animation: String, indices: Array[int]) -> void:
	var sheet: Texture2D = load(sheet_dir + animation + ".tres")
	frames.add_animation(animation)
	frames.set_animation_loop(animation, false)
	for index in indices:
		var texture := AtlasTexture.new()
		texture.atlas = sheet
		texture.region = Rect2(index * 72, 0, 72, 80)
		# Restore the original 128 × 128 cell and its registration point.
		texture.margin = Rect2(28, 48, 56, 48)
		texture.filter_clip = true
		frames.add_frame(animation, texture)

func _add_sheet(frames: SpriteFrames, sheet_dir: String, animation: String, file: String, indices: Array, fps: float, looped: bool) -> void:
	frames.add_animation(animation)
	frames.set_animation_loop(animation, looped)
	frames.set_animation_speed(animation, fps)
	var sheet: Texture2D = load(sheet_dir + file + ".png")
	for index: int in indices:
		var texture: AtlasTexture = AtlasTexture.new()
		texture.atlas = sheet
		texture.region = Rect2(index * 128, 0, 128, 128)
		texture.filter_clip = true
		frames.add_frame(animation, texture)

func _update_sprite_facing() -> void:
	if not cream_ready or carrying_betal:
		super._update_sprite_facing()
		return
	sprite.flip_h = false
	var frames := left_frames if facing < 0 else normal_frames
	if sprite.sprite_frames == frames:
		return

	# Keep the current pose and timing when changing direction mid-animation.
	var animation := sprite.animation
	var frame := sprite.frame
	var progress := sprite.frame_progress
	var was_playing := sprite.is_playing()
	# Avoid firing frame-based footstep callbacks for the restored frame.
	sprite.set_block_signals(true)
	sprite.sprite_frames = frames
	sprite.animation = animation
	if was_playing:
		sprite.play()
	else:
		sprite.pause()
	sprite.set_frame_and_progress(frame, progress)
	sprite.set_block_signals(false)

func _start_attack(_index: int) -> void:
	# Nachiketa resolves the guardians' trials without punching.
	pass

func _align_feet() -> void:
	# Retain the shared controller's contact-frame callback.
	super._align_feet()
	if cream_ready:
		sprite.position = Vector2(0, -128 * ART_SCALE)

func begin_guardian_block(guardian_position: Vector2) -> void:
	_input_devices.pulse("parry", 0.75)
	facing = signf(guardian_position.x - global_position.x)
	_update_sprite_facing()
	sprite.speed_scale = 1
	sprite.stop()
	sprite.play("Block")
	_play_sound("land", -19)
	sound.pitch_scale = 0.9

func end_guardian_block() -> void:
	sprite.modulate = Color.WHITE
	_update_animation()
