extends Control
## Ink-on-paper menu using Humble Pixel's opening and page-turn animations.
const INTRO_PATH := "res://scenes/intro/IntroSequence.tscn"
const INK := Color("302735")
const MUTED := Color("655143")
const GOLD := Color("866346")
var canvas: Control
var page: Control
var book: TextureRect
var section := "Journey"
var settings_tab := "Audio"
var tabs: Array[Button] = []
var clock := 0.0
var serif: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
var pixel: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
var busy := true
var paper_sound: AudioStreamPlayer
var frame_cache: Dictionary = {}
const PACK := "res://addons/Super Asset Bundle #2 - Adventure Time v1.5/"
const ANIM := PACK + "Updated Paper Book/Sprites/Inventory Book/"
var transition: Tween
var modal: Control

func _ready() -> void:
	ResourceLoader.load_threaded_request(INTRO_PATH, "PackedScene")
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
	book = _image(canvas, ANIM + "Book Open and Close/Style 2/Open/4.png", Rect2(153.6, -105.8, 1612.8, 1296), Color(0.79, 0.75, 0.7))
	book.name = "AnimatedBook"
	page = Control.new()
	page.name = "BookContent"
	canvas.add_child(page)
	for i in range(3):
		var title: String = ["Journey", "Settings", "Controls"][i]
		var tab := _button(canvas, ["I", "II", "III"][i], Rect2(1538, 413 + i * 92, 100, 66), func(): _show(title))
		tab.add_theme_font_override("font", pixel)
		tab.tooltip_text = title
		var paper := _image(tab, PACK + "Paper Pack/Sprites/Content/Bookmarks/1.png", Rect2(-10, -1, 120, 65), Color(0.79, 0.75, 0.7))
		paper.show_behind_parent = true
		tabs.append(tab)
	_label(canvas, "↑ ↓  Choose     Enter  Select     Esc  Back", Rect2(480, 1016, 960, 36), 24, Color("b8a080"), true)
	paper_sound = AudioStreamPlayer.new()
	paper_sound.stream = preload("res://assets/menu/sounds/paper.wav")
	add_child(paper_sound)
	_render("Journey")
	page.hide()
	for tab in tabs: tab.hide()
	await _book_animation("Book Open and Close/Style 2/Open", 4)
	page.show()
	for tab in tabs: tab.show()
	busy = false
	_focus_page()

func _fit() -> void:
	if canvas == null:
		return
	var factor := minf(size.x / 1920.0, size.y / 1080.0)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (size - Vector2(1920, 1080) * factor) * 0.5

func _build_backdrop() -> void:
	var base := ColorRect.new()
	base.size = Vector2(1920, 1080)
	base.color = Color("0e1423")
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(base)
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

func _process(delta: float) -> void:
	if not Preferences.values.reduced_motion:
		clock += delta

func _show(which: String) -> void:
	if busy or is_instance_valid(modal): return
	busy = true
	page.hide()
	paper_sound.play()
	await _book_animation("Book Page Flip/Style 1/Flip Right" if which == "Journey" else "Book Page Flip/Style 1/Flip Left", 9)
	_render(which)
	page.show()
	page.modulate.a = 0.0 if not Preferences.values.reduced_motion else 1.0
	if is_instance_valid(transition): transition.kill()
	transition = create_tween()
	transition.tween_property(page, "modulate:a", 1.0, 0.15)
	busy = false
	_focus_page()

func _left_page() -> void:
	_label(page, "Chapter I", Rect2(437, 260, 450, 90), 60, INK, true, true)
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
	_label(page, "A king bound by a promise.\nA spirit with a story to tell.", Rect2(440, 763, 445, 80), 28, INK, true)
	_label(page, "The ancient banyan awaits.", Rect2(440, 853, 445, 38), 24, MUTED, true)
	_label(page, "—  I  —", Rect2(440, 891, 445, 30), 23, MUTED, true)

func _heading(title: String, subtitle: String) -> void:
	_label(page, title, Rect2(1018, 260, 455, 90), 60, INK, true, true)
	_ornament(page, Vector2(1045, 357), 395)
	_label(page, subtitle, Rect2(1020, 389, 455, 50), 23, MUTED, true)

