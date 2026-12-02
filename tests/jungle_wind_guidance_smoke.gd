extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func run_checks() -> void:
	change_scene_to_file("res://Levels/vikram_main_level.tscn")
	await scene_changed
	await process_frame
	var level: Node2D = current_scene
	var book: Control = level.tutorial_hud.book
	var preview: Control = book.preview
	check(book.titles.size() == 4 and book.titles[0] == "Follow the Wind", "Wind guidance is the first forest tutorial page")
	preview.show_lesson(0, false)
	preview.elapsed = 1.5
	preview._pose()
	check(book.lessons[0].contains("correct direction") and not book.lessons[0].contains("tree") and not preview.caption.text.contains("tree"), "Wind instructions describe direction without naming the destination")
	check(preview.background.get_child_count() == 4 and preview.background.get_node("FarTrees/Forest").texture == level.get_node("ForestBackground/FarTrees/Forest").texture, "Forest previews use the gameplay jungle background")
	check(preview.wind_preview.visible and preview.hero.sprite_frames == preview.normal_frames and preview.wind_preview.material.get_shader_parameter("wind_direction") > 0.0, "Wind tutorial demonstrates following the breeze to the tree")
	preview.elapsed = 4.0
	preview._pose()
	check(preview.hero.sprite_frames == preview.carry_frames and preview.wind_preview.material.get_shader_parameter("wind_direction") < 0.0, "Wind tutorial demonstrates carrying Betal toward the shrine")
	for page: int in range(4):
		preview.show_lesson(page, true)
		check(preview.page == page and preview.wind_preview.visible == (page == 0), "Forest tutorial page %d supports reduced motion" % (page + 1))
		check(preview.background.sway_materials.all(func(material): return material.get_shader_parameter("motion_scale") == 0.0), "Preview background respects reduced motion on page %d" % (page + 1))
	preview.show_lesson(1, false)
	check(preview.caption.text == "Approach the hanging tree", "Existing tree lesson follows the new wind page")
	level.tutorial_hud.book.close_book()
	var combat_book: Control = load("res://scripts/level/forest_tutorial_book.gd").new(true)
	level.tutorial_hud.add_child(combat_book)
	combat_book.preview.configure(level, true)
	for page: int in range(combat_book.titles.size()):
		combat_book.preview.show_lesson(page, true)
		check(combat_book.preview.background.get_node("FarTrees/Forest").texture == preview.background.get_node("FarTrees/Forest").texture, "Combat preview page %d uses the jungle background" % (page + 1))
	combat_book.queue_free()
	paused = false
	var preferences: Node = root.get_node("Preferences")
	var original_reduced: bool = preferences.values.get("reduced_motion", false)
	preferences.values["reduced_motion"] = false
	var air: Node2D = level.get_node("TreeAtmosphere")
	air.set_process(false)
	var encounter: Node = level.get_node("BetalTreeEncounter")
	var player: CharacterBody2D = level.player
	player.set_physics_process(false)
	var tree_x: float = encounter.anchor.global_position.x
	check(air.wind_direction == signf(tree_x - player.global_position.x), "Spawn wind points toward Betal's tree")
	player.global_position.x = tree_x - 40.0
	encounter._capture_betal()
	var before: float = air.wind_offset
	air._process(0.1)
	check(absf(air.wind_offset - before) <= 2.8, "Pickup reverses wind without jumping the mist")
	for i: int in range(12):
		air._process(0.1)
	check(air.wind_direction == signf(encounter.shrine_point.x - player.global_position.x), "Carrying Betal guides the player to the shrine")
	player.global_position.x = encounter.shrine_point.x - 40.0
	for i: int in range(12):
		air._process(0.1)
	check(air.wind_direction > 0.0, "Wind turns toward the shrine after the player passes it")
	player.global_position.x = tree_x - 40.0
	player.set_carrying_betal(false)
	for i: int in range(12):
		air._process(0.1)
	check(air.wind_direction > 0.0, "Next tree visit restores guidance toward Betal")
	encounter.story_index = encounter.stories.size()
	check(air._guidance_direction() == signf(level.get_node("BossReturnGate").global_position.x - player.global_position.x), "Finishing all stories switches wind to the bridge route immediately")
	level.arm_boss_return()
	var gate: Marker2D = level.get_node("BossReturnGate")
	player.global_position.x = gate.global_position.x + 50.0
	for i: int in range(12):
		air._process(0.1)
	check(air.wind_direction < 0.0, "After Betal's reveal the wind leads to the boss route")
	player.global_position.x = gate.global_position.x - 50.0
	check(air._guidance_direction() > 0.0, "The boss route remains the wind target when approached from the other side")
	before = air.wind_offset
	var before_clock: float = air.clock
	preferences.values["reduced_motion"] = true
	air._process(1.0)
	check(air.wind_offset == before and air.clock == before_clock and air.mist.get_shader_parameter("guidance_strength") == 0.0, "Reduced motion freezes mist and motes and hides wind streaks")
	preferences.values["reduced_motion"] = original_reduced
	for sound: Node in level.find_children("*", "AudioStreamPlayer", true, false):
		sound.stop()
	level.queue_free()
	await process_frame
	print("JUNGLE WIND GUIDANCE CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
