extends Area2D

const COMBAT_AUDIO = preload("res://scripts/combat_audio.gd")
const STONE_CRACK = preload("res://assets/audio/combat/stone_crack.wav")
const STONE_CRUMBLE = preload("res://assets/audio/combat/stone_crumble.wav")
const PLANT_CUT = preload("res://assets/audio/combat/glowing_plant_cut.wav")

const SWORD_TARGET_LAYER := 4
const TILE_SIZE := 16
const STATUE_SHEETS := [
 preload("res://assets/TileSets/Cremation Tileset/Forest Statue Break 1.png"),
 preload("res://assets/TileSets/Cremation Tileset/Forest Statue Break 2.png"),
]
const STATUE_CELL := Vector2i(120, 75)
static var _statue_frames: Array[SpriteFrames] = []
const PLANT_COLORS := [Color("#f6df8d"), Color("#d4af59"), Color("#96854c")]

var artwork: Texture2D
var source_region: Rect2i
var stone: bool
var hits_left: int
var local_art: Rect2
var intact := Sprite2D.new()
var chips: Array[Dictionary] = []
var statue_animation: AnimatedSprite2D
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
 if stone:
  if hits_left == 0:
   set_deferred("collision_layer", 0)
  _play_statue_break()
  return
 var direction := -1.0 if knockback.x < 0.0 else 1.0
 _scatter(direction, 15)
 set_deferred("collision_layer", 0)
 _break_apart(direction)
 set_process(true)
 queue_redraw()

func _play_statue_break() -> void:
 if statue_animation == null:
  if _statue_frames.is_empty():
   for sheet in STATUE_SHEETS:
    var frames := SpriteFrames.new()
    frames.remove_animation(&"default")
    for row in range(2):
     var animation := &"chip" if row == 0 else &"collapse"
     frames.add_animation(animation)
     frames.set_animation_loop(animation, false)
     frames.set_animation_speed(animation, 14.0)
     for index in range(15 if row == 0 else 22):
      var cell := AtlasTexture.new()
      cell.atlas = sheet
      cell.region = Rect2(Vector2(index * STATUE_CELL.x, row * STATUE_CELL.y), Vector2(STATUE_CELL))
      cell.filter_clip = true
      frames.add_frame(animation, cell)
    _statue_frames.append(frames)
  statue_animation = AnimatedSprite2D.new()
  statue_animation.sprite_frames = _statue_frames[posmod(roundi(global_position.x / TILE_SIZE), _statue_frames.size())]
  statue_animation.centered = false
  statue_animation.position = Vector2(-60, -63)
  statue_animation.show_behind_parent = true
  add_child(statue_animation)
  intact.hide()
 statue_animation.play(&"chip" if hits_left == 1 else &"collapse")
 statue_animation.set_frame_and_progress(1, 0.0)

func _scatter(direction: float, count: int) -> void:
 var palette := PLANT_COLORS
 for i in range(count):
  chips.append({
   "position": Vector2(rng.randf_range(-6.0, 6.0), local_art.size.y * rng.randf_range(-0.72, -0.23)),
   "velocity": Vector2(direction * rng.randf_range(18.0, 66.0) + rng.randf_range(-25.0, 25.0), rng.randf_range(-62.0, -15.0)),
   "life": rng.randf_range(0.25, 0.8),
   "size": rng.randf_range(1.0, 2.5),
   "color": palette[i % palette.size()],
   "region": Rect2(),
  })

func _break_apart(direction: float) -> void:
 var tile_step := 8
 var stump_height := 9
 intact.region_rect = Rect2(source_region.position.x, source_region.end.y - stump_height, source_region.size.x, stump_height)
 intact.position = Vector2(local_art.position.x, -stump_height)
 for y in range(0, source_region.size.y - stump_height, tile_step):
  for x in range(0, source_region.size.x, tile_step):
   var step := Vector2i(x, y)
   var size_px := Vector2i(mini(tile_step, source_region.size.x - x), mini(tile_step, source_region.size.y - stump_height - y))
   var drift := direction * rng.randf_range(12.0, 45.0)
   var scatter := 26.0
   var velocity := Vector2(drift + rng.randf_range(-scatter, scatter), rng.randf_range(-55.0, -15.0))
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
   chips.remove_at(index)
   continue
  chip.velocity.y += 112.0 * delta
  chip.position += chip.velocity * delta
  var floor_y: float = -chip.region.size.y
  if chip.position.y > floor_y:
   chip.position.y = floor_y
   chip.velocity *= Vector2(0.7, -0.24)
 queue_redraw()
 if chips.is_empty():
  set_process(false)

func _draw() -> void:
 for chip in chips:
  var ink: Color = chip.color
  ink.a = minf(chip.life * 5.0, 1.0)
  var pixel: Vector2 = chip.position.round()
  if chip.region.has_area():
   draw_texture_rect_region(artwork, Rect2(pixel, chip.region.size), chip.region, ink)
  else:
   draw_rect(Rect2(pixel - Vector2.ONE, Vector2.ONE * (chip.size + 2.0)), Color(ink, ink.a * 0.25))
   draw_rect(Rect2(pixel, Vector2.ONE * chip.size), ink)
