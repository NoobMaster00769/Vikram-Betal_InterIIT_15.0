extends Control
## Render copies of the authored desert and pose actors without running gameplay.
const ART = preload("res://scripts/level/desert_animation_frames.gd")
const GROUND = preload("res://scripts/level/desert_grounding.gd")
const SPEAR_ART = preload("res://scripts/player/pabuji_spear.gd")
const PROMPT = preload("res://scripts/level/book_interaction_prompt.gd")
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
# Frame the open track near the mounted bandits and the ridge near the foot bandits.
const CHASE_FLOOR := Vector2(2450, 96)
const COMBAT_FLOOR := Vector2(3648, -96)
const BANK_CLEARANCE := 32.0
const ZOOM := 1.6

var viewport: SubViewport
var camera: Camera2D
var shore: Vector2
var pool_materials: Array[ShaderMaterial] = []
var rider: AnimatedSprite2D
var foot: AnimatedSprite2D
var horse: AnimatedSprite2D
var opponent: AnimatedSprite2D
var fleeing_bandit: AnimatedSprite2D
var caption: Label
var controls: Label
var damage_number: Label
var action_prompt: Control
var page := 0
var elapsed := 0.0
var reduced_motion := false
var standing_damage: int
var charge_damage: int
var contact_time: float

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func configure(level: Node2D) -> void:
	var player: CharacterBody2D = level.player
	standing_damage = player.SPEAR_STANDING_DAMAGE
	charge_damage = player.mounted_spear_damage(1.0)
	var attack_frames: SpriteFrames = player.mounted_frames
	contact_time = 0.0
	for index in player.SPEAR_CONTACT_FIRST:
		contact_time += attack_frames.get_frame_duration(&"attack", index) / attack_frames.get_animation_speed(&"attack")
	viewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), 239)
	viewport.transparent_bg = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	var image := TextureRect.new()
	image.texture = viewport.get_texture()
	image.size = Vector2(viewport.size)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)

	for path in ["Background", "Main Layer", "Decoration"]:
		_copy_tiles(level.get_node(path))
	for path in ["Main Layer/DesertBackground", "DesertBackground"]:
		var source := level.get_node(path) as Node2D
		var backdrop := source.duplicate(0) as Node2D
		backdrop.transform = source.global_transform
		viewport.add_child(backdrop)
	for path in ["ShallowWater", "LongWater", "FarWater"]:
		var pool := level.get_node(path)
		_copy_water(pool.surface)
	var shallow_water := level.get_node("ShallowWater")
	shore = shallow_water.to_global(Vector2(shallow_water.pool_size.x, 0))
	camera = Camera2D.new()
	camera.zoom = Vector2.ONE * ZOOM
	viewport.add_child(camera)
	camera.make_current()

	rider = _sprite(player.mounted_frames, player.sprite)
	rider.material = player.sprite.material.duplicate()
	var spear := SPEAR_ART.new()
	rider.add_child(spear)
	spear.bind(rider, player.mounted_frames)
	horse = _sprite(ART.strip("res://assets/pabuji/updated/horse", [["idle", "Idle", 6, true]]), player.sprite)
	foot = _sprite(player.foot_frames, player.sprite)
	opponent = _bandit(level.bandits, false)
	fleeing_bandit = _bandit(level.bandits, true)

	controls = _label(Vector2(12, 8))
	caption = _label(Vector2(12, 244))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	damage_number = _label(Vector2.ZERO)
	damage_number.size.x = 54
	damage_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	damage_number.add_theme_font_size_override("font_size", 26)
	action_prompt = PROMPT.new()
	action_prompt.scale = Vector2.ONE * 0.8
	add_child(action_prompt)

func _copy_tiles(source: TileMapLayer) -> void:
	var layer := TileMapLayer.new()
	layer.name = source.name
	layer.tile_set = source.tile_set
	layer.tile_map_data = source.tile_map_data
	layer.transform = source.global_transform
	layer.modulate = source.modulate
	layer.z_index = source.z_index
	layer.collision_enabled = false
	layer.navigation_enabled = false
	viewport.add_child(layer)

