extends Node
## One source of truth for device ownership, prompts, focus and bounded rumble.
signal device_changed
signal controllers_changed
signal haptic_played(cue: String, weak: float, strong: float, duration: float)

var controller_active := false
var active_device := -1
var prompt_revision := 0
var _texts: Array[WeakRef] = []
var _prompt_cache: Dictionary = {}
var _rumble_until := 0
var _rumble_priority := 0
var _notice: Label
var _notice_time := 0.0
var _focus_clock := 0.0
var _navigation_stick := Vector2.ZERO
var _navigation_action: StringName = &""
var _navigation_repeat := 0.0
const BUTTONS := {"vikram_jump": JOY_BUTTON_A, "vikram_attack": JOY_BUTTON_X,
	"vikram_interact": JOY_BUTTON_Y, "player_dash": JOY_BUTTON_RIGHT_SHOULDER,
	"player_sneak": JOY_BUTTON_LEFT_STICK, "tutorial_book": JOY_BUTTON_LEFT_SHOULDER,
	"clue_book": JOY_BUTTON_RIGHT_SHOULDER, "pause_game": JOY_BUTTON_START,
	"puzzle_reverse": JOY_BUTTON_X, "puzzle_retry": JOY_BUTTON_Y,
	"puzzle_rules": JOY_BUTTON_RIGHT_STICK, "puzzle_undo": JOY_BUTTON_X}
const UI_BUTTONS := {"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B,
	"ui_left": JOY_BUTTON_DPAD_LEFT, "ui_right": JOY_BUTTON_DPAD_RIGHT,
	"ui_up": JOY_BUTTON_DPAD_UP, "ui_down": JOY_BUTTON_DPAD_DOWN,
	"ui_focus_next": JOY_BUTTON_RIGHT_SHOULDER, "ui_focus_prev": JOY_BUTTON_LEFT_SHOULDER}
const RHYTHM_BUTTONS := [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER]
const CUTSCENE_TRIGGER_THRESHOLD := 0.5
const CUES := { # weak, strong, seconds, priority
	"focus": [0.09, 0.0, 0.025, 0], "select": [0.19, 0.06, 0.045, 1],
	"jump": [0.12, 0.03, 0.055, 1], "land": [0.12, 0.22, 0.09, 2],
	"dash": [0.6, 0.35, 0.12, 2], "swing": [0.9, 0.65, 0.15, 2],
	"hit": [1.0, 0.9, 0.20, 3], "hurt": [0.85, 1.0, 0.32, 5],
	"desert_hurt": [0.35, 0.55, 0.13, 5],
	"parry": [1.0, 0.75, 0.18, 4], "death": [1.0, 1.0, 0.75, 6],
	"key_seated": [0.25, 0.12, 0.09, 3], "lock_unlock": [0.45, 0.45, 0.3, 5],
	"success": [0.38, 0.24, 0.18, 4], "error": [0.12, 0.32, 0.13, 3],
	"note": [0.13, 0.02, 0.035, 1], "mount": [0.18, 0.25, 0.12, 2]}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	for action in BUTTONS:
		if not InputMap.has_action(action): InputMap.add_action(action)
	_add_key("player_dash", KEY_SHIFT)
	_add_key("player_sneak", KEY_SHIFT)
	_add_key("tutorial_book", KEY_ALT)
	_add_key("clue_book", KEY_TAB)
	_add_key("puzzle_reverse", KEY_Q)
	_add_key("puzzle_retry", KEY_R)
	_add_key("puzzle_rules", KEY_F1)
	_add_key("puzzle_undo", KEY_BACKSPACE)
	InputMap.add_action("cutscene_fast_forward")
	_add_key("cutscene_fast_forward", KEY_SPACE)
	Input.joy_connection_changed.connect(_connection_changed)
	Preferences.changed.connect(_preferences_changed)
	get_tree().node_added.connect(_node_added)
	get_viewport().gui_focus_changed.connect(func(_control: Control): pulse("focus"))
	get_tree().root.focus_exited.connect(_window_unfocused)
	_resolve_device()
	_register_tree(get_tree().root)
	var overlay := CanvasLayer.new()
	overlay.layer = 110
	add_child(overlay)
	_notice = Label.new()
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_notice.position = Vector2(24, 28)
	_notice.size = Vector2(get_viewport().get_visible_rect().size.x - 48, 74)
	get_viewport().size_changed.connect(func(): _notice.size.x = get_viewport().get_visible_rect().size.x - 48)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_override("font", preload("res://assets/menu/fonts/PixelifySans.ttf"))
	_notice.add_theme_font_size_override("font_size", 26)
	_notice.add_theme_color_override("font_outline_color", Color("17131b"))
	_notice.add_theme_constant_override("outline_size", 8)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.hide()
	_notice.add_to_group("failure_capture_exclusion")
	overlay.add_child(_notice)

