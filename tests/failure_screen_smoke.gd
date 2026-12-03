extends SceneTree
## Use --headless --fixed-fps 60 for behavior. Use without --headless and
## pass -- --render-failures to save Compatibility renderer proof images.
const FOREST := "res://Levels/vikram_main_level.tscn"
const BOSS := "res://scenes/levels/JungleBossTest.tscn"
const HELL := "res://Levels/hell_level.tscn"
const DESERT := "res://Levels/desert_level.tscn"
const CASTLE := "res://Levels/Castle_Level.tscn"

var failure: CanvasLayer
var errors := 0
var render := false
var out := "res://output/failure_screen/"

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
	print(("PASS: " if ok else "FAIL: ") + message)

func frames(count: int = 3) -> void:
	for frame in count:
		await process_frame

func open_scene(path: String) -> Node:
	change_scene_to_file(path)
	await scene_changed
	await frames()
	var level := current_scene
	if path == FOREST:
		level.tutorial_hud.book.close_book()
	elif path in [DESERT, HELL, CASTLE]:
		level.tutorial.close_book()
	for frame in 150:
		if not paused:
			break
		await process_frame
	await frames(55)
	return level

func interactive(kind: StringName) -> Control:
	for frame in 180:
		if failure.stage == failure.Stage.INTERACTIVE:
			break
		await process_frame
	if failure.active == null or failure.stage != failure.Stage.INTERACTIVE:
		push_error("Failure did not reach the page: " + str(kind))
		quit(1)
		return null
	await frames()
	check(failure.active.kind == kind and paused, str(kind) + " opens as a paused modal")
	var page: Control = failure.get_child(0)
	check(page.page_ornament.is_visible_in_tree() and page.border.self_modulate.a == 0.0
		and not page.border.get_node("Inner").visible, "Failure page uses the ornaments over plain parchment")
	check(page.border.get_node("PortraitOrnament").is_visible_in_tree() == (page.reveal.frame != null),
		"Portrait ornament appears only with a captured illustration")
	return page

func proof(page: Control, filename: String, snapshot_required: bool = true) -> void:
	if not render:
		return
	await RenderingServer.frame_post_draw
	check(page.title.get_minimum_size().y <= page.title.size.y and page.message.get_minimum_size().y <= page.message.size.y, filename + " copy fits its page")
	var frame: RefCounted = page.reveal.frame
	var texture: Texture2D = frame.texture if frame != null else null
	check(texture != null or not snapshot_required, filename + " has a snapshot")
	if texture != null:
		_save_proof(texture.get_image(), filename + "_source")
		if not root.get_node("Preferences").values.reduced_motion:
			await create_timer(0.35).timeout
			await RenderingServer.frame_post_draw
			check(page._camera_push > 0.7, filename + " camera pushes toward the drawing")
			_save_proof(root.get_texture().get_image(), filename + "_drawing")
			if filename == "cemetery":
				await create_timer(1.50).timeout
				check(is_zero_approx(page._camera_push) and not page.reveal.quill.visible, "Camera returns to the open-book view when the quill finishes")
	page.skip_illustration()
	await RenderingServer.frame_post_draw
	_save_proof(root.get_texture().get_image(), filename)

func _save_proof(image: Image, filename: String) -> void:
	if image.save_png(out + filename + ".png") != OK:
		check(false, "Could not save render proof " + filename)

func track_book_pose(stage: int, sprite: AnimatedSprite2D, captured: Array[int]) -> void:
	if stage == failure.Stage.HOLDING:
		captured.append(sprite.frame)

func retry(page: Control, capture: String = "", exact_match: bool = false) -> void:
	var at_press := art_rect(page)
	if render and page.reveal.visible:
		var illustration: Transform2D = page.reveal.get_global_transform_with_canvas()
		var frame_transform: Transform2D = page.border.get_global_transform_with_canvas()
		var image_in_frame := (frame_transform.affine_inverse() * illustration) * Rect2(Vector2.ZERO, page.reveal.size)
		check(is_equal_approx(illustration.get_rotation(), -deg_to_rad(30.0))
			and Rect2(Vector2.ZERO, page.border.size).encloses(image_in_frame),
			"Each Retry starts with the illustration tilted 30 degrees inside its frame")
	page.retry.pressed.emit()
	page.retry.pressed.emit()
	if render:
		check(art_rect(page).is_equal_approx(at_press), "Retry starts from the displayed illustration pose")
		if page._reduced_motion or page.reveal.frame == null:
			check(not page._animated_retry, "Reduced motion or missing art uses a stationary dissolve")
		if not capture.is_empty():
			await respawn_proof(page, capture, exact_match)
	for frame in 150:
		if failure.active == null:
			break
		await process_frame
	check(failure.active == null and not paused, "Retry resolves and releases the modal")

