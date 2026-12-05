extends "res://scripts/cutscene/sequence_renderer.gd"
const RevealBuilder = preload("res://scripts/finale/reveal_layer_builder.gd")
const EyeReveal = preload("res://scripts/cutscene/eye_reveal.gd")
var eye: ColorRect
var closing_started: bool = false
var closing_data: Dictionary = {}

func _init() -> void:
	builder = RevealBuilder.new()
	sequence_path = "res://data/betal_reveal.json"

func _ready() -> void:
	super._ready()
	eye = EyeReveal.new()
	hud.add_child(eye)

func load_scene(index: int) -> void:
	if eye != null: eye.reset()
	closing_started = false
	closing_data = scenes[clampi(index,0,scenes.size()-1)].get("eye_close",{})
	super.load_scene(index)

func transition_to(index: int) -> void:
	if finishing: return
	var enter: Dictionary = scenes[index].get("enter",{})
	if enter.get("mode","") != "eye_reveal":
		if eye != null: eye.reset()
		super.transition_to(index)
		if enter.has("flash_color") and enter.get("mode","") == "dip":
			fade_tween.tween_callback(func() -> void: flash(Color(enter.flash_color),.1))
		return
	if fade_tween != null: fade_tween.kill()
	load_scene(index)
	black.color.a = 0
	transitioning = false
	eye.reveal_at(builder.vec(enter.get("anchor",[.31,.28])),true,float(enter.get("duration",1.0)))

func update_visuals(delta: float) -> void:
	super.update_visuals(delta)
	if not closing_data.is_empty() and not closing_started and elapsed >= float(closing_data.get("t",8.2)) and eye != null:
		closing_started = true
		eye.reveal_at(builder.vec(closing_data.get("anchor",[.31,.28])),false,float(closing_data.get("duration",.5)),Color(closing_data.get("color","#3FD0C9")))

func set_playback_speed(speed: float) -> void:
	super.set_playback_speed(speed)
	if eye != null:
		eye.set_playback_speed(speed)

func finish() -> void:
	if eye != null: eye.reset()
	super.finish()

func stop() -> void:
	if eye != null: eye.reset()
	super.stop()
