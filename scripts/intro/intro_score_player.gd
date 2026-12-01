extends Node
## One continuous edited score; scene markers also support debug jumps and restart.
var voices: Array[AudioStreamPlayer] = []
var ramps: Array[Tween] = []
var current: int = 0
var target_db: float = -2.0
var fade_in: float = .35
var last_marker: float = 0.0
var keep_playing: bool = false
var continuation: bool = false
var stream_path: String = ""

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
	fade_in = float(data.get("fade_in", .35))
	var bus: String = str(data.get("bus", "Master"))
	for index: int in range(2):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.name = "ScoreVoice%d" % index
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

func sync_scene(marker: float) -> void:
	last_marker = marker
	if voices.is_empty():
		return
	var playing: AudioStreamPlayer = voices[current]
	# Keep the continuous performance through dips. Seek only for jumps or substantial drift.
	if playing.playing and absf(playing.get_playback_position() - marker) < .18:
		return
	clear_ramps()
	var outgoing: AudioStreamPlayer = playing
	current = 1-current
	var incoming: AudioStreamPlayer = voices[current]
	incoming.stop()
	incoming.volume_db = -70
	incoming.play(marker)
	var ramp: Tween = create_tween().set_parallel()
	ramp.tween_property(incoming,"volume_db",target_db,.08 if outgoing.playing else fade_in)
	if outgoing.playing:
		ramp.tween_property(outgoing,"volume_db",-70.0,.08)
		ramp.chain().tween_callback(outgoing.stop)
	ramps.append(ramp)

func fade_out(duration: float) -> void:
	clear_ramps()
	for voice: AudioStreamPlayer in voices:
		if voice.playing:
			var ramp: Tween = create_tween()
			ramp.tween_property(voice,"volume_db",-70.0,maxf(.01,duration))
			ramp.tween_callback(voice.stop)
			ramps.append(ramp)

func stop() -> void:
	clear_ramps()
	for voice: AudioStreamPlayer in voices:
		voice.stop()
		voice.volume_db = -70

func consume_continuation() -> bool:
	var carried: bool = continuation
	continuation = false
	return carried

func set_motion_paused(value: bool) -> void:
	for voice: AudioStreamPlayer in voices:
		voice.stream_paused = value