func art_rect(page: Control) -> Rect2:
	return page.reveal.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, page.reveal.size)

func respawn_proof(page: Control, label: String, exact_match: bool) -> void:
	var proof_index := 0
	var marks := [0.0, 0.25, 0.5, 0.75]
	var stroke_frames: Array[Image] = []
	var saw_refocus := false
	for frame in 150:
		await process_frame
		if not is_instance_valid(page):
			break
		if not saw_refocus and page.retry_phase == page.RetryPhase.REFOCUS:
			saw_refocus = true
			check(page._zoom_progress > 0.0 and page._zoom_progress < 1.0 and page.reveal.frame == null,
				label + " changes the illustration during zoom")
			check(is_equal_approx(page.view.rotation, page.canvas.rotation)
				and page.view.rotation > 0.0 and page.view.rotation < deg_to_rad(15.0),
				label + " synchronizes the camera and book turns")
			failure.set_process(false)
			await RenderingServer.frame_post_draw
			var at_cut := root.get_texture().get_image()
			_save_proof(at_cut, label + "_focus_cut")
			if exact_match:
				page.reveal._respawn_surface.hide()
				await RenderingServer.frame_post_draw
				var paper := root.get_texture().get_image()
				page.reveal._respawn_surface.show()
				var bounds := root.get_visible_rect()
				var sample := Vector2i((art_rect(page).get_center() - bounds.position) * Vector2(paper.get_size()) / bounds.size)
				var a := at_cut.get_pixelv(sample)
				var b := paper.get_pixelv(sample)
				check(maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) <= 2.0 / 255.0,
					label + " hides the image change on the same paper")
			failure.set_process(true)
		if page.retry_phase == page.RetryPhase.BRUSH and proof_index < marks.size() and page.retry_progress >= marks[proof_index]:
			if proof_index == 0:
				check(is_equal_approx(page.canvas.rotation, deg_to_rad(15.0))
					and is_equal_approx(page.view.rotation, deg_to_rad(15.0))
					and is_zero_approx(page.reveal.get_global_transform_with_canvas().get_rotation()),
					label + " straightens the frame before the brush reveal")
			await RenderingServer.frame_post_draw
			var proof := root.get_texture().get_image()
			_save_proof(proof, "%s_brush_%02d" % [label, marks[proof_index] * 100])
			if exact_match:
				stroke_frames.append(proof)
			proof_index += 1
		if page.retry_phase != page.RetryPhase.MATCHED:
			continue
		check(saw_refocus and proof_index == marks.size(), label + " renders the zoom into the brush reveal")
		check(art_rect(page).encloses(root.get_visible_rect()), label + " covers the active gameplay rectangle")
		check(page.reveal.frame == null and paused, label + " releases death pixels before handing back control")
		failure.set_process(false)
		await RenderingServer.frame_post_draw
		var composite := root.get_texture().get_image()
		page.hide()
		await RenderingServer.frame_post_draw
		var live := root.get_texture().get_image()
		page.show()
		failure.set_process(true)
		var different := 0
		for y in range(1, 24):
			for x in range(1, 40):
				var point := Vector2i(Vector2(live.get_size()) * Vector2(x / 40.0, y / 24.0))
				var a := composite.get_pixelv(point)
				var b := live.get_pixelv(point)
				if maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) > 2.0 / 255.0:
					different += 1
		var aligned := composite.get_data() == live.get_data() if exact_match else different <= 90
		check(composite.get_size() == live.get_size() and aligned,
			"%s full color matches the live frame (%s, %d changed samples)" % [label, live.get_size(), different])
		if exact_match and stroke_frames.size() == marks.size():
			check_brush_shape(stroke_frames, live, label)
		_save_proof(composite, label + "_full_color")
		_save_proof(live, label + "_live")
		return
	check(false, label + " did not reach a rendered handoff")

