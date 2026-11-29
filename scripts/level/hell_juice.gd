extends Node2D
## Local, bounded impact effects. Never changes Engine.time_scale.
const HIT_STOP: float = 0.028
var camera: Camera2D
var player: CharacterBody2D
var shake: float = 0.0
var freeze_left: float = 0.0
var freeze_owned: bool = false
var frozen_guardian: AnimatedSprite2D
var saved_player_speed: float = 1.0
var saved_guardian_speed: float = 1.0
var shake_clock: float = 0.0
var block_left: float = 0.0
var sparks: Array[Dictionary] = []
var impact_at: Vector2
var clock: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var liquids: Array[AnimatedSprite2D] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 20
	player = get_parent().player
	camera = player.get_node("Camera2D")
	player.impact.connect(_on_impact)
	rng.seed = 481
	# Identify environmental art by its sheet, not editable scene node names.
	# Removed sprites simply have nothing to animate.
	for node: Node in get_parent().find_children("*", "AnimatedSprite2D", true, false):
		var liquid: AnimatedSprite2D = node as AnimatedSprite2D
		if liquid.sprite_frames == null or liquid.sprite_frames.get_frame_count(liquid.animation) == 0:
			continue
		var texture: Texture2D = liquid.sprite_frames.get_frame_texture(liquid.animation, 0)
		if texture is AtlasTexture:
			texture = (texture as AtlasTexture).atlas
		if texture == null:
			continue
		var sheet: String = texture.resource_path.get_file()
		if sheet not in ["water1.png", "water2.png", "waterfallB_col1.png", "waterfallA_col1.png"]:
			continue
		liquid.process_mode = Node.PROCESS_MODE_PAUSABLE
		liquid.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		liquid.speed_scale = 1.6 if sheet.begins_with("waterfall") else 1.35
		liquid.play()
		liquid.frame = liquids.size() % liquid.sprite_frames.get_frame_count(liquid.animation)
		liquids.append(liquid)

func reduced_motion() -> bool:
	var preferences: Node = get_node_or_null("/root/Preferences")
	return preferences != null and bool(preferences.values.get("reduced_motion", false))

func _on_impact(strength: float) -> void:
	if not reduced_motion():
		shake = maxf(shake, minf(strength * 0.25, 0.6))

func finish_guardian_block() -> void:
	block_left = 0
	player.sprite.modulate = Color.WHITE

func clear_impact_effects() -> void:
	finish_guardian_block()
	shake = 0
	sparks.clear()
	camera.offset = Vector2.ZERO
	queue_redraw()

func guardian_block(guardian: Node2D = null) -> void:
	block_left = 0.12
	impact_at = player.global_position + Vector2(player.facing * 10, -20)
	if reduced_motion():
		return
	shake = 0.8
	shake_clock = 0
	for index: int in range(5):
		var angle: float = rng.randf_range(-PI, PI)
		sparks.append({"at": impact_at, "velocity": Vector2.from_angle(angle) * rng.randf_range(24, 48), "life": rng.randf_range(0.07, 0.12)})
	# Hold only the two impact poses for less than two frames. Water, fire,
	# camera and the scene keep running; the scene's pause state is untouched.
	freeze_owned = true
	freeze_left = HIT_STOP
	saved_player_speed = player.sprite.speed_scale
	player.sprite.speed_scale = 0
	if guardian != null:
		frozen_guardian = guardian.sprite
		saved_guardian_speed = frozen_guardian.speed_scale
		frozen_guardian.speed_scale = 0

func _process(delta: float) -> void:
	if freeze_owned:
		freeze_left = maxf(0, freeze_left - delta)
		if freeze_left <= 0:
			_release_freeze()
	if get_parent().busy or (get_tree().paused and not freeze_owned):
		camera.offset = Vector2.ZERO
		return
	clock += delta
	shake_clock += delta
	var gentle: bool = reduced_motion()
	shake = move_toward(shake, 0, delta * 7)
	camera.offset = Vector2.ZERO if gentle else Vector2(sin(shake_clock * 48) * shake, sin(shake_clock * 35) * shake * 0.25)
	if block_left > 0 and not freeze_owned:
		block_left = maxf(0, block_left - delta)
		var elapsed: float = 0.12 - block_left
		player.sprite.modulate = Color.WHITE if gentle else Color(1.1, 1.06, 0.96).lerp(Color.WHITE, elapsed / 0.12)
		if block_left == 0:
			player.sprite.modulate = Color.WHITE
	if not freeze_owned:
		for index: int in range(sparks.size() - 1, -1, -1):
			sparks[index].life -= delta
			if sparks[index].life <= 0:
				sparks.remove_at(index)
			else:
				sparks[index].at += sparks[index].velocity * delta
				sparks[index].velocity.y += 130 * delta
	queue_redraw()

func _draw() -> void:
	var gentle: bool = reduced_motion()
	# Warm glow and drifting embers around the flowing fire; deliberately
	# subtle so the character and parchment prompts keep their contrast.
	var fire: Vector2 = Vector2(584, -100)
	var pulse: float = 1.0 if gentle else 0.9 + sin(clock * 3.2) * 0.08 + sin(clock * 5.7) * 0.04
	for index: int in range(4):
		draw_circle(fire, (26 + index * 12) * pulse, Color(1, 0.22, 0.025, 0.018))
	if not gentle:
		for index: int in range(16):
			var life: float = fposmod(clock * (0.25 + index * 0.008) + index * 0.173, 1.0)
			var at: Vector2 = fire + Vector2(sin(index * 4.7 + life * 5) * 26, 44 - life * 98)
			draw_rect(Rect2(at.round(), Vector2.ONE * (0.6 if index % 2 else 1.0)), Color(1, 0.53, 0.13, sin(life * PI) * 0.6))
	for spark: Dictionary in sparks:
		var alpha: float = minf(1, spark.life / 0.1)
		draw_line(spark.at, spark.at - spark.velocity.normalized() * 1.8, Color(1, 0.8, 0.36, alpha), 0.8)

func _release_freeze() -> void:
	if freeze_owned:
		if is_instance_valid(player):
			player.sprite.speed_scale = saved_player_speed
		if is_instance_valid(frozen_guardian):
			frozen_guardian.speed_scale = saved_guardian_speed
	frozen_guardian = null
	freeze_owned = false
	freeze_left = 0

func _exit_tree() -> void:
	_release_freeze()
	if is_instance_valid(camera):
		camera.offset = Vector2.ZERO
	if is_instance_valid(player):
		player.sprite.modulate = Color.WHITE
