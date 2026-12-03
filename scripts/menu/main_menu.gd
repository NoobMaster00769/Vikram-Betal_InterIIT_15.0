extends Control
## Ink-on-paper menu using Humble Pixel's opening and page-turn animations.
signal resume_requested
signal main_menu_requested
@export var pause_mode := false
@export var play_startup_splash := false
const INTRO_PATH := "res://scenes/intro/IntroSequence.tscn"
const INK := Color("302735")
const MUTED := Color("655143")
const GOLD := Color("866346")
var canvas: Control
var page: Control
var book: TextureRect
var section := "Journey"
var settings_tab := "Audio"
var controls_tale := "Vikram"
var tabs: Array[Button] = []
var clock := 0.0
var serif: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
var pixel: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
var busy := true
var paper_sound: AudioStreamPlayer
var select_sound: AudioStreamPlayer
var _last_sound_button: WeakRef
var frame_cache: Dictionary = {}
const PACK := "res://addons/Super Asset Bundle #2 - Adventure Time v1.5/"
const BOOK_ART := preload("res://scripts/minigames/book_opening.gd")
const ORNAMENTED_BOOK := preload("res://assets/ui/failure/ornamented_book.png")
const ANIM := PACK + "Updated Paper Book/Sprites/Inventory Book/"
var transition: Tween
var modal: Control
var cinematic_book: Node2D

func _ready() -> void:
	_input_devices.device_changed.connect(_sync_menu_highlights)
	select_sound = AudioStreamPlayer.new()
	select_sound.name = "MenuSelectSound"
	select_sound.stream = preload("res://assets/menu/sounds/menu_press.wav")
	select_sound.volume_db = 6.0
	add_child(select_sound)
	if not pause_mode:
		_raga_music().play_bed()
		ResourceLoader.load_threaded_request(INTRO_PATH, "PackedScene")
	if has_node("MenuCanvas"):
		await _ready_baked()
		return
	# The gameplay pause book still uses the shared procedural builder.
	canvas = Control.new()
	canvas.name = "MenuCanvas"
	canvas.size = Vector2(1920, 1080)
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(canvas)
	resized.connect(_fit)
	_fit()
	_build_backdrop()
	_paper(canvas, Rect2(690, 70, 540, 98))
	_label(canvas, "Kathā Reborn", Rect2(690, 63, 540, 100), 65, INK, true, true)
	_label(canvas, "T A L E S   B E Y O N D   T H E   N I G H T", Rect2(530, 176, 860, 34), 20, Color("b8a080"), true)
	book = _image(canvas, ORNAMENTED_BOOK.resource_path, Rect2(153.6, -105.8, 1612.8, 1296), Color(0.79, 0.75, 0.7))
	book.name = "AnimatedBook"
	page = Control.new()
	page.name = "BookContent"
	canvas.add_child(page)
	for i in range(3):
		var title: String = ["Journey", "Settings", "Controls"][i]
		var tab := _button(canvas, ["I", "II", "III"][i], Rect2(1538, 413 + i * 92, 100, 66), func(): _show(title))
		tab.add_theme_font_override("font", pixel)
		tab.add_theme_font_size_override("font_size", 32)
		# Center on the bookmark's main paper face, excluding its binding and tail.
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var inset := StyleBoxEmpty.new()
			inset.content_margin_left = 18
			inset.content_margin_right = 22
			inset.content_margin_top = 3
			inset.content_margin_bottom = 12
			tab.add_theme_stylebox_override(state, inset)
		tab.tooltip_text = title
		var paper := _image(tab, PACK + "Paper Pack/Sprites/Content/Bookmarks/1.png", Rect2(-10, -1, 120, 65), Color(0.79, 0.75, 0.7))
		paper.show_behind_parent = true
		tabs.append(tab)
	_label(canvas, "↑ ↓ / Tab  Choose     Enter  Select     Esc  " + ("Resume / Back" if pause_mode else "Back"), Rect2(400, 1016, 1120, 36), 24, Color("b8a080"), true)
	paper_sound = AudioStreamPlayer.new()
	paper_sound.stream = preload("res://assets/menu/sounds/paper.wav")
	paper_sound.volume_db = -8.0
	add_child(paper_sound)
	_render("Journey")
	page.hide()
	for tab in tabs: tab.hide()
	await _book_animation("Book Open and Close/Style 2/Open")
	page.show()
	for tab in tabs: tab.show()
	busy = false
	_focus_page()

func _exit_tree() -> void:
	if not pause_mode and is_inside_tree():
		_raga_music().stop_bed()

func _ready_baked() -> void:
	canvas = $MenuCanvas
	book = $MenuCanvas/AnimatedBook
	page = $MenuCanvas/BookContent
	paper_sound = $PaperSound
	if pause_mode:
		_configure_pause_spreads()
	for button: Button in canvas.find_children("*", "Button", true, false):
		_connect_hover_sound(button)
		if not button.has_meta("menu_action"):
			continue
		var action: String = button.get_meta("menu_action")
		if action.is_empty():
			continue
		button.add_theme_color_override("font_color", INK)
		_wire_button(button, button.get_child(0) as TextureRect, _baked_action.bind(action))
		if action.begins_with("toggle:"):
			button.toggled.connect(_set_baked_toggle.bind(button, action.trim_prefix("toggle:")))
	var slider: HSlider = page.get_node("SettingsAudio/MasterVolume")
	slider.value_changed.connect(_set_baked_volume)
	var resolution: OptionButton = page.get_node("SettingsDisplay/Resolution")
	var popup := resolution.get_popup()
	popup.transparent_bg = true
	popup.add_theme_font_override("font", pixel)
	popup.add_theme_font_size_override("font_size", 26)
	popup.add_theme_color_override("font_color", INK)
	popup.add_theme_color_override("font_hover_color", Color("853c2c"))
	popup.add_theme_color_override("font_accelerator_color", MUTED)
	var parchment := _style(Color("b99a74"), GOLD, 2)
	parchment.content_margin_top = 10
	parchment.content_margin_bottom = 10
	popup.add_theme_stylebox_override("panel", parchment)
	popup.add_theme_stylebox_override("hover", _style(Color("d0ae85"), Color("a17b54")))
	popup.add_theme_constant_override("v_separation", 16)
	resolution.item_selected.connect(func(index: int):
		Preferences.set_value("resolution", resolution.get_item_metadata(index))
	)
	_build_controller_settings()
	resized.connect(_fit)
	_fit()
	_render("Journey")
	page.hide()
	for tab in tabs: tab.hide()
	if play_startup_splash and not pause_mode:
		var splash := preload("res://scripts/menu/startup_splash.gd").new()
		canvas.add_child(splash)
		splash.start(self)
		await splash.finished
		busy = false
		_focus_page()
		return
	if pause_mode:
		paper_sound.play()
	await _book_animation("Book Open and Close/Style 2/Open")
	page.show()
	for tab in tabs: tab.show()
	busy = false
	_focus_page()