func check_brush_shape(proofs: Array[Image], live: Image, label: String) -> void:
	var previous := 0
	for index in range(1, proofs.size()):
		var cleared := 0
		var mixed_rows := 0
		for y in range(1, 24):
			var in_row := 0
			for x in range(1, 40):
				var point := Vector2i(Vector2(live.get_size()) * Vector2(x / 40.0, y / 24.0))
				if proofs[index].get_pixelv(point) == live.get_pixelv(point):
					in_row += 1
			cleared += in_row
			if in_row > 0 and in_row < 39:
				mixed_rows += 1
		check(cleared > previous and mixed_rows > 3, "%s brush passes progressively uncover curved regions (%d%%)" % [label, index * 25])
		previous = cleared

func cemetery() -> void:
	var level := await open_scene(FOREST)
	var actor: CharacterBody2D = level.player
	var spawn: Vector2 = actor.spawn_point
	var crash_y: float = actor.respawn_y
	var falls := [0]
	actor.fell.connect(func(): falls[0] += 1)
	actor.respawn(false)
	check(failure.active == null, "A scripted reset bypasses the page")
	actor.set_physics_process(false)
	actor.global_position = spawn + Vector2(16, 22)
	actor.respawn_y = actor.global_position.y - 100.0
	actor.velocity = Vector2(0, 95)
	actor._physics_process(1.0 / 60.0)
	var fall_start: Vector2 = actor.global_position
	var request_id: int = failure.active.id if failure.active != null else -1
	root.get_node("PauseMenu").open()
	check(root.get_node("PauseMenu").menu == null, "Accepted failure owns pause before capture")
	level.present_player_fall()
	check(failure.active != null and failure.active.id == request_id and falls[0] == 1, "Two fall reports leave one request and no early respawn")
	await create_timer(0.45).timeout
	check(failure.stage == failure.Stage.HOLDING and failure.get_child_count() == 0 and paused
		and actor.global_position.y > fall_start.y and actor.sprite.animation == &"Fall",
		"The fall continues on screen while the book keeps the earlier capture")
	if failure.active == null:
		quit(1)
		return
	var held_frame: RefCounted = failure._held_frame
	if render:
		await failure.stage_changed
		check(failure.stage == failure.Stage.PRESENTING, "The book opens after the death hold")
		await create_timer(0.16).timeout
		await RenderingServer.frame_post_draw
		_save_proof(root.get_texture().get_image(), "cemetery_opening")
	var page := await interactive(&"cemetery_fall")
	if page == null:
		return
	check(page.reveal.frame == held_frame, "The book uses the frame captured before the hold")
	held_frame = null
	check(not level.travel_health_bar.visible and not level.tutorial_hud.tome.visible, "Gameplay HUD is dismissed under the page")
	check(page.retry.has_focus(), "Retry receives default focus")
	await proof(page, "cemetery")
	actor.respawn_y = crash_y
	await retry(page, "respawn_cemetery")
	check(falls[0] == 2 and actor.global_position.is_equal_approx(spawn) and level.travel_health_bar.visible, "Cemetery Retry invokes the existing spawn once and restores HUD")
	actor.global_position = spawn
	actor.respawn_y = spawn.y - 100.0
	actor._start_dash(1, false)
	actor._move_dash(1.0 / 60.0)
	page = await interactive(&"cemetery_fall")
	actor.respawn_y = crash_y
	if page == null:
		return
	await retry(page, "respawn_dash")
	check(falls[0] == 3 and is_zero_approx(actor.dash_left), "Dash fall recovers once and clears dash")

func boss() -> void:
	var level := await open_scene(BOSS)
	for kind in [&"boss_defeat", &"boss_fall"]:
		var old_id := level.get_instance_id()
		if kind == &"boss_defeat":
			var boss_actor: CharacterBody2D = level.boss_fight.boss
			if render:
				level.player.global_position.x = boss_actor.global_position.x - 48
				await frames(3)
			level.boss_fight.player_health = 1
			level.player.take_damage()
			await create_timer(0.4).timeout
			check(paused and failure.get_child_count() == 0 and level.player.sprite.animation == &"Death"
				and level.player.sprite.frame > 0, "Boss defeat plays Vikram's death before opening the book")
		else:
			level.player._start_dash(1, false)
			level.player.respawn_y = level.player.global_position.y - 100.0
			level.player._move_dash(1.0 / 60.0)
		var page := await interactive(kind)
		if page == null:
			return
		await proof(page, str(kind))
		await retry(page)
		level = current_scene
		check(level.get_instance_id() != old_id and level.boss_retry_ready
			and level.boss_fight.active and level.boss_fight.player_health == 24, "Boss Retry waits for a fresh ready arena")


