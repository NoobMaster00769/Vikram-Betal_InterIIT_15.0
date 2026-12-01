extends Control
## Loops use the live level's sprite sheets without instantiating fighters or advancing the world.
const ART = preload("res://scripts/level/desert_animation_frames.gd")
const FONT = preload("res://assets/menu/fonts/PixelifySans.ttf")
const MOUNTED_Y := 174.0
const FLOOR := 211.0
var rider: AnimatedSprite2D
var foot: AnimatedSprite2D
var horse: AnimatedSprite2D
var opponent: AnimatedSprite2D
var fleeing_bandit: AnimatedSprite2D
var caption: Label
var controls: Label
var action_prompt: Control
var page := 0
var elapsed := 0.0
var reduced_motion := false
var parked_frames: SpriteFrames
var standing_damage: int
var charge_damage: int

func configure(player: CharacterBody2D) -> void:
	standing_damage = player.SPEAR_STANDING_DAMAGE
	charge_damage = player.SPEAR_GALLOP_DAMAGE
	rider = _sprite(player.mounted_frames)
	parked_frames = ART.strip("res://assets/pabuji/updated/horse", [["idle", "Idle", 6, true]])
	horse = _sprite(parked_frames)
	foot = _sprite(player.foot_frames)
	opponent = _sprite(ART.foot_bandit())
	opponent.flip_h = true
	fleeing_bandit = _sprite(ART.mounted("res://assets/Pabuji-Mounted-Animations/Bandits/Short-Hair/Deep-Brown"))
	caption = Label.new()
	caption.position = Vector2(8, 246)
	caption.size = Vector2(size.x - 16, 38)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font", FONT)
	caption.add_theme_font_size_override("font_size", 23)
	caption.add_theme_color_override("font_color", Color("f6d89d"))
	add_child(caption)
	controls = Label.new()
	controls.position = Vector2(12, 10)
	controls.size = Vector2(307, 29)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	controls.add_theme_font_override("font", FONT)
	controls.add_theme_font_size_override("font_size", 19)
	controls.add_theme_color_override("font_color", Color("fff1bf"))
	controls.add_theme_color_override("font_outline_color", Color("332635"))
	controls.add_theme_constant_override("outline_size", 5)
	add_child(controls)
	action_prompt = preload("res://scripts/level/book_interaction_prompt.gd").new()
	add_child(action_prompt)

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _sprite(frames: SpriteFrames) -> AnimatedSprite2D:
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = frames
	actor.scale = Vector2.ONE * 1.6
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(actor)
	return actor

func show_lesson(index: int, reduced: bool) -> void:
	page = index
	reduced_motion = reduced
	elapsed = (5.0 if page == 1 else 3.5) if reduced else 0.0
	_pose()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or reduced_motion:
		return
	elapsed = fposmod(elapsed + delta, 6.0 if page in [0, 1] else 4.0)
	_pose()

