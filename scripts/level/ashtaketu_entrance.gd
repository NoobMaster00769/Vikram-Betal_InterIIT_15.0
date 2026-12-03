extends Node2D
## Arena-local sound and pixel effects driven by the director's fixed timeline.
const AUDIO := preload("res://scripts/combat_audio.gd")
const THUNDER := preload("res://assets/audio/ambience/distant_thunder.ogg")
const HAMMER := preload("res://assets/audio/combat/hammer_smash.wav")
const THUNDER_START := 2.35
const SHADOW_LEAD := 0.25
const DUST_COLOR := Color("a59980")
const DUST_EDGE := Color("746f59")
const STONE_COLOR := Color("82766a")

var level: Node2D
var background: Node2D
var thunder: AudioStreamPlayer
var hammer: AudioStreamPlayer
var leaves: AudioStreamPlayer
var wings: AudioStreamPlayer
var shadow := Sprite2D.new()
var impact_age := -1.0
var elapsed := 0.0
var reduced := false
var dust: Array[Vector4] = []
var stones: Array[Vector4] = []
const FLOOR_SAMPLE_STEP := 3
const FLOOR_SAMPLE_RADIUS := 168
var floor_samples := PackedFloat32Array()

func _ready() -> void:
	z_as_relative = false
	z_index = 3
	background = level.get_node("ForestBackground")
	background.setup_entrance_storm()
	thunder = _add_audio("SummonThunder", THUNDER, -60.0)
	hammer = _add_audio("PlantedHammer", HAMMER, -8.0)
	leaves = _add_audio("BranchRustle", _make_foley(false), -20.0)
	wings = _add_audio("DistantWingbeats", _make_foley(true), -27.0)
	shadow.name = "GroundSilhouette"
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.hide()
	add_child(shadow)
	var random := RandomNumberGenerator.new()
	random.seed = 421
	for side: float in [-1.0, 1.0]:
		for puff in 16:
			dust.append(Vector4(side, random.randf_range(42.0, 115.0), random.randf_range(3.0, 13.0), random.randf_range(1.0, 5.0)))
		for stone in 6:
			stones.append(Vector4(side, random.randf_range(76.0, 148.0), random.randf_range(24.0, 45.0), random.randf_range(1.0, 3.0)))

func prepare_silhouette(actor: CharacterBody2D) -> void:
	global_position = actor.global_position
	shadow.texture = actor.sprite.sprite_frames.get_frame_texture(&"charge", 0)
	shadow.flip_h = actor.facing < 0.0
	floor_samples.clear()
	for x in range(-FLOOR_SAMPLE_RADIUS, FLOOR_SAMPLE_RADIUS + 1, FLOOR_SAMPLE_STEP):
		var surface: float = level.terrain_surface_at(level.to_local(global_position).x + x)
		floor_samples.append(surface - position.y if is_finite(surface) else 0.0)

func update_cue(time: float, plant_time: float, charge_end: float, vanish_end: float) -> void:
	reduced = Preferences.values.reduced_motion
	impact_age = time - plant_time
	if elapsed < THUNDER_START and time >= THUNDER_START:
		# The first four seconds carry the low buildup, second roll and decay.
		thunder.play(time - THUNDER_START)
	if elapsed < plant_time and time >= plant_time and shadow.texture != null:
		hammer.play()
	if elapsed < plant_time + 0.08 and impact_age >= 0.08 and shadow.texture != null:
		leaves.play()
	if not reduced and elapsed < plant_time + 0.40 and impact_age >= 0.40 and shadow.texture != null:
		wings.play()
	var swell := smoothstep(THUNDER_START, 3.72, time)
	var hammer_duck := smoothstep(-0.10, 0.0, impact_age) * (1.0 - smoothstep(0.04, 0.24, impact_age))
	var tail := smoothstep(charge_end - 0.34, vanish_end if vanish_end > 0.0 else charge_end + 0.71, time)
	thunder.volume_db = lerpf(-31.0, -11.0, swell) - 11.0 * hammer_duck - 49.0 * tail
	thunder.volume_db -= 29.0 * (1.0 - smoothstep(THUNDER_START, THUNDER_START + 0.26, time))
	_update_shadow()
	if not reduced:
		var near := _tree_pulse(impact_age - 0.06) * 1.45
		var middle := _tree_pulse(impact_age - 0.15) * 0.76
		var light := smoothstep(2.45, 3.80, time) * (1.0 - smoothstep(4.15, 5.65, time))
		background.show_entrance_storm(global_position.x, near, middle, impact_age, light)
	else:
		background.clear_entrance_storm()
	if impact_age < 0.92:
		queue_redraw()
	elapsed = time

