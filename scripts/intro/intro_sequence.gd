extends Node2D
## Data-driven S0-S7 motion comic. Compatible with the Compatibility renderer.
signal intro_finished

@export_file("*.tscn") var next_scene_path: String = "res://scenes/Main.tscn"
@export_file("*.json") var sequence_path: String = "res://data/intro_sequence.json"
@export var loop_capture: bool = false
@export var autoplay: bool = true
@export var open_storybook_at_destination := false

const LayerBuilder = preload("res://scripts/intro/layer_builder.gd")
const SubtitlePlayer = preload("res://scripts/intro/subtitle_player.gd")
const AudioCuePlayer = preload("res://scripts/intro/audio_cue_player.gd")
const SkipRing = preload("res://scripts/intro/skip_ring.gd")
const CinematicText = preload("res://scripts/intro/cinematic_text.gd")
const IntroScorePlayer = preload("res://scripts/intro/intro_score_player.gd")
var builder: RefCounted = LayerBuilder.new()
var prepared_next_scene: PackedScene
var next_scene_requested := false
var subtitle: RichTextLabel
var cinematic_text: Control
var audio: Node
var score: Node
var world: Node2D
var shot: Node2D
var hud: CanvasLayer
var black: ColorRect
var flash_rect: ColorRect
var top_bar: ColorRect
var bottom_bar: ColorRect
var skip_ring: Control
var speed_hint: Label
var markers: Node2D
var scenes: Array = []
var config: Dictionary = {}
var scene_data: Dictionary = {}
var shot_data: Dictionary = {}
var scene_index: int = -1
var scene_playback_rate: float = 1.0
var playback_speed: float = 1.0
var input_focused := true
var elapsed: float = 0.0
var total_time: float = 0.0
var active: bool = false
var transitioning: bool = false
var finishing: bool = false
var anchors_visible: bool = false
var skip_elapsed: float = 0.0
var held_inputs: Dictionary = {}
var fade_tween: Tween
var flash_tween: Tween
var bar_tween: Tween
var shake_noise: FastNoiseLite = FastNoiseLite.new()
var shake_left: float = 0.0
var shake_duration: float = 1.0
var shake_strength: float = 0.0
var shake_cursor: int = 0
var flashes: Array = []
var flash_cursor: int = 0
var camera_data: Dictionary = {}
var shake_cues: Array = []
var zoom_from: float = 1.0
var zoom_to: float = 1.06
var camera_tilt: Vector2 = Vector2.ZERO
var cuts: Array = []
var cut_index: int = -1
var cut_start: float = 0.0

func _ready() -> void:
	add_to_group("cursor_cutscene")
	_input_devices.controllers_changed.connect(_reset_device_hold)
	# Load gameplay in the background so the opening shot can draw immediately.
	if not loop_capture and not next_scene_path.is_empty() and ResourceLoader.exists(next_scene_path):
		next_scene_requested = ResourceLoader.load_threaded_request(next_scene_path, "PackedScene") == OK
	var file: FileAccess = FileAccess.open(sequence_path, FileAccess.READ)
	if file == null:
		push_warning("Intro data missing: " + sequence_path)
		intro_finished.emit.call_deferred()
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.has("scenes") or not parsed.scenes is Array or parsed.scenes.is_empty():
		push_warning("Intro data must contain a nonempty scenes array.")
		intro_finished.emit.call_deferred()
		return
	config = parsed.get("settings", {})
	scenes = parsed.scenes
	builder.configure(config, scenes)
	shake_noise.seed = 19
	shake_noise.frequency = 2.0
	world = Node2D.new()
	world.name = "World"
	world.position = Vector2(960, 540)
	add_child(world)
	build_hud()
	audio = AudioCuePlayer.new()
	audio.name = "AudioCues"
	add_child(audio)
	if not loop_capture and config.has("score"):
		score = IntroScorePlayer.new()
		score.name = "IntroScore"
		add_child(score)
		score.configure(config.score)
	if autoplay:
		start()

func rect(parent: Node, color: Color, at: Vector2, extent: Vector2) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.color = color
	node.position = at
	node.size = extent
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

