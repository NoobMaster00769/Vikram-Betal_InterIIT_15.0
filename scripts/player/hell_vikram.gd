extends "res://scripts/player/vikram.gd"
## Hell-only appearance. The shared controller still owns physics, combos,
## attack windows, collision shapes, input and sound.
const SHEETS: String = "res://assets/vikram/cream_sash/"
const ART_SCALE: float = 0.64
var cream_ready: bool = false

func _ready() -> void:
	super._ready()
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	_add_sheet(frames, "Idle", "Idle", [0, 1, 2, 3, 4, 5], 8, true)
	_add_sheet(frames, "Run", "Run", [0, 1, 2, 3, 4, 5, 6, 7], 13, true)
	_add_sheet(frames, "Jump", "Jump", [3, 4, 5], 10, false)
	_add_sheet(frames, "Fall", "Jump", [6, 7, 8], 10, false)
	# Keep seven attack slots and the original contact frames (4 / 2).
	_add_sheet(frames, "Attack1", "Attack_1", [0, 0, 1, 1, 2, 3, 3], 16, false)
	_add_sheet(frames, "Attack2", "Attack_2", [0, 0, 1, 1, 2, 2, 2], 17, false)
	_add_sheet(frames, "Recover1", "Attack_1", [3, 1, 0], 15, false)
	frames.set_frame("Recover1", 2, frames.get_frame_texture("Recover1", 2), 1.3)
	_add_sheet(frames, "Recover2", "Attack_2", [2, 0], 15, false)
	frames.set_frame("Recover2", 1, frames.get_frame_texture("Recover2", 1), 1.3)
	_add_sheet(frames, "Hit", "Hurt", [0, 1, 2], 12, false)
	_add_sheet(frames, "Block", "Shield", [0, 1], 12, false)
	_add_sheet(frames, "Death", "Dead", [0, 1, 2], 10, false)
	normal_frames = frames
	cream_ready = true
	sprite.sprite_frames = frames
	sprite.scale = Vector2.ONE * ART_SCALE
	sprite.offset = Vector2(-64, 0)
	sprite.play("Idle")
	_align_feet()

func _add_sheet(frames: SpriteFrames, animation: String, file: String, indices: Array, fps: float, looped: bool) -> void:
	frames.add_animation(animation)
	frames.set_animation_loop(animation, looped)
	frames.set_animation_speed(animation, fps)
	var sheet: Texture2D = load(SHEETS + file + ".png")
	for index: int in indices:
		var texture: AtlasTexture = AtlasTexture.new()
		texture.atlas = sheet
		texture.region = Rect2(index * 128, 0, 128, 128)
		frames.add_frame(animation, texture)

func _align_feet() -> void:
	# Retain the shared controller's contact-frame callback.
	super._align_feet()
	if cream_ready:
		sprite.position = Vector2(0, -128 * ART_SCALE)

func begin_guardian_block(guardian_position: Vector2) -> void:
	facing = signf(guardian_position.x - global_position.x)
	sprite.flip_h = facing < 0
	sprite.speed_scale = 1
	sprite.stop()
	sprite.play("Block")
	_play_sound("land", -19)
	sound.pitch_scale = 0.9

func end_guardian_block() -> void:
	sprite.modulate = Color.WHITE
	_update_animation()
