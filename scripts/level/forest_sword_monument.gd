extends Node2D

const CLANG := preload("res://assets/audio/combat/monument_clang.wav")
const ART_ORIGIN := Vector2i(-40, -96)
const ART_REGION := Rect2i(19 * 16, 17 * 16, 80, 96)
const FLASH_TIME := 0.15
const COMBAT_AUDIO = preload("res://scripts/combat_audio.gd")
const SPARK_COLOR := Color("#9ed6ff")
const CORE_COLOR := Color("#effaff")
const EMBER_COLOR := Color("#527b9b")

var silhouette: Image
var facing := 1.0
var contact := Vector2.ZERO
var flash_left := 0.0

static func add_to_layer(layer: TileMapLayer, source_id: int) -> void:
 var source := layer.tile_set.get_source(source_id) as TileSetAtlasSource
 var silhouette_image := source.texture.get_image().get_region(ART_REGION)
 var authored_sword := layer.get_node_or_null("ArenaSword") as Sprite2D
 if authored_sword != null:
  var monument := new()
  monument.silhouette = silhouette_image
  monument.position = authored_sword.position + Vector2(0, ART_REGION.size.y * 0.5)
  layer.add_child(monument)
 for anchor in layer.get_used_cells_by_id(source_id, Vector2i(20, 22), 0):
  var adjacent := anchor + Vector2i.RIGHT
  # The left edge of a discarded stamp can remain behind other scenery.
  if layer.get_cell_source_id(adjacent) != source_id or layer.get_cell_atlas_coords(adjacent) != Vector2i(21, 22):
   continue
  var monument := new()
  monument.silhouette = silhouette_image
  monument.position = layer.map_to_local(anchor) + Vector2(16, 8)
  layer.add_child(monument)

func _ready() -> void:
 name = "SwordMonumentImpact"
 add_to_group(&"sword_deflectors")
 z_index = 6
 set_process(false)

func blade_contact(origin: Vector2, direction: float, blade: Array) -> Variant:
 for i in range(blade.size() - 1):
  var start: Vector2 = blade[i]
  var finish: Vector2 = blade[i + 1]
  var steps := maxi(1, ceili(start.distance_to(finish)))
  for step in range(steps + 1):
   var point := start.lerp(finish, float(step) / steps)
   var local_point := to_local(origin + Vector2(point.x * direction, point.y))
   var pixel := Vector2i(local_point.floor()) - ART_ORIGIN
   if Rect2i(Vector2i.ZERO, silhouette.get_size()).has_point(pixel) and silhouette.get_pixelv(pixel).a >= 0.5:
    return local_point
 return null

func deflect_sword(local_contact: Vector2, direction: float) -> void:
 contact = local_contact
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
