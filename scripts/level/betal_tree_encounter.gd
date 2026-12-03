extends Node
signal encounter_finished
signal pabuji_finished
const PLAYER = preload("res://scenes/cutscene/CutscenePlayer.tscn")
const PROMPT = preload("res://scripts/level/book_interaction_prompt.gd")
const QUESTION = preload("res://scripts/level/moral_question_panel.gd")
const FLIGHT = preload("res://scripts/level/betal_flight.gd")
const FINALE = preload("res://scripts/finale/finale_flow.gd")
const FOREST_BED = preload("res://assets/audio/intro/forest_story_bed.ogg")
const CEMETERY_BED = preload("res://assets/audio/intro/scary_temple_ambience.mp3")
const CEMETERY_BASE_DB := -27.0
const JOURNEY = preload("res://scripts/level/nachiketa_journey.gd")
const JUDGMENT = preload("res://scripts/level/betal_judgment.gd")
const STORY_FADE_OUT := 1.0
@export var interaction_radius: float = 80
@export_file("*.tscn") var next_level_scene: String = ""
var player: CharacterBody2D
var anchor: Node2D
var cutscene: CanvasLayer
var ui: CanvasLayer
var prompt: Control
var question_panel: Control
var cover: ColorRect
var atmosphere: AudioStreamPlayer
var music_fade: Tween
var return_fade: Tween
var completed: bool = false
var busy: bool = false
var in_range: bool = false
var previous_controls: bool = true
var pabuji_started: bool = false
var pabuji_completed: bool = false
var betal_at_tree: bool = true
var phase: String = "exploring"
var story_index: int = 0
var sequence_index: int = 0
var stories: Array = []
var shrine_point: Vector2
var shrine_radius: float = 72
var question_checkpoint: Vector2
var question_pause_owned: bool = false
var previous_pause: bool = false
var finale_flow: Node
var nachiketa_hell_completed: bool = false
var marvi_castle_completed: bool = false
var pabuji_desert_completed: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	stories = JSON.parse_string(FileAccess.get_file_as_string("res://data/forest_tales.json")).stories
	player = get_parent().player
	anchor = get_parent().get_node("BetalTreeAnchor")
	var shrine: Node2D = get_parent().get_node("Shrine")
	# The story destination can be an invisible marker, independent of its art.
	shrine_point = shrine.global_position
	if shrine is TileMapLayer and shrine.tile_set != null and not shrine.get_used_cells().is_empty():
		var cells: Rect2i = shrine.get_used_rect()
		var center_cell: Vector2i = Vector2i(cells.position.x+floori(cells.size.x*.5),cells.end.y-1)
		shrine_point = shrine.to_global(shrine.map_to_local(center_cell))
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
	_fade_cover(0.0,.65)
	cutscene = PLAYER.instantiate()
	add_child(cutscene)
	cutscene.sequence_finished.connect(_on_sequence_finished)
	finale_flow = FINALE.new()
	finale_flow.name = "FinaleFlow"
	finale_flow.cutscene_player = cutscene
	add_child(finale_flow)
	atmosphere = AudioStreamPlayer.new()
	atmosphere.name = "ForestMusicBed"
	atmosphere.bus = preload("res://scripts/combat_audio.gd").bus()
	atmosphere.stream = CEMETERY_BED.duplicate()
	(atmosphere.stream as AudioStreamMP3).loop = true
	atmosphere.set_meta("audio_source_path", CEMETERY_BED.resource_path)
	add_child(atmosphere)
	_start_atmosphere()

func _physics_process(_delta: float) -> void:
	in_range = betal_at_tree and story_index < stories.size() and not busy and not get_tree().paused and player.is_on_floor() and player.attack_left <= 0 and absf(player.global_position.x-anchor.global_position.x) <= interaction_radius and absf(player.global_position.y-anchor.global_position.y) < 45
	if in_range and prompt == null:
		prompt = PROMPT.new()
		ui.add_child(prompt)
		prompt.add_to_group("failure_capture_exclusion")
	if prompt != null:
		prompt.set_caption("Take Betal" if completed else "Hear Betal")
		prompt.set_available(in_range)
	if completed and story_index < stories.size() and player.carrying_betal and not busy and not get_tree().paused and player.is_on_floor():
		if absf(player.global_position.x-shrine_point.x) <= shrine_radius and absf(player.global_position.y-shrine_point.y) < 48:
			_start_story()

