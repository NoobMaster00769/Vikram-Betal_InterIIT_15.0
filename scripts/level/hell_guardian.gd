extends Node2D

@export var guardian_name: String = "Guardian"
@export var challenge_index: int = 0
@export_range(0.05, 0.8, 0.01) var attack_windup: float = 0.16
var cleared: bool = false
@onready var sprite: AnimatedSprite2D = $Sprite

func _ready() -> void:
	sprite.animation_finished.connect(_return_to_idle)

func attack() -> void:
	sprite.stop()
	sprite.play("attack")

func face_toward(world_x: float) -> void:
	# Mirror about the feet, including the sheet's off-centre artwork.
	# flip_h alone would reflect around the full padded frame's centre.
	if absf(world_x - global_position.x) > 2:
		scale.x = absf(scale.x) * (1.0 if world_x > global_position.x else -1.0)

func _return_to_idle() -> void:
	sprite.play("idle")

func allow_passage() -> void:
	cleared = true
	# The guardian remains in the world, at rest, after granting passage.
	sprite.play("idle")
