extends Node2D
## Brief physical contact sparks, without a shield or magical disc.
var data: Dictionary = {}
var sparks: CPUParticles2D
var fired: bool = false
var flare: float = 0.0

func configure(config: Dictionary) -> void:
	data = config
	name = "StaffClash"
	var anchor: Array = data.get("anchor", [0.6, 0.39])
	position = Vector2(float(anchor[0]) * 1920 - 960, float(anchor[1]) * 1080 - 540)
	z_index = 65
	sparks = CPUParticles2D.new()
	sparks.amount = 18
	sparks.one_shot = true
	sparks.emitting = false
	sparks.explosiveness = 1.0
	sparks.lifetime = 0.32
	sparks.direction = Vector2(-0.4, -1)
	sparks.spread = 100
	sparks.initial_velocity_min = 45
	sparks.initial_velocity_max = 140
	sparks.gravity = Vector2(0, 260)
	sparks.scale_amount_min = 1.0
	sparks.scale_amount_max = 2.4
	var colors: Gradient = Gradient.new()
	colors.set_color(0, Color("fff0bb"))
	colors.set_color(1, Color(1, 0.25, 0.08, 0))
	sparks.color_ramp = colors
	add_child(sparks)
	update_time(0)

func update_time(time: float) -> void:
	var local: float = time - float(data.get("t", 7.4))
	flare = 1.0 - clampf(local / 0.18, 0, 1) if local >= 0 else 0.0
	if local >= 0 and not fired:
		fired = true
		sparks.restart()
		sparks.emitting = true
	queue_redraw()

func _draw() -> void:
	if flare <= 0: return
	for index: int in range(6):
		var ray: Vector2 = Vector2.from_angle(float(index) * TAU / 6 + 0.2)
		draw_line(ray * 3, ray * (8 + flare * 13), Color(1, 0.78, 0.4, flare), 1.5)
