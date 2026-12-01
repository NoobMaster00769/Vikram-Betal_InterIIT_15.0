extends SceneTree

const BANDIT = preload("res://scripts/level/desert_bandit.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func spawn(level: Node2D, at: Vector2, mounted: bool) -> CharacterBody2D:
	var bandit := BANDIT.new()
	bandit.mounted = mounted
	bandit.position = at
	level.add_child(bandit)
	level.bandits.append(bandit)
	return bandit

func run() -> void:
	var level: Node2D = load("res://Levels/desert_level.tscn").instantiate()
	for marker in level.get_node("EnemySpawns").get_children():
		marker.enabled = false
	root.add_child(level)
	current_scene = level
	level.tutorial.close_book()
	var rider: CharacterBody2D = level.player
	rider.set_physics_process(false)
	rider.control_enabled = false
	rider.position = Vector2(2490, 96)
	rider.invulnerability = 99.0

	var front := spawn(level, Vector2(2449, 94), true)
	var middle := spawn(level, Vector2(2425, 94), true)
	var rear := spawn(level, Vector2(2400, 94), true)
	await frames(20)
	rider.control_enabled = true
	front.cooldown = 0.0
	middle.cooldown = 0.0
	rear.cooldown = 0.0
	var single_attacker := true
	var stayed_in_order := true
	for index in 85:
		await frames(1)
		single_attacker = single_attacker and middle.swing <= 0.0 and rear.swing <= 0.0
		stayed_in_order = stayed_in_order and rear.position.x < middle.position.x and middle.position.x < front.position.x
	check(single_attacker and stayed_in_order, "Mounted bandits still take turns and stay on their original side")
	check(front.position.x - middle.position.x >= 30 and middle.position.x - rear.position.x >= 28, "Mounted bandits still leave space for each other")
	front.take_damage(100)
	var middle_attacked := false
	var rear_waited := true
	var regular_pace := true
	for index in 110:
		await frames(1)
		middle_attacked = middle_attacked or middle.swing > 0.0
		rear_waited = rear_waited and rear.swing <= 0.0
		regular_pace = regular_pace and absf(middle.velocity.x) <= BANDIT.MOUNTED_CHASE_SPEED + 1.0 and rear.position.y > 90.0
	check(middle_attacked and rear_waited, "The next bandit takes over when the leader goes down")
	check(regular_pace, "The group advances at regular speed and stays on the ground")
	for bandit: CharacterBody2D in [front, middle, rear]:
		bandit.set_physics_process(false)
		bandit.position.x = 2200

	rider.control_enabled = false
	rider.position = Vector2(2490, 94)
	rider.velocity = Vector2.ZERO
	rider.set_physics_process(true)
	var fighters: Array[CharacterBody2D] = []
	for index in 4:
		fighters.append(spawn(level, Vector2(2430 - index * 25, 94), false))
	await frames(12)
	rider.control_enabled = true
	var peak_swings := 0
	var reserve_waited := true
	var minimum_spacing := INF
	for index in 180:
		await frames(1)
		var swings := 0
		for fighter in fighters:
			if fighter.swing > 0.0:
				swings += 1
		peak_swings = maxi(peak_swings, swings)
		reserve_waited = reserve_waited and fighters[3].swing <= 0.0
		for slot in range(1, fighters.size()):
			minimum_spacing = minf(minimum_spacing, fighters[slot - 1].position.x - fighters[slot].position.x)
	check(peak_swings == 3 and reserve_waited, "Three foot bandits swing together while the fourth waits")
	check(minimum_spacing >= 10.0 and fighters.all(func(fighter): return fighter.is_on_floor()), "The foot group stays grounded and leaves physical space between fighters")
	print("DESERT SPACING: %d failure(s)" % failures)
	quit(1 if failures else 0)