func hell() -> void:
	var level := await open_scene(HELL)
	var actor: CharacterBody2D = level.player
	level.set_physics_process(false)
	actor.set_physics_process(false)
	var checkpoint: Vector2 = level.checkpoint_position
	var progress: int = level.active_index
	for water in [false, true]:
		var region: Rect2 = level.atmosphere.water_regions[0] if water else level.atmosphere.lava_regions[0]
		var contact := Vector2(region.get_center().x, region.position.y)
		actor.position = contact - Vector2(0, 5)
		actor.get_node("Camera2D").reset_smoothing()
		actor.get_node("Camera2D").force_update_scroll()
		await frames()
		var deaths: int = level.death_count
		level._die_and_respawn(contact)
		level._die_and_respawn(contact)
		var kind := &"hell_water" if water else &"hell_lava"
		var page := await interactive(kind)
		if page == null:
			return
		check(level.death_count == deaths + 1 and actor.sprite.visible and not is_zero_approx(actor.position.y), "Simultaneous contact counts once and keeps the visible pose")
		await proof(page, str(kind))
		await retry(page, "respawn_hell_water" if water else "")
		check(not level.busy and actor.position.is_equal_approx(checkpoint) and level.active_index == progress, "Hell Retry preserves checkpoint and guardian progress")
		check(not actor.get_node("Camera2D").is_set_as_top_level() and actor.sprite.material == null, "Hell Retry restores character art and camera attachment")

func desert() -> void:
	var level := await open_scene(DESERT)
	var actor: CharacterBody2D = level.player
	actor.set_physics_process(false)
	if render:
		actor.position.x += 90
		level.camera.position = actor.position + Vector2(0, -70)
		level.camera.force_update_scroll()
	actor.health = 0
	level.bandits[0].health = 1
	var captured: Array[int] = []
	var track := track_book_pose.bind(actor.sprite, captured)
	failure.stage_changed.connect(track)
	actor.die()
	var page := await interactive(&"desert_combat")
	failure.stage_changed.disconnect(track)
	if page == null:
		return
	if render:
		check(captured == [actor.sprite.sprite_frames.get_frame_count(&"death") - 2]
			and actor.sprite.frame > captured[0], "Pabuji finishes the animation after the book captures its pose")
	await proof(page, "desert")
	await retry(page)
	check(not actor.dying and actor.control_enabled and actor.health == actor.max_health and actor.mounted and level.bandits[0].health > 1, "Desert Retry restores health, bandits and mount")
	var pool: Area2D
	for zone in get_nodes_in_group("desert_quicksand"):
		if zone.mounted_fall_fails_rescue:
			pool = zone
			break
	check(pool != null, "The desert has a lethal mounted pool")
	if pool == null:
		return
	level.set_physics_process(false)
	actor.global_position = pool.global_position + Vector2(45, -6)
	actor.enter_water(pool)
	actor.set_physics_process(true)
	level.camera.position = actor.position + Vector2(30, -68)
	level.camera.force_update_scroll()
	await create_timer(0.8).timeout
	actor._quicksand_rescue_left = 0.001
	await frames()
	page = await interactive(&"desert_quicksand")
	if page == null:
		return
	check(not level._quicksand_notice.visible, "Quicksand shows only the shared page")
	await proof(page, "desert_quicksand")
	var at_handoff := [false]
	failure.active.completed.connect(func(outcome: StringName):
		at_handoff[0] = outcome == &"retry" and actor.position.is_equal_approx(actor.spawn_point)
	)
	await retry(page)
	check(not actor.horse_trapped and actor.mounted and at_handoff[0], "Quicksand Retry restores the mounted rescue start")

func castle() -> void:
	var level := await open_scene(CASTLE)
	var actor: CharacterBody2D = level.player
	var guard: CharacterBody2D = level.guards[0]
	level.set_physics_process(false)
	actor.set_physics_process(false)
	guard.set_physics_process(false)
	actor.global_position = guard.global_position + Vector2(18, 0)
	level.camera.position = actor.position + Vector2(0, -60)
	level.camera.force_update_scroll()
	level.used[0] = true
	await frames()
	var captured: Array[int] = []
	var track := track_book_pose.bind(actor.sprite, captured)
	failure.stage_changed.connect(track)
	level.caught(guard)
	var page := await interactive(&"castle_capture")
	failure.stage_changed.disconnect(track)
	if page == null:
		return
	if render:
		check(captured == [4] and actor.sprite.frame > 4, "Marvi finishes the capture animation after the book captures its pose")
	await proof(page, "castle")
	await retry(page, "respawn_castle")
	check(not level.retrying and actor.position.is_equal_approx(actor.spawn_point) and not level.used[0] and not actor.caught_animation, "Castle Retry resets Marvi, guards and puzzle objects")

