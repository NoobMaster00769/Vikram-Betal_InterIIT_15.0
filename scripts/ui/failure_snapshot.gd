extends RefCounted
## Coordinates here are in the viewport's canvas space until the image is read.
const HUD_GROUP := &"failure_capture_exclusion"
const LIVE_NOTICE_GROUP := &"failure_live_notice"

class Frame extends RefCounted:
	var texture: ImageTexture
	var gameplay_rect: Rect2
	var pixel_size: Vector2i
	var book_rect: Rect2
	var subject_uv: Vector2

	func book_uv() -> Rect2:
		var bounds := Vector2(pixel_size)
		return Rect2(book_rect.position / bounds, book_rect.size / bounds)

static func subject_point(subject: Node2D) -> Vector2:
	return subject.get_global_transform_with_canvas() * Vector2(0, -25)

static func readable(view: Viewport, subject: Vector2) -> bool:
	var bounds := view.get_visible_rect()
	return bounds.grow(-bounds.size.y * 0.035).has_point(subject)

static func crop_for(view: Viewport, subject: Vector2, height_fraction: float = 0.47) -> Rect2:
	var bounds := view.get_visible_rect()
	var height := minf(bounds.size.y * height_fraction, bounds.size.x * 0.75)
	var extent := Vector2(height * 4.0 / 3.0, height)
	var top_left := subject - extent * Vector2(0.5, 0.61)
	top_left = top_left.clamp(bounds.position, bounds.end - extent)
	return Rect2(top_left, extent)

static func hud_free_crop(tree: SceneTree, view: Viewport, subject: Vector2) -> Rect2:
	var crop := crop_for(view, subject)
	var safe := view.get_visible_rect()
	var obstacles: Array[Rect2] = []
	for item in tree.get_nodes_in_group(HUD_GROUP):
		if item is Control and item.is_visible_in_tree():
			var transform: Transform2D = item.get_global_transform_with_canvas()
			obstacles.append((transform * Rect2(Vector2.ZERO, item.size)).grow(3.0))
		elif item is Sprite2D and item.is_visible_in_tree():
			var transform: Transform2D = item.get_global_transform_with_canvas()
			obstacles.append((transform * item.get_rect()).grow(3.0))
	for obstacle in obstacles:
		if not obstacle.intersects(crop):
			continue
		if subject.y < obstacle.position.y:
			safe.end.y = minf(safe.end.y, obstacle.position.y)
		elif subject.y >= obstacle.end.y:
			var bottom := safe.end.y
			safe.position.y = maxf(safe.position.y, obstacle.end.y)
			safe.end.y = bottom
		elif subject.x < obstacle.position.x:
			safe.end.x = minf(safe.end.x, obstacle.position.x)
		elif subject.x >= obstacle.end.x:
			var right := safe.end.x
			safe.position.x = maxf(safe.position.x, obstacle.end.x)
			safe.end.x = right
		else:
			return Rect2()
		var scale := minf(1.0, minf(safe.size.x / crop.size.x, safe.size.y / crop.size.y))
		if scale < 0.65 or not safe.grow(-12.0).has_point(subject):
			return Rect2()
		crop.size *= scale
		crop.position = (subject - crop.size * Vector2(0.5, 0.61)).clamp(safe.position, safe.end - crop.size)
	for obstacle in obstacles:
		if obstacle.intersects(crop):
			return Rect2()
	return crop

static func read(view: Viewport, crop: Rect2, subject: Vector2) -> Frame:
	var bounds := view.get_visible_rect()
	if not bounds.has_area() or not crop.has_area():
		return null
	var pixels := view.get_texture().get_image()
	if pixels == null or pixels.is_empty():
		return null
	var pixel_size := pixels.get_size()
	var ratio := Vector2(pixel_size) / bounds.size
	var region := Rect2((crop.position - bounds.position) * ratio, crop.size * ratio)
	region = region.intersection(Rect2(Vector2.ZERO, Vector2(pixel_size)))
	if region.size.x < 16 or region.size.y < 16:
		return null
	var frame := Frame.new()
	frame.texture = ImageTexture.create_from_image(pixels)
	frame.gameplay_rect = bounds
	frame.pixel_size = pixel_size
	frame.book_rect = region
	frame.subject_uv = (subject - crop.position) / crop.size
	return frame
