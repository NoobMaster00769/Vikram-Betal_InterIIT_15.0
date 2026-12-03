extends Node2D
## Desert-local dust, hit sparks, sound and bounded camera feedback.
const MOUNTED_EFFECTS := {
	&"spear-normal": [preload("res://assets/pabuji/mounted_feedback/spear-normal.png"), 24.0, Vector2(12, 12)],
	&"spear-heavy": [preload("res://assets/pabuji/mounted_feedback/spear-heavy.png"), 24.0, Vector2(12, 12)],
	&"gallop-dust": [preload("res://assets/pabuji/mounted_feedback/gallop-dust.png"), 18.0, Vector2(20, 19)],
	&"brake-dust": [preload("res://assets/pabuji/mounted_feedback/brake-dust.png"), 18.0, Vector2(20, 19)],
}
# Native-pixel silhouettes from the approved attack previews, drawn facing right.
const WEAPON_TRAILS := {
	&"sword_first": [
		[Vector2(14, -15), Vector2(28, -13), Vector2(41, -7), Vector2(49, 4), Vector2(41, 0), Vector2(32, -7), Vector2(16, -10)],
		[Vector2(20, -13), Vector2(33, -10), Vector2(43, -5), Vector2(48, 2), Vector2(40, -2), Vector2(30, -8)],
		Vector2(47, 5),
	],
	&"sword_follow_up": [
		[Vector2(15, 10), Vector2(26, 9), Vector2(41, 3), Vector2(49, -8), Vector2(43, -4), Vector2(34, 1), Vector2(19, 6)],
		[Vector2(21, 8), Vector2(34, 4), Vector2(44, -1), Vector2(48, -7), Vector2(43, -4), Vector2(32, 2)],
		Vector2(46, -8),
	],
	&"bandit_foot": [
		[Vector2(12, -12), Vector2(27, -10), Vector2(38, -4), Vector2(45, 5), Vector2(37, 1), Vector2(28, -6), Vector2(17, -9)],
		[Vector2(34, -5), Vector2(43, 3)],
	],
	&"bandit_mounted": [
		[Vector2(12, -12), Vector2(27, -10), Vector2(38, -4), Vector2(42, 5), Vector2(37, 1), Vector2(28, -6), Vector2(17, -9)],
		[Vector2(34, -5), Vector2(40, 3)],
	],
	&"spear_forward": [
		[Vector2(-32, 5), Vector2(-13, 0), Vector2(3, -1), Vector2(-12, 3)],
		[Vector2(-20, -2), Vector2(-8, -3), Vector2(2, -1), Vector2(-10, -1)],
		Vector2(4, -1),
	],
	&"spear_down": [
		[Vector2(9, -23), Vector2(7, -11), Vector2(1, 3), Vector2(3, -11)],
		[Vector2(5, -12), Vector2(3, -3), Vector2(0, 2), Vector2(1, -5)],
	],
}
var mounted_shake_left := 0.0
var mounted_shake_x := 0.0
var hurt_shake_left := 0.0
var hurt_shake_direction := 0.0
var player: CharacterBody2D
var camera: Camera2D
var shake: float = 0.0
var shake_clock: float = 0.0
var hoof_timer: float = 0.0
var pose_tween: Tween
var combat_effects: Array[Dictionary] = []
var sound_bank: Dictionary = {}
var sound_index: int = 0
var base_camera_zoom := Vector2.ONE
var gallop_strength := 0.0
var speed_trail_timer := 0.0
var speed_trails: Array[Dictionary] = []

func _ready() -> void:
	z_index = 9
	texture_filter = TEXTURE_FILTER_NEAREST
	player = get_parent().player
	camera = get_parent().camera
	base_camera_zoom = camera.zoom
	player.jumped.connect(_on_jump)
	player.landed.connect(_on_land)
	player.died.connect(_on_death)
	player.fell.connect(clear_feedback)
	sound_bank["swing"] = _make_sound(&"swing")
	sound_bank["hit"] = _make_sound(&"hit")
	sound_bank["heavy_hit"] = _make_sound(&"heavy_hit")
	sound_bank["sword_ready"] = _make_sound(&"sword_ready")

