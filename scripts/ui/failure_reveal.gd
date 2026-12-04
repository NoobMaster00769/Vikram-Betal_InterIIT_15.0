extends Control
## The mask and the illustrated quill share the same normalized travel.
const INK := preload("res://shaders/failure_ink.gdshader")
const RESPAWN := preload("res://shaders/failure_respawn.gdshader")
const Snapshot := preload("res://scripts/ui/failure_snapshot.gd")
const DURATION := 1.2
const PENCIL := preload("res://assets/audio/book/pencil.wav")
const BRUSH_SOUNDS := [
	preload("res://assets/audio/book/stroke_1.wav"),
	preload("res://assets/audio/book/stroke_2.wav"),
	preload("res://assets/audio/book/stroke_3.wav"),
	preload("res://assets/audio/book/sweep.wav"),
]
const BRUSH_PATHS := {
	&"lower_path": Vector4(1.0, 0.81, 0.38, 0.63),
	&"middle_path": Vector4(0.0, 0.54, 0.64, 0.39),
	&"upper_path": Vector4(0.71, 0.0, 0.77, 0.51),
}
var _brush_order: Array[int] = [0, 1, 2]
var _brush_cues := PackedFloat32Array()
var _brush_cue := 0
var _bands := 14
var _sketch_direction := Vector2.ONE
var _sketch_wave := Vector2(0.0, 0.014)
var _drawing_sound: AudioStreamPlayer

var frame: Snapshot.Frame
var _elapsed := 0.0
var _drawing := false
var _ink := ShaderMaterial.new()
var _respawn: ShaderMaterial
var _drawing_material: ShaderMaterial
var _respawn_surface: ColorRect
@onready var print_surface: ColorRect = $Print
@onready var quill: Control = $"../QuillArea/Quill"

func _ready() -> void:
	set_process(false)

func start(snapshot: Snapshot.Frame, reduced_motion: bool, use_ink: bool) -> void:
	frame = snapshot
	if use_ink and not INK.get_shader_uniform_list().is_empty():
		_ink.shader = INK
		_set_death_source(_ink)
		print_surface.material = _ink
		_drawing_material = _ink
	else:
		var crop := AtlasTexture.new()
		crop.atlas = frame.texture
		crop.region = frame.book_rect
		var print_photo := TextureRect.new()
		print_photo.texture = crop
		print_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		print_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(print_photo)
		print_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		print_surface.hide()
	_start_drawing(reduced_motion)

func draw_spawn(book: TextureRect, crop: Rect2, subject: Vector2, reduced_motion: bool) -> void:
	begin_respawn(book)
	print_surface.hide()
	_drawing_material = _respawn
	_respawn.set_shader_parameter("opening_crop", Vector4(crop.position.x, crop.position.y, crop.size.x, crop.size.y))
	set_spawn_framing(0.0)
	compose_respawn(1.0, 1.0, subject)
	_start_drawing(reduced_motion)

func _start_drawing(reduced_motion: bool) -> void:
	_elapsed = 0.0
	_drawing = _drawing_material != null and not reduced_motion
	if _drawing:
		_bands = randi_range(11, 17)
		_sketch_direction = _random_direction()
		_sketch_wave = Vector2(randf_range(0.0, TAU), randf_range(0.010, 0.028))
		_drawing_material.set_shader_parameter("bands", float(_bands))
		_drawing_material.set_shader_parameter("sketch_direction", _sketch_direction)
		_drawing_material.set_shader_parameter("sketch_wave", _sketch_wave)
		_drawing_sound = _play_sound(PENCIL, randf_range(-14.0, -12.0), randf_range(0.94, 1.06))
		_render(0.0)
	else:
		finish()
	set_process(_drawing)

func can_animate_retry() -> bool:
	return frame != null and _ink.shader != null and can_draw_spawn()

func can_draw_spawn() -> bool:
	return not RESPAWN.get_shader_uniform_list().is_empty()

func finish_for_retry(progress: float, initial: float) -> void:
	if not _drawing:
		return
	set_process(false)
	var eased := smoothstep(0.0, 1.0, progress)
	_render(lerpf(initial, 1.0, eased))
	quill.modulate.a = 1.0 - eased
	if progress >= 1.0:
		finish()

func drawing_progress() -> float:
	return clampf(_elapsed / DURATION, 0.0, 1.0) if _drawing else 1.0

func begin_respawn(book: TextureRect) -> void:
	_respawn = ShaderMaterial.new()
	_respawn.shader = RESPAWN
	_randomize_brush()
	var on_paper := book.get_global_transform().affine_inverse() * get_global_transform()
	_respawn.set_shader_parameter("paper_source", book.texture)
	_respawn.set_shader_parameter("paper_origin", on_paper.origin / book.size)
	_respawn.set_shader_parameter("paper_u", on_paper.x * size.x / book.size)
	_respawn.set_shader_parameter("paper_v", on_paper.y * size.y / book.size)
	_respawn.set_shader_parameter("paper_tint", Vector3(book.modulate.r, book.modulate.g, book.modulate.b))
	_respawn_surface = ColorRect.new()
	_respawn_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_respawn_surface.material = _respawn
	add_child(_respawn_surface)
	_respawn_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func focus_death(amount: float) -> void:
	_ink.set_shader_parameter("focus", amount)

func compose_respawn(ink: float, focus: float, subject: Vector2) -> void:
	_respawn.set_shader_parameter("focus", focus)
	_respawn.set_shader_parameter("reveal", ink)
	_respawn.set_shader_parameter("destination_subject", subject)

func _random_direction() -> Vector2:
	return Vector2(1.0 if randf() < 0.5 else -1.0, 1.0 if randf() < 0.5 else -1.0)