func _process(_delta: float) -> void:
	if prompt != null:
		prompt.follow_world(anchor)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("vikram_interact") and not event.is_echo() and try_interact():
		get_viewport().set_input_as_handled()

func try_interact() -> bool:
	if not in_range or busy:
		return false
	busy = true
	in_range = false
	previous_controls = player.control_enabled
	_stop_player()
	if prompt != null:
		prompt.set_available(false)
	if not completed:
		completed = true
		phase = "tree_cutscene"
		_fade_atmosphere()
		cutscene.play("res://data/betal_tree_encounter.json")
	else:
		_pick_up_again()
	return true

func _pick_up_again() -> void:
	phase = "pickup_flight"
	var hanging: Node2D = get_parent().get_node("HangingBetal")
	var from: Vector2 = hanging.global_position+Vector2(0,34)
	hanging.hide()
	betal_at_tree = false
	var flight: Node2D = FLIGHT.new()
	get_parent().add_child(flight)
	flight.fly_to(from,player.betal_release_point(),false)
	await flight.arrived
	phase = "mount"
	await player.play_betal_transition(true)
	_start_atmosphere()
	_resume_exploring()

func _capture_betal() -> void:
	get_parent().get_node("HangingBetal").hide()
	betal_at_tree = false
	player.set_carrying_betal(true)

func _on_sequence_finished(_sequence_id: String) -> void:
	if phase == "tree_cutscene":
		_capture_betal()
		cover.color.a = 1
		_start_atmosphere()
		await _fade_cover(0.0,.6).finished
		_resume_exploring()
		encounter_finished.emit()
	elif phase == "story":
		if str(stories[story_index].id) == "nachiketa" and sequence_index == 0 and not nachiketa_hell_completed:
			phase = "hell_transition"
			cover.color.a = 1
			cover.hide()
			var journey: Node = JOURNEY.new()
			journey.name = "NachiketaJourney"
			get_tree().root.add_child(journey)
			journey.enter_hell.call_deferred(get_parent(), self)
			return
		if str(stories[story_index].id) == "marvi" and not marvi_castle_completed:
			phase = "castle_transition"
			var journey: Node = preload("res://scripts/level/marvi_journey.gd").new()
			journey.name = "MarviJourney"
			get_tree().root.add_child(journey)
			journey.enter_castle.call_deferred(get_parent(),self)
			return
		if str(stories[story_index].id) == "pabuji" and not pabuji_desert_completed:
			phase = "desert_transition"
			var journey: Node = preload("res://scripts/level/pabuji_journey.gd").new()
			journey.name = "PabujiJourney"
			get_tree().root.add_child(journey)
			journey.enter_desert.call_deferred(get_parent(),self)
			return
		sequence_index += 1
		if sequence_index < stories[story_index].sequences.size():
			cutscene.play(stories[story_index].sequences[sequence_index], {}, false)
		else:
			pabuji_completed = pabuji_completed or str(stories[story_index].id) == "pabuji"
			if str(stories[story_index].id) == "nachiketa":
				_invite_question()
			else:
				_present_question()

func resume_marvi_from_castle() -> void:
	marvi_castle_completed = true
	completed = true
	story_index = 1
	sequence_index = stories[story_index].sequences.size()
	_invite_question()

func resume_pabuji_from_desert() -> void:
	pabuji_desert_completed = true
	pabuji_started = true
	pabuji_completed = true
	completed = true
	story_index = 2
	sequence_index = stories[story_index].sequences.size()
	_invite_question()

