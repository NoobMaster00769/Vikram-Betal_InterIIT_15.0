@tool
extends Area2D
const LEVER_SHEET = preload("res://assets/desert_ending/desert_lever_pull.png")
const PULL_ANIMATION := &"pull"
const FRAME_SIZE := Vector2i(76,64)
const PROMPT = preload("res://scripts/level/book_interaction_prompt.gd")
@export var ending_path: NodePath = NodePath("../DesertEnding")
var used: bool = false
var prompt: Control
var anchor: Node2D
var ending: Node2D
var art: AnimatedSprite2D

func _ready() -> void:
 collision_layer = 0
 collision_mask = 0
 monitoring = false
 art = $AnimatedSprite2D
 var frames := SpriteFrames.new()
 frames.remove_animation(&"default")
 frames.add_animation(PULL_ANIMATION)
 frames.set_animation_loop(PULL_ANIMATION,false)
 frames.set_animation_speed(PULL_ANIMATION,20.0)
 for index in range(15):
  var frame := AtlasTexture.new()
  frame.atlas = LEVER_SHEET
  var cell := Vector2i(index % 5,floori(index / 5.0))
  frame.region = Rect2(Vector2(cell * FRAME_SIZE),Vector2(FRAME_SIZE))
  var duration := 1.6 if index == 12 or index == 13 else 1.0
  frames.add_frame(PULL_ANIMATION,frame,duration)
 art.sprite_frames = frames
 art.animation = PULL_ANIMATION
 art.centered = false
 # Align the artwork's axle in X and the bottom of the sleeper with the floor.
 art.scale = Vector2.ONE / 3.0
 art.position = Vector2(-12,-5)
 art.texture_filter = TEXTURE_FILTER_NEAREST
 var outline := ShaderMaterial.new()
 outline.shader = preload("res://shaders/desert_lever_outline.gdshader")
 art.material = outline
 art.stop()
 art.frame = 0
 queue_redraw()
 if Engine.is_editor_hint():
  return
 ending = get_node(ending_path)
 anchor = Node2D.new()
 anchor.position = Vector2(-45,10)
 add_child(anchor)
 var ui := CanvasLayer.new()
 ui.layer = 11
 add_child(ui)
 prompt = PROMPT.new()
 ui.add_child(prompt)
 prompt.set_caption("Pull lever")

func can_interact(player: CharacterBody2D) -> bool:
 if used or ending == null or ending.active or player.dying or not player.control_enabled:
  return false
 return player.is_on_floor() and player.attack_left <= 0.0 and player.hurt_left <= 0.0 and player.mount_left <= 0.0 and player.dismount_left <= 0.0 and absf(player.global_position.y-(global_position.y+16)) < 28.0 and player.global_position.distance_to(global_position+Vector2(0,16)) < 64.0

func try_pull(player: CharacterBody2D) -> bool:
 if not can_interact(player):
  return false
 used = true
 art.play(PULL_ANIMATION)
 prompt.set_available(false)
 queue_redraw()
 return ending.activate(player)

func _process(_delta: float) -> void:
 if Engine.is_editor_hint() or prompt == null:
  return
 var player = get_parent().player
 if is_instance_valid(player):
  prompt.set_available(can_interact(player))
  prompt.follow_world(anchor)

func _draw() -> void:
 draw_set_transform(Vector2(0,16),0,Vector2(1,0.2))
 draw_circle(Vector2.ZERO,21,Color(0.94,0.66,0.24,0.12))
 draw_arc(Vector2.ZERO,18,0,TAU,20,Color(0.94,0.70,0.33,0.85),2)
 draw_set_transform(Vector2.ZERO)