func reduced_motion() -> bool:
	var preferences := get_node_or_null("/root/Preferences")
	return preferences != null and bool(preferences.values.get("reduced_motion", false))

func _process(delta: float) -> void:
	_update_gallop_feedback(delta)
	for i in range(combat_effects.size()-1,-1,-1):
		combat_effects[i].age += delta
		if combat_effects[i].age >= combat_effects[i].life:
			combat_effects.remove_at(i)
	queue_redraw()
	shake_clock += delta
	shake = move_toward(shake, 0.0, delta * 11.0)
	camera.offset = Vector2.ZERO if reduced_motion() else (Vector2(sin(shake_clock * 83.0), cos(shake_clock * 69.0)) * shake).round()
	if mounted_shake_left > 0.0:
		camera.offset = Vector2.ZERO
		if not reduced_motion():
			camera.offset.x = mounted_shake_x if mounted_shake_left > 0.06 else -signf(mounted_shake_x)
		mounted_shake_left = maxf(0.0, mounted_shake_left - delta)
	if hurt_shake_left > 0.0:
		if not reduced_motion():
			camera.offset = Vector2(hurt_shake_direction * (2.0 if hurt_shake_left > 0.065 else -1.0), 0.0)
		hurt_shake_left = maxf(0.0, hurt_shake_left - delta)

func _update_gallop_feedback(delta: float) -> void:
	var target := 0.0
	var level := get_parent()
	if not reduced_motion() and player.mounted and player.control_enabled and not player.dying and not level.recovering and not level.ending.active and not level.completed and player.mount_left <= 0.0 and player.dismount_left <= 0.0 and player.horse_stop_left <= 0.0 and player.hurt_left <= 0.0 and player.water_zones.is_empty():
		# Real travel prevents walls and blocked gallops from triggering speed FX.
		target = smoothstep(0.45, 0.95, absf(player.get_real_velocity().x) / maxf(player.run_speed, 1.0))
	gallop_strength = lerpf(gallop_strength, target, 1.0 - exp(-delta * (3.5 if target > gallop_strength else 6.0)))
	if reduced_motion():
		gallop_strength = 0.0
		speed_trails.clear()
	camera.zoom = base_camera_zoom * lerpf(1.0, 0.85, gallop_strength)
	for i in range(speed_trails.size() - 1, -1, -1):
		var trail: Dictionary = speed_trails[i]
		trail.age += delta
		trail.at.x -= trail.facing * delta * 95.0
		if trail.age >= trail.life:
			speed_trails.remove_at(i)
	speed_trail_timer = maxf(0.0, speed_trail_timer - delta)
	if target > 0.2 and gallop_strength > 0.15 and speed_trail_timer <= 0.0 and speed_trails.size() < 18:
		speed_trail_timer = lerpf(0.10, 0.045, gallop_strength)
		var direction := signf(player.get_real_velocity().x)
		speed_trails.append({"at": player.global_position + Vector2(randf_range(-55.0, 5.0) * direction, randf_range(-55.0, -8.0)),
			"facing": direction, "age": 0.0, "life": randf_range(0.18, 0.30),
			"length": randf_range(15.0, 36.0), "strength": gallop_strength})

func _physics_process(delta: float) -> void:
	hoof_timer = maxf(0.0, hoof_timer - delta)
	if player.dying or not player.water_zones.is_empty() or not player.is_on_floor() or absf(player.velocity.x) < 35.0:
		return
	if player.mounted and (reduced_motion() or player.horse_stop_left > 0.0 or player.hurt_left > 0.0):
		return
	if hoof_timer <= 0.0:
		hoof_timer = 0.14 if player.mounted else 0.22
		var direction := signf(player.velocity.x)
		if player.mounted:
			_mounted_effect(&"gallop-dust", player.global_position + Vector2(-direction * 9, -1), direction)
		else:
			emit_dust(player.position + Vector2(-direction * 13, -2), 3, 16.0, Vector2(-direction, -0.5))