func judgment() -> void:
	var level := await open_scene(FOREST)
	var encounter := level.get_node("BetalTreeEncounter")
	var actor: CharacterBody2D = level.player
	encounter.completed = true
	encounter.busy = true
	encounter._capture_betal()
	encounter._stop_player()
	encounter.story_index = 1
	encounter.question_checkpoint = actor.global_position
	encounter._present_question()
	await create_timer(0.45).timeout
	encounter._on_answer(1 - int(encounter.stories[1].correct_choice))
	await create_timer(0.7).timeout
	encounter.question_panel.finish_verdict()
	await create_timer(1.9).timeout
	var page := await interactive(&"betal_judgment")
	if page == null:
		return
	check(page.retry.text == "Retry Question", "Judgment labels its contextual retry")
	await proof(page, "judgment")
	await retry(page)
	check(encounter.phase == "question" and encounter.story_index == 1 and actor.carrying_betal
		and not actor.control_enabled and actor.sprite.visible, "Judgment returns to the same question with Betal carried")

func alternate_failures() -> void:
	var level := await open_scene(HELL)
	var actor: CharacterBody2D = level.player
	actor.set_physics_process(false)
	var checkpoint: Vector2 = level.checkpoint_position
	level.present_player_fall()
	var page := await interactive(&"hell_fall")
	if page == null:
		return
	await retry(page)
	check(actor.position.is_equal_approx(checkpoint) and actor.control_enabled, "Hell fall returns control at the checkpoint")

	level = await open_scene(DESERT)
	actor = level.player
	actor.set_physics_process(false)
	for kind: StringName in [&"desert_rescue", &"desert_fall"]:
		actor.health = 1
		actor.die(kind == &"desert_rescue", kind == &"desert_fall")
		page = await interactive(kind)
		if page == null:
			return
		await retry(page)
		check(actor.position.is_equal_approx(actor.spawn_point) and actor.mounted and actor.health == actor.max_health,
			str(kind) + " restores the mounted rescue start")

	level = await open_scene(CASTLE)
	actor = level.player
	actor.set_physics_process(false)
	level.present_player_fall()
	page = await interactive(&"castle_fall")
	if page == null:
		return
	await retry(page)
	check(actor.position.is_equal_approx(actor.spawn_point) and actor.control_enabled, "Castle fall returns control at the castle start")


func interruptions() -> void:
	await open_scene(FOREST)
	var level := current_scene
	var actor: CharacterBody2D = level.player
	var recovery_calls := [0]
	var recover := func() -> bool:
		recovery_calls[0] += 1
		return true

	failure.request(level, &"generic", actor, &"Vikram", recover)
	level.queue_free()
	await frames(5)
	check(failure.active == null and not paused and recovery_calls[0] == 0, "Scene removal during preparation cancels the request")

	level = await open_scene(FOREST)
	actor = level.player
	failure.request(level, &"generic", actor, &"Vikram", recover)
	var page := await interactive(&"generic")
	if page == null:
		return
	page.retry.pressed.emit()
	level.queue_free()
	await frames(5)
	check(failure.active == null and not paused and recovery_calls[0] == 0, "Scene removal during resolution does not use a stale recovery")

	level = await open_scene(FOREST)
	actor = level.player
	Input.action_press("ui_accept")
	failure.request(level, &"generic", actor, &"Vikram", func() -> bool: return false)
	page = await interactive(&"generic")
	if page == null:
		return
	check(page.retry.disabled and not page.canvas.has_node("MainMenu"), "Held activation cannot select Retry and the failure page has no Main Menu")
	Input.action_release("ui_accept")
	await frames()
	check(not page.retry.disabled and page.retry.has_focus(), "Release restores ordinary focus and controls")
	page.retry.pressed.emit()
	await frames(6)
	check(failure.stage == failure.Stage.ERROR and page.retry.text == "Pause Options", "A failed recovery offers the existing pause book")
	var journey: Node = load("res://scripts/level/pabuji_journey.gd").new()
	root.add_child(journey)
	var detached := Node2D.new()
	journey.suspended_forest = detached
	var retained: WeakRef = weakref(detached)
	page.retry.pressed.emit()
	await frames()
	var pause_menu := root.get_node("PauseMenu")
	check(pause_menu.menu != null and failure.active == null, "Recovery error transfers ownership to the pause book")
	pause_menu._return_to_menu()
	await scene_changed
	await frames()
	check(current_scene.scene_file_path.ends_with("MainMenu.tscn") and not paused and not is_instance_valid(journey)
		and retained.get_ref() == null, "Main Menu releases detached journey state through the pause book")

