extends Node
## Preserve the third forest encounter through Pabuji's playable rescue.
const DESERT_PATH := "res://Levels/desert_level.tscn"
const FOREST_PATH := "res://Levels/vikram_main_level.tscn"
var suspended_forest: Node2D
var return_encounter: Node
var desert: Node2D
var returning: bool = false

func enter_desert(forest: Node2D, encounter: Node) -> void:
 suspended_forest = forest
 return_encounter = encounter
 var tree := get_tree()
 forest.get_parent().remove_child(forest)
 desert = load(DESERT_PATH).instantiate()
 tree.root.add_child(desert)
 tree.current_scene = desert

func return_from_desert(level: Node2D) -> void:
 if returning:
  return
 returning = true
 desert = level
 _return_to_forest.call_deferred()

func _return_to_forest() -> void:
 var tree := get_tree()
 var forest: Node2D = suspended_forest
 var fresh := forest == null
 if fresh:
  forest = load(FOREST_PATH).instantiate()
 tree.root.add_child(forest)
 tree.current_scene = forest
 if is_instance_valid(desert):
  desert.ending.carry_rescue_bells(forest)
  tree.root.remove_child(desert)
  desert.queue_free()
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
 return_encounter.resume_pabuji_from_desert()
 queue_free()

func _exit_tree() -> void:
 if is_instance_valid(suspended_forest) and not suspended_forest.is_inside_tree():
  suspended_forest.free()
