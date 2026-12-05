extends Node2D
signal level_completed
@export var return_to_betal_on_completion: bool = true
@export_range(0, 4, 1) var camera_left_inset_tiles: int = 1

const TUTORIAL = preload("res://scripts/level/desert_tutorial_book.gd")
const BOOK_HUD = preload("res://scripts/level/tutorial_book_hud.gd")
const JUICE = preload("res://scripts/level/desert_juice.gd")
const INTERACTION_PROMPT = preload("res://scripts/level/book_interaction_prompt.gd")
const PAPER_TEXT_BUTTON = preload("res://scripts/level/paper_text_button.gd")
const FAILURE_PAPER = preload("res://addons/Super Asset Bundle #2 - Adventure Time v1.5/Paper Pack/Sprites/Paper/2.png")
const TITLE_FONT = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const BODY_FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const PAPER_INK := Color("302735")
var player: CharacterBody2D
var camera: Camera2D
var completed: bool = false
var finish_x: float
var death_cover: ColorRect
var recovering: bool = false
var juice: Node2D
var bandits: Array[CharacterBody2D] = []
var health_hud: Control
var _dismount_prompt: Control
var _mount_prompt: Control
var _quicksand_notice: CenterContainer
var _rescue_failure_note: Label
var _quicksand_retry: Button
var ending: Node2D
var tutorial: Control
var tutorial_button: Button
var tutorial_collected := false
var _tutorial_hud: CanvasLayer
var background_music := preload("res://scripts/level/desert_background_music.gd").new()
var quicksand_look_ahead := Vector2.ZERO
@onready var quicksand_checkpoint: Marker2D = $QuicksandCheckpoint
@onready var long_water_landing: Marker2D = $LongWaterLanding

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().snap_2d_transforms_to_pixel = true
	# Follow Pabuji after his movement on the same physics tick.
	process_physics_priority = 100
	var ground: TileMapLayer = $"Main Layer"
	var bounds := ground.get_used_rect()
	var tile_size := Vector2(ground.tile_set.tile_size)
	player = $Pabuji
	player.fall_limit = (bounds.end.y + 12) * tile_size.y
	camera = Camera2D.new()
	camera.name = "DesertCamera"
	# A 640x360 world view at the project's 1920x1080 design resolution.
	camera.zoom = Vector2(3, 3)
	# Keep the starting bank's vertical edge outside the camera view.
	camera.limit_left = (bounds.position.x + camera_left_inset_tiles) * int(tile_size.x)
	camera.limit_right = bounds.end.x * int(tile_size.x)
	camera.position = player.position + Vector2(75, -75)
	add_child(camera)
	camera.make_current()
	finish_x = (bounds.end.x - 5) * tile_size.x
	ending = $DesertEnding
	ending.finished.connect(_complete_ending)
	_build_transition()
	juice = JUICE.new()
	juice.name = "DesertJuice"
	add_child(juice)
	_build_combat()
	var scarecrow := preload("res://scripts/level/desert_scarecrow.gd")
	scarecrow.replace_tiles($Background, 3, juice.scarecrow_hay)
	scarecrow.replace_tiles($Decoration, 0, juice.scarecrow_hay)
	var statue := preload("res://scripts/level/desert_breakable_statue.gd")
	statue.replace_tiles($Background, 3)
	statue.replace_tiles($Decoration, 0)
	add_child(background_music)

