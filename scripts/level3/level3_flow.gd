extends Node
signal level_story_complete

@export_file("*.json") var intro_json: String = "res://data/nachiketa_intro.json"
@export_file("*.json") var mid_json: String = "res://data/nachiketa_mid.json"
@export_file("*.tscn") var betal_question_scene_path: String = ""
@export var autoplay: bool = true

const Player = preload("res://scenes/cutscene/CutscenePlayer.tscn")
var player: CanvasLayer
var phase: String = "idle"

func _ready() -> void:
	player = Player.instantiate() as CanvasLayer
	add_child(player)
	player.sequence_finished.connect(_on_sequence_finished)
	if autoplay:
		start_story()

func start_story() -> void:
	phase = "intro"
	player.play(intro_json)

func _on_sequence_finished(_sequence_id: String) -> void:
	if phase == "intro":
		phase = "mid"
		player.play(mid_json)
	elif phase == "mid":
		phase = "complete"
		level_story_complete.emit()
		if not betal_question_scene_path.is_empty() and ResourceLoader.exists(betal_question_scene_path):
			get_tree().change_scene_to_file(betal_question_scene_path)
