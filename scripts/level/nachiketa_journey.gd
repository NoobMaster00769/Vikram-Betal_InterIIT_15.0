extends Node
## Keep the exact forest encounter alive while its tale becomes playable.
const HELL_PATH: String = "res://Levels/hell_level.tscn"
const FOREST_PATH: String = "res://Levels/vikram_main_level.tscn"
var suspended_forest: Node2D
var return_encounter: Node
var hell: Node2D

func enter_hell(forest: Node2D, encounter: Node) -> void:
	suspended_forest = forest
	return_encounter = encounter
	var tree: SceneTree = get_tree()
	forest.get_parent().remove_child(forest)
	hell = load(HELL_PATH).instantiate()
	tree.root.add_child(hell)
	tree.current_scene = hell
	hell.boat_departed.connect(_on_boat_departed)

func _on_boat_departed() -> void:
	_return_to_forest.call_deferred()

func return_from_standalone(level: Node2D) -> void:
	hell = level
	_return_to_forest.call_deferred()

func _return_to_forest() -> void:
	var tree: SceneTree = get_tree()
	if is_instance_valid(hell):
		tree.root.remove_child(hell)
		hell.queue_free()
	var forest: Node2D = suspended_forest
	var fresh: bool = forest == null
	if fresh:
		forest = load(FOREST_PATH).instantiate()
	tree.root.add_child(forest)
	tree.current_scene = forest
	if fresh:
		return_encounter = forest.get_node("BetalTreeEncounter")
		return_encounter.completed = true
		return_encounter.question_checkpoint = return_encounter.shrine_point
		forest.player.global_position = return_encounter.question_checkpoint
		return_encounter._capture_betal()
	forest.camera.make_current()
	suspended_forest = null
	return_encounter.resume_nachiketa_from_hell()
	queue_free()

func _exit_tree() -> void:
	# Quitting during hell must not leave an orphaned forest in memory.
	if is_instance_valid(suspended_forest) and not suspended_forest.is_inside_tree():
		suspended_forest.free()