func _pose() -> void:
	horse.visible = page == 0 and elapsed >= 0.6
	foot.visible = horse.visible
	opponent.visible = page == 1
	fleeing_bandit.visible = page == 0
	controls.text = ""
	var action := ""
	var prompt_position := Vector2(12, 105)
	match page:
		0:
			var progress := minf(elapsed / 3.25, 1.0)
			rider.position = Vector2(55 + 299 * progress, 84)
			_set_clip(rider, &"run" if progress < 1.0 else &"idle", elapsed)
			horse.show()
			horse.position = Vector2(66, 174)
			var remounting := elapsed >= 4.85
			var horse_frames := rider.sprite_frames if elapsed < 0.6 or remounting else parked_frames
			if horse.sprite_frames != horse_frames:
				horse.sprite_frames = horse_frames
			if remounting:
				_set_clip(horse, &"mount" if elapsed < 5.45 else &"idle", elapsed - 4.85)
			else:
				_set_clip(horse, &"dismount" if elapsed < 0.6 else &"idle", elapsed)
			var retreat := clampf((elapsed - 3.5) / 1.35, 0.0, 1.0)
			foot.position = Vector2(lerpf(93 + clampf(elapsed - 0.6, 0.0, 2.9) * 37, 93, retreat), 183)
			foot.flip_h = elapsed >= 3.5
			foot.visible = elapsed >= 0.6 and not remounting
			_set_clip(foot, &"run", elapsed)
			var fleeing := maxf(elapsed - 2.7, 0.0)
			fleeing_bandit.position = Vector2(321 + fleeing * 134, 174)
			_set_clip(fleeing_bandit, &"run" if fleeing > 0.0 else &"idle", elapsed)
			caption.text = "Stay mounted for distance" if elapsed < 3.25 or remounting else "Too late · Bandits escape"
			if elapsed < 1.15:
				controls.text = "E · Dismount"
			elif elapsed >= 4.6 or reduced_motion:
				action = "Mount"
		1:
			var charging := elapsed >= 3.0
			var time := fposmod(elapsed, 3.0)
			var strike_time := 1.0 if charging else 0.65
			var hit := time >= strike_time + 4.0 / 12.0
			var attack_clip := &"attack" if charging else &"attack_idle"
			var approach := clampf(time / (strike_time + 0.35), 0.0, 1.0)
			rider.position = Vector2(lerpf(57, 247, approach) if charging else 247.0, MOUNTED_Y)
			var in_swing := time >= strike_time and time < strike_time + 0.68
			var idle_clip := &"run" if charging and time < strike_time else &"idle"
			_set_clip(rider, attack_clip if in_swing else idle_clip, time - strike_time if in_swing else time)
			opponent.position = Vector2(310 + (16 if hit else 0), 177)
			opponent.modulate = Color("ffbf98") if hit and time < strike_time + 0.48 else Color.WHITE
			_set_clip(opponent, &"idle", time)
			controls.text = "[Left click] Thrust"
			if charging and time < strike_time and not reduced_motion:
				controls.text = "[D / →] Gallop"
			caption.text = "%d standing  /  %d at a gallop" % [standing_damage, charge_damage] if reduced_motion else ("Galloping charge" if charging else "Standing thrust")
		2:
			var approach := 1.0 - pow(1.0 - clampf(elapsed / 1.75, 0.0, 1.0), 2)
			rider.position = Vector2(57 + 171 * approach, MOUNTED_Y)
			var clip := &"run" if elapsed < 1.12 else (&"stop" if elapsed < 1.85 else &"idle")
			_set_clip(rider, clip, elapsed - 1.12 if clip == &"stop" else elapsed)
			if elapsed >= 1.85:
				action = "Dismount"
				prompt_position = Vector2(133, 47)
			else:
				controls.text = "[D / →] Ride"
			caption.text = "Horse stops at the bank" if elapsed > 1.12 else "Approaching quicksand"
	action_prompt.position = prompt_position
	if not action.is_empty():
		action_prompt.set_caption(action)
	action_prompt.set_available(not action.is_empty())
	queue_redraw()

func _set_clip(actor: AnimatedSprite2D, clip: StringName, time: float) -> void:
	actor.animation = clip
	var count := actor.sprite_frames.get_frame_count(clip)
	var index := int(maxf(time, 0.0) * actor.sprite_frames.get_animation_speed(clip))
	actor.frame = index % count if actor.sprite_frames.get_animation_loop(clip) else mini(index, count - 1)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("4b3538"))
	draw_circle(Vector2(340, 54), 25, Color("f2ad56"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 147), Vector2(73, 103), Vector2(164, 130), Vector2(308, 88), Vector2(size.x, 126), Vector2(size.x, FLOOR), Vector2(0, FLOOR)]), Color("996046"))
	draw_rect(Rect2(0, FLOOR, size.x, 27), Color("765044"))
	if page == 0:
		draw_rect(Rect2(0, 131, size.x, 8), Color("b78053"))
		draw_string(FONT, Vector2(309, 27), "Mounted", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffe4a9"))
		draw_string(FONT, Vector2(12, 154), "On foot", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffe4a9"))
		draw_line(Vector2(354, 43), Vector2(354, 210), Color("f6ce8b"), 2)
	elif page == 1:
		var charging := elapsed >= 3.0
		var hit := fposmod(elapsed, 3.0) >= (1.0 if charging else 0.65) + 4.0 / 12.0
		var damage := charge_damage if charging else standing_damage
		draw_rect(Rect2(283, 106, 91, 10), Color("442b2f"))
		draw_rect(Rect2(285, 108, 87 * (1.0 - (damage / 65.0 if hit else 0.0)), 6), Color("d66c55"))
		if hit:
			draw_string(FONT, Vector2(300, 97), "-%d" % damage, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color("ffd374"))
	else:
		draw_rect(Rect2(281, FLOOR - 9, size.x - 281, 36), Color("ae7847"))
		for index in range(4):
			var at := Vector2(289 + index * 29 + sin(elapsed * 3.0 + index) * 5, FLOOR + 4 + index % 2 * 9)
			draw_line(at, at + Vector2(18, 0), Color("e3b86a"), 2)
		draw_string(FONT, Vector2(286, 132), "Quicksand", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffe4a9"))
