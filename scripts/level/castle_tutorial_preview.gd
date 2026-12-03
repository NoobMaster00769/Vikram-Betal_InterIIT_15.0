extends Control

const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const LEVER_ART = preload("res://assets/desert_ending/desert_lever_pull.png")
const BARREL_ART = preload("res://assets/TileSets/Hell Tileset/dec_props.png")
const FLOOR := 218.0
var marvi: AnimatedSprite2D
var guard: AnimatedSprite2D
var pagri_frames: SpriteFrames
var helmet_frames: SpriteFrames
var page := 0
var elapsed := 0.0
var reduced_motion := false
var caption: Label
var controls: Label
var action_prompt: Control
var cover: Node2D

func configure(hero_art: AnimatedSprite2D, pagri_art: AnimatedSprite2D, helmet_art: AnimatedSprite2D) -> void:
	pagri_frames = pagri_art.sprite_frames
	helmet_frames = helmet_art.sprite_frames
	marvi = _actor(hero_art)
	guard = _actor(pagri_art)
	cover = Node2D.new()
	add_child(cover)
	cover.draw.connect(_draw_cover)
	caption = Label.new()
	caption.position = Vector2(0, 239)
	caption.size = Vector2(size.x, 46)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font", FONT)
	caption.add_theme_font_size_override("font_size", 23)
	caption.add_theme_color_override("font_color", Color("f5deb1"))
	add_child(caption)
	controls = caption.duplicate()
	controls.position = Vector2(12, 10)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(controls)
	action_prompt = preload("res://scripts/level/book_interaction_prompt.gd").new()
	add_child(action_prompt)

func _actor(source: AnimatedSprite2D) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = source.sprite_frames
	actor.centered = source.centered
	actor.offset = source.offset
	actor.scale = Vector2.ONE * 2.35
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(actor)
	return actor

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_lesson(index: int, reduced: bool) -> void:
	page = index
	reduced_motion = reduced
	elapsed = 0.0
	guard.sprite_frames = helmet_frames if page in [1, 3] else pagri_frames
	cover.visible = page == 2
	cover.queue_redraw()
	marvi.stop()
	guard.stop()
	_pose()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or reduced_motion:
		return
	elapsed = fposmod(elapsed + delta, 5.0)
	_pose()

