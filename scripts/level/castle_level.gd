extends Node2D
const Prompt = preload("res://scripts/level/book_interaction_prompt.gd")
var player: CharacterBody2D
var guards: Array[CharacterBody2D] = []
var boxes: Array[CharacterBody2D] = []
var levers: Array[Node2D] = []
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
var finished: bool = false
var notice_tween: Tween
var effects_layer := Node2D.new()
var colour_book: Control
var clue_viewer: Control
var clue_button: Button
var modal_open: bool = false
var clue_page_collected: bool = false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color("11131b"))
	process_physics_priority = 100
	# World placement and collision geometry live in the saved scene.
	player = $Marvi
	guards.assign($Guards.get_children())
	boxes.assign($Barrels.get_children())
	levers.assign($Levers.get_children())
	for lever: Node2D in levers:
		used.append(false)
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
	colour_book = preload("res://scripts/level/castle_colour_book.gd").new()
	layer.add_child(colour_book)
	colour_book.closed.connect(_on_book_closed)
	colour_book.clue_requested.connect(open_clue_page)
	colour_book.solved.connect(_unlock_door)
	clue_viewer = preload("res://scripts/level/castle_colour_book.gd").new()
	layer.add_child(clue_viewer)
	clue_viewer.closed.connect(_on_book_closed)
	clue_button = preload("res://scripts/level/page_icon_button.gd").new()
	clue_button.name = "OpenCluePage"
	clue_button.process_mode = Node.PROCESS_MODE_ALWAYS
	clue_button.position = Vector2(1800,26)
	clue_button.size = Vector2(72,80)
	clue_button.pressed.connect(open_clue_page)
	clue_button.hide()
	layer.add_child(clue_button)
	veil = ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("17131b")
	veil.modulate.a = 0
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)

func _physics_process(delta: float) -> void:
	elapsed += delta
	shake = move_toward(shake,0,delta*7)
	var stretch: float = get_viewport().get_stretch_transform().get_scale().x
	var pixel_scale := maxf(1,roundf(3*stretch))
	camera.zoom = Vector2.ONE*pixel_scale/maxf(stretch,0.01)
	camera_position = camera_position.lerp(player.position+Vector2(player.facing*25,-65),1-exp(-delta*6))
	camera.position = (camera_position+Vector2(sin(elapsed*90),cos(elapsed*75))*shake).snapped(Vector2.ONE/pixel_scale)
	if retrying or modal_open or finished:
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
			caption = "Read fallen page"
		for guard: CharacterBody2D in guards:
			if guard.can_takedown(player):
				target = guard
				caption = "Quiet takedown"
	prompt.set_available(target!=null and not retrying and player.action_left<=0)
	if target!=null:
		prompt.set_caption(caption)
		prompt.follow_world(target)

func interact() -> void:
	if retrying or target == null:
		return
	if target == player:
		player.set_hidden(not player.hidden_in_cover)
	elif target == $CluePage:
		clue_page_collected = true
		clue_button.show()
		$CluePage.hide()
		_open_book(true)
	elif target == $CastleDoor:
		_open_book(false)
	elif target in levers:
		var i := levers.find(target)
		used[i] = true
		player.perform_interaction(signf(target.position.x-player.position.x))
		var atlas := target.texture as AtlasTexture
		var tween := create_tween()
		for frame: int in [2,1,0]:
			tween.tween_callback(func(): atlas.region.position.x = frame*32)
			tween.tween_interval(0.09)
		tween.tween_callback(boxes[i].release)
		tween.tween_callback(func(): levers[i].get_node("LeverGlow").hide())
	else:
		player.perform_takedown(target)

func _drop_clue_page() -> void:
	if clue_page_collected:
		return
	$CluePage.global_position = $Guards/DoorWatchman.global_position+Vector2(9,-12)
	$CluePage.show()
	burst($CluePage.global_position,10,Color("ddc58f"))

func _near_door() -> bool:
	return player.is_on_floor() and not player.hidden_in_cover and absf(player.global_position.y-$CastleDoor.global_position.y)<18 and absf(player.global_position.x-$CastleDoor.global_position.x)<38

func _open_book(as_clue: bool) -> void:
	if as_clue:
		open_clue_page()
		return
	if retrying or finished or modal_open or not _near_door():
		return
	modal_open = true
	clue_button.hide()
	prompt.set_available(false)
	colour_book.present(false,clue_page_collected)

func open_clue_page() -> void:
	if not clue_page_collected or retrying or finished or clue_viewer.visible:
		return
	modal_open = true
	clue_button.hide()
	prompt.set_available(false)
	colour_book.set_process_input(false)
	clue_viewer.present(true,true)

func _on_book_closed() -> void:
	colour_book.set_process_input(not clue_viewer.visible)
	modal_open = colour_book.visible or clue_viewer.visible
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

func burst(at: Vector2,count: int,tint: Color) -> void:
	for i: int in range(count):
		particles.append({"pos":at,"vel":Vector2(randf_range(-65,65),randf_range(-80,-15)),"life":randf_range(.3,.7),"color":tint})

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
		effects_layer.draw_rect(Rect2(particle.pos,Vector2.ONE*2),tint)
	# Sparse warm motes, restrained enough to preserve pixel silhouettes.
	for i: int in range(45):
		var at := Vector2(fposmod(i*79.3+sin(elapsed*.15+i)*12,840),-fposmod(i*37.7+elapsed*(2+i%3),850))
		effects_layer.draw_rect(Rect2(at,Vector2.ONE),Color(.85,.68,.4,.08+.1*absf(sin(elapsed+i))))
