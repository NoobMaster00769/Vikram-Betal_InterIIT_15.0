extends "res://scripts/level/level_tutorial_book.gd"

func _init(combat: bool = false) -> void:
	preview_script = preload("res://scripts/level/forest_tutorial_preview.gd")
	if combat:
		name = "BossTutorial"
		location_title = "At the Ascetic’s Gate"
		titles.assign(["The Ascetic", "Skeleton Guards", "Skeleton Archers", "Parry the Arrows", "Dash", "Tarnished Widow"])
		lessons.assign([
			"Watch the Ascetic raise his weapon. Step out of his sweep, then close in and strike while he recovers.",
			"Skeleton guards rush you and wind up at close range. Let them come to you, then swing before they can strike.",
			"Archers take turns firing from behind the guards. Jump when you see the arrow coming.",
			"You can parry arrows with your sword. Face the incoming arrow and time your swing so it meets the blade.",
			"Dash through incoming arrows. If you’re inside the Widow’s marked area, dash as she strikes.",
			"When the Widow vanishes, move away from where you stood. Strike after she lands."
		])
		lesson_details.assign([
			"A / D · Move    Left click · Swing\nClear two guard waves and bring him to half health to summon the Widow.",
			"Left click again during a swing to chain the next strike.",
			"Space · Jump",
			"Left click · Parry",
			"Left Shift · Dash\nVikram can dash only when he isn’t carrying Betal.",
			"Her charge pushes you away. Watch for the embers on the ground."
		])
	else:
		name = "ForestTutorial"
		location_title = "Betal’s Three Tales"
		titles.assign(["Follow the Wind", "Find Betal", "Carry Him Back", "Return for the Three"])
		lessons.assign([
			"The wind guides you in the correct direction. Follow the breeze to find your way through the jungle.",
			"Cross the bridge and seek Betal at the hanging tree. When the prompt appears, press E to hear him and take him along.",
			"Carry Betal back to the shrine. Complete his tale, then answer his question.",
			"After each of the first two correct answers, return to the tree and carry Betal to the shrine again."
		])
		lesson_details.assign([
			"Watch the breeze to find your way.\nA / D · Move    Space · Jump",
			"A / D · Move    Space · Jump",
			"Keep Betal on your shoulder. Wrong answers retry the question.",
			"Nachiketa in the Underworld\nMarvi in the castle\nPabuji in the desert"
		])

func _show_page() -> void:
	super._show_page()
	var lesson_bottom := lesson.position.y + lesson.get_combined_minimum_size().y
	details.position.y = maxf(625.0, lesson_bottom + 16.0)