func _copy_water(source: ColorRect) -> void:
	var surface := ColorRect.new()
	var transform := source.get_global_transform()
	surface.position = source.global_position
	surface.rotation = transform.get_rotation()
	surface.scale = transform.get_scale()
	surface.size = source.size
	surface.color = source.color
	surface.z_index = source.z_index
	surface.material = source.material.duplicate()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.material.set_shader_parameter("disturbance_age", 8.0)
	viewport.add_child(surface)
	pool_materials.append(surface.material)

func _sprite(frames: SpriteFrames, source: AnimatedSprite2D = null) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = frames
	if source != null:
		actor.centered = source.centered
		actor.offset = source.offset
		actor.scale = source.global_scale.abs()
	actor.z_index = 8
	viewport.add_child(actor)
	return actor

func _bandit(bandits: Array[CharacterBody2D], mounted: bool) -> AnimatedSprite2D:
	for bandit in bandits:
		if bandit.mounted == mounted:
			return _sprite(bandit.sprite.sprite_frames, bandit.sprite)
	# The lessons remain available in authored versions with fewer enemies.
	var frames := ART.mounted("res://assets/Pabuji-Mounted-Animations/Bandits/Short-Hair/Deep-Brown") if mounted else ART.foot_bandit()
	return _sprite(frames)