func build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "CinematicHUD"
	add_child(hud)
	var paper: ColorRect = rect(hud, Color.WHITE, Vector2.ZERO, Vector2(1920, 1080))
	paper.name = "PaperGrain"
	var overlay_material: ShaderMaterial = ShaderMaterial.new()
	overlay_material.shader = preload("res://shaders/paper_grain.gdshader")
	overlay_material.set_shader_parameter("grain", builder.make_noise(512, 512))
	overlay_material.set_shader_parameter("opacity", float(config.get("grain_opacity", 0.06)))
	paper.material = overlay_material
	var vignette: ColorRect = rect(hud, Color.WHITE, Vector2.ZERO, Vector2(1920, 1080))
	vignette.name = "Vignette"
	overlay_material = ShaderMaterial.new()
	overlay_material.shader = preload("res://shaders/vignette.gdshader")
	overlay_material.set_shader_parameter("strength", float(config.get("vignette_strength", 0.65)))
	vignette.material = overlay_material
	var bar_height: float = float(config.get("bar_height", 90))
	top_bar = rect(hud, Color.BLACK, Vector2(0, -bar_height), Vector2(1920, bar_height))
	bottom_bar = rect(hud, Color.BLACK, Vector2(0, 1080), Vector2(1920, bar_height))
	subtitle = SubtitlePlayer.new()
	subtitle.name = "Subtitles"
	hud.add_child(subtitle)
	subtitle.configure(config.get("subtitles", {}))
	cinematic_text = CinematicText.new()
	cinematic_text.name = "CinematicText"
	hud.add_child(cinematic_text)
	markers = Node2D.new()
	markers.name = "AnchorMarkers"
	hud.add_child(markers)
	markers.visible = false
	skip_ring = SkipRing.new()
	skip_ring.position = Vector2(1800, 970)
	hud.add_child(skip_ring)
	var hint: Label = Label.new()
	hint.text = "HOLD ANY OTHER KEY TO SKIP"
	hint.position = Vector2(1440, 1007)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_shadow_color", Color.BLACK)
	hint.add_theme_constant_override("shadow_offset_x", 2)
	hint.add_theme_constant_override("shadow_offset_y", 4)
	hint.modulate = Color(0.91, 0.86, 0.76, 0.65)
	hint.visible = not loop_capture
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hint)
	speed_hint = hint.duplicate() as Label
	speed_hint.name = "PlaybackSpeedHint"
	speed_hint.position = Vector2(64, hint.position.y)
	speed_hint.text = "HOLD Space FOR 2×"
	hud.add_child(speed_hint)
	flash_rect = rect(hud, Color(1, 0.416, 0.169, 0), Vector2.ZERO, Vector2(1920, 1080))
	black = rect(hud, Color.BLACK, Vector2.ZERO, Vector2(1920, 1080))
	black.name = "TransitionBlack"

func start() -> void:
	if scenes.is_empty():
		return
	set_playback_speed(1.0)
	if score != null and not score.consume_continuation():
		score.stop()
	if fade_tween != null:
		fade_tween.kill()
	finishing = false
	transitioning = false
	active = true
	total_time = 0.0
	held_inputs.clear()
	skip_elapsed = 0.0
	scene_index = -1
	load_scene(capture_index() if loop_capture else 0)
	black.color.a = 1.0
	fade_tween = create_playback_tween()
	fade_tween.tween_property(black, "color:a", 0.0, float(scene_data.get("fade_in", 1.0)))
	if bar_tween != null:
		bar_tween.kill()
	bar_tween = create_playback_tween().set_parallel()
	bar_tween.tween_property(top_bar, "position:y", 0.0, 0.65)
	bar_tween.tween_property(bottom_bar, "position:y", 1080.0 - float(config.get("bar_height", 90)), 0.65)

func stop() -> void:
	active = false
	set_playback_speed(1.0)
	builder.release()
	transitioning = false
	for tween: Tween in [fade_tween, flash_tween, bar_tween]:
		if tween != null:
			tween.kill()
	audio.stop()
	if score != null:
		score.stop()
	held_inputs.clear()
	skip_elapsed = 0.0
	skip_ring.progress = 0.0
	if shot != null:
		shot.process_mode = Node.PROCESS_MODE_DISABLED
		for child: Node in shot.get_children():
			if child is CPUParticles2D:
				(child as CPUParticles2D).emitting = false

func capture_index() -> int:
	for index: int in range(scenes.size()):
		if scenes[index].get("id", "") == "S5":
			return index
	return scenes.size() - 1

