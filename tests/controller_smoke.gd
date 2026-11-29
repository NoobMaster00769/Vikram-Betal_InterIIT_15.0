extends SceneTree
## Godot --headless --path . --fixed-fps 60 --script res://tests/controller_smoke.gd
var failures: int = 0
var player: CharacterBody2D
var level: Node

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	call_deferred("_run")

func frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame
		await process_frame

func check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	change_scene_to_file("res://vikram_main_level.tscn")
	await frames(3)
	level = current_scene
	player = level.player
	check(level.find_children("*", "Label", true, false).is_empty() and level.find_children("*", "Button", true, false).is_empty(), "Forest has no HUD, pause panel, reset menu or control hints")
	check(not InputMap.has_action("vikram_dash") and not InputMap.has_action("vikram_sprint") and not InputMap.has_action("vikram_restart"), "Dash, sprint and manual reset removed")
	var keyboard_only := true
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("vikram_"):
			for event: InputEvent in InputMap.action_get_events(action):
				if event is InputEventJoypadButton or event is InputEventJoypadMotion:
					keyboard_only = false
	check(keyboard_only, "No gamepad bindings")
	var view_height: float = root.get_visible_rect().size.y / level.camera.zoom.y
	var bottom: float = level.camera.get_screen_center_position().y + view_height * 0.5
	check(bottom >= 40, "Camera shows the full ground strip below the player")
	var events := InputMap.action_get_events("vikram_attack")
	check(events.size() == 1 and events[0] is InputEventMouseButton and events[0].button_index == MOUSE_BUTTON_LEFT, "Sword is bound only to left mouse click")
	await frames(30)
	check(player.is_on_floor() and absf(player.position.y + 2) < 0.2, "Jungle feet sit on the painted surface")
	check(player.sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and player.sprite.scale == Vector2.ONE, "Rajput sprite uses nearest filtering at native scale")
	var backgrounds_fit := true
	var camera: Camera2D = level.camera
	for x: float in [-900, -180, 300, 800]:
		camera.position = Vector2(x, -70)
		camera.force_update_scroll()
		level.get_node("ForestBackground").align_to_camera(camera)
		var size := root.get_visible_rect().size / camera.zoom
		var center := camera.get_screen_center_position()
		for layer: Node2D in level.get_node("ForestBackground").get_children():
			var min_x := INF
			var max_x := -INF
			for sprite: Sprite2D in layer.get_children():
				min_x = minf(min_x, sprite.position.x)
				max_x = maxf(max_x, sprite.position.x + sprite.texture.get_width() * sprite.scale.x)
				backgrounds_fit = backgrounds_fit and sprite.position.y <= center.y - size.y * 0.5 and sprite.position.y + sprite.texture.get_height() * sprite.scale.y >= center.y + size.y * 0.5
			backgrounds_fit = backgrounds_fit and min_x <= center.x - size.x * 0.5 and max_x >= center.x + size.x * 0.5
	check(backgrounds_fit, "Every parallax layer covers the viewport across the level")
	check(level.get_node("RopeBridge").position.y == -16, "Rope bridge artwork is raised to meet the banks")
	var deck_contact := true
	# Independent samples from the painted plank tops in Deco Sheet.png.
	for sample: Vector2 in [Vector2(-248, 4), Vector2(-232, 8), Vector2(-200, 13), Vector2(-184, 14), Vector2(-136, 10), Vector2(-120, 6), Vector2(-104, 4), Vector2(-88, 0)]:
		player.position = Vector2(sample.x, sample.y - 20)
		player.velocity = Vector2.ZERO
		await frames(25)
		deck_contact = deck_contact and player.is_on_floor() and absf(player.position.y - sample.y - level.bridges[0].sag * sin((sample.x + 288.0) / 208.0 * PI)) < 2.5
	check(deck_contact, "Standing feet follow the visible bridge planks, rather than floating above them")
	player.respawn()
	await frames(25)
	Input.action_press("vikram_right")
	var fell := false
	var sunk := false
	var reached_rope := false
	var reached_short := false
	var foot_alignment := true
	var camera_level := true
	var fixed_camera_y: float = level.CAMERA_Y
	for i: int in range(1030):
		await frames(1)
		var x: float = player.position.x
		camera_level = camera_level and absf(level.camera.position.y - fixed_camera_y) < 0.2
		if player.position.y > 40 or (i > 500 and x < -500):
			fell = true
		if x > -260 and x < -90 and player.is_on_floor(): reached_rope = true
		if x > 290 and x < 320 and player.is_on_floor(): reached_short = true
		if x > -60 and x < 275 and player.position.y > 0.2: sunk = true
		if x > 350 and player.position.y > 16.2: sunk = true
		if player.is_on_floor() and player.sprite.animation == &"Run":
			var sole: float = [101,100,101,101,101,101,99,101][player.sprite.frame]
			foot_alignment = foot_alignment and absf(player.sprite.position.y + sole) <= 0.51 / level.pixel_scale
	Input.action_release("vikram_right")
	check(not fell and player.position.x > 950, "Run the entire forest without falling or sticking at seams")
	check(reached_rope and reached_short, "Both bridges support the running player")
	check(not sunk, "Cremation ground never swallows the player")
	check(camera_level, "Running and crossing bridges never moves the camera vertically")
	check(foot_alignment, "Every grounded run frame keeps its sole at the collider foot")
	Input.action_press("vikram_left")
	for i: int in range(1010):
		await frames(1)
	Input.action_release("vikram_left")
	check(player.position.x < -900 and player.position.y < 1, "Both bridges can also be crossed in reverse")
	await frames(15)
	var ground_y: float = player.position.y
	Input.action_press("vikram_jump")
	await frames(12)
	check(player.position.y < ground_y - 20, "Jump rises above the ground")
	Input.action_release("vikram_jump")
	await frames(60)
	check(player.is_on_floor() and absf(player.position.y - ground_y) < 0.2, "Jump lands without sinking or sprite squash")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await frames(3)
	check(player.attack_left > 0 and player.sprite.animation == &"Attack1", "Mouse attack action plays the sword animation")
	click.pressed = false
	Input.parse_input_event(click)
	await frames(50)
	check(player.attack_left <= 0, "Sword returns to movement")
	var seen := {"Attack1": {}, "Attack2": {}, "Recover2": {}}
	player._start_attack(1)
	for i: int in range(100):
		await frames(1)
		var animation: String = player.sprite.animation
		if seen.has(animation): seen[animation][player.sprite.frame] = true
		if i == 9: player.combo_queued = true
	check(seen.Attack1.size() == 7 and seen.Attack2.size() == 7, "Both attacks show all seven frames before chaining")
	check(not seen.Recover2.is_empty() and player.attack_left <= 0, "Combo visibly recovers to guard before returning to movement")
	var bridge: Node2D = level.bridges[0]
	player.position = Vector2(-184, -10)
	player.velocity = Vector2.ZERO
	await frames(70)
	var weighted_sag: float = bridge.sag
	check(weighted_sag > 3.0 and weighted_sag < 8.5, "Rope bridge has a clearly visible weight response")
	player.position = Vector2(-930, -2)
	player.velocity = Vector2.ZERO
	await frames(240)
	check(absf(bridge.sag) < 0.15, "Bridge settles back after the player leaves")
	check(level.get_node("BG L1").material == null, "Tree fragment cleanup has been fully undone")
	check(level.get_node("TreeAtmosphere/LowMist").material != null and level.get_node("TreeAtmosphere").motes.size() == 18, "Tree-side mist and sparse drifting motes are present")
	player.respawn()
	await frames(35)
	var planted_x: float = player.position.x
	player._start_attack(1)
	Input.action_press("vikram_right")
	var planted := true
	for i: int in range(120):
		if i == 60:
			Input.action_release("vikram_right")
			Input.action_press("vikram_left")
		if i % 8 == 0: Input.action_press("vikram_attack")
		if i % 8 == 1: Input.action_release("vikram_attack")
		await frames(1)
		planted = planted and absf(player.position.x - planted_x) < 0.05
	Input.action_release("vikram_attack")
	Input.action_release("vikram_left")
	check(planted, "Spamming attacks with either movement key never slides the player")
	await frames(70)
	Input.action_press("vikram_right")
	await frames(10)
	check(player.position.x > planted_x + 2, "Movement resumes normally after sword recovery")
	Input.action_release("vikram_right")
	Input.action_press("vikram_left")
	await frames(10)
	var mouse := InputEventMouseMotion.new()
	mouse.position = Vector2(1900, 300)
	Input.parse_input_event(mouse)
	click.pressed = true
	Input.parse_input_event(click)
	await frames(2)
	check(player.facing == -1 and player.sprite.flip_h, "Moving left attacks left even with the mouse on the right")
	Input.action_release("vikram_left")
	click.pressed = false
	Input.parse_input_event(click)
	await frames(50)
	Input.action_press("vikram_right")
	await frames(10)
	mouse.position = Vector2(0, 300)
	Input.parse_input_event(mouse)
	click.pressed = true
	Input.parse_input_event(click)
	await frames(2)
	check(player.facing == 1 and not player.sprite.flip_h, "Moving right attacks right even with the mouse on the left")
	Input.action_release("vikram_right")
	click.pressed = false
	Input.parse_input_event(click)
	await frames(50)
	var fog: ColorRect = level.get_node("TreeAtmosphere/LowMist")
	check(fog.position.x < level.left_edge and fog.position.x + fog.size.x > level.right_edge, "Fog extends beyond both ends of the playable map")
	var background: Node2D = level.get_node("ForestBackground")
	check(background.sway_materials.size() == 4 and background.sway_materials[3].get_shader_parameter("strength") > 0, "Background tree layers have gentle wind sway")
	var preferences: Node = root.get_node("Preferences")
	var reduced_before: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = true
	await frames(2)
	check(background.sway_materials[3].get_shader_parameter("motion_scale") == 0.0 and level.get_node("TreeAtmosphere").mist.get_shader_parameter("wind_rate") == 0.0, "Reduced-motion preference stops tree sway and fog drift")
	preferences.values.reduced_motion = reduced_before
	change_scene_to_file("res://scenes/intro/IntroSequence.tscn")
	await frames(5)
	current_scene.finish()
	await frames(70)
	check(current_scene.scene_file_path == "res://vikram_main_level.tscn", "Intro hands off to the simplified playable forest")
	current_scene.player.sound.stop()
	await frames(2)
	OS.delay_msec(150)
	print("CONTROLLER CHECKS: ", failures, " failures")
	call_deferred("quit", 1 if failures > 0 else 0)