func stress() -> void:
	var level := await open_scene(FOREST)
	var actor: CharacterBody2D = level.player
	for cycle in 105:
		var calls := [0]
		var result: int = failure.request(level, &"generic", actor, &"Vikram", func() -> bool:
			calls[0] += 1
			return true
		)
		var duplicate: int = failure.request(level, &"generic", actor, &"Vikram", func() -> bool: return false)
		if result != failure.Result.ACCEPTED or duplicate != failure.Result.ALREADY_HANDLED:
			check(false, "Stress test could not reserve a request")
			return
		for frame in 120:
			if failure.stage == failure.Stage.INTERACTIVE:
				break
			await process_frame
		await frames()
		if failure.stage != failure.Stage.INTERACTIVE:
			check(false, "Stress test did not reach the interactive page")
			return
		var page := failure.get_child(0) as Control
		page.retry.pressed.emit()
		page.retry.pressed.emit()
		await frames(5)
		if calls[0] != 1 or failure.active != null or paused or failure.get_child_count() != 0:
			check(false, "Stress cycle retained a page, pause or duplicate recovery")
			return
		if cycle % 20 == 4:
			print("STRESS cycle %d static_bytes=%d objects=%d" % [cycle + 1, OS.get_static_memory_usage(), Performance.get_monitor(Performance.OBJECT_COUNT)])
	check(true, "105 repeated controller failures each resolve exactly once")

func render_edges() -> void:
	var level := await open_scene(FOREST)
	var actor: CharacterBody2D = level.player
	level.set_physics_process(false)
	actor.set_physics_process(false)
	var bounds := root.get_visible_rect()
	var above_edge := bounds.position + bounds.size * Vector2(0.5, 0.82)
	# Clear the engine’s last grounded result before positioning the airborne sample.
	actor.velocity.y = -900.0
	actor.move_and_slide()
	actor.global_position = root.get_canvas_transform().affine_inverse() * above_edge + Vector2(0, 25)
	actor.velocity.y = 110
	actor.sprite.play("Fall")
	level.observe_player_fall()
	await RenderingServer.frame_post_draw
	if failure._candidate == null:
		var point: Vector2 = failure.Snapshot.subject_point(actor)
		print("FALL PROBE point=%s screen=%s floor=%s velocity=%s paused=%s tried=%s crop=%s" % [
			point, bounds, actor.is_on_floor(), actor.velocity, paused, failure._candidate_tried,
			failure.Snapshot.hud_free_crop(self, root, point),
		])
	check(failure._candidate != null and failure.active == null, "Near-edge capture records a candidate without declaring failure")
	actor.respawn(false)
	check(failure._candidate == null and failure.active == null, "A reset invalidates an abandoned airborne candidate")
	# Clear the engine’s last grounded result before positioning the airborne sample.
	actor.velocity.y = -900.0
	actor.move_and_slide()
	actor.global_position = root.get_canvas_transform().affine_inverse() * above_edge + Vector2(0, 25)
	actor.velocity.y = 110
	actor.sprite.play("Fall")
	level.observe_player_fall()
	await RenderingServer.frame_post_draw
	await process_frame
	var candidate: RefCounted = failure._candidate
	actor.global_position.y = actor.respawn_y + 20.0
	actor._check_fall_boundary()
	await create_timer(0.45).timeout
	check(failure.stage == failure.Stage.HOLDING and failure.get_child_count() == 0 and paused, "The book stays closed through the offscreen fall")
	var page := await interactive(&"cemetery_fall")
	if page == null:
		return
	check(candidate != null and page.reveal.frame == candidate, "A confirmed offscreen fall reuses its own clean candidate")
	candidate = null
	await proof(page, "offscreen_fall")
	await retry(page)

	root.get_node("Preferences").values.reduced_motion = true
	root.size = Vector2i(1000, 750)
	await frames(8)
	actor.global_position = actor.spawn_point
	failure.request(level, &"generic", actor, &"Vikram", func() -> bool: return true)
	page = await interactive(&"generic")
	if page == null:
		return
	check(not page.reveal.quill.visible and not page.reveal.is_processing(), "Reduced motion shows completed art on the first interactive frame")
	await proof(page, "reduced_motion")
	var down := InputEventKey.new()
	down.keycode = KEY_DOWN
	down.pressed = true
	Input.parse_input_event(down)
	await frames()
	check(page.retry.has_focus(), "Keyboard focus remains on the only recovery choice")
	down.pressed = false
	Input.parse_input_event(down)
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	up.pressed = true
	Input.parse_input_event(up)
	await frames()
	check(page.retry.has_focus(), "Keyboard can return to Retry after resizing")
	up.pressed = false
	Input.parse_input_event(up)
	var devices := root.get_node("InputDevices")
	devices.active_device = 7
	devices._rebuild_bindings()
	var pad := InputEventJoypadButton.new()
	pad.device = 7
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	pad.pressed = true
	Input.parse_input_event(pad)
	await frames()
	check(page.retry.has_focus(), "A controller keeps focus on Retry")
	devices._connection_changed(7, false)
	await frames()
	check(failure.stage == failure.Stage.INTERACTIVE and paused, "Controller disconnect preserves the active choice")
	await retry(page)

	RenderingServer.render_loop_enabled = false
	failure.request(level, &"generic", actor, &"Vikram", func() -> bool: return true)
	await frames(3)
	check(failure.stage == failure.Stage.CAPTURING, "A skipped frame holds in capture")
	failure._deadline = Time.get_ticks_msec()
	page = await interactive(&"generic")
	RenderingServer.render_loop_enabled = true
	if page == null:
		return
	check(not page.reveal.visible, "Frame deadline falls back to a usable text-only page")
	await retry(page)

	RenderingServer.render_loop_enabled = false
	failure.request(level, &"generic", actor, &"Vikram", func() -> bool: return false)
	await frames(3)
	level.queue_free()
	await frames(5)
	RenderingServer.render_loop_enabled = true
	check(failure.active == null and not paused, "Scene removal ends a pending GPU capture")

