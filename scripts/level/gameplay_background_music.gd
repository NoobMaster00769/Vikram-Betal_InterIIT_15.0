extends AudioStreamPlayer
## Common lifecycle for gameplay scores, including creation in a paused tree.
const BASE_VOLUME_DB := -6.0

func configure(clip: AudioStream, source: String, player_name: String) -> void:
	name = player_name
	process_mode = Node.PROCESS_MODE_ALWAYS
	stream = clip
	set_meta("audio_source_path", source)
	volume_db = BASE_VOLUME_DB
	bus = preload("res://scripts/combat_audio.gd").bus()

func _ready() -> void:
	_update_playback()

func _process(_delta: float) -> void:
	_update_playback()

func _update_playback() -> void:
	var level := get_parent()
	var suspended: bool = _pause_suspends_music() or not level.is_visible_in_tree() or _level_suspended()
	var tutorial: Control = level.get("tutorial")
	if is_instance_valid(tutorial) and tutorial.is_visible_in_tree():
		suspended = true
	for game: Node in get_tree().get_nodes_in_group("pausable_minigame"):
		if game is Control and game.is_visible_in_tree():
			suspended = true
			break
	_apply_suspension(suspended)

func _apply_suspension(suspended: bool) -> void:
	# Clear pause before starting a voice. Never start inside a paused overlay.
	stream_paused = suspended
	if not suspended and not playing:
		play()

func _pause_suspends_music() -> bool:
	return get_tree().paused

func _level_suspended() -> bool:
	return false

func _exit_tree() -> void:
	stop()