func add_shake(strength: float) -> void:
	if not reduced_motion():
		shake = minf(3.0, maxf(shake, strength))

func _pose(scale_value: Vector2) -> void:
	if reduced_motion():
		return
	if pose_tween != null:
		pose_tween.kill()
	player.sprite.scale = scale_value
	pose_tween = create_tween()
	pose_tween.tween_property(player.sprite, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_jump() -> void:
	emit_dust(player.position + Vector2(0, -2), 7, 26.0)
	add_shake(0.8)
	_pose(Vector2(0.98, 1.03))

func _on_land(impact_speed: float) -> void:
	if impact_speed < 100.0 or player.dying:
		return
	emit_dust(player.position + Vector2(0, -2), 10, minf(48.0, impact_speed * 0.12))
	add_shake(clampf(impact_speed / 280.0, 0.6, 1.8))
	_pose(Vector2(1.04, 0.96))

func _on_death() -> void:
	add_shake(3.0)
	emit_dust(player.position + Vector2(0, -5), 14, 48.0)

func emit_dust(at: Vector2, amount: int, speed: float, direction: Vector2 = Vector2.UP) -> void:
	if get_child_count() >= 20:
		return
	var dust := CPUParticles2D.new()
	dust.position = at
	dust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dust.amount = amount
	dust.lifetime = 0.36
	dust.one_shot = true
	dust.explosiveness = 1.0
	dust.direction = direction
	dust.spread = 65.0
	dust.initial_velocity_min = speed * 0.4
	dust.initial_velocity_max = speed
	dust.gravity = Vector2(0, 80)
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.0
	var fade := Gradient.new()
	fade.set_color(0, Color(0.82, 0.64, 0.39, 0.7))
	fade.set_color(1, Color(0.82, 0.64, 0.39, 0.0))
	dust.color_ramp = fade
	add_child(dust)
	dust.emitting = true
	dust.finished.connect(dust.queue_free)

func clear_feedback() -> void:
	gallop_strength = 0.0
	speed_trail_timer = 0.0
	speed_trails.clear()
	camera.zoom = base_camera_zoom
	combat_effects.clear()
	queue_redraw()
	shake = 0.0
	mounted_shake_left = 0.0
	hurt_shake_left = 0.0
	camera.offset = Vector2.ZERO
	hoof_timer = 0.0
	if pose_tween != null:
		pose_tween.kill()
	player.sprite.scale = Vector2.ONE
	for dust in get_children():
		dust.queue_free()

func _mounted_effect(kind: StringName, at: Vector2, direction: float) -> void:
	if combat_effects.size() >= 24:
		return
	var spec: Array = MOUNTED_EFFECTS[kind]
	combat_effects.append({"kind": "mounted_atlas", "at": at.round(), "facing": direction,
		"spec": spec, "age": 0.0, "life": 6.0 / float(spec[1])})

func mounted_brake(at: Vector2, direction: float) -> void:
	if not reduced_motion():
		hoof_timer = 0.14
		_mounted_effect(&"brake-dust", at + Vector2(13.0 * direction, -1), direction)

func mounted_spear_hit(at: Vector2, direction: float, momentum: float) -> void:
	var heavy := momentum >= 0.65
	_mounted_effect(&"spear-heavy" if heavy else &"spear-normal", at, direction)
	enemy_impact(at, direction, heavy)
	if not reduced_motion():
		mounted_shake_x = -direction * (3.0 if heavy else 2.0)
		mounted_shake_left = 0.115

func enemy_impact(at: Vector2, direction: float, heavy: bool = false, play_audio: bool = true, finishing: bool = false) -> void:
	# Match the goons' 16/32-particle impacts, with a distinct desert palette.
	if combat_effects.size() < 24:
		combat_effects.append({"kind": "enemy_hit", "at": at, "facing": direction,
			"age": 0.0, "life": 0.34 if heavy else 0.24, "heavy": heavy})
	if get_child_count() < 32:
		var sparks := CPUParticles2D.new()
		sparks.name = "EnemyImpactSparks"
		sparks.position = to_local(at)
		sparks.amount = 8 if reduced_motion() else (40 if finishing else (28 if heavy else 18))
		sparks.lifetime = 0.55 if heavy else 0.4
		sparks.one_shot = true
		sparks.explosiveness = 1.0
		sparks.direction = Vector2(direction, -0.55).normalized()
		sparks.spread = 70.0
		sparks.initial_velocity_min = 8.0 if reduced_motion() else 24.0
		sparks.initial_velocity_max = 18.0 if reduced_motion() else (100.0 if heavy else 65.0)
		sparks.gravity = Vector2(0, 85)
		sparks.scale_amount_min = 0.8
		sparks.scale_amount_max = 1.8
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color("fff0c2"), Color("e8ae57"), Color(0.72, 0.39, 0.14, 0)])
		sparks.color_ramp = fade
		add_child(sparks)
		sparks.finished.connect(sparks.queue_free)
		sparks.emitting = true
	if not reduced_motion():
		emit_dust(to_local(at) + Vector2(0, 20), 14 if heavy else 9, 55.0 if heavy else 38.0, Vector2(direction, -0.5))
		add_shake(2.8 if heavy else 1.8)
	if play_audio:
		_play_sound("heavy_hit" if heavy else "hit", at, -13.0 if heavy else -14.0)
	queue_redraw()

