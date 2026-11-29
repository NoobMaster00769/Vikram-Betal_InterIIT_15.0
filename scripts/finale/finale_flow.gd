extends Node
signal reveal_finished
@export_file("*.json") var reveal_json: String = "res://data/betal_reveal.json"
@export_file("*.json") var boss_intro_json: String = ""
var cutscene_player: CanvasLayer
var playing: bool = false
var completed: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cutscene_player.sequence_finished.connect(_on_sequence_finished)

func on_third_answer_correct() -> void:
	if playing or completed: return
	playing = true
	cutscene_player.play(reveal_json)

func _on_sequence_finished(sequence_id: String) -> void:
	if not playing or sequence_id != "betal_reveal": return
	playing = false
	completed = true
	reveal_finished.emit()

# Future boss handoff: call cutscene_player.play(boss_intro_json) here once
# that separate sequence exists, instead of returning to forest control.
# func start_boss_intro() -> void:
# 	cutscene_player.play(boss_intro_json)
