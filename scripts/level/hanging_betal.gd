extends Node2D
## The root is the rope attachment; every pose rotates around that fixed point.
@export_range(0,5,.1) var sway_degrees: float = 1.6
@export_range(1,12,.1) var sway_period: float = 4.8
var clock: float = 0.0
@onready var sprite: AnimatedSprite2D = $Animation

func _process(delta: float) -> void:
	if bool(Preferences.values.get("reduced_motion",false)):
		rotation_degrees = 0
		sprite.pause()
		return
	if not sprite.is_playing():
		sprite.play("hanging")
	clock += delta
	rotation_degrees = sin(clock*TAU/sway_period)*sway_degrees
