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
var carried_score: Node
var carry_target: String = ""

func _ready() -> void:
	add_to_group("cursor_overlay")
	add_to_group("cursor_cutscene")
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func play(json_path: String, start_data: Dictionary = {}, pause_game: bool = true) -> void:
	var continuing: bool = is_instance_valid(carried_score) and json_path.get_file().get_basename() == carry_target
	stop(continuing)
	var file: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	var data: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
	if not data is Dictionary or not data.get("scenes", []) is Array or data.get("scenes", []).is_empty():
		stop()
		push_warning("Cutscene data missing or invalid: " + json_path)
		sequence_finished.emit.call_deferred(json_path.get_file().get_basename())
		return
	sequence_id = str(data.get("id", json_path.get_file().get_basename()))
	saved_tree = get_tree()
	previous_paused = saved_tree.paused
	pause_owned = true
	if pause_game and bool(data.get("pause_game", true)):
		saved_tree.paused = true
	playing = true
	get_node("/root/GameplayCursor").hide_for_cutscene()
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
	if continuing and renderer.score != null and renderer.score.stream_path == carried_score.stream_path:
		var replaced: Node = renderer.score
		replaced.stop()
		renderer.remove_child(replaced)
		replaced.queue_free()
		carried_score.reparent(renderer)
		renderer.score = carried_score
		carried_score.continuation = true
		carried_score = null
		carry_target = ""
	elif is_instance_valid(carried_score):
		carried_score.stop()
		carried_score.queue_free()
		carried_score = null
	var continue_to: String = str(data.get("settings",{}).get("score",{}).get("continue_to",""))
	if renderer.score != null:
		renderer.score.keep_playing = not continue_to.is_empty()
	renderer.world_layer.layer = layer + 1
	renderer.hud.layer = layer + 2
	if renderer.has_signal("cue_emitted"):
		renderer.connect("cue_emitted", func(cue: String) -> void: cue_emitted.emit(cue))
	renderer.intro_finished.connect(func() -> void:
		if run != generation or not playing:
			return
		var completed_id: String = sequence_id
		var handoff: Dictionary = data.get("handoff", {}).duplicate(true)
		if renderer.score != null and not continue_to.is_empty():
			carried_score = renderer.score
			carried_score.set_playback_speed(1.0)
			renderer.score = null
			carried_score.reparent(self)
			carry_target = continue_to
		stop(is_instance_valid(carried_score))
		if not handoff.is_empty():
			sequence_handoff.emit(completed_id, handoff)
		sequence_finished.emit(completed_id)
	)
	renderer.start()

func stop(preserve_score: bool = false) -> void:
	if not preserve_score and is_instance_valid(carried_score): carried_score.stop()
	generation += 1
	playing = false
	visible = false
	if is_instance_valid(renderer):
		renderer.stop()
		renderer.world_layer.visible = false
		renderer.hud.visible = false
	for child: Node in get_children():
		if preserve_score and child == carried_score: continue
		remove_child(child)
		child.queue_free()
	renderer = null
	if not preserve_score:
		carried_score = null
		carry_target = ""
	if pause_owned and is_instance_valid(saved_tree):
		saved_tree.paused = previous_paused
	pause_owned = false

func _input(event: InputEvent) -> void:
	if playing and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		# The renderer receives input before its parent; consume it before game UI does.
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if is_instance_valid(carried_score): carried_score.stop()
	if pause_owned and is_instance_valid(saved_tree):
		saved_tree.paused = previous_paused
	pause_owned = false
