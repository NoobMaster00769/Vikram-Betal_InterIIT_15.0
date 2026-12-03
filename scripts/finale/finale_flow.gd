extends Node
signal reveal_finished
signal boss_intro_finished(data: Dictionary)
signal game_complete
@export_file("*.json") var reveal_json: String = "res://data/betal_reveal.json"
@export_file("*.json") var boss_intro_json: String = "res://data/bow_trap.json"
var cutscene_player: CanvasLayer
var playing: bool = false
var completed: bool = false
var ending_started: bool = false
var before_credits: Callable
@export_file("*.json") var defeat_json: String = "res://data/boss_defeat.json"
@export_file("*.json") var credits_json: String = "res://data/credits.json"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cutscene_player.sequence_finished.connect(_on_sequence_finished)
	cutscene_player.sequence_handoff.connect(_on_sequence_handoff)

func on_third_answer_correct() -> void:
	if playing or completed: return
	playing = true
	cutscene_player.play(reveal_json)

func _on_sequence_finished(sequence_id: String) -> void:
	if ending_started:
		if sequence_id == "boss_defeat":
			if before_credits.is_valid():
				await before_credits.call()
			if is_instance_valid(cutscene_player) and is_inside_tree():
				cutscene_player.play(credits_json)
		elif sequence_id == "credits" and playing:
			playing = false
			game_complete.emit()
		return
	if not playing or sequence_id != "betal_reveal": return
	playing = false
	completed = true
	reveal_finished.emit()

func on_boss_trigger_reached() -> void:
	if playing: return
	playing = true
	cutscene_player.play(boss_intro_json)

func _on_sequence_handoff(sequence_id: String, data: Dictionary) -> void:
	if sequence_id != "bow_trap" or not playing: return
	playing = false
	begin_boss_fight(data)
	boss_intro_finished.emit(data)

func begin_boss_fight(_data: Dictionary) -> void:
	# hook the existing boss fight here
	pass

func on_boss_defeated() -> void:
	if playing or ending_started: return
	ending_started = true
	playing = true
	cutscene_player.play(defeat_json,{"outcome":"victory"})
