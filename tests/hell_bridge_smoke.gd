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

func run() -> void:
	var level = load("res://Levels/hell_level.tscn").instantiate()
	check(level.get_node("BridgeMotion/DeckCollision").get_child_count() == 9, "Bridge deck has authored collision along all planks")
	root.add_child(level)
	current_scene = level
	check(paused and level.tutorial.visible, "Hell opens its tutorial on entry")
	var preview = level.tutorial.preview
	var terrain: Array[Node] = preview.viewport.find_children("*", "TileMapLayer", true, false)
	var trees: TileMapLayer = level.get_node("Tree Behind")
	check(terrain.any(func(layer): return layer.tile_set == trees.tile_set and layer.tile_map_data == trees.tile_map_data), "The preview copies the Hell scene's Tree Behind layer")
	check(terrain.any(func(layer): return layer.tile_map_data == level.get_node("Main Layer").tile_map_data and not layer.collision_enabled), "The preview renders the actual Hell terrain without running its collisions")
	for lesson in range(3):
		preview.show_lesson(lesson, true)
		var shape: Texture2D = preview.hero.sprite_frames.get_frame_texture(preview.hero.animation, preview.hero.frame)
		check(is_equal_approx(preview.hero.position.y + shape.get_height() * preview.hero.scale.y, preview.hero_feet.y), "Preview %d aligns Nachiketa’s feet with the action" % (lesson + 1))
	preview.show_lesson(0, false)
	await create_timer(0.43).timeout
	level.tutorial.next_button.pressed.emit()
	await create_timer(0.54).timeout
	check(level.tutorial.page == 1 and level.tutorial.heading.text == "Yamadūta Trials", "The shared turn opens the Yamadūta lesson")
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	await create_timer(0.9).timeout
	check(not paused and level.tutorial_button.visible, "The closed tome flies into the HUD")
	var alt := InputEventKey.new()
	alt.keycode = KEY_ALT
	alt.pressed = true
	Input.parse_input_event(alt)
	await process_frame
	check(paused and level.tutorial.visible, "Alt reopens the Hell tutorial")
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	level.set_physics_process(false)
	await frames(2)
	var player = level.player
	var ledge = level.get_node("Main Layer/UpperWoodenLedge")
	var tip: Vector2 = ledge.points[-1]
	var anchor: Vector2 = ledge.points[0]
	var tip_strip: int = ledge.bases.find(tip - Vector2(2, 0))
	player.position = tip - Vector2(2, 16)
	player.velocity = Vector2.ZERO
	await frames(90)
	check(player.is_on_floor() and ledge.deck_height(tip.x) > tip.y + 1.0, "The free tip dips under Vikram's weight")
	check(ledge.polygons[-1].polygon[1].y > tip.y + 1.0 and tip_strip >= 0 and ledge.strips[tip_strip].position.y > tip.y + 1.0, "The tip's artwork and collision dip together")
	check(ledge.polygons[0].polygon[0] == anchor, "The ledge stays anchored to the wall")
	var middle = level.get_node("Main Layer/MiddleWoodenLedge")
	var middle_tip: Vector2 = middle.points[0]
	var middle_anchor: Vector2 = middle.points[-1]
	var middle_strip: int = middle.bases.find(middle_tip)
	player.position = middle_tip + Vector2(2, -16)
	player.velocity = Vector2.ZERO
	await frames(90)
	check(player.is_on_floor() and middle.deck_height(middle_tip.x) > middle_tip.y + 1.0, "The middle ledge dips at its free left tip")
	check(middle_strip >= 0 and middle.strips[middle_strip].position.y > middle_tip.y + 1.0 and middle.polygons[0].polygon[0].y > middle_tip.y + 1.0, "The middle ledge's artwork and collision dip together")
	check(middle.polygons[-1].polygon[1] == middle_anchor, "The middle ledge stays anchored on the right")
	check(middle_strip >= 0 and middle.strips[middle_strip].flip_h and middle.strips[middle_strip].texture.region.position.x > middle.strips[middle_strip + 1].texture.region.position.x, "The middle ledge retains its mirrored tile artwork")
	var bridge = level.get_node("BridgeMotion")
	check(bridge.polygons.size() == 9 and bridge.strips.size() > 0 and not level.get_node("RopeBridge").visible, "Jungle spring drives the bridge artwork and colliders")
	player.position = Vector2(620, 266)
	player.velocity = Vector2.ZERO
	await frames(75)
	check(player.is_on_floor() and absf(player.position.y - bridge.deck_height(player.position.x)) < 3, "Player lands on and follows the curved deck")
	check(bridge.sag > 3 and bridge.sag < 8.5, "Player weight produces bounded spring sag")
	var before: float = bridge.sag
	Input.action_press("vikram_jump")
	await frames(10)
	Input.action_release("vikram_jump")
	check(not player.is_on_floor() and bridge.sag != before, "Jumping releases the deck and starts its rebound")
	await frames(65)
	check(player.is_on_floor(), "Player lands back on the moving bridge")
	player.position = Vector2(570, bridge.deck_height(570) - 15)
	player.velocity = Vector2.ZERO
	await frames(35)
	Input.action_press("vikram_right")
	await frames(42)
	Input.action_release("vikram_right")
	check(player.position.x > 640 and player.is_on_floor() and player.position.y < 320, "Player walks across the sagging span without falling through seams")
	Input.action_press("vikram_left")
	await frames(42)
	Input.action_release("vikram_left")
	check(player.position.x < 590 and player.is_on_floor(), "Bridge supports travel in reverse")
	player.position = Vector2(350, 288)
	player.velocity = Vector2.ZERO
	await frames(240)
	check(absf(bridge.sag) < 0.15, "Unloaded bridge settles back to its painted shape")
	check(absf(ledge.deck_height(tip.x) - tip.y) < 0.15, "The ledge tip returns to its resting height")
	check(absf(middle.deck_height(middle_tip.x) - middle_tip.y) < 0.15, "The middle ledge tip rebounds to its resting height")
	level.queue_free()
	await process_frame
	var forest = load("res://Levels/vikram_main_level.tscn").instantiate()
	root.add_child(forest)
	current_scene = forest
	await frames(3)
	forest.tutorial_hud.book.close_book()
	while forest.tutorial_hud.book.closing:
		await process_frame
	check(forest.bridges.size() == 2 and forest.bridges[0].polygons.size() > 0, "Current jungle scene still builds both original bridges")
	forest.player.position = Vector2(-184, -10)
	forest.player.velocity = Vector2.ZERO
	await frames(90)
	check(forest.player.is_on_floor() and forest.bridges[0].sag > 3 and forest.bridges[0].sag < 8.5, "Jungle bridge retains its original support and spring response")
	forest.player.position = Vector2(-930, -2)
	forest.player.velocity = Vector2.ZERO
	await frames(240)
	check(absf(forest.bridges[0].sag) < 0.15, "Jungle bridge still settles after unloading")
	forest.queue_free()
	await process_frame
	print("HELL BRIDGE: %d failures" % failures)
	quit(1 if failures else 0)
