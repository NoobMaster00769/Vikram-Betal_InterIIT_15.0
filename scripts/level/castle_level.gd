extends Node2D
const LEVER_SOUND := preload("res://assets/audio/castle/lever.wav")
const BARREL_SMASH_SOUND := preload("res://assets/audio/castle/barrel_smash.wav")
const GUARD_KNOCKDOWN_SOUND := preload("res://assets/audio/castle/guard_knockdown.wav")
const Prompt = preload("res://scripts/level/book_interaction_prompt.gd")
const TUTORIAL = preload("res://scripts/level/castle_tutorial_book.gd")
const BOOK_HUD = preload("res://scripts/level/tutorial_book_hud.gd")
const ICON_BUTTON = preload("res://scripts/level/page_icon_button.gd")
const Keys = preload("res://scripts/level/castle_elemental_keys.gd")
const LOWER_FLOOR_LOOKOUT := Rect2(285,-438,495,75)
const MARKED_DROP_APPROACH := Rect2(224, -320, 116, 80)
const MARKED_DROP_LANDING_Y := -112.0
const LANDING_FRAME_MARGIN := 26.0
const LOOKOUT_VIEW_HEIGHT := 440.0
const UPPER_CAMERA_BOTTOM := 16
const LOWER_CAMERA_BOTTOM := 112
const LOWER_FLOOR_CAMERA_Y := -35.0
const AURA_PERIOD := 2.4
const CLUE_DROP_DURATION := 0.4
const CLUE_PICKUP_RELEASE_TIME := 0.35
var player: CharacterBody2D
var guards: Array[CharacterBody2D] = []
var boxes: Array[CharacterBody2D] = []
var levers: Array[Node2D] = []
var trap_auras: Array[Sprite2D] = []
var wells: Array[Rect2] = []
var cover_names: Array[String] = []
var cover_cells: Array[Array] = []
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
var lever_push: Tween
var sound := AudioStreamPlayer.new()
var background_music := preload("res://scripts/level/castle_background_music.gd").new()
var camera_position: Vector2
var lookout_blend := 0.0
var drop_pan_blend := 0.0
var on_lower_floor := false
var lower_floor_blend := 0.0
var finished: bool = false
var notice_tween: Tween
var effects_layer := Node2D.new()
var key_book: Control
var clue_viewer: Control
var clue_button: Button
var tutorial: Control
var tutorial_button: Button
var tutorial_collected := false
var modal_open: bool = false
var clue_page_collected: bool = false
var clue_in_flight: bool = false
var clue_seen: bool = false
var clue_pickup_ready := false
var clue_drop_left := 0.0
var clue_release_left := CLUE_PICKUP_RELEASE_TIME
var clue_drop_tween: Tween
var elemental_keys: Array[int] = []
var inventory_revision := 0
var lock_sequence: Array[int] = []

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
	player.retry_requested.connect(_scripted_retry)
	player.impact.connect(func(strength: float): shake = maxf(shake,strength*0.3))
	$Hide.z_index = 6
	$Hide.collision_enabled = false
	_find_cover()
	lock_sequence.assign(Keys.Element.values())
	lock_sequence.shuffle()
	add_child(camera)
	camera.zoom = Vector2.ONE*3
	camera.limit_left = 0
	camera.limit_right = 864
	camera.limit_top = -864
	camera.limit_bottom = UPPER_CAMERA_BOTTOM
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
	open_tutorial()
	add_child(background_music)

func _find_cover() -> void:
	# Group only connected pieces of the authored Hide layer. No new props.
	var layer: TileMapLayer = $Hide
	var remaining: Dictionary = {}
	for cell: Vector2i in layer.get_used_cells():
		remaining[cell] = true
	while not remaining.is_empty():
		var first: Vector2i = remaining.keys()[0]
		var pending: Array[Vector2i] = [first]
		var cells: Array[Vector2i] = []
		var bounds := Rect2i(first,Vector2i.ONE)
		remaining.erase(first)
		while not pending.is_empty():
			var cell: Vector2i = pending.pop_back()
			cells.append(cell)
			bounds = bounds.merge(Rect2i(cell,Vector2i.ONE))
			for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var adjacent := cell+step
				if remaining.has(adjacent):
					remaining.erase(adjacent)
					pending.append(adjacent)
		var source_id := layer.get_cell_source_id(first)
		var atlas := layer.get_cell_atlas_coords(first)
		if source_id == 0 and atlas.y >= 61:
			cover_names.append("well")
		elif source_id == 2 and ((atlas.x >= 20 and atlas.x <= 27) or (atlas.x >= 42 and atlas.x <= 45)):
			cover_names.append("bundles")
		else:
			continue
		wells.append(Rect2(Vector2(bounds.position)*16,Vector2(bounds.size)*16))
		cover_cells.append(cells)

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
	tutorial = TUTORIAL.new()
	layer.add_child(tutorial)
	tutorial.configure_cover($Hide, cover_cells)
	tutorial.preview.configure(player.sprite, $Guards/DoorWatchman.sprite, $Guards/StairPatrol.sprite)
	tutorial.closed.connect(_on_tutorial_closed)

	var slots := BOOK_HUD.make_row(layer, "CastleHUDIcons")
	tutorial_button = BOOK_HUD.make_tome_button("Castle stealth guide", open_tutorial)
	clue_button = ICON_BUTTON.new()
	clue_button.name = "OpenCluePage"
	clue_button.icon_caption = "Read clue page"
	clue_button.pressed.connect(open_clue_page)
	BOOK_HUD.add_slot(slots, clue_button)
	BOOK_HUD.add_key_hint(clue_button, "Tab", "PasskeyShortcutHint")
	BOOK_HUD.add_slot(slots, tutorial_button)
	for item: Control in [prompt, status, clue_button, tutorial_button]:
		item.add_to_group("failure_capture_exclusion")
	veil = ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("17131b")
	veil.modulate.a = 0
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)

