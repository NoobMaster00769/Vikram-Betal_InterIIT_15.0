extends RefCounted

const CELL_SIZE := Vector2i(162, 162)
const CLIPS := {
	&"Attack1": [[3, 2, 0.85], [3, 7, 1.65], [1, 0, 0.65]],
	&"Attack2": [[1, 1, 0.55], [3, 3, 0.65], [3, 7, 1.65], [2, 5, 0.6]],
}
const BLADE_LIGHT := Color("#d2ddf7")
const BLADE_SHADE := Color("#7f89a0")

static func add_attacks(frames: SpriteFrames) -> Dictionary:
	var sheets := {
		1: preload("res://assets/vikram/rajput/Attack1.png"),
		2: preload("res://assets/vikram/rajput/Attack2.png"),
		3: preload("res://assets/vikram/rajput/Attack3.png"),
	}
	var images := {}
	var masks := {}
	for clip in CLIPS:
		frames.add_animation(clip)
		frames.set_animation_speed(clip, 18.0)
		frames.set_animation_loop(clip, false)
		var clip_masks: Array[PackedVector2Array] = []
		for pose in CLIPS[clip]:
			var texture: Texture2D = sheets[pose[0]]
			var region := Rect2i(Vector2i(pose[1] * CELL_SIZE.x, 0), CELL_SIZE)
			var cell := AtlasTexture.new()
			cell.atlas = texture
			cell.region = region
			frames.add_frame(clip, cell, pose[2])
			if not images.has(texture):
				images[texture] = texture.get_image()
			clip_masks.append(_blade_pixels(images[texture], region))
		masks[clip] = clip_masks
	return masks

static func _blade_pixels(sheet: Image, region: Rect2i) -> PackedVector2Array:
	var pixels := PackedVector2Array()
	# These two steel swatches belong to the blade in the selected Rajput poses.
	for y in range(23, 102):
		for x in range(15, 139):
			var color := sheet.get_pixelv(region.position + Vector2i(x, y))
			if color.is_equal_approx(BLADE_LIGHT) or color.is_equal_approx(BLADE_SHADE):
				pixels.append(Vector2(x + 0.5, y + 0.5))
	return pixels
