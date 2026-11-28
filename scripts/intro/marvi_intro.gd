extends "res://scripts/intro/pabuji_intro.gd"
## Reuses story timing, mood isolation, skip handling, and story_intro_finished.
const MarviBuilder = preload("res://scripts/intro/marvi_layer_builder.gd")
var camera_pivot: Vector2 = Vector2.ZERO
var event_offset: Vector2 = Vector2.ZERO
var event_at: float = 0.0
var event_duration: float = 1.0
var pullback_amount: float = 0.0
var pullback_at: float = 4.2
var pullback_duration: float = .35

func _init() -> void:
	sequence_path = "res://data/marvi_intro.json"
	next_scene_path = "res://scenes/levels/Level2_Marvi.tscn"
	builder = MarviBuilder.new()

func load_scene(index: int) -> void:
	var data: Dictionary = scenes[clampi(index, 0, scenes.size() - 1)]
	var camera: Dictionary = data.get("camera", {})
	camera_pivot = builder.vec(camera.get("pivot", [.5,.5])) * Vector2(1920,1080) - Vector2(960,540)
	var event: Dictionary = camera.get("pan_event", {})
	event_offset = builder.vec(event.get("offset", [0,0]))
	event_at = float(event.get("t", 0))
	event_duration = maxf(.01, float(event.get("duration", 1)))
	var pullback: Dictionary = camera.get("pullback", {})
	pullback_amount = float(pullback.get("amount", 0))
	pullback_at = float(pullback.get("t", 4.2))
	pullback_duration = maxf(.01, float(pullback.get("duration", .35)))
	super.load_scene(index)

func update_visuals(delta: float) -> void:
	super.update_visuals(delta)
	var zoom: float = world.scale.x - pullback_amount * smoothstep(pullback_at, pullback_at + pullback_duration, elapsed)
	world.scale = Vector2.ONE * zoom
	world.position -= camera_pivot * (zoom - 1.0)
	world.position += event_offset * smoothstep(event_at, event_at + event_duration, elapsed)
	if anchors_visible:
		for marker: Node2D in markers.get_children():
			var anchor: Node2D = marker.get_meta("anchor_node")
			marker.position = anchor.global_position
