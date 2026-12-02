extends Control

const PROMPT = preload("res://scripts/level/book_interaction_prompt.gd")
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const ENEMY_NAMES := ["Final Boss", "Skeleton Summon", "Skeleton Archer", "Special Summon"]
const ENEMY_FEET := [Vector2(55, 82), Vector2(24, 24), Vector2(20, 22), Vector2(84, 90)]
const ENEMY_SCALE := [1.35, 1.5, 1.5, 1.1]
const ZOOM := 1.66
const ARCHER_DEMO_LENGTH := 2.8
const PARRY_SPARK_DURATION := 0.36
const DASH_IMPRINTS := 3
const WIDOW_REACH := preload("res://scripts/level/jungle_combatant.gd").LANDING_REACH

var viewport: SubViewport
var hero: AnimatedSprite2D
var hanging: AnimatedSprite2D
var enemies: Array[AnimatedSprite2D] = []
var normal_frames: SpriteFrames
var carry_frames: SpriteFrames
var action_prompt: Control
var controls: Label
var caption: Label
var arrow: Node2D
var parry_spark: Node2D
var parry_spark_age := 0.0
var dash_ghosts: Array[AnimatedSprite2D] = []
var landing_zone: Node2D
var page := 0
var elapsed := 0.0
var reduced := false
var combat := false
var view_x: float
var tree_x: float
var shrine_x: float
var arena_x: float
var tree_ground: float
var shrine_ground: float
var arena_ground: float
var ground: float
var wind_preview: ColorRect
var background: Node2D

func configure(level: Node2D, combat_guide: bool) -> void:
	combat = combat_guide
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), 239)
	viewport.transparent_bg = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	var image := TextureRect.new()
	image.texture = viewport.get_texture()
	image.size = Vector2(viewport.size)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)
	background = preload("res://scenes/levels/ForestBackground.tscn").instantiate()
	viewport.add_child(background)
	# The tutorial frames its own world view rather than following the game camera.
	background.set_process(false)

	for layer: TileMapLayer in [level.get_node("BG L3"), level.get_node("BG L2"),
			level.get_node("BG L1"), level.get_node("Main Layer"), level.get_node("TreeLayer")]:
		var scenery := TileMapLayer.new()
		scenery.tile_set = layer.tile_set
		scenery.tile_map_data = layer.tile_map_data
		scenery.transform = layer.global_transform
		scenery.modulate = layer.modulate
		scenery.visible = layer.visible
		scenery.z_index = layer.z_index
		scenery.collision_enabled = false
		scenery.navigation_enabled = false
		viewport.add_child(scenery)

	normal_frames = level.player.normal_frames
	carry_frames = level.player.carry_frames
	hero = _actor(normal_frames, 1.0)
	if combat:
		arena_x = level.get_node("Final Boss").position.x - 130
		arena_ground = level.terrain_surface_at(arena_x + 76)
		for index: int in range(ENEMY_NAMES.size()):
			var source := level.get_node(ENEMY_NAMES[index]) as AnimatedSprite2D
			enemies.append(_actor(source.sprite_frames, ENEMY_SCALE[index]))
		arrow = preload("res://scripts/level/jungle_boss_arrow.gd").new()
		arrow.process_mode = Node.PROCESS_MODE_DISABLED
		arrow.z_index = 6
		arrow.rotation = PI
		viewport.add_child(arrow)
		parry_spark = Node2D.new()
		parry_spark.z_index = 7
		parry_spark.hide()
		parry_spark.draw.connect(_draw_parry_spark)
		viewport.add_child(parry_spark)
		for index in DASH_IMPRINTS:
			var ghost := _actor(normal_frames, 1.0)
			ghost.z_index = 4
			ghost.hide()
			dash_ghosts.append(ghost)
		landing_zone = Node2D.new()
		landing_zone.z_index = 3
		landing_zone.hide()
		landing_zone.draw.connect(_draw_landing_zone)
		viewport.add_child(landing_zone)
	else:
		var source: AnimatedSprite2D = level.get_node("HangingBetal").sprite
		tree_x = source.global_position.x
		shrine_x = level.get_node("Shrine").position.x
		tree_ground = level.terrain_surface_at(tree_x - 34)
		shrine_ground = level.terrain_surface_at(shrine_x)
		hanging = _actor(source.sprite_frames, 1.0)
		hanging.centered = source.centered
		hanging.offset = source.offset
		hanging.scale = source.global_scale
		hanging.position = source.global_position
		wind_preview = ColorRect.new()
		wind_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wind_preview.z_index = 3
		wind_preview.size = Vector2(size.x / ZOOM, 145)
		var wind_material := ShaderMaterial.new()
		wind_material.shader = preload("res://shaders/forest_mist.gdshader")
		wind_material.set_shader_parameter("field_size", wind_preview.size)
		wind_preview.material = wind_material
		viewport.add_child(wind_preview)
		action_prompt = PROMPT.new()
		action_prompt.scale = Vector2.ONE * 0.8
		add_child(action_prompt)
	controls = _label(Vector2(12, 8))
	caption = _label(Vector2(12, 244))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _actor(frames: SpriteFrames, art_scale: float) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = frames
	actor.scale = Vector2.ONE * art_scale
	actor.z_index = 5
	viewport.add_child(actor)
	return actor