func _journey() -> void:
	_heading("Main menu", "Where shall the story take you?")
	_button(page, "Begin the tale", Rect2(1040, 484, 405, 78), _begin, true)
	_button(page, "Settings", Rect2(1040, 584, 405, 78), func(): _show("Settings"))
	_button(page, "Controls", Rect2(1040, 684, 405, 78), func(): _show("Controls"))
	_button(page, "Close the book", Rect2(1040, 784, 405, 78), _quit_animated)
	_label(page, "—  II  —", Rect2(1020, 891, 450, 30), 23, MUTED, true)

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
	_heading("Controls", "Find your way through the chronicle.")
	_label(page, "Menus", Rect2(1030, 463, 410, 48), 36, INK, true, true)
	_label(page, "Arrow keys / Tab    Navigate\nEnter / Space        Select\nEsc                  Back", Rect2(1035, 520, 420, 115), 24, INK)
	_ornament(page, Vector2(1050, 664), 380)
	_label(page, "Story introductions", Rect2(1030, 691, 410, 48), 34, INK, true, true)
	_label(page, "Hold Space / Enter to skip.\nClick menu entries to select them.", Rect2(1035, 751, 420, 70), 23, MUTED, true)
	_button(page, "Return", Rect2(1040, 844, 405, 55), func(): _show("Journey"))

func _begin() -> void:
	if busy: return
	busy = true
	page.hide()
	for tab in tabs: tab.hide()
	paper_sound.play()
	await _book_animation("Book Open and Close/Style 2/Close", 4)
	var fade := ColorRect.new()
	fade.size = Vector2(1920, 1080)
	fade.color = Color(0, 0, 0, 0)
	canvas.add_child(fade)
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, 0.35)
	await tween.finished
	while ResourceLoader.load_threaded_get_status(INTRO_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var intro := ResourceLoader.load_threaded_get(INTRO_PATH) as PackedScene
	if intro == null:
		push_error("Could not load the opening cinematic.")
		fade.queue_free()
		page.show()
		for tab in tabs: tab.show()
		busy = false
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
	await _book_animation("Book Open and Close/Style 2/Close", 4)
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
	var panel := Panel.new()
	panel.position = Vector2(630, 380)
	panel.size = Vector2(660, 300)
	panel.add_theme_stylebox_override("panel", _style(Color("b99a74"), GOLD))
	modal.add_child(panel)
	_label(modal, "Close the chronicle?", Rect2(660, 419, 600, 60), 38, INK, true, true)
	var stay := _button(modal, "Keep reading", Rect2(680, 545, 260, 65), _close_modal, true)
	var leave := _button(modal, "Quit game", Rect2(980, 545, 260, 65), _quit_animated)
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
		tabs[0].grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not busy:
		if is_instance_valid(modal):
			_close_modal()
		elif section != "Journey":
			_show("Journey")
		else:
			_confirm_quit()
		get_viewport().set_input_as_handled()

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
	button.focus_entered.connect(marker.show)
	button.focus_exited.connect(func():
		if not button.is_hovered(): marker.hide()
	)
	button.mouse_entered.connect(func():
		if not busy: marker.show()
	)
	button.mouse_exited.connect(func():
		if not button.has_focus(): marker.hide()
	)
	button.pressed.connect(func():
		if not busy: action.call()
	)
	return button

func _image(parent: Node, path: String, bounds: Rect2, tint: Color) -> TextureRect:
	var image := TextureRect.new()
	image.texture = load(path)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.position = bounds.position
	image.size = bounds.size
	image.modulate = tint
	# These story layers are ink silhouettes on white, rather than RGBA cutouts.
	if path.get_file() in ["s03_far.png", "s03_mid.png", "s04_tree.png", "s04_vikram.png"]:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/menu_ink.gdshader")
		material.set_shader_parameter("tint", Color("755c48") if path.get_file() != "s04_vikram.png" else INK)
		material.set_shader_parameter("edge_fade", 0.09)
		image.material = material
		image.modulate = Color(1, 1, 1, tint.a)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

func _render(which: String) -> void:
	section = which
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	_left_page()
	match which:
		"Journey": _journey()
		"Settings": _settings()
		"Controls": _controls()

func _focus_page() -> void:
	var first := page.find_children("*", "Button", true, false)
	# Rebuilding a settings page must preserve its active tab's focus.
	# Focusing the first button always selected Audio after every page turn.
	if section == "Settings":
		for button in first:
			if button.text == settings_tab:
				button.grab_focus.call_deferred()
				return
	if not first.is_empty():
		first[0].grab_focus.call_deferred()

func _book_animation(path: String, count: int) -> void:
	if not frame_cache.has(path):
		var frames: Array[Texture2D] = []
		for i in range(1, count + 1):
			frames.append(load(ANIM + path + "/" + str(i) + ".png"))
		frame_cache[path] = frames
	if Preferences.values.reduced_motion:
		book.texture = frame_cache[path][-1]
		return
	for frame in frame_cache[path]:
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