func _configure_pause_spreads() -> void:
	var journey := page.get_node("Journey")
	journey.get_node("TheChronicle").text = "A quiet moment"
	journey.get_node("MainMenu").text = "Tale paused"
	journey.get_node("WhereShallTheStoryTakeYou?").text = "Your place in the story is held."
	journey.get_node("AKingBoundByAPromise_").text = "The tale can wait a little."
	journey.get_node("ASpiritWithAStoryToTell_").text = "Return when you are ready."
	_label(journey, "Your journey will continue.", Rect2(440, 863, 445, 38), 24, MUTED, true)
	var resume: Button = journey.get_node("BeginTheTale")
	resume.text = "Resume the tale"
	resume.set_meta("menu_action", "resume")
	var main_menu: Button = journey.get_node("CloseTheBook")
	main_menu.text = "Main menu"
	main_menu.set_meta("menu_action", "confirm_leave")

	var hint: Label = $"MenuCanvas/↑↓_TabChooseEnterSelectEscBack"
	hint.text = "↑ ↓ / Tab  Choose     Enter  Select     Esc  Resume / Back"

func _baked_action(action: String) -> void:
	var value := action.get_slice(":", 1)
	match action.get_slice(":", 0):
		"begin": _begin()
		"quit": _quit_animated()
		"resume": _resume_tale()
		"confirm_leave": _confirm_quit()
		"section": _show(value)
		"settings":
			settings_tab = value
			_show("Settings")
		"controls":
			controls_tale = value
			_show("Controls")

func _set_baked_toggle(enabled: bool, button: Button, key: String) -> void:
	Preferences.set_value(key, enabled)
	button.text = "ON" if enabled else "OFF"

func _set_baked_volume(value: float) -> void:
	Preferences.set_value("volume", value)
	page.get_node("SettingsAudio/VolumeAmount").text = str(int(value)) + "%"

func _render_baked(which: String) -> void:
	var key := which
	if which == "Settings": key += settings_tab
	elif which == "Controls": key += controls_tale
	for spread: Control in page.get_children():
		spread.visible = spread.name == key
	var active := page.get_node(NodePath(key))
	for button in active.find_children("*", "Button", true, false):
		if button.has_meta("settings_tab"):
			button.add_theme_color_override("font_color", INK)
	for button: Button in active.find_children("*", "Button", true, false):
		var action: String = button.get_meta("menu_action", "")
		if action.begins_with("toggle:"):
			var enabled: bool = Preferences.values[action.trim_prefix("toggle:")]
			button.set_pressed_no_signal(enabled)
			button.text = "ON" if enabled else "OFF"
	if key == "SettingsAudio":
		active.get_node("MasterVolume").set_value_no_signal(Preferences.values.volume)
		active.get_node("VolumeAmount").text = str(int(Preferences.values.volume)) + "%"
	elif key == "SettingsDisplay":
		var resolution: OptionButton = active.get_node("Resolution")
		resolution.clear()
		for dimensions: Vector2i in Preferences.available_resolutions():
			var index := resolution.item_count
			resolution.add_item("%d × %d" % [dimensions.x, dimensions.y])
			resolution.set_item_metadata(index, dimensions)
			resolution.get_popup().set_item_as_radio_checkable(index, false)
			if dimensions == Preferences.values.resolution: resolution.select(index)

func _fit() -> void:
	if canvas == null:
		return
	var factor := minf(size.x / 1920.0, size.y / 1080.0)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - Vector2(1920, 1080) * factor) * 0.5

func _build_backdrop() -> void:
	var base := ColorRect.new()
	base.size = Vector2(1920, 1080)
	base.color = Color(0.055, 0.078, 0.137, 0.91) if pause_mode else Color("0e1423")
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(base)
	if not pause_mode:
		_build_forest_backdrop()
	var decor := Control.new()
	decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(decor)
	decor.draw.connect(func():
		decor.draw_rect(Rect2(310, 214, 1300, 775), Color("181e2a"))
		decor.draw_rect(Rect2(320, 224, 1280, 755), Color("34333b"), false, 2)
		decor.draw_arc(Vector2(960, 580), 368, 0, TAU, 100, Color("272d39"), 2)
		for v in [Vector2(72, 65), Vector2(1848, 65), Vector2(72, 1015), Vector2(1848, 1015)]:
			var d := Vector2(1 if v.x < 960 else -1, 1 if v.y < 540 else -1)
			decor.draw_line(v, v + Vector2(d.x * 80, 0), Color("7e674d"), 2)
			decor.draw_line(v, v + Vector2(0, d.y * 80), Color("7e674d"), 2)
			decor.draw_rect(Rect2(v + d * 12 - Vector2(3, 3), Vector2(6, 6)), Color("b09873"))
	)