func _build_combat() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "PabujiHUD"
	hud_layer.layer = 10
	add_child(hud_layer)
	health_hud = preload("res://scripts/level/desert_health_hud.gd").new()
	health_hud.name = "HealthBar"
	health_hud.player = player
	hud_layer.add_child(health_hud)
	_dismount_prompt = INTERACTION_PROMPT.new()
	hud_layer.add_child(_dismount_prompt)
	_dismount_prompt.name = &"QuicksandDismountPrompt"
	_dismount_prompt.set_caption("Dismount")
	_mount_prompt = INTERACTION_PROMPT.new()
	hud_layer.add_child(_mount_prompt)
	_mount_prompt.name = &"MountPrompt"
	_mount_prompt.set_caption("Mount")
	var spawns := get_node_or_null("EnemySpawns")
	if spawns != null:
		for marker in spawns.get_children():
			if marker.has_method("spawn_enemies"):
				bandits.append_array(marker.spawn_enemies(self))
	_build_tutorial(hud_layer)
	for item: Control in [health_hud, _dismount_prompt, _mount_prompt, tutorial_button]:
		item.add_to_group("failure_capture_exclusion")

func _build_tutorial(layer: CanvasLayer) -> void:
	_tutorial_hud = layer
	var slots := BOOK_HUD.make_row(layer, "DesertHUDIcons")
	slots.offset_left = -120
	tutorial_button = BOOK_HUD.make_tome_button("Desert travel guide", open_tutorial)
	tutorial_button.name = "OpenDesertTutorial"
	BOOK_HUD.add_slot(slots, tutorial_button)
	tutorial = TUTORIAL.new()
	layer.add_child(tutorial)
	tutorial.preview.configure(self)
	tutorial.closed.connect(_on_tutorial_closed)
	tutorial.open_book()

func open_tutorial() -> void:
	if not tutorial_collected or tutorial_button.flying_to_slot or not _can_open_book():
		return
	_dismount_prompt.set_available(false)
	_mount_prompt.set_available(false)
	tutorial.open_book()
	_update_book_icons()

func _can_open_book() -> bool:
	return not recovering and not completed and not ending.active and not player.dying and not get_tree().paused

func _on_tutorial_closed() -> void:
	BOOK_HUD.fly_tome(self, _tutorial_hud, tutorial_button, func():
		tutorial_collected = true
		_update_book_icons()
	, func(): pass)

func _update_book_icons() -> void:
	var available := _can_open_book()
	tutorial_button.visible = tutorial_collected and not tutorial_button.flying_to_slot and available

func reset_bandits() -> void:
	for enemy in bandits:
		enemy.reset()

func has_living_mounted_bandits() -> bool:
	for enemy in bandits:
		if is_instance_valid(enemy) and enemy.mounted and not enemy.defeated:
			return true
	return false

func try_interact(rider: CharacterBody2D) -> bool:
	if $Lever.can_interact(rider):
		return true
	if rider.can_dismount_at_quicksand() or rider.can_mount():
		rider.toggle_mount()
		return true
	return false

func _complete_ending() -> void:
	if completed:
		return
	completed = true
	player.control_enabled = false
	level_completed.emit()
	if return_to_betal_on_completion:
		await get_tree().create_timer(0.35).timeout
		var fade := create_tween()
		fade.tween_property(death_cover,"color:a",1.0,0.4)
		await fade.finished
		var journey := get_tree().root.get_node_or_null("PabujiJourney")
		if journey == null:
			journey = preload("res://scripts/level/pabuji_journey.gd").new()
			journey.name = "PabujiJourney"
			get_tree().root.add_child(journey)
		journey.return_from_desert(self)

func _build_transition() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DeathTransition"
	layer.layer = 20
	add_child(layer)
	death_cover = ColorRect.new()
	death_cover.name = "Fade"
	death_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	death_cover.color = Color(0.055, 0.035, 0.025, 0)
	death_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(death_cover)
	_build_quicksand_notice(layer)

