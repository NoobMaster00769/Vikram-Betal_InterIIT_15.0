extends Node2D

var petals: Array[Polygon2D] = []
var glow: Sprite2D
var data: Dictionary = {}

func configure(config: Dictionary, texture: Texture2D) -> void:
	data = config
	name = str(data.get("id", "SacredFlame"))
	var anchor: Array = data.get("anchor", [0.5, 0.74])
	position = Vector2(float(anchor[0]) * 1920 - 960, float(anchor[1]) * 1080 - 540)
	scale = Vector2.ONE * float(data.get("scale", 1.0))
	z_index = int(data.get("z", 28))
	var colors: Array = data.get("colors", ["#FF6A2B", "#FFB43B", "#FFF0A8"])
	var points: PackedVector2Array = PackedVector2Array([Vector2(0, -158), Vector2(25, -108), Vector2(48, -70), Vector2(43, -24), Vector2(22, -2), Vector2(-20, -2), Vector2(-44, -28), Vector2(-40, -69), Vector2(-18, -108)])
	for index: int in range(3):
		var petal: Polygon2D = Polygon2D.new()
		petal.polygon = points
		petal.color = Color(colors[index])
		petal.scale = Vector2.ONE * (1.0 - index * 0.24)
		add_child(petal)
		petals.append(petal)
	glow = Sprite2D.new()
	glow.texture = texture
	glow.position = Vector2(0, -65)
	glow.scale = Vector2(4, 3)
	glow.modulate = Color("ff6a2b")
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = blend
	glow.z_index = -1
	add_child(glow)
	var embers: CPUParticles2D = CPUParticles2D.new()
	embers.name = "FireSparks"
	embers.amount = mini(60, int(data.get("embers", 24)))
	embers.texture = texture
	embers.lifetime = 2.5
	embers.preprocess = 1.0
	embers.position = Vector2(0, -40)
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(32, 8)
	embers.direction = Vector2.UP
	embers.spread = 20
	embers.initial_velocity_min = 40
	embers.initial_velocity_max = 110
	embers.gravity = Vector2(8, -20)
	embers.scale_amount_min = 0.015
	embers.scale_amount_max = 0.04
	embers.color = Color("ffb43b")
	embers.z_index = 70
	embers.z_as_relative = false
	add_child(embers)

func update_time(stepped: float) -> void:
	for index: int in range(petals.size()):
		var noise: float = fposmod(sin(stepped * 83.1 + index * 37.7) * 4375.4, 1.0)
		var base: float = 1.0 - index * 0.24
		petals[index].scale = Vector2(base * lerpf(0.88, 1.10, noise), base * lerpf(0.90, 1.12, noise))
		petals[index].skew = (noise - 0.5) * 0.15
	glow.modulate.a = 0.60 + 0.25 * fposmod(sin(stepped * 63.7) * 1357.9, 1.0)
