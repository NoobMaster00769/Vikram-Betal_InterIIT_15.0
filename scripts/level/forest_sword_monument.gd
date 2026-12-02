extends Area2D

const CLANG := preload("res://assets/audio/combat/monument_clang.wav")
const SILHOUETTE := [Rect2(-10, -80, 20, 80), Rect2(-29, -46, 58, 15)]
const FLASH_TIME := 0.15
const COMBAT_AUDIO = preload("res://scripts/combat_audio.gd")
const SPARK_COLOR := Color("#9ed6ff")
const CORE_COLOR := Color("#effaff")
const EMBER_COLOR := Color("#527b9b")

var facing := 1.0
var contact := Vector2.ZERO
var flash_left := 0.0

static func add_to_layer(layer: TileMapLayer) -> void:
 for anchor in layer.get_used_cells_by_id(2, Vector2i(20, 22), 0):
  var monument := new()
  monument.position = layer.map_to_local(anchor) + Vector2(16, 8)
  layer.add_child(monument)

func _ready() -> void:
 name = "SwordMonumentImpact"
 add_to_group(&"sword_deflectors")
 collision_layer = 4
 collision_mask = 0
 monitoring = false
 z_index = 6
 for bounds in SILHOUETTE:
  var box := RectangleShape2D.new()
  box.size = bounds.size
  var collider := CollisionShape2D.new()
  collider.shape = box
  collider.position = bounds.get_center()
  add_child(collider)
 set_process(false)

func intersects_sword_reach(world_reach: Rect2) -> bool:
 var reach := Rect2(to_local(world_reach.position), world_reach.size)
 for bounds in SILHOUETTE:
  if bounds.intersects(reach):
   return true
 return false

func deflect_sword(world_sweep: Rect2, direction: float) -> void:
 var sweep := Rect2(to_local(world_sweep.position), world_sweep.size)
 var leading_edge := INF
 for bounds in SILHOUETTE:
  var overlap: Rect2 = bounds.intersection(sweep)
  if not overlap.has_area():
   continue
  var edge := overlap.position.x if direction > 0 else overlap.end.x
  if edge * direction < leading_edge:
   leading_edge = edge * direction
   contact = Vector2(edge, overlap.get_center().y)
 facing = direction
 flash_left = FLASH_TIME
 COMBAT_AUDIO.play_prop_impact(self, CLANG, contact, -7.0)
 set_process(true)
 queue_redraw()

func _process(delta: float) -> void:
 flash_left = maxf(flash_left - delta, 0.0)
 queue_redraw()
 if flash_left <= 0.0:
  set_process(false)

func _draw() -> void:
 if flash_left <= 0.0:
  return
 var age := FLASH_TIME - flash_left
 if age < 0.033:
  _shape_px([Vector2(-12,-5), Vector2(-5,-5), Vector2(0,-2), Vector2(7,-7), Vector2(3,0), Vector2(-1,4), Vector2(-8,3), Vector2(-3,0)], SPARK_COLOR)
  _shape_px([Vector2(-10,-4), Vector2(-3,-2), Vector2(1,-2), Vector2(4,-4), Vector2(1,2), Vector2(-5,2), Vector2(-3,0)], CORE_COLOR)
  _stroke_px(Vector2(-4,-3), Vector2(-11,-10), CORE_COLOR)
  _stroke_px(Vector2(-4,2), Vector2(-10,8), SPARK_COLOR)
  _points_px([Vector2(-14,-11), Vector2(-12,9), Vector2(6,-8)], CORE_COLOR)
 elif age < 0.075:
  _shape_px([Vector2(-17,-10), Vector2(-9,-8), Vector2(-1,-1), Vector2(-6,-2)], SPARK_COLOR)
  _shape_px([Vector2(-15,10), Vector2(-8,3), Vector2(-1,1), Vector2(-7,5)], CORE_COLOR)
  _stroke_px(Vector2(-4,0), Vector2(-16,-1), CORE_COLOR)
  _stroke_px(Vector2(-4,-3), Vector2(-11,-16), SPARK_COLOR)
  _stroke_px(Vector2(2,-1), Vector2(8,-10), SPARK_COLOR)
  _stroke_px(Vector2(-4,2), Vector2(-8,13), SPARK_COLOR)
  _points_px([Vector2(-19,-10), Vector2(-21,1), Vector2(-17,11), Vector2(-11,-18), Vector2(9,-12), Vector2(-9,15)], CORE_COLOR)
  _shape_px([Vector2(-3,-1), Vector2(1,-2), Vector2(3,0), Vector2(-2,2)], CORE_COLOR)
 elif age < 0.125:
  _stroke_px(Vector2(-14,-15), Vector2(-22,-19), SPARK_COLOR)
  _points_px([Vector2(-22,-19)], CORE_COLOR)
  _stroke_px(Vector2(-20,-2), Vector2(-29,-3), SPARK_COLOR)
  _points_px([Vector2(-29,-3)], CORE_COLOR)
  _stroke_px(Vector2(-14,11), Vector2(-21,15), SPARK_COLOR)
  _points_px([Vector2(-21,15)], CORE_COLOR)
  _stroke_px(Vector2(-8,-17), Vector2(-10,-24), SPARK_COLOR)
  _points_px([Vector2(-10,-24)], CORE_COLOR)
  _stroke_px(Vector2(-9,13), Vector2(-11,18), SPARK_COLOR)
  _points_px([Vector2(-11,18)], CORE_COLOR)
  _stroke_px(Vector2(9,-14), Vector2(13,-18), SPARK_COLOR)
  _points_px([Vector2(13,-18)], CORE_COLOR)
  _points_px([Vector2(-32,-4), Vector2(-25,-20), Vector2(-24,16), Vector2(-6,6), Vector2(9,-9)], EMBER_COLOR)
 else:
  _points_px([Vector2(-33,-2), Vector2(-31,-1), Vector2(-19,-23), Vector2(-27,19), Vector2(-15,20), Vector2(15,-18)], EMBER_COLOR)
  _points_px([Vector2(-31,-2), Vector2(-15,19)], SPARK_COLOR)

func _pixel(point: Vector2) -> Vector2:
 return contact.round() + Vector2(point.x * facing, point.y)

func _shape_px(points: Array[Vector2], tint: Color) -> void:
 var shape := PackedVector2Array()
 for point in points:
  shape.append(_pixel(point))
 draw_colored_polygon(shape, tint)

func _points_px(points: Array[Vector2], tint: Color) -> void:
 for point in points:
  draw_rect(Rect2(_pixel(point), Vector2.ONE), tint)

func _stroke_px(start: Vector2, finish: Vector2, tint: Color) -> void:
 draw_line(_pixel(start), _pixel(finish), tint, 1.0)
