extends Node2D

var petals: Array[Polygon2D] = []
var glow: Sprite2D
var data: Dictionary = {}
var embers: CPUParticles2D
var base_scale: Vector2 = Vector2.ONE
var local_time: float = 0.0
var ignite_start: float = -1.0
var ignite_duration: float = 1.0
var ignited: bool = true
var flare_start: float = -100.0
var flare_duration: float = 1.0
var flare_strength: float = 1.0
var extinguish_start: float = -1.0
var extinguish_duration: float = 1.0

func configure(config: Dictionary, texture: Texture2D) -> void:
	data = config
	name = str(data.get("id", "SacredFlame"))
	var anchor: Array = data.get("anchor", [0.5, 0.74])
	position = Vector2(float(anchor[0]) * 1920 - 960, float(anchor[1]) * 1080 - 540)
	scale = Vector2.ONE * float(data.get("scale", 1.0))
	base_scale = scale
	ignited = not data.has("ignite_at")
	modulate.a = 1.0 if ignited else 0.0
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
	glow.modulate = Color(data.get("glow_color","#FF6A2B"))
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = blend
	glow.z_index = -1
	add_child(glow)
	embers = CPUParticles2D.new()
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
	embers.color = Color(data.get("ember_color","#FFB43B"))
	embers.z_index = 70
	embers.z_as_relative = false
	if not ignited:
		embers.emitting = false
		embers.preprocess = 0.0
	add_child(embers)

func ignite(duration: float = 0.8) -> void:
	extinguish_start = -1.0
	ignite_start = local_time
	ignite_duration = maxf(.01, duration)
	ignited = true
	embers.emitting = true
	embers.restart()

func flare(strength: float = 1.8, duration: float = .7) -> void:
	flare_start = local_time
	flare_strength = clampf(strength, 1.0, 3.0)
	flare_duration = maxf(.01, duration)

func extinguish(duration: float = .6) -> void:
	extinguish_start = local_time
	extinguish_duration = maxf(.01,duration)
	embers.emitting = false

func update_time(stepped: float) -> void:
	local_time = stepped
	modulate.a = clampf((local_time - ignite_start) / ignite_duration, 0, 1) if ignited and ignite_start >= 0 else (1.0 if ignited else 0.0)
	var flare_gain: float = 1.0 + sin(clampf((local_time - flare_start) / flare_duration, 0, 1) * PI) * (flare_strength - 1.0)
	scale = base_scale * flare_gain
	if extinguish_start >= 0:
		var remaining: float = 1.0-clampf((local_time-extinguish_start)/extinguish_duration,0,1)
		modulate.a *= remaining
		scale *= maxf(.001,remaining)
	for index: int in range(petals.size()):
		var noise: float = fposmod(sin(stepped * 83.1 + index * 37.7) * 4375.4, 1.0)
		var base: float = 1.0 - index * 0.24
		petals[index].scale = Vector2(base * lerpf(0.88, 1.10, noise), base * lerpf(0.90, 1.12, noise))
		petals[index].skew = (noise - 0.5) * 0.15
	glow.modulate.a = 0.60 + 0.25 * fposmod(sin(stepped * 63.7) * 1357.9, 1.0)
