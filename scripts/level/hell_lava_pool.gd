@tool
extends Node2D
## Editable pool geometry. Its visible surface is also its hazard boundary.
@export var pool_size: Vector2 = Vector2(96, 16):
	set(value):
		pool_size = Vector2(maxf(8, value.x), maxf(8, value.y))
		_refresh()
@export var boat_pool: bool = false
@export var muddy_water: bool = false:
	set(value):
		muddy_water = value
		_refresh()

func _ready() -> void:
	set_notify_transform(true)
	_refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_refresh()

func _refresh() -> void:
	if not is_inside_tree() or not has_node("Lava"):
		return
	var liquid: ColorRect = $Lava
	var wave_room: float = 12.0 if boat_pool else 4.0
	liquid.position = Vector2(0, -wave_room)
	liquid.size = pool_size + Vector2(0, wave_room)
	liquid.material.set_shader_parameter("surface_y", global_position.y)
	liquid.material.set_shader_parameter("depth", pool_size.y)
	liquid.material.set_shader_parameter("muddy_water", muddy_water)
	var glow: ColorRect = $Glow
	glow.position = Vector2(-24, -28)
	glow.size = pool_size + Vector2(48, 52)
	glow.material.set_shader_parameter("surface_uv", 28.0 / glow.size.y)
	glow.material.set_shader_parameter("glow_color", Color(0.2, 0.3, 0.14) if muddy_water else Color(1, 0.2, 0.025))
	glow.material.set_shader_parameter("glow_strength", 0.025 if muddy_water else 0.2)

func bounds() -> Rect2:
	return global_transform * Rect2(Vector2.ZERO, pool_size)

func lava_material() -> ShaderMaterial:
	return $Lava.material as ShaderMaterial

