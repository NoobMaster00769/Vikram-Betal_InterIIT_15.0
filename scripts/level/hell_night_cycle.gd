extends Control
signal cycle_finished
## A dedicated sky camera keeps the paused gameplay camera and world untouched.
const BACKGROUND = preload("res://scenes/levels/HellBackground.tscn")
const SKIP_RING = preload("res://scripts/intro/skip_ring.gd")
const NIGHT_MUSIC := preload("res://assets/audio/hell/the_long_dark_nightfall.ogg")
const MUSIC_DB := -3.0
const SILENT_DB := -60.0
const SKIP_HOLD: float = 0.6
const LEFT_CLICK_INPUT: int = -1
const NIGHT_DARK: Array[Color] = [Color(0.24, 0.045, 0.08), Color(0.16, 0.025, 0.055), Color(0.07, 0.012, 0.03), Color(0.045, 0.008, 0.02), Color(0.3, 0.045, 0.055)]
const NIGHT_LIGHT: Array[Color] = [Color(0.48, 0.145, 0.18), Color(0.34, 0.08, 0.12), Color(0.2, 0.04, 0.07), Color(0.115, 0.023, 0.045), Color(0.52, 0.115, 0.1)]
# Daylight lifts the same crimson palette, keeping the hell atmosphere throughout.
const DAY_DARK: Array[Color] = [Color(0.36, 0.065, 0.09), Color(0.24, 0.04, 0.065), Color(0.105, 0.018, 0.035), Color(0.065, 0.012, 0.025), Color(0.4, 0.065, 0.06)]
const DAY_LIGHT: Array[Color] = [Color(0.65, 0.21, 0.19), Color(0.46, 0.12, 0.13), Color(0.28, 0.065, 0.08), Color(0.16, 0.035, 0.05), Color(0.66, 0.17, 0.12)]
const NIGHT_TITLES: Array[String] = ["First Night", "Second Night", "Third Night"]
@export var duration: float = 6.0
var completed_cycles: int = 0
var playing: bool = false
var daylight: float = 0.0
var background: Node2D
var sky_view: SubViewport
var sky_camera: Camera2D
var moon: CelestialBody
var sun: CelestialBody
var palettes: Array[ShaderMaterial] = []
var cycle_tween: Tween
var music: AudioStreamPlayer
var thunder_volume_before: float
var thunder_ducked := false
var night_title: Label
var skip_ring: Control
var held_inputs: Dictionary[int, float] = {}

class CelestialBody extends Node2D:
	var is_sun: bool = false
	func _draw() -> void:
		# Integer blocks match the existing nearest-filtered parallax art.
		for y in range(-19, 20):
			for x in range(-19, 20):
				var point := Vector2(x, y)
				if point.length() > 18.0:
					continue
				var tint := Color("ffe2a0") if is_sun else Color("e8dbe2")
				if not is_sun:
					if point.distance_to(Vector2(-6, -4)) < 4 or point.distance_to(Vector2(7, 6)) < 5 or point.distance_to(Vector2(4, -10)) < 2:
						tint = Color("afa0b9")
					elif x > 11 or y > 13:
						tint = Color("cab8cf")
				draw_rect(Rect2(point, Vector2.ONE), tint)

func _ready() -> void:
	_input_devices.controllers_changed.connect(_reset_skip_hold)
	add_to_group("cursor_overlay")
	name = "GuardianNightCycle"
	process_mode = Node.PROCESS_MODE_ALWAYS
	music = AudioStreamPlayer.new()
	music.name = "NightfallMusic"
	music.stream = NIGHT_MUSIC
	music.bus = preload("res://scripts/combat_audio.gd").bus()
	add_child(music)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	sky_view = SubViewport.new()
	sky_view.size = Vector2i(1920, 1080)
	sky_view.disable_3d = true
	sky_view.handle_input_locally = false
	sky_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	container.add_child(sky_view)
	background = BACKGROUND.instantiate()
	sky_view.add_child(background)
	# The same mountain layers, fog, lightning and motion preferences as the level.
	background.process_mode = Node.PROCESS_MODE_ALWAYS
	background.get_node("RedWallBackdrop").hide()
	var depth: int = 2
	for path: String in ["DistantPeaks", "NearPeaks", "GroundSilhouette", "RedHaze"]:
		background.get_node(path).z_index = depth
		depth += 1
	for path: String in ["Sky/Art", "DistantPeaks/Art", "NearPeaks/Art", "GroundSilhouette/Art", "RedHaze/Art"]:
		var art: Sprite2D = background.get_node(path)
		art.material = art.material.duplicate()
		palettes.append(art.material)
	moon = CelestialBody.new()
	moon.name = "Moon"
	moon.z_index = 1
	background.add_child(moon)
	sun = CelestialBody.new()
	sun.name = "Sun"
	sun.is_sun = true
	sun.z_index = 1
	background.add_child(sun)
	sky_camera = Camera2D.new()
	sky_camera.position = Vector2(368, -16)
	sky_camera.zoom = Vector2(3.2, 3.2)
	sky_view.add_child(sky_camera)
	night_title = Label.new()
	night_title.name = "NightTitle"
	night_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	night_title.anchor_top = 0.79
	night_title.anchor_bottom = 0.92
	night_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	night_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	night_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	night_title.add_theme_font_override("font", preload("res://assets/menu/fonts/GrenzeGotisch.ttf"))
	night_title.add_theme_font_size_override("font_size", 64)
	night_title.add_theme_color_override("font_color", Color("f3bc9e"))
	night_title.add_theme_color_override("font_shadow_color", Color("21070d"))
	night_title.add_theme_constant_override("shadow_offset_y", 4)
	add_child(night_title)
	skip_ring = SKIP_RING.new()
	skip_ring.position = Vector2(1800, 970)
	skip_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(skip_ring)
	var hint := Label.new()
	hint.name = "SkipHint"
	hint.text = "HOLD ANY KEY TO SKIP"
	hint.position = Vector2(1440, 1007)
	hint.add_theme_font_size_override("font_size", 20)
	hint.modulate = Color(0.91, 0.86, 0.76, 0.65)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	_set_cycle(0.0)
	background.process_mode = Node.PROCESS_MODE_DISABLED
	hide()

