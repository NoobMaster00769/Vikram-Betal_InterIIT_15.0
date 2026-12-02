@tool
extends Node2D
signal finished
@export var rise_duration: float = 0.9
const CAGE_ART = preload("res://assets/desert_ending/cattle_cage_round_hinge.svg")
const HINGE_POSITION := Vector2(8,6)
const OPEN_ANGLE := 90.0
const BAR_SECTION_WIDTH := 21
const CAGE_LEFT := -243.0
const EXTRA_BAR_SECTIONS := 2
const CAGE_EXTENSION := BAR_SECTION_WIDTH * EXTRA_BAR_SECTIONS
const HERD_FLOOR_Y := 0.0
const HERD_SETTLE_TIME := 0.18
var active: bool = false
var completed: bool = false
var cage_window: Control
var cage: TextureRect
var hinge_pin: TextureRect
var sequence: Tween
var cows_remaining: int = 0
var escaped_cows: int = 0
var cows: Array[Node] = []

func _ready() -> void:
 texture_filter = TEXTURE_FILTER_NEAREST
 for child in get_children():
  if child.has_method("release_to"):
   cows.append(child)
 cows_remaining = cows.size()
 cage_window = Control.new()
 cage_window.name = "CageRiseWindow"
 # The lower beam starts at texture row 50, three pixels above the floor.
 cage_window.position = Vector2(CAGE_LEFT,-53)
 cage_window.size = Vector2(192+CAGE_EXTENSION,60)
 cage_window.clip_contents = false
 cage_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
 cage_window.z_index = 12
 add_child(cage_window)
 _add_cage_piece("GateFrame",Rect2(16,0,38,60),Vector2(16,0))
 for section in EXTRA_BAR_SECTIONS:
  _add_cage_piece("HerdCageBar%d" % section,Rect2(54,0,BAR_SECTION_WIDTH,60),
   Vector2(54+section*BAR_SECTION_WIDTH,0))
 _add_cage_piece("FixedCageBody",Rect2(54,0,138,60),Vector2(54+CAGE_EXTENSION,0))
 cage = _add_cage_piece("Cage",Rect2(0,0,16,60),Vector2.ZERO)
 cage.pivot_offset = HINGE_POSITION
 _add_cage_piece("RoundHinge",Rect2(192,0,18,15),HINGE_POSITION-Vector2(7,7))
 hinge_pin = _add_cage_piece("HingePin",Rect2(210,0,7,7),HINGE_POSITION-Vector2(3.5,3.5))
 hinge_pin.pivot_offset = Vector2(3.5,3.5)

func _add_cage_piece(piece_name: String, region: Rect2, origin: Vector2) -> TextureRect:
 var image := AtlasTexture.new()
 image.atlas = CAGE_ART
 image.region = region
 image.filter_clip = true
 var piece := TextureRect.new()
 piece.name = piece_name
 piece.texture = image
 piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 piece.position = origin
 piece.size = region.size
 piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
 cage_window.add_child(piece)
 return piece

func activate(player: CharacterBody2D) -> bool:
 var level = get_parent()
 if active or completed or player.dying or not player.control_enabled:
  return false
 active = true
 player.control_enabled = false
 player.velocity = Vector2.ZERO
 player.sprite.play("idle")
 cage_window.show()
 sequence = create_tween()
 var reduced: bool = level.juice.reduced_motion()
 var camera_focus := global_position + Vector2(cage_window.position.x + cage_window.size.x * 0.5 - 55.0, -70)
 if reduced:
  level.camera.position = camera_focus
 else:
  sequence.tween_property(level.camera,"position",camera_focus,0.35).set_trans(Tween.TRANS_SINE)
 var swing_time := 0.25 if reduced else rise_duration
 sequence.tween_property(cage,"rotation_degrees",OPEN_ANGLE,swing_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
 sequence.parallel().tween_property(hinge_pin,"rotation_degrees",OPEN_ANGLE,swing_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
 sequence.tween_callback(_settle)
 if not cows.is_empty():
  # The display offsets inside the cage are only for composition.
  for i in cows.size():
   var settling := sequence if i == 0 else sequence.parallel()
   settling.tween_property(cows[i], "position:y", HERD_FLOOR_Y, HERD_SETTLE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
  sequence.tween_callback(_free_cows)
 else:
  sequence.tween_callback(_free_cows)
 return true

func _settle() -> void:
 var level = get_parent()
 level.juice.add_shake(1.6)
 level.juice.emit_dust(position+Vector2(cage_window.position.x+10,0),9,32)
 level.juice.emit_dust(position+Vector2(86,0),9,32)

func _free_cows() -> void:
 if cows_remaining == 0:
  _complete()
  return
 # Give the lead cows a small head start so the group streams out together.
 cows.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.x < b.position.x)
 var gate_x := cage_window.position.x
 for i in cows.size():
  var cow = cows[i]
  cow.escaped.connect(_on_cow_escaped, CONNECT_ONE_SHOT)
  var release := create_tween()
  release.tween_interval(i * 0.045)
  # Spread the herd across uneven stopping points beyond the gate.
  var exit_x := gate_x - 46.0 - (cows.size() - 1 - i) * 15.0 + randf_range(-4.0, 4.0)
  release.tween_callback(cow.release_to.bind(exit_x, gate_x))

func _on_cow_escaped() -> void:
 cows_remaining -= 1
 escaped_cows += 1
 if cows_remaining == 0:
  sequence = create_tween()
  sequence.tween_interval(0.3)
  sequence.tween_callback(_complete)

func _complete() -> void:
 if completed:
  return
 completed = true
 finished.emit()
