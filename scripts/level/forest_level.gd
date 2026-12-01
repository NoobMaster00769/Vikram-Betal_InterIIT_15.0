extends Node2D
## Playable forest: keyboard movement, mouse sword, and authored walking surfaces.
const PLAYER = preload("res://scenes/player/Vikram.tscn")
@export_file("*.tscn") var pabuji_next_level_scene: String = ""
@export var boss_test_mode: bool = false
@export var boss_story_entry: bool = false
const BOSS_ARENA := "res://scenes/levels/JungleBossArena.tscn"
var return_to_boss_armed := false
var boss_transitioning := false
var return_previous_x := 0.0
var betal_companion: Node2D
var flow_cover: ColorRect
signal boss_transition_started
var boss_fight: Node2D
var player: CharacterBody2D
var camera: Camera2D
var left_edge: float
var right_edge: float
var camera_position: Vector2
const CAMERA_Y := -78.0
var pixel_scale: float = 4.0
var bridge_specs: Array[Dictionary] = []
var bridges: Array[Node2D] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Follow after the player's movement, on the same fixed tick.
	process_physics_priority = 100
	_build_terrain()
	player = PLAYER.instantiate()
	player.position = _starting_position()
	player.z_index = 5
	add_child(player)
	for spec: Dictionary in bridge_specs:
		var bridge := preload("res://scripts/level/reactive_bridge.gd").new()
		bridge.name = spec.name
		add_child(bridge)
		bridge.configure(get_node(spec.art), spec.points, player, spec.weight)
		bridges.append(bridge)
	add_child(preload("res://scripts/level/forest_atmosphere.gd").new())
	camera = $Camera2D
	camera.limit_left = int(left_edge)
	camera.limit_right = int(right_edge)
	camera.limit_top = -100000
	camera.limit_bottom = 64
	camera.position_smoothing_enabled = false
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	camera_position = Vector2(player.position.x + 25, CAMERA_Y)
	_update_pixel_zoom()
	camera.position = camera_position.round()
	camera.make_current()
	camera.force_update_scroll()
	$ForestBackground.align_to_camera(camera)
	# Prevent a mouse/key held to skip the intro from triggering an attack or jump.
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("vikram_"):
			Input.action_release(action)
	# The preview actors belong to the arena, not to the three forest journeys.
	for title: String in ["Final Boss", "Skeleton Summon", "Skeleton Archer", "Special Summon"]:
		var art := get_node_or_null(title) as CanvasItem
		if art != null:
			art.hide()
	if boss_test_mode:
		boss_fight = preload("res://scripts/level/jungle_boss_fight.gd").new()
		boss_fight.name = "JungleBossFight"
		add_child(boss_fight)
		_add_betal_companion(false)
		if boss_story_entry:
			_reveal_boss_arena()
		return
	var encounter: Node = preload("res://scripts/level/betal_tree_encounter.gd").new()
	encounter.name = "BetalTreeEncounter"
	encounter.next_level_scene = pabuji_next_level_scene
	add_child(encounter)

func _starting_position() -> Vector2:
	# Follow the authored starting bank when the level is shortened or moved.
	var marker := get_node_or_null("ForestSpawn") as Marker2D
	var spawn_x := marker.position.x if marker != null else left_edge + 48.0
	var floor_y := INF
	for collider: CollisionShape2D in $TerrainCollision.get_children():
		var rectangle := collider.shape as RectangleShape2D
		if rectangle == null or rectangle.size.x <= 16:
			continue
		var half_size := rectangle.size * 0.5
		if spawn_x >= collider.position.x-half_size.x and spawn_x <= collider.position.x+half_size.x:
			floor_y = minf(floor_y,collider.position.y-half_size.y)
	return Vector2(spawn_x,floor_y-0.02)

func _build_terrain() -> void:
	var terrain: TileMapLayer = get_node("Main Layer")
	var size := Vector2(terrain.tile_set.tile_size)
	var rows: Dictionary = {}
	for cell: Vector2i in terrain.get_used_cells():
		var source := terrain.get_cell_source_id(cell)
		var atlas := terrain.get_cell_atlas_coords(cell)
		var solid := (source == 7 and atlas.x >= 2 and atlas.x <= 4 and atlas.y >= 1 and atlas.y <= 3) or (source == 1 and atlas.x == 3 and atlas.y >= 1 and atlas.y <= 3)
		if not solid:
			continue
		# Match the visible grass: both atlas top rows contain transparent padding.
		var inset := (14 if source == 7 else 12) if atlas.y == 1 else 0
		var key := Vector2i(cell.y, inset)
		if not rows.has(key):
			rows[key] = []
		rows[key].append(cell.x)
	var body := StaticBody2D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1
	body.collision_mask = 2
	add_child(body)
	left_edge = INF
	right_edge = -INF
	for row: Vector2i in rows:
		var columns: Array = rows[row]
		columns.sort()
		var start: int = columns[0]
		var previous := start
		for i: int in range(1, columns.size() + 1):
			if i < columns.size() and columns[i] == previous + 1:
				previous = columns[i]
				continue
			var shape := CollisionShape2D.new()
			var rectangle := RectangleShape2D.new()
			rectangle.size = Vector2((previous - start + 1) * size.x, size.y - row.y)
			shape.shape = rectangle
			shape.position = Vector2((start + previous + 1) * 0.5 * size.x, row.x * size.y + (row.y + size.y) * 0.5)
			body.add_child(shape)
			left_edge = minf(left_edge, start * size.x)
			right_edge = maxf(right_edge, (previous + 1) * size.x)
			if i < columns.size():
				start = columns[i]
				previous = start
	# RopeBridge artwork is raised 16 pixels so its ends meet the two banks.
	# Follow the visible deck, including the shallow sag, rather than the railing.
	bridge_specs.append({"name": "RopeBridgeMotion", "art": "RopeBridge", "weight": 5.5, "points": PackedVector2Array([
		Vector2(-288, -2), Vector2(-272, -1), Vector2(-256, 3),
		Vector2(-240, 6), Vector2(-224, 10), Vector2(-208, 13),
		Vector2(-192, 14), Vector2(-176, 14), Vector2(-160, 13),
		Vector2(-144, 11), Vector2(-128, 9), Vector2(-112, 5),
		Vector2(-96, 1), Vector2(-80, 0)])})
	# Short wooden crossing between the two earth banks.
	bridge_specs.append({"name": "ShortBridgeMotion", "art": "ShortBridge", "weight": 1.5, "points": PackedVector2Array([Vector2(288, 0), Vector2(320, 0), Vector2(352, 16)])})
	for x: float in [left_edge - 8, right_edge + 8]:
		var wall := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(16, 1000)
		wall.shape = rectangle
		wall.position = Vector2(x, -250)
		body.add_child(wall)

