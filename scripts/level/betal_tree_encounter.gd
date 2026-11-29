extends Node
signal encounter_finished
const PLAYER: PackedScene = preload("res://scenes/cutscene/CutscenePlayer.tscn")
const PROMPT = preload("res://scripts/level/book_interaction_prompt.gd")
const FOREST_BED: AudioStream = preload("res://assets/audio/intro/forest_story_bed.ogg")
@export var interaction_radius: float = 80
var player: CharacterBody2D
var anchor: Node2D
var cutscene: CanvasLayer
var ui: CanvasLayer
var prompt: Control
var cover: ColorRect
var atmosphere: AudioStreamPlayer
var music_fade: Tween
var return_fade: Tween
var completed: bool = false
var busy: bool = false
var in_range: bool = false
var previous_controls: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_parent().player
	anchor = get_parent().get_node("BetalTreeAnchor")
	ui = CanvasLayer.new()
	ui.name = "StoryInteractionUI"
	ui.layer = 80
	add_child(ui)
	cover = ColorRect.new()
	cover.name = "StoryFade"
	cover.size = Vector2(1920,1080)
	cover.color = Color.BLACK
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(cover)
	return_fade = create_tween()
	return_fade.tween_property(cover,"color:a",0.0,.65)
	return_fade.tween_callback(cover.hide)
	cutscene = PLAYER.instantiate()
	add_child(cutscene)
	cutscene.sequence_finished.connect(_on_sequence_finished)
	atmosphere = AudioStreamPlayer.new()
	atmosphere.name = "ForestMusicBed"
	atmosphere.stream = FOREST_BED.duplicate()
	(atmosphere.stream as AudioStreamOggVorbis).loop = true
	add_child(atmosphere)
	_start_atmosphere()

func _physics_process(_delta: float) -> void:
	in_range = not completed and not busy and not get_tree().paused and player.is_on_floor() and player.attack_left <= 0 and absf(player.global_position.x-anchor.global_position.x) <= interaction_radius and absf(player.global_position.y-anchor.global_position.y) < 45
	if in_range and prompt == null:
		prompt = PROMPT.new()
		ui.add_child(prompt)
	if prompt != null:
		prompt.set_available(in_range)

func _process(_delta: float) -> void:
	if prompt != null:
		prompt.follow_world(anchor)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("vikram_interact") and not event.is_echo():
		if try_interact():
			get_viewport().set_input_as_handled()

func try_interact() -> bool:
	if not in_range or completed or busy:
		return false
	completed = true
	busy = true
	in_range = false
	previous_controls = player.control_enabled
	player.control_enabled = false
	player.velocity = Vector2.ZERO
	player.sprite.play("Idle")
	if prompt != null:
		prompt.set_available(false)
	if music_fade != null:
		music_fade.kill()
	music_fade = create_tween()
	music_fade.tween_property(atmosphere,"volume_db",-65.0,.45)
	music_fade.tween_callback(atmosphere.stop)
	cutscene.play("res://data/betal_tree_encounter.json")
	return true

func _on_sequence_finished(_id: String) -> void:
	var hanging: Node2D = get_parent().get_node_or_null("HangingBetal")
	if hanging != null:
		hanging.hide()
	if return_fade != null:
		return_fade.kill()
	cover.show()
	cover.color.a = 1
	_start_atmosphere()
	return_fade = create_tween()
	return_fade.tween_property(cover,"color:a",0.0,.6)
	return_fade.tween_callback(func() -> void:
		cover.hide()
		for action: StringName in InputMap.get_actions():
			if String(action).begins_with("vikram_"):
				Input.action_release(action)
		player.control_enabled = previous_controls
		busy = false
		encounter_finished.emit()
	)

func _start_atmosphere() -> void:
	if music_fade != null:
		music_fade.kill()
	atmosphere.volume_db = -65
	if not atmosphere.playing:
		atmosphere.play()
	music_fade = create_tween()
	music_fade.tween_property(atmosphere,"volume_db",-12.0,1.3)
