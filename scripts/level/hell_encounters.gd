extends Node2D
signal boat_departed
## Owns the modal pause and the three ordered passage checks.
const TUTORIAL = preload("res://scripts/level/hell_tutorial_book.gd")
const BOOK_HUD = preload("res://scripts/level/tutorial_book_hud.gd")
const PROMPT = preload("res://scripts/level/book_interaction_prompt.gd")
const DIALOGUE = preload("res://scripts/level/moral_question_panel.gd")
const JUICE = preload("res://scripts/level/hell_juice.gd")
const ATMOSPHERE = preload("res://scripts/level/hell_atmosphere.gd")
const NIGHT_CYCLE = preload("res://scripts/level/hell_night_cycle.gd")
const JOURNEY = preload("res://scripts/level/nachiketa_journey.gd")
const SINK = preload("res://shaders/hell_lava_sink.gdshader")
const TRIALS: Array[PackedScene] = [
	preload("res://scenes/minigames/mandala.tscn"),
	preload("res://scenes/minigames/NachiketaRhythm.tscn"),
	preload("res://scenes/minigames/chess.tscn")
]
const CHALLENGES: Array[String] = ["Restore the mandala", "Echo the rhythm", "Cross the guardian's chessboard"]
var guardians: Array[Node2D] = []
var guardian_has_stunned: Array[bool] = [false, false, false]
var guardian_warning_visible := false
var guardian_warning_dismiss_at := 0
var active_index: int = 0
var busy: bool = false
var in_range: bool = false
var trial_won: bool = false
var trial_guardian_index: int = -1
var phase: String = "exploring"
var previous_pause: bool = false
var previous_controls: bool = true
var pause_owned: bool = false
var safe_position: Vector2
const STUN_DURATION: float = 0.24
const GUARD_DISTANCE: float = 50.0
const WARNING_REAPPROACH_DISTANCE: float = 70.0
const WARNING_MIN_DISPLAY_MSEC := 1550
const DROP_CAMERA_RESPONSE := 3.5
var attack_windup_left: float = 0.0
var attacking_guardian: Node2D
var stun_left: float = 0.0
var stun_start: Vector2
var stun_target: Vector2
var physical_guardian_knockback: bool = false
var prompt_anchor: Node2D
var ui: CanvasLayer
var prompt: Control
var dialogue: Control
var tutorial: Control
var tutorial_button: Button
var minigame: Control
var juice: Node2D
var atmosphere: Node2D
var night_cycle: Control
var death_cover: ColorRect
var checkpoint_position: Vector2
var death_count: int = 0
var boat: AnimatedSprite2D
var boat_prompt: Control
var boat_anchor: Node2D
var boat_available: bool = false
var boarding_from: Vector2
var voyage_from: Vector2
var voyage_passenger_offset: Vector2
var dock_position: Vector2
var shore_position: Vector2
var voyage_duration: float = 0.0
var exit_door: AnimatedSprite2D
var door_opened: bool = false
var boat_art_offset: Vector2
var boat_clock: float = 0.0
var camera_drop_offset := 0.0
var camera_drop_zoom := 1.0
var camera_drop_goal := Vector2(0, 1)
const LAVA_GRACE_SECONDS := 0.12
var last_liquid_check := Vector2.INF
var lava_contact_region := Rect2()
var lava_contact_time := 0.0
var lava_warning := AudioStreamPlayer.new()
var lake_ambience := AudioStreamPlayer.new()
var background_music := preload("res://scripts/level/hell_background_music.gd").new()
var _lake_ambience_started := false
var _lake_ambience_finished := false
@onready var player: CharacterBody2D = $Vikram
@onready var route_camera: Camera2D = $Vikram/Camera2D
@onready var camera_home: Vector2 = route_camera.position
@onready var camera_home_zoom: Vector2 = route_camera.zoom
@onready var second_trial_landing: Marker2D = $SecondTrialLanding
@onready var bridge_drop_landing: Marker2D = $BridgeDropLanding
@onready var boat_deck: Marker2D = $Ship/PassengerDeck
@onready var boat_collider: AnimatableBody2D = $Ship/DeckCollider

