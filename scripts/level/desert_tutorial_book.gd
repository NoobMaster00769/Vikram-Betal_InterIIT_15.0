extends "res://scripts/level/level_tutorial_book.gd"

const RIDER = preload("res://scripts/player/pabuji.gd")

func _init() -> void:
	name = "DesertTutorial"
	location_title = "In the Desert"
	preview_script = preload("res://scripts/level/desert_tutorial_preview.gd")
	titles.assign(["Stay in the Saddle", "Galloping Spear Charge", "Quicksand"])
	lessons.assign([
		"Stay mounted for long rides. On foot, you may lose the cattle.",
		"A galloping thrust deals %d damage. A standing thrust deals %d." % [RIDER.SPEAR_GALLOP_DAMAGE, RIDER.SPEAR_STANDING_DAMAGE],
		"If your horse stops at quicksand, find a safer route."
	])
	lesson_details.assign(["", "Allow time for the wind-up.", "Dismount on solid ground. At the final lever, hold E for 0.75 seconds until the key badge fills to free the cattle."])
