extends Node2D
## Forest-wide ground mist and sparse warm motes around the ancient tree.
var clock: float = 0.0
var motes: Array[Dictionary] = []
var mist: ShaderMaterial

func _ready() -> void:
	name = "TreeAtmosphere"
	z_index = 3
	mist = ShaderMaterial.new()
	mist.shader = preload("res://shaders/forest_mist.gdshader")
	var fog := ColorRect.new()
	fog.name = "LowMist"
	var left: float = get_parent().left_edge - 96.0
	var right: float = get_parent().right_edge + 96.0
	fog.position = Vector2(left, -90)
	fog.size = Vector2(right - left, 145)
	mist.set_shader_parameter("field_size", fog.size)
	mist.set_shader_parameter("world_left", left)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog.material = mist
	add_child(fog)
	var random := RandomNumberGenerator.new()
	random.seed = 113
	for i: int in range(18):
		motes.append({"x": random.randf_range(610, 1000), "y": random.randf_range(-100, 8), "phase": random.randf_range(0, TAU), "speed": random.randf_range(1.2, 3.5), "size": 0.65 if i % 3 else 1.0})

func _process(delta: float) -> void:
	var reduced: bool = bool(Preferences.values.get("reduced_motion", false))
	mist.set_shader_parameter("wind_rate", 0.0 if reduced else 1.0)
	if not reduced:
		clock += delta
	queue_redraw()

func _draw() -> void:
	for mote: Dictionary in motes:
		var at := Vector2(610 + fposmod(mote.x - 610 + clock * mote.speed, 390), mote.y + sin(clock * 0.7 + mote.phase) * 4)
		var alpha := 0.12 + 0.18 * pow(sin(clock * 0.9 + mote.phase) * 0.5 + 0.5, 2)
		draw_rect(Rect2(at.round(), Vector2.ONE * mote.size), Color(0.85, 0.77, 0.53, alpha))
