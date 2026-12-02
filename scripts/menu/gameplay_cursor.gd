extends Node
## Keep the pointer available for screens and controls layered over gameplay.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	var mode := Input.MOUSE_MODE_VISIBLE if _show_cursor() else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode

func _show_cursor() -> bool:
	var tree := get_tree()
	var scene := tree.current_scene
	if scene == null or tree.paused:
		return true
	if scene.scene_file_path not in PauseMenu.PLAYABLE and scene.scene_file_path != "res://scenes/levels/Level2_Marvi.tscn":
		return true
	for overlay in tree.get_nodes_in_group("cursor_overlay"):
		if overlay is CanvasLayer:
			if overlay.visible:
				return true
		elif overlay.is_visible_in_tree():
			return true
	for minigame in tree.get_nodes_in_group("pausable_minigame"):
		if minigame.is_visible_in_tree():
			return true
	# The HUD remains usable without keeping the pointer over the game world.
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered is BaseButton