func _ready() -> void:
	var thunder := get_node_or_null("/root/ThunderAmbience")
	if thunder != null:
		thunder.enter_hell(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	for index: int in range(3):
		guardians.append(get_node("Demon %d" % (index + 1)))
		guardians[-1].process_mode = Node.PROCESS_MODE_PAUSABLE
		# The middle walkway approaches its guardian from the right.
		var approach_offset := 3.0 if index == 1 else -3.0
		guardians[-1].face_toward(guardians[-1].global_position.x + approach_offset)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	get_node("Main Layer").process_mode = Node.PROCESS_MODE_PAUSABLE
	safe_position = player.global_position
	checkpoint_position = player.spawn_point
	ui = CanvasLayer.new()
	ui.name = "GuardianInteractionUI"
	ui.layer = 80
	add_child(ui)
	prompt = PROMPT.new()
	ui.add_child(prompt)
	prompt.add_to_group("failure_capture_exclusion")
	dialogue = DIALOGUE.new()
	ui.add_child(dialogue)
	night_cycle = NIGHT_CYCLE.new()
	ui.add_child(night_cycle)
	dialogue.verdict_finished.connect(_on_dialogue_finished)
	dialogue.notice_dismissed.connect(func(): guardian_warning_visible = false)
	prompt_anchor = Node2D.new()
	add_child(prompt_anchor)
	juice = JUICE.new()
	juice.name = "HellJuice"
	add_child(juice)
	atmosphere = ATMOSPHERE.new()
	atmosphere.name = "HellAtmosphere"
	add_child(atmosphere)
	death_cover = ColorRect.new()
	death_cover.name = "RespawnFade"
	death_cover.size = Vector2(1920, 1080)
	death_cover.color = Color(0, 0, 0, 0)
	death_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(death_cover)
	lava_warning.stream = preload("res://assets/vikram/land.wav")
	lava_warning.volume_db = -19
	add_child(lava_warning)
	lake_ambience.name = "FinalFloorLakeAmbience"
	lake_ambience.process_mode = Node.PROCESS_MODE_PAUSABLE
	var lake_stream := preload("res://assets/audio/hell/lake_water.mp3").duplicate() as AudioStreamMP3
	lake_stream.loop = true
	lake_ambience.stream = lake_stream
	lake_ambience.bus = preload("res://scripts/combat_audio.gd").bus()
	lake_ambience.volume_db = -18.0 + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
	add_child(lake_ambience)
	_setup_boat()
	_setup_exit_door()
	var slots := BOOK_HUD.make_row(ui, "HellHUDIcons")
	slots.offset_left = -120
	tutorial_button = BOOK_HUD.make_tome_button("Underworld guide", _open_tutorial)
	tutorial_button.name = "OpenHellTutorial"
	tutorial_button.add_to_group("failure_capture_exclusion")
	BOOK_HUD.add_slot(slots, tutorial_button)
	tutorial = TUTORIAL.new()
	ui.add_child(tutorial)
	tutorial.preview.configure(self)
	tutorial.closed.connect(_on_tutorial_closed)
	tutorial.open_book()
	add_child(background_music)

func _open_tutorial() -> void:
	if not _tutorial_available() or tutorial_button.flying_to_slot:
		return
	tutorial_button.hide()
	_dismiss_guardian_warning()
	prompt.set_available(false)
	boat_prompt.set_available(false)
	tutorial.open_book()

func _tutorial_available() -> bool:
	return not busy and not get_tree().paused and attack_windup_left <= 0.0 and stun_left <= 0.0

func _on_tutorial_closed() -> void:
	BOOK_HUD.fly_tome(self, ui, tutorial_button, tutorial_button.show, func(): pass)

func _setup_boat() -> void:
	boat = get_node_or_null("Ship") as AnimatedSprite2D
	if boat == null:
		return
	boat.play(&"idle")
	boat_anchor = Node2D.new()
	add_child(boat_anchor)
	boat_prompt = PROMPT.new()
	ui.add_child(boat_prompt)
	boat_prompt.add_to_group("failure_capture_exclusion")
	boat_art_offset = boat.offset

func _setup_exit_door() -> void:
	for node: Node in find_children("*", "AnimatedSprite2D", true, false):
		var sprite: AnimatedSprite2D = node as AnimatedSprite2D
		if sprite.sprite_frames == null or sprite.sprite_frames.get_frame_count(sprite.animation) == 0:
			continue
		var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
		var source: Texture2D = (texture as AtlasTexture).atlas if texture is AtlasTexture else texture
		if source != null and source.resource_path.get_file() == "Ancient Door.png":
			exit_door = sprite
			break
	if exit_door == null:
		return
	exit_door.sprite_frames = exit_door.sprite_frames.duplicate()
	exit_door.sprite_frames.set_animation_loop("Open", false)
	exit_door.stop()
	exit_door.animation = "Open"
	exit_door.frame = 0
	var effects_bus := preload("res://scripts/combat_audio.gd").bus()
	exit_door.get_node("GateSpell").bus = effects_bus
	exit_door.get_node("GateStone").bus = effects_bus
	atmosphere.add_door_glow(exit_door)

func _process(delta: float) -> void:
	if not get_tree().paused:
		_update_lake_ambience()
		_update_drop_camera(delta)
	tutorial_button.disabled = not _tutorial_available()
	if boat == null or get_tree().paused:
		return
	boat_clock += delta
	if phase in ["exploring", "boarding", "disembarking", "door_opening", "door_entering"]:
		# Keep the moored deck steady so waiting aboard cannot lose floor contact.
		var bob := 0.0 if juice.reduced_motion() else sin(boat_clock * 1.8) * 1.4
		boat.offset = boat_art_offset + Vector2(0, bob)

func _update_drop_camera(delta: float) -> void:
	if phase == "death":
		return
	var at := player.global_position
	var home := player.to_global(camera_home)
	var target_offset := 0.0
	var target_zoom := 1.0
	if phase == "exploring":
		var landing: Marker2D
		var weight := 0.0
		if active_index >= 3 and at.y > 220.0 and at.x > 475.0:
			landing = bridge_drop_landing
			weight = smoothstep(475.0, 550.0, at.x) * smoothstep(220.0, 278.0, at.y)
		elif active_index >= 2 and at.y > 40.0 and at.x < 280.0:
			landing = second_trial_landing
			weight = (1.0 - smoothstep(210.0, 280.0, at.x)) * smoothstep(40.0, 76.0, at.y)
		if landing != null:
			var distance_to_landing := landing.global_position.y - home.y
			target_zoom = 1.0 - 0.22 * weight * smoothstep(20.0, 120.0, distance_to_landing)
			var half_height := get_viewport_rect().size.y / (2.0 * camera_home_zoom.y * target_zoom)
			target_offset = clampf(distance_to_landing - half_height * 0.65, 0.0, 108.0) * weight
	var blend := 1.0 if juice.reduced_motion() else 1.0 - exp(-DROP_CAMERA_RESPONSE * delta)
	# Ease the target as well as the camera so the reveal accelerates gently.
	camera_drop_goal = camera_drop_goal.lerp(Vector2(target_offset, target_zoom), blend)
	camera_drop_offset = lerpf(camera_drop_offset, camera_drop_goal.x, blend)
	camera_drop_zoom = lerpf(camera_drop_zoom, camera_drop_goal.y, blend)
	route_camera.zoom = camera_home_zoom * camera_drop_zoom
	route_camera.global_position = home + Vector2(0, camera_drop_offset)

func _update_boat_prompt() -> void:
	if boat == null or boat_prompt == null:
		return
	boat_available = _can_board_boat()
	var aboard := _is_on_boat()
	boat_prompt.set_caption("Depart" if aboard else "Board boat")
	boat_prompt.set_available(boat_available)
	if aboard:
		boat_prompt.follow_world(player, Vector2(0, -48))
	else:
		boat_anchor.global_position = boat.global_position + Vector2(-45, 5)
		boat_prompt.follow_world(boat_anchor)

func _can_board_boat() -> bool:
	if boat == null or active_index < guardians.size() or busy or get_tree().paused or not player.control_enabled or not player.is_on_floor():
		return false
	var offset := player.global_position - _boat_deck_position()
	return absf(offset.x) <= 95.0 and absf(offset.y) <= 18.0

func _is_on_boat() -> bool:
	if not player.is_on_floor():
		return false
	for index: int in player.get_slide_collision_count():
		var collision: KinematicCollision2D = player.get_slide_collision(index)
		if collision.get_collider() == boat_collider and collision.get_normal().dot(Vector2.UP) > 0.7:
			return true
	return false

func _boat_deck_position() -> Vector2:
	return boat_deck.global_position

func _physics_process(delta: float) -> void:
	if get_tree().paused or busy:
		return
	var contact: Vector2 = atmosphere.liquid_contact(player.global_position, last_liquid_check)
	last_liquid_check = player.global_position
	if _check_liquid(contact, delta):
		return
	if attack_windup_left > 0:
		attack_windup_left = maxf(0, attack_windup_left - delta)
		if attack_windup_left == 0:
			_apply_guardian_hit()
		return
	if stun_left > 0:
		if juice.freeze_owned:
			return
		stun_left = maxf(0, stun_left - delta)
		if physical_guardian_knockback:
			# The player controller handles collision and gravity during the
			# heavy shove, so leaving the bank leads to a real fall.
			if stun_left == 0:
				physical_guardian_knockback = false
				player.cancel_guardian_knockback()
				player.control_enabled = previous_controls
				juice.finish_guardian_block()
				player.end_guardian_block()
			return
		var progress: float = 1.0 - stun_left / STUN_DURATION
		player.global_position = stun_start.lerp(stun_target, 1.0 - pow(1.0 - progress, 3))
		player.velocity = Vector2.ZERO
		if stun_left == 0:
			player.global_position = stun_target
			player.control_enabled = previous_controls
			juice.finish_guardian_block()
			player.end_guardian_block()
		return
	if active_index >= guardians.size():
		prompt.set_available(false)
		_update_boat_prompt()
		return
	var guardian: Node2D = guardians[active_index]
	guardian.face_toward(player.global_position.x)
	if _crossed_locked_passage(player.global_position):
		_repel(guardian)
		return
	if player.is_on_floor():
		safe_position = player.global_position
	var offset: Vector2 = (player.global_position - guardian.global_position).abs()
	if offset.x <= WARNING_REAPPROACH_DISTANCE and offset.y <= 38 and Time.get_ticks_msec() >= guardian_warning_dismiss_at:
		_dismiss_guardian_warning()
	in_range = not guardian_warning_visible and guardian_has_stunned[active_index] and player.control_enabled and player.is_on_floor() and player.attack_left <= 0 and offset.x <= 85 and offset.y <= 38
	prompt.set_caption("Speak to Yamadūta")
	prompt.set_available(in_range)
	prompt_anchor.global_position = guardian.global_position + Vector2(-45, -12)
	prompt.follow_world(prompt_anchor)

func _crossed_locked_passage(at: Vector2) -> bool:
	# Face-to-face bypass attempts are deflected. Dropping past a tier is
	# handled separately as death, rather than pulling the player through walls.
	match active_index:
		0: return at.x > guardians[0].position.x - GUARD_DISTANCE and at.y <= 0
		1: return at.x < guardians[1].position.x + GUARD_DISTANCE and at.y > 30 and at.y <= 112
		2: return at.x > guardians[2].position.x - GUARD_DISTANCE and at.y > 200 and at.y <= 320
	return false

func _in_water(at: Vector2) -> bool:
	# Feet reaching the visible water surface count as entering it. The banks
	# and the ship remain safe; no invisible collision floor is added.
	return atmosphere.is_in_water(at)

func _check_liquid(contact: Vector2, delta: float) -> bool:
	if contact.is_finite() and atmosphere.is_muddy(contact):
		_die_and_respawn(contact)
		return true

	var feet := player.global_position
	if lava_contact_region.has_area() and (feet.x < lava_contact_region.position.x or feet.x >= lava_contact_region.end.x or feet.y < lava_contact_region.position.y):
		lava_contact_region = Rect2()
		lava_contact_time = 0.0
	if not lava_contact_region.has_area() and contact.is_finite():
		for region: Rect2 in atmosphere.lava_regions:
			if is_equal_approx(region.position.y, contact.y) and feet.x >= region.position.x and feet.x < region.end.x:
				lava_contact_region = region
				atmosphere.splash(contact, 0.8)
				lava_warning.play()
				break

	if not lava_contact_region.has_area():
		return false
	# Feet below a shallow pocket are still submerged until they clear its bank or surface.
	lava_contact_time += delta
	if lava_contact_time < LAVA_GRACE_SECONDS:
		return false
	_die_and_respawn(Vector2(feet.x, lava_contact_region.position.y), false)
	return true

func _die_and_respawn(contact: Vector2 = Vector2.INF, splash_on_death: bool = true) -> void:
	if busy:
		return
	if FailureController.owns_gameplay() or (FailureController.enabled and get_tree().paused):
		return
	busy = true
	phase = "death"
	get_node("/root/InputDevices").pulse("death")
	lava_contact_region = Rect2()
	lava_contact_time = 0.0
	death_count += 1
	if guardian_warning_visible:
		get_tree().create_timer(1.35, true, false, true).timeout.connect(_dismiss_death_warning.bind(death_count))
	in_range = false
	prompt.set_available(false)
	attack_windup_left = 0
	stun_left = 0
	physical_guardian_knockback = false
	player.cancel_guardian_knockback()
	juice._release_freeze()
	juice.clear_impact_effects()
	previous_controls = player.control_enabled
	var restore_physics: bool = player.is_physics_processing()
	var impact_speed: float = player.velocity.y
	var old_material: Material = player.sprite.material
	var camera: Camera2D = player.get_node("Camera2D")
	var camera_local: Vector2 = camera_home
	var camera_world: Vector2 = camera.global_position
	player.set_physics_process(false)
	player.control_enabled = false
	player.velocity = Vector2.ZERO
	player.attack_left = 0
	player.recovering = false
	player.combo_queued = false
	player.sprite.speed_scale = 1
	player.sprite.modulate = Color.WHITE
	player.effects.clear()
	player.queue_redraw()
	if contact.is_finite():
		# Feet touch the actual visible fluid before any death reaction.
		player.global_position = contact
		camera.set_as_top_level(true)
		camera.global_position = camera_world
		if splash_on_death:
			atmosphere.splash(contact, clampf(impact_speed / 280.0, 0.8, 1.5))
		juice._on_impact(3.5)
		player.sprite.play("Hit")
		player.sprite.modulate = Color(0.7, 0.85, 0.6) if atmosphere.is_muddy(contact) else Color(1.0, 0.65, 0.3)
		var mask := ShaderMaterial.new()
		mask.shader = SINK
		mask.set_shader_parameter("surface_y", contact.y)
		player.sprite.material = mask
	var kind := &"hell_fall"
	if contact.is_finite():
		kind = &"hell_water" if atmosphere.is_muddy(contact) else &"hell_lava"
	var result := FailureController.request(self, kind, player, &"Nachiketa",
		_retry_hazard.bind(old_material, camera, camera_local, restore_physics),
		Callable(), false, _play_hazard_death.bind(contact, camera, camera_world))
	if result != FailureController.Result.EXISTING_FLOW:
		return
	if contact.is_finite():
		var sinking := create_tween()
		sinking.tween_property(player, "global_position", contact + Vector2(0, 55), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await sinking.finished
		await get_tree().create_timer(0.85, false).timeout
	player.sprite.hide()
	await create_tween().tween_property(death_cover, "color:a", 1.0, 0.14).finished
	_restore_hazard_checkpoint(old_material, camera, camera_local)
	await create_tween().tween_property(death_cover, "color:a", 0.0, 0.18).finished
	_finish_hazard_retry(restore_physics)

func present_player_fall() -> bool:
	if not FailureController.enabled or self != get_tree().current_scene:
		return false
	_die_and_respawn()
	return true

func _play_hazard_death(contact: Vector2, camera: Camera2D, camera_world: Vector2) -> void:
	if contact.is_finite():
		FailureController.play_death_drop(player, player.sprite, &"Death", 55.0)
	else:
		camera.set_as_top_level(true)
		camera.global_position = camera_world
		camera.force_update_scroll()
		FailureController.play_death_drop(player, player.sprite, &"Fall", 180.0)

func _retry_hazard(old_material: Material, camera: Camera2D, camera_local: Vector2, restore_physics: bool) -> bool:
	_restore_hazard_checkpoint(old_material, camera, camera_local)
	_finish_hazard_retry(restore_physics)
	return true

func _restore_hazard_checkpoint(old_material: Material, camera: Camera2D, camera_local: Vector2) -> void:
	player.spawn_point = checkpoint_position
	player.respawn()
	safe_position = checkpoint_position
	player.invulnerability = 0
	player.sprite.play("Idle")
	player.sprite.material = old_material
	player.sprite.modulate = Color.WHITE
	player.sprite.show()
	camera.set_as_top_level(false)
	camera.position = camera_local
	camera_drop_offset = 0.0
	camera_drop_zoom = 1.0
	camera_drop_goal = Vector2(0, 1)
	camera.zoom = camera_home_zoom
	camera.reset_smoothing()
	camera.force_update_scroll()

func _dismiss_death_warning(attempt: int) -> void:
	if phase == "death" and death_count == attempt:
		_dismiss_guardian_warning()

func _finish_hazard_retry(restore_physics: bool) -> void:
	_dismiss_guardian_warning()
	player.control_enabled = true
	player.set_physics_process(restore_physics)
	last_liquid_check = player.global_position
	busy = false
	phase = "exploring"

func _repel(guardian: Node2D) -> void:
	in_range = false
	prompt.set_available(false)
	attacking_guardian = guardian
	guardian.face_toward(player.global_position.x)
	guardian.attack()
	attack_windup_left = guardian.attack_windup
	previous_controls = player.control_enabled
	player.control_enabled = false
	player.attack_left = 0
	player.recovering = false
	player.combo_queued = false
	player.jump_buffer = 0
	player.velocity = Vector2.ZERO
	player.facing = signf(guardian.global_position.x - player.global_position.x)
	player._update_sprite_facing()
	player.sprite.play("Idle")

func _apply_guardian_hit() -> void:
	var index: int = guardians.find(attacking_guardian)
	if index >= 0 and not guardian_has_stunned[index]:
		guardian_has_stunned[index] = true
		guardian_warning_visible = true
		guardian_warning_dismiss_at = Time.get_ticks_msec() + WARNING_MIN_DISPLAY_MSEC
		dialogue.present_notice(attacking_guardian.guardian_name, "You shall not pass.")
	if attacking_guardian.has_method("show_attack_impact"):
		attacking_guardian.show_attack_impact()
	player.begin_guardian_block(attacking_guardian.global_position)
	if attacking_guardian.has_method("apply_heavy_knockback"):
		physical_guardian_knockback = true
		stun_left = attacking_guardian.apply_heavy_knockback(player)
		juice.guardian_block(attacking_guardian)
		return
	stun_start = player.global_position
	var away: float = 1.0 if active_index == 1 else -1.0
	# A short grounded slide reads as a deflection; avoid the old floating arc.
	# Recover the last safe platform only when someone bypasses the tier in air.
	stun_target = stun_start + Vector2(away * 24, 0)
	var approach_edge: float = attacking_guardian.position.x + away * (GUARD_DISTANCE + 24)
	stun_target.x = maxf(stun_target.x, approach_edge) if away > 0 else minf(stun_target.x, approach_edge)
	if absf(stun_start.y - safe_position.y) > 24:
		stun_target = safe_position
	stun_left = STUN_DURATION
	juice.guardian_block(attacking_guardian)

func _dismiss_guardian_warning() -> void:
	if guardian_warning_visible:
		guardian_warning_visible = false
		dialogue.dismiss_notice()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("vikram_interact") and not event.is_echo() and try_interact():
		get_viewport().set_input_as_handled()

func try_interact() -> bool:
	if active_index >= guardians.size():
		return try_board_boat()
	if busy or guardian_warning_visible or not guardian_has_stunned[active_index] or not in_range or attack_windup_left > 0 or stun_left > 0 or get_tree().paused:
		return false
	busy = true
	in_range = false
	juice.clear_impact_effects()
	prompt.set_available(false)
	previous_controls = player.control_enabled
	previous_pause = get_tree().paused
	pause_owned = true
	player.control_enabled = false
	player.velocity = Vector2.ZERO
	player.sprite.play("Idle")
	get_tree().paused = true
	phase = "invitation"
	dialogue.present_dialogue(guardians[active_index].guardian_name, "To pass me, first complete my challenge.\n%s, and I will let you through." % CHALLENGES[active_index])
	return true

func try_board_boat() -> bool:
	if not _can_board_boat():
		return false
	var already_aboard := _is_on_boat()
	busy = true
	boat_available = false
	phase = "boarding"
	boat_prompt.set_available(false)
	prompt.set_available(false)
	juice._release_freeze()
	juice.clear_impact_effects()
	player.control_enabled = false
	player.velocity = Vector2.ZERO
	player.attack_left = 0
	player.recovering = false
	player.combo_queued = false
	player.jump_buffer = 0
	boarding_from = player.global_position
	player.facing = -1
	player._update_sprite_facing()
	boat.z_index = player.z_index + 1
	_board_and_depart(already_aboard)
	return true

func _board_and_depart(already_aboard: bool) -> void:
	if not already_aboard:
		player.sprite.play("Jump")
		await create_tween().tween_method(_boarding_step, 0.0, 1.0, 0.65).finished
		atmosphere.boat_landing()
	voyage_passenger_offset = boat.to_local(player.global_position)
	player.sprite.play("Idle")
	phase = "sailing"
	boat.offset = boat_art_offset
	boat.play(&"row_left")
	voyage_from = boat.global_position
	var bank: CollisionPolygon2D = get_node("TerrainCollision/BottomLeftBank")
	var bank_right: float = -INF
	var bank_y: float = INF
	for point: Vector2 in bank.polygon:
		var world_point: Vector2 = bank.to_global(point)
		bank_right = maxf(bank_right, world_point.x)
		bank_y = minf(bank_y, world_point.y)
	var door_x: float = exit_door.global_position.x if exit_door != null else 71.0
	shore_position = Vector2(clampf(door_x + 62, 20, bank_right - 16), bank_y)
	dock_position = Vector2(bank_right + 37, voyage_from.y)
	voyage_duration = clampf(voyage_from.distance_to(dock_position) / 92.0, 3.2, 7.0)
	await create_tween().tween_method(_voyage_step, 0.0, 1.0, voyage_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished
	boat.global_position = dock_position
	atmosphere.boat_splash(0.3)
	boat.rotation = 0
	boat.play(&"idle")
	phase = "disembarking"
	boarding_from = player.global_position
	player.sprite.play("Jump")
	boat.z_index = 0
	await create_tween().tween_method(_disembarking_step, 0.0, 1.0, 0.65).finished
	player.global_position = shore_position
	player.sprite.play("Idle")
	await _open_exit_door()
	phase = "departure_fade"
	var departure: Tween = create_tween().set_parallel(true)
	departure.tween_property(death_cover, "color:a", 1.0, 0.65)
	departure.tween_property(player.sprite, "modulate:a", 0.0, 0.4)
	await departure.finished
	phase = "departed"
	if boat_departed.get_connections().is_empty():
		var journey: Node = JOURNEY.new()
		get_tree().root.add_child(journey)
		journey.return_from_standalone(self)
	else:
		boat_departed.emit()

func _boarding_step(progress: float) -> void:
	player.global_position = boarding_from.lerp(_boat_deck_position(), progress) + Vector2(0, -sin(progress * PI) * 30)
	if progress > 0.55 and player.sprite.animation != "Fall":
		player.sprite.play("Fall")

func _voyage_step(progress: float) -> void:
	var bob: float = 0.0 if juice.reduced_motion() else sin(progress * TAU * 4) * 1.2
	boat.rotation = 0.0 if juice.reduced_motion() else sin(progress * TAU * 3) * 0.02
	boat.global_position = voyage_from.lerp(dock_position, progress) + Vector2(0, bob)
	player.global_position = boat.to_global(voyage_passenger_offset)

func _disembarking_step(progress: float) -> void:
	player.global_position = boarding_from.lerp(shore_position, progress) + Vector2(0, -sin(progress * PI) * 28)
	if progress > 0.55 and player.sprite.animation != "Fall":
		player.sprite.play("Fall")

func _open_exit_door() -> void:
	if exit_door == null:
		return
	phase = "door_opening"
	atmosphere.brighten_door()
	exit_door.speed_scale = 1
	exit_door.play("Open")
	exit_door.get_node("GateSpell").play()
	player.sprite.play("Run")
	var walking: Tween = create_tween()
	walking.tween_property(player, "global_position", Vector2(exit_door.global_position.x, shore_position.y), 0.75)
	walking.parallel().tween_callback(exit_door.get_node("GateStone").play).set_delay(0.12)
	walking.tween_callback(func() -> void: player.sprite.play("Idle"))
	await exit_door.animation_finished
	if walking.is_running():
		await walking.finished
	door_opened = true
	phase = "door_entering"
	_stop_lake_ambience()
	await get_tree().create_timer(0.18).timeout

func _update_lake_ambience() -> void:
	if _lake_ambience_finished or _lake_ambience_started:
		return
	# Entering the lowest walkable tier starts the lake, before the boat ride.
	var lower_floor_y := guardians[2].global_position.y - 48.0
	if player.is_on_floor() and player.global_position.y >= lower_floor_y and player.global_position.y < player.respawn_y:
		_lake_ambience_started = true
		lake_ambience.play()

func _stop_lake_ambience() -> void:
	_lake_ambience_finished = true
	lake_ambience.stop()

func _on_dialogue_finished() -> void:
	if phase == "invitation":
		_open_trial()
	else:
		_resume_level()

func _open_trial() -> void:
	phase = "trial"
	trial_won = false
	trial_guardian_index = active_index
	minigame = TRIALS[active_index].instantiate()
	minigame.show_level_behind = true
	if active_index != 1:
		minigame.pause_level_while_open = false
		minigame.close_behavior = 0
	if active_index == 2:
		minigame.trial_completed.connect(_mark_trial_won)
		minigame.close_requested.connect(_on_trial_closed)
	else:
		minigame.completed.connect(_mark_trial_won)
		minigame.exit_requested.connect(_on_trial_closed)
	ui.add_child(minigame)

func _mark_trial_won() -> void:
	trial_won = true

func _on_trial_closed() -> void:
	if phase != "trial":
		return
	if is_instance_valid(minigame):
		minigame.queue_free()
	minigame = null
	phase = "verdict"
	var index: int = trial_guardian_index if trial_guardian_index >= 0 else active_index
	if index < 0 or index >= guardians.size():
		_resume_level()
		return
	var guardian: Node2D = guardians[index]
	if trial_won:
		guardian.allow_passage()
		active_index = index + 1
		# This location was grounded when the interaction began. Only the
		# character respawns; guardian progress remains on the current level.
		checkpoint_position = player.global_position
		player.spawn_point = checkpoint_position
		phase = "night_cycle"
		await night_cycle.play_cycle(index + 1)
		phase = "verdict"
		dialogue.present_dialogue(guardian.guardian_name, "You have completed my challenge. You may pass.\n" + ("All three trials are complete. The path is yours." if active_index == 3 else "Continue onward. The next guardian awaits."))
	else:
		dialogue.present_dialogue(guardian.guardian_name, "My challenge remains unfinished. The passage stays closed.\nSpeak to me when you are ready to try again.")

func _resume_level() -> void:
	phase = "exploring"
	busy = false
	player.control_enabled = previous_controls
	if pause_owned:
		get_tree().paused = previous_pause
	pause_owned = false

func _exit_tree() -> void:
	if pause_owned:
		get_tree().paused = previous_pause
