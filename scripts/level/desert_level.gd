extends Node2D
signal level_completed
@export var return_to_betal_on_completion: bool = true

const TUTORIAL = preload("res://scripts/level/desert_tutorial_book.gd")
const BOOK_HUD = preload("res://scripts/level/tutorial_book_hud.gd")
const PASSKEY = preload("res://scripts/level/castle_key_book.gd")
const KEYS = preload("res://scripts/level/castle_elemental_keys.gd")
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
var passkey_viewer: Control
var passkey_button: Button
var _tutorial_hud: CanvasLayer

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().snap_2d_transforms_to_pixel = true
	var ground: TileMapLayer = $"Main Layer"
	var bounds := ground.get_used_rect()
	var tile_size := Vector2(ground.tile_set.tile_size)
	player = $Pabuji
	player.fall_limit = (bounds.end.y + 12) * tile_size.y
	camera = Camera2D.new()
	camera.name = "DesertCamera"
	# A 640x360 world view at the project's 1920x1080 design resolution.
	camera.zoom = Vector2(3, 3)
	camera.limit_left = bounds.position.x * int(tile_size.x)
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

func _build_tutorial(layer: CanvasLayer) -> void:
	_tutorial_hud = layer
	var slots := BOOK_HUD.make_row(layer, "DesertHUDIcons")
	var journey := get_tree().root.get_node_or_null("PabujiJourney")
	if journey != null and is_instance_valid(journey.return_encounter) and journey.return_encounter.marvi_castle_completed:
		passkey_viewer = PASSKEY.new()
		layer.add_child(passkey_viewer)
		passkey_viewer.closed.connect(_update_book_icons)
		passkey_button = BOOK_HUD.ICON_BUTTON.new()
		passkey_button.name = "OpenCluePage"
		passkey_button.icon_caption = "Read clue page"
		passkey_button.pressed.connect(open_passkey)
		BOOK_HUD.add_slot(slots, passkey_button)
		BOOK_HUD.add_key_hint(passkey_button, "Tab", "PasskeyShortcutHint")
	else:
		slots.offset_left = -120
	tutorial_button = BOOK_HUD.make_tome_button("Desert travel guide", open_tutorial)
	tutorial_button.name = "OpenDesertTutorial"
	BOOK_HUD.add_slot(slots, tutorial_button)
	tutorial = TUTORIAL.new()
	layer.add_child(tutorial)
	tutorial.preview.configure(player)
	tutorial.closed.connect(_on_tutorial_closed)
	tutorial.open_book()

func open_tutorial() -> void:
	if not tutorial_collected or not _can_open_book():
		return
	_dismount_prompt.set_available(false)
	_mount_prompt.set_available(false)
	tutorial.open_book()
	_update_book_icons()

func open_passkey() -> void:
	if passkey_viewer == null or not _can_open_book():
		return
	var keys: Array[int] = []
	keys.assign(KEYS.Element.values())
	_dismount_prompt.set_available(false)
	_mount_prompt.set_available(false)
	passkey_viewer.present(true, true, keys)
	_update_book_icons()

func _can_open_book() -> bool:
	return not recovering and not completed and not ending.active and not player.dying and not get_tree().paused

func _on_tutorial_closed() -> void:
	if not tutorial_collected:
		BOOK_HUD.fly_tome(self, _tutorial_hud, tutorial_button, func():
			tutorial_collected = true
			_update_book_icons()
		, func(): pass)
	_update_book_icons()

func _update_book_icons() -> void:
	var available := _can_open_book()
	tutorial_button.visible = tutorial_collected and available
	if passkey_button != null:
		passkey_button.visible = available

func _input(event: InputEvent) -> void:
	if passkey_viewer != null and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB and _can_open_book():
		open_passkey()
		get_viewport().set_input_as_handled()

func reset_bandits() -> void:
	for enemy in bandits:
		enemy.reset()

func has_living_mounted_bandits() -> bool:
	for enemy in bandits:
		if is_instance_valid(enemy) and enemy.mounted and not enemy.defeated:
			return true
	return false

func try_interact(rider: CharacterBody2D) -> bool:
	if rider.can_dismount_at_quicksand() or rider.can_mount():
		rider.toggle_mount()
		return true
	return $Lever.try_pull(rider)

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

func recover_player(rider: CharacterBody2D, quicksand_failure: bool = false) -> void:
	recovering = true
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
	rider.respawn()
	rider.sprite.modulate = Color.WHITE
	rider.sprite.play("idle")
	camera.position = (rider.position + Vector2(75, -75)).round()
	camera.reset_smoothing()
	camera.force_update_scroll()
	await get_tree().create_timer(0.1).timeout
	var fade_in := create_tween()
	fade_in.tween_property(death_cover, "color:a", 0.0, 0.48 if quicksand_failure else 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fade_in.finished
	recovering = false

func _unhandled_key_input(event: InputEvent) -> void:
	if completed and not return_to_betal_on_completion and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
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

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	player.position.x = clampf(player.position.x, camera.limit_left + 12, camera.limit_right - 12)
	if not recovering and not ending.active:
		camera.position = (player.position + Vector2(75, -75)).round()
	_update_mount_prompts()
	_update_book_icons()
