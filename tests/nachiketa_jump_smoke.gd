extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + message)
	if not condition:
		failures += 1

func run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var floor_body := StaticBody2D.new()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(2000, 40)
	collider.shape = shape
	floor_body.position.y = 20
	floor_body.add_child(collider)
	world.add_child(floor_body)
	var player = load("res://scripts/player/hell_vikram.gd").new()
	world.add_child(player)
	for direction in [1.0, -1.0]:
		Input.action_release("vikram_left")
		Input.action_release("vikram_right")
		player.position = Vector2.ZERO
		player.velocity = Vector2.ZERO
		await create_timer(0.2).timeout
		var action := "vikram_right" if direction > 0 else "vikram_left"
		Input.action_press(action)
		await create_timer(0.15).timeout
		Input.action_press("vikram_jump")
		await create_timer(0.12).timeout
		check(player.velocity.y < 0 and player.sprite.animation == &"Jump", "Rising jump plays facing %s" % direction)
		check(player._jump_visual == &"" and player.sprite.speed_scale > 0, "Legacy jump stays animated without unsupported poses")
		var first_frame: int = player.sprite.frame
		await create_timer(0.12).timeout
		check(player.sprite.frame > first_frame, "Jump frames advance facing %s" % direction)
		Input.action_release(action)
		Input.action_press("vikram_left" if direction > 0 else "vikram_right")
		await create_timer(0.04).timeout
		check(player.sprite.animation == &"Jump" and not player.sprite.flip_h, "Midair turn preserves jump with directional artwork")
		Input.action_release("vikram_jump")
		await create_timer(0.1).timeout
		check(player.sprite.animation == &"Fall", "Descending jump plays Fall")
		await create_timer(0.65).timeout
		check(player.is_on_floor() and player.sprite.animation == &"Run", "Landing resumes running")
	Input.action_release("vikram_left")
	Input.action_release("vikram_right")
	print("NACHIKETA JUMP: %d failures" % failures)
	quit(1 if failures else 0)