func _build_forest_backdrop() -> void:
	var forest := Control.new()
	forest.name = "NightForestBackdrop"
	forest.size = Vector2(1920, 1080)
	forest.clip_contents = true
	forest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(forest)
	# Reuse the playable forest's depth layers with a cool night tint.
	for i in range(4):
		var layer := _image(forest, "res://assets/level_background/Background/BackgroundA%d.png" % (i + 1), Rect2(0, -200, 1920, 1536), Color(0.48, 0.58, 0.76) if i == 0 else Color(0.72, 0.82, 1.0))
		layer.name = "ForestDepth%d" % i
	var blue := ColorRect.new()
	blue.size = forest.size
	blue.color = Color(0.035, 0.055, 0.12, 0.3)
	blue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forest.add_child(blue)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.025, 0.035, 0.075, 0), Color(0.025, 0.035, 0.075, 0.78)])
	gradient.offsets = PackedFloat32Array([0.15, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.46)
	texture.fill_to = Vector2(1.0, 1.0)
	texture.width = 512
	texture.height = 288
	var vignette := TextureRect.new()
	vignette.texture = texture
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.size = forest.size
	vignette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forest.add_child(vignette)

func _process(delta: float) -> void:
	if not Preferences.values.reduced_motion:
		clock += delta

func _show(which: String) -> void:
	if busy or is_instance_valid(modal): return
	busy = true
	page.hide()
	paper_sound.play()
	await _book_animation("Book Page Flip/Style 1/Flip Right" if which == "Journey" else "Book Page Flip/Style 1/Flip Left")
	_render(which)
	page.show()
	page.modulate.a = 0.0 if not Preferences.values.reduced_motion else 1.0
	if is_instance_valid(transition): transition.kill()
	transition = create_tween()
	transition.tween_property(page, "modulate:a", 1.0, 0.15)
	busy = false
	_focus_page()

func _left_page() -> void:
	_label(page, "A quiet moment" if pause_mode else "The chronicle", Rect2(437, 260, 450, 90), 53, INK, true, true)
	_ornament(page, Vector2(465, 357), 395)
	_label(page, "Vikram & Betal", Rect2(440, 389, 445, 65), 43, INK, true, true)
	var art := Control.new()
	art.position = Vector2(455, 470)
	art.size = Vector2(420, 240)
	art.clip_contents = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(art)
	_image(art, "res://assets/intro/s04_tree.png", Rect2(-15, -15, 470, 265), Color.WHITE)
	_image(art, "res://assets/intro/s04_vikram.png", Rect2(32, 18, 375, 225), Color.WHITE)
	_ornament(page, Vector2(475, 735), 375)
	_label(page, "The tale can wait a little." if pause_mode else "A king bound by a promise.", Rect2(440, 763, 445, 38), 28, INK, true)
	_label(page, "Return when you are ready." if pause_mode else "A spirit with a story to tell.", Rect2(440, 809, 445, 38), 28, INK, true)
	_label(page, "Your journey will continue." if pause_mode else "The ancient banyan awaits.", Rect2(440, 863, 445, 38), 24, MUTED, true)

func _settings_left_page() -> void:
	_label(page, "Make it yours", Rect2(437, 260, 450, 90), 56, INK, true, true)
	_ornament(page, Vector2(465, 357), 395)
	var titles := {"Audio": "Sound & silence", "Display": "A window into the tale", "Comfort": "At your own pace"}
	_label(page, titles[settings_tab], Rect2(440, 389, 445, 65), 39, INK, true, true)
	var emblem := Control.new()
	emblem.position = Vector2(455, 470)
	emblem.size = Vector2(420, 240)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(emblem)
	var kind := settings_tab
	emblem.draw.connect(func():
		var center := Vector2(210, 120)
		emblem.draw_arc(center, 100, 0, TAU, 96, GOLD, 2)
		emblem.draw_arc(center, 92, 0, TAU, 96, GOLD, 1)
		match kind:
			"Audio":
				emblem.draw_colored_polygon(PackedVector2Array([Vector2(163, 99), Vector2(182, 99), Vector2(207, 77), Vector2(207, 163), Vector2(182, 141), Vector2(163, 141)]), INK)
				emblem.draw_arc(Vector2(201, 120), 38, -0.9, 0.9, 24, INK, 3)
				emblem.draw_arc(Vector2(201, 120), 58, -0.9, 0.9, 24, INK, 3)
			"Display":
				emblem.draw_rect(Rect2(145, 74, 130, 85), INK, false, 3)
				emblem.draw_rect(Rect2(154, 83, 112, 67), GOLD, false, 2)
				emblem.draw_line(Vector2(210, 159), Vector2(210, 178), INK, 3)
				emblem.draw_line(Vector2(181, 180), Vector2(239, 180), INK, 3)
			"Comfort":
				emblem.draw_arc(Vector2(210, 106), 42, 0.2, PI - 0.2, 40, INK, 3)
				emblem.draw_line(Vector2(154, 110), Vector2(172, 118), INK, 3)
				emblem.draw_line(Vector2(266, 110), Vector2(248, 118), INK, 3)
				emblem.draw_line(Vector2(181, 144), Vector2(174, 155), INK, 3)
				emblem.draw_line(Vector2(239, 144), Vector2(246, 155), INK, 3)
				emblem.draw_line(Vector2(210, 150), Vector2(210, 164), INK, 3)
	)
	_ornament(page, Vector2(475, 735), 375)
	var lines: Array = {
		"Audio": ["Let every tale be heard.", "Set the volume to suit your space.", "Or enjoy a moment of silence."],
		"Display": ["Find your view of the chronicle.", "Choose a window or fill the screen.", "The book keeps its proportions."],
		"Comfort": ["Settle into the story.", "Choose less motion or larger subtitles.", "Read and explore at your own pace."],
	}[settings_tab]
	for i in range(lines.size()):
		_label(page, lines[i], Rect2(440, 768 + i * 48, 445, 38), 24, INK if i == 0 else MUTED, true)

func _heading(title: String, subtitle: String) -> void:
	_label(page, title, Rect2(1018, 260, 455, 90), 60, INK, true, true)
	_ornament(page, Vector2(1045, 357), 395)
	_label(page, subtitle, Rect2(1020, 389, 455, 50), 23, MUTED, true)

func _journey() -> void:
	if pause_mode:
		_heading("Tale paused", "Your place in the story is held.")
		_button(page, "Resume the tale", Rect2(1040, 484, 405, 78), _resume_tale, true)
		_button(page, "Settings", Rect2(1040, 584, 405, 78), func(): _show("Settings"))
		_button(page, "Controls", Rect2(1040, 684, 405, 78), func(): _show("Controls"))
		_button(page, "Main menu", Rect2(1040, 784, 405, 78), _confirm_quit)
		return
	_heading("Main menu", "Where shall the story take you?")
	_button(page, "Begin the tale", Rect2(1040, 484, 405, 78), _begin, true)
	_button(page, "Settings", Rect2(1040, 584, 405, 78), func(): _show("Settings"))
	_button(page, "Controls", Rect2(1040, 684, 405, 78), func(): _show("Controls"))
	_button(page, "Close the book", Rect2(1040, 784, 405, 78), _quit_animated)

func _settings() -> void:
	_heading("Settings", "Preferences are saved automatically.")
	for i in range(3):
		var title: String = ["Audio", "Display", "Comfort"][i]
		var b := _button(page, title, Rect2(1020 + i * 152, 466, 144, 52), func():
			settings_tab = title
			_show("Settings")
		)
		if settings_tab == title:
			b.add_theme_color_override("font_color", Color("853c2c"))
	match settings_tab:
		"Audio":
			_label(page, "Master volume", Rect2(1030, 560, 350, 38), 24, INK)
			var amount := _label(page, str(int(Preferences.values.volume)) + "%", Rect2(1370, 560, 75, 38), 22, GOLD)
			var slider := HSlider.new()
			slider.name = "MasterVolume"
			slider.position = Vector2(1030, 622)
			slider.size = Vector2(390, 38)
			slider.min_value = 0
			slider.max_value = 100
			slider.step = 1
			slider.value = Preferences.values.volume
			slider.add_theme_stylebox_override("slider", _style(Color("29251f"), Color("8e7956")))
			slider.add_theme_stylebox_override("grabber_area", _style(GOLD, GOLD))
			page.add_child(slider)
			slider.value_changed.connect(func(value: float):
				Preferences.set_value("volume", value)
				amount.text = str(int(value)) + "%"
			)
			_toggle("Mute all audio", "muted", 710)
		"Display":
			_toggle("Fullscreen", "fullscreen", 545)
			_label(page, "Window resolution", Rect2(1030, 610, 420, 32), 23, INK)
			_resolution_selector()
			_toggle("VSync", "vsync", 715)
			_label(page, "Fullscreen uses your screen's native resolution.\n16:9 layout preserved in every display mode.", Rect2(1030, 778, 420, 52), 18, MUTED)
		"Comfort":
			_toggle("Less menu motion", "reduced_motion", 565)
			_toggle("Larger subtitles", "large_subtitles", 665)
			_label(page, "Keyboard: Tab / arrows to move, Enter to select.\nHold Space or Enter to skip an introduction.", Rect2(1030, 755, 500, 65), 19, MUTED)
	_button(page, "Return", Rect2(1040, 844, 405, 55), func(): _show("Journey"))

func _resolution_selector() -> void:
	var choices := Preferences.available_resolutions()
	var resolution := OptionButton.new()
	resolution.name = "Resolution"
	resolution.tooltip_text = "Exact game window size in pixels."
	resolution.position = Vector2(1030, 650)
	resolution.size = Vector2(420, 52)
	resolution.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resolution.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resolution.add_theme_font_override("font", pixel)
	resolution.add_theme_font_size_override("font_size", 26)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		resolution.add_theme_color_override(state, INK)
	for state in ["normal", "hover", "pressed"]:
		resolution.add_theme_stylebox_override(state, _style(Color("c5a27a") if state == "normal" else Color("d0ae85"), GOLD))
	resolution.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color("853c2c"), 2))
	# Replace the stock white arrow with a small ink chevron.
	var arrow := Image.create(12, 8, false, Image.FORMAT_RGBA8)
	arrow.fill(Color.TRANSPARENT)
	for y in range(5):
		for x in range(y, 10 - y):
			arrow.set_pixel(x + 1, y + 1, INK)
	resolution.add_theme_icon_override("arrow", ImageTexture.create_from_image(arrow))
	resolution.add_theme_constant_override("modulate_arrow", 0)
	var popup := resolution.get_popup()
	popup.transparent_bg = true
	popup.add_theme_font_override("font", pixel)
	popup.add_theme_font_size_override("font_size", 26)
	popup.add_theme_color_override("font_color", INK)
	popup.add_theme_color_override("font_hover_color", Color("853c2c"))
	popup.add_theme_color_override("font_accelerator_color", MUTED)
	var parchment := _style(Color("b99a74"), GOLD, 2)
	parchment.content_margin_top = 10
	parchment.content_margin_bottom = 10
	popup.add_theme_stylebox_override("panel", parchment)
	popup.add_theme_stylebox_override("hover", _style(Color("d0ae85"), Color("a17b54")))
	popup.add_theme_constant_override("v_separation", 16)
	for i in range(choices.size()):
		var dimensions: Vector2i = choices[i]
		# Plain items avoid the stock radio circles, keeping the list like ink on paper.
		resolution.add_item("%d × %d" % [dimensions.x, dimensions.y])
		popup.set_item_as_radio_checkable(i, false)
		if dimensions == Preferences.values.resolution:
			resolution.select(i)
	resolution.item_selected.connect(func(index: int):
		Preferences.set_value("resolution", choices[index])
	)
	_connect_hover_sound(resolution)
	page.add_child(resolution)

