extends Node2D
const Prompt = preload("res://scripts/level/book_interaction_prompt.gd")
const Keys = preload("res://scripts/level/castle_elemental_keys.gd")
const LOWER_FLOOR_LOOKOUT := Rect2(285,-438,495,75)
const LOOKOUT_VIEW_HEIGHT := 440.0
const AURA_PERIOD := 2.4
var player: CharacterBody2D
var guards: Array[CharacterBody2D] = []
var boxes: Array[CharacterBody2D] = []
var levers: Array[Node2D] = []
var trap_auras: Array[Sprite2D] = []
var wells: Array[Rect2] = []
var cover_names: Array[String] = []
var camera := Camera2D.new()
var prompt: Control
var status: Label
var veil: ColorRect
var retrying: bool = false
var shake: float = 0
var elapsed: float = 0
var particles: Array[Dictionary] = []
var target: Node2D
var cover_index: int = -1
var used: Array[bool] = []
var sound := AudioStreamPlayer.new()
var camera_position: Vector2
var lookout_blend := 0.0
var finished: bool = false
var notice_tween: Tween
var effects_layer := Node2D.new()
var key_book: Control
var clue_viewer: Control
var clue_button: Button
var clue_hint: Label
var modal_open: bool = false
var clue_page_collected: bool = false
var clue_in_flight: bool = false
var clue_seen: bool = false
var elemental_keys: Array[int] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color("11131b"))
	process_physics_priority = 100
	# World placement and collision geometry live in the saved scene.
	player = $Marvi
	guards.assign($Guards.get_children())
	boxes.assign($Barrels.get_children())
	levers.assign($Levers.get_children())
	for i in range(levers.size()):
		used.append(false)
		trap_auras.append(levers[i].get_node("LeverGlow"))
		trap_auras.append(boxes[i].get_node("BarrelGlow"))
	player.retry_requested.connect(caught)
	player.impact.connect(func(strength: float): shake = maxf(shake,strength*0.3))
	$Hide.z_index = 6
	$Hide.collision_enabled = false
	_find_cover()
	add_child(camera)
	camera.zoom = Vector2.ONE*3
	camera.limit_left = 0
	camera.limit_right = 864
	camera.limit_top = -864
	camera.limit_bottom = 16
	camera_position = player.position+Vector2(-25,-70)
	camera.position = camera_position
	camera.make_current()
	add_child(sound)
	effects_layer.name = "CastleParticles"
	effects_layer.z_index = 8
	add_child(effects_layer)
	effects_layer.draw.connect(_draw_effects)
	_ui()
	$Guards/DoorWatchman.knocked_down.connect(_drop_clue_page)

func _find_cover() -> void:
	# Group only connected pieces of the authored Hide layer. No new props.
	var layer: TileMapLayer = $Hide
	var remaining: Dictionary = {}
	for cell: Vector2i in layer.get_used_cells():
		remaining[cell] = true
	while not remaining.is_empty():
		var first: Vector2i = remaining.keys()[0]
		var pending: Array[Vector2i] = [first]
		var bounds := Rect2i(first,Vector2i.ONE)
		remaining.erase(first)
		while not pending.is_empty():
			var cell: Vector2i = pending.pop_back()
			bounds = bounds.merge(Rect2i(cell,Vector2i.ONE))
			for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var adjacent := cell+step
				if remaining.has(adjacent):
					remaining.erase(adjacent)
					pending.append(adjacent)
		var source_id := layer.get_cell_source_id(first)
		var atlas := layer.get_cell_atlas_coords(first)
		if source_id == 0 and atlas.y >= 61:
			wells.append(Rect2(Vector2(bounds.position)*16,Vector2(bounds.size)*16))
			cover_names.append("well")
		elif source_id == 2 and ((atlas.x >= 20 and atlas.x <= 27) or (atlas.x >= 42 and atlas.x <= 45)):
			wells.append(Rect2(Vector2(bounds.position)*16,Vector2(bounds.size)*16))
			cover_names.append("bundles")