func _update_pixel_zoom() -> void:
	# canvas_items stretches 1920 to the actual window. Keep source pixels whole
	# at 720p, 1080p and after resizing, without changing menu/cinematic rendering.
	var stretch := get_viewport().get_stretch_transform().get_scale().x
	var desired_pixels := 4.0 * stretch
	if boss_fight != null and boss_fight.started:
		# Frame the complete arena so the summoner and Widow stay visible together.
		desired_pixels = minf(desired_pixels, get_viewport_rect().size.x * stretch / (boss_fight.arena_right - boss_fight.arena_left + 64.0))
		pixel_scale = desired_pixels
		camera.zoom = Vector2.ONE * pixel_scale / maxf(stretch, 0.01)
		return
	# Extremely small previews cannot fit even one source pixel at native zoom.
	pixel_scale = roundf(desired_pixels) if desired_pixels >= 1.0 else desired_pixels
	camera.zoom = Vector2.ONE * pixel_scale / maxf(stretch, 0.01)

func _physics_process(delta: float) -> void:
	_check_boss_return()
	_update_pixel_zoom()
	var look: float = player.facing * 25
	var target := Vector2(player.position.x + look, CAMERA_Y)
	if boss_fight != null and boss_fight.started:
		target.x = (boss_fight.arena_left + boss_fight.arena_right) * 0.5
	camera_position.x = lerpf(camera_position.x, target.x, 1.0 - exp(-delta * 7.0))
	camera_position.y = CAMERA_Y
	camera.position = Vector2(roundf(camera_position.x * pixel_scale) / pixel_scale, CAMERA_Y)
	camera.force_update_scroll()

func _process(_delta: float) -> void:
	# Pixel alignment may update every rendered frame; camera travel must not
	# drift between the fixed player steps and create a vibrating silhouette.
	player.snap_visual_to_pixels(pixel_scale)
	$ForestBackground.align_to_camera(camera)

func arm_boss_return() -> void:
	if return_to_boss_armed or boss_transitioning:
		return
	return_to_boss_armed = true
	return_previous_x = player.position.x
	_add_betal_companion(true)

func _add_betal_companion(follow_player: bool) -> void:
	if is_instance_valid(betal_companion):
		return
	betal_companion = preload("res://scripts/level/betal_companion.gd").new()
	betal_companion.name = "BetalCompanion"
	betal_companion.hover_anchor = player.position + Vector2(-28, -64)
	if follow_player:
		betal_companion.follow_target = player
	add_child(betal_companion)

func _check_boss_return() -> void:
	if not return_to_boss_armed or boss_transitioning or not player.control_enabled:
		return
	var gate := get_node("BossReturnGate") as Marker2D
	var x := player.position.x
	var crossed_left := return_previous_x > gate.position.x and x <= gate.position.x and x < return_previous_x
	return_previous_x = x
	if crossed_left and absf(player.position.y - gate.position.y) < 110:
		_enter_boss_arena()

func _make_flow_cover(alpha: float) -> ColorRect:
	var layer := CanvasLayer.new()
	layer.name = "BossHandoffFade"
	layer.layer = 150
	add_child(layer)
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, alpha)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return cover

func _enter_boss_arena() -> void:
	if boss_transitioning:
		return
	boss_transitioning = true
	return_to_boss_armed = false
	player.control_enabled = false
	player.velocity = Vector2.ZERO
	player.attack_left = 0
	player.combo_queued = false
	player.sprite.play("Idle")
	boss_transition_started.emit()
	flow_cover = _make_flow_cover(0)
	var fade := create_tween()
	fade.tween_property(flow_cover, "color:a", 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fade.finished
	# The arena hosts the cinematic behind this completed fade, ready for impact cut.
	get_tree().change_scene_to_file(BOSS_ARENA)

func _reveal_boss_arena() -> void:
	boss_fight.active = false
	player.control_enabled = false
	flow_cover = _make_flow_cover(1)
	var cinematic: CanvasLayer = preload("res://scenes/cutscene/CutscenePlayer.tscn").instantiate()
	add_child(cinematic)
	var finale: Node = preload("res://scripts/finale/finale_flow.gd").new()
	finale.cutscene_player = cinematic
	add_child(finale)
	finale.on_boss_trigger_reached()
	flow_cover.hide()
	await finale.boss_intro_finished
	player.control_enabled = true
	boss_fight.active = true
	cinematic.queue_free()
	finale.queue_free()
	flow_cover.get_parent().queue_free()
