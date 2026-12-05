extends "res://scripts/intro/intro_sequence.gd"
## Independently playable Level 1 story intro; the main intro temporarily chains here.
signal story_intro_finished

const StoryBuilder = preload("res://scripts/intro/pabuji_layer_builder.gd")
const StoryAudio = preload("res://scripts/intro/story_audio_cue_player.gd")
var world_layer: CanvasLayer
var mood: CanvasModulate
var reveal: ColorRect
var reveal_material: ShaderMaterial
var vignette_material: ShaderMaterial
var grade_from: Color = Color.WHITE
var grade_to: Color = Color.WHITE
var grade_at: float = 0.0
var grade_duration: float = 1.0
var vignette_from: float = 0.5
var vignette_to: float = 0.5
var vignette_duration: float = 1.0
var proximity: Dictionary = {}
var proximity_fired: bool = false

func _init() -> void:
	sequence_path = "res://data/pabuji_intro.json"
	next_scene_path = "res://Levels/desert_level.tscn"
	builder = StoryBuilder.new()

func _ready() -> void:
	add_to_group("cursor_cutscene")
	var should_start: bool = autoplay
	autoplay = false
	super._ready()
	autoplay = should_start
	if scenes.is_empty():
		return
	world_layer = CanvasLayer.new()
	world_layer.name = "StoryWorld"
	world_layer.layer = 0
	add_child(world_layer)
	world.reparent(world_layer)
	mood = CanvasModulate.new()
	mood.name = "MoodGrade"
	world_layer.add_child(mood)
	hud.layer = 10
	vignette_material = (hud.get_node("Vignette") as ColorRect).material as ShaderMaterial
	remove_child(audio)
	audio.free()
	audio = StoryAudio.new()
	audio.name = "StoryAudioCues"
	add_child(audio)
	reveal = rect(hud, Color.WHITE, Vector2.ZERO, Vector2(1920, 1080))
	reveal.name = "LampReveal"
	reveal_material = ShaderMaterial.new()
	reveal_material.shader = preload("res://shaders/lamp_reveal.gdshader")
	reveal.material = reveal_material
	reveal.visible = false
	intro_finished.connect(func() -> void: story_intro_finished.emit())
	if should_start:
		start()

func start() -> void:
	if reveal != null:
		reveal.visible = false
	super.start()

func load_scene(index: int) -> void:
	var data: Dictionary = scenes[clampi(index, 0, scenes.size() - 1)]
	var grade: Dictionary = data.get("grade", {})
	grade_from = Color(grade.get("from", "#FFE6C8"))
	grade_to = Color(grade.get("to", "#FFE6C8"))
	grade_at = float(grade.get("t", 0.0))
	grade_duration = maxf(0.01, float(grade.get("duration", 1.0)))
	var vignette: Dictionary = data.get("vignette", {})
	vignette_from = float(vignette.get("from", 0.5))
	vignette_to = float(vignette.get("to", 0.5))
	vignette_duration = maxf(0.01, float(vignette.get("duration", 1.0)))
	proximity = data.get("proximity", {})
	proximity_fired = false
	super.load_scene(index)

func update_visuals(delta: float) -> void:
	super.update_visuals(delta)
	if mood != null:
		mood.color = grade_from.lerp(grade_to, clampf((elapsed - grade_at) / grade_duration, 0, 1))
	if vignette_material != null:
		vignette_material.set_shader_parameter("strength", lerpf(vignette_from, vignette_to, clampf(elapsed / vignette_duration, 0, 1)))

func _process(delta: float) -> void:
	super._process(delta)
	if not active or finishing or transitioning:
		return
	if not proximity.is_empty() and not proximity_fired:
		var x: float = lerpf(float(proximity.get("from_x", 0.25)), float(proximity.get("to_x", 0.58)), clampf(elapsed / float(proximity.get("duration", 6.0)), 0, 1))
		if absf(x - float(proximity.get("target_x", 0.72))) <= float(proximity.get("threshold", 0.15)):
			proximity_fired = true
			audio.play_cue(proximity.get("audio", {}))
	if scene_data.has("advance_at") and elapsed >= float(scene_data.advance_at) and scene_index + 1 < scenes.size():
		transition_to(scene_index + 1)
	elif scene_data.has("finish_at") and elapsed >= float(scene_data.finish_at):
		finish()

func transition_to(index: int) -> void:
	if finishing:
		return
	if fade_tween != null:
		fade_tween.kill()
	reveal.visible = false
	var enter: Dictionary = scenes[index].get("enter", {})
	var mode: String = str(enter.get("mode", "dip"))
	if mode == "lamp_reveal":
		load_scene(index)
		black.color.a = 0.0
		var anchor: Array = enter.get("anchor", [0.3, 0.4])
		reveal_material.set_shader_parameter("center", Vector2(float(anchor[0]), float(anchor[1])))
		reveal_material.set_shader_parameter("softness", float(enter.get("softness", 0.075)))
		reveal_material.set_shader_parameter("edge_color", Color(enter.get("edge_color", "#FF6A2B")))
		reveal_material.set_shader_parameter("radius", 0.0)
		reveal.visible = true
		transitioning = false
		fade_tween = create_playback_tween()
		fade_tween.tween_method(set_reveal_radius, 0.0, 2.3, float(enter.get("duration", 1.0)))
		fade_tween.tween_callback(func() -> void: reveal.visible = false)
	elif mode == "hard":
		load_scene(index)
		black.color.a = 0.0
		transitioning = false
	elif mode == "cut":
		load_scene(index)
		black.color.a = 0.0
		transitioning = false
		flash(Color(enter.get("flash_color", "#C8E8F0")), float(enter.get("flash_duration", 0.1)))
		shake(float(enter.get("shake_strength", 10)), float(enter.get("shake_duration", 0.4)))
	else:
		transitioning = true
		var duration: float = float(enter.get("duration", 0.25))
		fade_tween = create_playback_tween()
		fade_tween.tween_property(black, "color:a", 1.0, duration)
		fade_tween.tween_callback(func() -> void:
			load_scene(index)
			transitioning = false
		)
		fade_tween.tween_property(black, "color:a", 0.0, duration)

func set_reveal_radius(value: float) -> void:
	reveal_material.set_shader_parameter("radius", value)

func finish() -> void:
	if reveal != null:
		reveal.visible = false
	super.finish()

func stop() -> void:
	if reveal != null:
		reveal.visible = false
	super.stop()
