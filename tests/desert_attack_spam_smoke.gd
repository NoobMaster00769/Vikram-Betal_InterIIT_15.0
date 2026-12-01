extends SceneTree
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		failures += 1

func spam(player: CharacterBody2D, count: int) -> Vector2:
	var highest_speed: float = 0
	var highest_point: float = player.position.y
	for i in count:
		if i % 4 == 0:
			Input.action_press("vikram_attack")
		elif i % 4 == 1:
			Input.action_release("vikram_attack")
		await frames(1)
		highest_speed = maxf(highest_speed,absf(player.velocity.x))
		highest_point = minf(highest_point,player.position.y)
	Input.action_release("vikram_attack")
	return Vector2(highest_speed,highest_point)

func run() -> void:
	var level = load("res://Levels/desert_level.tscn").instantiate()
	for marker in level.get_node("EnemySpawns").get_children():
		marker.enabled = false
	root.add_child(level)
	current_scene = level
	level.tutorial.close_book()
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(1500,-250)
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(2900,16)
	shape.shape = rectangle
	floor_body.add_child(shape)
	level.add_child(floor_body)
	var player = level.player
	player.position = Vector2(120,-260)
	player.velocity = Vector2.ZERO
	await frames(12)
	for mounted in [true, false]:
		if not mounted:
			player.toggle_mount()
			await frames(45)
		var first_attack: int = player.attack_index
		for tick in 180:
			if player.attack_index >= first_attack + 3:
				break
			player.start_attack()
			await frames(1)
		while player.attack_left > 0.0:
			await frames(1)
		await spam(player, 26)
		check(player.attack_index == first_attack + 3, "Three chained attacks block further swings through the first 26 recovery frames")
		await frames(6)
		check(player.attack_index == first_attack + 3, "Recovery does not queue an extra attack")
		player.start_attack()
		check(player.attack_index == first_attack + 4, "A fresh press attacks again after about half a second")
		await frames(80)
	player.toggle_mount()
	await frames(45)
	Input.action_press("vikram_right")
	var result := await spam(player,150)
	Input.action_release("vikram_right")
	check(result.x <= player.run_speed+0.1, "Running and spamming mounted attacks never exceeds mounted speed")
	check(result.y > -260.1 and player.is_on_floor(), "Mounted attack spam does not launch Pabuji on flat ground")
	await frames(45)
	player.toggle_mount()
	await frames(45)
	Input.action_press("vikram_right")
	result = await spam(player,150)
	Input.action_release("vikram_right")
	check(result.x <= player.foot_speed+0.1, "Running and spamming on-foot attacks never exceeds foot speed")
	check(result.y > -260.1 and player.is_on_floor(), "On-foot attack spam stays grounded")
	await frames(45)
	Input.action_press("vikram_jump")
	await frames(2)
	Input.action_release("vikram_jump")
	Input.action_press("vikram_right")
	result = await spam(player,80)
	Input.action_release("vikram_right")
	check(result.x <= player.foot_speed+0.1 and player.is_on_floor(), "Attacking repeatedly in midair cannot accelerate or prolong a jump")
	check(result.y >= -258.0-player.jump_speed*player.jump_speed/(2*player.gravity)-4, "Attack spam cannot raise the normal jump ceiling")
	# Use the real desert ramp, including its crest, with no jump input.
	player.attack_left = 0
	player.attack_buffer = 0
	player.position = Vector2(138,-2)
	player.velocity = Vector2.ZERO
	await frames(10)
	Input.action_press("vikram_right")
	var launched: bool = false
	for i in 170:
		if i % 4 == 0:
			Input.action_press("vikram_attack")
		elif i % 4 == 1:
			Input.action_release("vikram_attack")
		await frames(1)
		if not player.is_on_floor() and player.velocity.y < -1:
			launched = true
		if player.position.x > 232:
			break
	Input.action_release("vikram_attack")
	Input.action_release("vikram_right")
	check(not launched and player.jump_count == 1, "Running attack spam across the rocky ramp cannot create an extra jump")
	print("DESERT ATTACK SPAM: %d failure(s)" % failures)
	quit(1 if failures else 0)