func _toggle(title: String, key: String, y: float) -> void:
	_label(page, title, Rect2(1030, y + 8, 315, 42), 23, INK)
	var toggle := _button(page, "ON" if Preferences.values[key] else "OFF", Rect2(1350, y, 100, 52), func(): pass)
	toggle.toggle_mode = true
	toggle.button_pressed = bool(Preferences.values[key])
	toggle.toggled.connect(func(enabled: bool):
		Preferences.set_value(key, enabled)
		toggle.text = "ON" if enabled else "OFF"
	)

func _controls() -> void:
	_label(page, "Controls", Rect2(437, 260, 450, 90), 60, INK, true, true)
	_ornament(page, Vector2(465, 357), 395)
	_label(page, "Choose a tale", Rect2(440, 389, 445, 42), 25, MUTED, true)
	var tales := ["Vikram", "Nachiketa", "Marvi", "Pabuji"]
	for i in range(tales.size()):
		var tale: String = tales[i]
		var entry := _button(page, tale, Rect2(470, 443 + i * 73, 370, 62), func():
			controls_tale = tale
			_show("Controls")
		)
		if controls_tale == tale:
			entry.add_theme_color_override("font_color", Color("853c2c"))
	_ornament(page, Vector2(475, 736), 375)
	_label(page, "All tales", Rect2(450, 748, 420, 38), 30, INK, true, true)
	var shared := ["Esc  Pause / back", "Arrows / Tab  Navigate menus", "Enter / Space  Select", "Hold Space / Enter  Skip intro"]
	for i in range(shared.size()):
		_label(page, shared[i], Rect2(455, 790 + i * 24, 420, 26), 22, MUTED)
	var subtitle: String = {"Vikram": "The forest · Movement & combat", "Nachiketa": "The underworld · Trials & puzzles", "Marvi": "The castle · Stealth & clues", "Pabuji": "The desert · Riding & rescue"}[controls_tale]
	_heading(controls_tale, subtitle)
	var bindings: Array = []
	match controls_tale:
		"Vikram":
			bindings = [
				["A / D  or  ← / →", "Move left / right"],
				["Space / W / ↑", "Jump; release for a shorter leap"],
				["Left mouse", "Attack; click again to chain strikes"],
				["E", "Hear or take Betal at the tree"],
				["Carry Betal to the shrine", "Walk back to continue the tale"],
			]
		"Nachiketa":
			bindings = [
				["A / D · Space / W / ↑", "Move and jump"],
				["Left mouse · E", "Attack · interact with a guardian"],
				["Mandala · Arrow keys", "Select tile; E / Space turn, Q reverse"],
				["Rhythm · WASD / Arrows", "Match notes; R restarts the phrase"],
				["Chess · Left mouse", "Choose a piece, then its destination"],
				["Esc inside a puzzle", "Close the book and return to the tale"],
			]
		"Marvi":
			bindings = [
				["A / D  or  ← / →", "Move left / right"],
				["Space / W / ↑", "Jump over obstacles"],
				["Hold Shift", "Sneak past the guards"],
				["E", "Use the nearby interaction prompt"],
				["Tab", "Read your collected clue page"],
			]
		"Pabuji":
			bindings = [
				["A / D  or  ← / →", "Walk or ride left / right"],
				["Space / W / ↑", "Jump on foot or on horseback"],
				["Left mouse", "Attack with sword or mounted spear"],
				["E beside your horse", "Mount / dismount"],
				["E at an interaction prompt", "Use the nearby object"],
			]
	var spacing := 62 if bindings.size() > 5 else 74
	for i in range(bindings.size()):
		_control_row(1030, 456 + i * spacing, bindings[i][0], bindings[i][1])
	if controls_tale == "Vikram":
		_label(page, "Left Shift · Dash", Rect2(1030, 814, 420, 30), 26, INK)
	_button(page, "Return", Rect2(1040, 844, 405, 55), func(): _show("Journey"))