func _invite_question() -> void:
	if phase == "question_invitation":
		return
	busy = true
	previous_controls = true
	_stop_player()
	cover.show()
	phase = "question_invitation"
	_prepare_question_panel()
	cover.color.a = 1
	_fade_cover(0.0,.4)
	_start_atmosphere()
	question_panel.present_dialogue("Betal","Now answer the question, king.")
	await question_panel.verdict_finished
	if not is_inside_tree() or phase != "question_invitation":
		return
	_release_question_pause()
	_present_question()

func resume_nachiketa_from_hell() -> void:
	nachiketa_hell_completed = true
	busy = true
	previous_controls = true
	_stop_player()
	cover.color.a = 1
	cover.show()
	sequence_index = 1
	phase = "story"
	cutscene.play(stories[story_index].sequences[sequence_index], {}, false)

func _start_story() -> void:
	if busy or story_index >= stories.size():
		return
	busy = true
	phase = "story_invitation"
	pabuji_started = pabuji_started or str(stories[story_index].id) == "pabuji"
	previous_controls = player.control_enabled
	question_checkpoint = player.global_position
	_prepare_question_panel(false)
	question_panel.present_dialogue("Betal", "Let me tell you a story, King Vikram.", 2.0)
	await question_panel.verdict_finished
	if not is_inside_tree() or phase != "story_invitation":
		return
	phase = "story_fade"
	await _fade_cover(1.0, STORY_FADE_OUT).finished
	_release_question_pause()
	_stop_player()
	sequence_index = 0
	phase = "story"
	cutscene.play(stories[story_index].sequences[0], {}, false)
	_fade_atmosphere(3.0)

func _present_question(retry: bool = false, seamless: bool = false) -> void:
	phase = "question"
	_prepare_question_panel()
	question_panel.present(stories[story_index],retry)
	if not seamless:
		cover.color.a = 1
		_fade_cover(0.0,.4)
	_start_atmosphere()

func _prepare_question_panel(pause_game: bool = false) -> void:
	if question_panel == null:
		question_panel = QUESTION.new()
		ui.add_child(question_panel)
		question_panel.answered.connect(_on_answer)
	if pause_game:
		previous_pause = get_tree().paused
		question_pause_owned = true
		get_tree().paused = true

func _on_answer(choice: int) -> void:
	if phase != "question":
		return
	var correct: bool = choice == int(stories[story_index].correct_choice)
	if correct and story_index == stories.size()-1:
		_begin_finale()
		return
	phase = "answer_dialogue"
	question_panel.present_verdict(stories[story_index],correct)
	await question_panel.verdict_finished
	_release_question_pause()
	if not correct:
		phase = "wrong_answer"
		var judgment: Node2D = JUDGMENT.new()
		judgment.name = "BetalJudgment"
		get_parent().add_child(judgment)
		judgment.play(player)
		await judgment.finished
		var result := FailureController.request(get_parent(), &"betal_judgment",
			player, &"Vikram", _retry_judgment.bind(judgment))
		if result != FailureController.Result.EXISTING_FLOW:
			return
		await _fade_cover(1.0,.35).finished
		_retry_judgment(judgment)
		return
	phase = "dismount"
	await player.play_betal_transition(false)
	phase = "flight"
	var flight: Node2D = FLIGHT.new()
	get_parent().add_child(flight)
	var hanging: Node2D = get_parent().get_node("HangingBetal")
	flight.left_screen.connect(func(): player.control_enabled = previous_controls)
	flight.fly_to(player.betal_release_point(),hanging.global_position+Vector2(0,34))
	await flight.arrived
	hanging.show()
	betal_at_tree = true
	story_index += 1
	_start_atmosphere()
	_resume_exploring()

func _retry_judgment(judgment: Node2D) -> bool:
	judgment.hide()
	judgment.queue_free()
	player.sprite.visible = judgment.previous_visible
	player.respawn(false)
	player.global_position = question_checkpoint
	player.invulnerability = 0
	player.sprite.play("Idle")
	if FailureController.owns_gameplay():
		get_parent().snap_recovery_camera()
		cover.hide()
		FailureController.active.completed.connect(_finish_judgment_retry, CONNECT_ONE_SHOT)
	else:
		_present_question(true)
	return true

