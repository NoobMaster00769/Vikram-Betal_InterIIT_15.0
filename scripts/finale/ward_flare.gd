extends Node2D
var data: Dictionary = {}
var disc: Sprite2D
var ring: Line2D
var sparks: CPUParticles2D
var fired: bool = false

func configure(config: Dictionary, sigil: Texture2D, radial: Texture2D) -> void:
	data = config
	name = "WardContact"
	var anchor: Array = data.get("anchor", [.48, .52])
	position = Vector2(float(anchor[0]) * 1920 - 960, float(anchor[1]) * 1080 - 540)
	z_index = 65
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	disc = Sprite2D.new()
	disc.texture = sigil if sigil != null else radial
	disc.scale = Vector2.ONE * float(data.get("size_px", 540)) / maxf(disc.texture.get_width(), disc.texture.get_height())
	disc.material = blend
	disc.modulate = Color(data.get("color", "#C42B2B"))
	add_child(disc)
	ring = Line2D.new()
	for i: int in range(65):
		ring.add_point(Vector2.from_angle(TAU * i / 64.0) * 170)
	ring.width = 5
	ring.default_color = Color("ff6a2b")
	ring.material = blend
	add_child(ring)
	sparks = CPUParticles2D.new()
	sparks.amount = 40
	sparks.one_shot = true
	sparks.emitting = false
	sparks.explosiveness = 1
	sparks.lifetime = .6
	sparks.texture = radial
	sparks.spread = 180
	sparks.initial_velocity_min = 140
	sparks.initial_velocity_max = 480
	sparks.gravity = Vector2(0, 100)
	sparks.scale_amount_min = .015
	sparks.scale_amount_max = .045
	sparks.color = Color("c42b2b")
	sparks.material = blend
	sparks.z_index = 70
	add_child(sparks)
	update_time(0)

func update_time(time: float) -> void:
	var local: float = time - float(data.get("t", 7.4))
	var duration: float = maxf(.01, float(data.get("duration", .6)))
	var progress: float = clampf(local / duration, 0, 1)
	disc.modulate.a = sin(progress * PI)
	ring.modulate.a = (1.0 - progress) if local >= 0 and local <= duration else 0.0
	ring.scale = Vector2.ONE * lerpf(.3, 2.2, progress)
	if local >= 0 and not fired:
		fired = true
		sparks.restart()
		sparks.emitting = true