func _label(at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.size = Vector2(size.x - 24, 40)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", Color("f8dfae"))
	label.add_theme_color_override("font_outline_color", Color("241822"))
	label.add_theme_constant_override("outline_size", 5)
	add_child(label)
	return label

func show_lesson(index: int, reduced_motion: bool) -> void:
	page = index
	reduced = reduced_motion
	var still_times := [1.5, 2.3, 1.7, 1.58, 0.98, 3.5] if combat else [1.5, 2.0, 2.4, 3.3]
	elapsed = still_times[index] if reduced else 0.0
	_pose()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or reduced:
		return
	var loop_length := ARCHER_DEMO_LENGTH if combat and page in [2, 3] else 5.6
	elapsed = fposmod(elapsed + delta, loop_length)
	_pose()

func _pose() -> void:
	if combat:
		ground = arena_ground
		_pose_combat(elapsed)
	else:
		wind_preview.visible = page == 0
		if page == 0:
			_pose_wind(elapsed)
		else:
			ground = shrine_ground if page == 2 else tree_ground
			_pose_story(elapsed, page - 1)
	viewport.canvas_transform = Transform2D(0.0, Vector2.ONE * ZOOM, 0.0, Vector2(-view_x * ZOOM, 192 - ground * ZOOM))
	var extent := Vector2(viewport.size) / ZOOM
	var center := viewport.canvas_transform.affine_inverse() * (Vector2(viewport.size) * 0.5)
	background.align_to_view(extent, center)
	for sway: ShaderMaterial in background.sway_materials:
		sway.set_shader_parameter("motion_scale", 0.0 if reduced else 1.0)

func _pose_wind(t: float) -> void:
	var carrying := t >= 2.8
	var travel_time := t - 2.8 if carrying else t
	ground = shrine_ground if carrying else tree_ground
	view_x = shrine_x - 92 if carrying else tree_x - 170
	var progress := smoothstep(0.15, 2.6, travel_time)
	var x := shrine_x + 105 - 85 * progress if carrying else tree_x - 140 + 90 * progress
	hero.sprite_frames = carry_frames if carrying else normal_frames
	_place_hero(x, &"Run" if travel_time < 2.6 else &"Idle", travel_time, carrying)
	hanging.visible = not carrying
	_frame(hanging, &"hanging", t)
	action_prompt.set_available(false)
	controls.text = "A / D · Follow the wind"
	caption.text = "The wind guides your direction"
	wind_preview.position = Vector2(view_x, ground - 90)
	var wind_material := wind_preview.material as ShaderMaterial
	wind_material.set_shader_parameter("world_left", view_x)
	wind_material.set_shader_parameter("wind_direction", -1.0 if carrying else 1.0)
	wind_material.set_shader_parameter("wind_offset", travel_time * (-28.0 if carrying else 28.0))
	wind_material.set_shader_parameter("motion_time", t)

func _pose_story(t: float, lesson: int) -> void:
	var x: float
	var moving: bool
	var carrying := lesson == 1 or (lesson == 2 and t >= 2.25)
	var action := ""
	hanging.visible = lesson != 1 and not carrying
	_frame(hanging, &"hanging", t)
	if lesson == 1:
		view_x = shrine_x - 92
		x = shrine_x + 105 * (1.0 - smoothstep(0.3, 3.1, t))
		moving = t < 3.1
		controls.text = "A / D · Carry Betal"
		caption.text = "Carry Betal to the shrine" if moving else "Enter the tale and answer Betal"
	else:
		view_x = tree_x - 170
		x = tree_x - 140 + 106 * smoothstep(0.1, 1.55, t) - 75 * smoothstep(2.4, 4.6, t) * float(carrying)
		moving = t < 1.55 or (carrying and t >= 2.4 and t < 4.6)
		if t >= 1.55 and not carrying:
			action = "Hear Betal" if lesson == 0 else "Take Betal"
		controls.text = "A / D · Move    E · Interact"
		caption.text = "Approach the hanging tree" if lesson == 0 else ""
	hero.sprite_frames = carry_frames if carrying else normal_frames
	var clip := &"Run" if moving else &"Idle"
	var clip_time := t
	if lesson == 2 and carrying and t < 3.17:
		clip = &"Mount"
		clip_time = t - 2.25
	_place_hero(x, clip, clip_time, lesson == 1 or carrying)
	action_prompt.position = Vector2(clampf((x - view_x) * ZOOM - 76, 8, 222), 45)
	if not action.is_empty():
		action_prompt.set_caption(action)
	action_prompt.set_available(not action.is_empty())

func _pose_combat(t: float) -> void:
	view_x = arena_x
	var x := arena_x + 76.0
	var foe := arena_x + 172.0
	var clip := &"Idle"
	var clip_time := t
	for actor: AnimatedSprite2D in enemies:
		actor.hide()
	arrow.hide()
	parry_spark.hide()
	landing_zone.hide()
	for ghost in dash_ghosts:
		ghost.hide()
	controls.text = ""
	match page:
		0:
			_enemy(0, foe, &"attack" if t < 1.8 else &"idle", maxf(t - 0.45, 0))
			x += -23 * smoothstep(0.55, 1.05, t) + 84 * smoothstep(1.72, 2.36, t)
			if t >= 2.36 and t < 2.85:
				clip = &"Attack1"
				clip_time = t - 2.36
			elif t >= 0.55 and t < 2.36:
				clip = &"Run"
			controls.text = "A / D · Move    Left click · Swing"
			caption.text = "Step out of the swing" if t < 1.8 else "Strike in the recovery window"
		1:
			var advancing := t < 1.55
			_enemy(1, foe - 62 * smoothstep(0.2, 1.55, t), &"run" if advancing else (&"attack" if t < 1.95 else &"death"), t if advancing else maxf(t - 1.95, 0))
			if t >= 1.62 and t < 2.16:
				clip = &"Attack1"
				clip_time = t - 1.62
			caption.text = "Let the guard come into sword range"
		2, 3:
			_pose_archer(t, x, foe, page == 3)
			return
		4:
			_pose_dash(t, x, foe)
			return
		5:
			if t < 1.55:
				_enemy(3, foe, &"charge", t)
			elif t < 2.05:
				_enemy(3, foe, &"vanish", t - 1.55)
			elif t >= 2.65:
				_enemy(3, arena_x + 76, &"vanish attack" if t < 3.25 else &"idle", t - 2.65, false)
			x += 85 * smoothstep(1.65, 2.56, t) - 55 * smoothstep(3.25, 3.75, t)
			if t >= 3.75 and t < 4.25:
				clip = &"Attack1"
				clip_time = t - 3.75
			elif (t >= 1.65 and t < 2.56) or (t >= 3.25 and t < 3.75):
				clip = &"Run"
			caption.text = "Keep moving when she vanishes" if t < 3.25 else "Strike after the landing"
	_place_hero(x, clip, clip_time, (page == 0 and t < 1.05) or (page == 5 and t >= 3.25))

func _pose_dash(t: float, origin: float, archer_x: float) -> void:
	var against_widow := t >= ARCHER_DEMO_LENGTH
	var beat := fposmod(t, ARCHER_DEMO_LENGTH)
	var direction := -1.0 if against_widow else 1.0
	var launch_time := 1.02 if against_widow else 0.84
	if against_widow:
		origin += 30.0
		if beat >= 0.82:
			_enemy(3, origin + 31.0, &"vanish attack" if beat < 1.45 else &"idle", beat - 0.82)
			if beat < 1.12:
				landing_zone.position = Vector2(origin, ground)
				landing_zone.show()
		caption.text = "Dash as the Widow strikes"
	else:
		_enemy(2, archer_x, &"attack" if beat < 1.35 else &"idle", beat)
		if beat >= 0.63 and beat < 1.45:
			arrow.position = Vector2(archer_x - 15.0 - (beat - 0.63) * 225.0, ground - 23.0)
			arrow.show()
		caption.text = "Dash through an incoming arrow"
	controls.text = "Left Shift · Dash"
	var progress := clampf((beat - launch_time) / 0.20, 0.0, 1.0)
	var dashing := progress > 0.0 and progress < 1.0
	var distance := 60.0 * (1.0 - pow(1.0 - progress, 1.35))
	_place_hero(origin + direction * distance, &"Run" if dashing else &"Idle", beat, direction < 0.0)
	if dashing:
		hero.frame = 3
	var trail_alpha := 1.0 - smoothstep(0.20, 0.39, beat - launch_time)
	for index in dash_ghosts.size():
		var gap := (index + 1) * 11.0
		if distance < gap or trail_alpha <= 0.0 or (reduced and index > 0):
			continue
		var ghost := dash_ghosts[index]
		ghost.animation = &"Run"
		ghost.frame = 3
		ghost.flip_h = hero.flip_h
		ghost.position = hero.position - Vector2(gap * direction, 0.0)
		ghost.modulate = Color(Color("8cd3be").lerp(Color("f5dfae"), 1.0 - float(index) / DASH_IMPRINTS), trail_alpha * (0.50 - index * 0.11))
		ghost.show()

func _draw_landing_zone() -> void:
	landing_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.17))
	landing_zone.draw_circle(Vector2.ZERO, WIDOW_REACH, Color(0.90, 0.75, 0.48, 0.22))
	landing_zone.draw_arc(Vector2.ZERO, WIDOW_REACH, 0.0, TAU, 40, Color("e6bf7a"), 2.0)

