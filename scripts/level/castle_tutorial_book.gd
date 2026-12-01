extends "res://scripts/level/level_tutorial_book.gd"

const PREVIEW = preload("res://scripts/level/castle_tutorial_preview.gd")
const TITLES := ["Stealth Takedowns", "Armored Guards", "Hiding & Line of Sight", "Levers & Barrels"]
const LESSONS := [
	"Hold Shift to sneak. Approach an unhelmeted guard from behind, then press E when Quiet takedown appears.",
	"Helmeted guards never offer Quiet takedown. Go around them, or press E at a lever to drop a hanging barrel.",
	"Press E by a well or bundle pile when Hide appears. Cover breaks line of sight. Press E again, move, or jump to leave.",
	"Find a glowing lever and wait for a guard to walk beneath the hanging barrel. Press E at the lever to drop it."
]
const DETAILS := [
	"Stay behind the guard and act before suspicion rises.",
	"Stay clear of the barrel’s landing spot.",
	"Move with A/D or ←/→. Jump with Space, W, or ↑. Hold Shift to sneak.\n\n! Noticed   !! Suspicious   !!! Spotted",
	"The barrel can take down helmeted guards. Each lever works once. Stay clear of the landing spot."
]

func _init() -> void:
	name = "CastleTutorial"
	titles.assign(TITLES)
	lessons.assign(LESSONS)
	lesson_details.assign(DETAILS)
	location_title = "In the Castle"
	preview_script = PREVIEW
