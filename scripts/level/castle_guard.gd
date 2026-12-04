extends CharacterBody2D
signal knocked_down
@export_enum("pagri", "helmet") var kind: String = "pagri"
@export var point_a: Vector2
@export var point_b: Vector2
@export var patrol_speed: float = 25.0
@export var view_range: float = 145.0
@export var stationary: bool = false
@export var initial_facing: float = 1.0
var facing: float = 1.0
var suspicion: float = 0.0
var resting: bool = false
var turn_wait: float = 0.0
var target_b: bool = true
var sprite: AnimatedSprite2D
var level: Node2D
var rest_time: float = 0.0
var blocked_time: float = 0.0
const ALERT_MEMORY: float = 1.1
const CLOSE_CATCH_DISTANCE: float = 32.0
const CONE_STEPS: int = 24
# Both guard sprites share the same eye position relative to their feet.
const GUARD_EYE := Vector2(5, -47)
const PLAYER_HEAD := Vector2(0, -46)
const STONE_STEP := preload("res://assets/audio/movement/step_stone_guard.wav")
const STEP_RANGE := 300.0
var _step_audio: AudioStreamPlayer2D
var alert_left: float = 0.0
var last_seen_x: float = 0.0
var vision_polygon := PackedVector2Array()

func _ready() -> void:
	level = get_parent().get_parent()
	sprite = $Animation
	_step_audio = AudioStreamPlayer2D.new()
	_step_audio.stream = STONE_STEP
	_step_audio.volume_db = -3.0
	_step_audio.max_distance = STEP_RANGE
	_step_audio.attenuation = 3.0
	_step_audio.position = Vector2(0, -10)
	add_child(_step_audio)
	sprite.frame_changed.connect(_on_step_frame_changed)
	facing = initial_facing
	sprite.flip_h = facing > 0
	sprite.play("idle" if stationary else "walk")

func _physics_process(delta: float) -> void:
	_update_step_floor_volume()
	if level.retrying:
		return
	if resting:
		rest_time += delta
		queue_redraw()
		return
	_update_detection(delta)
	if level.retrying:
		velocity.x = 0
		sprite.play("idle")
		queue_redraw()
		return
	turn_wait = maxf(0,turn_wait-delta)
	if alert_left > 0:
		if absf(last_seen_x-global_position.x) > 1:
			facing = signf(last_seen_x-global_position.x)
	elif not stationary and turn_wait <= 0:
		var destination := point_b if target_b else point_a
		if absf(position.x-destination.x) < 3:
			target_b = not target_b
			turn_wait = 0.8
		if turn_wait <= 0:
			facing = signf((point_b if target_b else point_a).x-position.x)
			if is_on_floor() and not _floor_ahead(facing):
				target_b = not target_b
				facing = -facing
				turn_wait = 0.5
	velocity.x = facing*patrol_speed if not stationary and turn_wait <= 0 and alert_left <= 0 else 0.0
	velocity.y = minf(velocity.y+720*delta,470)
	var previous_x := position.x
	var walking := absf(velocity.x) > 1
	move_and_slide()
	if not is_on_floor() and velocity.y >= 0:
		apply_floor_snap()
	# Collision can stop a patrol before it reaches its endpoint. Measure actual
	# travel: move_and_slide may remove the horizontal velocity on contact.
	if walking and is_on_floor() and absf(position.x-previous_x) < patrol_speed*delta*0.1:
		blocked_time += delta
		if blocked_time >= 0.35:
			target_b = not target_b
			facing = -facing
			turn_wait = 0.5
			blocked_time = 0
	else:
		blocked_time = 0
	sprite.flip_h = facing > 0
	sprite.play("walk" if absf(velocity.x)>1 else "idle")
	vision_polygon = _visible_cone()
	queue_redraw()

func _on_step_frame_changed() -> void:
	if resting or level.retrying:
		return
	if sprite.animation != &"walk" or sprite.frame not in [1, 5] or not is_on_floor() or absf(velocity.x) < 1.0:
		return
	_update_step_floor_volume()
	_step_audio.play()

func _update_detection(delta: float) -> void:
	alert_left = maxf(0,alert_left-delta)
	var player: CharacterBody2D = level.player
	if player.hidden_in_cover:
		suspicion = maxf(0,suspicion-delta*0.5)
		return
	var offset := player.global_position-global_position
	var takedown_in_progress: bool = player.takedown_target == self and player.action_left > 0
	var visible_player := can_see_player()
	# Close catches obey exactly the same cone and walls as ordinary vision.
	if visible_player and absf(offset.y) < 20 and absf(offset.x) <= CLOSE_CATCH_DISTANCE and not takedown_in_progress:
		suspicion = 1
		level.caught(self)
		return
	if visible_player:
		var closeness := 1.0-clampf(offset.length()/view_range,0,1)
		suspicion = minf(1,suspicion+delta*lerpf(1.2,5.5,closeness))
		alert_left = ALERT_MEMORY
		last_seen_x = player.global_position.x
	elif alert_left <= 0:
		suspicion = maxf(0,suspicion-delta*0.5)
	if suspicion >= 1:
		level.caught(self)