func render_alignment() -> void:
	var level := await open_scene(FOREST)
	var actor: CharacterBody2D = level.player
	var pattern := CanvasLayer.new()
	pattern.layer = 95
	level.add_child(pattern)
	for swatch: Array in [
		[Rect2(0, 0, 1, 1), Color("1269cc")],
		[Rect2(0.05, 0.11, 0.21, 0.27), Color("e76024")],
		[Rect2(0.68, 0.19, 0.29, 0.16), Color("38b846")],
		[Rect2(0.28, 0.64, 0.14, 0.32), Color("2d213f")],
		[Rect2(0.35, 0.46, 0.43, 0.014), Color("ffde14")],
	]:
		var patch := ColorRect.new()
		pattern.add_child(patch)
		patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		patch.color = swatch[1]
		var area: Rect2 = swatch[0]
		patch.set_anchor(SIDE_LEFT, area.position.x, true)
		patch.set_anchor(SIDE_TOP, area.position.y, true)
		patch.set_anchor(SIDE_RIGHT, area.end.x, true)
		patch.set_anchor(SIDE_BOTTOM, area.end.y, true)
	root.get_node("Preferences").values.reduced_motion = false
	for window_size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1000, 750)]:
		root.size = window_size
		await frames(8)
		var calls := [0]
		failure.request(level, &"generic", actor, &"Vikram", func() -> bool:
			calls[0] += 1
			return true
		)
		var page := await interactive(&"generic")
		if page == null:
			return
		var frame: RefCounted = page.reveal.frame
		check(frame != null and frame.pixel_size == root.get_texture().get_image().get_size()
			and frame.book_rect.size.aspect() > 1.32 and frame.book_rect.size.aspect() < 1.34,
			"Death frame keeps the viewport pixels and a separate 4:3 crop")
		frame = null
		await retry(page, "respawn_pattern_%dx%d" % [window_size.x, window_size.y], true)
		check(calls[0] == 1, "Repeated Retry input invokes recovery once")
	pattern.queue_free()

