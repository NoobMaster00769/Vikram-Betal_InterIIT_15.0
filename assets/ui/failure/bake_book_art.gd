extends SceneTree
## Run with Godot --headless --path . --script res://assets/ui/failure/bake_book_art.gd
const ROOT := "res://assets/ui/failure/"
const STOCK := "res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Updated Paper Book/Sprites/Inventory Book/"
const OPEN := "Book Open and Close/Style 2/Open/"
const FLIP := "Book Page Flip/Style 2/Flip Left/"
const PAPER := Color("eebd8a")
const PRINT := Color("ca8e61")
const TURN_PAPER := Color("e8b783")
const TURN_PRINT := Color("e4b583")
const TURN_DARK_PRINT := Color("be8256")
const SPREAD := [Vector2(127, 195), Vector2(442, 195), Vector2(442, 557), Vector2(127, 557)]
const OPEN_LEFT := [
	[Vector2(362, 146), Vector2(442, 182), Vector2(442, 560), Vector2(362, 426)],
	[Vector2(184, 121), Vector2(442, 213), Vector2(442, 555), Vector2(184, 505)],
]
# Corners of the visible turning paper in the stock left-turn cels.
const TURN := [
	[Vector2(454, 194), Vector2(751, 188), Vector2(756, 555), Vector2(454, 557)],
	[Vector2(454, 191), Vector2(706, 177), Vector2(732, 555), Vector2(454, 557)],
	[Vector2(417, 169), Vector2(497, 140), Vector2(591, 561), Vector2(445, 579)],
	[Vector2(351, 164), Vector2(400, 147), Vector2(520, 581), Vector2(412, 589)],
	[Vector2(129, 185), Vector2(442, 195), Vector2(442, 557), Vector2(179, 555)],
	[],
]
var ornament: Image

func _initialize() -> void:
	ornament = Image.new()
	var result := ornament.load_svg_from_string(FileAccess.get_file_as_string(ROOT + "page_ornament.svg"), 0.5)
	if result != OK:
		quit(result)
		return
	for i in range(2, 5):
		var left: Array = OPEN_LEFT[i - 2] if i < 4 else SPREAD
		var path := "ornamented_book.png" if i == 4 else "book_open_%d.png" % i
		result = _bake(OPEN + "%d.png" % i, path, left, [])
		if result != OK:
			quit(result)
			return
	for i in range(2, 8):
		result = _bake(FLIP + "%d.png" % i, "book_turn_%d.png" % i, SPREAD, TURN[i - 2])
		if result != OK:
			quit(result)
			return
	quit()

func _coordinates(point: Vector2, quad: Array) -> Vector2:
	var v := clampf((point.y - quad[0].y) / (quad[3].y - quad[0].y), 0.0, 1.0)
	var u := 0.0
	for iteration in 3:
		var left: Vector2 = quad[0].lerp(quad[3], v)
		var right: Vector2 = quad[1].lerp(quad[2], v)
		u = (point.x - left.x) / (right.x - left.x)
		var top: float = lerpf(quad[0].y, quad[1].y, u)
		var bottom: float = lerpf(quad[3].y, quad[2].y, u)
		v = (point.y - top) / (bottom - top)
	return Vector2(u, v)

func _sample(uv: Vector2, left: bool) -> Color:
	if not Rect2(0, 0, 1, 1).has_point(uv):
		return Color.TRANSPARENT
	var x := roundi(lerpf(127, 442, uv.x))
	var y := roundi(lerpf(195, 557, uv.y))
	return ornament.get_pixel(x if left else 896 - x, y)

func _bake(source: String, target: String, left: Array, turning: Array) -> Error:
	var book := (load(STOCK + source) as Texture2D).get_image()
	for y in range(120, 590):
		for x in range(125, 772):
			var pixel := book.get_pixel(x, y)
			var rgba := pixel.to_rgba32()
			var on_turn_paper := rgba == TURN_PAPER.to_rgba32() or rgba == TURN_PRINT.to_rgba32() or rgba == TURN_DARK_PRINT.to_rgba32()
			if rgba == PRINT.to_rgba32() and y < 559:
				pixel = PAPER
			elif on_turn_paper and not turning.is_empty():
				pixel = TURN_PAPER
			elif rgba != PAPER.to_rgba32():
				continue
			var point := Vector2(x, y)
			var turn_uv := _coordinates(point, turning) if not turning.is_empty() else Vector2(-1, -1)
			var ink: Color
			if Rect2(0, 0, 1, 1).has_point(turn_uv):
				if target in ["book_turn_4.png", "book_turn_5.png"]:
					pixel = TURN_PAPER
				ink = _sample(turn_uv, true)
			elif on_turn_paper:
				ink = Color.TRANSPARENT
			else:
				var on_left := x < 448
				var local := point if on_left else Vector2(896 - x, y)
				ink = _sample(_coordinates(local, left), on_left)
			book.set_pixel(x, y, pixel.blend(ink))
	return book.save_png(ROOT + target)