func _pose_archer(demo_time: float, hero_x: float, archer_x: float, parrying: bool) -> void:
	const SHOT_TIME := 1.2
	const ARROW_SPEED := 200.0
	const ARROW_FLIGHT := 0.75
	var bow_x := archer_x + 24 * smoothstep(0.1, 0.7, demo_time)
	_enemy(2, bow_x, &"run" if demo_time < 0.7 else (&"attack" if demo_time < 2.08 else &"idle"), maxf(demo_time - 0.7, 0))
	var launch := Vector2(archer_x + 24 - 17, ground - 23)
	var contact := Vector2(hero_x + 42, launch.y)
	var contact_time := SHOT_TIME + (launch.x - contact.x) / ARROW_SPEED
	var arrow_end := contact_time if parrying else SHOT_TIME + ARROW_FLIGHT
	if demo_time >= SHOT_TIME and demo_time < arrow_end:
		arrow.position = launch + Vector2.LEFT * ARROW_SPEED * (demo_time - SHOT_TIME)
		arrow.show()

	if parrying:
		var swing_time := demo_time - (contact_time - 0.18)
		var swinging := swing_time >= 0.0 and swing_time < 0.44
		_place_hero(hero_x, &"Attack1" if swinging else &"Idle", swing_time if swinging else demo_time, false)
		parry_spark_age = demo_time - contact_time
		if parry_spark_age >= 0.0 and parry_spark_age < PARRY_SPARK_DURATION:
			parry_spark.position = contact
			parry_spark.show()
			parry_spark.queue_redraw()
		controls.text = "Left click · Parry"
		caption.text = "Face the arrow, then swing"
	else:
		var jump := clampf((demo_time - 1.42) / 0.85, 0.0, 1.0)
		var clip := &"Idle"
		if jump > 0 and jump < 1:
			clip = &"Jump" if jump < 0.5 else &"Fall"
		_place_hero(hero_x, clip, fposmod(demo_time - 1.42, 0.425), false, sin(jump * PI) * 52)
		controls.text = "Space · Jump"
		caption.text = "Jump as the arrow approaches"

