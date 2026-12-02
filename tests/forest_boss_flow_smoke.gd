extends SceneTree
var failures := 0

func _initialize() -> void:
	call_deferred("run_checks")

func frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame
		await process_frame

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func wait_phase(encounter: Node, desired: String) -> bool:
	for index: int in range(480):
		if encounter.phase == desired:
			return true
		await frames(1)
	return false

func run_checks() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/menu/MainMenu.tscn", "Normal Play starts at the menu instead of the boss test")
	change_scene_to_file("res://Levels/vikram_main_level.tscn")
	await scene_changed
	await frames(1)
	var level: Node2D = current_scene
	level.tutorial_hud.book.close_book()
	await frames(60)
	var player: CharacterBody2D = level.player
	var encounter: Node = level.get_node("BetalTreeEncounter")
	check(absf(player.position.x + 352) < 1 and player.is_on_floor(), "Forest starts on the marked bank immediately before the rope bridge")
	check(level.boss_fight == null and get_nodes_in_group("jungle_enemies").is_empty(), "Forest exploration contains no active boss fight or combat HUD")
	check(not level.get_node("Final Boss").visible and not level.get_node("Special Summon").visible, "Boss preview sprites stay hidden during the three tales")
	player.position = Vector2(-170, 13)
	await frames(2)
	player.position.x = -225
	await frames(2)
	check(not level.boss_transitioning and not level.return_to_boss_armed, "Crossing back over the bridge before the reveal does not start combat")
	player.position = level.get_node("BetalTreeAnchor").position
	await frames(30)
	encounter.in_range = true
	encounter.try_interact()
	check(encounter.phase == "tree_cutscene" and encounter.cutscene.playing, "First tree visit starts the existing Betal encounter cutscene")
	encounter.cutscene.stop()
	encounter._on_sequence_finished("betal_tree_encounter")
	check(await wait_phase(encounter, "exploring"), "First tree encounter returns control to Vikram")
	check(player.carrying_betal and not encounter.betal_at_tree, "First pickup puts Betal on Vikram's shoulder")
	# The journey smoke tests cover the three playable tales. Here we resume at
	# each question to exercise all three pickup/answer/reveal transitions.
	encounter.nachiketa_hell_completed = true
	encounter.marvi_castle_completed = true
	encounter.pabuji_desert_completed = true
	encounter.set_physics_process(false)
	for tale: int in range(3):
		if tale > 0:
			player.position = level.get_node("BetalTreeAnchor").position
			await frames(25)
			encounter.in_range = true
			encounter.try_interact()
			check(await wait_phase(encounter, "exploring"), "Tree pickup %d returns to exploration" % (tale + 1))
		check(encounter.story_index == tale and player.carrying_betal, "Tree visit %d preserves the correct tale and carried Betal" % (tale + 1))
		player.position = encounter.shrine_point
		encounter.question_checkpoint = player.position
		encounter.previous_controls = true
		encounter._present_question()
		encounter._on_answer(int(encounter.stories[tale].correct_choice))
		if tale < 2:
			await frames(45)
			encounter.question_panel.finish_verdict()
			check(await wait_phase(encounter, "exploring"), "Correct answer %d returns Betal to the tree" % (tale + 1))
			check(encounter.betal_at_tree and not player.carrying_betal and not level.return_to_boss_armed, "Earlier answers cannot unlock the boss return")
		else:
			check(await wait_phase(encounter, "finale"), "The third correct answer starts the Betal reveal")
			check(encounter.cutscene.sequence_id == "betal_reveal" and not level.return_to_boss_armed, "Boss handoff stays locked while the reveal plays")
			encounter.cutscene.renderer.finish()
			check(await wait_phase(encounter, "finale_complete"), "Reveal finishes back in the forest instead of jumping straight to combat")
	check(encounter.story_index == 3 and level.return_to_boss_armed and player.control_enabled, "Three completed visits and the reveal arm the return crossing")
	check(not player.carrying_betal and not encounter.betal_at_tree and is_instance_valid(level.betal_companion), "Revealed Betal floats beside Vikram instead of returning to the tree")
	var guide: Node2D = level.betal_companion
	check(guide.follow_target == player and guide.guiding, "Betal guides Vikram after the reveal")
	check(guide.guide_destination == level.get_node("BossReturnGate").position, "Betal's route points to the bridge crossing")
	await frames(90)
	check(guide.hover_anchor.x < player.position.x - 60 and guide.sprite.flip_h, "Betal flies left toward the bridge even while Vikram faces right")
	var waiting_at: Vector2 = guide.hover_anchor
	await frames(90)
	check(guide.hover_anchor.distance_to(waiting_at) < 0.1, "Betal waits within sight when Vikram stops")
	check(guide.sprite.animation == &"hover" and guide.sprite.is_playing(), "Waiting Betal plays the upright floating loop")
	Input.action_press("vikram_right")
	await frames(4)
	check(guide.sprite.flip_h, "Betal keeps facing left briefly when Vikram turns right")
	await frames(35)
	check(not guide.sprite.flip_h and guide.sprite.animation == &"flight", "Betal turns and flies right after the delay")
	Input.action_release("vikram_right")
	await frames(110)
	check(absf(guide.hover_anchor.x - player.position.x - 96) < 0.1 and guide.sprite.animation == &"hover", "Betal settles ahead on the right when Vikram stops")
	Input.action_press("vikram_left")
	await frames(4)
	check(not guide.sprite.flip_h, "Betal also delays the turn back to the left")
	await frames(35)
	check(guide.sprite.flip_h and guide.sprite.animation == &"flight", "Betal turns and flies left again")
	Input.action_release("vikram_left")
	await frames(110)
	check(absf(guide.hover_anchor.x - player.position.x + 96) < 0.1 and guide.sprite.animation == &"hover", "Betal returns to the left lead and floats when Vikram stops")
	var before_walk: float = guide.hover_anchor.x
	Input.action_press("vikram_left")
	await frames(40)
	Input.action_release("vikram_left")
	check(guide.hover_anchor.x < before_walk - 40 and guide.hover_anchor.x < player.position.x, "Betal continues leading as Vikram follows")
	paused = true
	var paused_at: Vector2 = guide.position
	await frames(10)
	check(guide.position == paused_at, "Opening a pause also freezes Betal's guidance")
	paused = false
	var preferences := root.get_node("Preferences")
	var motion_before: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = true
	player.position.x += 60
	var guide_before: Vector2 = guide.hover_anchor
	await frames(1)
	check(guide.hover_anchor.distance_to(guide_before) < 5, "Reduced motion preserves smooth guidance instead of teleporting Betal")
	preferences.values.reduced_motion = motion_before
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://betal-guide-preview.png")
	var gate_x: float = level.get_node("BossReturnGate").position.x
	player.position = Vector2(gate_x - 30, 13)
	level.return_previous_x = gate_x - 35
	await frames(1)
	player.position = Vector2(gate_x + 35, 13)
	await frames(2)
	check(not level.boss_transitioning, "Crossing the gate toward the tree does not start the boss")
	Input.action_press("vikram_left")
	for index: int in range(180):
		if level.boss_transitioning:
			break
		await frames(1)
	check(level.boss_transitioning and not player.control_enabled and not paused and level.boss_fight == null, "Bridge crossing fades without opening the boss tutorial")
	var crossing_x: float = player.position.x
	var guide_crossing_x: float = guide.hover_anchor.x
	await frames(10)
	check(player.position.x < crossing_x - 10 and player.sprite.animation == &"Run", "Vikram keeps running across the bridge during the fade")
	check(guide.sprite.animation == &"flight" and guide.hover_anchor.x < guide_crossing_x, "Betal keeps flying toward the boss through the bridge fade")
	for index: int in range(180):
		if current_scene != null and current_scene.scene_file_path == "res://scenes/levels/JungleBossArena.tscn":
			break
		await frames(1)
	Input.action_release("vikram_left")
	var arena: Node = current_scene
	check(arena.scene_file_path == "res://scenes/levels/JungleBossArena.tscn", "The temporary cutscene handoff loads the production boss arena")
	if arena.scene_file_path != "res://scenes/levels/JungleBossArena.tscn":
		quit(1)
		return
	check(not arena.boss_fight.active and not arena.player.control_enabled, "Arena combat waits until the arrival fade is clear")
	var arrival: Node
	for child in arena.get_children():
		if child.get_script() == load("res://scripts/cutscene/cutscene_player.gd"):
			arrival = child
	check(arrival != null and arrival.playing and arrival.sequence_id == "bow_trap", "The bridge leads into the boss introduction cinematic")
	check(arena.tutorial_hud == null, "Boss tutorial stays hidden throughout the introduction")
	if arrival != null:
		arrival.renderer.finish()
	await frames(30)
	check(paused and not arena.boss_fight.active and not arena.player.control_enabled, "Tutorial opens after the cinematic while combat waits")
	var tutorial: CanvasLayer = arena.tutorial_hud
	check(tutorial.book.visible and tutorial.book.titles == ["The Ascetic", "Skeleton Guards", "Skeleton Archers", "Parry the Arrows", "Dash", "Tarnished Widow"], "The boss guide gives parry and dash separate pages")
	await frames(85)
	for page: int in range(1, tutorial.book.titles.size()):
		tutorial.book.flip(1)
		await frames(35)
		check(tutorial.book.page == page and tutorial.book.preview.page == page, "Combat page %d advances with its preview" % (page + 1))
		check(tutorial.book.lesson.position.y + tutorial.book.lesson.get_combined_minimum_size().y < tutorial.book.details.position.y and tutorial.book.details.position.y + tutorial.book.details.get_combined_minimum_size().y < tutorial.book.counter.position.y, "Combat page %d has no overlapping copy" % (page + 1))
		if page == 2:
			var preview: Control = tutorial.book.preview
			preview.elapsed = 1.7
			preview._pose()
			check(preview.hero.animation == &"Jump" and preview.arrow.visible and preview.controls.text == "Space · Jump", "The archer page teaches jumping over an arrow")
		if page == 3:
			var preview: Control = tutorial.book.preview
			preview.elapsed = 1.46
			preview._pose()
			check(preview.hero.animation == &"Attack1" and preview.arrow.visible and not preview.parry_spark.visible, "The dedicated parry page shows Vikram facing the arrow and beginning his swing")
			preview.show_lesson(page, true)
			check(preview.hero.animation == &"Attack1" and not preview.hero.flip_h and not preview.arrow.visible and preview.parry_spark.visible, "The sword intercepts the arrow, including in the reduced-motion pose")
		if page == 4:
			var preview: Control = tutorial.book.preview
			preview.elapsed = 0.98
			preview._pose()
			check(preview.arrow.visible and preview.arrow.position.x < preview.hero.position.x and preview.hero.animation == &"Dash", "Dash preview shows the arrow passing through the authored dash animation")
			preview.elapsed = preview.ARCHER_DEMO_LENGTH + 1.10
			preview._pose()
			check(not preview.arrow.visible and preview.landing_zone.visible and preview.enemies[3].visible and preview.hero.flip_h and preview.hero.animation == &"Dash", "Dash preview shows Vikram avoiding the Widow's marked landing")
	tutorial.book.flip(1)
	check(paused and tutorial.book.visible and tutorial.book.closing and not tutorial.book.page_content.visible, "Done plays the closing animation before releasing the book pause")
	await tutorial.book.closed
	check(not paused and not arena.player.control_enabled and not arena.boss_fight.active, "Closing the guide keeps combat held until the tome lands")
	check(not tutorial.book.paper_sound.playing and tutorial.has_node("TutorialFlightChime"), "Book flight uses a soft chime without paper noise")
	await frames(55)
	check(arena.boss_fight.active and arena.player.control_enabled, "The boss fight begins after its introduction finishes")
	var arena_air: Node = arena.get_node("TreeAtmosphere")
	check(arena_air._guidance_direction() > 0.0, "After the boss intro the wind leads inward from the arena entrance")
	check(arena.boss_fight.hud.visible and arena.tutorial_hud.tome.visible, "Combat and the guide HUD appear together")
	arena.tutorial_hud.tome.pressed.emit()
	check(paused and arena.tutorial_hud.book.visible and arena.tutorial_hud.book.page == 5, "The arena reopens the last combat lesson")
	arena.tutorial_hud.book.close_book()
	await arena.tutorial_hud.book.closed
	check(not paused and arena.boss_fight.active and arena.player.control_enabled, "Closing a reopened lesson resumes the same fight")
	check(is_instance_valid(arena.betal_companion) and arena.betal_companion.follow_target == null, "Betal hovers beside the arena starting position during the battle")
	var anchor: Vector2 = arena.betal_companion.hover_anchor
	check(anchor.distance_to(arena.player.spawn_point + Vector2(-28, -64)) < 0.1, "Betal's battle perch is beside Vikram's original spawn")
	arena.player.position.x += 100
	await frames(10)
	check(arena.betal_companion.hover_anchor == anchor, "Betal stays at the battle entry when Vikram advances")
	current_scene.queue_free()
	await frames(3)
	print("FOREST BOSS FLOW: %d failure(s)" % failures)
	quit(1 if failures else 0)
