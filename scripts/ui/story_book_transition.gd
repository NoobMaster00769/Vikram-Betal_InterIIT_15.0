extends CanvasLayer
## The book can sample the prepared level while its opaque backdrop covers gameplay.
const PAGE := preload("res://scenes/ui/FailurePage.tscn")
const Snapshot := preload("res://scripts/ui/failure_snapshot.gd")

var _page: Control
var _owns_pause := false
var _previous_pause := false
var _hidden_hud: Array[CanvasItem] = []

func reveal_spawn(player: Node2D) -> void:
	_begin()
	for item in get_tree().get_nodes_in_group(Snapshot.HUD_GROUP):
		if item is CanvasItem and item.is_visible_in_tree():
			item.hide()
			_hidden_hud.append(item)
	var viewport := player.get_viewport()
	var bounds := viewport.get_visible_rect()
	var subject := Snapshot.subject_point(player)
	var crop := Snapshot.crop_for(viewport, subject)
	var crop_uv := Rect2((crop.position - bounds.position) / bounds.size, crop.size / bounds.size)
	await _page.play_story_opening(crop_uv, (subject - bounds.position) / bounds.size, _reduced_motion())
	_page.hide()
	_restore_hud()
	# Let the newly revealed spawn register before the starting guide opens.
	await get_tree().create_timer(0.28).timeout
	_finish()

func close_on_victory(photo: Snapshot.Frame) -> void:
	if DisplayServer.get_name() == "headless":
		queue_free()
		return
	_begin()
	await _page.play_story_closing(photo, _reduced_motion())
	_finish()

func _begin() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 105
	_previous_pause = get_tree().paused
	_owns_pause = true
	get_tree().paused = true
	_page = PAGE.instantiate()
	add_child(_page)

func _reduced_motion() -> bool:
	return bool(get_node("/root/Preferences").values.reduced_motion)

func _finish() -> void:
	hide()
	_release_pause()
	queue_free()

func _restore_hud() -> void:
	for item in _hidden_hud:
		if is_instance_valid(item):
			item.show()
	_hidden_hud.clear()

func _release_pause() -> void:
	if _owns_pause:
		get_tree().paused = _previous_pause
		_owns_pause = false

func _input(_event: InputEvent) -> void:
	if _owns_pause:
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	_restore_hud()
	_release_pause()
