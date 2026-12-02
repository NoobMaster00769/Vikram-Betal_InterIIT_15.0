extends Node2D
## Playable forest: keyboard movement, mouse sword, and authored walking surfaces.
const PLAYER = preload("res://scenes/player/Vikram.tscn")
const TUTORIAL_HUD = preload("res://scripts/level/forest_tutorial_hud.gd")
const HEALTH_BAR = preload("res://scripts/level/jungle_health_bar.gd")
@export_file("*.tscn") var pabuji_next_level_scene: String = ""
@export var boss_test_mode: bool = false
@export var boss_story_entry: bool = false
const BOSS_ARENA := "res://scenes/levels/JungleBossArena.tscn"
var return_to_boss_armed := false
var boss_transitioning := false
var return_previous_x := 0.0
var betal_companion: Node2D
var flow_cover: ColorRect
var ending_started: bool = false
var ending_player: CanvasLayer
var ending_flow: Node
signal game_complete
signal boss_transition_started
var boss_fight: Node2D
var tutorial_hud: CanvasLayer
var boss_guide_page := 0
var boss_retry_entry := false
var boss_retrying := false
var travel_health_bar: Control
var player: CharacterBody2D
var camera: Camera2D
var left_edge: float
var right_edge: float
var camera_position: Vector2
const CAMERA_Y := -78.0
var pixel_scale: float = 4.0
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
	for pair: Array in [["RopeBridgeMotion", "RopeBridge"], ["ShortBridgeMotion", "ShortBridge"]]:
		var bridge: Node2D = get_node(pair[0])
		bridge.configure(get_node(pair[1]), bridge.deck_points, player, bridge.max_sag)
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
		boss_fight.boss_defeated.connect(_on_boss_defeated)
		boss_fight.boss_lost.connect(_on_boss_lost)
		_add_betal_companion(false)
		if boss_retry_entry:
			_reveal_boss_retry()
		elif boss_story_entry:
			_reveal_boss_arena()
		return
	preload("res://scripts/level/forest_sword_monument.gd").add_to_layer($"BG L2")
	var breakable := preload("res://scripts/level/forest_breakable.gd")
	breakable.replace_tiles($"BG L1", 1, Vector2i(8, 11), Vector2i(3, 3), true)
	breakable.replace_tiles($"BG L1", 1, Vector2i(27, 7), Vector2i(2, 3), false)
	breakable.replace_tiles($"BG L2", 0, Vector2i(22, 12), Vector2i(2, 2), false)
	_build_travel_health_hud()
	var encounter: Node = preload("res://scripts/level/betal_tree_encounter.gd").new()
	encounter.name = "BetalTreeEncounter"
	encounter.next_level_scene = pabuji_next_level_scene
	add_child(encounter)
	tutorial_hud = TUTORIAL_HUD.new()
	add_child(tutorial_hud)
	tutorial_hud.set_chapter(false)
	_open_starting_guide.call_deferred()

func _open_starting_guide() -> void:
	# Standalone tale returns may reconstruct this scene and resume a question.
	if not tutorial_hud.encounter.busy:
		tutorial_hud.introduce_chapter()
	else:
		tutorial_hud.tome.show()

func _build_travel_health_hud() -> void:
	var health_hud := CanvasLayer.new()
	health_hud.name = "VikramHealthHUD"
	health_hud.layer = 40
	add_child(health_hud)
	travel_health_bar = HEALTH_BAR.new()
	travel_health_bar.player_style = true
	# Forest travel precedes combat; the arena begins with the same full vitality.
	travel_health_bar.max_value = 24
	travel_health_bar.value = 24
	health_hud.add_child(travel_health_bar)
	_layout_travel_health_hud()
	get_viewport().size_changed.connect(_layout_travel_health_hud)

func _layout_travel_health_hud() -> void:
	travel_health_bar.position = Vector2(32, 32)
	travel_health_bar.size = HEALTH_BAR.player_hud_size(get_viewport_rect().size.x)

func _starting_position() -> Vector2:
	var marker: Marker2D = get_node_or_null("ForestSpawn") as Marker2D
	var spawn_x: float = marker.position.x if marker != null else left_edge + 48.0
	var floor_y: float = terrain_surface_at(spawn_x)
	if not is_finite(floor_y):
		floor_y = marker.position.y if marker != null else 0.0
	return Vector2(spawn_x, floor_y - 0.02)

func terrain_collider_rect(collider: CollisionShape2D) -> Rect2:
	var rectangle: RectangleShape2D = collider.shape as RectangleShape2D
	if rectangle == null: return Rect2()
	var half_size: Vector2 = rectangle.size * .5
	var result: Rect2 = Rect2(to_local(collider.to_global(-half_size)), Vector2.ZERO)
	for corner: Vector2 in [Vector2(half_size.x,-half_size.y), half_size, Vector2(-half_size.x,half_size.y)]:
		result = result.expand(to_local(collider.to_global(corner)))
	return result

