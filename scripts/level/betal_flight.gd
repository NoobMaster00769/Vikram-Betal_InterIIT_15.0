extends Node2D
signal arrived
signal left_screen
var track_departure := false
var departure_visible := false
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
	track_departure = departure_arc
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

func _process(_delta: float) -> void:
	if not track_departure or sprite == null:
		return
	var frame := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var bounds: Rect2 = sprite.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, frame.get_size())
	var on_screen := get_viewport_rect().intersects(bounds)
	if departure_visible and not on_screen:
		track_departure = false
		left_screen.emit()
	departure_visible = on_screen
