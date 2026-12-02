@tool
extends Sprite2D

const LEVER_SHEET = preload("res://assets/desert_ending/desert_lever_pull.png")
const FRAME_SIZE := Vector2i(76, 64)
const FINAL_FRAME := 14
const ART_SCALE := 0.55

@export_enum("Either side:0", "Left to right:1", "Right to left:-1") var push_direction: int = 0
var lever_atlas := AtlasTexture.new()

func _ready() -> void:
	lever_atlas.atlas = LEVER_SHEET
	lever_atlas.filter_clip = true
	texture = lever_atlas
	$LeverGlow/Outline.texture = lever_atlas
	reset_pose()

func reset_pose() -> void:
	face_push(-1.0 if push_direction < 0 else 1.0)
	set_pull_frame(0.0)
	$LeverGlow.show()

func face_push(direction: float) -> void:
	flip_h = direction < 0.0
	scale = Vector2.ONE * ART_SCALE
	# Center the axle and keep the sleeper on the original floor line.
	offset = Vector2(2.0 * direction, -5.5)
	$LeverGlow.position.x = 2.0 * direction
	$LeverGlow/Outline.flip_h = flip_h

func can_push_from(player_x: float) -> bool:
	return push_direction == 0 or (global_position.x - player_x) * push_direction > 0.0

func set_pull_frame(frame: float) -> void:
	var index := roundi(frame)
	var cell := Vector2i(index % 5, floori(index / 5.0))
	lever_atlas.region = Rect2(Vector2(cell * FRAME_SIZE), Vector2(FRAME_SIZE))
	if $LeverGlow.visible:
		var outline := $LeverGlow/Outline.material as ShaderMaterial
		var region := lever_atlas.region
		outline.set_shader_parameter("atlas_rect", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
