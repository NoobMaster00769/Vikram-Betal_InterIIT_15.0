extends "res://scripts/level/hell_guardian.gd"
## The pack's slash is registered to the body at strike frame five.
var home: Vector2
var motion: Tween
var slash_started: bool = false
@export var knockback_speed: float = 380.0
@export var knockback_braking: float = 900.0
@export var knockback_duration: float = 0.85
@onready var slash: AnimatedSprite2D = $Slash
@onready var whoosh: AudioStreamPlayer2D = $Whoosh

func _ready() -> void:
	super._ready()
	whoosh.volume_db = 4.0 + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
	whoosh.bus = preload("res://scripts/combat_audio.gd").bus()
	whoosh.attenuation = 0.0
	whoosh.max_distance = 2000.0
	home = sprite.position
	sprite.frame_changed.connect(_on_attack_frame)
	slash.animation_finished.connect(slash.hide)
	slash.hide()

func attack() -> void:
	_reset_attack()
	super.attack()
	var preferences := get_node_or_null("/root/Preferences")
	if preferences != null and bool(preferences.values.get("reduced_motion", false)):
		return
	# Only the art leans and lunges; the guardian's feet/interaction anchor
	# stay in place so the existing passage rules remain consistent.
	motion = create_tween()
	motion.tween_property(sprite, "position", home + Vector2(-3, 0), 0.12).set_trans(Tween.TRANS_SINE)
	motion.tween_property(sprite, "position", home + Vector2(-4, 0), 0.15)
	motion.tween_property(sprite, "position", home + Vector2(8, 0), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(sprite, "position", home, 0.29).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _process(_delta: float) -> void:
	# Offset comes from the original Aseprite master, keeping the blade arc
	# attached to the weapon through the lunge and either facing direction.
	slash.position = sprite.position + Vector2(20, -18)

func apply_heavy_knockback(actor: CharacterBody2D) -> float:
	var away := signf(actor.global_position.x - global_position.x)
	if is_zero_approx(away):
		away = signf(global_transform.x.x)
	actor.begin_guardian_knockback(Vector2(away * knockback_speed, 0), knockback_duration, knockback_braking)
	return knockback_duration

func _on_attack_frame() -> void:
	if sprite.animation == &"attack" and sprite.frame >= 5:
		show_attack_impact()

func show_attack_impact() -> void:
	if slash_started or sprite.animation != &"attack":
		return
	slash_started = true
	if sprite.frame < 5:
		sprite.set_frame_and_progress(5, 0.0)
	slash.position = sprite.position + Vector2(20, -18)
	slash.speed_scale = 1
	slash.show()
	slash.play("slash")
	whoosh.play()

func set_attack_effects_paused(value: bool) -> void:
	slash.speed_scale = 0.0 if value else 1.0
	if motion != null and motion.is_valid():
		if value:
			motion.pause()
		else:
			motion.play()

func _reset_attack() -> void:
	if motion != null:
		motion.kill()
	sprite.position = home
	slash.stop()
	slash.hide()
	slash.speed_scale = 1
	slash_started = false
	whoosh.stop()

func _return_to_idle() -> void:
	_reset_attack()
	super._return_to_idle()

func allow_passage() -> void:
	_reset_attack()
	super.allow_passage()

