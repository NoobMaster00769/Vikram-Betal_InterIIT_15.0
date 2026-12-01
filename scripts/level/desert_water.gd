@tool
extends Area2D
## Surface and detection bounds share one editable pool size.
const BANK_HEIGHT_TOLERANCE := 18.0

@export var pool_size := Vector2(196, 43)
@export var mounted_fall_fails_rescue := false
var surface: ColorRect
var ripple_age: float = 8.0
var ripple_clock: float = 0.0
var occupants: Array[Node2D] = []

func _ready() -> void:
 collision_layer = 8
 collision_mask = 2
 monitoring = not Engine.is_editor_hint()
 var hitbox := CollisionShape2D.new()
 var shape := RectangleShape2D.new()
 shape.size = pool_size
 hitbox.shape = shape
 hitbox.position = pool_size * 0.5
 add_child(hitbox)
 # Dense mud supports wading at shin depth instead of hiding the whole rider.
 var support := StaticBody2D.new()
 support.collision_layer = 16
 support.collision_mask = 0
 var support_shape := CollisionShape2D.new()
 var shelf := RectangleShape2D.new()
 shelf.size = Vector2(pool_size.x,2)
 support_shape.shape = shelf
 support_shape.position = Vector2(pool_size.x * 0.5,17)
 support.add_child(support_shape)
 add_child(support)
 surface = ColorRect.new()
 surface.size = pool_size
 surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
 var material_instance := ShaderMaterial.new()
 material_instance.shader = preload("res://shaders/desert_water.gdshader")
 material_instance.set_shader_parameter("pool_size", pool_size)
 surface.material = material_instance
 surface.z_index = 10
 add_child(surface)
 if not Engine.is_editor_hint():
  add_to_group("desert_quicksand")
  body_entered.connect(_enter)
  body_exited.connect(_exit)

func blocks_bank_approach(feet: Vector2, travel: float, clearance: float) -> bool:
 var shore := to_local(feet)
 if absf(shore.y) > BANK_HEIGHT_TOLERANCE:
  return false
 var leading_x := to_local(feet + Vector2(travel + signf(travel) * clearance, 0.0)).x
 if travel > 0.0:
  return shore.x <= 0.0 and leading_x >= 0.0
 return shore.x >= pool_size.x and leading_x <= pool_size.x

func _process(delta: float) -> void:
 if surface == null:
  return
 ripple_age += delta
 ripple_clock -= delta
 surface.material.set_shader_parameter("disturbance_age", ripple_age)
 var preferences := get_node_or_null("/root/Preferences")
 surface.material.set_shader_parameter("motion", 0.0 if preferences != null and preferences.values.get("reduced_motion", false) else 1.0)
 for body in occupants:
  if is_instance_valid(body) and absf(body.velocity.x) > 10.0 and ripple_clock <= 0.0:
   disturb(body.global_position.x)
   ripple_clock = 0.22

func disturb(world_x: float) -> void:
 ripple_age = 0.0
 surface.material.set_shader_parameter("disturbance_x", world_x - global_position.x)

func _enter(body: Node2D) -> void:
 if body.has_method("enter_water"):
  if not occupants.has(body):
   occupants.append(body)
  body.enter_water(self)
  disturb(body.global_position.x)

func _exit(body: Node2D) -> void:
 occupants.erase(body)
 if body.has_method("exit_water"):
  body.exit_water(self)
  disturb(body.global_position.x)
