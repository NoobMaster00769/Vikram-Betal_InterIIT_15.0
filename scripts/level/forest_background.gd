@tool
extends Node2D
## Fit the supplied forest layers to the camera and repeat them horizontally.

var _last_viewport_size := Vector2.ZERO
var _last_zoom := Vector2.ZERO

func _ready() -> void:
	get_viewport().size_changed.connect(_fit_layers)
	_fit_layers()

func _process(_delta: float) -> void:
	# Camera zoom can change without a viewport resize.
	_fit_layers()

func _fit_layers() -> void:
	var camera := get_viewport().get_camera_2d()
	var camera_zoom := camera.zoom if camera != null else Vector2(4, 4)
	var viewport_size := get_viewport_rect().size
	if viewport_size == _last_viewport_size and camera_zoom == _last_zoom:
		return
	_last_viewport_size = viewport_size
	_last_zoom = camera_zoom
	var height := viewport_size.y / camera_zoom.y
	# Parallax2D's screen offset uses the unzoomed viewport half-size.
	# Compensate so the forest stays flush with the zoomed camera's edges.
	var zoom_offset := viewport_size * 0.5 * (Vector2.ONE - Vector2.ONE / camera_zoom)
	for layer: Parallax2D in get_children():
		var sprite := layer.get_node("Forest") as Sprite2D
		var factor := height / sprite.texture.get_height()
		sprite.scale = Vector2.ONE * factor
		layer.repeat_size = Vector2(sprite.texture.get_width() * factor, 0)
		layer.scroll_offset = zoom_offset