func _finish_judgment_retry(outcome: StringName) -> void:
	if outcome == &"retry":
		_present_question(true, true)

func _stop_player() -> void:
	player.control_enabled = false
	player.velocity = Vector2.ZERO
	player.sprite.play("Idle")
	for action: StringName in InputMap.get_actions():
		if String(action).begins_with("vikram_"):
			Input.action_release(action)

func _begin_finale() -> void:
	phase = "finale_fade"
	question_panel.hide()
	_fade_atmosphere()
	await _fade_cover(1.0,.45).finished
	_release_question_pause()
	phase = "finale"
	finale_flow.on_third_answer_correct()
	await finale_flow.reveal_finished
	story_index = stories.size()
	cover.color.a = 1
	if str(stories[-1].id) == "pabuji":
		pabuji_finished.emit()
	# Betal now accompanies Vikram openly; there is no fourth tree pickup.
	betal_at_tree = false
	get_parent().get_node("HangingBetal").hide()
	player.set_carrying_betal(false)
	get_parent().arm_boss_return()
	_start_atmosphere()
	await _fade_cover(0.0,.6).finished
	_resume_exploring()
	phase = "finale_complete"

func _resume_exploring() -> void:
	phase = "exploring"
	player.control_enabled = previous_controls
	busy = false

func _release_question_pause() -> void:
	if question_pause_owned:
		get_tree().paused = previous_pause
	question_pause_owned = false

func _fade_cover(alpha: float, duration: float) -> Tween:
	if return_fade != null:
		return_fade.kill()
	cover.show()
	return_fade = create_tween()
	return_fade.tween_property(cover,"color:a",alpha,duration)
	if alpha == 0:
		return_fade.tween_callback(cover.hide)
	return return_fade

func _fade_atmosphere(duration: float = 0.55) -> void:
	if music_fade != null:
		music_fade.kill()
	music_fade = create_tween()
	music_fade.tween_property(atmosphere,"volume_db",-65.0,duration)
	music_fade.tween_callback(atmosphere.stop)

func _start_atmosphere() -> void:
	if music_fade != null:
		music_fade.kill()
	# Silence before starting a replacement stream, including its first mix block.
	atmosphere.volume_db = -65
	var desired: String = "res://assets/audio/intro/forest_story_bed.ogg"
	if not completed:
		desired = CEMETERY_BED.resource_path
	if player != null and player.carrying_betal and story_index < stories.size():
		var story_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(stories[story_index].sequences[0]))
		desired = str(story_data.settings.score.path)
	if str(atmosphere.get_meta("story_music_path", "")) != desired:
		atmosphere.stream = load(desired).duplicate()
		if atmosphere.stream is AudioStreamMP3:
			(atmosphere.stream as AudioStreamMP3).loop = true
		else:
			(atmosphere.stream as AudioStreamOggVorbis).loop = true
		atmosphere.set_meta("audio_source_path", desired)
		atmosphere.set_meta("story_music_path", desired)
		preload("res://scripts/combat_audio.gd").refresh_route(atmosphere)
		atmosphere.play()
	if not atmosphere.playing:
		preload("res://scripts/combat_audio.gd").refresh_route(atmosphere)
		atmosphere.play()
	music_fade = create_tween()
	# Edited tale scores are about 8 dB louder than the forest source.
	var bed_db := -12.0 if desired == FOREST_BED.resource_path else -20.0
	# This source measures -15 LUFS; the shared forest slider adds 12 dB.
	if desired == CEMETERY_BED.resource_path:
		bed_db = CEMETERY_BASE_DB
	music_fade.tween_property(atmosphere,"volume_db",bed_db + preload("res://scripts/combat_audio.gd").AMBIENCE_BOOST_DB,1.3)

func _exit_tree() -> void:
	if is_instance_valid(atmosphere):
		atmosphere.stop()
	_release_question_pause()
