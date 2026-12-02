extends Node2D
## Sweep every step so fast arrows cannot tunnel through Vikram or the ground.
var fight: Node2D
var direction: Vector2 = Vector2.LEFT
const SPEED := 225.0
const MAX_RANGE := 282.0
const DAMAGE := 2
var travelled: float = 0.0

func _physics_process(delta: float) -> void:
	if not fight.active or fight.transitioning:
		queue_free()
		return
	var step := minf(SPEED * delta, MAX_RANGE - travelled)
	var next := global_position + direction * step
	# Test the swept sword region before the player's hurtbox, including an
	# arrow that enters the swing between physics ticks.
	if fight.player.sword_parry_active() and direction.x * fight.player.facing < 0 and _crosses_guard(global_position, next, fight.player.sword_parry_rect()):
		_input_devices.pulse("parry")
		fight.event_burst(global_position, "parry")
		fight.play_arrow_parry(global_position)
		queue_free()
		return
	var ray := PhysicsRayQueryParameters2D.create(global_position, next, 3)
	if fight.player._dash_is_invulnerable():
		ray.exclude = [fight.player.get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		if hit.collider == fight.player:
			fight.player.take_damage(DAMAGE, Vector2(direction.x * 135, -55), false)
		fight.event_burst(hit.position, "hit")
		queue_free()
		return
	global_position = next
	rotation = direction.angle()
	travelled += step
	if travelled >= MAX_RANGE:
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

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