func terrain_surface_at(x: float) -> float:
	var floor_y: float = INF
	for child: Node in $TerrainCollision.get_children():
		if not child is CollisionShape2D or child.disabled or child.get_meta("level_boundary", false): continue
		var bounds: Rect2 = terrain_collider_rect(child)
		if bounds.has_area() and x >= bounds.position.x and x <= bounds.end.x:
			floor_y = minf(floor_y, bounds.position.y)
	return floor_y

func _build_terrain() -> void:
	# Collision nodes are authored in the scene. Never regenerate over editor changes.
	left_edge = INF
	right_edge = -INF
	for child: Node in $TerrainCollision.get_children():
		if not child is CollisionShape2D or child.disabled or child.get_meta("level_boundary", false): continue
		var bounds: Rect2 = terrain_collider_rect(child)
		if bounds.has_area():
			left_edge = minf(left_edge,bounds.position.x)
			right_edge = maxf(right_edge,bounds.end.x)
	if not is_finite(left_edge) or not is_finite(right_edge):
		left_edge = -1120.0
		right_edge = 1024.0
		push_warning("Jungle TerrainCollision contains no enabled rectangular ground shapes.")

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
	if player.dash_left > 0.0 and not Preferences.values.reduced_motion:
		look += player.facing * 16.0 * smoothstep(0.0, 0.12, player.dash_left)
	var target := Vector2(player.position.x + look, CAMERA_Y)
	if boss_fight != null and boss_fight.started:
		var half_view := get_viewport_rect().size.x / camera.zoom.x * 0.5
		target.x = maxf((boss_fight.arena_left + boss_fight.arena_right) * 0.5 + 48.0, left_edge + 8.0 + half_view)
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
	betal_companion.guide_to(get_node("BossReturnGate").position)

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
	player.cinematic_run_direction = -1.0
	player.attack_left = 0
	player.combo_queued = false
	boss_transition_started.emit()
	tutorial_hud.hide()
	flow_cover = _make_flow_cover(0)
	var fade := create_tween()
	fade.tween_property(flow_cover, "color:a", 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fade.finished
	# The arena hosts the cinematic behind this completed fade, ready for impact cut.
	var arena: Node2D = load(BOSS_ARENA).instantiate()
	get_tree().change_scene_to_node(arena)

func _reveal_boss_arena() -> void:
	boss_fight.active = false
	boss_fight.hud.hide()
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
	tutorial_hud = TUTORIAL_HUD.new()
	add_child(tutorial_hud)
	tutorial_hud.set_chapter(true, boss_guide_page)
	tutorial_hud.introduce_chapter()
	await tutorial_hud.tome_landed
	player.control_enabled = true
	boss_fight.active = true
	boss_fight.hud.show()
	cinematic.queue_free()
	finale.queue_free()
	flow_cover.get_parent().queue_free()

func _on_boss_lost() -> void:
	if boss_retrying or ending_started:
		return
	boss_retrying = true
	flow_cover = _make_flow_cover(0)
	var fade := create_tween()
	fade.tween_property(flow_cover, "color:a", 1.0, 0.45)
	await fade.finished
	var arena: Node2D = load(scene_file_path if not scene_file_path.is_empty() else BOSS_ARENA).instantiate()
	arena.boss_retry_entry = true
	if tutorial_hud != null:
		arena.boss_guide_page = tutorial_hud.book.page
	get_tree().change_scene_to_node(arena)

func _reveal_boss_retry() -> void:
	boss_fight.active = false
	player.control_enabled = false
	player.sprite.play("Idle")
	tutorial_hud = TUTORIAL_HUD.new()
	add_child(tutorial_hud)
	tutorial_hud.set_chapter(true, boss_guide_page)
	tutorial_hud.tome.show()
	flow_cover = _make_flow_cover(1)
	var fade := create_tween()
	fade.tween_property(flow_cover, "color:a", 0.0, 0.45)
	await fade.finished
	flow_cover.get_parent().queue_free()
	player.control_enabled = true
	boss_fight.active = true

func _on_boss_defeated() -> void:
	if ending_started: return
	ending_started = true
	# Only the presentation changes: preserve the existing combat's victory result.
	boss_fight.victory_pending = false
	boss_fight.hud.hide()
	if tutorial_hud != null:
		tutorial_hud.hide()
	flow_cover = _make_flow_cover(0)
	var fade: Tween = create_tween()
	fade.tween_property(flow_cover,"color:a",1.0,.65)
	await fade.finished
	ending_player = preload("res://scenes/cutscene/CutscenePlayer.tscn").instantiate()
	ending_player.name = "EndingCutscenePlayer"
	add_child(ending_player)
	ending_flow = preload("res://scripts/finale/finale_flow.gd").new()
	ending_flow.name = "EndingFlow"
	ending_flow.cutscene_player = ending_player
	add_child(ending_flow)
	ending_flow.game_complete.connect(_on_game_complete)
	ending_flow.on_boss_defeated()
	flow_cover.hide()

func _on_game_complete() -> void:
	flow_cover.show()
	game_complete.emit()
	get_tree().change_scene_to_file.call_deferred("res://scenes/menu/MainMenu.tscn")
