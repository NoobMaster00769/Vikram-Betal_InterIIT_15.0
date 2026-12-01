extends "res://scripts/level/level_tutorial_book.gd"

const RIDER = preload("res://scripts/player/pabuji.gd")

func _init() -> void:
	name = "DesertTutorial"
	location_title = "In the Desert"
	preview_script = preload("res://scripts/level/desert_tutorial_preview.gd")
	titles.assign(["Stay in the Saddle", "Galloping Spear Charge", "Quicksand"])
	lessons.assign([
		"Stay mounted for long stretches. Dismounting slows you down and can give mounted bandits time to escape with the cattle.",
		"A standing spear thrust deals %d damage. Gallop toward a bandit and attack while moving to deal %d damage." % [RIDER.SPEAR_STANDING_DAMAGE, RIDER.SPEAR_GALLOP_DAMAGE],
		"Your horse brakes at the quicksand bank. Take the refusal as a warning and look for a safer route before moving on."
	])
	lesson_details.assign([
		"If you dismount too early, return to your horse before the bandits escape.",
		"The spear draws back before it thrusts. Leave room to finish the wind-up.",
		"Dismount on solid ground if you need to cross on foot. Keep the horse out of the pit."
	])
