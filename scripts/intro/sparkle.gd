extends Node2D

var star: Polygon2D
var data: Dictionary = {}

func configure(config: Dictionary) -> void:
	data = config
	name = str(data.get("id", "Sparkle"))
	var anchor: Array = data.get("anchor", [0.3, 0.8])
	position = Vector2(float(anchor[0]) * 1920 - 960, float(anchor[1]) * 1080 - 540)
	z_index = 65
	var radius: float = float(data.get("size", 16))
	star = Polygon2D.new()
	star.polygon = PackedVector2Array([Vector2(0,-radius),Vector2(radius*.18,-radius*.18),Vector2(radius,0),Vector2(radius*.18,radius*.18),Vector2(0,radius),Vector2(-radius*.18,radius*.18),Vector2(-radius,0),Vector2(-radius*.18,-radius*.18)])
	star.color = Color(data.get("color", "#FFE4A0"))
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	star.material = blend
	add_child(star)

func update_time(time: float, stepped: float) -> void:
	var pulse: float = pow((sin(stepped * float(data.get("speed", 4)) + float(data.get("phase", 0))) + 1) * .5, 4)
	var intensity: float = 1.0
	if data.has("dim"):
		intensity = lerpf(1.0, float(data.dim.get("to", .6)), clampf((time - float(data.dim.get("t", 5.2))) / float(data.dim.get("duration", .5)), 0, 1))
	var visibility: float = clampf((time - float(data.get("t", 0))) / maxf(.01, float(data.get("fade_in", .2))), 0, 1)
	star.modulate.a = pulse * intensity * visibility
	star.scale = Vector2.ONE * lerpf(.45, 1.0, pulse)
