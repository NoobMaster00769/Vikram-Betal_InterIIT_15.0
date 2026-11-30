extends Node
## Preserve the live forest and its story index through Marvi's playable tale.
const CASTLE_PATH = "res://Levels/Castle_Level.tscn"
const FOREST_PATH = "res://Levels/vikram_main_level.tscn"
var suspended_forest: Node2D
var return_encounter: Node
var castle: Node2D

func enter_castle(forest: Node2D,encounter: Node) -> void:
	suspended_forest = forest
	return_encounter = encounter
	var tree := get_tree()
	forest.get_parent().remove_child(forest)
	castle = load(CASTLE_PATH).instantiate()
	tree.root.add_child(castle)
	tree.current_scene = castle

func return_from_castle(level: Node2D) -> void:
	castle = level
	_return_to_forest.call_deferred()

func _return_to_forest() -> void:
	var tree := get_tree()
	if is_instance_valid(castle):
		tree.root.remove_child(castle)
		castle.queue_free()
	var forest: Node2D = suspended_forest
	var fresh := forest == null
	if fresh:
		forest = load(FOREST_PATH).instantiate()
	tree.root.add_child(forest)
	tree.current_scene = forest
	if fresh:
		return_encounter = forest.get_node("BetalTreeEncounter")
		return_encounter.question_checkpoint = return_encounter.shrine_point
	forest.player.global_position = return_encounter.question_checkpoint
	if not forest.player.carrying_betal:
		return_encounter._capture_betal()
	forest.camera_position = Vector2(forest.player.position.x+25,-78)
	forest.camera.position = forest.camera_position
	forest.camera.make_current()
	forest.camera.force_update_scroll()
	suspended_forest = null
	return_encounter.resume_marvi_from_castle()
	queue_free()

func _exit_tree() -> void:
	if is_instance_valid(suspended_forest) and not suspended_forest.is_inside_tree():
		suspended_forest.free()