func _control_row(x: float, y: float, keys: String, description: String) -> void:
	var key := _label(page, keys, Rect2(x, y, 420, 32), 26, INK)
	key.name = "ControlBinding"
	_label(page, description, Rect2(x, y + 32, 420, 30), 22, MUTED)

func _resume_tale() -> void:
	if busy:
		return
	busy = true
	if is_instance_valid(transition):
		transition.kill()
	page.hide()
	for tab in tabs:
		tab.hide()
	paper_sound.play()
	await _book_animation("Book Open and Close/Style 2/Close")
	resume_requested.emit()

func _begin() -> void:
	if busy: return
	busy = true
	if is_instance_valid(transition):
		transition.kill()
	page.modulate.a = 1.0
	var departure := preload("res://scripts/menu/book_departure.gd").new()
	canvas.add_child(departure)
	departure.start(self)
	await departure.finished
	while ResourceLoader.load_threaded_get_status(INTRO_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var intro := ResourceLoader.load_threaded_get(INTRO_PATH) as PackedScene
	if intro == null:
		push_error("Could not load the opening cinematic.")
		departure.restore_menu()
		departure.queue_free()
		busy = false
		_focus_page()
		return
	# Scene replacement leaves an empty frame. Keep a root-level black cover
	# until the incoming scene has completed ready and drawn its first frame.
	var cover := CanvasLayer.new()
	cover.layer = 100
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(black)
	get_tree().root.add_child(cover)
	var tree := get_tree()
	tree.scene_changed.connect(func():
		RenderingServer.frame_post_draw.connect(cover.queue_free, CONNECT_ONE_SHOT)
	, CONNECT_ONE_SHOT)
	tree.change_scene_to_packed(intro)

func _quit_animated() -> void:
	if busy:
		return
	_close_modal()
	busy = true
	if is_instance_valid(transition):
		transition.kill()
	page.hide()
	for tab in tabs:
		tab.hide()
	paper_sound.play()
	await _book_animation("Book Open and Close/Style 2/Close")
	# Leave the closed book visible briefly before the game window disappears.
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()

func _confirm_quit() -> void:
	if is_instance_valid(modal):
		return
	modal = Control.new()
	modal.name = "QuitConfirmation"
	for button in canvas.find_children("*", "BaseButton", true, false):
		button.set_meta("previous_focus_mode", button.focus_mode)
		button.focus_mode = Control.FOCUS_NONE
	canvas.add_child(modal)
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.8)
	veil.size = Vector2(1920, 1080)
	modal.add_child(veil)
	# Reuse the book's actual page, preserving its pixel border and corner motifs.
	var parchment := AtlasTexture.new()
	parchment.atlas = load(ANIM + "Book Open and Close/Style 2/Open/4.png")
	parchment.region = Rect2(124, 182, 318, 386)
	var panel := NinePatchRect.new()
	panel.name = "ConfirmationParchment"
	panel.texture = parchment
	panel.patch_margin_left = 32
	panel.patch_margin_top = 32
	panel.patch_margin_right = 32
	panel.patch_margin_bottom = 32
	panel.position = Vector2(610, 370)
	panel.size = Vector2(700, 320)
	panel.modulate = Color(0.79, 0.75, 0.7)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(panel)
	_ornament(modal, Vector2(730, 465), 460)
	_label(modal, "Return to the main menu?" if pause_mode else "Close the chronicle?", Rect2(650, 400, 620, 60), 38, INK, true, true)
	if pause_mode:
		_label(modal, "Leaving ends this journey. Progress is not saved.", Rect2(650, 470, 620, 45), 22, MUTED, true)
	var stay := _button(modal, "Keep reading", Rect2(680, 545, 260, 65), _close_modal, true)
	var leave := _button(modal, "Main menu" if pause_mode else "Quit game", Rect2(980, 545, 260, 65), func():
		if pause_mode:
			main_menu_requested.emit()
		else:
			_quit_animated()
	)
	stay.focus_next = stay.get_path_to(leave)
	stay.focus_previous = stay.get_path_to(leave)
	leave.focus_next = leave.get_path_to(stay)
	leave.focus_previous = leave.get_path_to(stay)
	stay.grab_focus()

