extends Area2D

const COMBAT_AUDIO = preload("res://scripts/combat_audio.gd")
const STONE_CRACK = preload("res://assets/audio/combat/stone_crack.wav")
const STONE_CRUMBLE = preload("res://assets/audio/combat/stone_crumble.wav")
const PLANT_CUT = preload("res://assets/audio/combat/glowing_plant_cut.wav")

const SWORD_TARGET_LAYER := 4
const TILE_SIZE := 16
const WINGTIP_WIDTH := 10
const STONE_BASE_HEIGHT := 14
const STONE_COLORS := [Color("#686a64"), Color("#8e8d80"), Color("#adab98")]
const PLANT_COLORS := [Color("#f6df8d"), Color("#d4af59"), Color("#96854c")]

var artwork: Texture2D
var source_region: Rect2i
var stone: bool
var hits_left: int
var local_art: Rect2
var intact := Sprite2D.new()
var chips: Array[Dictionary] = []
var rubble: Array[Vector2] = []
var recoil: Tween
var rng := RandomNumberGenerator.new()

static func replace_tiles(layer: TileMapLayer, source_id: int, atlas_origin: Vector2i, tile_extent: Vector2i, is_stone: bool) -> void:
 var source := layer.tile_set.get_source(source_id) as TileSetAtlasSource
 for origin in layer.get_used_cells_by_id(source_id, atlas_origin, 0):
  var cells: Array[Vector2i] = []
  for y in range(tile_extent.y):
   for x in range(tile_extent.x):
    var step := Vector2i(x, y)
    var cell := origin + step
    if layer.get_cell_source_id(cell) == source_id and layer.get_cell_atlas_coords(cell) == atlas_origin + step and layer.get_cell_alternative_tile(cell) == 0:
     cells.append(cell)
  if cells.size() != tile_extent.x * tile_extent.y:
   continue
  var prop := new()
  prop.artwork = source.texture
  prop.source_region = Rect2i(atlas_origin * TILE_SIZE, tile_extent * TILE_SIZE)
  prop.stone = is_stone
  var half_width := float(prop.source_region.size.x) * 0.5
  prop.position = layer.map_to_local(origin) + Vector2(half_width - 8.0, prop.source_region.size.y - 8.0)
  layer.add_child(prop)
  for cell in cells:
   layer.erase_cell(cell)

func _ready() -> void:
 hits_left = 2 if stone else 1
 add_to_group(&"forest_breakable_props")
 collision_layer = SWORD_TARGET_LAYER
 collision_mask = 0
 monitoring = false
 rng.seed = hash(global_position)
 texture_filter = TEXTURE_FILTER_NEAREST
 local_art = Rect2(Vector2(-source_region.size.x * 0.5, -source_region.size.y), Vector2(source_region.size))
 intact.show_behind_parent = true
 intact.texture = artwork
 intact.region_enabled = true
 intact.region_filter_clip_enabled = true
 intact.region_rect = Rect2(source_region)
 intact.centered = false
 intact.position = local_art.position
 add_child(intact)

 var visible_pixels := artwork.get_image().get_region(source_region).get_used_rect()
 var hit_rect := Rect2(local_art.position + Vector2(visible_pixels.position), Vector2(visible_pixels.size))
 var shape := RectangleShape2D.new()
 shape.size = hit_rect.size
 var collider := CollisionShape2D.new()
 collider.shape = shape
 collider.position = hit_rect.get_center()
 add_child(collider)
 set_process(false)

func take_damage(_amount: int, knockback: Vector2) -> void:
 if hits_left <= 0:
  return
 hits_left -= 1
 var clip: AudioStream = STONE_CRACK if hits_left > 0 else STONE_CRUMBLE
 if not stone:
  clip = PLANT_CUT
 COMBAT_AUDIO.play_prop_impact(self, clip, Vector2(0, -local_art.size.y * 0.5), -9.0)
 var direction := -1.0 if knockback.x < 0.0 else 1.0
 _scatter(direction, (19 if hits_left > 0 else 8) if stone else 15)
 if hits_left > 0:
  var wingtip := Rect2i(source_region.position + Vector2i(0, 6), Vector2i(WINGTIP_WIDTH, 25))
  _throw_fragment(wingtip, local_art.position + Vector2(0, 6), Vector2(-34, -51))
  intact.region_rect = Rect2(source_region.position + Vector2i(WINGTIP_WIDTH, 0), source_region.size - Vector2i(WINGTIP_WIDTH, 0))
  var resting_position := local_art.position + Vector2(WINGTIP_WIDTH, 0)
  intact.position = resting_position
  recoil = create_tween()
  recoil.tween_property(intact, "position", resting_position + Vector2(direction * 3, -1), 0.06)
  recoil.tween_property(intact, "position", resting_position, 0.14)
 else:
  set_deferred("collision_layer", 0)
  if recoil != null and recoil.is_running():
   recoil.kill()
  _break_apart(direction)
 set_process(true)
 queue_redraw()

