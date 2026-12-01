extends Node2D
## Sweep every step so fast arrows cannot tunnel through Vikram or the ground.
var fight: Node2D
var direction: Vector2 = Vector2.LEFT
var lifetime: float = 0.8
var travelled: float = 0.0
var max_range: float = 155.0

func _physics_process(delta: float) -> void:
	if not fight.active:
		queue_free()
		return
	lifetime -= delta
	var next := global_position + direction * 200.0 * delta
	# Test the swept sword region before the player's hurtbox, including an
	# arrow that enters the swing between physics ticks.
	if fight.player.sword_parry_active() and direction.x * fight.player.facing < 0 and _crosses_guard(global_position, next, fight.player.sword_parry_rect()):
		fight.event_burst(global_position, "parry")
		queue_free()
		return
	travelled += global_position.distance_to(next)
	if travelled >= max_range:
		queue_free()
		return
	var ray := PhysicsRayQueryParameters2D.create(global_position, next, 3)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		if hit.collider == fight.player:
			fight.player.take_damage(1, Vector2(direction.x * 135, -55))
		fight.event_burst(hit.position, "hit")
		queue_free()
		return
	global_position = next
	rotation = direction.angle()
	if lifetime <= 0:
		queue_free()
	queue_redraw()

func _draw() -> void:
	draw_line(Vector2(-15, 0), Vector2(-7, 0), Color(0.7, 0.9, 0.7, 0.25), 2)
	draw_line(Vector2(-7, 0), Vector2(3, 0), Color("e7dcab"), 1.5)
	draw_colored_polygon(PackedVector2Array([Vector2(6, 0), Vector2(1, -2.5), Vector2(1, 2.5)]), Color("a1d4b3"))

func _crosses_guard(a: Vector2, b: Vector2, guard: Rect2) -> bool:
	if guard.has_point(a) or guard.has_point(b):
		return true
	var corners := [guard.position, guard.position + Vector2(guard.size.x, 0), guard.end, guard.position + Vector2(0, guard.size.y)]
	for i: int in range(4):
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false