func _ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var grade := ColorRect.new()
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/castle_grade.gdshader")
	grade.material = material
	layer.add_child(grade)
	prompt = Prompt.new()
	layer.add_child(prompt)
	status = Label.new()
	status.position = Vector2(46,38)
	status.add_theme_font_override("font",preload("res://assets/menu/fonts/PixelifySans.ttf"))
	status.add_theme_font_size_override("font_size",26)
	status.add_theme_color_override("font_color",Color("e0c99f"))
	status.add_theme_color_override("font_shadow_color",Color("17131b"))
	status.add_theme_constant_override("shadow_offset_x",2)
	status.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(status)
	key_book = preload("res://scripts/level/castle_key_book.gd").new()
	layer.add_child(key_book)
	key_book.closed.connect(_on_book_closed)
	key_book.clue_requested.connect(open_clue_page)
	key_book.solved.connect(_unlock_door)
	clue_viewer = preload("res://scripts/level/castle_key_book.gd").new()
	layer.add_child(clue_viewer)
	clue_viewer.closed.connect(_on_book_closed)
	clue_button = preload("res://scripts/level/page_icon_button.gd").new()
	clue_button.name = "OpenCluePage"
	clue_button.pressed.connect(open_clue_page)
	clue_button.hide()
	layer.add_child(clue_button)
	clue_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	clue_button.offset_left = -120
	clue_button.offset_top = 26
	clue_button.offset_right = -48
	clue_button.offset_bottom = 106
	clue_button.pivot_offset = clue_button.size*0.5
	clue_hint = Label.new()
	clue_hint.name = "PasskeyShortcutHint"
	clue_hint.text = "Press Tab to open"
	clue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clue_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clue_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clue_hint.add_theme_font_override("font",preload("res://assets/menu/fonts/PixelifySans.ttf"))
	clue_hint.add_theme_font_size_override("font_size",24)
	clue_hint.add_theme_color_override("font_color",Color("f2dfb8"))
	clue_hint.add_theme_color_override("font_outline_color",Color("17131b"))
	clue_hint.add_theme_constant_override("outline_size",5)
	clue_hint.hide()
	layer.add_child(clue_hint)
	clue_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	clue_hint.offset_left = -370
	clue_hint.offset_top = 43
	clue_hint.offset_right = -108
	clue_hint.offset_bottom = 89
	clue_button.visibility_changed.connect(func(): clue_hint.visible = clue_button.visible)
	veil = ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("17131b")
	veil.modulate.a = 0
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)

func _physics_process(delta: float) -> void:
	elapsed += delta
	shake = move_toward(shake,0,delta*7)
	var aura_alpha := lerpf(0.10,1.0,0.5-0.5*cos(elapsed*TAU/AURA_PERIOD))
	for aura in trap_auras:
		aura.modulate.a = aura_alpha
	var stretch: float = get_viewport().get_stretch_transform().get_scale().x
	var pixel_scale := maxf(1,roundf(3*stretch))
	var normal_zoom := pixel_scale/maxf(stretch,0.01)
	var lookout_zoom := minf(normal_zoom,get_viewport_rect().size.y/LOOKOUT_VIEW_HEIGHT)
	var lookout_target := 1.0 if LOWER_FLOOR_LOOKOUT.has_point(player.position) else 0.0
	lookout_blend = move_toward(lookout_blend,lookout_target,delta*2.2)
	var camera_mix := smoothstep(0.0,1.0,lookout_blend)
	camera.zoom = Vector2.ONE*lerpf(normal_zoom,lookout_zoom,camera_mix)
	var follow_offset := Vector2(player.facing*25,lerpf(-65,6,camera_mix))
	camera_position = camera_position.lerp(player.position+follow_offset,1-exp(-delta*6))
	camera.position = (camera_position+Vector2(sin(elapsed*90),cos(elapsed*75))*shake).snapped(Vector2.ONE/pixel_scale)
	if retrying or modal_open or finished or clue_in_flight:
		return
	if clue_page_collected and not clue_seen and is_zero_approx(veil.modulate.a):
		open_clue_page()
		return
	_choose_interaction()
	if Input.is_action_just_pressed("vikram_interact") and player.action_left<=0:
		interact()

