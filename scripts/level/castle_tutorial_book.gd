extends "res://scripts/level/level_tutorial_book.gd"

const PREVIEW = preload("res://scripts/level/castle_tutorial_preview.gd")
const HIDING_PAGE := 2
const TITLES := ["Stealth Takedowns", "Armored Guards", "Hiding & Line of Sight", "Levers & Barrels"]
const LESSONS := [
	"Sneak behind an unhelmeted guard for a quiet takedown.",
	"Helmeted guards resist takedowns. Go around or use a barrel.",
	"Hide behind wells or bundles to break line of sight.",
	"Hold E at the lever to drop the barrel when a guard is directly underneath."
]
const DETAILS := [
	"",
	"",
	"! Noticed   !! Suspicious   !!! Spotted",
	"Hold E for 0.75 seconds until the key badge fills. Release early to cancel. Each lever works once."
]
var cover_gallery: Control

func _init() -> void:
	name = "CastleTutorial"
	titles.assign(TITLES)
	lessons.assign(LESSONS)
	lesson_details.assign(DETAILS)
	location_title = "In the Castle"
	preview_script = PREVIEW

func _build_pages() -> void:
	super._build_pages()
	cover_gallery = Control.new()
	cover_gallery.name = "CoverGallery"
	cover_gallery.position = Vector2(455, 528)
	cover_gallery.size = Vector2(415, 250)
	cover_gallery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_gallery.hide()
	add_child(cover_gallery)

func configure_cover(source: TileMapLayer, props: Array[Array]) -> void:
	var rows := 1 if props.size() <= 3 else 2
	var columns := ceili(float(props.size()) / rows)
	var tile_size := Vector2(source.tile_set.tile_size)
	for index in props.size():
		var cells: Array = props[index]
		var bounds := Rect2i(cells[0], Vector2i.ONE)
		for cell: Vector2i in cells:
			bounds = bounds.merge(Rect2i(cell, Vector2i.ONE))
		var width := minf(130.0, cover_gallery.size.x / columns)
		var height := cover_gallery.size.y / rows
		var row := floori(float(index) / columns)
		var row_count := mini(columns, props.size() - row * columns)
		var center := Vector2(cover_gallery.size.x * 0.5 + width * (index % columns - (row_count - 1) * 0.5),
			height * (row + 0.5))
		var art := TileMapLayer.new()
		art.tile_set = source.tile_set
		art.collision_enabled = false
		art.navigation_enabled = false
		for cell: Vector2i in cells:
			art.set_cell(cell - bounds.position, source.get_cell_source_id(cell),
				source.get_cell_atlas_coords(cell), source.get_cell_alternative_tile(cell))
		var extent := Vector2(bounds.size) * tile_size
		var fit := minf((width - 16.0) / extent.x, (height - 16.0) / extent.y)
		art.scale = Vector2.ONE * fit
		art.position = (center - extent * fit * 0.5).round()
		cover_gallery.add_child(art)

func _show_page() -> void:
	super._show_page()
	var show_cover := page == HIDING_PAGE and cover_gallery.get_child_count() > 0
	cover_gallery.visible = show_cover
	details.position.y = 799 if show_cover else 625
	details.add_theme_font_size_override("font_size", 22 if show_cover else 26)
