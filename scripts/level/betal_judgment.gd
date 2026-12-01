extends Node2D
## Wrong-answer performance, separate from ordinary combat damage animations.
signal finished
const SHEET = preload("res://assets/vikram/carry/BetalJudgment.png")
const FRAME_DURATIONS = [1.8, 1.2, 1.0, 1.4, 1.8, 2.0, 2.8]
var victim: CharacterBody2D
var animation: AnimatedSprite2D
var sparks: CPUParticles2D
var elapsed: float = 0.0
var impact_at: float = -1.0
var facing: float = 1.0
var previous_visible: bool = true
var completed: bool = false

func play(player: CharacterBody2D) -> void:
	victim = player
	global_position = player.global_position
	facing = player.facing
	previous_visible = player.sprite.visible
	player.sprite.hide()
	player.invulnerability = 10.0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 20
	animation = AnimatedSprite2D.new()
	animation.name = "JudgmentAnimation"
	animation.centered = false
	animation.position = Vector2(-22 if facing > 0 else -53, -60)
	animation.scale = Vector2.ONE * 0.5
	animation.flip_h = facing < 0
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("Judgment")
	frames.set_animation_loop("Judgment", false)
	frames.set_animation_speed("Judgment", 10.0)
	# Preserve one common ground line and pivot across the supplied seven poses.
	for index: int in range(7):
		var frame: AtlasTexture = AtlasTexture.new()
		frame.atlas = SHEET
		frame.region = Rect2(roundf(float(index) * SHEET.get_width() / 7.0) + 100, 280, 150, 124)
		frames.add_frame("Judgment", frame, FRAME_DURATIONS[index])
	animation.sprite_frames = frames
	add_child(animation)
	animation.frame_changed.connect(_on_frame_changed)
	animation.play("Judgment")
	_build_sparks()

func _build_sparks() -> void:
	sparks = CPUParticles2D.new()
	sparks.name = "SpectralImpact"
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 44
	sparks.lifetime = 0.65
	sparks.position = Vector2(5 * facing, -38)
	sparks.direction = Vector2(facing, -0.4)
	sparks.spread = 150.0
	sparks.initial_velocity_min = 18.0
	sparks.initial_velocity_max = 68.0
	sparks.gravity = Vector2(0, -12)
	sparks.damping_min = 16.0
	sparks.damping_max = 26.0
	sparks.scale_amount_min = 0.6
	sparks.scale_amount_max = 1.6
	var colors: Gradient = Gradient.new()
	colors.set_color(0, Color("ff9b8c"))
	colors.set_color(1, Color(0.35, 0.01, 0.025, 0))
	colors.add_point(0.25, Color("ff302b"))
	colors.add_point(0.65, Color("b80f24"))
	sparks.color_ramp = colors
	add_child(sparks)

func _on_frame_changed() -> void:
	if animation.frame == 2 and impact_at < 0:
		impact_at = elapsed
		sparks.restart()
		sparks.emitting = true
		victim.impact.emit(2.0)

func _process(delta: float) -> void:
	if animation == null or completed:
		return
	elapsed += delta
	queue_redraw()
	# Keep the fallen pose visible before the encounter fades to its retry checkpoint.
	if not animation.is_playing() and elapsed > 1.7:
		completed = true
		finished.emit()

func _draw() -> void:
	if animation == null: return
	var source: Vector2 = Vector2(-11 * facing, -42)
	var target: Vector2 = Vector2(5 * facing, -38)
	if impact_at < 0:
		var charge: float = clampf(elapsed / 0.3, 0, 1)
		draw_arc(source, 3 + charge * 3, 0, TAU, 16, Color(1, 0.12, 0.16, charge * 0.8), 1)
		draw_circle(source, 1.5, Color(1, 0.45, 0.4, charge))
	else:
		var progress: float = clampf((elapsed - impact_at) / 0.42, 0, 1)
		var tint: Color = Color(1, 0.12, 0.15, 1.0 - progress)
		draw_line(source, target, Color(0.6, 0.02, 0.08, tint.a * 0.5), 9 * (1 - progress))
		draw_line(source, target, tint, 3 * (1 - progress))
		draw_arc(target, 3 + progress * 23, 0, TAU, 24, tint, 1.5)

func _exit_tree() -> void:
	if is_instance_valid(victim) and is_instance_valid(victim.sprite):
		victim.sprite.visible = previous_visible