func _add_key(action: String, code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	if action == "player_dash": key.location = KEY_LOCATION_LEFT
	InputMap.action_add_event(action, key)
	var logical := InputEventKey.new()
	logical.keycode = code
	if action == "player_dash": logical.location = KEY_LOCATION_LEFT
	InputMap.action_add_event(action, logical)

func _node_added(node: Node) -> void:
	_register_weak.call_deferred(weakref(node))

func _register_weak(reference: WeakRef) -> void:
	var node: Node = reference.get_ref()
	if node != null: _register_node(node)

func _register_tree(node: Node) -> void:
	_register_node(node)
	for child in node.get_children(): _register_tree(child)

func _register_node(node: Node) -> void:
	if not is_instance_valid(node) or node.has_meta("device_registered"): return
	node.set_meta("device_registered", true)
	if node is Label or node is Button:
		_texts.append(weakref(node))
	if node is Button and node.has_meta("shortcut_action"):
		node.shortcut.events = InputMap.action_get_events(node.get_meta("shortcut_action"))
	if node is BaseButton:
		node.pressed.connect(func(): pulse("select"))

func _preferences_changed(key: String) -> void:
	if key in ["vibration_enabled", "vibration_strength"]:
		stop_haptics()
		return
	if key == "controller_prompts":
		_refresh_prompts()
		return
	if key == "stick_deadzone":
		for action in ["vikram_left", "vikram_right", "ui_left", "ui_right", "ui_up", "ui_down"]:
			InputMap.action_set_deadzone(action, 0.18 if String(action).begins_with("ui_") else float(Preferences.values.stick_deadzone))
		return
	if key not in ["input_mode", "controller_guid", "controller_slot"]: return
	stop_haptics()
	_resolve_device()

func _resolve_device() -> void:
	var previous_device := active_device
	var pads := Input.get_connected_joypads()
	var preferred: String = Preferences.values.controller_guid
	if not preferred.is_empty():
		active_device = -1
		for pad in pads:
			if Input.get_joy_guid(pad) == preferred:
				active_device = pad
				break
		var slot: int = Preferences.values.controller_slot
		if slot in pads and Input.get_joy_guid(slot) == preferred: active_device = slot
	elif active_device not in pads:
		active_device = pads[0] if not pads.is_empty() else -1
	if previous_device >= 0 and previous_device != active_device: Input.stop_joy_vibration(previous_device)
	var mode: String = Preferences.values.input_mode
	if mode == "Keyboard" or active_device < 0: controller_active = false
	elif mode == "Controller": controller_active = true
	_rebuild_bindings()
	_refresh_prompts()

func _refresh_shortcuts() -> void:
	for item in _texts:
		var node: Node = item.get_ref()
		if node != null and node.has_meta("shortcut_action"):
			node.shortcut.events = InputMap.action_get_events(node.get_meta("shortcut_action"))

func _rebuild_bindings() -> void:
	_navigation_stick = Vector2.ZERO
	_navigation_action = &""
	for action in InputMap.get_actions():
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				Input.action_release(action)
				InputMap.action_erase_event(action, event)
	if Preferences.values.input_mode == "Keyboard" or active_device < 0: return
	for action in BUTTONS: _bind_button(action, BUTTONS[action])
	for action in UI_BUTTONS: _bind_button(action, UI_BUTTONS[action])
	for binding in [["vikram_left", JOY_AXIS_LEFT_X, -1.0], ["vikram_right", JOY_AXIS_LEFT_X, 1.0],
		["player_sneak", JOY_AXIS_TRIGGER_LEFT, 1.0], ["ui_left", JOY_AXIS_LEFT_X, -1.0],
		["ui_right", JOY_AXIS_LEFT_X, 1.0], ["ui_up", JOY_AXIS_LEFT_Y, -1.0], ["ui_down", JOY_AXIS_LEFT_Y, 1.0]]:
		if String(binding[0]).begins_with("ui_"): continue
		var motion := InputEventJoypadMotion.new()
		motion.device = active_device
		motion.axis = binding[1]
		motion.axis_value = binding[2]
		InputMap.action_add_event(binding[0], motion)
		InputMap.action_set_deadzone(binding[0], float(Preferences.values.stick_deadzone))
	_bind_button("vikram_left", JOY_BUTTON_DPAD_LEFT)
	_bind_button("vikram_right", JOY_BUTTON_DPAD_RIGHT)

func _bind_button(action: String, button: int) -> void:
	var event := InputEventJoypadButton.new()
	event.device = active_device
	event.button_index = button
	InputMap.action_add_event(action, event)

func accepts(event: InputEvent) -> bool:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return Preferences.values.input_mode != "Keyboard" and event.device == active_device
	return true

func cutscene_fast_forward_pressed() -> bool:
	if Input.is_action_pressed("cutscene_fast_forward"):
		return true
	if active_device < 0 or Preferences.values.input_mode == "Keyboard":
		return false
	# Read both standardized trigger axes from the current controller, including after a device switch.
	return maxf(Input.get_joy_axis(active_device, JOY_AXIS_TRIGGER_LEFT),
		Input.get_joy_axis(active_device, JOY_AXIS_TRIGGER_RIGHT)) >= CUTSCENE_TRIGGER_THRESHOLD

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and accepts(event):
		if event.axis == JOY_AXIS_LEFT_X: _navigation_stick.x = event.axis_value
		elif event.axis == JOY_AXIS_LEFT_Y: _navigation_stick.y = event.axis_value
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if Preferences.values.input_mode == "Keyboard": return
		var deliberate: bool = event.pressed if event is InputEventJoypadButton else absf(event.axis_value) > 0.18
		if not deliberate: return
		if event.device != active_device and Preferences.values.controller_guid.is_empty() and event.device in Input.get_connected_joypads():
			stop_haptics()
			active_device = event.device
			_rebuild_bindings()
		if not accepts(event):
			get_viewport().set_input_as_handled()
			return
		_set_controller_active(true)
	elif (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventMouseMotion and event.relative.length() > 6.0):
		if Preferences.values.input_mode != "Controller" or active_device < 0:
			_set_controller_active(false)

func _set_controller_active(value: bool) -> void:
	if controller_active == value: return
	controller_active = value
	if not value: stop_haptics()
	_refresh_prompts()
	if value: _recover_focus()

func _refresh_prompts() -> void:
	_refresh_shortcuts()
	_prompt_cache.clear()
	prompt_revision += 1
	device_changed.emit()

func _connection_changed(device: int, connected: bool) -> void:
	var lost_active := not connected and device == active_device
	var was_using := controller_active
	if lost_active:
		stop_haptics()
		# Clear all held actions before changing the owner, including stick motion.
		for action in InputMap.get_actions():
			for event in InputMap.action_get_events(action):
				if event is InputEventJoypadButton or event is InputEventJoypadMotion:
					Input.action_release(action)
	_resolve_device()
	if lost_active and was_using:
		controller_active = false
		_refresh_prompts()
		# The user explicitly resumes after reconnecting; reconnect never unpauses.
		var pause := get_node_or_null("/root/PauseMenu")
		if pause != null:
			for game in get_tree().get_nodes_in_group("pausable_minigame"):
				if game.is_visible_in_tree() and game.can_process():
					pause.open(game)
					break
			var scene := get_tree().current_scene
			if scene != null and scene.scene_file_path in pause.PLAYABLE: pause.open()
		if FailureController.owns_gameplay():
			show_notice("Controller disconnected. Reconnect or use keyboard.")
		else:
			show_notice("Controller disconnected · Journey paused where possible. Reconnect or use keyboard.")
	elif connected:
		show_notice("Controller connected · " + Input.get_joy_name(device))
	controllers_changed.emit()

func dismiss_notice() -> void:
	_notice_time = 0.0
	if _notice != null:
		_notice.hide()

func _window_unfocused() -> void:
	stop_haptics()
	if controller_active:
		var scene := get_tree().current_scene
		var pause := get_node_or_null("/root/PauseMenu")
		if pause != null and scene != null and scene.scene_file_path in pause.PLAYABLE: pause.open()

func show_notice(message: String) -> void:
	if _notice == null: return
	_notice.text = message
	_notice.show()
	_notice_time = 5.0

func family() -> String:
	var style: String = Preferences.values.controller_prompts
	if style != "Auto": return style
	var pad_name := Input.get_joy_name(active_device).to_lower() if active_device >= 0 else ""
	if "playstation" in pad_name or "dualsense" in pad_name or "dualshock" in pad_name or "ps3" in pad_name or "ps4" in pad_name or "ps5" in pad_name or "sony" in pad_name: return "PlayStation"
	if "nintendo" in pad_name or "switch" in pad_name or "joy-con" in pad_name: return "Nintendo"
	return "Xbox"

func button_name(index: int) -> String:
	var names: Array = {"Xbox": ["A", "B", "X", "Y", "View", "Guide", "Menu", "LS", "RS", "LB", "RB"],
		"PlayStation": ["Cross", "Circle", "Square", "Triangle", "Share", "PS", "Options", "L3", "R3", "L1", "R1"],
		"Nintendo": ["B", "A", "Y", "X", "−", "Home", "+", "LS", "RS", "L", "R"]}[family()]
	return String(names[index]) if index < names.size() else "D-pad"

func prompt(action: String) -> String:
	if controller_active:
		if action == "cutscene_fast_forward":
			return {"PlayStation": "L2 / R2", "Nintendo": "ZL / ZR"}.get(family(), "LT / RT")
		if action == "player_sneak": return "L2" if family() == "PlayStation" else "LT"
		if action in BUTTONS: return button_name(BUTTONS[action])
		if action in UI_BUTTONS: return button_name(UI_BUTTONS[action])
		return "Left stick / D-pad"
	return {"vikram_jump": "Space", "vikram_attack": "Left click", "vikram_interact": "E", "player_dash": "Left Shift", "player_sneak": "Shift", "tutorial_book": "Alt", "clue_book": "Tab", "ui_accept": "Enter", "ui_cancel": "Esc", "pause_game": "Esc", "cutscene_fast_forward": "Space"}.get(action, "Arrows")

func adapt_text(source: String) -> String:
	if not controller_active or source.begins_with("Enter the "): return source
	if _prompt_cache.has(source): return _prompt_cache[source]
	var result := source
	var rhythm_keys := {"W": "↑", "A": "←", "S": "↓", "D": "→"}
	for key in rhythm_keys:
		if source.begins_with(key + "  ·") or source.begins_with(key + " ·"):
			return rhythm_button(["W", "A", "S", "D"].find(key)) + source.substr(1)
	if "Arrows select / E turns" in source:
		return "D-pad select / %s turn%s" % [prompt("ui_accept"), " / " + prompt("puzzle_reverse") + " reverse" if "Q turns back" in source else " clockwise"]
	if "Choose     Enter" in result or "Keyboard: Tab" in result:
		return "D-pad / stick  Choose     %s  Select     %s  Back     %s  Pause" % [prompt("ui_accept"), prompt("ui_cancel"), prompt("pause_game")]
	if result == "Esc  Pause / back": return "%s  Pause / %s  Back" % [prompt("pause_game"), prompt("ui_cancel")]
	if "Press 1 or 2" in result: return "D-pad to choose · %s to answer" % prompt("ui_accept")
	if "Hit tiles at the gold line" in result: return "Use %s / %s / %s / %s at the gold line.\nHold the button until a long tile’s tail clears." % [rhythm_button(0), rhythm_button(1), rhythm_button(2), rhythm_button(3)]
	if result == "E": return prompt("vikram_interact")
	if result == "HOLD Space FOR 2×": return "HOLD %s FOR 2×" % prompt("cutscene_fast_forward")
	if result == "HOLD ANY OTHER KEY TO SKIP": return "HOLD %s TO SKIP" % prompt("ui_accept")
	if "HOLD ANY KEY" in result: return result.replace("HOLD ANY KEY", "HOLD " + prompt("ui_accept"))
	var replacements := {
		"Chess · Left mouse": "Chess · D-pad + " + prompt("ui_accept"), "Mandala · Arrow keys": "Mandala · D-pad", "A / D  or  ← / →": "Left stick / D-pad", "A / D": "Left stick / D-pad", "A/D": "Left stick / D-pad",
		"D / →": "Stick / D-pad right", "Space / W / ↑": prompt("vikram_jump"),
		"Arrows / Tab": "D-pad / stick", "Arrow keys": "D-pad / stick", "WASD / Arrows": "Face buttons",
		"Enter / Space": prompt("ui_accept"), "Space / Enter": prompt("ui_accept"),
		"Left mouse": prompt("vikram_attack"), "left mouse": prompt("vikram_attack"),
		"Left click": prompt("vikram_attack"), "left click": prompt("vikram_attack"),
		"Left Shift": prompt("player_dash"), "Hold Shift": "Hold " + prompt("player_sneak"),
		"Shift · Sneak": prompt("player_sneak") + " · Sneak",
		"Esc  Pause": prompt("pause_game") + "  Pause", "Esc inside a puzzle": prompt("ui_cancel") + " inside a puzzle",
		"South button": prompt("vikram_jump"), "West button": prompt("vikram_attack"), "North button": prompt("vikram_interact"), "Right shoulder": prompt("player_dash"), "Left shoulder": prompt("player_sneak"), "Left trigger": prompt("player_sneak"), "View / Share": prompt("tutorial_book"), "Left stick press": prompt("clue_book"), "Menu / Options": prompt("pause_game"), "F1": prompt("puzzle_rules"), "R restarts": prompt("puzzle_retry") + " restarts", "E / Space turn, Q reverse": prompt("ui_accept") + " turn, " + prompt("puzzle_reverse") + " reverse",
		"Click to turn / right-click to turn back": prompt("ui_accept") + " turn / " + prompt("puzzle_reverse") + " reverse",
		"Click to turn a tile clockwise": prompt("ui_accept") + " turn a tile clockwise",
		"click again": "press again", "click a tile": "select a tile", "Click a tile": "Select a tile", "Hold any key": "Hold " + prompt("ui_accept"), "hold any key": "hold " + prompt("ui_accept")}
	for key in replacements: result = result.replace(key, replacements[key])
	# Only standalone key names are replaced; prose remains intact.
	for key in {"Space": "vikram_jump", "Enter": "ui_accept", "Esc": "ui_cancel", "Alt": "tutorial_book", "Tab": "clue_book"}:
		var regex := RegEx.new()
		regex.compile("\\b" + key + "\\b")
		result = regex.sub(result, prompt({"Space": "vikram_jump", "Enter": "ui_accept", "Esc": "ui_cancel", "Alt": "tutorial_book", "Tab": "clue_book"}[key]), true)
	if source.begins_with("E ") or " E ·" in source or "· E" in source or source == "E" or " E " in source or "press E" in source:
		var regex := RegEx.new()
		regex.compile("\\bE\\b")
		result = regex.sub(result, prompt("vikram_interact"), true)
	_prompt_cache[source] = result
	return result

func _process(delta: float) -> void:
	for index in range(_texts.size() - 1, -1, -1):
		var node: Node = _texts[index].get_ref()
		if node == null:
			_texts.remove_at(index)
			continue
		_adapt_property(node, "text")
		if not String(node.tooltip_text).is_empty(): _adapt_property(node, "tooltip_text")
	_repeat_menu_stick(delta)
	_notice_time -= delta
	if _notice_time <= 0 and _notice != null: _notice.hide()
	_focus_clock -= delta
	if controller_active and _focus_clock <= 0:
		_focus_clock = 0.15
		_recover_focus()

func _adapt_property(node: Node, property: String) -> void:
	var prefix := "input_" + property
	var current: String = node.get(property)
	if current != node.get_meta(prefix + "_last", "") or not node.has_meta(prefix + "_source"):
		node.set_meta(prefix + "_source", current)
		node.set_meta(prefix + "_revision", -1)
	if node.get_meta(prefix + "_revision", -1) != prompt_revision:
		node.set(property, adapt_text(node.get_meta(prefix + "_source")))
		node.set_meta(prefix + "_last", node.get(property))
		node.set_meta(prefix + "_revision", prompt_revision)

func _recover_focus() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and focus.is_visible_in_tree() and focus.can_process() and (not focus is BaseButton or not focus.disabled): return
	var scene := get_tree().current_scene
	if scene == null: return
	var pause := get_node_or_null("/root/PauseMenu")
	if not get_tree().paused and pause != null and scene.scene_file_path in pause.PLAYABLE: return
	var best: Control
	var best_layer := -1000
	for control in get_tree().root.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not control.can_process() or control.focus_mode not in [Control.FOCUS_ALL, Control.FOCUS_CLICK]: continue
		if control is BaseButton and control.disabled: continue
		var layer: CanvasLayer = control.get_canvas_layer_node()
		var depth: int = layer.layer if layer != null else 0
		if depth > best_layer:
			best_layer = depth
			best = control
	if best != null: best.grab_focus()

func pulse(cue: String, scale: float = 1.0, preview := false) -> void:
	if (not controller_active and not preview) or active_device < 0 or not Preferences.values.vibration_enabled or not CUES.has(cue): return
	if DisplayServer.get_name() != "headless" and not get_tree().root.has_focus(): return
	var effect: Array = CUES[cue]
	var now := Time.get_ticks_msec()
	if now < _rumble_until and int(effect[3]) <= _rumble_priority: return
	var strength := float(Preferences.values.vibration_strength) * clampf(scale, 0.0, 1.0)
	if strength <= 0: return
	_rumble_priority = int(effect[3])
	_rumble_until = now + int(float(effect[2]) * 1000)
	var weak := float(effect[0]) * strength
	var strong := float(effect[1]) * strength
	Input.start_joy_vibration(active_device, weak, strong, float(effect[2]))
	haptic_played.emit(cue, weak, strong, float(effect[2]))

func stop_haptics() -> void:
	if active_device >= 0: Input.stop_joy_vibration(active_device)
	_rumble_until = 0
	_rumble_priority = 0

func _exit_tree() -> void:
	stop_haptics()

func rhythm_button(lane: int) -> String:
	return button_name(RHYTHM_BUTTONS[clampi(lane, 0, 3)])

func _repeat_menu_stick(delta: float) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if not controller_active or focus == null or not focus.is_visible_in_tree() or not focus.can_process():
		_navigation_action = &""
		return
	var scene := get_tree().current_scene
	var pause := get_node_or_null("/root/PauseMenu")
	if scene != null and pause != null and scene.scene_file_path in pause.PLAYABLE and not get_tree().paused:
		var owner_node: Node = focus
		var overlay := false
		while owner_node != null:
			if owner_node.is_in_group("cursor_overlay") or owner_node.is_in_group("pausable_minigame"): overlay = true
			owner_node = owner_node.get_parent()
		if not overlay:
			_navigation_action = &""
			return
	var action: StringName = &""
	var threshold := 0.18
	if maxf(absf(_navigation_stick.x), absf(_navigation_stick.y)) >= threshold:
		if absf(_navigation_stick.x) > absf(_navigation_stick.y):
			action = &"ui_left" if _navigation_stick.x < 0 else &"ui_right"
		else:
			action = &"ui_up" if _navigation_stick.y < 0 else &"ui_down"
	if action != _navigation_action:
		_navigation_action = action
		_navigation_repeat = 0.34
		if action == &"": return
	else:
		if action == &"": return
		_navigation_repeat -= delta
		if _navigation_repeat > 0: return
		_navigation_repeat = 0.12
	var target: Viewport = get_viewport()
	if focus is OptionButton and focus.get_popup().visible: target = focus.get_popup()
	for pressed in [true, false]:
		var step := InputEventAction.new()
		step.action = action
		step.device = active_device
		step.pressed = pressed
		target.push_input(step)

func confine_page_tab_focus(tabs: Array) -> void:
	for index in tabs.size():
		var tab: Control = tabs[index]
		var other: Control = tabs[(index + 1) % tabs.size()]
		tab.focus_neighbor_left = tab.get_path_to(tab)
		tab.focus_neighbor_right = tab.get_path_to(tab)
		tab.focus_neighbor_top = tab.get_path_to(other)
		tab.focus_neighbor_bottom = tab.get_path_to(other)
		tab.focus_next = tab.get_path_to(other)
		tab.focus_previous = tab.get_path_to(other)