func open_tutorial() -> void:
	if modal_open or retrying or finished or clue_in_flight or tutorial_button.flying_to_slot:
		return
	modal_open = true
	_update_hud_icons()
	prompt.set_available(false)
	tutorial.open_book()

func _on_tutorial_closed() -> void:
	BOOK_HUD.fly_tome(self, veil.get_parent(), tutorial_button, func():
		tutorial_collected = true
		_update_hud_icons()
	, func(): pass)
	_on_book_closed()

func _update_hud_icons() -> void:
	tutorial_button.visible = tutorial_collected and not tutorial_button.flying_to_slot and not modal_open and not finished
	clue_button.visible = clue_page_collected and not modal_open and not finished

func _physics_process(delta: float) -> void:
	_update_guard_alert_voice()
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
	var camera_mix := smoothstep(0.0, 1.0, lookout_blend)
	# Keep the lower framing through jumps. Return to regular framing on an upper landing.
	if player.is_on_floor() and not retrying:
		if player.position.y >= -36.0:
			on_lower_floor = true
		elif player.position.y <= -88.0:
			on_lower_floor = false
	lower_floor_blend = move_toward(lower_floor_blend, 1.0 if on_lower_floor else 0.0, delta * 2.2)
	var lower_mix := smoothstep(0.0, 1.0, lower_floor_blend)
	var lower_zoom := maxf(pixel_scale, roundf(4.0 * stretch)) / maxf(stretch, 0.01)
	camera.zoom = Vector2.ONE * lerpf(lerpf(normal_zoom, lookout_zoom, camera_mix), lower_zoom, lower_mix)
	camera.limit_bottom = roundi(lerpf(UPPER_CAMERA_BOTTOM, LOWER_CAMERA_BOTTOM, lower_mix))
	var drop_target := 1.0 if MARKED_DROP_APPROACH.has_point(player.position) else 0.0
	drop_pan_blend = move_toward(drop_pan_blend, drop_target, delta * 2.2)
	var follow_y := lerpf(-65.0, 6.0, camera_mix)
	var half_view_height := get_viewport_rect().size.y / (2.0 * camera.zoom.y)
	var landing_offset := MARKED_DROP_LANDING_Y + LANDING_FRAME_MARGIN - half_view_height - player.position.y
	follow_y = lerpf(follow_y, maxf(follow_y, landing_offset), smoothstep(0.0, 1.0, drop_pan_blend))
	follow_y = lerpf(follow_y, LOWER_FLOOR_CAMERA_Y - player.position.y, lower_mix)
	var follow_offset := Vector2(player.facing * 25, follow_y)
	camera_position = camera_position.lerp(player.position+follow_offset,1-exp(-delta*6))
	camera.position = (camera_position+Vector2(sin(elapsed*90),cos(elapsed*75))*shake).snapped(Vector2.ONE/pixel_scale)
	if retrying or modal_open or finished or clue_in_flight:
		return
	if clue_page_collected and not clue_seen and is_zero_approx(veil.modulate.a):
		open_clue_page()
		return
	_update_clue_pickup(delta)
	_choose_interaction()
	if target in levers:
		prompt.set_caption("Hold to push the lever")
		if prompt.hold_to_activate(delta, target, player.action_left <= 0):
			interact()
	else:
		prompt.hold_to_activate(delta, null, false)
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
			if not used[i] and player.position.distance_to(levers[i].position+Vector2(0,12))<38 and player.is_on_floor() and levers[i].can_push_from(player.global_position.x):
				target = levers[i]
				caption = "Release hanging barrel"
		if _near_door():
			target = $CastleDoor
			caption = "Unlock door"
		if _can_collect_clue_page() and player.global_position.distance_to($CluePage.global_position+Vector2(0,12))<30:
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
		_push_lever(levers.find(target))
	else:
		player.perform_takedown(target)

