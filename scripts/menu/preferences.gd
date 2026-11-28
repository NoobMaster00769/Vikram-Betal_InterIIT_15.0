extends Node
## Shared, persisted preferences. Applied before any scene starts.
const PATH := "user://preferences.cfg"
const DEFAULTS := {"volume": 80.0, "muted": false, "fullscreen": false, "vsync": true, "reduced_motion": false, "large_subtitles": false}
var values: Dictionary = DEFAULTS.duplicate()

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		for key in DEFAULTS:
			var saved: Variant = config.get_value("preferences", key, DEFAULTS[key])
			if typeof(saved) == typeof(DEFAULTS[key]):
				values[key] = saved
	values.volume = clampf(float(values.volume), 0.0, 100.0)
	apply()

func set_value(key: String, value: Variant) -> void:
	values[key] = value
	apply()
	var config := ConfigFile.new()
	for item in values:
		config.set_value("preferences", item, values[item])
	var error := config.save(PATH)
	if error != OK:
		push_warning("Could not save preferences: " + error_string(error))

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(values.volume) / 100.0, 0.0001)))
	AudioServer.set_bus_mute(0, bool(values.muted))
	var desired_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != desired_mode:
		DisplayServer.window_set_mode(desired_mode)
	var desired_vsync := DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != desired_vsync:
		DisplayServer.window_set_vsync_mode(desired_vsync)