func load_scene(index: int) -> void:
	var continuous_music: bool = index == scene_index + 1 and scene_index >= 0
	scene_index = clampi(index, 0, scenes.size() - 1)
	scene_data = scenes[scene_index]
	elapsed = 0.0
	cuts = scene_data.get("cuts", [])
	cut_index = -1
	cut_start = 0.0
	if scene_data.get("stop_bgm", false):
		audio.stop()
	audio.reset(scene_data.get("audio", []))
	var captions: Array = [] if loop_capture else scene_data.get("subtitles", [])
	# The shared scene clock also delays subclass events and transitions.
	var scene_end: float = minf(float(scene_data.get("duration", 6.0)), minf(float(scene_data.get("advance_at", INF)), float(scene_data.get("finish_at", INF))))
	scene_playback_rate = subtitle.playback_rate(captions, scene_end)
	subtitle.timeline_rate = scene_playback_rate
	subtitle.reset(captions)
	if cuts.is_empty():
		build_shot(scene_data)
	else:
		load_cut(0)
	if score != null and active:
		score.sync_scene(float(scene_data.get("score_time",0)), continuous_music)
	if not loop_capture and scene_index + 1 < scenes.size():
		builder.prefetch(scenes[scene_index + 1])

func load_cut(index: int) -> void:
	cut_index = clampi(index, 0, cuts.size() - 1)
	cut_start = 0.0
	for previous: int in range(cut_index):
		cut_start += float(cuts[previous].get("duration", 2.2))
	build_shot(cuts[cut_index])
	var entry: Dictionary = shot_data.get("on_enter", {})
	if entry.has("flash"):
		flash(Color(entry.flash.get("color", "#FF6A2B")), float(entry.flash.get("duration", 0.1)))
	if entry.has("shake"):
		shake(float(entry.shake.get("strength", 10.0)), float(entry.shake.get("duration", 0.25)))
	if entry.has("audio"):
		audio.play_cue(entry.audio)
	if cut_index + 1 < cuts.size():
		builder.prefetch(cuts[cut_index + 1])

func build_shot(data: Dictionary) -> void:
	if shot != null:
		world.remove_child(shot)
		shot.free()
	shot_data = data
	shake_cursor = 0
	flash_cursor = 0
	shake_left = 0.0
	if flash_tween != null:
		flash_tween.kill()
	flash_rect.color.a = 0.0
	flashes = shot_data.get("flashes", [])
	camera_data = shot_data.get("camera", {})
	shake_cues = shot_data.get("shakes", [])
	var zooms: Array = camera_data.get("zoom", [1.0, 1.06])
	zoom_from = float(zooms[0])
	zoom_to = float(zooms[1])
	camera_tilt = builder.vec(camera_data.get("tilt", [0, 0]))
	shot = Node2D.new()
	shot.name = str(shot_data.get("id", "Shot"))
	world.add_child(shot)
	builder.build(shot, shot_data)
	update_particle_speed()
	cinematic_text.configure(shot_data.get("text", []), subtitle.get_theme_font("normal_font"))
	build_markers()
	update_visuals(0.0)

func build_markers() -> void:
	for child: Node in markers.get_children():
		markers.remove_child(child)
		child.queue_free()
	for anchor: Dictionary in builder.anchors:
		var marker: Node2D = Node2D.new()
		markers.add_child(marker)
		marker.set_meta("anchor_node", anchor.node)
		var cross: Line2D = Line2D.new()
		cross.points = PackedVector2Array([Vector2(-15, 0), Vector2(15, 0), Vector2.ZERO, Vector2(0, -15), Vector2(0, 15)])
		cross.width = 2.0
		cross.default_color = Color("3fd0c9")
		marker.add_child(cross)
		var label: Label = Label.new()
		label.text = str(anchor.name)
		label.position = Vector2(18, -24)
		label.add_theme_font_size_override("font_size", 24)
		marker.add_child(label)

