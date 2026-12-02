extends RefCounted
## Feet stay aligned while bodies use native terrain collision and floor snapping.
const MOUNTED_GROUND_OFFSET := -30.0

static func configure(body: CharacterBody2D) -> void:
	body.floor_max_angle = deg_to_rad(72.0)
	body.floor_snap_length = 14.0
	body.floor_constant_speed = true
	body.floor_stop_on_slope = true
	body.safe_margin = 0.03

static func pose(body: CharacterBody2D, sprite: AnimatedSprite2D, mounted: bool, foot_offset: float, delta: float) -> void:
	var grounded := body.is_on_floor()
	var ground: Dictionary = {}
	if grounded:
		var query := PhysicsRayQueryParameters2D.create(body.global_position + Vector2(0,-8),body.global_position + Vector2(0,12),17)
		query.exclude = [body.get_rid()]
		ground = body.get_world_2d().direct_space_state.intersect_ray(query)
	# A capsule touching a square corner reports a diagonal collision normal.
	# Only the actual terrain beneath the feet can define a visual slope.
	var supported: bool = not ground.is_empty() and ground.normal.dot(Vector2.UP) >= cos(body.floor_max_angle)
	var angle: float = ground.normal.angle() + PI * 0.5 if supported else 0.0
	if not mounted:
		angle = clampf(angle*0.35,-deg_to_rad(18.0),deg_to_rad(18.0))
	sprite.rotation = lerp_angle(sprite.rotation,angle,minf(1.0,delta*20.0))
	if mounted:
		foot_offset = -32.0
		if grounded:
			# The 64 px sheets leave a row below the hooves. Some galloping clips lift them
			# another two rows in frame 2.
			foot_offset = MOUNTED_GROUND_OFFSET
			if sprite.frame == 2 and sprite.animation in [&"run", &"attack", &"attack_down", &"down"]:
				foot_offset += 2.0
	sprite.position = Vector2(0, foot_offset).rotated(sprite.rotation)
	if supported and not mounted:
		sprite.position.y += clampf(ground.position.y-body.global_position.y,-5.0,6.0)

static func has_support(body: CharacterBody2D) -> bool:
	var query := PhysicsRayQueryParameters2D.create(body.global_position + Vector2(0,-8),body.global_position + Vector2(0,12),17)
	query.exclude = [body.get_rid()]
	var ground := body.get_world_2d().direct_space_state.intersect_ray(query)
	return not ground.is_empty() and ground.normal.dot(Vector2.UP) >= cos(body.floor_max_angle)