func clear() -> void:
	thunder.stop()
	hammer.stop()
	leaves.stop()
	wings.stop()
	shadow.hide()
	impact_age = -1.0
	background.clear_entrance_storm()
	queue_redraw()

func _update_shadow() -> void:
	var lead := 0.15 if reduced else SHADOW_LEAD
	var visible_now := shadow.texture != null and impact_age >= -lead and impact_age < 0.0
	shadow.visible = visible_now
	if not visible_now:
		return
	var travel := smoothstep(-lead, 0.0, impact_age)
	var facing := -1.0 if shadow.flip_h else 1.0
	var x := 0.0 if reduced else facing * 94.0 * (1.0 - travel)
	shadow.scale = Vector2(1.16, 0.20 if reduced else lerpf(0.32, 0.17, travel))
	shadow.position = Vector2(x + 10.0 * facing, _floor_at(x) - 45.0 * shadow.scale.y + 3.0).round()
	shadow.modulate = Color(0.032, 0.044, 0.036, lerpf(0.08, 0.66, sin(travel * PI * 0.6)))

func _draw() -> void:
	var lifetime := 0.36 if reduced else 0.85
	if impact_age < 0.0 or impact_age >= lifetime or floor_samples.is_empty():
		return
	var progress := impact_age / lifetime
	for index in range(0, dust.size(), 4 if reduced else 1):
		var puff := dust[index]
		var x := puff.x * (puff.y * (0.05 + 0.95 * (1.0 - pow(1.0 - progress, 2.0))))
		if reduced:
			x *= 0.23
		var height := puff.w * lerpf(1.25, 2.1, progress)
		var width := puff.z * lerpf(1.6, 2.6, progress)
		var alpha := (1.0 - progress) * (0.29 if reduced else 0.46)
		var floor_y := _floor_at(x) - 2.0
		draw_rect(Rect2(Vector2(x - width * 0.5, floor_y - height).round(), Vector2(width, height).round()), Color(DUST_EDGE, alpha))
		draw_rect(Rect2(Vector2(x - width * 0.32, floor_y - height - 2.0).round(), Vector2(width * 0.64, 2.0).round()), Color(DUST_COLOR, alpha))
		draw_rect(Rect2(Vector2(x - width * 0.18, floor_y - height - 4.0).round(), Vector2(width * 0.36, 2.0).round()), Color(DUST_COLOR, alpha * 0.55))
	if reduced:
		return
	for stone in stones:
		var x := stone.x * stone.y * (0.10 + progress)
		var lift := stone.z * 4.0 * progress * (1.0 - progress)
		var y := _floor_at(x) - lift - 1.0
		draw_rect(Rect2(Vector2(x, y).round(), Vector2(stone.w * 2.0, stone.w).round()), Color(STONE_COLOR, 1.0 - progress))

func _floor_at(x: float) -> float:
	var sample := roundi((x + FLOOR_SAMPLE_RADIUS) / FLOOR_SAMPLE_STEP)
	return floor_samples[clampi(sample, 0, floor_samples.size() - 1)]

func _tree_pulse(age: float) -> float:
	if age < 0.0 or age >= 0.70:
		return 0.0
	return sin(age * TAU * 2.6) * (1.0 - age / 0.70) ** 2

func _add_audio(player_name: String, clip: AudioStream, volume: float) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	audio.name = player_name
	audio.stream = clip
	audio.bus = AUDIO.bus()
	audio.volume_db = volume
	add_child(audio)
	return audio

func _make_foley(wingbeat: bool) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 16000
	var samples := PackedByteArray()
	var count := roundi(clip.mix_rate * (0.74 if wingbeat else 0.64))
	samples.resize(count * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 109 if wingbeat else 307
	var body := 0.0
	var air := 0.0
	for i in count:
		var time := float(i) / clip.mix_rate
		var white := noise.randf_range(-1.0, 1.0)
		body = lerpf(body, white, 0.09)
		air = lerpf(air, white, 0.42)
		var sample := (air - body) * exp(-7.0 * time) * smoothstep(0.0, 0.045, time)
		if wingbeat:
			var flap := pow(maxf(0.0, sin(time * TAU * 8.0)), 2.0)
			var groups := exp(-6.0 * time) + 0.55 * smoothstep(0.25, 0.31, time) * exp(-8.0 * maxf(0.0, time - 0.31))
			sample = (body + 0.25 * air) * flap * groups
		samples.encode_s16(i * 2, int(sample * (1.0 - smoothstep(0.55, float(count) / clip.mix_rate, time)) * 28000.0))
	clip.data = samples
	return clip
