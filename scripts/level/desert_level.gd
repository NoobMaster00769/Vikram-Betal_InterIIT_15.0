extends Node2D
signal level_completed

const JUICE = preload("res://scripts/level/desert_juice.gd")
var player: CharacterBody2D
var camera: Camera2D
var completed: bool = false
var finish_x: float
var death_cover: ColorRect
var recovering: bool = false
var juice: Node2D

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
	_build_finish(Vector2(finish_x, -6 * tile_size.y))
	_build_transition()
	juice = JUICE.new()
	juice.name = "DesertJuice"
	add_child(juice)

func _build_finish(at: Vector2) -> void:
	var marker := Node2D.new()
	marker.name = "Finish"
	marker.position = at
	add_child(marker)
	var pole := Line2D.new()
	pole.width = 2
	pole.default_color = Color("f5dfac")
	pole.points = PackedVector2Array([Vector2.ZERO, Vector2(0, -64)])
	marker.add_child(pole)
	var flag := Polygon2D.new()
	flag.polygon = PackedVector2Array([Vector2(0, -64), Vector2(30, -56), Vector2(0, -44)])
	flag.color = Color("ee8b29")
	marker.add_child(flag)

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

func recover_player(rider: CharacterBody2D) -> void:
	recovering = true
	# Keep the impact visible before covering the checkpoint reset.
	rider.sprite.modulate = Color("ffd9b0")
	var reaction := create_tween()
	reaction.tween_property(rider.sprite, "modulate", Color(0.5, 0.4, 0.33, 0.6), 0.24)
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
	fade_in.tween_property(death_cover, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
	await fade_in.finished
	recovering = false

func _unhandled_key_input(event: InputEvent) -> void:
	if completed and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		get_tree().reload_current_scene()

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	player.position.x = clampf(player.position.x, camera.limit_left + 12, camera.limit_right - 12)
	if not recovering:
		camera.position = (player.position + Vector2(75, -75)).round()
	if not completed and not player.dying and player.position.x >= finish_x and player.is_on_floor():
		completed = true
		player.control_enabled = false
		level_completed.emit()
