extends ColorRect
signal completed
var transition: Tween
var mask: ShaderMaterial
var playback_speed := 1.0

func _ready() -> void:
	name = "EyeReveal"
	size = Vector2(1920,1080)
	color = Color.WHITE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask = ShaderMaterial.new()
	mask.shader = preload("res://shaders/eye_reveal.gdshader")
	material = mask
	hide()

func reveal_at(anchor: Vector2, opening: bool, duration: float, edge: Color = Color("3FD0C9")) -> void:
	if transition != null:
		transition.kill()
	mask.set_shader_parameter("center",anchor)
	mask.set_shader_parameter("edge_color",edge)
	mask.set_shader_parameter("radius",0.0 if opening else 2.3)
	show()
	transition = create_tween().set_speed_scale(playback_speed)
	transition.tween_method(set_radius,0.0 if opening else 2.3,2.3 if opening else 0.0,duration)
	transition.tween_callback(func() -> void:
		if opening: hide()
		completed.emit()
	)

func set_radius(value: float) -> void:
	mask.set_shader_parameter("radius",value)

func set_playback_speed(speed: float) -> void:
	playback_speed = speed
	if transition != null and transition.is_valid():
		transition.set_speed_scale(speed)

func reset() -> void:
	if transition != null:
		transition.kill()
	hide()
