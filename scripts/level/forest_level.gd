extends Node2D
## Playable forest: keyboard movement, mouse sword, and authored walking surfaces.
const PLAYER = preload("res://scenes/player/Vikram.tscn")
const FINAL_BOSS = preload("res://scripts/level/final_boss.gd")
const HEALTH_HUD = preload("res://scripts/level/forest_health_hud.gd")
@export_file("*.tscn") var pabuji_next_level_scene: String = ""
var player: CharacterBody2D
var camera: Camera2D
var left_edge: float
var right_edge: float
var camera_position: Vector2
var camera_shake := 0.0
var shake_phase := 0.0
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
	player.impact.connect(_on_player_impact)
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "CombatHUD"
	add_child(hud_layer)
	var health_hud := HEALTH_HUD.new()
	health_hud.player = player
	hud_layer.add_child(health_hud)
	var final_boss := get_node_or_null("Final Boss") as FINAL_BOSS
	if final_boss != null:
		final_boss.player = player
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
	var encounter: Node = preload("res://scripts/level/betal_tree_encounter.gd").new()
	encounter.name = "BetalTreeEncounter"
	encounter.next_level_scene = pabuji_next_level_scene
	add_child(encounter)

func _starting_position() -> Vector2:
	# Follow the authored starting bank when the level is shortened or moved.
	var spawn_x := left_edge + 48.0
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
		var jungle_ground := source == 7 and atlas.x >= 2 and atlas.x <= 4 and atlas.y >= 1 and atlas.y <= 2
		var cremation_ground := source == 1 and atlas.x == 3 and atlas.y >= 2 and atlas.y <= 3
		# The opening path uses jungle filler directly below the cremation grass.
		var topped_filler := false
		if source == 7 and atlas == Vector2i(3, 3):
			var above := cell + Vector2i.UP
			topped_filler = terrain.get_cell_source_id(above) == 1 and terrain.get_cell_atlas_coords(above) == Vector2i(3, 1)
		if not (jungle_ground or cremation_ground or topped_filler):
			continue
		# Jungle grass has transparent padding; cremation earth starts at pixel zero.
		var inset := 14 if source == 7 and atlas.y == 1 else 0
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
	# Extremely small previews cannot fit even one source pixel at native zoom.
	pixel_scale = roundf(desired_pixels) if desired_pixels >= 1.0 else desired_pixels
	camera.zoom = Vector2.ONE * pixel_scale / maxf(stretch, 0.01)

func _physics_process(delta: float) -> void:
	_update_pixel_zoom()
	var look: float = player.facing * 25
	var target := Vector2(player.position.x + look, CAMERA_Y)
	camera_position.x = lerpf(camera_position.x, target.x, 1.0 - exp(-delta * 9.0))
	camera_position.y = CAMERA_Y
	camera.position = Vector2(roundf(camera_position.x * pixel_scale) / pixel_scale, CAMERA_Y)
	shake_phase += delta
	camera_shake = move_toward(camera_shake, 0.0, delta * 14.0)
	camera.offset = Vector2(sin(shake_phase * 79.0), cos(shake_phase * 63.0) * 0.65) * camera_shake
	camera.force_update_scroll()

func _on_player_impact(strength: float) -> void:
	if not Preferences.values.get("reduced_motion", false):
		camera_shake = maxf(camera_shake, minf(strength, 4.2))

func _process(_delta: float) -> void:
	# Pixel alignment may update every rendered frame; camera travel must not
	# drift between the fixed player steps and create a vibrating silhouette.
	player.snap_visual_to_pixels(pixel_scale)
	$ForestBackground.align_to_camera(camera)
