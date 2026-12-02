extends "res://scripts/level/gameplay_background_music.gd"
## Scene-owned score. Modal UI suspends playback without losing its position.
const SOURCE := "res://assets/audio/castle/stealth_in_the_woods.mp3"

func _init() -> void:
	var clip := preload(SOURCE).duplicate() as AudioStreamMP3
	clip.loop = true
	configure(clip, SOURCE, "CastleStealthMusic")

func _level_suspended() -> bool:
	var level := get_parent()
	return level.modal_open or level.finished