func _choose_interaction() -> void:
	target = null
	cover_index = -1
	var caption := ""
	if player.hidden_in_cover:
		caption = "Leave cover"
		target = player
	else:
		for i: int in range(wells.size()):
			var feet := Vector2(wells[i].get_center().x,wells[i].end.y-2)
			if absf(player.position.x-feet.x)<wells[i].size.x*0.5-5 and absf(player.position.y-feet.y)<24 and player.is_on_floor():
				cover_index = i
				target = player
				caption = "Hide behind "+cover_names[i]
		for i: int in range(levers.size()):
			if not used[i] and player.position.distance_to(levers[i].position+Vector2(0,12))<38 and player.is_on_floor():
				target = levers[i]
				caption = "Release hanging barrel"
		if _near_door():
			target = $CastleDoor
			caption = "Unlock door"
		if $CluePage.visible and player.global_position.distance_to($CluePage.global_position+Vector2(0,12))<30:
			target = $CluePage
			caption = "Collect keys and page"
		for guard: CharacterBody2D in guards:
			if guard.can_takedown(player):
				target = guard
				caption = "Quiet takedown"
	prompt.set_available(target!=null and not retrying and player.action_left<=0)
	if target!=null:
		prompt.set_caption(caption)
		prompt.follow_world(target)

func interact() -> void:
	if retrying or modal_open or finished or clue_in_flight or target == null:
		return
	if target == player:
		player.set_hidden(not player.hidden_in_cover)
	elif target == $CluePage:
		_collect_clue_page()
	elif target == $CastleDoor:
		_open_lock()
	elif target in levers:
		var i := levers.find(target)
		used[i] = true
		levers[i].get_node("LeverGlow").hide()
		boxes[i].get_node("BarrelGlow").hide()
		player.perform_interaction(signf(target.position.x-player.position.x))
		var atlas := target.texture as AtlasTexture
		var tween := create_tween()
		for frame: int in [2,1,0]:
			tween.tween_callback(func(): atlas.region.position.x = frame*32)
			tween.tween_interval(0.09)
		tween.tween_callback(boxes[i].release)
	else:
		player.perform_takedown(target)

func _drop_clue_page() -> void:
	if clue_page_collected or clue_in_flight:
		return
	$CluePage.global_position = $Guards/DoorWatchman.global_position+Vector2(9,-12)
	$CluePage.show()
	burst($CluePage.global_position,10,Color("ddc58f"))

func _collect_clue_page() -> void:
	if not $CluePage.visible:
		return
	clue_in_flight = true
	prompt.set_available(false)
	var paper: Sprite2D = $CluePage.paper
	var proxy := Sprite2D.new()
	proxy.name = "FlyingCluePage"
	proxy.texture = paper.texture
	proxy.z_index = 1
	clue_button.get_parent().add_child(proxy)
	proxy.transform = proxy.get_canvas_transform().affine_inverse() * paper.get_global_transform_with_canvas()
	var start := proxy.position
	$CluePage.hide()

	var flight := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	flight.tween_method(func(progress: float):
		var destination := clue_button.get_global_transform() * (clue_button.size*0.5)
		proxy.position = start.lerp(destination,progress)
	,0.0,1.0,0.65)
	flight.tween_property(proxy,"scale",Vector2.ONE*0.72,0.65)
	flight.chain().tween_callback(func():
		proxy.queue_free()
		clue_page_collected = true
		elemental_keys.assign(Keys.Element.values())
		clue_button.show()
		clue_button.scale = Vector2.ONE*1.2
		clue_button.modulate = Color(1.35,1.24,1.08)
	)
	flight.chain().tween_property(clue_button,"scale",Vector2.ONE,0.2)
	flight.parallel().tween_property(clue_button,"modulate",Color.WHITE,0.2)
	flight.chain().tween_callback(func(): clue_in_flight = false)

func _near_door() -> bool:
	return player.is_on_floor() and not player.hidden_in_cover and absf(player.global_position.y-$CastleDoor.global_position.y)<18 and absf(player.global_position.x-$CastleDoor.global_position.x)<38

func _open_lock() -> void:
	if retrying or finished or modal_open or clue_in_flight or not _near_door():
		return
	modal_open = true
	clue_button.hide()
	prompt.set_available(false)
	key_book.present(false,clue_page_collected,elemental_keys)

func open_clue_page() -> void:
	if not clue_page_collected or clue_in_flight or retrying or finished or clue_viewer.visible or not is_zero_approx(veil.modulate.a):
		return
	modal_open = true
	clue_button.hide()
	prompt.set_available(false)
	key_book.set_process_input(false)
	var first_view := not clue_seen
	clue_seen = true
	clue_viewer.present(true,true,elemental_keys,first_view)

