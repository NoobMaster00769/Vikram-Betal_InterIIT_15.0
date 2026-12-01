extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ")+label)
	if not ok: failures += 1

func run_checks() -> void:
	var packed: PackedScene = load("res://Levels/vikram_main_level.tscn")
	var level: Node2D = packed.instantiate()
	var terrain: StaticBody2D = level.get_node("TerrainCollision")
	check(terrain.get_child_count() == 42,"Terrain and boundary colliders exist before runtime")
	var rope: Node2D = level.get_node("RopeBridgeMotion")
	var short_bridge: Node2D = level.get_node("ShortBridgeMotion")
	check(rope.get_node("DeckCollision").get_child_count() == 13 and short_bridge.get_node("DeckCollision").get_child_count() == 2,"Both bridge decks are saved as editable polygons")
	var edited: CollisionShape2D
	var spawn_x: float = level.get_node("ForestSpawn").position.x
	var highest: float = INF
	for collider: CollisionShape2D in terrain.get_children():
		if collider.get_meta("level_boundary",false): continue
		var rectangle: RectangleShape2D = collider.shape
		var top: float = collider.position.y-rectangle.size.y*.5
		if absf(collider.position.x-spawn_x) <= rectangle.size.x*.5 and top < highest:
			highest = top
			edited = collider
	var original_position: Vector2 = edited.position
	edited.position.y -= 8
	var polygon: CollisionPolygon2D = rope.get_node("DeckCollision").get_child(0)
	var edited_polygon: PackedVector2Array = polygon.polygon.duplicate()
	for i: int in range(edited_polygon.size()): edited_polygon[i].y -= 2
	polygon.polygon = edited_polygon
	var removed: Node = rope.get_node("DeckCollision").get_child(12)
	removed.free()
	root.add_child(level)
	current_scene = level
	check(terrain.get_child_count() == 42 and level.get_node("TerrainCollision") == terrain,"Runtime reuses authored terrain without adding duplicates")
	check(edited.position == original_position+Vector2(0,-8),"Ground edits survive initialization")
	check(absf(level.player.position.y-(highest-8-.02)) < .001,"Spawn follows edited ground height")
	check(rope.polygons.size() == 12 and rope.base_polygons[0] == edited_polygon,"Bridge polygon edits and deletions survive initialization")
	check(level.left_edge == -1120 and level.right_edge == 1024,"Camera bounds match the baked terrain")
	await process_frame
	level.tutorial_hud.book.close_book()
	for i: int in range(45):
		await physics_frame
		await process_frame
	check(level.player.is_on_floor(),"Vikram lands on the edited saved ground")
	check(rope.get_node("DeckCollision").get_child_count() == 12,"Bridge updates do not recreate deleted colliders")
	check(level.get_node("ArenaBoundaries/LeftBoundary").disabled,"Arena walls stay disabled during forest exploration")
	for sound: Node in level.find_children("*","AudioStreamPlayer",true,false): sound.stop()
	current_scene.queue_free()
	await process_frame
	change_scene_to_file("res://scenes/levels/JungleBossTest.tscn")
	await scene_changed
	await process_frame
	var fight: Node2D = current_scene.boss_fight
	check(fight.walls == current_scene.get_node("ArenaBoundaries") and not fight.walls.get_node("LeftBoundary").disabled,"Boss battle enables the saved arena wall shapes")
	check(fight.arena_left == -1128 and fight.arena_right == -496,"Arena limits come from the saved wall positions")
	for sound: Node in current_scene.find_children("*","AudioStreamPlayer",true,false): sound.stop()
	current_scene.queue_free()
	await process_frame
	print("BAKED JUNGLE COLLISION CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
