extends CanvasLayer

signal tome_landed

const BOOK = preload("res://scripts/level/forest_tutorial_book.gd")
const HUD = preload("res://scripts/level/tutorial_book_hud.gd")

var book: Control
var tome: Button
var level: Node2D
var encounter: Node

func _ready() -> void:
	name = "ForestTutorialHUD"
	layer = 80
	level = get_parent()
	encounter = level.get_node_or_null("BetalTreeEncounter")
	var slots := HUD.make_row(self, "ForestHUDIcons")
	slots.offset_left = -120

	tome = HUD.make_tome_button("Vikram’s guide", _reopen)
	tome.name = "OpenForestTutorial"
	tome.add_to_group("failure_capture_exclusion")
	HUD.add_slot(slots, tome)

func set_chapter(combat: bool, reopen_page: int = 0) -> void:
	tome.hide()
	if book != null:
		remove_child(book)
		book.queue_free()
	book = BOOK.new(combat)
	book.page = reopen_page
	add_child(book)
	book.preview.configure(level, combat)
	book.closed.connect(_fly_book)

func introduce_chapter() -> void:
	_open_book()

func _fly_book() -> void:
	HUD.fly_tome(self, self, tome, tome.show, func(): tome_landed.emit())

func _available() -> bool:
	return not get_tree().paused and level.player.control_enabled and (encounter == null or not encounter.busy)

func _reopen() -> void:
	if _available() and not tome.flying_to_slot:
		_open_book()

func _open_book() -> void:
	tome.hide()
	if encounter != null and encounter.prompt != null:
		encounter.prompt.set_available(false)
	book.open_book()
