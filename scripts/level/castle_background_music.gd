extends AudioStreamPlayer
## Scene-owned score. Modal UI suspends playback without losing its position.
const SOURCE := "res://assets/audio/castle/stealth_in_the_woods.mp3"

func _init() -> void:
	name = "CastleStealthMusic"
	process_mode = Node.PROCESS_MODE_ALWAYS
	var clip := preload(SOURCE).duplicate() as AudioStreamMP3
	clip.loop = true
	stream = clip
	set_meta("audio_source_path", SOURCE)
	volume_db = -12.0

func _ready() -> void:
	_update_playback()

func _process(_delta: float) -> void:
	_update_playback()

func _update_playback() -> void:
	var level := get_parent()
	var suspended: bool = get_tree().paused or level.modal_open or level.finished
	for game: Node in get_tree().get_nodes_in_group("pausable_minigame"):
		if game is Control and game.is_visible_in_tree():
			suspended = true
			break
	if not playing and not suspended:
		play()
	stream_paused = suspended
