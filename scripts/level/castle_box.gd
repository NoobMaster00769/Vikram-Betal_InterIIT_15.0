extends CharacterBody2D
var released: bool = false
var landed: bool = false
var spawn_position: Vector2
var level: Node2D
var rope_top: float = -20.0

func _ready() -> void:
	spawn_position = position
	level = get_parent().get_parent()
	$Animation.play("default")

func release() -> void:
	if released:
		return
	released = true
	$BarrelGlow.hide()
	level.burst(global_position+Vector2(0,-16),8,Color("c8b38c"))
	level.play_cue("sword",-26)

func _physics_process(delta: float) -> void:
	if not released or landed:
		queue_redraw()
		return
	var previous := global_position
	velocity.y = minf(velocity.y+720*delta,470)
	move_and_slide()
	# Swept vertical overlap keeps fast crates from skipping a guard.
	for guard: CharacterBody2D in level.guards:
		if not guard.resting and absf(guard.global_position.x-global_position.x)<23 and guard.global_position.y-48*guard.scale.y<=global_position.y+15 and guard.global_position.y>=previous.y-15:
			guard.knock_down()
	if is_on_floor():
		landed = true
		level.burst(global_position+Vector2(0,15),32,Color("b7a388"))
		level.shake = 2.4
		level.play_cue("land",-10)
	queue_redraw()

func reset_box() -> void:
	position = spawn_position
	velocity = Vector2.ZERO
	released = false
	landed = false
	$BarrelGlow.show()

func _draw() -> void:
	if not released:
		draw_line(Vector2(0,-16),Vector2(0,rope_top),Color("8d7958"),1)
		draw_circle(Vector2(0,-18),2,Color("b8a17a"))