func _draw_parry_spark() -> void:
	var progress := parry_spark_age / PARRY_SPARK_DURATION
	var tint := Color(1.0, 0.82, 0.42, 1.0 - progress)
	for index in range(6):
		var ray := Vector2.from_angle(index * TAU / 6.0 + PI / 12.0)
		parry_spark.draw_line(ray * (3 + 8 * progress), ray * (13 + 12 * progress), tint, 2.0)
	parry_spark.draw_circle(Vector2.ZERO, 3.0 * (1.0 - progress), tint)

func _place_hero(x: float, clip: StringName, time: float, face_left: bool, lift: float = 0.0) -> void:
	hero.flip_h = face_left
	hero.position = Vector2(x, ground - 20 - lift)
	_frame(hero, clip, time)

func _enemy(index: int, x: float, clip: StringName, time: float, face_left: bool = true) -> void:
	var actor := enemies[index]
	actor.show()
	actor.flip_h = face_left
	_frame(actor, clip, time, 14.0 if index == 3 else 13.0)
	var cell := actor.sprite_frames.get_frame_texture(actor.animation, actor.frame).get_size()
	var offset: Vector2 = cell * 0.5 - ENEMY_FEET[index]
	offset.x *= -1 if face_left else 1
	actor.position = Vector2(x, ground) + offset * actor.scale

func _frame(actor: AnimatedSprite2D, clip: StringName, time: float, attack_speed: float = 0.0) -> void:
	actor.animation = clip
	var frames := actor.sprite_frames
	var loops := clip in [&"idle", &"run"] if attack_speed > 0 else frames.get_animation_loop(clip)
	var speed := attack_speed if attack_speed > 0 and not loops else frames.get_animation_speed(clip)
	var index := int(time * speed)
	var count := frames.get_frame_count(clip)
	actor.frame = index % count if loops else mini(index, count - 1)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("241822"))
