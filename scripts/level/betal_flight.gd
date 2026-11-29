extends Node2D
signal arrived
var sprite: AnimatedSprite2D

func _ready() -> void:
	z_index = 8
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite = AnimatedSprite2D.new()
	sprite.centered = false
	sprite.position = Vector2(-88,-84)
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("flight")
	frames.set_animation_speed("flight",12)
	var sheet: Texture2D = preload("res://assets/betal/Betaal-Flying-Away.png")
	for index: int in range(8):
		var texture: AtlasTexture = AtlasTexture.new()
		texture.atlas = sheet
		texture.region = Rect2(index*162,0,162,162)
		frames.add_frame("flight",texture)
	sprite.sprite_frames = frames
	add_child(sprite)
	sprite.play("flight")

func fly_to(from: Vector2, destination: Vector2, departure_arc: bool = true) -> void:
	global_position = from
	sprite.flip_h = destination.x < from.x
	sprite.position.x = -74 if sprite.flip_h else -88
	var reduced: bool = bool(Preferences.values.get("reduced_motion",false))
	var travel: Tween = create_tween()
	if not reduced and departure_arc:
		travel.tween_property(self,"global_position",from+Vector2(120,-90),.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var duration: float = .8 if reduced else 2.0
	if not departure_arc:
		duration = clampf(from.distance_to(destination)/180.0,.25,.6)
	travel.tween_property(self,"global_position",destination,duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	travel.tween_callback(func() -> void:
		hide()
		arrived.emit()
		queue_free()
	)
