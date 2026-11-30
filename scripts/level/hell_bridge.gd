extends "res://scripts/level/reactive_bridge.gd"
## Reuses the jungle's damped spring and plank rendering.
@export var art_path: NodePath = NodePath("../RopeBridge")
@export var player_path: NodePath = NodePath("../Vikram")
@export_range(0.0, 8.0, 0.1) var weight: float = 5.5

func _ready() -> void:
	var art := get_node(art_path) as TileMapLayer
	var actor := get_node(player_path) as CharacterBody2D
	var deck := PackedVector2Array()
	for shape in $DeckCollision.get_children():
		if shape is CollisionPolygon2D:
			deck.append(shape.polygon[0])
	var last: CollisionPolygon2D = $DeckCollision.get_child(-1)
	deck.append(last.polygon[1])
	modulate = art.modulate
	process_mode = Node.PROCESS_MODE_PAUSABLE
	configure(art, deck, actor, weight, actor.get_node("Camera2D").zoom.x)
