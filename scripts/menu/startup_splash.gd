extends Control
## One timeline over the real menu: no scene switch, duplicate music, or second opening.
signal finished
enum Phase { TITLE, EXPERIENCE, CLOSED_BOOK, OPENING, PAGES, REVEAL, COMPLETE }
const BOOK := preload("res://scripts/menu/startup_book.gd")
const SERIF := preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const TEXT := preload("res://assets/fonts/Lora.ttf")
const GOLD := Color("d9bd83")
const DURATION := 12.1
const REDUCED_DURATION := 6.6
const BOOK_START := 5.7
const OPEN_START := 7.3
const REVEAL_START := 11.35
const PAGE_START := 9.2
const PAGE_CADENCE := 0.095

var phase := Phase.TITLE
var elapsed := 0.0
var reduced_motion := false
var menu: Control
var book_rig: Node2D
var dimmer: ColorRect
var title_card: Control
var experience_card: Control
var ornament: Control
var _saved: Array[Dictionary] = []
var _paper: Array[AudioStreamPlayer] = []
var _cues: Dictionary = {}
var _held: Dictionary = {}
var _skip_elapsed := -1.0
var _skip_from: Dictionary
var _reveal_started := false
var _release_time := 0.0
var _active := false
var _menu_alpha := 0.0

func start(target_menu: Control) -> void:
	menu = target_menu
	name = "StartupSplash"
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	reduced_motion = bool(get_node("/root/Preferences").values.reduced_motion)
	for item in menu.canvas.get_children():
		if item == self or item.name in ["ColorRect", "NightForestBackdrop"] or not item is CanvasItem:
			continue
		_saved.append({"node": item, "visible": item.visible or item == menu.page, "modulate": item.modulate})
		item.hide()
	_build()
	Input.joy_connection_changed.connect(_on_pad_connection_changed)
	_active = true
	_sample(0.0)

func _build() -> void:
	dimmer = ColorRect.new()
	dimmer.name = "CinematicShade"
	dimmer.size = size
	dimmer.color = Color("080b13")
	dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dimmer)
	ornament = Control.new()
	ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ornament)
	ornament.draw.connect(_draw_ornament)
	title_card = Control.new()
	title_card.name = "CinematicTitle"
	title_card.size = size
	title_card.pivot_offset = size * 0.5
	title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_card)
	_label(title_card, "A N   A N C I E N T   T A L E   A W A K E N S", Rect2(460, 282, 1000, 42), 20, Color("a99576"))
	var title := _label(title_card, "Kathā Reborn", Rect2(310, 334, 1300, 204), 146, GOLD, SERIF)
	title.add_theme_color_override("font_shadow_color", Color(0.7, 0.43, 0.2, 0.18))
	title.add_theme_constant_override("shadow_outline_size", 10)
	title.add_theme_constant_override("shadow_offset_y", 2)
	_label(title_card, "T A L E S   B E Y O N D   T H E   N I G H T", Rect2(460, 555, 1000, 42), 22, Color("c0ac8c"))
	experience_card = Control.new()
	experience_card.name = "ExperienceRecommendation"
	experience_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(experience_card)
	_icon("res://assets/menu/splash/headphones.svg", Vector2(820, 716))
	_icon("res://assets/menu/splash/controller.svg", Vector2(1004, 716))
	_label(experience_card, "+", Rect2(935, 748, 50, 45), 26, Color("8a785b"))
	_label(experience_card, "For the best experience, use headphones and a controller.", Rect2(330, 843, 1260, 48), 27, Color("dacbb0"))
	_label(experience_card, "Keyboard and mouse are also supported.", Rect2(460, 902, 1000, 36), 19, Color("a89c87"))
	book_rig = BOOK.new()
	book_rig.name = "CinematicBook"
	book_rig.menu = menu
	add_child(book_rig)
	# The recommendation remains above the emerging book during the dissolve.
	move_child(experience_card, -1)
	for i in 4:
		var audio := AudioStreamPlayer.new()
		audio.stream = preload("res://assets/menu/sounds/paper.wav")
		audio.volume_db = -14.0 if i == 0 else -19.0
		audio.pitch_scale = [0.72, 1.03, 1.13, 0.91][i]
		add_child(audio)
		_paper.append(audio)

