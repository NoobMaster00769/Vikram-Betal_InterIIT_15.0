extends Node2D

@export var guardian_name: String = "Guardian"
@export var challenge_index: int = 0
@export_range(0.05, 0.8, 0.01) var attack_windup: float = 0.16
@export var attack_sound: AudioStream
@export var attack_sound_frame: int = 3
var _attack_audio := AudioStreamPlayer2D.new()
var _attack_sound_played := false
var cleared: bool = false
@onready var sprite: AnimatedSprite2D = $Sprite

func _ready() -> void:
	_attack_audio.name = "AttackSound"
	_attack_audio.stream = attack_sound
	_attack_audio.volume_db = 4.0 + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
	_attack_audio.bus = preload("res://scripts/combat_audio.gd").bus()
	_attack_audio.max_distance = 2000.0
	_attack_audio.attenuation = 0.0
	add_child(_attack_audio)
	sprite.frame_changed.connect(_play_attack_sound_on_frame)
	sprite.animation_finished.connect(_return_to_idle)

func attack() -> void:
	_attack_audio.stop()
	_attack_sound_played = false
	sprite.stop()
	sprite.play("attack")
	_play_attack_sound_on_frame()

func _play_attack_sound_on_frame() -> void:
	if attack_sound == null or _attack_sound_played or sprite.animation != &"attack" or sprite.frame < attack_sound_frame:
		return
	_attack_sound_played = true
	_attack_audio.play()

func face_toward(world_x: float) -> void:
	# Mirror about the feet, including the sheet's off-centre artwork.
	# flip_h alone would reflect around the full padded frame's centre.
	var distance := world_x - global_position.x
	if absf(distance) > 2 and signf(global_transform.x.x) != signf(distance):
		transform = transform.scaled_local(Vector2(-1, 1))

func _return_to_idle() -> void:
	sprite.play("idle")

func allow_passage() -> void:
	_attack_audio.stop()
	cleared = true
	# The guardian remains in the world, at rest, after granting passage.
	sprite.play("idle")