func _close_modal() -> void:
	if is_instance_valid(modal):
		canvas.remove_child(modal)
		modal.queue_free()
		modal = null
		for button in canvas.find_children("*", "BaseButton", true, false):
			if button.has_meta("previous_focus_mode"):
				button.focus_mode = button.get_meta("previous_focus_mode")
		_focus_page()

func _unhandled_input(event: InputEvent) -> void:
	if (event.is_action_pressed("ui_cancel") or (pause_mode and event.is_action_pressed("pause_game"))) and not event.is_echo() and not busy:
		# Resuming detaches this book, so consume the event before emitting.
		get_viewport().set_input_as_handled()
		if is_instance_valid(modal):
			_close_modal()
		elif section != "Journey":
			_show("Journey")
		elif pause_mode:
			_resume_tale()
		else:
			_confirm_quit()

func _label(parent: Node, content: String, bounds: Rect2, font_size: int, color: Color, centered := false, use_serif := false) -> Label:
	var label := Label.new()
	label.text = content
	# Smooth font sampling prevents missing strokes at fractional window scales.
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.position = bounds.position
	label.size = bounds.size
	label.add_theme_font_override("font", pixel)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if use_serif:
		label.add_theme_font_override("font", serif)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _style(fill: Color, border: Color, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.content_margin_left = 18
	style.content_margin_right = 18
	return style

func _button(parent: Node, title: String, bounds: Rect2, action: Callable, _primary := false) -> Button:
	var button := Button.new()
	button.text = title
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	button.position = bounds.position
	button.size = bounds.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", serif)
	button.add_theme_font_size_override("font_size", 44 if bounds.size.y > 60 else 31)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", Color("853c2c"))
	button.add_theme_color_override("font_focus_color", Color("853c2c"))
	button.add_theme_color_override("font_pressed_color", Color("853c2c"))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	parent.add_child(button)
	var marker := _image(button, PACK + "Paper Pack/Sprites/Content/Bookmarks/16.png", Rect2(-27, (bounds.size.y - 35) / 2, 54, 35), Color(0.79, 0.75, 0.7))
	marker.hide()
	_wire_button(button, marker, action)
	return button

func _wire_button(button: Button, marker: TextureRect, action: Callable) -> void:
	_connect_hover_sound(button)
	button.set_meta("menu_marker", marker)
	button.focus_entered.connect(_sync_menu_highlights)
	button.focus_exited.connect(marker.hide)
	button.mouse_entered.connect(func():
		if not busy and not _input_devices.controller_active:
			button.grab_focus()
			_sync_menu_highlights()
	)
	button.mouse_exited.connect(func():
		if not button.has_focus(): marker.hide()
	)
	button.pressed.connect(func():
		if not busy: action.call()
	)

func _connect_hover_sound(button: Button) -> void:
	if button.has_meta("menu_hover_sound_connected"):
		return
	button.set_meta("menu_hover_sound_connected", true)
	button.mouse_entered.connect(_select_sound_button.bind(button))
	button.focus_entered.connect(_select_sound_button.bind(button))

func _select_sound_button(button: Button) -> void:
	if busy or button.disabled or not button.is_visible_in_tree():
		return
	if _last_sound_button != null and _last_sound_button.get_ref() == button:
		return
	_last_sound_button = weakref(button)
	_play_select_sound()

func _play_select_sound() -> void:
	if is_instance_valid(select_sound):
		select_sound.play()

func _sync_menu_highlights() -> void:
	if not is_inside_tree() or not is_instance_valid(canvas): return
	for button in canvas.find_children("*", "Button", true, false):
		if not button.has_meta("menu_marker"): continue
		var marker: TextureRect = button.get_meta("menu_marker")
		marker.visible = button.has_focus() and button.is_visible_in_tree()
		# A hidden mouse pointer must not leave its former hover painted on paper.
		var hover_ink := Color("853c2c") if button.has_focus() or not _input_devices.controller_active else INK
		button.add_theme_color_override("font_hover_color", hover_ink)
		button.add_theme_color_override("font_hover_pressed_color", hover_ink)

func _image(parent: Node, path: String, bounds: Rect2, tint: Color) -> TextureRect:
	var image := TextureRect.new()
	image.texture = load(path)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.position = bounds.position
	image.size = bounds.size
	image.modulate = tint
	# These story layers are ink silhouettes on white, rather than RGBA cutouts.
	if path.get_file() in ["s03_far.png", "s03_mid.png", "s04_tree.png", "s04_vikram.png"]:
		var ink_material := ShaderMaterial.new()
		ink_material.shader = preload("res://shaders/menu_ink.gdshader")
		ink_material.set_shader_parameter("tint", Color("755c48") if path.get_file() != "s04_vikram.png" else INK)
		ink_material.set_shader_parameter("edge_fade", 0.09)
		image.material = ink_material
		image.modulate = Color(1, 1, 1, tint.a)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

func _render(which: String) -> void:
	section = which
	if page.has_node("Journey"):
		_render_baked(which)
		return
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	if which == "Settings":
		_settings_left_page()
	elif which == "Journey":
		_left_page()
	match which:
		"Journey": _journey()
		"Settings": _settings()
		"Controls": _controls()

func _focus_page() -> void:
	var first := page.find_children("*", "Button", true, false)
	first = first.filter(func(button: Button): return button.is_visible_in_tree())
	if section == "Controls":
		for button in first:
			if button.text == controls_tale:
				_grab_page_focus.call_deferred(button)
				return
	# Rebuilding a settings page must preserve its active tab's focus.
	# Focusing the first button always selected Audio after every page turn.
	if section == "Settings":
		for button in first:
			if button.text == settings_tab:
				_grab_page_focus.call_deferred(button)
				return
	if not first.is_empty():
		_grab_page_focus.call_deferred(first[0])

func _grab_page_focus(button: Control) -> void:
	# A quick page change or resume can remove the queued focus target.
	if is_instance_valid(button) and button.is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()

func _book_animation(path: String) -> void:
	if not frame_cache.has(path):
		if path.begins_with("Book Page Flip/"):
			frame_cache[path] = BOOK_ART.turn_frames(path.ends_with("Flip Left"))
		else:
			var opening := BOOK_ART.FRAMES.duplicate()
			if path.ends_with("/Close"):
				opening.reverse()
			frame_cache[path] = opening
	if Preferences.values.reduced_motion:
		book.texture = frame_cache[path][-1]
		return
	for frame in frame_cache[path]:
		if not is_inside_tree():
			return
		book.texture = frame
		await get_tree().create_timer(0.065).timeout

func _paper(parent: Node, bounds: Rect2) -> void:
	# Use the matching left, center and right paper pieces so no bookmark seam
	# crosses the title. Each cap preserves the original pixel proportions.
	var base := PACK + "Updated Paper Book/Sprites/Content/5 Holders/"
	_image(parent, base + "19.png", Rect2(bounds.position, Vector2(64, bounds.size.y)), Color(0.79, 0.75, 0.7))
	_image(parent, base + "20.png", Rect2(bounds.position + Vector2(64, 0), Vector2(bounds.size.x - 128, bounds.size.y)), Color(0.79, 0.75, 0.7))
	_image(parent, base + "21.png", Rect2(bounds.position + Vector2(bounds.size.x - 64, 0), Vector2(64, bounds.size.y)), Color(0.79, 0.75, 0.7))

func _ornament(parent: Node, at: Vector2, width: float) -> void:
	var art := Control.new()
	art.position = at
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	art.draw.connect(func():
		var c := Color("8d7053")
		art.draw_line(Vector2.ZERO, Vector2(width / 2 - 18, 0), c, 2)
		art.draw_line(Vector2(width / 2 + 18, 0), Vector2(width, 0), c, 2)
		var x := width / 2
		art.draw_colored_polygon(PackedVector2Array([Vector2(x-7,0),Vector2(x,-6),Vector2(x+7,0),Vector2(x,6)]), c)
	)

# Controller preferences are available in the main menu and the shared pause book.
var controller_status: Label
var controller_picker: OptionButton

func _build_controller_settings() -> void:
	var spreads := ["SettingsAudio", "SettingsDisplay", "SettingsComfort"]
	var spread := Control.new()
	spread.name = "SettingsInput"
	page.add_child(spread)
	spreads.append("SettingsInput")
	for spread_name in spreads:
		var parent := page.get_node(NodePath(spread_name))
		for i in range(4):
			var title: String = ["Audio", "Display", "Comfort", "Input"][i]
			var tab := parent.get_node_or_null(NodePath(title)) as Button
			if tab == null:
				tab = _button(parent, title, Rect2(1015 + i * 115, 466, 112, 52), func():
					settings_tab = title
					_show("Settings")
				)
			tab.position = Vector2(1015 + i * 115, 466)
			tab.size = Vector2(112, 52)
			tab.add_theme_font_size_override("font_size", 25)
			tab.set_meta("settings_tab", title)
			if tab.get_child_count() > 0 and tab.get_child(0) is TextureRect: tab.get_child(0).modulate.a = 0.0
	_label(spread, "In your hands", Rect2(437, 260, 450, 90), 60, INK, true, true)
	_ornament(spread, Vector2(465, 357), 395)
	_label(spread, "Play your way", Rect2(440, 389, 445, 65), 39, INK, true, true)
	var emblem := Control.new()
	emblem.name = "InputIllustration"
	emblem.position = Vector2(455, 470)
	emblem.size = Vector2(420, 240)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.add_child(emblem)
	emblem.draw.connect(func():
		var center := Vector2(210, 120)
		emblem.draw_arc(center, 100, 0, TAU, 96, GOLD, 2)
		emblem.draw_arc(center, 92, 0, TAU, 96, GOLD, 1)
		var outline := PackedVector2Array([
			Vector2(154, 86), Vector2(174, 78), Vector2(190, 85),
			Vector2(230, 85), Vector2(246, 78), Vector2(266, 86),
			Vector2(282, 150), Vector2(278, 164), Vector2(264, 168),
			Vector2(239, 142), Vector2(181, 142), Vector2(156, 168),
			Vector2(142, 164), Vector2(138, 150), Vector2(154, 86)])
		emblem.draw_polyline(outline, INK, 4, true)
		emblem.draw_line(Vector2(159, 109), Vector2(183, 109), INK, 5)
		emblem.draw_line(Vector2(171, 97), Vector2(171, 121), INK, 5)
		for point in [Vector2(249, 98), Vector2(260, 109), Vector2(249, 120), Vector2(238, 109)]:
			emblem.draw_circle(point, 4, INK)
		emblem.draw_circle(Vector2(192, 128), 8, INK, false, 3)
		emblem.draw_circle(Vector2(228, 128), 8, INK, false, 3)
		emblem.draw_line(Vector2(204, 107), Vector2(216, 107), GOLD, 3)
	)
	_label(spread, "Keyboard or controller, your choice.", Rect2(440, 768, 445, 38), 24, INK, true)
	_label(spread, "Fine-tune the feel of your journey.", Rect2(440, 816, 445, 38), 24, MUTED, true)
	_label(spread, "Input", Rect2(1018, 260, 455, 90), 60, INK, true, true)
	_ornament(spread, Vector2(1045, 357), 395)
	_label(spread, "Preferences are saved automatically.", Rect2(1020, 389, 455, 50), 23, MUTED, true)
	_controller_choice(spread, "Input mode", "input_mode", ["Auto", "Keyboard", "Controller"], 530)
	_label(spread, "Controller", Rect2(1030, 585, 130, 40), 21, INK)
	controller_picker = _controller_option(spread, "ControllerDevice", 585)
	controller_picker.item_selected.connect(func(index: int):
		Preferences.set_value("controller_slot", controller_picker.get_item_id(index))
		Preferences.set_value("controller_guid", controller_picker.get_item_metadata(index))
	)
	_controller_choice(spread, "Button labels", "controller_prompts", ["Auto", "Xbox", "PlayStation", "Nintendo"], 640)
	_controller_slider(spread, "Stick deadzone", "stick_deadzone", 0.0, 1.0, 0.01, 695)
	_controller_slider(spread, "Rumble strength", "vibration_strength", 0.0, 1.0, 0.05, 750)
	var rumble := _button(spread, "", Rect2(1030, 801, 240, 42), func(): pass)
	rumble.name = "VibrationEnabled"
	rumble.toggle_mode = true
	rumble.add_theme_color_override("font_pressed_color", INK)
	rumble.set_pressed_no_signal(Preferences.values.vibration_enabled)
	rumble.text = "Rumble ON" if rumble.button_pressed else "Rumble OFF"
	rumble.toggled.connect(func(enabled: bool):
		Preferences.set_value("vibration_enabled", enabled)
		rumble.text = "Rumble ON" if enabled else "Rumble OFF"
	)
	var test := _button(spread, "Test rumble", Rect2(1285, 801, 175, 42), func():
		if _input_devices.active_device < 0:
			_input_devices.show_notice("Connect a controller to test rumble.")
		elif not Preferences.values.vibration_enabled or Preferences.values.vibration_strength <= 0:
			_input_devices.show_notice("Enable rumble and raise its strength to test.")
		else:
			_input_devices.stop_haptics()
			_input_devices.pulse("death", 1.0, true)
	)
	test.add_theme_font_size_override("font_size", 27)
	_button(spread, "Return", Rect2(1040, 854, 405, 48), func(): _show("Journey"))
	_input_devices.controllers_changed.connect(_refresh_controller_settings)
	_input_devices.device_changed.connect(_refresh_controller_status)
	_refresh_controller_settings()
	for tale in ["Vikram", "Nachiketa", "Marvi", "Pabuji"]:
		var parent := page.get_node(NodePath("Controls" + tale))
		var shared := ["Esc  Pause / back", "Arrows / Tab  Navigate menus", "Enter / Space  Select", "Hold Space / Enter  Skip intro"]
		for i in shared.size():
			_label(parent, shared[i], Rect2(455, 790 + i * 24, 420, 26), 21, MUTED)

func _controller_option(parent: Control, title: String, y: float) -> OptionButton:
	var option := OptionButton.new()
	option.name = title
	option.position = Vector2(1200, y)
	option.size = Vector2(255, 42)
	option.fit_to_longest_item = false
	option.clip_text = true
	option.add_theme_font_override("font", pixel)
	option.add_theme_font_size_override("font_size", 21)
	option.add_theme_color_override("font_color", INK)
	option.add_theme_stylebox_override("normal", _style(Color("c5a27a"), GOLD))
	option.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color("853c2c"), 2))
	option.get_popup().add_theme_font_override("font", pixel)
	option.get_popup().add_theme_font_size_override("font_size", 24)
	parent.add_child(option)
	_connect_hover_sound(option)
	return option

