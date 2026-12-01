extends CanvasLayer
## One pause owner across every playable tale. Story overlays keep their own input.
const BOOK := preload("res://scripts/menu/main_menu.gd")
const MENU_PATH := "res://scenes/menu/MainMenu.tscn"
const PLAYABLE := [
	"res://vikram_main_level.tscn", "res://Levels/vikram_main_level.tscn",
	"res://Levels/Castle_Level.tscn", "res://Levels/desert_level.tscn",
	"res://Levels/hell_level.tscn", "res://scenes/levels/JungleBossTest.tscn",
	"res://scenes/levels/JungleBossArena.tscn",
]
var menu: Control
var previous_focus: Control
var previous_mouse_mode := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(menu) or not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	var scene := get_tree().current_scene
	# Do not steal Escape from puzzles, questions, or cinematics that own a pause.
	if get_tree().paused or scene == null or scene.scene_file_path not in PLAYABLE:
		return
	get_viewport().set_input_as_handled()
	open()

func open() -> void:
	if is_instance_valid(menu) or get_tree().paused:
		return
	previous_focus = get_viewport().gui_get_focus_owner()
	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	menu = BOOK.new()
	menu.name = "PauseBook"
	menu.pause_mode = true
	var scene := get_tree().current_scene
	if scene != null:
		match scene.scene_file_path:
			"res://Levels/Castle_Level.tscn": menu.controls_tale = "Marvi"
			"res://Levels/desert_level.tscn": menu.controls_tale = "Pabuji"
			"res://Levels/hell_level.tscn": menu.controls_tale = "Nachiketa"
	menu.resume_requested.connect(resume)
	menu.main_menu_requested.connect(_return_to_menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu)

func resume() -> void:
	if not is_instance_valid(menu):
		return
	remove_child(menu)
	menu.queue_free()
	menu = null
	get_tree().paused = false
	Input.mouse_mode = previous_mouse_mode
	if is_instance_valid(previous_focus) and previous_focus.is_inside_tree():
		previous_focus.grab_focus()

func _return_to_menu() -> void:
	# Defer disposal until the pressed button's signal has finished dispatching.
	_leave_journey.call_deferred()

func _leave_journey() -> void:
	var result := get_tree().change_scene_to_file(MENU_PATH)
	if result != OK:
		push_error("Could not return to the main menu: " + error_string(result))
		return
	# Tale coordinators own detached forest scenes and must release them too.
	for node in get_tree().root.get_children():
		var script := node.get_script() as Script
		if script != null and script.resource_path in [
			"res://scripts/level/marvi_journey.gd",
			"res://scripts/level/pabuji_journey.gd",
			"res://scripts/level/nachiketa_journey.gd",
		]:
			node.queue_free()
	resume()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
