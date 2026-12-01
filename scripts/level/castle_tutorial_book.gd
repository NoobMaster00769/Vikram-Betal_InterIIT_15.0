extends "res://scripts/level/level_tutorial_book.gd"

const PREVIEW = preload("res://scripts/level/castle_tutorial_preview.gd")
const TITLES := ["Stealth Takedowns", "Armored Guards", "Hiding & Line of Sight", "Levers & Barrels"]
const LESSONS := [
	"Sneak behind an unhelmeted guard for a quiet takedown.",
	"Helmeted guards resist takedowns. Go around or use a barrel.",
	"Hide behind wells or bundles to break line of sight.",
	"Drop the barrel when a guard is directly underneath."
]
const DETAILS := [
	"",
	"",
	"! Noticed   !! Suspicious   !!! Spotted",
	"Each lever works once."
]

func _init() -> void:
	name = "CastleTutorial"
	titles.assign(TITLES)
	lessons.assign(LESSONS)
	lesson_details.assign(DETAILS)
	location_title = "In the Castle"
	preview_script = PREVIEW