func enemy_defeated(at: Vector2, direction: float) -> void:
	enemy_impact(at, direction, true, false, true)

func sword_swing(at: Vector2, sprite: AnimatedSprite2D, direction: float, style: StringName) -> void:
	_play_sound("swing", at, -20.0)
	var center := sprite.global_position
	if style == &"bandit_mounted":
		center.y += 6.0
	_weapon_trail(style, center, sprite, direction)

func spear_thrust(tip: Vector2, sprite: AnimatedSprite2D, direction: float, downward: bool, ground_distance: float) -> void:
	_play_sound("swing", tip, -20.0)
	_weapon_trail(&"spear_down" if downward else &"spear_forward", tip, sprite, direction,
		ground_distance if downward else INF)

func _weapon_trail(style: StringName, at: Vector2, sprite: AnimatedSprite2D, direction: float, ground_distance: float = INF) -> void:
	if combat_effects.size() >= 24:
		return
	var muted := style in [&"bandit_foot", &"bandit_mounted"]
	combat_effects.append({"kind": "weapon_trail", "style": style, "at": at, "facing": direction,
		"source": sprite, "source_at": sprite.global_position, "muted": muted,
		"ground_distance": ground_distance, "age": 0.0, "life": 0.09 if muted else 0.13})
	queue_redraw()

func _draw_weapon_trail(effect: Dictionary) -> void:
	var source: AnimatedSprite2D = effect.source if is_instance_valid(effect.source) else null
	if source == null or not source.is_visible_in_tree():
		return
	var at: Vector2 = to_local(effect.at + source.global_position - effect.source_at).round()
	draw_set_transform(at, 0.0, Vector2(effect.facing, 1.0))
	var strength: float = 1.0 - effect.age / effect.life
	var art: Array = WEAPON_TRAILS[effect.style]
	if effect.muted:
		var bronze := Color("#7b543e").lerp(Color("#dca972"), strength)
		draw_colored_polygon(PackedVector2Array(art[0]), bronze)
		if effect.age < 0.045:
			draw_line(art[1][0], art[1][1], Color("#e2ba8a"), 1.0, false)
	else:
		var gold := Color("#8f5c41").lerp(Color("#fdcd78"), strength)
		draw_colored_polygon(PackedVector2Array(art[0]), gold)
		draw_colored_polygon(PackedVector2Array(art[1]), Color("#fff2cb"))
		if art.size() == 3:
			draw_rect(Rect2(art[2], Vector2.ONE), Color("#fff2cb") if effect.style == &"spear_forward" else gold)
		if effect.ground_distance < 7.0 and not reduced_motion():
			var span: float = 4.0 + effect.age * 130.0
			for ray in [Vector2(-1, -0.25), Vector2(-0.62, -0.48), Vector2(0.75, -0.34), Vector2(1, -0.16)]:
				var origin := Vector2(0, effect.ground_distance - 1.0)
				draw_line((origin + ray * span).round(), (origin + ray * (span - 3.0)).round(), gold, 1.0, false)
	draw_set_transform(Vector2.ZERO)

