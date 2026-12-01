extends Control
## Generated PNG artwork; a shader drains only the image's health channel.
var player_style := false
var summon_style := false
var max_value: float = 1.0
var value: float = 1.0:
	set(next):
		if next < value:
			trail_delay = 0.32
		value = next
var trail := 1.0
var trail_delay := 0.0
var initialized := false
var displayed := 1.0
var reduced_motion := false
var artwork: TextureRect
var health_material: ShaderMaterial

static func player_hud_size(viewport_width: float) -> Vector2:
	return Vector2(minf(340.0, viewport_width * 0.34), 80.0)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var preferences := get_node_or_null("/root/Preferences")
	reduced_motion = preferences != null and bool(preferences.values.get("reduced_motion", false))
	var variant := "vikram" if player_style else ("widow" if summon_style else "summoner")
	var source: Texture2D = load("res://assets/ui/vikram_health/%s.png" % variant)
	var atlas := AtlasTexture.new()
	atlas.atlas = source
	# Ignore faint generator alpha specks beyond the actual sprite silhouette.
	atlas.region = Rect2(17, 113, 2137, 491)
	if not player_style:
		atlas.region = Rect2(16, 156, 2139, 440)
	if summon_style:
		atlas.region = Rect2(36, 138, 2101, 542)
	artwork = TextureRect.new()
	artwork.name = "GeneratedHealthArtwork"
	artwork.texture = atlas
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_material = ShaderMaterial.new()
	health_material.shader = preload("res://shaders/vikram_health_texture.gdshader")
	# Bounds use the original PNG's UVs, including its transparent margins.
	var bounds := Vector4(0.224, 0.481, 0.935, 0.579)
	if not player_style:
		bounds = Vector4(0.061, 0.628, 0.94, 0.695)
	if summon_style:
		bounds = Vector4(0.067, 0.639, 0.933, 0.739)
	health_material.set_shader_parameter("channel", bounds)
	artwork.material = health_material
	add_child(artwork)
	artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	var ratio := clampf(value / maxf(1, max_value), 0, 1)
	if not initialized:
		trail = ratio
		displayed = ratio
		initialized = true
	displayed = ratio if reduced_motion else lerpf(displayed, ratio, 1.0 - exp(-delta * 18))
	trail_delay = maxf(0, trail_delay - delta)
	if reduced_motion or ratio > trail:
		trail = ratio
	elif trail_delay <= 0:
		trail = move_toward(trail, ratio, delta * 0.75)
	if health_material != null:
		health_material.set_shader_parameter("health_ratio", displayed)
		health_material.set_shader_parameter("trail_ratio", trail)
		health_material.set_shader_parameter("low_health", player_style and displayed <= 0.25)