func _floor_ahead(direction: float) -> bool:
	var at := global_position+Vector2(direction*14,0)
	var ray := PhysicsRayQueryParameters2D.create(at+Vector2(0,-18),at+Vector2(0,22),1)
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func can_see_player() -> bool:
	var player: CharacterBody2D = level.player
	if resting or player.hidden_in_cover or level.retrying:
		return false
	vision_polygon = _visible_cone()
	var target := to_local(_player_sight_point())
	if vision_polygon.size() < 3 or not Geometry2D.is_point_in_polygon(target,vision_polygon):
		return false
	return _clear_sight_to_player()

func _cone_origin() -> Vector2:
	return Vector2(facing * GUARD_EYE.x, GUARD_EYE.y)

func _player_sight_point() -> Vector2:
	# Check the head so a player directly ahead can still be seen at close range.
	return level.player.to_global(PLAYER_HEAD)

func _visible_cone() -> PackedVector2Array:
	var origin := _cone_origin()
	var world_origin := to_global(origin)
	var polygon := PackedVector2Array([origin])
	var space := get_world_2d().direct_space_state
	for i: int in range(CONE_STEPS+1):
		var endpoint := Vector2(facing*view_range,lerpf(-63,0,float(i)/CONE_STEPS))
		var ray := PhysicsRayQueryParameters2D.create(world_origin,to_global(endpoint),1)
		ray.hit_from_inside = true
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			# An eye inside a wall has no view out through that wall.
			if world_origin.distance_squared_to(hit.position) < 0.0001:
				return PackedVector2Array()
			endpoint = to_local(hit.position)
		polygon.append(endpoint)
	return polygon

func _clear_sight_to_player() -> bool:
	var eye := to_global(_cone_origin())
	var target := _player_sight_point()
	var ray := PhysicsRayQueryParameters2D.create(eye,target,1)
	ray.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func can_takedown(player: CharacterBody2D) -> bool:
	var offset: Vector2 = player.global_position-global_position
	return kind == "pagri" and not resting and suspicion < 0.6 and player.is_on_floor() and absf(offset.y)<12 and absf(offset.x)<30 and offset.x*facing < -5

func knock_down() -> void:
	if resting:
		return
	resting = true
	_step_audio.stop()
	level.play_interaction_sound(level.GUARD_KNOCKDOWN_SOUND, -10.0)
	suspicion = 0
	alert_left = 0
	velocity = Vector2.ZERO
	sprite.rotation = 0
	sprite.position = Vector2.ZERO
	sprite.play("rest")
	level.burst(global_position+Vector2(0,-12),18,Color("c5ae7c"))
	knocked_down.emit()

func reset_guard() -> void:
	resting = false
	suspicion = 0
	position = point_a
	velocity = Vector2.ZERO
	facing = initial_facing
	sprite.flip_h = facing > 0
	sprite.play("idle" if stationary else "walk")
	rest_time = 0
	target_b = true
	turn_wait = 0
	blocked_time = 0
	alert_left = 0
	last_seen_x = global_position.x
	sprite.rotation = 0
	sprite.position = Vector2.ZERO

func detection_stage() -> int:
	if resting or suspicion <= 0.02:
		return 0
	if suspicion >= 1.0:
		return 3
	return 2 if suspicion >= 0.5 else 1

func _draw() -> void:
	draw_set_transform(Vector2(0,-1),0,Vector2(1,0.24))
	draw_circle(Vector2.ZERO,10,Color(0.02,0.02,0.04,0.3))
	draw_set_transform(Vector2.ZERO)
	if resting:
		var z := Vector2(4+sin(rest_time*2)*2,-19-fmod(rest_time*5,10))
		draw_string(ThemeDB.fallback_font,z,"z",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color(0.8,0.77,0.62,0.65))
		return
	# Draw the same wall-clipped polygon used by detection, including node scale.
	var tint := Color(0.83,0.69,0.36,0.09+suspicion*0.13)
	if suspicion>0.4:
		tint = Color(0.94,0.39,0.19,0.14+suspicion*0.1)
	if vision_polygon.size() >= 3:
		draw_colored_polygon(vision_polygon,tint)
	var marks := detection_stage()
	if marks > 0:
		var ink := Color("f1d363") if marks == 1 else (Color("ef9845") if marks == 2 else Color("f3514e"))
		# Pixel-built punctuation stays legible at gameplay zoom without a font.
		for i: int in range(marks):
			var at := Vector2((i-(marks-1)*0.5)*6,-76)
			draw_rect(Rect2(at-Vector2.ONE,Vector2(4,9)),Color("251b22"))
			draw_rect(Rect2(at+Vector2(-1,9),Vector2(4,4)),Color("251b22"))
			draw_rect(Rect2(at,Vector2(2,7)),ink)
			draw_rect(Rect2(at+Vector2(0,10),Vector2(2,2)),ink)

func _update_step_floor_volume() -> void:
	if not is_instance_valid(level.player):
		return
	var gap := absf(global_position.y - level.player.global_position.y)
	_step_audio.volume_db = -3.0 - 28.0 * smoothstep(40.0, 140.0, gap)