func sword_ready(at: Vector2) -> void:
	_play_sound("sword_ready", at, -17.0)

func combat_hit(at: Vector2, direction: float, player_hurt: bool, play_impact_sound: bool = true) -> void:
	if not player_hurt:
		enemy_impact(at, direction, false, play_impact_sound)
		return
	if combat_effects.size() < 24:
		combat_effects.append({"kind":"hit","at":at,"facing":direction,"age":0.0,"life":0.22})
	if player_hurt:
		if not reduced_motion():
			hurt_shake_direction = signf(direction)
			hurt_shake_left = 0.10
	else:
		add_shake(1.6)
	if play_impact_sound:
		_play_sound("hit",at,-14.0)
	if not reduced_motion():
		emit_dust(at+Vector2(0,17),6,30.0,Vector2(direction,-0.5))

func scarecrow_hay(at: Vector2, direction: Vector2, ground_y: float, toppled: bool) -> void:
	if combat_effects.size() >= 24:
		return
	var count := 40 if toppled else 24
	if reduced_motion():
		count = 14 if toppled else 8
	var palette := [Color("#ffd78a"), Color("#e5ab52"), Color("#bb8036"), Color("#8b5427")]
	var gravity := 300.0
	var strands: Array[Dictionary] = []
	for i in count:
		var start := at + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0))
		var velocity := Vector2(randf_range(-65.0, 108.0) * signf(direction.x), randf_range(-95.0, -20.0))
		var drop := maxf(0.0, ground_y - 1.0 - start.y)
		var landing := (-velocity.y + sqrt(velocity.y * velocity.y + 2.0 * gravity * drop)) / gravity
		strands.append({
			"start": start, "velocity": velocity, "delay": randf_range(0.0, 0.12),
			"landing": landing, "angle": randf_range(-PI, PI), "spin": randf_range(-15.0, 15.0),
			"length": randi_range(1, 3), "color": palette[i % palette.size()],
		})
	combat_effects.append({
		"kind": "hay", "age": 0.0, "life": 1.0, "strands": strands,
		"gravity": gravity, "ground_y": ground_y,
	})
	queue_redraw()

func _draw_hay(effect: Dictionary) -> void:
	for strand: Dictionary in effect.strands:
		var age: float = effect.age - strand.delay
		if age < 0.0:
			continue
		var flight := minf(age, strand.landing)
		var point: Vector2 = strand.start + strand.velocity * flight
		point.y += 0.5 * effect.gravity * flight * flight
		var landed: bool = age >= strand.landing
		var angle: float = 0.0 if landed else strand.angle + strand.spin * flight
		var end: Vector2 = point + Vector2.from_angle(angle) * strand.length
		end.y = minf(end.y, effect.ground_y - 1.0)
		var color: Color = strand.color
		color.a *= 1.0 - smoothstep(0.67, effect.life, effect.age)
		draw_line(to_local(point).round(), to_local(end).round(), color, 1.0, false)

