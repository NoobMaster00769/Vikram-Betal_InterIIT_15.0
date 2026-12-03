extends RefCounted

const ICON_BUTTON = preload("res://scripts/level/page_icon_button.gd")
const TOME = preload("res://assets/castle/tutorial_tome.png")
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const FLIGHT_CHIME = preload("res://assets/menu/sounds/tutorial_chime.wav")

static func make_row(layer: CanvasLayer, row_name: String) -> HBoxContainer:
	var slots := HBoxContainer.new()
	slots.name = row_name
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots.add_theme_constant_override("separation", 16)
	layer.add_child(slots)
	slots.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	slots.offset_left = -208
	slots.offset_right = -48
	slots.offset_top = 26
	slots.offset_bottom = 106
	return slots

static func make_tome_button(caption: String, open_book: Callable) -> Button:
	var button := ICON_BUTTON.new()
	button.name = "OpenStealthTutorial"
	button.icon_art = TOME
	button.icon_scale = 0.66
	button.icon_caption = caption
	button.icon_accessibility = "Open " + caption
	button.set_meta("shortcut_action", "tutorial_book")
	button.shortcut = Shortcut.new()
	button.shortcut.events = InputMap.action_get_events("tutorial_book")
	button.shortcut_in_tooltip = false
	button.pressed.connect(func() -> void:
		for game: Node in button.get_tree().get_nodes_in_group("pausable_minigame"):
			if game is CanvasItem and game.is_visible_in_tree():
				return
		open_book.call()
	)
	add_key_hint(button, "Press Alt\nto open", "TutorialShortcutHint")
	return button

static func add_slot(row: HBoxContainer, button: Button) -> void:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(72, 80)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(slot)
	button.size = slot.custom_minimum_size
	button.pivot_offset = button.size * 0.5
	button.hide()
	slot.add_child(button)

static func add_key_hint(button: Button, key: String, hint_name: String) -> void:
	var hint := Label.new()
	hint.name = hint_name
	hint.text = key
	hint.position = Vector2(0, 77)
	hint.size.x = 72
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_override("font", FONT)
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color("f2dfb8"))
	hint.add_theme_color_override("font_outline_color", Color("17131b"))
	hint.add_theme_constant_override("outline_size", 4)
	button.add_child(hint)

static func fly_tome(host: Node, layer: CanvasLayer, button: Button, landed: Callable, finished_flight: Callable) -> void:
	var chime := AudioStreamPlayer.new()
	chime.name = "TutorialFlightChime"
	chime.stream = FLIGHT_CHIME
	chime.volume_db = -21
	host.add_child(chime)
	chime.finished.connect(chime.queue_free)
	chime.play()
	var proxy := Sprite2D.new()
	proxy.name = "FlyingTutorialBook"
	proxy.texture = TOME
	proxy.position = host.get_viewport().get_visible_rect().size * 0.5
	proxy.scale = Vector2.ONE * 4.8
	layer.add_child(proxy)
	fly_to_slot(host, proxy, button, button.icon_scale, landed, finished_flight)

static func fly_to_slot(host: Node, proxy: Sprite2D, button: Button, icon_scale: float, landed: Callable, finished_flight: Callable) -> void:
	proxy.z_index = 1
	proxy.add_to_group("failure_capture_exclusion")
	var start := proxy.position
	var flight := host.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	flight.tween_method(func(progress: float):
		var destination := button.get_global_transform() * (button.size * 0.5)
		proxy.position = start.lerp(destination, progress)
	, 0.0, 1.0, 0.65)
	flight.tween_property(proxy, "scale", Vector2.ONE * icon_scale, 0.65)
	flight.chain().tween_callback(func():
		proxy.queue_free()
		landed.call()
		button.scale = Vector2.ONE * 1.2
		button.modulate = Color(1.35, 1.24, 1.08)
	)
	flight.chain().tween_property(button, "scale", Vector2.ONE, 0.2)
	flight.parallel().tween_property(button, "modulate", Color.WHITE, 0.2)
	flight.chain().tween_callback(finished_flight)