func _push_lever(index: int) -> void:
	if used[index] or not player.is_on_floor() or player.action_left > 0.0:
		return
	var lever := levers[index]
	if not lever.can_push_from(player.global_position.x):
		return
	var direction := 1.0 if player.global_position.x <= lever.global_position.x else -1.0
	used[index] = true
	lever.get_node("LeverGlow").hide()
	boxes[index].get_node("BarrelGlow").hide()
	lever.face_push(direction)
	# Frame 2 extends Marvi's palms about 18 pixels from her feet.
	var start_x := player.global_position.x
	var stance_x := lever.global_position.x - direction * 26.0
	player.perform_interaction(direction)
	player.action_left = 0.43
	lever_push = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	lever_push.tween_method(_position_for_lever, start_x, stance_x, 2.0 / 15.0)
	lever_push.tween_callback(play_interaction_sound.bind(LEVER_SOUND, -10.0))
	lever_push.tween_method(lever.set_pull_frame, 0.0, float(lever.FINAL_FRAME), 0.27)
	lever_push.tween_callback(boxes[index].release)

func _position_for_lever(x: float) -> void:
	player.move_and_collide(Vector2(x - player.global_position.x, 0.0))

func _drop_clue_page() -> void:
	if clue_page_collected or clue_in_flight or $CluePage.visible:
		return
	clue_pickup_ready = false
	clue_drop_left = CLUE_DROP_DURATION
	clue_release_left = CLUE_PICKUP_RELEASE_TIME
	var landing_position: Vector2 = $Guards/DoorWatchman.global_position+Vector2(9,-12)
	$CluePage.global_position = landing_position+Vector2(0,-22)
	$CluePage.show()
	clue_drop_tween = create_tween()
	clue_drop_tween.tween_property($CluePage,"global_position",landing_position,CLUE_DROP_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	burst($CluePage.global_position,10,Color("ddc58f"))

func _update_clue_pickup(delta: float) -> void:
	if not $CluePage.visible or clue_pickup_ready:
		return
	clue_drop_left = maxf(0,clue_drop_left-delta)
	# Finish the drop and takedown, then wait for a break in the attack input.
	# Every spammed press restarts this release period; it cannot pick up the page.
	if clue_drop_left > 0 or player.action_left > 0 or Input.is_action_pressed("vikram_interact"):
		clue_release_left = CLUE_PICKUP_RELEASE_TIME
		return
	clue_release_left = maxf(0,clue_release_left-delta)
	clue_pickup_ready = clue_release_left <= 0

func _can_collect_clue_page() -> bool:
	return $CluePage.visible and clue_pickup_ready and player.action_left <= 0 and not clue_page_collected and not clue_in_flight

func _collect_clue_page() -> void:
	if not _can_collect_clue_page():
		return
	clue_in_flight = true
	var pickup_revision := inventory_revision
	prompt.set_available(false)
	var paper: Sprite2D = $CluePage.paper
	var proxy := Sprite2D.new()
	proxy.name = "FlyingCluePage"
	proxy.texture = paper.texture
	veil.get_parent().add_child(proxy)
	proxy.transform = proxy.get_canvas_transform().affine_inverse() * paper.get_global_transform_with_canvas()
	$CluePage.hide()
	BOOK_HUD.fly_to_slot(self, proxy, clue_button, clue_button.icon_scale, func():
		if pickup_revision != inventory_revision:
			return
		clue_page_collected = true
		elemental_keys.assign(Keys.Element.values())
		_update_hud_icons()
	, func(): clue_in_flight = false)

func _near_door() -> bool:
	return player.is_on_floor() and not player.hidden_in_cover and absf(player.global_position.y-$CastleDoor.global_position.y)<18 and absf(player.global_position.x-$CastleDoor.global_position.x)<38

func _open_lock() -> void:
	if retrying or finished or modal_open or clue_in_flight or not _near_door():
		return
	modal_open = true
	_update_hud_icons()
	prompt.set_available(false)
	key_book.present(false,clue_page_collected,lock_sequence,elemental_keys)

func open_clue_page() -> void:
	if not clue_page_collected or clue_in_flight or retrying or finished or clue_viewer.visible or tutorial.visible or key_book.locked or not is_zero_approx(veil.modulate.a):
		return
	modal_open = true
	_update_hud_icons()
	prompt.set_available(false)
	key_book.set_process_input(false)
	var first_view := not clue_seen
	clue_seen = true
	clue_viewer.present(true,true,lock_sequence,elemental_keys,first_view)

func _on_book_closed() -> void:
	key_book.set_process_input(not clue_viewer.visible)
	modal_open = key_book.visible or clue_viewer.visible or tutorial.visible
	_update_hud_icons()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("clue_book") and not event.is_echo() and clue_page_collected:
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

func caught(guard: Node2D = null) -> void:
	_begin_capture(&"castle_capture", guard)

func present_player_fall() -> bool:
	if not FailureController.enabled or self != get_tree().current_scene:
		return false
	_begin_capture(&"castle_fall")
	return true

func _scripted_retry() -> void:
	_begin_capture(&"")

func _begin_capture(kind: StringName, guard: Node2D = null) -> void:
	if retrying or modal_open or finished or FailureController.owns_gameplay() or get_tree().paused:
		return
	retrying = true
	_clear_carried_keys()
	if is_instance_valid(lever_push):
		lever_push.kill()
	player.control_enabled = false
	player.play_caught()
	prompt.set_available(false)
	if kind != &"":
		var is_fall := kind == &"castle_fall"
		var book_pose := 4 if is_instance_valid(guard) else -1
		var result := FailureController.request(self, kind, player, &"Marvi",
			_retry_castle, _prepare_capture_pose.bind(guard), is_fall, _play_capture.bind(is_fall), book_pose)
		if result != FailureController.Result.EXISTING_FLOW:
			return
	_notice("SPOTTED  /  Back into the shadows",2)
	var tween := create_tween()
	tween.tween_interval(8.0/12.0+0.15)
	tween.tween_property(veil,"modulate:a",1.0,0.28)
	tween.tween_callback(_reset)
	tween.tween_property(veil,"modulate:a",0.0,0.35)

func _prepare_capture_pose(guard: Node2D) -> void:
	if is_instance_valid(guard):
		player.sprite.flip_h = guard.global_position.x < player.global_position.x

func _play_capture(is_fall: bool) -> void:
	if is_fall:
		FailureController.play_death_drop(player, player.sprite, &"fall", 180.0)
	else:
		FailureController.play_death_sprite(player.sprite, &"caught")

func _retry_castle() -> bool:
	_reset()
	player.sprite.play("idle")
	shake = 0.0
	camera_position.x = player.position.x + player.facing * 25.0
	sync_respawn_camera()
	_choose_interaction()
	return true

func sync_respawn_camera() -> void:
	var stretch := maxf(get_viewport().get_stretch_transform().get_scale().x, 0.01)
	var pixel_scale := maxf(1.0, roundf(3.0 * stretch))
	camera.zoom = Vector2.ONE * pixel_scale / stretch
	camera.limit_bottom = UPPER_CAMERA_BOTTOM
	camera.position = camera_position.snapped(Vector2.ONE / pixel_scale)
	camera.reset_smoothing()
	camera.force_update_scroll()

func _clear_carried_keys() -> void:
	inventory_revision += 1
	elemental_keys.clear()
	clue_page_collected = false
	clue_seen = false
	clue_in_flight = false
	var flying_page := veil.get_parent().get_node_or_null("FlyingCluePage") as CanvasItem
	if flying_page != null:
		flying_page.hide()
	_update_hud_icons()

func _reset() -> void:
	_clear_carried_keys()
	player.reset_guard_alert_voice()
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
	if is_instance_valid(clue_drop_tween):
		clue_drop_tween.kill()
	clue_pickup_ready = false
	clue_drop_left = 0.0
	clue_release_left = CLUE_PICKUP_RELEASE_TIME
	$CluePage.hide()
	for guard: CharacterBody2D in guards:
		guard.reset_guard()
	for i: int in range(boxes.size()):
		boxes[i].reset_box()
		used[i] = false
		levers[i].reset_pose()
	retrying = false
	lookout_blend = 0.0
	drop_pan_blend = 0.0
	on_lower_floor = false
	lower_floor_blend = 0.0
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
	preload("res://scripts/combat_audio.gd").refresh_route(sound)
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

func play_interaction_sound(clip: AudioStream, volume: float) -> void:
	var effect := AudioStreamPlayer.new()
	effect.name = "CastleInteractionSound"
	effect.stream = clip
	effect.volume_db = volume
	add_child(effect)
	effect.finished.connect(effect.queue_free)
	effect.play()

func _update_guard_alert_voice() -> void:
	var high_alert := false
	for guard: CharacterBody2D in guards:
		if guard.detection_stage() >= 2:
			high_alert = true
			break
	player.set_guard_alert_voice(high_alert)
