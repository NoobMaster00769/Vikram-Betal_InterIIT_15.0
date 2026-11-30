extends RefCounted
## Feet stay aligned while bodies use native terrain collision and floor snapping.
static func configure(body: CharacterBody2D) -> void:
	body.floor_max_angle = deg_to_rad(72.0)
	body.floor_snap_length = 14.0
	body.floor_constant_speed = true
	body.floor_stop_on_slope = true
	body.safe_margin = 0.03

static func pose(body: CharacterBody2D, sprite: AnimatedSprite2D, mounted: bool, foot_offset: float, delta: float) -> void:
	var angle := body.get_floor_normal().angle() + PI * 0.5 if body.is_on_floor() else 0.0
	if not mounted:
		angle = clampf(angle*0.35,-deg_to_rad(18.0),deg_to_rad(18.0))
	sprite.rotation = lerp_angle(sprite.rotation,angle,minf(1.0,delta*20.0))
	sprite.position = Vector2(0,-32 if mounted else foot_offset).rotated(sprite.rotation)
	if body.is_on_floor() and not mounted:
		var query := PhysicsRayQueryParameters2D.create(body.global_position + Vector2(0,-8),body.global_position + Vector2(0,12),17)
		var ground := body.get_world_2d().direct_space_state.intersect_ray(query)
		if not ground.is_empty() and ground.normal.dot(Vector2.UP) > 0.3:
			sprite.position.y += clampf(ground.position.y-body.global_position.y,-5.0,6.0)
