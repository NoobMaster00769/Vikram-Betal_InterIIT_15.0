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
var mud_audio: AudioStreamPlayer2D
var mud_cooldown := 0.0
var last_mud_position := Vector2.INF
var mud_impact: AudioStreamPlayer2D
var impact_cooldown := 0.0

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
  mud_audio = AudioStreamPlayer2D.new()
  mud_audio.name = "QuicksandMovementSound"
  mud_audio.stream = preload("res://assets/audio/environment/quicksand_step.wav")
  mud_audio.volume_db = -8.0
  mud_audio.process_mode = Node.PROCESS_MODE_PAUSABLE
  mud_audio.max_distance = 400.0
  mud_audio.attenuation = 2.0
  mud_audio.bus = preload("res://scripts/combat_audio.gd").bus()
  add_child(mud_audio)
  mud_impact = AudioStreamPlayer2D.new()
  mud_impact.name = "QuicksandLandingSound"
  mud_impact.stream = preload("res://assets/audio/environment/quicksand_land.wav")
  mud_impact.process_mode = Node.PROCESS_MODE_PAUSABLE
  mud_impact.max_distance = 400.0
  mud_impact.attenuation = 2.0
  mud_impact.bus = preload("res://scripts/combat_audio.gd").bus()
  add_child(mud_impact)
  get_parent().get_node("Pabuji").landed.connect(_on_rider_landed)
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
 if not Engine.is_editor_hint():
  _update_mud_audio(delta)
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

func _update_mud_audio(delta: float) -> void:
 impact_cooldown = maxf(0.0, impact_cooldown - delta)
 mud_cooldown = maxf(0.0, mud_cooldown - delta)
 if mud_impact.playing:
  mud_audio.stop()
  return
 var rider = get_parent().player
 var moving: bool = occupants.has(rider) and not rider.dying and rider.control_enabled and absf(rider.velocity.x) > 8.0
 if not moving:
  mud_audio.stop()
  last_mud_position = Vector2.INF
  return
 var travelled: bool = last_mud_position.is_finite() and rider.global_position.distance_to(last_mud_position) > 0.1
 last_mud_position = rider.global_position
 if travelled and mud_cooldown <= 0.0 and not mud_audio.playing:
  mud_audio.global_position = rider.global_position
  mud_audio.pitch_scale = 0.9 if rider.mounted else 1.0
  mud_audio.play()
  mud_cooldown = 0.5 if rider.mounted else 0.42

func _on_rider_landed(speed: float) -> void:
 var rider = get_parent().player
 if speed < 60.0 or not occupants.has(rider) or rider.dying or impact_cooldown > 0.0:
  return
 mud_audio.stop()
 mud_impact.global_position = rider.global_position
 mud_impact.pitch_scale = 0.95 if rider.mounted else 1.08
 mud_impact.volume_db = lerpf(-12.0, -5.0, clampf(speed / 450.0, 0.0, 1.0))
 mud_impact.play()
 impact_cooldown = 0.45
 mud_cooldown = 0.4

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