func _build_quicksand_notice(layer: CanvasLayer) -> void:
	_quicksand_notice = CenterContainer.new()
	_quicksand_notice.name = &"QuicksandFailure"
	_quicksand_notice.add_to_group("cursor_overlay")
	_quicksand_notice.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(_quicksand_notice)
	_quicksand_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quicksand_notice.hide()

	var card := Control.new()
	card.custom_minimum_size = Vector2(864, 414)
	_quicksand_notice.add_child(card)
	var paper := TextureRect.new()
	var texture := AtlasTexture.new()
	texture.atlas = FAILURE_PAPER
	texture.region = Rect2(60, 40, 332, 160)
	paper.texture = texture
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 18)
	card.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 66
	column.offset_right = -52
	column.offset_top = 52
	column.offset_bottom = -44

	var title := Label.new()
	title.text = "Too Late"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_font_size_override("font_size", 68)
	title.add_theme_color_override("font_color", PAPER_INK)
	column.add_child(title)

	var note := Label.new()
	note.text = "Your horse got stuck in the quicksand.\nThe bandits escaped with the cattle."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_override("font", BODY_FONT)
	note.add_theme_font_size_override("font_size", 32)
	note.add_theme_color_override("font_color", PAPER_INK)
	column.add_child(note)
	_rescue_failure_note = note

	_quicksand_retry = PAPER_TEXT_BUTTON.new()
	_quicksand_retry.name = &"Retry"
	_quicksand_retry.text = "Retry"
	_quicksand_retry.custom_minimum_size = Vector2(200, 50)
	_quicksand_retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_quicksand_retry.add_theme_color_override("font_disabled_color", Color("80684f"))
	column.add_child(_quicksand_retry)