func _label(at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.size = Vector2(size.x - 24, 40)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", Color("f8dfae"))
	label.add_theme_color_override("font_outline_color", Color("332635"))
	label.add_theme_constant_override("outline_size", 5)
	add_child(label)
	return label

func show_lesson(index: int, reduced: bool) -> void:
	page = index
	reduced_motion = reduced
	elapsed = [1.75, 4.42, 2.65][page] if reduced else 0.0
	for material in pool_materials:
		material.set_shader_parameter("motion", 0.0 if reduced else 1.0)
	_pose()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or reduced_motion:
		return
	elapsed = fposmod(elapsed + delta, [6.6, 6.0, 4.0][page])
	_pose()

func _pose() -> void:
	rider.show()
	horse.hide()
	foot.hide()
	opponent.hide()
	fleeing_bandit.hide()
	damage_number.hide()
	var focus := CHASE_FLOOR if page == 0 else (COMBAT_FLOOR if page == 1 else shore + Vector2(-13, 0))
	camera.position = focus - Vector2(0, 48)
	camera.force_update_scroll()
	match page:
		0: _pose_chase()
		1: _pose_thrust()
		2: _pose_bank()

func _pose_chase() -> void:
	var start := CHASE_FLOOR - Vector2(89, 0)
	var mounted_run := elapsed < 2.6
	var bandit_distance := 68 + 119 * smoothstep(0.25, 2.5, elapsed) if mounted_run else 68 + 190 * smoothstep(3.18, 5.5, elapsed)
	_pose_actor(fleeing_bandit, start + Vector2(bandit_distance, 0), &"run", elapsed, true)
	fleeing_bandit.show()
	if mounted_run:
		var distance := 143 * smoothstep(0.14, 2.4, elapsed)
		_pose_actor(rider, start + Vector2(distance, 0), &"run", elapsed, true)
		controls.text = "D / → · Gallop"
		caption.text = "Stay mounted to keep up"
		action_prompt.set_available(false)
		return

	var time := elapsed - 2.6
	controls.text = "E · Dismount" if time < 0.65 else "D / → · Run"
	caption.text = "On foot, the bandit gets away"
	if time >= 3.25:
		var mount_time := time - 3.25
		_pose_actor(rider, start, &"mount" if mount_time < 0.65 else &"idle", mount_time, true)
	elif time >= 0.65:
		rider.hide()
		_pose_actor(horse, start, &"idle", time, true)
		var distance := 61 * (smoothstep(0.65, 1.92, time) - smoothstep(2.18, 3.0, time))
		var walking := time < 3.0
		_pose_actor(foot, start + Vector2(distance, 0), &"run" if walking else &"idle", time, false, time >= 2.18)
		horse.show()
		foot.show()
	else:
		_pose_actor(rider, start, &"dismount", time, true)
	_show_prompt("Mount" if time >= 3.0 and time < 3.25 else "", start)

func _pose_thrust() -> void:
	var charging := elapsed >= 3.0
	var time := fposmod(elapsed, 3.0)
	var strike_time := 1.0 if charging else 0.65
	var hit_age := time - strike_time - contact_time
	var enemy_feet := COMBAT_FLOOR + Vector2(36, 0)
	var shove := 16 * smoothstep(0.0, 0.26, hit_age)
	_pose_actor(opponent, enemy_feet + Vector2(shove, 0), &"idle", time, false, true)
	opponent.modulate = Color("ffbf98") if hit_age >= 0.0 and hit_age < 0.16 else Color.WHITE
	opponent.show()

	var approach := smoothstep(0.0, strike_time + contact_time, time)
	var rider_x := lerpf(-86.0, -17.0, approach) if charging else -17.0
	var in_swing := time >= strike_time and time < strike_time + 0.68
	var attack_clip := &"attack" if charging else &"attack_idle"
	var travel_clip := &"run" if charging and time < strike_time else &"idle"
	_pose_actor(rider, COMBAT_FLOOR + Vector2(rider_x, 0), attack_clip if in_swing else travel_clip,
			time - strike_time if in_swing else time, true)
	controls.text = "D / → · Gallop" if charging and time < strike_time else "Left click · Thrust"
	caption.text = "%d standing  /  %d at a gallop" % [standing_damage, charge_damage] if reduced_motion else ("Galloping charge" if charging else "Standing thrust")
	if hit_age >= 0.0 and hit_age < 0.92:
		damage_number.text = "−%d" % (charge_damage if charging else standing_damage)
		damage_number.position = viewport.canvas_transform * (enemy_feet + Vector2(shove, -58 - hit_age * 14)) - Vector2(27, 20)
		damage_number.show()
	action_prompt.set_available(false)

func _pose_bank() -> void:
	var safe_feet := shore + Vector2(BANK_CLEARANCE, 0)
	var approach := 1.0 - pow(1.0 - clampf(elapsed / 1.75, 0.0, 1.0), 2)
	var feet := safe_feet + Vector2(77 * (1.0 - approach), 0)
	var clip := &"run" if elapsed < 1.12 else (&"stop" if elapsed < 1.75 else &"raise")
	var clip_start := 0.0 if clip == &"run" else (1.12 if clip == &"stop" else 1.75)
	_pose_actor(rider, feet, clip, elapsed - clip_start, true, true)
	controls.text = "A / ← · Ride" if elapsed < 1.75 else ""
	caption.text = "Horse stops at the bank" if elapsed >= 1.75 else "Approaching quicksand"
	_show_prompt("Dismount" if elapsed >= 1.85 else "", feet)

func _show_prompt(action: String, feet: Vector2) -> void:
	if not action.is_empty():
		var panel_at := viewport.canvas_transform * feet
		action_prompt.position = Vector2(clampf(panel_at.x - 76, 8, size.x - 150), clampf(panel_at.y - 151, 8, 150))
		action_prompt.set_caption(action)
	action_prompt.set_available(not action.is_empty())

func _pose_actor(actor: AnimatedSprite2D, feet: Vector2, clip: StringName, time: float, mounted: bool, face_left: bool = false) -> void:
	actor.flip_h = face_left
	actor.animation = clip
	var frames := actor.sprite_frames
	var count := frames.get_frame_count(clip)
	var frame_time := maxf(time, 0.0) * frames.get_animation_speed(clip)
	if frames.get_animation_loop(clip):
		var total := 0.0
		for index in count:
			total += frames.get_frame_duration(clip, index)
		frame_time = fposmod(frame_time, total)
	var index := 0
	while index < count - 1 and frame_time >= frames.get_frame_duration(clip, index):
		frame_time -= frames.get_frame_duration(clip, index)
		index += 1
	actor.frame = index
	var offset := GROUND.MOUNTED_GROUND_OFFSET if mounted else -23.0
	if mounted and actor.frame == 2 and clip in [&"run", &"attack"]:
		offset += 2.0
	actor.position = feet + Vector2(0, offset)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("241822"))
