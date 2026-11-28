extends Node2D

var lamps: Array[Sprite2D] = []
var data: Dictionary = {}

func configure(config: Dictionary, texture: Texture2D) -> void:
	data = config
	name = str(data.get("id", "LampRow"))
	z_index = 60
	var a: Array = data.get("from", [0.1, 0.3])
	var b: Array = data.get("to", [0.9, 0.3])
	var start: Vector2 = Vector2(float(a[0]) * 1920 - 960, float(a[1]) * 1080 - 540)
	var end: Vector2 = Vector2(float(b[0]) * 1920 - 960, float(b[1]) * 1080 - 540)
	var points: Array = data.get("points", [])
	var count: int = points.size() if not points.is_empty() else int(data.get("count", 14))
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for index: int in range(count):
		var lamp: Sprite2D = Sprite2D.new()
		lamp.texture = texture
		lamp.material = blend
		lamp.modulate = Color(data.get("color", "#FFB43B"))
		lamp.scale = Vector2.ONE * float(data.get("size", 42)) / 128.0
		var fraction: float = float(index) / maxf(1.0, count - 1.0)
		lamp.position = start.lerp(end, fraction)
		lamp.position.y += sin(fraction * PI) * float(data.get("sag", 40.0))
		if not points.is_empty():
			lamp.position = Vector2(float(points[index][0]) * 1920 - 960, float(points[index][1]) * 1080 - 540)
		add_child(lamp)
		lamps.append(lamp)

func update_time(time: float, stepped: float) -> void:
	var intensity: float = 1.0
	if data.has("dim"):
		var dim: Dictionary = data.dim
		intensity = lerpf(1.0, float(dim.get("to", 0.7)), clampf((time - float(dim.get("t", 1.2))) / float(dim.get("duration", 1.0)), 0, 1))
	var flicker: float = float(data.get("flicker", 0.15))
	if data.has("dim") and time > float(data.dim.get("t", 1.2)):
		flicker = float(data.get("arrival_flicker", 0.4))
	for index: int in range(lamps.size()):
		var noise: float = fposmod(sin(stepped * 71.3 + index * 19.71) * 4375.4, 1.0)
		lamps[index].modulate.a = intensity * (1.0 - flicker * noise)