func _controller_choice(parent: Control, title: String, key: String, choices: Array, y: float) -> void:
	_label(parent, title, Rect2(1030, y, 140, 42), 21, INK)
	var option := _controller_option(parent, key, y)
	for i in range(choices.size()):
		option.add_item(choices[i])
		if choices[i] == Preferences.values[key]: option.select(i)
	option.item_selected.connect(func(index: int): Preferences.set_value(key, choices[index]))

func _controller_slider(parent: Control, title: String, key: String, minimum: float, maximum: float, increment: float, y: float) -> void:
	_label(parent, title, Rect2(1030, y, 210, 42), 20, INK)
	var amount := _label(parent, "%d%%" % roundi(float(Preferences.values[key]) * 100), Rect2(1405, y, 65, 42), 21, INK)
	var slider := HSlider.new()
	slider.name = key
	slider.position = Vector2(1265, y + 5)
	slider.size = Vector2(115, 32)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = increment
	slider.value = Preferences.values[key]
	slider.add_theme_stylebox_override("slider", _style(Color("29251f"), GOLD))
	slider.add_theme_stylebox_override("grabber_area", _style(GOLD, GOLD))
	slider.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color("853c2c"), 2))
	parent.add_child(slider)
	slider.focus_entered.connect(_sync_menu_highlights)
	var focus_frame := _style(Color(0, 0, 0, 0), Color("853c2c"), 2)
	focus_frame.content_margin_left = 0
	focus_frame.content_margin_right = 0
	slider.add_theme_stylebox_override("focus", focus_frame)
	slider.value_changed.connect(func(value: float):
		Preferences.set_value(key, value)
		amount.text = "%d%%" % roundi(value * 100)
	)

