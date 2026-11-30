extends CharacterBody2D
@export_enum("pagri", "helmet") var kind: String = "pagri"
@export var point_a: Vector2
@export var point_b: Vector2
@export var patrol_speed: float = 25.0
@export var view_range: float = 145.0
var facing: float = 1.0
var suspicion: float = 0.0
var resting: bool = false
var turn_wait: float = 0.0
var target_b: bool = true
var sprite := AnimatedSprite2D.new()
var level: Node2D
var rest_time: float = 0.0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 6
	floor_max_angle = deg_to_rad(55)
	var capsule := CapsuleShape2D.new()
	capsule.radius = 7
	capsule.height = 49
	var shape := CollisionShape2D.new()
	shape.shape = capsule
	shape.position.y = -24.5
	add_child(shape)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var sheet: Texture2D = load("res://assets/marvi/guard_%s.png" % kind)
	for clip: String in ["idle", "walk"]:
		frames.add_animation(clip)
		frames.set_animation_speed(clip,9)
		for i: int in range(1 if clip == "idle" else 7):
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(20 if clip == "idle" else i*128+48,0 if clip == "idle" else 240,80,80)
			frames.add_frame(clip,atlas)
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.offset = Vector2(-40,-64)
	add_child(sprite)
	sprite.play("walk")

func _physics_process(delta: float) -> void:
	if level.retrying:
		return
	if resting:
		rest_time += delta
		queue_redraw()
		return
	turn_wait = maxf(0,turn_wait-delta)
	var destination := point_b if target_b else point_a
	if absf(position.x-destination.x) < 3:
		target_b = not target_b
		turn_wait = 0.8
	if turn_wait <= 0:
		facing = signf((point_b if target_b else point_a).x-position.x)
	velocity.x = facing*patrol_speed if turn_wait <= 0 else 0.0
	velocity.y = minf(velocity.y+720*delta,470)
	move_and_slide()
	sprite.flip_h = facing > 0
	sprite.play("walk" if absf(velocity.x)>1 else "idle")
	var visible_player := can_see_player()
	suspicion = clampf(suspicion + delta*(1.15 if visible_player else -0.75),0,1)
	if suspicion >= 1:
		level.caught()
	queue_redraw()

func can_see_player() -> bool:
	var player: CharacterBody2D = level.player
	if player.hidden_in_cover or level.retrying:
		return false
	var eye := global_position+Vector2(facing*5,-42)
	var offset: Vector2 = player.global_position+Vector2(0,-25)-eye
	if offset.x*facing <= 0 or offset.length()>view_range or absf(offset.y)>absf(offset.x)*0.42+15:
		return false
	var ray := PhysicsRayQueryParameters2D.create(eye,eye+offset,1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func can_takedown(player: CharacterBody2D) -> bool:
	var offset: Vector2 = player.global_position-global_position
	return kind == "pagri" and not resting and suspicion < 0.6 and player.is_on_floor() and absf(offset.y)<12 and absf(offset.x)<30 and offset.x*facing < -5

func knock_down() -> void:
	if resting:
		return
	resting = true
	suspicion = 0
	velocity = Vector2.ZERO
	sprite.play("idle")
	var tween := create_tween().set_parallel(true)
	tween.tween_property(sprite,"rotation",-facing*PI*0.5,0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(sprite,"position:y",-4.0,0.25)
	level.burst(global_position+Vector2(0,-12),18,Color("c5ae7c"))

func reset_guard() -> void:
	resting = false
	suspicion = 0
	position = point_a
	velocity = Vector2.ZERO
	facing = 1
	target_b = true
	turn_wait = 0
	sprite.rotation = 0
	sprite.position = Vector2.ZERO

func _draw() -> void:
	draw_set_transform(Vector2(0,-1),0,Vector2(1,0.24))
	draw_circle(Vector2.ZERO,10,Color(0.02,0.02,0.04,0.3))
	draw_set_transform(Vector2.ZERO)
	if resting:
		var z := Vector2(4+sin(rest_time*2)*2,-19-fmod(rest_time*5,10))
		draw_string(ThemeDB.fallback_font,z,"z",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color(0.8,0.77,0.62,0.65))
		return
	# A quiet, readable cone on the floor; detection itself uses an occluded eye ray.
	var tint := Color(0.83,0.69,0.36,0.045+suspicion*0.13)
	if suspicion>0.4:
		tint = Color(0.94,0.39,0.19,0.10+suspicion*0.1)
	draw_colored_polygon(PackedVector2Array([Vector2(facing*7,-38),Vector2(facing*view_range,-63),Vector2(facing*view_range,0)]),tint)
	if suspicion>0.02:
		draw_arc(Vector2(0,-66),6,-PI*0.5,-PI*0.5+TAU*suspicion,20,Color("e7b65e"),1.5,true)
