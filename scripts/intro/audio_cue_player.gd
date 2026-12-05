extends Node

var cues: Array = []
var cursor: int = 0
var bgm: AudioStreamPlayer
var sfx: AudioStreamPlayer
var bgm_path: String = ""
var playback_speed := 1.0

func _ready() -> void:
	bgm = AudioStreamPlayer.new()
	sfx = AudioStreamPlayer.new()
	add_child(bgm)
	add_child(sfx)

func reset(scene_cues: Array) -> void:
	cues = scene_cues
	cursor = 0
	sfx.stop()

func update_time(time: float) -> void:
	while cursor < cues.size() and time >= float(cues[cursor].get("t", 0.0)):
		play_cue(cues[cursor])
		cursor += 1

func set_playback_speed(speed: float) -> void:
	playback_speed = speed
	for player: AudioStreamPlayer in get_children():
		player.pitch_scale = speed

func play_cue(cue: Dictionary) -> void:
	if cue.get("path") == null or str(cue.get("path", "")).is_empty():
		return
	var path: String = str(cue.path)
	if not ResourceLoader.exists(path):
		push_warning("Intro audio missing: " + path)
		return
	var is_bgm: bool = cue.get("type", "sfx") == "bgm"
	if is_bgm and path == bgm_path and bgm.playing:
		return
	var player: AudioStreamPlayer = bgm if is_bgm else sfx
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		push_warning("Intro audio is not an AudioStream: " + path)
		return
	# Duplicate before setting loop flags: imported resources remain unchanged.
	stream = stream.duplicate() as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = bool(cue.get("loop", false))
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = bool(cue.get("loop", false))
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if cue.get("loop", false) else AudioStreamWAV.LOOP_DISABLED
	player.set_meta("audio_source_path", path)
	player.stream = stream
	var bus: String = str(cue.get("bus", "Master"))
	player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	player.volume_db = float(cue.get("volume_db", -10.0))
	preload("res://scripts/combat_audio.gd").refresh_route(player)
	player.play()
	if is_bgm:
		bgm_path = path

func stop() -> void:
	bgm.stop()
	sfx.stop()
