extends Node2D
## Supplied pixel animations follow their own mountain parallax layers.
var storm_sprites: Array[AnimatedSprite2D] = []
var motion_enabled: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for child in find_children("*", "AnimatedSprite2D", true, false):
		var sprite := child as AnimatedSprite2D
		sprite.play("storm")
		sprite.frame = (storm_sprites.size() * 5) % sprite.sprite_frames.get_frame_count("storm")
		storm_sprites.append(sprite)
	_set_motion(_wants_motion())

func _wants_motion() -> bool:
	var preferences := get_node_or_null("/root/Preferences")
	return preferences == null or not bool(preferences.values.get("reduced_motion", false))

func _set_motion(enabled: bool) -> void:
	motion_enabled = enabled
	for sprite in storm_sprites:
		sprite.visible = enabled
		if enabled:
			sprite.play("storm")
		else:
			sprite.pause()

func _process(_delta: float) -> void:
	var enabled := _wants_motion()
	if enabled != motion_enabled:
		_set_motion(enabled)
