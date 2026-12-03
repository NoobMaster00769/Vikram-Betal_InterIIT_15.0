extends Node
## Keep the pointer available for screens and controls layered over gameplay.

const QUILL := preload("res://assets/menu/cursor_quill.svg")
const TILT_FRAMES := [
	QUILL,
	preload("res://assets/menu/cursor_tilt/01.svg"),
	preload("res://assets/menu/cursor_tilt/02.svg"),
	preload("res://assets/menu/cursor_tilt/03.svg"),
	preload("res://assets/menu/cursor_tilt/04.svg"),
	preload("res://assets/menu/cursor_tilt/05.svg"),
	preload("res://assets/menu/cursor_tilt/06.svg"),
	preload("res://assets/menu/cursor_tilt/07.svg"),
	preload("res://assets/menu/cursor_tilt/08.svg"),
]
const HOTSPOT := Vector2(2, 2)
var applied_arrow: Texture2D
var applied_hover: Texture2D
var active_cutscene: Node
var cutscene_generation: int = -1
var cutscene_mouse_moved := false
var cinematic_mouse_origin := Vector2.ZERO

func hide_for_cutscene() -> void:
	cutscene_mouse_moved = false
	cinematic_mouse_origin = get_viewport().get_mouse_position()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative.length_squared() > 0.0 and event.position.distance_to(cinematic_mouse_origin) > 2.0:
		cutscene_mouse_moved = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.set_custom_mouse_cursor(QUILL, Input.CURSOR_ARROW, HOTSPOT)
	Input.set_custom_mouse_cursor(QUILL, Input.CURSOR_POINTING_HAND, HOTSPOT)
	Input.set_custom_mouse_cursor(QUILL, Input.CURSOR_CAN_DROP, HOTSPOT)
	Input.set_custom_mouse_cursor(QUILL, Input.CURSOR_DRAG, HOTSPOT)
	applied_arrow = QUILL
	applied_hover = QUILL

func _process(delta: float) -> void:
	var cinematic: Node = null
	for node in get_tree().get_nodes_in_group("cursor_cutscene"):
		if (node is CanvasLayer and node.visible and node.playing) or (node is Node2D and node.is_visible_in_tree()):
			cinematic = node
			break
	var generation := int(cinematic.get("generation")) if cinematic is CanvasLayer else 0
	if cinematic != active_cutscene or generation != cutscene_generation:
		active_cutscene = cinematic
		cutscene_generation = generation
		hide_for_cutscene()
	var visible := cutscene_mouse_moved if cinematic != null else _show_cursor()
	var mode := Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
	_update_hover(delta, mode == Input.MOUSE_MODE_VISIBLE)

func _update_hover(delta: float, visible: bool) -> void:
	var interactive := visible and _is_interactive(get_viewport().gui_get_hovered_control())
	var texture := _advance_tilt(delta, interactive)
	# Update hardware cursors only when their frame changes. The tip never moves.
	if texture != applied_hover:
		Input.set_custom_mouse_cursor(texture, Input.CURSOR_POINTING_HAND, HOTSPOT)
		Input.set_custom_mouse_cursor(texture, Input.CURSOR_CAN_DROP, HOTSPOT)
		applied_hover = texture
	var arrow: Texture2D = texture
	if arrow != applied_arrow:
		Input.set_custom_mouse_cursor(arrow, Input.CURSOR_ARROW, HOTSPOT)
		applied_arrow = arrow

func _advance_tilt(_delta: float, interactive: bool) -> Texture2D:
	# Snap to the full tilt or resting pose on the first hover update.
	return TILT_FRAMES[-1] if interactive else QUILL

func _is_interactive(control: Control) -> bool:
	# Decorative children can be hovered instead of the button containing them.
	while control != null:
		if control is BaseButton:
			return not control.disabled
		if control is Slider:
			return control.editable
		if control.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND:
			return true
		if control.mouse_filter == Control.MOUSE_FILTER_STOP:
			return false
		control = control.get_parent_control()
	return false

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
	if _input_devices.controller_active:
		return false
	# The HUD remains usable without keeping the pointer over the game world.
	var hovered := get_viewport().gui_get_hovered_control()
	return _is_interactive(hovered)

func _exit_tree() -> void:
	# Release native cursor textures while the rendering server is still alive.
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND, Input.CURSOR_CAN_DROP, Input.CURSOR_DRAG]:
		Input.set_custom_mouse_cursor(null, shape)
	applied_arrow = null
	applied_hover = null

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