func _on_book_closed() -> void:
	key_book.set_process_input(not clue_viewer.visible)
	modal_open = key_book.visible or clue_viewer.visible
	clue_button.visible = clue_page_collected and not modal_open and not finished

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_TAB and clue_page_collected:
		open_clue_page()
		get_viewport().set_input_as_handled()

func _unlock_door() -> void:
	if finished or not _near_door():
		return
	finished = true
	retrying = true
	player.action_left = 10
	prompt.set_available(false)
	play_cue("land",-24)
	var tween := create_tween()
	tween.tween_property(veil,"modulate:a",1.0,0.6)
	tween.tween_callback(_return_to_jungle)

func _return_to_jungle() -> void:
	var journey: Node = get_tree().root.get_node_or_null("MarviJourney")
	if journey == null:
		journey = preload("res://scripts/level/marvi_journey.gd").new()
		journey.name = "MarviJourney"
		get_tree().root.add_child(journey)
	journey.return_from_castle(self)

func caught() -> void:
	if retrying or modal_open or finished:
		return
	retrying = true
	player.control_enabled = false
	player.play_caught()
	prompt.set_available(false)
	_notice("SPOTTED  /  Back into the shadows",2)
	play_cue("land",-20)
	var tween := create_tween()
	tween.tween_interval(8.0/12.0+0.15)
	tween.tween_property(veil,"modulate:a",1.0,0.28)
	tween.tween_callback(_reset)
	tween.tween_property(veil,"modulate:a",0.0,0.35)

func _reset() -> void:
	player.position = player.spawn_point
	player.velocity = Vector2.ZERO
	player.set_hidden(false)
	player.action_left = 0
	player.caught_animation = false
	player.takedown_target = null
	player.takedown_contact = false
	player.jump_buffer = 0
	player.coyote = 0
	finished = false
	$CluePage.hide()
	for guard: CharacterBody2D in guards:
		guard.reset_guard()
	for i: int in range(boxes.size()):
		boxes[i].reset_box()
		used[i] = false
		(levers[i].texture as AtlasTexture).region.position.x = 96
		levers[i].get_node("LeverGlow").show()
	retrying = false
	lookout_blend = 0.0
	camera_position = player.position+Vector2(-25,-65)

func _notice(text_value: String,duration: float) -> void:
	if notice_tween != null:
		notice_tween.kill()
	status.text = text_value
	status.modulate.a = 1
	notice_tween = create_tween()
	notice_tween.tween_interval(duration)
	notice_tween.tween_property(status,"modulate:a",0.0,0.6)

func play_cue(cue: String,volume: float) -> void:
	sound.stream = load("res://assets/vikram/%s.wav" % cue)
	sound.volume_db = volume
	sound.play()

func burst(at: Vector2,count: int,tint: Color,particle_size: Vector2 = Vector2(2,2)) -> void:
	for i: int in range(count):
		particles.append({"pos":at,"vel":Vector2(randf_range(-65,65),randf_range(-80,-15)),"life":randf_range(.3,.7),"color":tint,"size":particle_size})

func _process(delta: float) -> void:
	for i: int in range(particles.size()-1,-1,-1):
		particles[i].life -= delta
		particles[i].pos += particles[i].vel*delta
		particles[i].vel.y += 130*delta
		if particles[i].life<=0:
			particles.remove_at(i)
	effects_layer.queue_redraw()
	var stretch: float = get_viewport().get_stretch_transform().get_scale().x
	player.snap_visual_to_pixels(maxf(1,roundf(3*stretch)))

func _draw_effects() -> void:
	for particle: Dictionary in particles:
		var tint: Color = particle.color
		tint.a = minf(1,particle.life*2)
		effects_layer.draw_rect(Rect2(particle.pos,particle.size),tint)
	# Sparse warm motes, restrained enough to preserve pixel silhouettes.
	for i: int in range(45):
		var at := Vector2(fposmod(i*79.3+sin(elapsed*.15+i)*12,840),-fposmod(i*37.7+elapsed*(2+i%3),850))
		effects_layer.draw_rect(Rect2(at,Vector2.ONE),Color(.85,.68,.4,.08+.1*absf(sin(elapsed+i))))
