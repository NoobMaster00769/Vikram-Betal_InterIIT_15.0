@tool
extends Node2D
signal finished
@export var rise_duration: float = 0.9
@export_range(32.0,70.0,1.0) var gate_lift: float = 40.0
var active: bool = false
var completed: bool = false
var cage_window: Control
var cage: TextureRect
var sequence: Tween
var cows_remaining: int = 0
var escaped_cows: int = 0

func _ready() -> void:
 texture_filter = TEXTURE_FILTER_NEAREST
 cage_window = Control.new()
 cage_window.name = "CageRiseWindow"
 cage_window.position = Vector2(-96,-60)
 cage_window.size = Vector2(192,60)
 cage_window.clip_contents = false
 cage_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
 cage_window.z_index = 12
 add_child(cage_window)
 var fixed_frame := TextureRect.new()
 fixed_frame.name = "FixedCageBody"
 var fixed_image := AtlasTexture.new()
 fixed_image.atlas = preload("res://assets/desert_ending/cattle_cage_oak_iron.svg")
 fixed_image.region = Rect2(16,0,176,60)
 fixed_frame.texture = fixed_image
 fixed_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 fixed_frame.position = Vector2(16,0)
 fixed_frame.size = Vector2(176,60)
 fixed_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
 cage_window.add_child(fixed_frame)
 cage = TextureRect.new()
 cage.name = "Cage"
 var image := AtlasTexture.new()
 image.atlas = preload("res://assets/desert_ending/cattle_cage_oak_iron.svg")
 image.region = Rect2(0,0,16,60)
 cage.texture = image
 cage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 cage.size = Vector2(16,60)
 cage.mouse_filter = Control.MOUSE_FILTER_IGNORE
 cage_window.add_child(cage)
 cage.position.y = 0.0
 cage_window.visible = true
 cage_window.modulate.a = 1.0

func activate(player: CharacterBody2D) -> bool:
 if active or completed or player.dying:
  return false
 active = true
 player.control_enabled = false
 player.velocity = Vector2.ZERO
 player.sprite.play("idle")
 var level = get_parent()
 cage_window.show()
 sequence = create_tween()
 var reduced: bool = level.juice.reduced_motion()
 if reduced:
  level.camera.position = global_position+Vector2(-40,-70)
 else:
  sequence.tween_property(level.camera,"position",global_position+Vector2(-40,-70),0.35).set_trans(Tween.TRANS_SINE)
 sequence.tween_property(cage,"position:y",-gate_lift,0.25 if reduced else rise_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 sequence.tween_callback(_settle)
 sequence.tween_callback(_free_cows)
 return true

func _settle() -> void:
 var level = get_parent()
 level.juice.add_shake(1.6)
 level.juice.emit_dust(position+Vector2(-86,0),9,32)
 level.juice.emit_dust(position+Vector2(86,0),9,32)

func _free_cows() -> void:
 var cows: Array[Node] = []
 for child in get_children():
  if child.has_method("release_to"):
   cows.append(child)
 cows_remaining = cows.size()
 if cows_remaining == 0:
  _complete()
  return
 for i in cows.size():
  var cow = cows[i]
  cow.escaped.connect(_on_cow_escaped,CONNECT_ONE_SHOT)
  var release := create_tween()
  release.tween_interval(float(i)*0.12)
  release.tween_callback(cow.release_to.bind(Vector2(-240+float(i)*56,0)))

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
