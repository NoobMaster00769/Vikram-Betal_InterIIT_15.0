extends CharacterBody2D
var released: bool = false
var broken: bool = false
var spawn_position: Vector2
var level: Node2D
var rope_top: float = -20.0
var debris_tween: Tween
@onready var debris: Sprite2D = $Debris
@onready var debris_offset: Vector2 = debris.position

func _ready() -> void:
	spawn_position = position
	level = get_parent().get_parent()
	$Animation.play("default")

func release() -> void:
	if released:
		return
	released = true
	$BarrelGlow.hide()
	queue_redraw()
	level.burst(global_position+Vector2(0,-16),8,Color("c8b38c"))
	level.play_cue("sword",-26)

func _physics_process(delta: float) -> void:
	if not released or broken:
		return
	velocity.y = minf(velocity.y+720*delta,470)
	var impact := move_and_collide(velocity*delta)
	if impact == null:
		return
	broken = true
	velocity = Vector2.ZERO
	$BodyCollision.set_deferred("disabled", true)
	var body := impact.get_collider()
	if body is CharacterBody2D and body in level.guards:
		body.knock_down()
	$Animation.hide()
	debris.show()
	_settle_debris()
	level.burst(impact.get_position(),8,Color("8e664d"),Vector2(5,2))
	level.burst(impact.get_position(),5,Color("a88468"),Vector2(3,2))
	level.shake = maxf(level.shake,2.4)
	level.play_interaction_sound(level.BARREL_SMASH_SOUND, -8.0)

func _settle_debris() -> void:
	var ground := PhysicsRayQueryParameters2D.create(global_position,global_position+Vector2(0,1024),1)
	var hit := get_world_2d().direct_space_state.intersect_ray(ground)
	debris_tween = create_tween()
	if hit.is_empty():
		debris_tween.tween_property(debris,"modulate:a",0.0,0.3)
		debris_tween.tween_callback(debris.hide)
	else:
		var floor_point: Vector2 = hit.position
		var target_y := floor_point.y-debris.texture.get_height()*0.5
		var fall_time := clampf(sqrt(maxf(0.0,target_y-debris.global_position.y)/360.0),0.12,0.65)
		debris_tween.tween_property(debris,"global_position:y",target_y,fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func reset_box() -> void:
	if debris_tween != null:
		debris_tween.kill()
	debris.position = debris_offset
	debris.modulate.a = 1.0
	debris.hide()
	position = spawn_position
	velocity = Vector2.ZERO
	released = false
	broken = false
	$BodyCollision.set_deferred("disabled", false)
	$Animation.show()
	$BarrelGlow.show()
	queue_redraw()

func _draw() -> void:
	if not released:
		draw_line(Vector2(0,-16),Vector2(0,rope_top),Color("8d7958"),1)
		draw_circle(Vector2(0,-18),2,Color("b8a17a"))
