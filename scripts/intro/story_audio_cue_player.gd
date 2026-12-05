extends "res://scripts/intro/audio_cue_player.gd"
## Named tracks let music, crowd, fire, wind, and one-shots coexist.
var tracks: Dictionary = {}
var fades: Dictionary = {}

func reset(scene_cues: Array) -> void:
	cues = scene_cues
	cursor = 0

func play_cue(cue: Dictionary) -> void:
	var key: String = str(cue.get("name", cue.get("type", "sfx")))
	var action: String = str(cue.get("action", "play"))
	if fades.has(key):
		(fades[key] as Tween).kill()
		fades.erase(key)
	if action == "stop" or action == "fade_out":
		if tracks.has(key):
			var stopping_player: AudioStreamPlayer = tracks[key]
			if action == "stop":
				stopping_player.stop()
			else:
				var tween: Tween = create_tween().set_speed_scale(playback_speed)
				tween.tween_property(stopping_player, "volume_db", -70.0, float(cue.get("duration", 0.5)))
				tween.tween_callback(stopping_player.stop)
				fades[key] = tween
		return
	if cue.get("path") == null or str(cue.get("path", "")).is_empty():
		return
	var path: String = str(cue.path)
	if not ResourceLoader.exists(path):
		push_warning("Story intro audio missing: " + path)
		return
	var player: AudioStreamPlayer = tracks.get(key) as AudioStreamPlayer
	if player != null and player.playing and player.get_meta("path", "") == path:
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		push_warning("Story intro audio is not an AudioStream: " + path)
		return
	stream = stream.duplicate() as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = bool(cue.get("loop", false))
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = bool(cue.get("loop", false))
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if cue.get("loop", false) else AudioStreamWAV.LOOP_DISABLED
		if cue.get("loop",false) and stream.loop_end <= stream.loop_begin:
			stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
	if player == null:
		player = AudioStreamPlayer.new()
		add_child(player)
		tracks[key] = player
	player.set_meta("path", path)
	player.pitch_scale = playback_speed
	player.set_meta("audio_source_path", path)
	player.stream = stream
	var bus: String = str(cue.get("bus", "Master"))
	player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	player.volume_db = float(cue.get("volume_db", -10))
	preload("res://scripts/combat_audio.gd").refresh_route(player)
	player.play()
	if float(cue.get("fade_in", 0.0)) > 0.0:
		var target_volume: float = player.volume_db
		player.volume_db = -50.0
		var fade: Tween = create_tween().set_speed_scale(playback_speed)
		fade.tween_property(player, "volume_db", target_volume, float(cue.fade_in))
		fades[key] = fade

func set_playback_speed(speed: float) -> void:
	super.set_playback_speed(speed)
	for tween: Tween in fades.values():
		if tween.is_valid():
			tween.set_speed_scale(speed)

func stop() -> void:
	super.stop()
	for key: String in fades:
		(fades[key] as Tween).kill()
	fades.clear()
	for key: String in tracks:
		(tracks[key] as AudioStreamPlayer).stop()
