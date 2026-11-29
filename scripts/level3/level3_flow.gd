extends Node
signal level_story_complete
signal gameplay_enabled

@export_file("*.json") var intro_json: String = "res://data/nachiketa_intro.json"
@export_file("*.json") var mid_json: String = "res://data/nachiketa_mid.json"
@export_file("*.json") var outro_json: String = "res://data/nachiketa_outro.json"
@export_file("*.tscn") var gameplay_scene_path: String = "res://scenes/levels/Level3_Nachiketa.tscn"
@export_file("*.tscn") var betal_question_scene_path: String = ""
@export var autoplay: bool = true
@export var preview_all: bool = false

const Player = preload("res://scenes/cutscene/CutscenePlayer.tscn")
var player: CanvasLayer
var gameplay: Node
var phase: String = "idle"
var gate_seen: bool = false
var chamber_seen: bool = false

func _ready() -> void:
	player = Player.instantiate() as CanvasLayer
	add_child(player)
	player.sequence_finished.connect(_on_sequence_finished)
	if not preview_all and ResourceLoader.exists(gameplay_scene_path):
		var packed: PackedScene = load(gameplay_scene_path) as PackedScene
		if packed != null:
			gameplay = packed.instantiate()
			add_child(gameplay)
			gameplay.process_mode = Node.PROCESS_MODE_DISABLED
			if gameplay is CanvasItem:
				(gameplay as CanvasItem).hide()
	if autoplay:
		start_story()

func start_story() -> void:
	phase = "intro"
	gate_seen = false
	chamber_seen = false
	player.play(intro_json)

func on_gate_reached() -> void:
	if phase != "gameplay" or gate_seen:
		return
	gate_seen = true
	phase = "mid"
	player.play(mid_json)

func on_chamber_reached() -> void:
	if phase != "gameplay" or chamber_seen:
		return
	chamber_seen = true
	phase = "outro"
	player.play(outro_json)

func _on_sequence_finished(_sequence_id: String) -> void:
	if phase == "intro":
		if preview_all:
			phase = "mid"
			player.play(mid_json)
		else:
			enable_gameplay()
	elif phase == "mid":
		if preview_all:
			phase = "outro"
			player.play(outro_json)
		else:
			enable_gameplay()
	elif phase == "outro":
		phase = "complete"
		level_story_complete.emit()
		if not betal_question_scene_path.is_empty() and ResourceLoader.exists(betal_question_scene_path):
			get_tree().change_scene_to_file(betal_question_scene_path)

func enable_gameplay() -> void:
	phase = "gameplay"
	if is_instance_valid(gameplay):
		gameplay.process_mode = Node.PROCESS_MODE_INHERIT
		if gameplay is CanvasItem:
			(gameplay as CanvasItem).show()
	gameplay_enabled.emit()
