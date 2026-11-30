extends "res://scripts/level/final_boss_enemy.gd"

enum State { WAITING, ATTACKING, SUMMONING_WAVE, SUMMONING_SPECIAL, RESTING, RETREATING }

const Enemy = preload("res://scripts/level/final_boss_enemy.gd")
const STAFF_CONTACT_FRAME := 4
const STAFF_TIP := Vector2(-21.0, 40.5)

@export var idle_after_summon := 2.5
@export var summon_speed := 3.0
@export var attack_trigger_range := 94.0
@export var idle_after_phase_attack := 1.25
@export var retreat_distance := 120.0
@export var retreat_duration := 1.25
@export var skeleton_template: Enemy
@export var archer_template: Enemy
@export var special: Enemy

var state := State.WAITING
var state_time := 0.0
var special_summoned := false
var retreat_after_rest := false
var regular_summons: Array[Enemy] = []
var staff_landed := false

func _ready() -> void:
	super._ready()
	special.max_health = roundi(max_health * 0.7)

func _physics_process(delta: float) -> void:
	if _update_hit_reaction(delta):
		return
	if health <= 0 or not is_instance_valid(player):
		return

	var to_player := player.global_position - global_position
	var speed_x := 0.0
	match state:
		State.WAITING, State.RESTING, State.RETREATING:
			if _special_is_pending():
				_start_cast(true)
			elif state == State.WAITING:
				_choose_action(to_player)
			elif state == State.RESTING:
				state_time -= delta
				if state_time <= 0.0:
					state = State.RETREATING if retreat_after_rest and not special_summoned else State.WAITING
					state_time = retreat_duration
			else:
				state_time -= delta
				if state_time <= 0.0 or absf(to_player.x) >= retreat_distance:
					state = State.WAITING
					sprite.play(&"idle")
				else:
					var direction := -signf(to_player.x)
					if is_zero_approx(direction):
						direction = 1.0 if sprite.flip_h else -1.0
					speed_x = direction * move_speed

	_move_on_ground(speed_x, delta)
	if state == State.RETREATING and not is_zero_approx(speed_x):
		if absf(get_real_velocity().x) > 1.0:
			_face(speed_x)
			sprite.play(move_animation)
		else:
			state = State.WAITING
			sprite.play(&"idle")

func _choose_action(to_player: Vector2) -> void:
	_face(to_player.x)
	if absf(to_player.x) <= attack_trigger_range and absf(to_player.y) <= 30.0:
		state = State.ATTACKING
		_start_attack(to_player.x)
		queue_redraw()

func _on_attack_frame() -> void:
	if sprite.animation == &"summon":
		if stagger_left <= 0.0 and sprite.frame >= STAFF_CONTACT_FRAME:
			_staff_impact()
		return
	var was_armed := attack_armed
	super._on_attack_frame()
	if was_armed and not attack_armed:
		queue_redraw()

func _resume_after_hit(animation: StringName) -> bool:
	return animation == &"summon" or super._resume_after_hit(animation)

func _on_stagger_finished() -> void:
	super._on_stagger_finished()
	if state == State.ATTACKING:
		_follow_attack()

func _special_is_pending() -> bool:
	return health * 2 < max_health and not special_summoned

func _start_cast(is_special: bool) -> void:
	state = State.SUMMONING_SPECIAL if is_special else State.SUMMONING_WAVE
	staff_landed = false
	_face(player.global_position.x - global_position.x)
	_spawn_burst(global_position + Vector2(0, -25), Color("#d6a7fa"), 18.0)
	sprite.play(&"summon", summon_speed)

func _on_animation_finished() -> void:
	if sprite.animation == &"death":
		super._on_animation_finished()
		return

	match state:
		State.ATTACKING:
			attack_armed = false
			_follow_attack()
		State.SUMMONING_WAVE:
			_staff_impact()
			_rest(idle_after_summon, true)
		State.SUMMONING_SPECIAL:
			_staff_impact()
			_rest(idle_after_summon, false)

func _follow_attack() -> void:
	if special_summoned:
		_rest(idle_after_phase_attack, false)
	else:
		_start_cast(_special_is_pending())

func _staff_impact() -> void:
	if staff_landed:
		return
	staff_landed = true
	var direction := -1.0 if sprite.flip_h else 1.0
	var tip := sprite.to_global(Vector2(STAFF_TIP.x * direction, STAFF_TIP.y))
	var floor_ray := PhysicsRayQueryParameters2D.create(tip - Vector2(0, 10), tip + Vector2(0, 20), GROUND_MASK)
	var ground := get_world_2d().direct_space_state.intersect_ray(floor_ray)
	var landing: Vector2 = ground.position if not ground.is_empty() else global_position
	_spawn_burst(landing, Color("#d6a7fa"), 32.0, true)
	player.impact.emit(4.4)
	if state == State.SUMMONING_SPECIAL:
		special_summoned = true
		_dismiss_regular_summons()
		special.activate(player, &"idle", landing)
	else:
		_spawn_regular_summon(skeleton_template, landing)
		_spawn_regular_summon(archer_template, landing)

func _spawn_regular_summon(template: Enemy, at: Vector2) -> void:
	# Duplicate the untouched scene node so each wave has its own health and animations.
	var summon := template.duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION) as Enemy
	summon.free_on_death = true
	template.add_sibling(summon, true)
	summon.activate(player, &"summoned", at)
	regular_summons.append(summon)
	summon.tree_exiting.connect(func(): regular_summons.erase(summon))

func _dismiss_regular_summons() -> void:
	for summon in regular_summons:
		_spawn_burst(summon.global_position + Vector2(0, -12), Color("#d6a7fa"), 12.0)
		summon.set_physics_process(false)
		summon.sprite.pause()
		summon.collision_layer = 0
		summon.hide()
		summon.queue_free()
	regular_summons.clear()

func _rest(duration: float, should_retreat: bool) -> void:
	state = State.RESTING
	state_time = duration
	retreat_after_rest = should_retreat
	sprite.play(&"idle")

func _draw() -> void:
	super._draw()
	if state != State.ATTACKING or not attack_armed:
		return
	var direction := -1.0 if sprite.flip_h else 1.0
	var reach := attack_range + 5.0
	var start := minf(0.0, direction * reach)
	draw_rect(Rect2(start, -4, reach, 4), Color("#c63f3b48"))
	draw_line(Vector2(start, -1), Vector2(start + reach, -1), Color("#f27960"), 1.2)
	var tip := Vector2(direction * reach, -1)
	draw_line(tip, tip - Vector2(0, 8), Color("#ffd29b"), 1.2)
