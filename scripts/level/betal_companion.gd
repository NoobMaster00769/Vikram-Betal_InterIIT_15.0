extends Node2D
## After the reveal Betal leads toward the bridge; in battle he waits at the entry.
var follow_target: CharacterBody2D
var guiding := false
var guide_destination := Vector2.ZERO
const GUIDE_LEAD := 96.0
const GUIDE_SPEED := 145.0
var hover_anchor := Vector2.ZERO
var clock := 0.0
var sprite := AnimatedSprite2D.new()

func _ready() -> void:
	z_index = 9
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = hover_anchor
	sprite.centered = false
	sprite.position = Vector2(-83, -84) * 0.75
	sprite.scale = Vector2.ONE * 0.75
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("hover")
	frames.set_animation_speed("hover", 6)
	frames.set_animation_loop("hover", true)
	for index: int in range(8):
		var texture := AtlasTexture.new()
		texture.atlas = preload("res://assets/betal/Betaal-Flying-Away.png")
		texture.region = Rect2(index * 162, 0, 162, 162)
		frames.add_frame("hover", texture)
	sprite.sprite_frames = frames
	add_child(sprite)
	sprite.play("hover")

func guide_to(destination: Vector2) -> void:
	guide_destination = destination
	guiding = true

func _process(delta: float) -> void:
	var preferences := get_node_or_null("/root/Preferences")
	var reduced: bool = preferences != null and bool(preferences.values.get("reduced_motion", false))
	if is_instance_valid(follow_target):
		if guiding:
			# Advance only a visible distance ahead, then wait for Vikram to follow.
			# Facing the other way must not turn Betal back toward the tree.
			var direction := signf(guide_destination.x - follow_target.position.x)
			var lead_x := follow_target.position.x + direction * minf(GUIDE_LEAD, absf(guide_destination.x - follow_target.position.x))
			var desired := Vector2(lead_x, guide_destination.y - 64)
			hover_anchor = hover_anchor.move_toward(desired, GUIDE_SPEED * delta)
			if direction != 0:
				sprite.flip_h = direction < 0
		else:
			var desired := follow_target.position + Vector2(-28 * follow_target.facing, -64)
			hover_anchor = desired if reduced else hover_anchor.lerp(desired, 1.0 - exp(-delta * 7))
			sprite.flip_h = follow_target.facing < 0
		sprite.position.x = (-79 if sprite.flip_h else -83) * 0.75
	if reduced:
		sprite.pause()
		position = hover_anchor
	else:
		clock += delta
		if not sprite.is_playing():
			sprite.play("hover")
		position = hover_anchor + Vector2(0, sin(clock * 2) * 2.5)
