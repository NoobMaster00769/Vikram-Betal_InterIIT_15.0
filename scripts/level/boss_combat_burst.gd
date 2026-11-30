extends Node2D

var tint: Color
var radius: float
var ground_impact := false
var lifetime := 0.32
var age := 0.0
var particles: Array[Vector4] = []

func _ready() -> void:
	z_index = 6
	if ground_impact:
		lifetime = 0.58
		var thump := AudioStreamPlayer2D.new()
		thump.stream = preload("res://assets/vikram/land.wav")
		thump.pitch_scale = 0.64
		thump.volume_db = -8.0
		add_child(thump)
		thump.play()
	var count := 30 if ground_impact else 14
	for i in range(count):
		var angle := randf_range(PI, TAU) if ground_impact else randf_range(0.0, TAU)
		var velocity := Vector2.from_angle(angle) * randf_range(radius * 1.5, radius * 3.7)
		particles.append(Vector4(velocity.x, velocity.y, randf_range(0.8, 2.5), randf_range(0.55, 1.0)))

func _process(delta: float) -> void:
	age += delta
	if age >= lifetime:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var progress := clampf(age / lifetime, 0.0, 1.0)
	var fade := 1.0 - progress
	var wave := radius * (0.14 + (1.0 - fade * fade) * 1.16)
	if ground_impact:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.30))
		draw_arc(Vector2.ZERO, wave, 0.0, TAU, 36, Color(tint, fade * 0.9), 2.0, true)
		draw_arc(Vector2.ZERO, wave * 0.72, 0.0, TAU, 28, Color(tint, fade * 0.45), 1.2, true)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_arc(Vector2.ZERO, wave, 0.0, TAU, 24, Color(tint, fade * 0.55), 1.15, true)
	if progress < 0.22:
		draw_circle(Vector2.ZERO, radius * 0.22, Color("#fff1d3", (1.0 - progress / 0.22) * 0.85))
	for i in range(particles.size()):
		var particle := particles[i]
		var velocity := Vector2(particle.x, particle.y)
		var position_at := velocity * age + Vector2.DOWN * age * age * (95.0 if ground_impact else 54.0)
		var opacity := clampf(1.0 - progress / particle.w, 0.0, 1.0)
		if ground_impact and i % 3 == 0:
			draw_circle(position_at, particle.z * (1.0 + progress * 1.8), Color("#b39a79", opacity * 0.42))
		else:
			var streak := velocity.normalized() * particle.z * (1.0 + opacity * 3.0)
			var spark := tint.lightened(0.28) if i % 3 == 0 else tint
			draw_line(position_at - streak, position_at, Color(spark, opacity), 0.8 + particle.z * 0.35, true)
