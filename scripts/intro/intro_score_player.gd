extends Node
## One continuous edited score; scene markers also support debug jumps and restart.
var voices: Array[AudioStreamPlayer] = []
var ramps: Array[Tween] = []
var current: int = 0
var target_db: float = -2.0
var fade_in: float = .35
var crossfade: float = 1.2
var last_marker: float = 0.0
var keep_playing: bool = false
var continuation: bool = false
var continue_next_sync: bool = false
var stream_path: String = ""
var playback_speed := 1.0

func configure(data: Dictionary) -> void:
	var path: String = str(data.get("path", ""))
	stream_path = path
	if not ResourceLoader.exists(path):
		push_warning("Intro score missing: " + path)
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	stream = stream.duplicate() as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	target_db = float(data.get("volume_db", -2))
	fade_in = maxf(.8, float(data.get("fade_in", 1.5)))
	crossfade = maxf(.4, float(data.get("crossfade", 1.2)))
	var bus: String = str(data.get("bus", "Master"))
	for index: int in range(2):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.name = "ScoreVoice%d" % index
		voice.set_meta("audio_source_path", path)
		voice.stream = stream
		voice.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
		voice.volume_db = -70
		add_child(voice)
		voices.append(voice)

func clear_ramps() -> void:
	for ramp: Tween in ramps:
		if ramp != null and ramp.is_valid():
			ramp.kill()
	ramps.clear()

func set_playback_speed(speed: float) -> void:
	playback_speed = speed
	for voice: AudioStreamPlayer in voices:
		voice.pitch_scale = speed
	for ramp: Tween in ramps:
		if ramp.is_valid():
			ramp.set_speed_scale(speed)

func sync_scene(marker: float, continuous: bool = false) -> void:
	last_marker = marker
	var preserve_playback: bool = continuous or continue_next_sync
	continue_next_sync = false
	if voices.is_empty():
		return
	var playing: AudioStreamPlayer = voices[current]
	# Captions can slow the visual clock. A normal shot change must never rewind music.
	if playing.playing and (preserve_playback or absf(playing.get_playback_position() - marker) < .18):
		return
	clear_ramps()
	var outgoing: AudioStreamPlayer = playing
	current = 1-current
	var incoming: AudioStreamPlayer = voices[current]
	incoming.stop()
	incoming.volume_linear = 0.0
	incoming.stream_paused = false
	incoming.play(marker)
	var ramp: Tween = create_tween().set_speed_scale(playback_speed).set_parallel()
	# Linear amplitude ramps avoid spending most of a dB fade almost inaudible.
	ramp.tween_property(incoming,"volume_linear",db_to_linear(target_db),crossfade if outgoing.playing else fade_in).set_trans(Tween.TRANS_SINE)
	if outgoing.playing:
		ramp.tween_property(outgoing,"volume_linear",0.0,crossfade).set_trans(Tween.TRANS_SINE)
		ramp.chain().tween_callback(outgoing.stop)
	ramps.append(ramp)

func fade_out(duration: float) -> void:
	clear_ramps()
	for voice: AudioStreamPlayer in voices:
		if voice.playing:
			var ramp: Tween = create_tween().set_speed_scale(playback_speed)
			ramp.tween_property(voice,"volume_linear",0.0,maxf(.01,duration)).set_trans(Tween.TRANS_SINE)
			ramp.tween_callback(voice.stop)
			ramps.append(ramp)

func stop() -> void:
	clear_ramps()
	continue_next_sync = false
	for voice: AudioStreamPlayer in voices:
		voice.stop()
		voice.stream_paused = false
		voice.volume_db = -70

func release_tail(duration: float = 1.2) -> void:
	# A short visual handoff may remove its renderer before a musical fade completes.
	set_playback_speed(1.0)
	reparent(get_tree().root)
	process_mode = Node.PROCESS_MODE_ALWAYS
	fade_out(duration)
	var cleanup: Tween = create_tween()
	cleanup.tween_interval(duration + .05)
	cleanup.tween_callback(queue_free)
	ramps.append(cleanup)

func consume_continuation() -> bool:
	var carried: bool = continuation
	continuation = false
	continue_next_sync = carried
	return carried

func set_motion_paused(_value: bool) -> void:
	# Hit stop freezes the picture, not the musical phrase or its fades.
	pass
