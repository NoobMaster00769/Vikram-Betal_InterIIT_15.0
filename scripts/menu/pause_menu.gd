extends CanvasLayer
## One pause owner across every playable tale. Story overlays keep their own input.
const NAVIGATION := preload("res://scripts/menu/journey_navigation.gd")
const MENU_PATH := NAVIGATION.MENU_PATH
const BOOK := preload(MENU_PATH)
const DEBUG_BOSS_ARENA := "res://scenes/levels/JungleBossTest.tscn"
const DEBUG_BOSS_SHORTCUT := &"debug_boss_arena"
const PLAYABLE := [
	"res://vikram_main_level.tscn", "res://Levels/vikram_main_level.tscn",
	"res://Levels/Castle_Level.tscn", "res://Levels/desert_level.tscn",
	"res://Levels/hell_level.tscn", "res://scenes/levels/JungleBossTest.tscn",
	"res://scenes/levels/JungleBossArena.tscn",
]
var menu: Control
var previous_focus: Control
var previous_pause := false
var paused_minigame: Control
var minigame_process_mode: Node.ProcessMode
var paused_audio: Array[AudioStreamPlayer] = []
var return_sound := AudioStreamPlayer.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	add_child(return_sound)
	set_process(OS.is_debug_build())
	if OS.is_debug_build():
		InputMap.add_action(DEBUG_BOSS_SHORTCUT)
		var key := InputEventKey.new()
		key.keycode = KEY_F3
		InputMap.action_add_event(DEBUG_BOSS_SHORTCUT, key)

func _process(_delta: float) -> void:
	# Modal overlays can consume key events before they reach this autoload.
	if Input.is_action_just_pressed(DEBUG_BOSS_SHORTCUT, true):
		_open_debug_boss.call_deferred()

func _input(event: InputEvent) -> void:
	if FailureController.owns_gameplay() or is_instance_valid(menu) or not (event.is_action_pressed("pause_game") or (event is InputEventKey and event.is_action_pressed("ui_cancel"))) or event.is_echo():
		return
	for game in get_tree().get_nodes_in_group("pausable_minigame"):
		if game.is_visible_in_tree() and game.can_process():
			get_viewport().set_input_as_handled()
			open(game)
			return

func _open_debug_boss() -> void:
	var result := NAVIGATION.change_journey(get_tree(), DEBUG_BOSS_ARENA)
	if result != OK:
		push_error("Could not open the debug boss arena: " + error_string(result))
		return
	resume()
	get_tree().paused = false

func _unhandled_input(event: InputEvent) -> void:
	if FailureController.owns_gameplay() or is_instance_valid(menu) or not (event.is_action_pressed("pause_game") or (event is InputEventKey and event.is_action_pressed("ui_cancel"))) or event.is_echo():
		return
	var scene := get_tree().current_scene
	# Do not steal Escape from puzzles, questions, or cinematics that own a pause.
	if get_tree().paused or scene == null or scene.scene_file_path not in PLAYABLE:
		return
	get_viewport().set_input_as_handled()
	open()

func open(game: Control = null) -> void:
	if FailureController.owns_gameplay() or is_instance_valid(menu) or (get_tree().paused and game == null):
		return
	var current := get_tree().current_scene
	if FailureController.enabled and current != null and current.has_method("blocks_pause_for_judgment") and current.blocks_pause_for_judgment():
		return
	_input_devices.stop_haptics()
	previous_pause = get_tree().paused
	previous_focus = get_viewport().gui_get_focus_owner()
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
	if is_instance_valid(previous_focus) and previous_focus.is_inside_tree():
		previous_focus.grab_focus()

func _return_to_menu() -> void:
	# Defer disposal until the pressed button's signal has finished dispatching.
	_leave_journey.call_deferred()

func _leave_journey() -> void:
	if not is_instance_valid(menu):
		return
	var result := NAVIGATION.return_to_menu(get_tree())
	if result != OK:
		push_error("Could not return to the main menu: " + error_string(result))
		return
	# The pause book is about to be freed, so play the cue on the autoload.
	return_sound.stream = menu.paper_sound.stream
	return_sound.volume_db = -8.0
	preload("res://scripts/combat_audio.gd").refresh_route(return_sound)
	return_sound.play()
	resume()
	get_tree().paused = false

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
