extends Node2D
## Forest-wide ground mist and sparse warm motes around the ancient tree.
var clock: float = 0.0
var motes: Array[Dictionary] = []
var mist: ShaderMaterial
var wind_direction: float = 1.0
var wind_offset: float = 0.0
const WIND_SPEED := 28.0
var wind_audio := AudioStreamPlayer.new()

func _guidance_direction() -> float:
	var level: Node2D = get_parent()
	if level.player == null:
		return 1.0
	var target_x: float
	var story = level.get_node_or_null("BetalTreeEncounter")
	var all_stories_done: bool = story != null and not story.stories.is_empty() and story.story_index >= story.stories.size()
	if level.return_to_boss_armed or all_stories_done:
		target_x = level.get_node("BossReturnGate").global_position.x
	elif level.boss_fight != null and level.boss_fight.started:
		target_x = level.to_global(Vector2((level.boss_fight.arena_left + level.boss_fight.arena_right) * 0.5, 0)).x
	else:
		var tree := level.get_node_or_null("BetalTreeAnchor") as Node2D
		if tree == null:
			return 1.0
		target_x = tree.global_position.x
		var encounter := level.get_node_or_null("BetalTreeEncounter")
		if level.player.carrying_betal and encounter != null:
			target_x = encounter.shrine_point.x
	var distance: float = target_x - level.player.global_position.x
	# Hold the breeze at the destination instead of flipping on tiny movements.
	return wind_direction if absf(distance) < 12.0 else signf(distance)

func _ready() -> void:
	name = "TreeAtmosphere"
	wind_audio.name = "WindSound"
	var wind_clip := preload("res://assets/audio/ambience/vikram_wind.ogg").duplicate() as AudioStreamOggVorbis
	wind_clip.loop = true
	wind_audio.stream = wind_clip
	wind_audio.bus = preload("res://scripts/combat_audio.gd").bus()
	wind_audio.volume_db = -18.0 + preload("res://scripts/combat_audio.gd").AMBIENCE_BOOST_DB
	add_child(wind_audio)
	z_index = 3
	wind_direction = _guidance_direction()
	mist = ShaderMaterial.new()
	mist.shader = preload("res://shaders/forest_mist.gdshader")
	var fog := ColorRect.new()
	fog.name = "LowMist"
	var left: float = get_parent().left_edge - 96.0
	var right: float = get_parent().right_edge + 96.0
	fog.position = Vector2(left, -90)
	fog.size = Vector2(right - left, 145)
	mist.set_shader_parameter("field_size", fog.size)
	mist.set_shader_parameter("world_left", left)
	mist.set_shader_parameter("wind_direction", wind_direction)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog.material = mist
	add_child(fog)
	var random := RandomNumberGenerator.new()
	random.seed = 113
	for i: int in range(18):
		motes.append({"x": random.randf_range(610, 1000), "y": random.randf_range(-100, 8), "phase": random.randf_range(0, TAU), "speed": random.randf_range(1.2, 3.5), "size": 0.65 if i % 3 else 1.0})

func _process(delta: float) -> void:
	var reduced: bool = bool(Preferences.values.get("reduced_motion", false))
	if not reduced:
		clock += delta
		wind_direction = move_toward(wind_direction, _guidance_direction(), delta * 2.0)
		wind_offset += wind_direction * WIND_SPEED * delta
	# Integrate travel rather than multiplying TIME: reversing never jumps the fog.
	mist.set_shader_parameter("wind_offset", wind_offset)
	mist.set_shader_parameter("wind_direction", wind_direction)
	mist.set_shader_parameter("motion_time", clock)
	mist.set_shader_parameter("guidance_strength", 0.0 if reduced else absf(wind_direction))
	_update_wind_audio(reduced)
	queue_redraw()

func _update_wind_audio(reduced: bool) -> void:
	var strength := 0.0 if reduced else absf(wind_direction)
	if strength <= 0.05:
		wind_audio.stop()
		return
	wind_audio.volume_db = -18.0 + preload("res://scripts/combat_audio.gd").AMBIENCE_BOOST_DB + linear_to_db(strength)
	if not wind_audio.playing:
		wind_audio.play()

func _exit_tree() -> void:
	wind_audio.stop()

func _draw() -> void:
	for mote: Dictionary in motes:
		var at := Vector2(610 + fposmod(mote.x - 610 + wind_offset * mote.speed * 0.35, 390), mote.y + sin(clock * 0.7 + mote.phase) * 4)
		var alpha := 0.12 + 0.18 * pow(sin(clock * 0.9 + mote.phase) * 0.5 + 0.5, 2)
		draw_rect(Rect2(at.round(), Vector2.ONE * mote.size), Color(0.85, 0.77, 0.53, alpha))
