extends Node
## Shared, persisted preferences. Applied before any scene starts.
signal changed(key: String)
const PATH := "user://preferences.cfg"
const RESOLUTIONS := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const DEFAULTS := {"volume": 80.0, "muted": false, "fullscreen": true, "resolution": Vector2i(1280, 720), "vsync": true, "reduced_motion": false, "large_subtitles": false, "input_mode": "Auto", "controller_guid": "", "controller_slot": -1, "controller_prompts": "Auto", "stick_deadzone": 0.05, "vibration_enabled": true, "vibration_strength": 1.0}
var values: Dictionary = DEFAULTS.duplicate()
var _applied_resolution := Vector2i.ZERO
var _applied_fullscreen := true

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		for key in DEFAULTS:
			var saved: Variant = config.get_value("preferences", key, DEFAULTS[key])
			if typeof(saved) == typeof(DEFAULTS[key]):
				values[key] = saved
	values.volume = clampf(float(values.volume), 0.0, 100.0)
	_normalize_controller()
	_normalize_resolution()
	apply()

func set_value(key: String, value: Variant) -> void:
	values[key] = value
	_normalize_controller()
	_normalize_resolution()
	apply()
	changed.emit(key)
	var config := ConfigFile.new()
	for item in values:
		config.set_value("preferences", item, values[item])
	var error := config.save(PATH)
	if error != OK:
		push_warning("Could not save preferences: " + error_string(error))

func available_resolutions() -> Array[Vector2i]:
	var screen := DisplayServer.window_get_current_screen()
	# Supported resolutions use the full monitor, not the desktop work area.
	var available := DisplayServer.screen_get_size(screen)
	if DisplayServer.get_name() == "headless":
		available = Vector2i(1920, 1080)
	var choices: Array[Vector2i] = []
	for resolution: Vector2i in RESOLUTIONS:
		if resolution.x <= available.x and resolution.y <= available.y:
			choices.append(resolution)
	if choices.is_empty():
		var units := maxi(1, mini(floori(available.x / 16.0), floori(available.y / 9.0)))
		choices.append(Vector2i(units * 16, units * 9))
	return choices

func _normalize_resolution() -> void:
	var choices := available_resolutions()
	if values.resolution in choices:
		return
	var requested: Vector2i = values.resolution
	values.resolution = choices[0]
	for resolution in choices:
		if resolution.x <= requested.x:
			values.resolution = resolution

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(values.volume) / 100.0, 0.0001)))
	AudioServer.set_bus_mute(0, bool(values.muted))
	var desired_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != desired_mode:
		DisplayServer.window_set_mode(desired_mode)
	if not values.fullscreen and (_applied_fullscreen or _applied_resolution != values.resolution):
		var screen := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen)
		var target: Vector2i = values.resolution
		DisplayServer.window_set_size(target)
		if usable.size.x > 0 and usable.size.y > 0:
			DisplayServer.window_set_position(usable.position + Vector2i(Vector2(usable.size - target) * 0.5))
	_applied_resolution = values.resolution
	_applied_fullscreen = values.fullscreen
	var desired_vsync := DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != desired_vsync:
		DisplayServer.window_set_vsync_mode(desired_vsync)

func _normalize_controller() -> void:
	if values.input_mode not in ["Auto", "Keyboard", "Controller"]: values.input_mode = "Auto"
	if values.controller_prompts not in ["Auto", "Xbox", "PlayStation", "Nintendo"]: values.controller_prompts = "Auto"
	values.stick_deadzone = clampf(float(values.stick_deadzone), 0.0, 0.5)
	values.vibration_strength = clampf(float(values.vibration_strength), 0.0, 1.0)