func play_cycle(night_number: int = 1) -> void:
	if playing:
		return
	playing = true
	_reset_skip_hold()
	night_title.text = NIGHT_TITLES[clampi(night_number - 1, 0, NIGHT_TITLES.size() - 1)]
	background.process_mode = Node.PROCESS_MODE_ALWAYS
	_set_cycle(0.0)
	show()
	sky_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	music.volume_db = SILENT_DB
	music.play()
	music.stream_paused = false
	var thunder := get_node("/root/ThunderAmbience").audio as AudioStreamPlayer
	thunder_volume_before = thunder.volume_db
	thunder.volume_db -= 14.0
	thunder_ducked = true
	cycle_tween = create_tween()
	cycle_tween.tween_property(music, "volume_db", MUSIC_DB, duration * 0.1)
	cycle_tween.tween_method(_set_cycle, 0.0, 1.0, duration * 0.8)
	cycle_tween.tween_property(music, "volume_db", SILENT_DB, duration * 0.1)
	cycle_tween.tween_callback(_finish_cycle)
	await cycle_finished

func skip_cycle() -> void:
	if not playing:
		return
	cycle_tween.kill()
	_finish_cycle()

func _input(event: InputEvent) -> void:
	if not playing:
		return
	var input_id: int
	if event is InputEventKey:
		input_id = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	elif event is InputEventJoypadButton and _input_devices.accepts(event) and event.button_index == JOY_BUTTON_A:
		input_id = -100 - event.device
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		input_id = LEFT_CLICK_INPUT
	else:
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if event.is_pressed():
		held_inputs.get_or_add(input_id, 0.0)
	else:
		held_inputs.erase(input_id)
		if held_inputs.is_empty():
			_reset_skip_hold()

func _process(delta: float) -> void:
	if not playing:
		return
	var longest_hold := 0.0
	for key: int in held_inputs:
		held_inputs[key] += delta
		longest_hold = maxf(longest_hold, held_inputs[key])
	skip_ring.progress = clampf(longest_hold / SKIP_HOLD, 0.0, 1.0)
	if skip_ring.progress >= 1.0:
		skip_cycle()

func _reset_skip_hold() -> void:
	held_inputs.clear()
	skip_ring.progress = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(skip_ring):
		_reset_skip_hold()

func _finish_cycle() -> void:
	if not playing:
		return
	music.stop()
	_restore_thunder()
	_set_cycle(1.0)
	sky_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	background.process_mode = Node.PROCESS_MODE_DISABLED
	hide()
	playing = false
	_reset_skip_hold()
	completed_cycles += 1
	cycle_finished.emit()

func _restore_thunder() -> void:
	if thunder_ducked:
		var thunder := get_node_or_null("/root/ThunderAmbience")
		if thunder != null:
			thunder.audio.volume_db = thunder_volume_before
		thunder_ducked = false

func _exit_tree() -> void:
	_restore_thunder()

func _set_cycle(progress: float) -> void:
	daylight = smoothstep(0.05, 0.4, progress) * (1.0 - smoothstep(0.6, 0.95, progress))
	for index: int in palettes.size():
		palettes[index].set_shader_parameter("dark_color", NIGHT_DARK[index].lerp(DAY_DARK[index], daylight))
		palettes[index].set_shader_parameter("light_color", NIGHT_LIGHT[index].lerp(DAY_LIGHT[index], daylight))
	moon.modulate.a = 1.0 - daylight
	sun.modulate.a = daylight
	var preferences := get_node_or_null("/root/Preferences")
	var gentle: bool = preferences != null and bool(preferences.values.get("reduced_motion", false))
	# Moon sets, sun crosses the sky, and the next night's moon rises.
	var moon_phase: float = progress if progress < 0.5 else progress - 1.0
	moon.position = Vector2(360, -110) if gentle else Vector2(360 + moon_phase * 420, -110 + absf(moon_phase) * 280)
	sun.position = Vector2(360, -110) if gentle else Vector2(160 + progress * 400, 65 - sin(progress * PI) * 185)

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
