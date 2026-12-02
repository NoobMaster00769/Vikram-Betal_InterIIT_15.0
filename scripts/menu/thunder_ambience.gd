extends Node
## Persistent ambience; minigames keep their own music and timing audible.
var audio := AudioStreamPlayer.new()
var _minigames: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	audio.name = "DistantThunder"
	audio.process_mode = Node.PROCESS_MODE_PAUSABLE
	var clip := preload("res://assets/audio/ambience/distant_thunder.ogg").duplicate() as AudioStreamOggVorbis
	clip.loop = true
	audio.stream = clip
	audio.volume_db = -14.0
	add_child(audio)
	audio.play()

func suspend_for_minigame(minigame: Node) -> void:
	var id := minigame.get_instance_id()
	if _minigames.has(id):
		return
	_minigames[id] = true
	audio.stream_paused = true
	minigame.tree_exited.connect(_resume_after_minigame.bind(id), CONNECT_ONE_SHOT)

func _resume_after_minigame(id: int) -> void:
	_minigames.erase(id)
	audio.stream_paused = not _minigames.is_empty()
