@tool
extends Marker2D
## Drag or duplicate this marker; foot previews use the supplied bandit skins.
# Canvas draw commands keep texture RIDs, not the local Texture2D reference.
# Retain sheets until the editor renders them; also tolerate live script reloads.
func _process(_delta: float) -> void:
 if Engine.is_editor_hint() and not has_node("_PreviewTextureCache") and mounted_count + foot_count > 0:
  queue_redraw()

func _preview_sheet(path: String) -> Texture2D:
 # Retain resources on an unowned internal node; nothing is saved to the scene.
 var cache := get_node_or_null("_PreviewTextureCache")
 if cache == null:
  cache = Node.new()
  cache.name = "_PreviewTextureCache"
  add_child(cache,false,Node.INTERNAL_MODE_BACK)
 var key := StringName("sheet_%d" % path.hash())
 if not cache.has_meta(key):
  cache.set_meta(key,load(path))
 return cache.get_meta(key) as Texture2D

@export var enabled: bool = true:
 set(value):
  enabled = value
  queue_redraw()
@export_range(0,32,1) var mounted_count: int = 1:
 set(value):
  mounted_count = value
  queue_redraw()
@export_range(0,32,1) var foot_count: int = 0:
 set(value):
  foot_count = value
  queue_redraw()
@export_range(20,160,1) var spacing: float = 48.0:
 set(value):
  spacing = value
  queue_redraw()
@export_enum("Short-Hair","Tied-Hair","Shaved") var skin: String = "Short-Hair":
 set(value):
  skin = value
  queue_redraw()
@export_enum("Jet-Black","Deep-Brown","Dark-Grey","Dark-Wheat","Charcoal-Grey","Espresso-Brown") var coat: String = "Deep-Brown":
 set(value):
  coat = value
  queue_redraw()
@export_range(1,500,1) var enemy_health: int = 75
@export_range(0,1000,1) var detection_range: float = 255.0
@export_range(0,1000,1) var chase_distance: float = 220.0

func _draw() -> void:
 if not Engine.is_editor_hint():
  return
 var tint := Color.WHITE if enabled else Color(0.5,0.5,0.5,0.35)
 for i in mounted_count + foot_count:
  var x := float(i) * spacing
  if i < mounted_count:
   var sheet := _preview_sheet("res://assets/Pabuji-Mounted-Animations/Bandits/%s/%s/Idle.png" % [skin,coat])
   draw_texture_rect_region(sheet,Rect2(x-32,-64,64,64),Rect2(0,0,64,64),tint)
  else:
   var sheet := _preview_sheet("res://assets/bandits/%s/on_foot/Idle.png" % skin)
   draw_texture_rect_region(sheet,Rect2(x-32,-47,64,48),Rect2(0,0,64,48),tint)
  draw_line(Vector2(x-7,0),Vector2(x+7,0),Color("e6b15d"),1)
 draw_string(ThemeDB.fallback_font,Vector2(-20,-72),"M:%d  F:%d" % [mounted_count,foot_count],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("f4d492"))

func spawn_enemies(level: Node2D) -> Array[CharacterBody2D]:
 var enemies: Array[CharacterBody2D] = []
 if not enabled:
  return enemies
 for i in mounted_count + foot_count:
  var enemy := preload("res://scripts/level/desert_bandit.gd").new()
  enemy.name = "%s_Bandit%d" % [name,i]
  enemy.mounted = i < mounted_count
  enemy.position = level.to_local(to_global(Vector2(float(i)*spacing,0)))
  enemy.skin = skin
  enemy.coat = coat
  enemy.max_health = enemy_health
  enemy.detection_range = detection_range
  enemy.chase_distance = chase_distance
  level.add_child(enemy)
  enemies.append(enemy)
 return enemies
