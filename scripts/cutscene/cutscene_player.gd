extends CanvasLayer
## Reusable overlay. Owns its pause lease and removes every rendered node on finish.
signal sequence_finished(sequence_id: String)
signal cue_emitted(cue_name: String)
signal sequence_handoff(sequence_id: String, data: Dictionary)

const Renderer = preload("res://scripts/cutscene/sequence_renderer.gd")
const PabujiRenderer = preload("res://scripts/intro/pabuji_intro.gd")
const MarviRenderer = preload("res://scripts/intro/marvi_intro.gd")
const RevealRenderer = preload("res://scripts/finale/betal_reveal_renderer.gd")
const BowRenderer = preload("res://scripts/finale/bow_trap_renderer.gd")
const EndingRenderer = preload("res://scripts/finale/ending_renderer.gd")
var renderer: Node2D
var playing: bool = false
var sequence_id: String = ""
var previous_paused: bool = false
var pause_owned: bool = false
var saved_tree: SceneTree
var generation: int = 0

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func play(json_path: String, start_data: Dictionary = {}) -> void:
	stop()
	var file: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	var data: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
	if not data is Dictionary or not data.get("scenes", []) is Array or data.get("scenes", []).is_empty():
		push_warning("Cutscene data missing or invalid: " + json_path)
		sequence_finished.emit.call_deferred(json_path.get_file().get_basename())
		return
	sequence_id = str(data.get("id", json_path.get_file().get_basename()))
	saved_tree = get_tree()
	previous_paused = saved_tree.paused
	pause_owned = true
	if bool(data.get("pause_game", true)):
		saved_tree.paused = true
	playing = true
	visible = true
	generation += 1
	var run: int = generation
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "OpaqueBackdrop"
	backdrop.size = Vector2(1920, 1080)
	backdrop.color = Color.BLACK
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	match str(data.get("renderer_type","")):
		"pabuji": renderer = PabujiRenderer.new()
		"marvi": renderer = MarviRenderer.new()
		"betal_reveal": renderer = RevealRenderer.new()
		"bow_trap": renderer = BowRenderer.new()
		"ending": renderer = EndingRenderer.new()
		_: renderer = Renderer.new()
	renderer.name = "SequenceRenderer"
	renderer.autoplay = false
	renderer.next_scene_path = ""
	renderer.sequence_path = json_path
	if renderer.has_method("configure_start_data"):
		renderer.configure_start_data(start_data)
	add_child(renderer)
	renderer.world_layer.layer = layer + 1
	renderer.hud.layer = layer + 2
	if renderer.has_signal("cue_emitted"):
		renderer.connect("cue_emitted", func(cue: String) -> void: cue_emitted.emit(cue))
	renderer.intro_finished.connect(func() -> void:
		if run != generation or not playing:
			return
		var completed_id: String = sequence_id
		var handoff: Dictionary = data.get("handoff", {}).duplicate(true)
		stop()
		if not handoff.is_empty():
			sequence_handoff.emit(completed_id, handoff)
		sequence_finished.emit(completed_id)
	)
	renderer.start()

func stop() -> void:
	generation += 1
	playing = false
	visible = false
	if is_instance_valid(renderer):
		renderer.stop()
		renderer.world_layer.visible = false
		renderer.hud.visible = false
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	renderer = null
	if pause_owned and is_instance_valid(saved_tree):
		saved_tree.paused = previous_paused
	pause_owned = false

func _input(event: InputEvent) -> void:
	if playing and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		# The renderer receives input before its parent; consume it before game UI does.
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if pause_owned and is_instance_valid(saved_tree):
		saved_tree.paused = previous_paused
	pause_owned = false
