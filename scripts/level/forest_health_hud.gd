extends Control

const HealthBar = preload("res://scripts/level/combat_health_bar.gd")

var player: CharacterBody2D
var health: int
var max_health: int
var meter := HealthBar.new()
var damage_number := 0
var damage_time := 0.0

func _ready() -> void:
	position = Vector2(58, 46)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_on_health_changed(player.health, player.max_health)
	player.health_changed.connect(_on_health_changed)

func _on_health_changed(current: int, capacity: int) -> void:
	if current < health:
		damage_number = (damage_number if damage_time > 0.0 else 0) + health - current
		damage_time = 0.8
	elif current > health:
		damage_time = 0.0
	meter.set_fraction(float(current) / capacity)
	health = current
	max_health = capacity
	queue_redraw()

func _process(delta: float) -> void:
	var was_showing_damage := damage_time > 0.0
	damage_time = maxf(0.0, damage_time - delta)
	if meter.advance(delta) or was_showing_damage:
		queue_redraw()

func _draw() -> void:
	var fill := Color("#ded1ad") if health > max_health * 0.25 else Color("#c58c77")
	HealthBar.draw_meter(self, Rect2(0, 32, 248, 11), meter.fill_fraction, meter.trail_fraction, Color("#aa9677"), fill)
	var font := get_theme_default_font()
	draw_string(font, Vector2(1, 21), "VIKRAM", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#111618"))
	draw_string(font, Vector2(0, 20), "VIKRAM", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#f0e5cd"))
	if damage_time > 0.0:
		var rise := (0.8 - damage_time) * 18.0
		var tint := Color("#ff6970", clampf(damage_time / 0.27, 0.0, 1.0))
		draw_string(font, Vector2(0, 20 - rise), "−%d" % damage_number, HORIZONTAL_ALIGNMENT_RIGHT, 248, 22, tint)
