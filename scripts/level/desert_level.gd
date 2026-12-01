extends Node2D
signal level_completed
@export var return_to_betal_on_completion: bool = true

const JUICE = preload("res://scripts/level/desert_juice.gd")
const INTERACTION_PROMPT = preload("res://scripts/level/book_interaction_prompt.gd")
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
var _quicksand_notice: CenterContainer
var _quicksand_retry: Button
var ending: Node2D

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
	var spawns := get_node_or_null("EnemySpawns")
	if spawns != null:
		for marker in spawns.get_children():
			if marker.has_method("spawn_enemies"):
				bandits.append_array(marker.spawn_enemies(self))

func reset_bandits() -> void:
	for enemy in bandits:
		enemy.reset()

func try_interact(rider: CharacterBody2D) -> bool:
	if rider.can_dismount_at_quicksand():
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

	_quicksand_retry = Button.new()
	_quicksand_retry.name = &"Retry"
	_quicksand_retry.text = "Retry"
	_quicksand_retry.custom_minimum_size = Vector2(168, 56)
	_quicksand_retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_quicksand_retry.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_quicksand_retry.add_theme_font_override("font", BODY_FONT)
	_quicksand_retry.add_theme_font_size_override("font_size", 30)
	for state: String in ["", "_hover", "_pressed", "_focus"]:
		_quicksand_retry.add_theme_color_override("font" + state + "_color", Color("ffe6be"))
	var button_paper := StyleBoxFlat.new()
	button_paper.bg_color = Color("60352a")
	button_paper.border_color = Color("8d5335")
	button_paper.set_border_width_all(2)
	_quicksand_retry.add_theme_stylebox_override("normal", button_paper)
	_quicksand_retry.add_theme_stylebox_override("disabled", button_paper)
	_quicksand_retry.add_theme_color_override("font_disabled_color", Color("ffe6be"))
	var hover_paper := button_paper.duplicate() as StyleBoxFlat
	hover_paper.bg_color = Color("794333")
	_quicksand_retry.add_theme_stylebox_override("hover", hover_paper)
	_quicksand_retry.add_theme_stylebox_override("pressed", button_paper)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("9c6040")
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(5)
	_quicksand_retry.add_theme_stylebox_override("focus", focus)
	column.add_child(_quicksand_retry)

func recover_player(rider: CharacterBody2D, quicksand_failure: bool = false) -> void:
	recovering = true
	if quicksand_failure:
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

func _process(_delta: float) -> void:
	var can_dismount: bool = player.can_dismount_at_quicksand()
	_dismount_prompt.set_available(can_dismount)
	if can_dismount:
		_dismount_prompt.follow_world(player, Vector2(0,-62))

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	player.position.x = clampf(player.position.x, camera.limit_left + 12, camera.limit_right - 12)
	if not recovering and not ending.active:
		camera.position = (player.position + Vector2(75, -75)).round()
