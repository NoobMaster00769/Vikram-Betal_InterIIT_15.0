extends CharacterBody2D
var released: bool = false
var landed: bool = false
var spawn_position: Vector2
var level: Node2D
var rope_top: float = -20.0

func _ready() -> void:
	spawn_position = position
	collision_layer = 8
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(28,30)
	shape.shape = rect
	add_child(shape)
	var art := Sprite2D.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = preload("res://assets/TileSets/Hell Tileset/dec_props.png")
	atlas.region = Rect2(512,192,32,32)
	art.texture = atlas
	add_child(art)

func release() -> void:
	if released:
		return
	released = true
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
		if not guard.resting and absf(guard.global_position.x-global_position.x)<23 and guard.global_position.y-48<=global_position.y+15 and guard.global_position.y>=previous.y-15:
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

func _draw() -> void:
	if not released:
		draw_line(Vector2(0,-16),Vector2(0,rope_top),Color("8d7958"),1)
		draw_circle(Vector2(0,-18),2,Color("b8a17a"))
