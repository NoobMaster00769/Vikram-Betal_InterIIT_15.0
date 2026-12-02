extends CanvasLayer
## One pause owner across every playable tale. Story overlays keep their own input.
const MENU_PATH := "res://scenes/menu/MainMenu.tscn"
const BOOK := preload(MENU_PATH)
const PLAYABLE := [
	"res://vikram_main_level.tscn", "res://Levels/vikram_main_level.tscn",
	"res://Levels/Castle_Level.tscn", "res://Levels/desert_level.tscn",
	"res://Levels/hell_level.tscn", "res://scenes/levels/JungleBossTest.tscn",
	"res://scenes/levels/JungleBossArena.tscn",
]
var menu: Control
var previous_focus: Control
var previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
var previous_pause := false
var paused_minigame: Control
var minigame_process_mode: Node.ProcessMode
var paused_audio: Array[AudioStreamPlayer] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90

func _input(event: InputEvent) -> void:
	if is_instance_valid(menu) or not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	for game in get_tree().get_nodes_in_group("pausable_minigame"):
		if game.is_visible_in_tree() and game.can_process():
			get_viewport().set_input_as_handled()
			open(game)
			return

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(menu) or not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	var scene := get_tree().current_scene
	# Do not steal Escape from puzzles, questions, or cinematics that own a pause.
	if get_tree().paused or scene == null or scene.scene_file_path not in PLAYABLE:
		return
	get_viewport().set_input_as_handled()
	open()

func open(game: Control = null) -> void:
	if is_instance_valid(menu) or (get_tree().paused and game == null):
		return
	previous_pause = get_tree().paused
	previous_focus = get_viewport().gui_get_focus_owner()
	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	paused_minigame = game
	if game != null:
		minigame_process_mode = game.process_mode
		for player in game.find_children("*", "AudioStreamPlayer", true, false):
			if player.playing and not player.stream_paused:
				paused_audio.append(player)
				player.stream_paused = true
		game.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = true
	menu = BOOK.instantiate()
	menu.name = "PauseBook"
	menu.pause_mode = true
	if game != null:
		menu.controls_tale = "Nachiketa"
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
	get_tree().paused = previous_pause
	if is_instance_valid(paused_minigame):
		paused_minigame.process_mode = minigame_process_mode
	paused_minigame = null
	for player in paused_audio:
		if is_instance_valid(player):
			player.stream_paused = false
	paused_audio.clear()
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
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
