extends "res://scripts/intro/marvi_intro.gd"
const NachiketaBuilder = preload("res://scripts/cutscene/nachiketa_layer_builder.gd")
var camera_steps: Array = []

func _init() -> void:
	builder = NachiketaBuilder.new()
	next_scene_path = ""
	autoplay = false

func load_scene(index: int) -> void:
	camera_steps = scenes[clampi(index,0,scenes.size()-1)].get("camera",{}).get("steps",[])
	super.load_scene(index)

func update_visuals(delta: float) -> void:
	super.update_visuals(delta)
	var extra_zoom: float = 0.0
	for cue: Dictionary in camera_steps:
		extra_zoom += smoothstep(float(cue.get("t",0)),float(cue.get("t",0))+float(cue.get("duration",.18)),elapsed)*float(cue.get("amount",.03))
	world.scale += Vector2.ONE*extra_zoom
	world.position -= camera_pivot*extra_zoom
	if anchors_visible:
		for marker: Node2D in markers.get_children():
			var anchor: Node2D = marker.get_meta("anchor_node")
			marker.position = anchor.global_position

func _input(event: InputEvent) -> void:
	if not active or finishing:
		return
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var index: int = event.keycode-KEY_1
			if index < scenes.size():
				transition_to(index)
			get_viewport().set_input_as_handled()
			return
		if event.keycode >= KEY_F1 and event.keycode <= KEY_F8 and event.keycode != KEY_F3:
			return
	super._input(event)
