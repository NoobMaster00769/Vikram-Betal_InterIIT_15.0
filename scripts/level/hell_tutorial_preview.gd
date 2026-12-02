extends Control

const PROMPT = preload("res://scripts/level/book_interaction_prompt.gd")
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const SCENERY := ["Tree Behind", "Wall", "Background", "Main Layer", "Decoration"]
const VIEWS := [Vector2(121, 22), Vector2(345, -174), Vector2(485, 348)]
const ZOOMS := [1.48, 1.6, 1.62]
var viewport: SubViewport
var liquid_materials: Array[ShaderMaterial] = []
var ferry_origin: Vector2
var ferry_deck_offset: Vector2
var guardian_feet: Vector2
var hero_feet: Vector2
var hero: AnimatedSprite2D
var guardian: AnimatedSprite2D
var ferry: AnimatedSprite2D
var action_prompt: Control
var controls: Label
var caption: Label
var page := 0
var elapsed := 0.0
var reduced := false

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func configure(level: Node2D) -> void:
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

	for path in SCENERY:
		var source := level.get_node_or_null(path) as TileMapLayer
		if source == null:
			continue
		_copy_tiles(source)
		for layer in source.get_children():
			if layer is TileMapLayer:
				_copy_tiles(layer)
	for pool in level.get_node("LavaPools").get_children():
		for layer: ColorRect in [pool.get_node("Glow"), pool.get_node("Lava")]:
			var art := ColorRect.new()
			art.position = layer.global_position
			art.scale = layer.get_global_transform().get_scale()
			art.size = layer.size
			art.color = layer.color
			art.material = layer.material.duplicate()
			art.z_index = 3 if pool.muddy_water else 0
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			viewport.add_child(art)
			if layer.name == "Lava":
				liquid_materials.append(art.material)

	ferry = _copy_actor(level.boat)
	ferry_origin = level.boat.global_position
	ferry_deck_offset = level.boat_deck.global_position - ferry_origin
	var guardian_source: AnimatedSprite2D = level.guardians[0].sprite
	guardian = _copy_actor(guardian_source)
	guardian_feet = level.guardians[0].global_position
	guardian.position = guardian_source.global_position
	guardian.scale = Vector2(-absf(guardian_source.global_scale.x), absf(guardian_source.global_scale.y))
	hero = _copy_actor(level.player.sprite)
	hero.scale = level.player.sprite.global_scale.abs()
	hero.z_index = 2
	controls = _label(Vector2(12, 8))
	caption = _label(Vector2(12, 244))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action_prompt = PROMPT.new()
	action_prompt.scale = Vector2.ONE * 0.8
	add_child(action_prompt)

func _copy_tiles(source: TileMapLayer) -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = source.tile_set
	layer.tile_map_data = source.tile_map_data
	layer.transform = source.global_transform
	layer.modulate = source.modulate
	layer.z_index = source.z_index
	layer.collision_enabled = false
	layer.navigation_enabled = false
	viewport.add_child(layer)

func _copy_actor(source: AnimatedSprite2D) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = source.sprite_frames
	actor.centered = source.centered
	actor.offset = source.offset
	actor.scale = source.global_scale.abs()
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actor.z_index = 2
	viewport.add_child(actor)
	return actor

func _label(at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.size = Vector2(size.x - 24, 40)
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", Color("f8dfae"))
	add_child(label)
	return label

func show_lesson(index: int, reduced_motion: bool) -> void:
	page = index
	reduced = reduced_motion
	elapsed = [1.72, 2.6, 1.2][index] if reduced else 0.0
	_pose()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or reduced:
		return
	elapsed = fposmod(elapsed + delta, 5.6)
	_pose()

func _pose() -> void:
	guardian.visible = page == 1
	ferry.visible = page == 2
	var zoom: float = ZOOMS[page]
	viewport.canvas_transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, -VIEWS[page] * zoom)
	for material in liquid_materials:
		material.set_shader_parameter("elapsed", elapsed)
	controls.text = ""
	var action := ""
	var clip := &"Idle"
	var clip_time := elapsed
	match page:
		0:
			var approach := smoothstep(0.2, 1.25, elapsed)
			var leap := clampf((elapsed - 1.25) / 0.95, 0.0, 1.0)
			var finish := smoothstep(2.2, 3.65, elapsed)
			hero_feet = Vector2(169 + 48 * approach + 53 * leap + 46 * finish,
				lerpf(80.0, 96.0, leap) - sin(leap * PI) * 48.0)
			clip = &"Run" if elapsed < 3.65 else &"Idle"
			if leap > 0 and leap < 1:
				clip = &"Jump" if leap < 0.5 else &"Fall"
				clip_time = elapsed - (1.25 if leap < 0.5 else 1.725)
			controls.text = "A / D · Move    Space · Jump"
			caption.text = "Jump between solid ledges"
		1:
			var approach := smoothstep(0.25, 1.3, elapsed)
			var recoil := smoothstep(1.5, 1.85, elapsed)
			hero_feet = guardian_feet + Vector2(-112 + approach * 63 - recoil * 28, 0)
			_frame(guardian, &"attack" if elapsed >= 1.25 and elapsed < 1.85 else &"idle", maxf(elapsed - 1.25, 0))
			clip = &"Run" if elapsed < 1.3 else (&"Block" if elapsed < 1.85 else &"Idle")
			if elapsed >= 1.85:
				action = "Speak to guardian"
			caption.text = "Clear the guardian’s trial" if elapsed >= 1.85 else "The guardian blocks the way"
		2:
			var boarding := smoothstep(1.55, 2.25, elapsed)
			var sail := smoothstep(2.25, 5.6, elapsed)
			ferry.position = ferry_origin - Vector2(sail * 110, 0)
			_frame(ferry, &"row_left" if elapsed >= 2.25 else &"idle", elapsed)
			var bank := Vector2(lerpf(730.0, 704.0, smoothstep(0.15, 1.55, elapsed)), 464)
			hero_feet = bank.lerp(ferry.position + ferry_deck_offset, boarding) - Vector2(0, sin(boarding * PI) * 23.0)
			if elapsed >= 0.65 and elapsed < 1.55:
				action = "Board boat"
			clip = &"Run" if boarding == 0 else (&"Jump" if boarding < 1 else &"Idle")
			clip_time = elapsed - 1.55 if clip == &"Jump" else elapsed
			caption.text = "All three trials cleared"
	hero.flip_h = page == 2
	_frame(hero, clip, clip_time)
	# The game's 128px frames are top-aligned. Place their soles on the authored surface.
	var frame_height := hero.sprite_frames.get_frame_texture(hero.animation, hero.frame).get_height()
	hero.position = hero_feet - Vector2(0, frame_height * absf(hero.scale.y))
	var prompt_at := viewport.canvas_transform * hero_feet
	action_prompt.position = Vector2(clampf(prompt_at.x - 84, 8, 220), clampf(prompt_at.y - 96, 8, 150))
	if not action.is_empty():
		action_prompt.set_caption(action)
	action_prompt.set_available(not action.is_empty())

func _frame(actor: AnimatedSprite2D, clip: StringName, time: float) -> void:
	if not actor.sprite_frames.has_animation(clip):
		return
	actor.animation = clip
	var count := actor.sprite_frames.get_frame_count(clip)
	var index := int(time * actor.sprite_frames.get_animation_speed(clip))
	actor.frame = index % count if actor.sprite_frames.get_animation_loop(clip) else mini(index, count - 1)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("241822"))