func _draw() -> void:
	for trail in speed_trails:
		var progress: float = trail.age / trail.life
		var alpha: float = sin(progress * PI) * trail.strength * 0.42
		var head: Vector2 = to_local(trail.at).round()
		var tail := head - Vector2(trail.facing * trail.length * (1.0 + progress * 0.5), 0.0)
		draw_line(tail.round(), head, Color(1.0, 0.91, 0.72, alpha), 1.0, false)
	for effect in combat_effects:
		if effect.kind == "weapon_trail":
			_draw_weapon_trail(effect)
			continue
		if effect.kind == "hay":
			_draw_hay(effect)
			continue
		if effect.kind == "mounted_atlas":
			var spec: Array = effect.spec
			var frame := mini(5, int(effect.age * spec[1]))
			var pivot: Vector2 = spec[2]
			var facing: float = effect.facing
			draw_set_transform(to_local(effect.at), 0.0, Vector2(facing, 1.0))
			draw_texture_rect_region(spec[0], Rect2(-pivot, Vector2(32, 24)),
				Rect2(frame * 32, 0, 32, 24))
			draw_set_transform(Vector2.ZERO)
			continue
		var progress: float = effect.age / effect.life
		var fade: float = 1.0-progress
		var color := Color(1.0,0.91,0.73,fade)
		var at: Vector2 = to_local(effect.at)
		var enemy_hit: bool = effect.kind == "enemy_hit"
		var reach := 26.0 if enemy_hit and effect.heavy else 18.0
		var distance: float = 3.0 if reduced_motion() else 3.0+progress*reach
		var rays := 10 if enemy_hit else 6
		for i in rays:
			var ray := Vector2.from_angle(float(i)*TAU/float(rays) + 0.22)
			draw_line(at+ray*distance,at+ray*(distance+7.0*fade),color,2.0,false)
		if progress < 0.35:
			draw_line(at+Vector2(-4,0),at+Vector2(4,0),color,2.0,false)
			draw_line(at+Vector2(0,-4),at+Vector2(0,4),color,2.0,false)

func _make_sound(kind: StringName) -> AudioStreamWAV:
	var heavy := kind == &"heavy_hit"
	var impact := kind == &"hit" or heavy
	var blade_cue := kind == &"sword_ready"
	var rate: int = 22050
	var duration := 0.17 if heavy else (0.11 if impact else 0.13)
	if blade_cue:
		duration = 0.07
	var count: int = int(rate*duration)
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	var random := RandomNumberGenerator.new()
	random.seed = 71 if impact else 37
	var filtered: float = 0.0
	for i in count:
		var t: float = float(i)/rate
		filtered = lerpf(filtered,random.randf_range(-1.0,1.0),0.5)
		var value: float
		if blade_cue:
			var ring := sin(TAU * 1730.0 * t) * 0.46 + sin(TAU * 2680.0 * t) * 0.27 + sin(TAU * 3970.0 * t) * 0.16
			value = (ring + filtered * exp(-t * 260.0) * 0.20) * exp(-t * 67.0)
		elif impact:
			var thump := sin(TAU * ((112.0 if heavy else 156.0) * t - 245.0 * t * t))
			var snap := (filtered * 0.56 + sin(TAU * 920.0 * t) * 0.18) * exp(-t * 130.0)
			value = thump * 0.66 * exp(-t * (25.0 if heavy else 42.0)) + snap
		else:
			value = filtered*pow(sin(PI*t/duration),2.0)*0.7
		bytes.encode_s16(i*2,int(clampf(value,-1.0,1.0)*26000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream

func _play_sound(kind: String, at: Vector2, loudness: float) -> void:
	if find_children("CombatSound*","AudioStreamPlayer2D",false,false).size() >= 6:
		return
	var sound := AudioStreamPlayer2D.new()
	sound.name = "CombatSound"
	sound.stream = sound_bank[kind]
	sound.position = to_local(at)
	sound.bus = preload("res://scripts/combat_audio.gd").bus()
	sound.volume_db = loudness
	sound.pitch_scale = 0.96 + float(sound_index % 5)*0.02
	sound.max_distance = 900.0
	sound_index += 1
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
