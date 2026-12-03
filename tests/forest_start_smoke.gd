extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame
		await process_frame

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: "+label)
	else:
		failures += 1
		push_error("FAIL: "+label)

func wait_for_scene(path: String) -> bool:
	for i: int in range(300):
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await frames(1)
		# Fixed-fps headless frames must yield wall time to background resource loading.
		OS.delay_msec(5)
	return false

func send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func run_checks() -> void:
	change_scene_to_file("res://scenes/menu/MainMenu.tscn")
	await scene_changed
	for i: int in range(120):
		if not current_scene.busy:
			break
		await frames(1)
	current_scene._begin()
	if not await wait_for_scene("res://scenes/intro/IntroSequence.tscn"):
		check(false,"Main menu starts the opening intro")
		quit(1)
		return
	current_scene.finish()
	if not await wait_for_scene("res://Levels/vikram_main_level.tscn"):
		check(false,"Opening intro loads the playable forest")
		quit(1)
		return
	var level: Node2D = current_scene
	var guide: CanvasLayer = level.tutorial_hud
	check(not paused and not guide.book.visible and level.player.control_enabled, "Entering the forest shows the jungle before opening the guide")
	await create_timer(1.8).timeout
	check(not guide.book.visible, "The starting guide stays closed during the two-second delay")
	for i in range(60):
		if guide.book.visible:
			break
		await frames(1)
	check(paused and guide.book.visible, "The jungle story guide opens automatically after two seconds")
	await frames(85)
	if "--tutorial-only" in OS.get_cmdline_user_args():
		guide.book.close_book()
		await guide.book.closed
		current_scene.queue_free()
		await process_frame
		print("FOREST TUTORIAL DELAY: %d failure(s)" % failures)
		quit(1 if failures else 0)
		return
	guide.book.flip(1)
	await frames(35)
	check(guide.book.page == 1 and guide.book.titles[0] == "Follow the Wind", "The first page explains wind guidance before finding Betal")
	guide.book.flip(1)
	await frames(35)
	check(guide.book.page == 2 and guide.book.preview.hero.sprite_frames == level.player.carry_frames, "The shared page turn reveals the carry preview")
	guide.book.close_book()
	await frames(90)
	check(not paused and guide.tome.visible, "Closing the guide flies it into the HUD and resumes gameplay")
	check(guide.get_node("ForestHUDIcons").get_child_count() == 1 and is_equal_approx(guide.tome.get_global_rect().end.x, root.get_visible_rect().end.x - 48), "Only the tome occupies the rightmost HUD slot")
	send_key(KEY_ALT, true)
	await frames(1)
	check(paused and guide.book.visible and guide.book.page == 2, "Alt reopens the story guide on the retained page")
	send_key(KEY_ALT, false)
	await frames(85)
	guide.book.flip(1)
	await frames(35)
	check(guide.book.page == 3 and guide.book.preview.caption.text.is_empty(), "The return preview has no tale-name caption")
	guide.book.close_book()
	var player: CharacterBody2D = level.player
	await guide.book.closed
	check(player.is_on_floor() and player.position.x > level.left_edge and player.position.x < level.right_edge,"Menu and intro spawn Vikram on the current starting bank")
	check(player.is_visible_in_tree() and player.sprite.is_visible_in_tree() and player.control_enabled,"Vikram is visible and controllable")
	var shift := InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = true
	shift.location = KEY_LOCATION_RIGHT
	Input.parse_input_event(shift)
	await frames(2)
	check(player.dash_left == 0.0, "Right Shift does not dash")
	shift = shift.duplicate()
	shift.location = KEY_LOCATION_LEFT
	player.set_carrying_betal(true)
	Input.parse_input_event(shift)
	await frames(4)
	check(player.dash_left == 0.0, "Left Shift cannot dash while carrying Betal")
	var release_shift: InputEventKey = shift.duplicate()
	release_shift.pressed = false
	Input.parse_input_event(release_shift)
	player.set_carrying_betal(false)
	var dash_start := player.position.x
	Input.parse_input_event(shift)
	await frames(4)
	check(player.dash_left > 0.0 and absf(player.velocity.x) > player.run_speed * 2.0, "Left Shift starts a burst in Vikram's facing direction")
	check(player.sprite.animation == &"Dash" and player.sprite.is_playing() and player.effects.is_empty(), "The dash plays the provided spritesheet without generated effects")
	player._start_attack(1)
	player.take_damage(1)
	Input.action_press("vikram_jump")
	await frames(2)
	Input.action_release("vikram_jump")
	check(player.attack_left == 0.0 and player.hurt_motion == 0.0 and player.sprite.animation == &"Dash" and is_zero_approx(player.velocity.y), "Attacks, hit reactions and jumps stay locked during the dash")
	await player.sprite.animation_finished
	await frames(2)
	check(player.dash_left == 0.0 and absf(player.position.x - dash_start) > 28.0 and player.sprite.is_playing(), "The dash covers ground and restores normal animations")
	shift = shift.duplicate()
	shift.pressed = false
	Input.parse_input_event(shift)
	var camera_rect := Rect2(level.camera.get_screen_center_position()-root.get_visible_rect().size/level.camera.zoom*0.5,root.get_visible_rect().size/level.camera.zoom)
	check(camera_rect.has_point(player.global_position+Vector2(0,-20)),"Camera includes Vikram at spawn")
	player.position.y = 500
	await frames(30)
	check(player.is_on_floor() and player.position.distance_to(player.spawn_point)<1,"Falling respawns Vikram on the same safe bank")
	var encounter: Node = level.get_node("BetalTreeEncounter")
	check(level.get_node("Shrine") is Marker2D and encounter.shrine_point == level.get_node("Shrine").global_position,"Invisible shrine marker preserves the story destination")
	encounter.completed = true
	encounter._capture_betal()
	player.global_position = encounter.shrine_point
	await frames(60)
	check(encounter.phase == "story_invitation" and not paused and player.control_enabled and not encounter.cutscene.playing, "Reaching the shrine shows Betal's dialogue while game time keeps running")
	var panel: Control = encounter.question_panel
	check(panel.dialogue_box.visible and panel.speaker.text == "Betal" and panel.response.text == "Let me tell you a story, King Vikram.", "Betal uses the verdict dialogue box to introduce the tale")
	check(not panel.continue_button.visible and panel.continue_button.disabled, "The invitation has no Enter prompt")
	await create_timer(1.5).timeout
	check(encounter.phase == "story_fade" and not paused and encounter.cover.color.a > 0 and encounter.cover.color.a < 1 and not encounter.cutscene.playing, "The invitation automatically fades the forest after two seconds")
	await create_timer(0.7).timeout
	check(encounter.cutscene.sequence_id == "nachiketa_intro" and encounter.cutscene.playing and not player.control_enabled and encounter.cutscene.renderer.black.color.a > 0.5, "Nachiketa fades in from black with Vikram's controls disabled")
	current_scene.queue_free()
	await process_frame
	print("FOREST START CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