func recover_player(rider: CharacterBody2D, quicksand_failure: bool = false, fell_off_trail: bool = false) -> bool:
	recovering = true
	var kind := &"desert_combat"
	if quicksand_failure:
		kind = &"desert_quicksand" if rider.horse_trapped else &"desert_rescue"
	elif fell_off_trail:
		kind = &"desert_fall"
	var subject: Node2D = rider
	if quicksand_failure and is_instance_valid(rider.trapped_horse) and rider.trapped_horse.visible:
		var snapshot := FailureController.Snapshot
		if snapshot.readable(get_viewport(), snapshot.subject_point(rider.trapped_horse)):
			subject = rider.trapped_horse
	var book_pose := -1 if quicksand_failure or fell_off_trail else maxi(0, rider.sprite.sprite_frames.get_frame_count(&"death") - 2)
	var result := FailureController.request(self, kind, subject, &"Pabuji",
		_retry_desert.bind(rider), Callable(), fell_off_trail, _play_failure.bind(rider, quicksand_failure, fell_off_trail), book_pose)
	if result == FailureController.Result.ACCEPTED:
		var outcome: StringName = await FailureController.active.completed
		return outcome == &"retry"
	if result == FailureController.Result.ALREADY_HANDLED:
		return false
	if quicksand_failure:
		_rescue_failure_note.text = "The bandits escaped with the cattle."
		if rider.horse_trapped:
			_rescue_failure_note.text = "Your horse got stuck in the quicksand.\n" + _rescue_failure_note.text
		_quicksand_notice.modulate.a = 0.0
		_quicksand_retry.disabled = true
		_quicksand_notice.show()
		var reveal := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		reveal.tween_property(death_cover, "color:a", 0.86, 0.44)
		reveal.tween_property(_quicksand_notice, "modulate:a", 1.0, 0.38).set_delay(0.12)
		await reveal.finished
		_quicksand_retry.disabled = false
		_quicksand_retry.grab_focus()
		await _quicksand_retry.pressed
		_quicksand_retry.disabled = true
		var dismiss := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		dismiss.tween_property(_quicksand_notice, "modulate:a", 0.0, 0.28)
		dismiss.tween_property(death_cover, "color:a", 1.0, 0.38)
		await dismiss.finished
		_quicksand_notice.hide()
	else:
		# Keep the impact visible before covering the checkpoint reset.
		rider.sprite.modulate = Color("ffd9b0")
		var reaction := create_tween()
		var death_duration: float = float(rider.sprite.sprite_frames.get_frame_count("death")) / rider.sprite.sprite_frames.get_animation_speed("death")
		reaction.tween_property(rider.sprite, "modulate", Color(0.75,0.65,0.55,1), death_duration)
		await reaction.finished
		var fade_out := create_tween()
		fade_out.tween_property(death_cover, "color:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
		await fade_out.finished
	_reset_rider(rider)
	await get_tree().create_timer(0.1).timeout
	var fade_in := create_tween()
	fade_in.tween_property(death_cover, "color:a", 0.0, 0.48 if quicksand_failure else 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fade_in.finished
	recovering = false
	return true

func _play_failure(rider: CharacterBody2D, quicksand_failure: bool, fell_off_trail: bool) -> void:
	if quicksand_failure and rider.horse_trapped and is_instance_valid(rider.trapped_horse) and rider.trapped_horse.visible:
		var horse: AnimatedSprite2D = rider.trapped_horse
		FailureController.play_death_drop(horse, horse, &"idle", 28.0)
	elif fell_off_trail:
		FailureController.play_death_drop(rider, rider.sprite, &"raise" if rider.mounted else &"fall", 100.0)
	else:
		FailureController.play_death_sprite(rider.sprite, &"idle" if quicksand_failure else &"death")

func _retry_desert(rider: CharacterBody2D) -> bool:
	_reset_rider(rider)
	rider.finish_death_recovery()
	recovering = false
	_update_mount_prompts()
	_update_book_icons()
	return true

func _reset_rider(rider: CharacterBody2D) -> void:
	rider.respawn()
	if rider.spawn_point == quicksand_checkpoint.global_position:
		rider.facing = 1.0
		rider.sprite.flip_h = false
	rider.sprite.modulate = Color.WHITE
	rider.sprite.play("idle")
	sync_respawn_camera()

func sync_respawn_camera() -> void:
	quicksand_look_ahead = Vector2.ZERO
	camera.position = (player.position + Vector2(75, -75)).round()
	camera.reset_smoothing()
	camera.force_update_scroll()

func _unhandled_key_input(event: InputEvent) -> void:
	if completed and not return_to_betal_on_completion and event.is_action_pressed("puzzle_retry") and not event.is_echo():
		get_tree().reload_current_scene()

func _update_mount_prompts() -> void:
	var can_dismount: bool = player.can_dismount_at_quicksand()
	_dismount_prompt.set_available(can_dismount)
	if can_dismount:
		_dismount_prompt.follow_world(player, Vector2(0,-62))
	var can_mount: bool = player.can_mount()
	_mount_prompt.set_available(can_mount)
	if can_mount:
		_mount_prompt.follow_world(player.trapped_horse, Vector2(0,-30))

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	player.position.x = clampf(player.position.x, camera.limit_left + 12, camera.limit_right - 12)
	if not recovering and not ending.active:
		var checkpoint := quicksand_checkpoint.global_position
		var feet: Vector2 = player.global_position
		if not player.dying and player.is_on_floor() and feet.x >= checkpoint.x and feet.y >= checkpoint.y:
			player.spawn_point = checkpoint
		_update_trail_camera(delta)
	_update_mount_prompts()
	_update_book_icons()

func _update_trail_camera(delta: float) -> void:
	var follow_position := player.position + Vector2(75, -75)
	var near_bank: float = $LongWater.position.x
	var landing := long_water_landing.position
	var approach := smoothstep(near_bank - 204.0, near_bank - 58.0, player.position.x)
	var crossing := 1.0 - smoothstep(landing.x, landing.x + 160.0, player.position.x)
	var half_view_height := get_viewport_rect().size.y / (2.0 * camera.zoom.y)
	var reveal_y := clampf(landing.y + 42.0 - follow_position.y - half_view_height, 0.0, 120.0)
	var target_offset := Vector2(45.0, reveal_y) * approach * crossing
	quicksand_look_ahead = quicksand_look_ahead.lerp(target_offset, 1.0 - exp(-5.0 * delta))
	camera.position = (follow_position + quicksand_look_ahead).round()
