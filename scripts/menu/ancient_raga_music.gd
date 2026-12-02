extends Node
## Softly mixed score for the main menu.

const SCORE: AudioStreamWAV = preload("res://assets/menu/sounds/ancient_raga_bed.wav")
const TARGET_DB := -15.0
const SILENT_DB := -48.0
const FADE_SECONDS := 1.6

var player: AudioStreamPlayer
var fade: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var settings := preload("res://scenes/AudioSettings.tscn").instantiate()
	settings.set_meta("persistent_audio", true)
	add_child(settings)
	player = AudioStreamPlayer.new()
	player.name = "AncientRagaBed"
	var looped_score := SCORE.duplicate() as AudioStreamWAV
	looped_score.loop_mode = AudioStreamWAV.LOOP_FORWARD
	looped_score.loop_begin = 0
	looped_score.loop_end = roundi(looped_score.get_length() * looped_score.mix_rate)
	player.stream = looped_score
	player.volume_db = SILENT_DB
	add_child(player)

func play_bed() -> void:
	player.stream_paused = false
	if not player.playing:
		player.play()
	_fade_to(TARGET_DB)

func stop_bed(immediate: bool = false) -> void:
	if immediate:
		if fade != null and fade.is_running():
			fade.kill()
		player.stop()
		return
	if not player.playing:
		return
	_fade_to(SILENT_DB, true)

func _fade_to(target_db: float, stop_after: bool = false) -> void:
	if fade != null and fade.is_running():
		fade.kill()
	fade = create_tween()
	fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(player, "volume_db", target_db, FADE_SECONDS)
	if stop_after:
		fade.tween_callback(player.stop)
