extends "res://scripts/level/gameplay_background_music.gd"
const SOURCE := "res://assets/audio/hell/the_march_of_devils_dome_loop.wav"

const FADE_OUT_TIME := 0.35
const FADE_IN_TIME := 0.45

var _suspended := true
var _fade: Tween

func _init() -> void:
	var clip := preload(SOURCE).duplicate() as AudioStreamWAV
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_begin = 0
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	configure(clip, SOURCE, "HellMarchMusic")

func _pause_suspends_music() -> bool:
	var level := get_parent()
	var dialogue_owns_pause: bool = level.pause_owned and level.phase in ["invitation", "verdict"]
	return super._pause_suspends_music() and (not dialogue_owns_pause or FailureController.owns_gameplay())

func _level_suspended() -> bool:
	var level := get_parent()
	return is_instance_valid(level.minigame) or level.phase in ["departure_fade", "departed"]

func _apply_suspension(suspended: bool) -> void:
	if suspended == _suspended:
		return
	_suspended = suspended
	if _fade != null:
		_fade.kill()
	if not suspended:
		if not playing:
			volume_linear = 0.0
		stream_paused = false
		if not playing:
			play()
	_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	if suspended:
		_fade.tween_property(self, "volume_linear", 0.0, FADE_OUT_TIME)
		_fade.tween_callback(func() -> void: stream_paused = true)
	else:
		_fade.tween_property(self, "volume_linear", db_to_linear(BASE_VOLUME_DB), FADE_IN_TIME)
