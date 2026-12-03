extends Control
## Reverse the illustrated opening: riffle forward, close the back cover, fade.
signal finished
enum Phase { RIFFLE, CLOSING, FADE, COMPLETE }
const BOOK := preload("res://scripts/menu/startup_book.gd")
const OPENING := preload("res://scripts/menu/startup_splash.gd")
const RIFFLE_START := 0.12
const RIFFLE_END := 2.28
const CLOSE_END := 3.55
const FADE_START := 3.7
const DURATION := 4.35
const REDUCED_DURATION := 0.65

var menu: Control
var book_rig: Node2D
var fade: ColorRect
var phase := Phase.RIFFLE
var elapsed := 0.0
var reduced_motion := false
var _active := false
var _music_faded := false
var _saved: Array[Dictionary] = []
var _paper: Array[AudioStreamPlayer] = []
var _cues: Dictionary = {}

func start(target_menu: Control) -> void:
	menu = target_menu
	name = "BookDeparture"
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	reduced_motion = bool(get_node("/root/Preferences").values.reduced_motion)
	for item in menu.canvas.get_children():
		if item == self or item == menu.cinematic_book or item.name in ["ColorRect", "NightForestBackdrop"] or not item is CanvasItem:
			continue
		_saved.append({"node": item, "visible": item.visible, "modulate": item.modulate})
	if not reduced_motion:
		if is_instance_valid(menu.cinematic_book):
			book_rig = menu.cinematic_book
			book_rig.reparent(self, false)
		else:
			book_rig = BOOK.new()
			book_rig.menu = menu
			add_child(book_rig)
			menu.cinematic_book = book_rig
		book_rig.modulate = Color.WHITE
		book_rig.show()
	fade = ColorRect.new()
	fade.name = "DepartureFade"
	fade.size = size
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	for i in 4:
		var audio := AudioStreamPlayer.new()
		audio.stream = preload("res://assets/menu/sounds/paper.wav")
		audio.volume_db = -23.0 if i < 3 else -14.0
		audio.pitch_scale = [1.03, 1.13, 0.91, 0.72][i]
		add_child(audio)
		_paper.append(audio)
	_active = true
	_sample(0.0)

func _process(delta: float) -> void:
	if not _active:
		return
	elapsed += delta
	_sample(elapsed)
	if elapsed >= (REDUCED_DURATION if reduced_motion else DURATION):
		_active = false
		phase = Phase.COMPLETE
		for audio in _paper:
			audio.stop()
		# Keep the opaque fade until the incoming scene draws its first frame.
		finished.emit()

func _sample(time: float) -> void:
	if reduced_motion:
		phase = Phase.FADE
		var amount := smoothstep(0.0, REDUCED_DURATION, time)
		for entry in _saved:
			entry.node.modulate = entry.modulate
			entry.node.modulate.a *= 1.0 - amount
		fade.color.a = amount
		_fade_music()
		return
	phase = Phase.RIFFLE if time < RIFFLE_END else Phase.CLOSING if time < FADE_START else Phase.FADE
	for entry in _saved:
		var item: CanvasItem = entry.node
		if item == menu.book or item == menu.page:
			item.hide()
		else:
			item.modulate = entry.modulate
			item.modulate.a *= 1.0 - smoothstep(0.0, 0.35, time)
	var opening_time := OPENING.REVEAL_START - maxf(0.0, time - RIFFLE_START)
	for i in BOOK.PAGE_COUNT:
		var amount := OPENING._page_amount(i, opening_time)
		book_rig.set_sheet(i, amount)
		if (i % 2 == 0 or i == BOOK.PAGE_COUNT - 1) and amount < 1.0 and amount > 0.0 and not _cues.has(i):
			_cues[i] = true
			_paper[(i >> 1) % 3].play()
	book_rig.set_opening(1.0 - clampf((time - RIFFLE_END) / (CLOSE_END - RIFFLE_END), 0.0, 1.0))
	book_rig.set_framing(1.0 - clampf((time - RIFFLE_END + 0.15) / (CLOSE_END - RIFFLE_END + 0.15), 0.0, 1.0))
	if time >= RIFFLE_END and not _cues.has("cover"):
		_cues["cover"] = true
		_paper[3].play()
	fade.color.a = smoothstep(FADE_START, DURATION, time)
	if time >= FADE_START:
		_fade_music()

func _fade_music() -> void:
	if not _music_faded:
		_music_faded = true
		menu._raga_music().stop_bed()

func restore_menu() -> void:
	_active = false
	for entry in _saved:
		entry.node.visible = entry.visible
		entry.node.modulate = entry.modulate
	if is_instance_valid(book_rig):
		book_rig.reparent(menu.canvas, false)
		book_rig.name = "CachedCinematicBook"
		book_rig.hide()
	menu._raga_music().play_bed()
	hide()

func _input(event: InputEvent) -> void:
	if visible and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		get_viewport().set_input_as_handled()
