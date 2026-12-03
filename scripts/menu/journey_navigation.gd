extends RefCounted

const MENU_PATH := "res://scenes/menu/MainMenu.tscn"
const JOURNEYS := [
	"res://scripts/level/marvi_journey.gd",
	"res://scripts/level/pabuji_journey.gd",
	"res://scripts/level/nachiketa_journey.gd",
]

static func return_to_menu(tree: SceneTree) -> Error:
	return change_journey(tree, MENU_PATH)

static func change_journey(tree: SceneTree, scene_path: String) -> Error:
	var result := tree.change_scene_to_file(scene_path)
	if result != OK:
		return result
	# These coordinators can own a forest scene detached from the tree.
	for node in tree.root.get_children():
		var script := node.get_script() as Script
		if script != null and script.resource_path in JOURNEYS:
			node.queue_free()
	return OK