func render_delayed_destination() -> void:
	var level := current_scene
	var calls := [0]
	failure.request(level, &"generic", level.player, &"Vikram", func() -> bool:
		calls[0] += 1
		return true
	)
	var page := await interactive(&"generic")
	if page == null:
		return
	RenderingServer.render_loop_enabled = false
	page.retry.pressed.emit()
	await frames(10)
	check(failure._destination_ready and not failure._frame_ready and paused,
		"Recovery waits under the book for a destination render")
	failure._destination_deadline = Time.get_ticks_msec()
	root.size = Vector2i(1140, 660)
	await frames(5)
	check(not page._animated_retry and page.retry_phase == page.RetryPhase.ZOOM,
		"Missing destination frames keep the page covered through a resize")
	Input.action_press("ui_accept")
	RenderingServer.render_loop_enabled = true
	await create_timer(0.35).timeout
	check(paused and page.retry_phase == page.RetryPhase.DISSOLVE and calls[0] == 1,
		"The dissolve finishes under the input lock while activation is held")
	Input.action_release("ui_accept")
	await frames(4)
	check(failure.active == null and not paused, "Releasing activation hands control back exactly once")

func render_preview() -> void:
	var level := await open_scene(BOSS)
	var actor: CharacterBody2D = level.player
	actor.global_position.x = level.boss_fight.boss.global_position.x - 48.0
	await frames()
	var directory := out + "death_and_retry_frames/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var opened_at := -1
	for index in 190:
		if index == 6:
			level.boss_fight.player_health = 1
			actor.take_damage()
		if failure.stage == failure.Stage.INTERACTIVE:
			if opened_at < 0:
				opened_at = index
			if index == opened_at + 38:
				failure.get_child(0).retry.pressed.emit()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(directory + "%03d.png" % index)
		await RenderingServer.frame_post_draw
	check(opened_at >= 0 and failure.active == null and not paused, "Preview reaches live control")

func profile_respawn() -> void:
	var level := await open_scene(FOREST)
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for target: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 720), Vector2i(3840, 2160)]:
		root.size = target
		await frames(10)
		failure.request(level, &"generic", level.player, &"Vikram", func() -> bool: return true)
		var page := await interactive(&"generic")
		if page == null:
			return
		var capture_msec: float = failure.active.capture_msec
		var pixels: Vector2i = page.reveal.frame.pixel_size
		page.retry.pressed.emit()
		var peak_gpu := 0.0
		var peak_cpu := 0.0
		var started := Time.get_ticks_usec()
		for frame in 240:
			if failure.active == null:
				break
			await RenderingServer.frame_post_draw
			peak_gpu = maxf(peak_gpu, RenderingServer.viewport_get_measured_render_time_gpu(view))
			peak_cpu = maxf(peak_cpu, RenderingServer.viewport_get_measured_render_time_cpu(view))
		if failure.active != null:
			check(false, "The profiled Retry did not complete")
			break
		print("RESPAWN PROFILE %s native_capture_ms=%.2f peak_view_gpu_ms=%.2f peak_view_cpu_ms=%.2f wall_ms=%.2f" % [
			pixels, capture_msec, peak_gpu, peak_cpu, (Time.get_ticks_usec() - started) / 1000.0,
		])
	RenderingServer.viewport_set_measure_render_time(view, false)

func run() -> void:
	failure = root.get_node("FailureController")
	var args := OS.get_cmdline_user_args()
	var preview := "--preview-respawn" in args
	var profile := "--profile-respawn" in args
	render = "--render-failures" in args or preview or profile
	if render:
		if not FileAccess.file_exists("res://project.godot"):
			out = "user://failure_screen/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
		root.get_node("Preferences").values.reduced_motion = false
	if preview or profile:
		if preview:
			await render_preview()
		else:
			await profile_respawn()
		quit(1 if errors else 0)
		return
	await cemetery()
	await boss()
	await hell()
	await desert()
	await castle()
	await judgment()
	if render:
		await render_edges()
		await render_alignment()
		await render_delayed_destination()
	else:
		await alternate_failures()
		await interruptions()
		await stress()
		if "--stress-adapters" in OS.get_cmdline_user_args():
			for cycle in 11:
				print("ADAPTER STRESS pass %d / 11" % (cycle + 1))
				await cemetery()
				await boss()
				await hell()
				await desert()
				await castle()
				await judgment()
	print("ILLUSTRATED FAILURE SCREEN: %d failure(s)" % errors)
	quit(1 if errors else 0)

