extends Node
## Hell-only ambience; minigames keep their own music and timing audible.
var audio := AudioStreamPlayer.new()
var _minigames: Dictionary = {}
var _hell_levels: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	audio.name = "DistantThunder"
	audio.process_mode = Node.PROCESS_MODE_ALWAYS
	var clip := preload("res://assets/audio/ambience/hell_thunder.wav").duplicate() as AudioStreamWAV
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_begin = 0
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	audio.stream = clip
	audio.volume_db = -11.0 + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
	audio.bus = preload("res://scripts/combat_audio.gd").bus()
	add_child(audio)

func enter_hell(level: Node) -> void:
	var id := level.get_instance_id()
	if _hell_levels.has(id):
		return
	_hell_levels[id] = true
	level.tree_exited.connect(_leave_hell.bind(id), CONNECT_ONE_SHOT)
	if not audio.playing:
		audio.play()
	audio.stream_paused = not _minigames.is_empty()

func _leave_hell(id: int) -> void:
	_hell_levels.erase(id)
	if _hell_levels.is_empty():
		audio.stop()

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
