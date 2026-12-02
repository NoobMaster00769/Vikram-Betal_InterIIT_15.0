extends "res://scripts/level/gameplay_background_music.gd"
## Pabuji's score follows gameplay; overlays retain their own audio.
const SOURCE := "res://assets/audio/desert/laments_of_the_war.mp3"

func _init() -> void:
	var clip := preload(SOURCE).duplicate() as AudioStreamMP3
	clip.loop = true
	configure(clip, SOURCE, "PabujiRescueMusic")

func _level_suspended() -> bool:
	var level := get_parent()
	return level.completed or level.ending.active
