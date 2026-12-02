extends "res://scripts/level/gameplay_background_music.gd"
const SOURCE := "res://assets/audio/hell/the_march_of_devils_dome_loop.wav"

func _init() -> void:
	var clip := preload(SOURCE).duplicate() as AudioStreamWAV
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_begin = 0
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	configure(clip, SOURCE, "HellMarchMusic")

func _level_suspended() -> bool:
	var level := get_parent()
	return is_instance_valid(level.minigame) or level.phase == "departed"
