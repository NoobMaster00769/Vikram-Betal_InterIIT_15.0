extends "res://scripts/level/level_tutorial_book.gd"

func _init() -> void:
	name = "HellTutorial"
	location_title = "In the Underworld"
	preview_script = preload("res://scripts/level/hell_tutorial_preview.gd")
	titles.assign(["Cross Safely", "Yamadūta Trials", "The Ferry"])
	lessons.assign([
		"Jump between solid ledges. Lava and the muddy lake send you back to your checkpoint.",
		"After a Yamadūta pushes you back, speak to them. Clear all three trials to open the way.",
		"Once the trials are clear, board the ferry to reach the far shore."
	])
	lesson_details.assign(["", "Mandala · Rhythm · Chaturanga", ""])