func _scatter(direction: float, count: int) -> void:
 var palette := STONE_COLORS if stone else PLANT_COLORS
 for i in range(count):
  chips.append({
   "position": Vector2(rng.randf_range(-6.0, 6.0), local_art.size.y * rng.randf_range(-0.72, -0.23)),
   "velocity": Vector2(direction * rng.randf_range(18.0, 66.0) + rng.randf_range(-25.0, 25.0), rng.randf_range(-62.0, -15.0)),
   "life": rng.randf_range(0.25, 0.55 if stone else 0.8),
   "size": rng.randf_range(1.0, 2.5),
   "color": palette[i % palette.size()],
   "region": Rect2(),
  })

func _break_apart(direction: float) -> void:
 var tile_step := 16 if stone else 8
 var stump_height := STONE_BASE_HEIGHT if stone else 9
 intact.region_rect = Rect2(source_region.position.x, source_region.end.y - stump_height, source_region.size.x, stump_height)
 intact.position = Vector2(local_art.position.x, -stump_height)
 var start_x := WINGTIP_WIDTH if stone else 0
 for y in range(0, source_region.size.y - stump_height, tile_step):
  for x in range(start_x, source_region.size.x, tile_step):
   var step := Vector2i(x, y)
   var size_px := Vector2i(mini(tile_step, source_region.size.x - x), mini(tile_step, source_region.size.y - stump_height - y))
   var drift := direction * rng.randf_range(5.0, 17.0) if stone else direction * rng.randf_range(12.0, 45.0)
   var scatter := 12.0 if stone else 26.0
   var velocity := Vector2(drift + rng.randf_range(-scatter, scatter), rng.randf_range(-24.0, -8.0) if stone else rng.randf_range(-55.0, -15.0))
   _throw_fragment(Rect2i(source_region.position + step, size_px), local_art.position + Vector2(step), velocity)

func _throw_fragment(region: Rect2i, origin: Vector2, velocity: Vector2) -> void:
 chips.append({
  "position": origin,
  "velocity": velocity,
  "life": rng.randf_range(0.55, 0.9),
  "size": 1.0,
  "color": Color.WHITE,
  "region": Rect2(region),
 })

func _process(delta: float) -> void:
 for index in range(chips.size() - 1, -1, -1):
  var chip := chips[index]
  chip.life -= delta
  if chip.life <= 0.0:
   if stone and chip.region.has_area() and rubble.size() < 5:
    rubble.append(Vector2(clampf(chip.position.x, -27.0, 25.0), -rng.randf_range(1.0, 3.0)))
   chips.remove_at(index)
   continue
  chip.velocity.y += (220.0 if stone else 112.0) * delta
  chip.position += chip.velocity * delta
  var floor_y: float = -chip.region.size.y
  if chip.position.y > floor_y:
   chip.position.y = floor_y
   chip.velocity *= Vector2(0.7, -0.24)
 queue_redraw()
 if chips.is_empty():
  set_process(false)

func _draw() -> void:
 if stone and hits_left == 1:
  var cracks := [
   PackedVector2Array([Vector2(1,-39),Vector2(4,-34),Vector2(1,-30),Vector2(3,-26),Vector2(-2,-21),Vector2(-1,-15),Vector2(-5,-12)]),
   PackedVector2Array([Vector2(1,-30),Vector2(-4,-32),Vector2(-7,-29),Vector2(-12,-31)]),
   PackedVector2Array([Vector2(3,-26),Vector2(7,-29),Vector2(12,-27),Vector2(16,-30)]),
   PackedVector2Array([Vector2(-2,-21),Vector2(3,-19),Vector2(6,-16)]),
  ]
  for crack: PackedVector2Array in cracks:
   for i in range(crack.size() - 1):
    draw_line(crack[i] + Vector2.DOWN, crack[i + 1] + Vector2.DOWN, Color("#89897b"), 1.0)
    draw_line(crack[i], crack[i + 1], Color("#232529"), 1.0)
 for i in range(rubble.size()):
  var rock := rubble[i].round()
  draw_rect(Rect2(rock + Vector2(-1,0), Vector2(5,2)), Color("#3f4140"))
  draw_rect(Rect2(rock + Vector2(0,-1), Vector2(3,2)), STONE_COLORS[i % 2])
 for chip in chips:
  var ink: Color = chip.color
  ink.a = minf(chip.life * 5.0, 1.0)
  var pixel: Vector2 = chip.position.round()
  if chip.region.has_area():
   draw_texture_rect_region(artwork, Rect2(pixel, chip.region.size), chip.region, ink)
  else:
   if not stone:
    draw_rect(Rect2(pixel - Vector2.ONE, Vector2.ONE * (chip.size + 2.0)), Color(ink, ink.a * 0.25))
   draw_rect(Rect2(pixel, Vector2.ONE * chip.size), ink)