func _process(delta: float) -> void:
	if next_scene_requested and prepared_next_scene == null:
		if ResourceLoader.load_threaded_get_status(next_scene_path) == ResourceLoader.THREAD_LOAD_LOADED:
			prepared_next_scene = ResourceLoader.load_threaded_get(next_scene_path) as PackedScene
	if not active:
		return
	if not loop_capture:
		set_playback_speed(2.0 if input_focused and _input_devices.cutscene_fast_forward_pressed() else 1.0)
	if finishing:
		return
	if not loop_capture:
		skip_elapsed = skip_elapsed + delta if not held_inputs.is_empty() else 0.0
		skip_ring.progress = clampf(skip_elapsed / float(config.get("skip_hold", 0.6)), 0, 1)
		if skip_ring.progress >= 1.0:
			finish()
			return
	delta *= playback_speed
	total_time += delta
	builder.poll()
	if transitioning:
		return
	elapsed += delta * scene_playback_rate
	while cut_index >= 0 and cut_index + 1 < cuts.size() and elapsed >= cut_start + float(shot_data.get("duration", 2.2)):
		load_cut(cut_index + 1)
	update_visuals(delta)
	subtitle.update_time(elapsed)
	audio.update_time(elapsed)
	if elapsed >= float(scene_data.get("duration", 6.0)):
		if loop_capture:
			elapsed = 0.0
		elif scene_index + 1 < scenes.size():
			transition_to(scene_index + 1)
		else:
			finish()

func create_playback_tween() -> Tween:
	return create_tween().set_speed_scale(playback_speed)

func set_playback_speed(speed: float) -> void:
	if playback_speed == speed:
		return
	playback_speed = speed
	speed_hint.text = "2× SPEED" if speed > 1.0 else "HOLD Space FOR 2×"
	speed_hint.modulate.a = 1.0 if speed > 1.0 else 0.65
	for tween: Tween in [fade_tween, flash_tween, bar_tween]:
		if tween != null and tween.is_valid():
			tween.set_speed_scale(speed)
	audio.set_playback_speed(speed)
	if score != null:
		score.set_playback_speed(speed)
	update_particle_speed()

func update_particle_speed() -> void:
	if shot != null:
		for particles: CPUParticles2D in shot.find_children("*", "CPUParticles2D", true, false):
			particles.speed_scale = playback_speed

func update_visuals(delta: float) -> void:
	var local_time: float = elapsed - cut_start
	var duration: float = maxf(0.01, float(shot_data.get("duration", 6.0)))
	var fraction: float = clampf(local_time / duration, 0.0, 1.0)
	var motion_time: float = total_time if loop_capture else local_time
	var fps: float = float(config.get("stepped_fps", 12.0))
	var stepped: float = floorf(motion_time * fps) / fps if fps > 0 else motion_time
	builder.update(motion_time, 0.5 if loop_capture else fraction, float(shot_data.get("pan", 1.0)), stepped)
	cinematic_text.update_time(local_time)
	# Optional soft dips for montage panels; music continues across every panel.
	var cut_fade: float = float(shot_data.get("cut_fade", 0.0)) if not cuts.is_empty() else 0.0
	var cut_opacity: float = 1.0
	if cut_fade > 0.0:
		cut_opacity = minf(smoothstep(0.0, cut_fade, local_time), 1.0-smoothstep(duration-cut_fade, duration, local_time))
	shot.modulate.a = cut_opacity
	cinematic_text.modulate.a = cut_opacity
	var zoom: float = lerpf(zoom_from, zoom_to, fraction) if not loop_capture else 1.04
	world.scale = Vector2.ONE * zoom
	world.position = Vector2(960, 540) + camera_tilt * (fraction - 0.5)
	if shake_cursor < shake_cues.size() and local_time >= float(shake_cues[shake_cursor].get("t", 0)):
		var cue: Dictionary = shake_cues[shake_cursor]
		shake(float(cue.get("strength", 5)), float(cue.get("duration", 0.5)))
		shake_cursor += 1
	shake_left = maxf(0.0, shake_left - delta)
	var amount: float = float(camera_data.get("continuous_shake", 0.0)) + shake_strength * pow(shake_left / shake_duration, 2)
	world.position += Vector2(shake_noise.get_noise_1d(total_time * 25), shake_noise.get_noise_1d(total_time * 25 + 100)) * amount
	if flash_cursor < flashes.size() and local_time >= float(flashes[flash_cursor].get("t", 0)):
		var cue: Dictionary = flashes[flash_cursor]
		flash(Color(cue.get("color", "#FF6A2B")), float(cue.get("duration", 0.1)))
		flash_cursor += 1
	if anchors_visible:
		for marker: Node2D in markers.get_children():
			var anchor: Node2D = marker.get_meta("anchor_node")
			marker.position = anchor.global_position

func shake(strength: float, duration: float) -> void:
	shake_strength = strength
	shake_duration = maxf(duration, 0.01)
	shake_left = shake_duration