func _label(parent: Node, text: String, bounds: Rect2, font_size: int, color: Color, font: Font = TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = bounds.position
	label.size = bounds.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _icon(path: String, at: Vector2) -> void:
	var icon := TextureRect.new()
	icon.texture = load(path)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.position = at
	icon.size = Vector2(96, 96)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	experience_card.add_child(icon)

func _draw_ornament() -> void:
	var gold := Color(0.7, 0.57, 0.36, 0.45)
	for y in [245.0, 638.0]:
		ornament.draw_line(Vector2(714, y), Vector2(925, y), gold, 1.0, true)
		ornament.draw_line(Vector2(995, y), Vector2(1206, y), gold, 1.0, true)
		ornament.draw_colored_polygon(PackedVector2Array([Vector2(960, y - 5), Vector2(967, y), Vector2(960, y + 5), Vector2(953, y)]), gold)
	ornament.draw_arc(Vector2(960, 192), 19, 0.4, 5.3, 48, gold, 1.5, true)
	ornament.draw_circle(Vector2(987, 178), 2, GOLD, true, -1.0, true)
	if reduced_motion:
		return
	for i in 24:
		var seed_value := float(i) * 47.31
		var x := 220.0 + fposmod(seed_value * 29.4, 1480.0)
		var y := 140.0 + fposmod(seed_value * 13.7 - elapsed * (3.0 + i % 4), 720.0)
		var alpha := 0.08 + 0.12 * (0.5 + 0.5 * sin(seed_value + elapsed * 0.6))
		ornament.draw_circle(Vector2(x, y), 1.0 + float(i % 2), Color(0.85, 0.7, 0.43, alpha), true, -1.0, true)

func _process(delta: float) -> void:
	if not _active:
		return
	elapsed += delta
	if _skip_elapsed >= 0.0:
		_skip_elapsed += delta
		_sample_skip()
	else:
		_sample(elapsed)
	if not reduced_motion:
		ornament.queue_redraw()
	if _menu_alpha >= 1.0:
		_release_time = _release_time + delta if _held.is_empty() else 0.0
		if _release_time >= 0.12:
			_finish()

func _envelope(time: float, begins: float, fade_in: float, ends: float, fade_out: float) -> float:
	return smoothstep(begins, begins + fade_in, time) * (1.0 - smoothstep(ends, ends + fade_out, time))

func _sample(time: float) -> void:
	if reduced_motion:
		_sample_reduced(time)
		return
	phase = Phase.TITLE if time < 2.1 else Phase.EXPERIENCE if time < BOOK_START else Phase.CLOSED_BOOK if time < OPEN_START else Phase.OPENING if time < PAGE_START else Phase.PAGES if time < REVEAL_START else Phase.REVEAL
	title_card.modulate.a = _envelope(time, 0.45, 1.0, 3.65, 0.85)
	title_card.scale = Vector2.ONE * lerpf(0.975, 1.015, clampf(time / 4.5, 0.0, 1.0))
	experience_card.modulate.a = _envelope(time, 2.1, 0.7, 5.1, 0.7)
	ornament.modulate.a = _envelope(time, 0.6, 0.9, 3.7, 0.8)
	book_rig.modulate.a = smoothstep(BOOK_START, BOOK_START + 0.8, time)
	book_rig.visible = not _reveal_started and time >= BOOK_START
	book_rig.set_opening(clampf((time - OPEN_START) / 1.8, 0.0, 1.0))
	book_rig.set_framing(clampf((time - OPEN_START - 0.2) / 3.65, 0.0, 1.0))
	for i in BOOK.PAGE_COUNT:
		book_rig.set_sheet(i, _page_amount(i, time))
	dimmer.modulate.a = lerpf(1.0, 0.72, smoothstep(0.0, 1.4, time)) * (1.0 - smoothstep(8.6, DURATION, time))
	_cue(0, time >= OPEN_START)
	for i in BOOK.PAGE_COUNT:
		# A close, quiet flutter every other leaf keeps the riffle articulate.
		if i % 2 == 0 or i == BOOK.PAGE_COUNT - 1:
			_cue(i + 1, time >= PAGE_START + i * PAGE_CADENCE)
	if time >= REVEAL_START:
		_present_menu(smoothstep(REVEAL_START, DURATION, time))

func _sample_reduced(time: float) -> void:
	phase = Phase.TITLE if time < 1.8 else Phase.EXPERIENCE if time < 5.9 else Phase.REVEAL
	title_card.modulate.a = _envelope(time, 0.15, 0.55, 4.9, 0.45)
	title_card.scale = Vector2.ONE
	experience_card.modulate.a = _envelope(time, 1.8, 0.5, 5.35, 0.45)
	ornament.modulate.a = title_card.modulate.a
	book_rig.hide()
	book_rig.set_opening(1.0)
	book_rig.set_framing(1.0)
	dimmer.modulate.a = 1.0 - smoothstep(5.9, REDUCED_DURATION, time)
	if time >= 5.9:
		_present_menu(smoothstep(5.9, REDUCED_DURATION, time), true)

func _cue(index: int, due: bool) -> void:
	if due and not _cues.has(index):
		_cues[index] = true
		var audio := _paper[0 if index == 0 else 1 + (index >> 1) % 3]
		audio.volume_db = -14.0 if index == 0 else -23.0
		audio.play()

static func _page_amount(index: int, time: float) -> float:
	var duration := 0.36 + float(index % 3) * 0.025
	if index == 0:
		duration = 0.5
	elif index == BOOK.PAGE_COUNT - 1:
		duration = 0.72
	return clampf((time - PAGE_START - index * PAGE_CADENCE) / duration, 0.0, 1.0)

func request_skip() -> void:
	if not _active or _skip_elapsed >= 0.0 or _reveal_started:
		return
	_skip_from = {"time": elapsed, "title": title_card.modulate.a, "experience": experience_card.modulate.a,
		"ornament": ornament.modulate.a, "book": book_rig.modulate.a if book_rig.visible else 0.0, "dimmer": dimmer.modulate.a}
	_skip_elapsed = 0.0
	for audio in _paper:
		audio.stop()

func _sample_skip() -> void:
	var duration := 0.35 if reduced_motion else 0.7
	var blend := smoothstep(0.0, duration, _skip_elapsed)
	title_card.modulate.a = _skip_from.title * (1.0 - blend)
	experience_card.modulate.a = _skip_from.experience * (1.0 - blend)
	ornament.modulate.a = _skip_from.ornament * (1.0 - blend)
	dimmer.modulate.a = _skip_from.dimmer * (1.0 - blend)
	if not reduced_motion:
		book_rig.visible = not _reveal_started
		book_rig.modulate.a = lerpf(_skip_from.book, 1.0, blend)
		var time: float = _skip_from.time
		book_rig.set_opening(lerpf(clampf((time - OPEN_START) / 1.8, 0.0, 1.0), 1.0, blend))
		book_rig.set_framing(lerpf(clampf((time - OPEN_START - 0.2) / 3.65, 0.0, 1.0), 1.0, blend))
		for i in BOOK.PAGE_COUNT:
			var initial := _page_amount(i, time)
			book_rig.set_sheet(i, lerpf(initial, 1.0, blend) if initial > 0.0 else 0.0)
	if _skip_elapsed >= duration:
		for i in BOOK.PAGE_COUNT:
			book_rig.set_sheet(i, 1.0)
		_present_menu(smoothstep(duration, duration + 0.35, _skip_elapsed), reduced_motion)

func _present_menu(amount: float, fade_book: bool = false) -> void:
	phase = Phase.REVEAL
	_reveal_started = true
	_menu_alpha = amount
	book_rig.hide()
	for entry in _saved:
		var item: CanvasItem = entry.node
		item.visible = entry.visible
		item.modulate = entry.modulate
		# The final leaf already carries this exact Journey page. Its live copy
		# appears at full ink while only the surrounding header/frame fades in.
		item.modulate.a *= amount if (item != menu.book and item != menu.page) or fade_book else 1.0

func _input(event: InputEvent) -> void:
	if not _active:
		return
	var token := _skip_token(event)
	if not token.is_empty():
		if event.is_pressed():
			_held[token] = true
			if not event.is_echo() and elapsed >= 0.3:
				request_skip()
		else:
			_held.erase(token)
	# Startup owns input until the triggering button is released and focus settles.
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()

func _skip_token(event: InputEvent) -> String:
	if event is InputEventKey:
		var key: int = event.keycode if event.keycode != 0 else event.physical_keycode
		return "key:%d" % key if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE] else ""
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		return "mouse"
	if event is InputEventJoypadButton:
		var token := "pad:%d:%d" % [event.device, event.button_index]
		if not event.pressed and _held.has(token):
			return token
		if not get_node("/root/InputDevices").accepts(event):
			return ""
		return token if event.button_index in [JOY_BUTTON_A, JOY_BUTTON_START, JOY_BUTTON_B] else ""
	return ""

func _on_pad_connection_changed(device: int, connected: bool) -> void:
	if not connected:
		for token: String in _held.keys():
			if token.begins_with("pad:%d:" % device):
				_held.erase(token)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held.clear()

func _finish() -> void:
	_active = false
	phase = Phase.COMPLETE
	for entry in _saved:
		entry.node.visible = entry.visible
		entry.node.modulate = entry.modulate
	for audio in _paper:
		audio.stop()
	# Retain the printed book for Begin the Tale, so clicking does not reload
	# or reprint all the illustrations before the closing riffle can start.
	book_rig.reparent(menu.canvas, false)
	book_rig.name = "CachedCinematicBook"
	book_rig.hide()
	menu.cinematic_book = book_rig
	hide()
	finished.emit()
	queue_free()

func _exit_tree() -> void:
	# Removing the scene mid-intro must not leave an awaiting callback or audio.
	_active = false