func _pose() -> void:
	var time := 3.0 if reduced_motion else elapsed
	var approach := smoothstep(0.15, 1.8, time)
	var hidden := page == 2 and time >= 1.65
	marvi.modulate = Color(0.58, 0.70, 0.75, 0.48) if hidden else Color.WHITE
	guard.position = Vector2(266 if page != 2 else 106, FLOOR)
	guard.flip_h = true
	marvi.position = Vector2(lerpf(58, 218, approach), FLOOR)
	var hero_clip := &"run" if time < 1.8 else &"idle"
	var guard_clip := &"idle"
	controls.text = ""
	var action := ""
	var prompt_position := Vector2(120, 30)
	match page:
		0:
			if time >= 1.8 and time < 2.4:
				hero_clip = &"back_attack"
			if time >= 2.1:
				guard_clip = &"rest"
			caption.text = "Sneak behind" if time < 1.8 else "Guard taken down"
			controls.text = "Shift · Sneak" if time < 1.8 else ""
			if reduced_motion or (time >= 1.15 and time < 1.8):
				action = "Quiet takedown"
		1:
			if time >= 2.6:
				marvi.position.x = lerpf(218, 52, smoothstep(2.6, 4.3, time))
				hero_clip = &"run" if time < 4.3 else &"idle"
			caption.text = "No takedown prompt" if time < 2.6 else "Go around"
			controls.text = "A / D · Move"
		2:
			marvi.position.x = lerpf(368, 315, approach)
			if hidden:
				hero_clip = &"idle"
			caption.text = "Out of sight" if hidden else "Move toward cover"
			controls.text = "A / D · Move   Space · Jump" if not hidden else ""
			if time >= 1.05:
				action = "Leave cover" if hidden else "Hide behind bundles"
				prompt_position = Vector2(145, 72)
		3:
			marvi.position.x = lerpf(52, 108, approach)
			guard.position.x = lerpf(358, 266, approach)
			guard.flip_h = false
			hero_clip = &"run" if time < 1.8 else (&"push_start" if time >= 2.55 and time < 3.05 else &"idle")
			guard_clip = &"walk" if time < 1.8 else (&"rest" if time >= 3.4 else &"idle")
			caption.text = "Wait for the guard" if time < 1.8 else ("Hold until the badge fills" if time < 2.55 else ("Barrel falling" if time < 3.4 else "Guard taken down"))
			if reduced_motion or (time >= 1.8 and time <= 2.55):
				action = "Hold to release barrel"
				prompt_position = Vector2(20, 76)
	action_prompt.set_hold_progress(clampf((time - 1.8) / 0.75, 0.0, 1.0) if page == 3 else 0.0)
	action_prompt.position = prompt_position
	if not action.is_empty():
		action_prompt.set_caption(action)
	action_prompt.set_available(not action.is_empty())
	marvi.flip_h = page == 2 or (page == 1 and time >= 2.6)
	marvi.play(hero_clip, 0.65 if hero_clip == &"run" else 1.0)
	guard.play(guard_clip)
	if reduced_motion:
		marvi.pause()
		guard.set_frame_and_progress(guard.sprite_frames.get_frame_count(guard_clip) - 1, 0)
		guard.pause()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("242131"))
	draw_rect(Rect2(0, FLOOR, size.x, size.y - FLOOR), Color("362b38"))
	draw_line(Vector2(0, FLOOR), Vector2(size.x, FLOOR), Color("756056"), 2)
	for row in range(3):
		for column in range(6):
			var at := Vector2(column * 80 - (row % 2) * 40, 38 + row * 54)
			draw_rect(Rect2(at, Vector2(78, 52)), Color("332d3d"), false, 1)
	if guard == null:
		return
	if page == 3:
		_draw_barrel_trap()
	elif guard.animation != &"rest":
		var eye := guard.position + Vector2(13, -91)
		var reach := minf(235, size.x - eye.x)
		draw_colored_polygon(PackedVector2Array([eye, eye + Vector2(reach, -35), eye + Vector2(reach, 72)]), Color(0.94, 0.67, 0.29, 0.22))
	if page == 2 and elapsed > 0.7 and elapsed < 1.65:
		var noticed := elapsed < 1.2
		draw_string(FONT, guard.position + Vector2(-9, -132), "!" if noticed else "!!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("f1d363") if noticed else Color("ef9845"))

func _draw_barrel_trap() -> void:
	var time := 3.0 if reduced_motion else elapsed
	var lever_frame := clampi(roundi((time - 2.55) / 0.27 * 14.0), 0, 14)
	var lever_cell := Vector2(lever_frame % 5, floori(lever_frame / 5.0))
	draw_texture_rect_region(LEVER_ART, Rect2(98, 148, 84, 70), Rect2(lever_cell * Vector2(76, 64), Vector2(76, 64)))
	if time < 2.83:
		draw_line(Vector2(266, 12), Vector2(266, 46), Color("b49a73"), 3)
	if time < 3.4:
		var fall := clampf((time - 2.83) / 0.57, 0.0, 1.0)
		draw_texture_rect_region(BARREL_ART, Rect2(232, lerpf(42, FLOOR - 68, fall * fall), 68, 68), Rect2(512, 192, 32, 32))
	else:
		var scatter := clampf((time - 3.4) * 3.5, 0.0, 1.0)
		for offset in [-28, -17, 12, 27]:
			draw_rect(Rect2(266 + offset * scatter, FLOOR - 6 - sin(scatter * PI) * 18, 10, 5), Color("a67d55"))


func _draw_cover() -> void:
	cover.draw_rect(Rect2(278, 174, 73, 44), Color("6b5246"))
	cover.draw_rect(Rect2(292, 156, 49, 21), Color("8b6e52"))
	for x in [293, 330]:
		cover.draw_line(Vector2(x, 175), Vector2(x, FLOOR), Color("b08b5e"), 3)
