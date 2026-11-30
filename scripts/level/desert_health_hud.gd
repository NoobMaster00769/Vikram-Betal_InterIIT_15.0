extends Control
## Supplied pixel frame, adapted with brass and a Rajasthani sun badge.
var player: CharacterBody2D
var health_bar: ProgressBar
var frame: TextureRect
var damage_trail: ColorRect
var trail_tween: Tween
var first_update: bool = true
const FILL_SIZE := Vector2(225,16)

func _ready() -> void:
 mouse_filter = MOUSE_FILTER_IGNORE
 texture_filter = TEXTURE_FILTER_NEAREST
 set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
 offset_left = -310
 offset_right = -30
 offset_top = 24
 offset_bottom = 77
 var backing := ColorRect.new()
 backing.position = Vector2(48,16)
 backing.size = FILL_SIZE
 backing.color = Color("302419")
 backing.mouse_filter = MOUSE_FILTER_IGNORE
 add_child(backing)
 damage_trail = ColorRect.new()
 damage_trail.name = "DamageTrail"
 damage_trail.position = backing.position
 damage_trail.size = FILL_SIZE
 damage_trail.color = Color("c49143")
 damage_trail.mouse_filter = MOUSE_FILTER_IGNORE
 add_child(damage_trail)
 health_bar = ProgressBar.new()
 health_bar.name = "HealthFill"
 health_bar.show_percentage = false
 health_bar.mouse_filter = MOUSE_FILTER_IGNORE
 var fill := StyleBoxFlat.new()
 fill.bg_color = Color("b64328")
 health_bar.add_theme_stylebox_override("background",StyleBoxEmpty.new())
 health_bar.add_theme_stylebox_override("fill",fill)
 health_bar.position = backing.position
 health_bar.size = FILL_SIZE
 add_child(health_bar)
 frame = TextureRect.new()
 frame.name = "PixelFrame"
 var atlas := AtlasTexture.new()
 atlas.atlas = preload("res://assets/ui/pixel_health/pabuji_health_frame.png")
 # Trim transparent generator padding in the resource, preserving the PNG.
 atlas.region = Rect2(0,160,2169,410)
 frame.texture = atlas
 frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 frame.size = Vector2(280,53)
 frame.mouse_filter = MOUSE_FILTER_IGNORE
 add_child(frame)
 player.health_changed.connect(_update_health)
 _update_health(player.health,player.max_health)

func _update_health(current: int, maximum: int) -> void:
 health_bar.max_value = maximum
 health_bar.value = current
 var target := FILL_SIZE.x * clampf(float(current) / maxi(1,maximum),0,1)
 if trail_tween != null:
  trail_tween.kill()
 var preferences := get_node_or_null("/root/Preferences")
 var reduced: bool = preferences != null and preferences.values.get("reduced_motion",false)
 if first_update or reduced or target >= damage_trail.size.x:
  damage_trail.size.x = target
 else:
  trail_tween = create_tween()
  trail_tween.tween_interval(0.3)
  trail_tween.tween_property(damage_trail,"size:x",target,0.35)
 first_update = false