func flash(color: Color, duration: float = 0.1) -> void:
	if flash_tween != null:
		flash_tween.kill()
	flash_rect.color = color
	flash_tween = create_playback_tween()
	flash_tween.tween_property(flash_rect, "color:a", 0.0, duration)

func transition_to(index: int) -> void:
	if finishing:
		return
	transitioning = true
	if fade_tween != null:
		fade_tween.kill()
	if scenes[index].get("transition", "dip") == "hard":
		black.color.a = 0.0
		load_scene(index)
		transitioning = false
		return
	var duration: float = float(config.get("transition_seconds", 0.3))
	fade_tween = create_playback_tween()
	fade_tween.tween_property(black, "color:a", 1.0, duration)
	fade_tween.tween_callback(func() -> void:
		load_scene(index)
		transitioning = false
	)
	fade_tween.tween_property(black, "color:a", 0.0, duration)

func finish() -> void:
	if finishing:
		return
	finishing = true
	var finish_duration: float = float(scene_data.get("finish_fade", config.get("transition_seconds", 0.3)))
	if score != null and not score.keep_playing:
		finish_duration = maxf(finish_duration, float(config.get("score", {}).get("fade_out", 1.8)))
	if score != null and not score.keep_playing:
		score.fade_out(finish_duration)
	if fade_tween != null:
		fade_tween.kill()
	fade_tween = create_playback_tween()
	fade_tween.tween_property(black, "color:a", 1.0, finish_duration)
	fade_tween.tween_callback(func() -> void:
		active = false
		audio.stop()
		if score != null and not score.keep_playing:
			score.stop()
		intro_finished.emit()
		_complete_intro()
	)

func _complete_intro() -> void:
	if next_scene_path.is_empty() or not ResourceLoader.exists(next_scene_path):
		return
	# A very early skip may beat the background load; wait behind the black fade.
	while next_scene_requested and ResourceLoader.load_threaded_get_status(next_scene_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if next_scene_requested and prepared_next_scene == null and ResourceLoader.load_threaded_get_status(next_scene_path) == ResourceLoader.THREAD_LOAD_LOADED:
		prepared_next_scene = ResourceLoader.load_threaded_get(next_scene_path) as PackedScene
	if open_storybook_at_destination:
		var packed := prepared_next_scene if prepared_next_scene != null else load(next_scene_path) as PackedScene
		if packed != null:
			var destination := packed.instantiate()
			if destination.has_method("prepare_storybook_opening"):
				destination.prepare_storybook_opening()
			if get_tree().change_scene_to_node(destination) != OK:
				destination.free()
			return
	if prepared_next_scene != null:
		get_tree().change_scene_to_packed(prepared_next_scene)
	else:
		get_tree().change_scene_to_file(next_scene_path)

func _input(event: InputEvent) -> void:
	if not active or finishing:
		return
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode
		if key == KEY_F3 and not event.shift_pressed:
			# Bare F3 is reserved for the global boss shortcut.
			if event.ctrl_pressed:
				anchors_visible = not anchors_visible
				markers.visible = anchors_visible
				get_viewport().set_input_as_handled()
			return
		if key >= KEY_F1 and key <= KEY_F8:
			var target: int = key - KEY_F1
			if target < scenes.size():
				transition_to(target)
			get_viewport().set_input_as_handled()
			return
	if loop_capture:
		return
	if event is InputEventKey and (event.physical_keycode == KEY_SPACE or event.keycode == KEY_SPACE):
		return
	var code: String = ""
	var pressed: bool = false
	if event is InputEventKey and not event.echo:
		code = "key:%d" % event.physical_keycode
		pressed = event.pressed
	elif event is InputEventJoypadButton and _input_devices.accepts(event) and event.button_index == JOY_BUTTON_A:
		code = "pad:%d:%d" % [event.device, event.button_index]
		pressed = event.pressed
	elif event is InputEventMouseButton and event.button_index < MOUSE_BUTTON_WHEEL_UP:
		code = "mouse:%d" % event.button_index
		pressed = event.pressed
	if not code.is_empty():
		if pressed:
			held_inputs[code] = true
		else:
			held_inputs.erase(code)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		input_focused = false
		held_inputs.clear()
		skip_elapsed = 0.0
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		input_focused = true

func _exit_tree() -> void:
	builder.release()

func _reset_device_hold() -> void:
	held_inputs.clear()
	skip_elapsed = 0.0
	if is_instance_valid(skip_ring): skip_ring.progress = 0.0

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")