func _randomize_brush() -> void:
	_brush_cue = 0
	_brush_order.shuffle()
	_brush_cues = PackedFloat32Array([
		0.0, randf_range(0.205, 0.235), randf_range(0.425, 0.465), randf_range(0.65, 0.68), 1.0,
	])
	var starts := Vector4(0.0, 0.0, 0.0, _brush_cues[3])
	var ends := Vector3.ZERO
	for step in _brush_order.size():
		var stroke := _brush_order[step]
		starts[stroke] = _brush_cues[step]
		ends[stroke] = _brush_cues[step + 1]
	_respawn.set_shader_parameter("brush_starts", starts)
	_respawn.set_shader_parameter("brush_ends", ends)
	_respawn.set_shader_parameter("brush_direction", _random_direction())
	for parameter: StringName in BRUSH_PATHS:
		var path: Vector4 = BRUSH_PATHS[parameter]
		var origin := Vector2(path.x, path.y)
		var edge := Vector2.RIGHT if origin.y == 0.0 else Vector2.DOWN
		var start := origin + edge * randf_range(-0.16, 0.16)
		var travel := (Vector2(path.z, path.w) - origin).rotated(randf_range(-0.24, 0.24))
		var end := (start + travel * randf_range(0.65, 1.35)).clamp(Vector2(0.10, 0.10), Vector2(0.90, 0.90))
		_respawn.set_shader_parameter(parameter, Vector4(start.x, start.y, end.x, end.y))
	_respawn.set_shader_parameter("sweep_tilt", randf_range(0.36, 0.64))
	_respawn.set_shader_parameter("brush_shape", Vector4(
		randf_range(0.85, 1.15), randf_range(0.70, 1.30), randf_range(0.0, 64.0), randf_range(0.07, 0.18)))

func compose_brush(progress: float, duration: float, subject: Vector2) -> void:
	compose_respawn(1.0 - progress, 1.0, subject)
	if _brush_cue >= BRUSH_SOUNDS.size() or progress < _brush_cues[_brush_cue]:
		return
	while _brush_cue + 1 < BRUSH_SOUNDS.size() and progress >= _brush_cues[_brush_cue + 1]:
		_brush_cue += 1
	if progress >= 1.0:
		return
	var stroke := _brush_order[_brush_cue] if _brush_cue < _brush_order.size() else _brush_cue
	var stream: AudioStream = BRUSH_SOUNDS[stroke]
	var stroke_duration := (_brush_cues[_brush_cue + 1] - _brush_cues[_brush_cue]) * duration
	var pitch := maxf(randf_range(0.96, 1.06), stream.get_length() / stroke_duration)
	_play_sound(stream, randf_range(-14.0, -12.0), pitch)
	_brush_cue += 1

func _play_sound(stream: AudioStream, volume: float, pitch: float) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = volume
	sound.pitch_scale = pitch
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
	return sound

func set_spawn_framing(amount: float) -> void:
	_respawn.set_shader_parameter("screen_mapping", amount)

func release_death_source() -> void:
	_ink.set_shader_parameter("death_source", null)
	print_surface.hide()
	frame = null

func fade_respawn(alpha: float) -> void:
	_respawn.set_shader_parameter("opacity", alpha)

func _set_death_source(material: ShaderMaterial) -> void:
	var crop := frame.book_uv()
	material.set_shader_parameter("death_source", frame.texture)
	material.set_shader_parameter("death_region", Vector4(crop.position.x, crop.position.y, crop.size.x, crop.size.y))
	material.set_shader_parameter("subject_uv", frame.subject_uv)

func finish() -> void:
	_drawing = false
	if is_instance_valid(_drawing_sound):
		_drawing_sound.queue_free()
		_drawing_sound = null
	if _drawing_material != null:
		_render(1.0)
	set_process(false)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION:
		finish()
	else:
		_render(_elapsed / DURATION)

func _render(progress: float) -> void:
	var parameter := "draw_progress" if _drawing_material == _respawn else "reveal"
	_drawing_material.set_shader_parameter(parameter, progress)
	var band_progress := progress * _bands
	var row := mini(floori(band_progress), _bands - 1)
	var travel := clampf(band_progress - row, 0.0, 1.0)
	var y := (row + 0.5) / _bands
	var stagger := sin(y * 210.0 + row * 2.5 + _sketch_wave.x) * _sketch_wave.y
	var x := clampf(travel - stagger, 0.0, 1.0)
	var tip := Vector2(x if row % 2 == 0 else 1.0 - x, y)
	tip = Vector2(0.5, 0.5) + (tip - Vector2(0.5, 0.5)) * _sketch_direction
	quill.position = position + tip * size - quill.get_parent().position
	quill.rotation = lerpf(0.10, -0.85, tip.x)
	quill.scale = Vector2.ONE * 0.82
	quill.visible = _drawing

func _on_quill_draw() -> void:
	quill.draw_colored_polygon(PackedVector2Array([
		Vector2.ZERO, Vector2(10, -34), Vector2(4, -52), Vector2(12, -78),
		Vector2(33, -102), Vector2(60, -116), Vector2(56, -91),
		Vector2(42, -70), Vector2(32, -69), Vector2(36, -61),
		Vector2(16, -40),
	]), Color("4b2c1c"))
	quill.draw_colored_polygon(PackedVector2Array([
		Vector2(14, -40), Vector2(13, -66), Vector2(32, -93), Vector2(54, -109),
		Vector2(43, -84), Vector2(27, -69), Vector2(32, -63),
	]), Color("986b45"))
	quill.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(18, -54), Vector2(35, -83), Vector2(54, -109)]), Color("d7ae75"), 2.5, true)
	quill.draw_line(Vector2.ZERO, Vector2(6, -17), Color("32190e"), 3.0, true)
