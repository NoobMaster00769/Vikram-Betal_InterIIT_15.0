extends Node
const PLAYER: PackedScene = preload("res://scenes/cutscene/CutscenePlayer.tscn")
@export_file("*.json") var sequence_path: String = "res://data/betal_reveal.json"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var backdrop: ColorRect = ColorRect.new()
	backdrop.size = Vector2(1920,1080)
	backdrop.color = Color.BLACK
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var player: CanvasLayer = PLAYER.instantiate()
	add_child(player)
	player.play.call_deferred(sequence_path)
