extends SceneTree
var failures: int = 0
var level: Node2D

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + message)
	if not condition:
		failures += 1

func verify_death(surface: Vector2) -> void:
	level.player.position = surface + Vector2(0, 1)
	level.player.velocity = Vector2(0, 240)
	level.last_liquid_check = surface - Vector2(0, 10)
	var deaths: int = level.death_count
	var splashes: int = level.atmosphere.splash_count
	var index: int = level.active_index
	level._physics_process(0.016)
	if not level.atmosphere.is_muddy(surface):
		check(level.death_count == deaths and level.atmosphere.splash_count == splashes + 1, "Lava warns on contact and gives a short grace window")
		level.player.position = surface - Vector2(0, 1)
		level._physics_process(0.016)
		check(level.lava_contact_time == 0.0 and level.death_count == deaths, "Leaving lava clears the lethal timer")
		level.player.position = surface + Vector2(0, 1)
		level._physics_process(level.LAVA_GRACE_SECONDS)
		splashes += 1
	check(level.phase == "death" and level.player.sprite.visible and not level.player.control_enabled, "Death begins visibly at the fluid surface")
	check(level.atmosphere.splash_count == splashes + 1 and level.player.sprite.material != null, "Contact creates a splash and surface clipping")
	level._physics_process(0.016)
	check(level.death_count == deaths + 1, "Contact triggers only one death")
	await create_timer(0.46).timeout
	check(level.player.position.y > surface.y and level.death_cover.color.a == 0, "Player sinks into the fluid before fading")
	await create_timer(0.65).timeout
	check(level.phase == "death" and level.death_cover.color.a == 0, "The lava scene stays visible before fading")
	await create_timer(1.0).timeout
	check(level.player.position.is_equal_approx(level.checkpoint_position) and level.player.control_enabled and level.player.sprite.visible, "Respawn returns the visible player to the checkpoint")
	check(level.player.sprite.material == null and not level.player.get_node("Camera2D").is_set_as_top_level(), "Respawn restores the sprite material and camera attachment")
	check(not paused and not level.busy and level.active_index == index, "Death preserves guardian progression")

func run() -> void:
	level = load("res://Levels/hell_level.tscn").instantiate()
	root.add_child(level)
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	await process_frame
	level.set_physics_process(false)
	level.player.set_physics_process(false)
	level.player._start_dash(1.0, true)
	check(not level.player.dash_enabled and level.player.dash_left == 0.0, "Nachiketa cannot dash, including direct dash requests")
	check(level.atmosphere.water_regions.size() == 1 and level.atmosphere.lava_regions.size() == 2, "Two lava pockets and one muddy lake use visible hazard bounds")
	check(level.atmosphere.water_materials.size() == 3, "All three surfaces have independent shader materials")
	check(level.get_node("LavaPools/LowerLake").muddy_water and not level.get_node("LavaPools/LeftRecess").muddy_water, "Lower lake stays muddy green; upper pockets stay lava")
	for air in [Vector2(300, 1), Vector2(160, 185), Vector2(650, 165), Vector2(600, 433)]:
		check(not level.atmosphere.liquid_contact(air).is_finite(), "Air above the visible fluid is safe: %s" % air)
	var regions: Array[Rect2] = level.atmosphere.lava_regions.duplicate()
	regions.append_array(level.atmosphere.water_regions)
	for index in regions.size():
		level.active_index = index
		for j in index:
			level.guardians[j].allow_passage()
		level.checkpoint_position = [Vector2(48,-64),Vector2(193,80),Vector2(353,288)][index]
		var surface := Vector2(regions[index].get_center().x, regions[index].position.y)
		check(level.atmosphere.liquid_contact(surface + Vector2(0,40), surface - Vector2(0,40)).is_finite(), "Fast falls cannot skip a shallow surface")
		await verify_death(surface)
	var left: Rect2 = regions[0]
	level.player.position = Vector2(left.get_center().x, left.position.y - 15)
	level.player.velocity = Vector2.ZERO
	level.last_liquid_check = level.player.position
	level.set_physics_process(true)
	level.player.set_physics_process(true)
	var before: int = level.death_count
	for i in 45:
		await physics_frame
		await process_frame
		if level.death_count > before:
			break
	check(level.death_count == before + 1 and level.player.position.y >= left.position.y, "A real fall reaches the lava before death")
	await create_timer(3.0).timeout
	level.set_physics_process(false)
	level.player.set_physics_process(false)
	level.phase = "sailing"
	level.busy = true
	level.atmosphere.boat_landing()
	check(level.atmosphere.boat_impact == 1.0, "Boarding sends an impact into the lake")
	level.atmosphere.last_boat_position = level.boat.global_position
	level.boat.global_position.x -= 4
	level.atmosphere._update_boat_wake(0.05)
	check(level.atmosphere.wake_count > 0 and level.get_node("LavaPools/LowerLake").lava_material().get_shader_parameter("boat_strength") > 0, "Moving boat creates splashes and a shader wake")
	check(level.get_node("LavaPools/LowerLake").lava_material().get_shader_parameter("boat_direction") == -1.0, "Wake trails behind the leftward sailing boat")
	check(level.atmosphere.is_muddy(Vector2(400,474)) and not level.atmosphere.is_muddy(Vector2(160,192)), "Water and lava use distinct splash palettes")
	level.queue_free()
	await process_frame
	print("HELL HAZARDS: %d failures" % failures)
	quit(1 if failures else 0)
