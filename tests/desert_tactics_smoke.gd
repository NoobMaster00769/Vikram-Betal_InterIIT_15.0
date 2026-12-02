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
	rider.position = Vector2(2450, 96)
	rider.invulnerability = 99.0

	var front := spawn(level, Vector2(2300, 94), true)
	var rear := spawn(level, Vector2(2240, 94), true)
	await frames(20)
	rider.control_enabled = true
	var saw_windup := false
	var saw_pass := false
	var saw_turn := false
	var rear_charged := false
	var peak_committed := 0
	var closest := INF
	for index in 320:
		await frames(1)
		saw_windup = saw_windup or front.charge_phase == BANDIT.Charge.WINDUP
		saw_pass = saw_pass or (front.charge_phase == BANDIT.Charge.PASS and front.position.x > rider.position.x + 18.0)
		saw_turn = saw_turn or (saw_pass and front.charge_phase == BANDIT.Charge.TURN)
		rear_charged = rear_charged or rear.charge_phase == BANDIT.Charge.WINDUP
		var committed := 0
		for foe in [front, rear]:
			if foe.charge_phase in [BANDIT.Charge.WINDUP, BANDIT.Charge.PASS]:
				committed += 1
		peak_committed = maxi(peak_committed, committed)
		closest = minf(closest, absf(front.position.x - rear.position.x))
	check(saw_windup and saw_pass and saw_turn, "A mounted bandit winds up, crosses Pabuji and brakes")
	check(peak_committed == 1 and rear_charged, "Mounted bandits take separate charge turns")
	check(closest >= 11.5, "Mounted bandits retain physical separation")
	front.queue_free()
	rear.queue_free()
	level.bandits.clear()
	await frames(1)

	rider.position = Vector2(2865, 96)
	var bank_guard := spawn(level, Vector2(2810, 94), true)
	var stayed_dry := true
	for index in 130:
		await frames(1)
		stayed_dry = stayed_dry and bank_guard.position.x < 2879.0 and bank_guard.position.y < 101.0
	rider.position.x = 2730
	var before_return: float = bank_guard.position.x
	await frames(85)
	check(stayed_dry and bank_guard.position.x < before_return - 15.0, "A mounted bandit brakes at the bank and can ride back")
	bank_guard.queue_free()
	level.bandits.clear()
	await frames(1)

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
	var front_line_attacked: Dictionary = {}
	var reserve_waited := true
	var minimum_spacing := INF
	for index in 180:
		await frames(1)
		var swings := 0
		for fighter in fighters:
			if fighter.swing > 0.0:
				swings += 1
				front_line_attacked[fighter] = true
		peak_swings = maxi(peak_swings, swings)
		reserve_waited = reserve_waited and fighters[3].swing <= 0.0
		for slot in range(1, fighters.size()):
			minimum_spacing = minf(minimum_spacing, fighters[slot - 1].position.x - fighters[slot].position.x)
	check(peak_swings >= 2 and peak_swings <= 3 and reserve_waited and front_line_attacked.size() == 3, "The foot front line takes swings while the fourth waits")
	check(minimum_spacing >= 10.0 and fighters.all(func(fighter): return fighter.is_on_floor()), "The foot group stays grounded and leaves physical space between fighters")
	for fighter in fighters:
		fighter.queue_free()
	level.bandits.clear()
	await frames(2)

	rider.set_physics_process(false)
	for mounted_enemy: bool in [true, false]:
		var label := "Mounted bandit" if mounted_enemy else "Foot bandit"
		rider.position = Vector2(2430, 96)
		var pursuer := spawn(level, Vector2(2300, 96), mounted_enemy)
		await frames(20)
		rider.position = Vector2(2740, 96)
		await frames(340)
		check(pursuer.position.x > 2630.0 and pursuer.is_on_floor(), label + " follows across the plain beyond its old patrol limit")
		pursuer.queue_free()
		level.bandits.clear()
		await frames(2)

		rider.position = Vector2(1980, 32)
		pursuer = spawn(level, Vector2(2150, 96), mounted_enemy)
		await frames(105)
		check(pursuer.position.x >= 2069.0 and pursuer.position.x < 2120.0 and absf(pursuer.position.y - 96.0) < 2.0, label + " stops at the slope on the west edge of the plain")
		rider.position = Vector2(2270, 96)
		await frames(80)
		check(pursuer.position.x > 2140.0, label + " resumes chasing when the player returns to the plain")
		pursuer.queue_free()
		level.bandits.clear()
		await frames(2)
	print("DESERT SPACING: %d failure(s)" % failures)
	quit(1 if failures else 0)
