@tool
extends Node2D
signal cleared_gate
## Uses the stock 48x32 idle and grazing rows, with staggered grazing cycles.
@export_enum("Brown","Spotted") var coat: String = "Brown"
@export var face_left: bool = false
@export_range(0.0,6.0,0.1) var phase: float = 0.0
var sprite: AnimatedSprite2D
var grazing: bool = false
var cycle: float = 0.0
var walking_out: bool = false
var freed: bool = false
var escape_target_x: float
var escape_gate_x: float
var passed_gate: bool = false
var _escape_start_x: float
var _escape_speed: float
const WALK_CYCLE_DISTANCE := 9.0

func _ready() -> void:
 texture_filter = TEXTURE_FILTER_NEAREST
 sprite = AnimatedSprite2D.new()
 sprite.name = "CowAnimation"
 var sheet: Texture2D = load("res://assets/TileSets/Desert Tileset/Pabuji-Cow-Concept-Brown.png" if coat == "Brown" else "res://assets/TileSets/Desert Tileset/Pabuji-Cow-Concept-White.png")
 var frames := SpriteFrames.new()
 frames.remove_animation("default")
 for entry in [["idle",1,4,4.0],["eat",3,9,6.0],["walk",2,6,8.0]]:
  frames.add_animation(entry[0])
  frames.set_animation_loop(entry[0],true)
  frames.set_animation_speed(entry[0],entry[3])
  for i in int(entry[2]):
   var texture := AtlasTexture.new()
   texture.atlas = sheet
   texture.region = Rect2(i*48,int(entry[1])*32,48,32)
   frames.add_frame(entry[0],texture)
 sprite.sprite_frames = frames
 sprite.position = Vector2(0,-16)
 sprite.flip_h = face_left
 add_child(sprite)
 cycle = 1.5+phase
 sprite.play("idle")

func _process(delta: float) -> void:
 if Engine.is_editor_hint() or sprite == null:
  return
 if walking_out:
  position.x = move_toward(position.x, escape_target_x, _escape_speed * delta)
  # Advance the existing walk frames by distance, so slower cows take slower steps.
  var frame_count := sprite.sprite_frames.get_frame_count(&"walk")
  var stride_frame := absf(position.x - _escape_start_x) * frame_count / WALK_CYCLE_DISTANCE
  sprite.set_frame_and_progress(posmod(floori(stride_frame), frame_count), fposmod(stride_frame, 1.0))
  if position.x < escape_gate_x and not passed_gate:
   passed_gate = true
   if z_index < 12:
    z_index += 13
   cleared_gate.emit()
  if is_equal_approx(position.x, escape_target_x):
   walking_out = false
   freed = true
   cycle = 1.5+phase
   sprite.flip_h = face_left
   sprite.play("idle")
  return
 cycle -= delta
 if cycle <= 0:
  grazing = not grazing
  cycle = 4.5+phase*0.3 if grazing else 2.0+phase*0.4
  sprite.play("eat" if grazing else "idle")

func release_to(target_x: float, gate_x: float, walk_speed: float) -> void:
 if freed or walking_out:
  return
 escape_target_x = target_x
 escape_gate_x = gate_x
 _escape_start_x = position.x
 _escape_speed = walk_speed
 grazing = false
 walking_out = true
 sprite.flip_h = true
 sprite.play("walk")
 sprite.pause()