func _refresh_controller_settings() -> void:
	if not is_instance_valid(controller_picker): return
	controller_picker.clear()
	controller_picker.add_item("Any controller", -1)
	controller_picker.set_item_metadata(0, "")
	var selected := 0
	for pad in Input.get_connected_joypads():
		var index := controller_picker.item_count
		controller_picker.add_item("%d · %s" % [pad + 1, Input.get_joy_name(pad)], pad)
		controller_picker.set_item_metadata(index, Input.get_joy_guid(pad))
		if Input.get_joy_guid(pad) == Preferences.values.controller_guid and pad == _input_devices.active_device: selected = index
	if selected == 0 and not String(Preferences.values.controller_guid).is_empty():
		selected = controller_picker.item_count
		controller_picker.add_item("Saved controller · disconnected")
		controller_picker.set_item_metadata(selected, Preferences.values.controller_guid)
	controller_picker.select(selected)
	controller_picker.tooltip_text = controller_picker.get_item_text(selected)
	_refresh_controller_status()

func _refresh_controller_status() -> void:
	if not is_instance_valid(controller_status): return
	controller_status.text = "No controller connected.
Keyboard and mouse are available." if _input_devices.active_device < 0 else "%s
%s prompts · %s" % [Input.get_joy_name(_input_devices.active_device), _input_devices.family(), "Controller active" if _input_devices.controller_active else "Keyboard / mouse active"]

# Resolve at runtime so preloaded scenes do not depend on autoload parse order.
var _input_devices: Node:
	get:
		return (Engine.get_main_loop() as SceneTree).root.get_node("InputDevices")

func _input(event: InputEvent) -> void:
	if section != "Settings" or busy or is_instance_valid(modal) or not _input_devices.accepts(event): return
	if not event is InputEventJoypadButton or not event.pressed: return
	if event.button_index not in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]: return
	get_viewport().set_input_as_handled()
	var categories := ["Audio", "Display", "Comfort", "Input"]
	var direction := -1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
	settings_tab = categories[posmod(categories.find(settings_tab) + direction, categories.size())]
	_show("Settings")

# Resolve at runtime so a newly added autoload does not break loaded scripts.
func _raga_music() -> Node:
	var music := get_tree().root.get_node_or_null("AncientRagaMusic")
	if music == null:
		music = preload("res://scripts/menu/ancient_raga_music.gd").new()
		music.name = "AncientRagaMusic"
		get_tree().root.add_child(music)
	return music
