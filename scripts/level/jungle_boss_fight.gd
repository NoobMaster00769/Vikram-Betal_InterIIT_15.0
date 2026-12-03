extends Node2D
signal boss_defeated
signal victory_portrait_ready(boss_actor: Node2D)
signal boss_lost
## Jungle arena director. The authored level remains the source of terrain/art.
const ENEMY = preload("res://scripts/level/jungle_combatant.gd")
const PIXEL_FONT: Font = preload("res://assets/menu/fonts/PixelifySans.ttf")
const TITLE_FONT: Font = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const HEALTH_BAR = preload("res://scripts/level/jungle_health_bar.gd")
const ARROW = preload("res://scripts/level/jungle_boss_arrow.gd")
const LANDING_MARK = preload("res://scripts/level/widow_landing_warning.gd")
const ENTRANCE_FX = preload("res://scripts/level/ashtaketu_entrance.gd")
const MINT := Color("94e0bb")
const GOLD := Color("e6bf7a")
var player: CharacterBody2D
var level: Node2D
var boss: CharacterBody2D
var special: CharacterBody2D
var arena_left: float
var arena_right: float
var active: bool = false
var victory_pending := false
var victory_elapsed := 0.0
var death_settle_elapsed := 0.0
const VICTORY_MINIMUM_SECONDS := 4.75
const DEATH_HOLD_SECONDS := 1.75
const DEATH_FADE_SECONDS := 1.25
const VICTORY_AFTERMATH_SECONDS := 0.75
const VICTORY_PORTRAIT_SECONDS := 0.65
var boss_death_finished := false
var victory_release := false
var death_origin := Vector2.ZERO
var started: bool = false
var phase: int = 1
const PLAYER_MAX_HEALTH := 24
const PLAYER_SWORD_DAMAGE := 2
var player_health: int = PLAYER_MAX_HEALTH
var landing_warning: bool = false
var transitioning := false
var transition_elapsed := 0.0
var transition_arrived := false
var transition_ritual_started := false
var transition_reveal_started := false
var transition_spawn_point := Vector2.ZERO
const PHASE_STRIKE_TIME := 1.0
const PHASE_PUSH_DURATION := 0.6
const PHASE_RITUAL_TIME := 1.95
const PHASE_REVEAL_TIME := 2.9
const PHASE_ARRIVAL_TIME := 4.0
const PHASE_CHARGE_END := PHASE_ARRIVAL_TIME + ENEMY.CHARGE_DURATION
const VANISH_RECOVERY_GRACE := 0.20
const CAMERA_RETURN_DURATION := 0.23
var opening_vanish_end := 0.0
var transition_camera_origin := Vector2.ZERO
var transition_camera_focus := Vector2.ZERO
var transition_camera_blend := 0.0
var transition_camera_push := 0.0
var transition_push_started := false
var transition_push_finished := false
var transition_push_from := Vector2.ZERO
var transition_push_to := Vector2.ZERO
var transition_boss_from := Vector2.ZERO
var transition_boss_to := Vector2.ZERO
var restore_controls := true
var wave_rest_left := 0.0
const WAVE_REST := 2.5
const REQUIRED_GUARD_WAVES := 2
const ARCHER_WINDUP_GAP := 0.85
const ARCHER_VOLLEY_REST := 1.9
var archer_windup_left := 0.0
var archers_in_volley: Array[int] = []
var guard_waves_cleared := 0
var guard_wave_active := false
var entrance_cover := ColorRect.new()
var entrance_name: Label
var sweeps: Array[Dictionary] = []
var shake: float = 0.0
var shake_clock := 0.0
var rings: Array[Dictionary] = []
var hud := CanvasLayer.new()
var boss_bar := HEALTH_BAR.new()
var result_label: Label
var player_bar := HEALTH_BAR.new()
var player_card := Panel.new()
var boss_card := Panel.new()
var result_card := Panel.new()
var hud_size := Vector2.ZERO
var walls: StaticBody2D
var rng := RandomNumberGenerator.new()
var impact_sound: AudioStreamWAV
var damage_flash: float = 0.0
var fight_chant := AudioStreamPlayer.new()
const SPECIAL_SUMMON_SOUND := preload("res://assets/audio/combat/special_summon.wav")
const NORMAL_SUMMON_SOUND := preload("res://assets/audio/combat/normal_summon.wav")
var summon_sound := AudioStreamPlayer.new()
var entrance_fx := ENTRANCE_FX.new()

func _ready() -> void:
	# Finish the handoff after the actors and before the forest camera.
	process_physics_priority = 10
	fight_chant.name = "FinalBossChant"
	var chant := preload("res://assets/audio/combat/final_boss_chant.mp3").duplicate() as AudioStreamMP3
	chant.loop = true
	fight_chant.stream = chant
	fight_chant.volume_db = -14.0 + preload("res://scripts/combat_audio.gd").AMBIENCE_BOOST_DB
	fight_chant.bus = preload("res://scripts/combat_audio.gd").bus()
	add_child(fight_chant)
	summon_sound.name = "SummoningSpell"
	summon_sound.volume_db = -8.0 + preload("res://scripts/combat_audio.gd").BOOST_DB
	summon_sound.bus = preload("res://scripts/combat_audio.gd").bus()
	add_child(summon_sound)
	level = get_parent()
	player = level.player
	entrance_fx.name = "AshtaketuEntrance"
	entrance_fx.level = level
	add_child(entrance_fx)
	z_index = 15
	rng.randomize()
	impact_sound = _make_impact_sound()
	walls = level.get_node("ArenaBoundaries") as StaticBody2D
	arena_left = level.to_local(walls.get_node("LeftBoundary").global_position).x
	arena_right = level.to_local(walls.get_node("RightBoundary").global_position).x
	# Keep the artist's preview nodes in the scene for editing, hidden in play.
	for title: String in ["Final Boss", "Skeleton Summon", "Skeleton Archer", "Special Summon"]:
		var art := level.get_node_or_null(title) as CanvasItem
		if art != null:
			art.hide()
	_build_hud()
	for item: Control in [player_card, boss_card, result_card, player_bar, boss_bar, result_label, entrance_cover, entrance_name]:
		item.add_to_group("failure_capture_exclusion")
	boss = spawn_enemy("boss", ground_point(arena_right - 68))
	player.damaged.connect(_player_damaged)
	player.fell.connect(_player_fell)
	player.impact.connect(func(strength: float): shake = maxf(shake, strength * 0.3) if active else shake)
	if level.boss_test_mode:
		player.global_position = ground_point(arena_left + 72)
		player.spawn_point = player.global_position
		level.camera_position = Vector2(player.position.x + 25, level.CAMERA_Y)
		start()

func ground_point(x: float) -> Vector2:
	x = clampf(x, arena_left + 24, arena_right - 24)
	# Use the scene's edited ground shapes for all arena placement.
	var y: float = level.terrain_surface_at(x)
	return Vector2(x, (y if is_finite(y) else -16.0) - 0.05)

func start() -> void:
	if started:
		return
	started = true
	active = true
	fight_chant.play()
	player.collision_mask = 5
	player_health = PLAYER_MAX_HEALTH
	player.sword_damage = PLAYER_SWORD_DAMAGE
	# Enable the scene's saved arena walls without replacing editor changes.
	for collision: CollisionShape2D in walls.get_children():
		collision.set_deferred("disabled",false)
	# Keep the cut end of the platform outside the shot, including during shake.
	level.camera.limit_left = ceili(level.left_edge) + 8
	level.camera.limit_right = int(arena_right + 128)
	hud.show()
	event_burst(boss.global_position, "summon")

func spawn_enemy(kind: String, at: Vector2) -> CharacterBody2D:
	var actor := ENEMY.new()
	actor.kind = kind
	actor.fight = self
	actor.position = at
	add_child(actor)
	return actor

func free_spawn(x: float) -> Vector2:
	# Search the grounded arena for a free silhouette-sized slot.
	var best := ground_point(x)
	var best_score := -INF
	for i: int in range(18):
		var candidate := ground_point(arena_left + 36 + i * (arena_right - arena_left - 72) / 17.0)
		var gap := absf(candidate.x - player.global_position.x) - 34.0
		for actor: Node in get_tree().get_nodes_in_group("jungle_enemies"):
			if actor.state != "dead":
				gap = minf(gap, absf(candidate.x - actor.global_position.x) - 35.0)
		var score := minf(gap, 25.0) - absf(candidate.x - x) * 0.02
		if score > best_score:
			best_score = score
			best = candidate
	return best

func screen_spawn(fraction: float) -> Vector2:
	var dx := boss.global_position.x - player.global_position.x
	var side := 1.0 if dx >= 0 else -1.0
	var distance := absf(dx)
	var gap := clampf(distance * fraction, 48.0, maxf(48.0, distance - 72.0))
	return ground_point(player.global_position.x + side * gap)

func has_living_summons() -> bool:
	return basic_count() > 0 or (is_instance_valid(special) and special.state != "dead")

func basic_count() -> int:
	var count := 0
	for actor: Node in get_tree().get_nodes_in_group("jungle_enemies"):
		if actor.kind in ["skeleton", "archer"] and actor.state != "dead":
			count += 1
	return count

func summon_pair() -> void:
	if phase != 1 or not active or basic_count() > 0 or wave_rest_left > 0:
		return
	var side := -1.0 if player.position.x < boss.position.x else 1.0
	var staff := ground_point(boss.position.x + side * 26.0)
	event_burst(staff, "summon")
	_play_summoning_spell(NORMAL_SUMMON_SOUND)
	guard_wave_active = true
	archers_in_volley.clear()
	archer_windup_left = 0.0
	var lineup := ["skeleton", "skeleton", "archer", "archer"]
	if guard_waves_cleared > 0:
		lineup.append("archer")
	for index in lineup.size():
		# Emerge on the staff side, close to the caster, then advance toward Vikram.
		var at := ground_point(staff.x + side * (120.0 - 28.0 * index))
		spawn_enemy(lineup[index], at)
		event_burst(at, "summon")

func claim_archer_windup(archer: CharacterBody2D) -> bool:
	if archer_windup_left > 0.0:
		return false
	var archer_id := archer.get_instance_id()
	var already_fired := archer_id in archers_in_volley
	for actor in get_tree().get_nodes_in_group("jungle_enemies"):
		if actor != archer and actor.kind == "archer" and actor.get_instance_id() not in archers_in_volley and actor.can_start_archer_shot():
			if already_fired:
				return false
			archers_in_volley.append(archer_id)
			archer_windup_left = ARCHER_WINDUP_GAP
			return true
	# If a volley lost its remaining shooters, count the gap already elapsed toward the rest.
	archers_in_volley.clear()
	archer_windup_left = ARCHER_VOLLEY_REST - ARCHER_WINDUP_GAP if already_fired else ARCHER_VOLLEY_REST
	return not already_fired

func combatant_defeated(actor: CharacterBody2D) -> void:
	if phase == 1 and actor.kind in ["skeleton", "archer"] and basic_count() == 0 and guard_wave_active:
		guard_wave_active = false
		guard_waves_cleared += 1
		if can_enter_phase_two() and boss.health <= boss.max_health / 2:
			begin_phase_two()
			return
		wave_rest_left = WAVE_REST
		boss.summon_clock = WAVE_REST

func can_enter_phase_two() -> bool:
	return guard_waves_cleared >= REQUIRED_GUARD_WAVES

func begin_phase_two() -> void:
	if phase != 1 or not active or not can_enter_phase_two():
		return
	phase = 2
	transitioning = true
	transition_elapsed = 0
	transition_arrived = false
	transition_ritual_started = false
	transition_push_started = false
	transition_push_finished = false
	var away := -1.0 if player.position.x < boss.position.x else 1.0
	transition_push_from = player.position
	transition_push_to = ground_point(clampf(player.position.x + away * 380.0, arena_left + 36, arena_right - 36))
	transition_boss_from = boss.position
	transition_boss_to = boss.position
	if absf(transition_push_to.x - boss.position.x) < 350:
		# If Vikram is already near a wall, the caster also retreats to leave room.
		transition_boss_to = ground_point(transition_push_to.x - away * 380.0)
	restore_controls = player.control_enabled
	player.control_enabled = false
	player.attack_left = 0
	player.combo_queued = false
	player.velocity = Vector2.ZERO
	player.impact_pause = 0
	player.hurt_motion = 0
	player.jump_buffer = 0
	player.sprite.play("Idle")
	boss.state = "phase_transition"
	boss.knockback_x = 0
	boss.hurt = 0
	boss.impact_pause = 0
	boss.flash.set_shader_parameter("flash", 0.0)
	boss.velocity = Vector2.ZERO
	boss.facing = away
	boss._play("attack")
	_play_combat_clip(preload("res://assets/audio/combat/tantrik_charge_boom.wav"), boss.position, -8.0)
	boss.sprite.speed_scale = 0.7
	for actor: Node in get_tree().get_nodes_in_group("jungle_enemies"):
		if actor.kind in ["skeleton", "archer"]:
			actor.die()
	entrance_name.text = "ASHTAKETU"
	entrance_cover.color.a = 0
	entrance_cover.show()
	entrance_name.modulate.a = 0
	entrance_name.hide()
	shake = 0

func _physics_process(delta: float) -> void:
	shake_clock += delta
	shake = move_toward(shake, 0, delta * 8)
	if victory_pending:
		_update_victory(delta)
	wave_rest_left = maxf(0, wave_rest_left - delta)
	archer_windup_left = maxf(0.0, archer_windup_left - delta)
	if not transitioning or not active:
		return
	transition_elapsed += delta
	# Keep the strike and shove unobscured. Fade the atmosphere only for the ritual.
	var dim_in := smoothstep(PHASE_RITUAL_TIME, PHASE_REVEAL_TIME, transition_elapsed)
	var dim_out := 1.0 - smoothstep(4.8, PHASE_CHARGE_END, transition_elapsed)
	entrance_cover.color.a = 0.18 * dim_in * dim_out
	var title_in := lerpf(0.20, 1.0, smoothstep(PHASE_ARRIVAL_TIME, 4.36, transition_elapsed))
	var title_out := 1.0 - smoothstep(4.55, 5.25, transition_elapsed)
	entrance_name.modulate.a = title_in * title_out
	if transition_elapsed >= PHASE_STRIKE_TIME and not transition_push_started:
		transition_push_started = true
		player.sprite.play("Hit")
		attack_sweep(player.position + Vector2(0, -24), boss.facing, true)
		event_burst(player.position + Vector2(0, -22), "heavy_hit")
		_play_combat_clip(preload("res://assets/audio/combat/tantrik_staff_ground_slam.wav"), boss.position, -8.0)
		shake = 6.0
	if transition_push_started and not transition_push_finished:
		var progress := clampf((transition_elapsed - PHASE_STRIKE_TIME) / PHASE_PUSH_DURATION, 0, 1)
		var eased := 1.0 - pow(1.0 - progress, 3)
		var destination := transition_push_from.lerp(transition_push_to, eased)
		destination.y -= sin(progress * PI) * 24.0
		player.move_and_collide(destination - player.position)
		var caster_destination := transition_boss_from.lerp(transition_boss_to, eased)
		boss.move_and_collide(caster_destination - boss.position)
		if progress >= 1:
			transition_push_finished = true
			player.sprite.play("Idle")
			player.burst(12, GOLD)
			boss._play("summon")
			boss.sprite.speed_scale = 0.8
	if transition_elapsed >= PHASE_RITUAL_TIME and not transition_ritual_started:
		transition_ritual_started = true
		transition_camera_origin = level.camera.get_screen_center_position() - level.camera.offset
		_play_summoning_spell(SPECIAL_SUMMON_SOUND)
		transition_spawn_point = free_spawn(screen_spawn(0.5).x)
		entrance_fx.global_position = transition_spawn_point
		event_burst(boss.position + Vector2(boss.facing * 26, 0), "ritual")
		event_burst(transition_spawn_point, "ritual")
		_play_impact(boss.position, false)
	if transition_elapsed >= PHASE_REVEAL_TIME and not transition_reveal_started:
		transition_reveal_started = true
		special = spawn_enemy("special", transition_spawn_point)
		special.facing = -1.0 if player.global_position.x < special.global_position.x else 1.0
		entrance_fx.prepare_silhouette(special)
		special.state = "entrance"
		special.collision_layer = 0
		special.collision_mask = 0
		special.art_offset = Vector2.ZERO
		special.sprite.modulate.a = 0
		if special.sprite.sprite_frames.has_animation(&"vanish"):
			special.sprite.play_backwards("vanish")
			special.sprite.speed_scale = 0.85
	if is_instance_valid(special) and special.state == "entrance":
		special.sprite.modulate.a = smoothstep(PHASE_REVEAL_TIME, PHASE_REVEAL_TIME + 0.65, transition_elapsed)
	if transition_elapsed >= PHASE_ARRIVAL_TIME and not transition_arrived and is_instance_valid(special):
		transition_arrived = true
		special.sprite.speed_scale = 1
		special.begin_charge()
		entrance_name.show()
		shake = 6.0
	elif transition_arrived and is_instance_valid(special) and special.state == "charge":
		special.advance_opening_charge(delta)
		if special.state == "vanishing":
			opening_vanish_end = transition_elapsed + special.vanish_duration()
	_update_entrance_camera()
	if transition_ritual_started:
		entrance_fx.update_cue(transition_elapsed, PHASE_ARRIVAL_TIME, opening_vanish_end)
	if is_instance_valid(special) and opening_vanish_end > 0.0:
		if special.opening_vanish_finished or transition_elapsed >= opening_vanish_end + VANISH_RECOVERY_GRACE:
			if special.state != "dead":
				special.enter_hidden()
				landing_warning = true
			_release_opening()
	elif transition_elapsed >= PHASE_CHARGE_END + VANISH_RECOVERY_GRACE:
		# Also recover if the summon disappears or cannot start its vanish.
		if is_instance_valid(special) and special.state != "dead":
			special.sprite.show()
			special.collision_layer = 4
			special.collision_mask = 7
			special._idle(1.1)
		_release_opening()

func _update_entrance_camera() -> void:
	if not transition_ritual_started:
		return
	var summon_focus := Vector2(transition_spawn_point.x, level.CAMERA_Y)
	transition_camera_blend = 1.0
	if not transition_reveal_started:
		var pan := smoothstep(PHASE_RITUAL_TIME, PHASE_REVEAL_TIME, transition_elapsed)
		transition_camera_focus = transition_camera_origin.lerp(summon_focus, pan)
	elif is_instance_valid(special) and opening_vanish_end == 0.0:
		var reveal := smoothstep(PHASE_REVEAL_TIME, PHASE_ARRIVAL_TIME, transition_elapsed)
		var torso: Vector2 = special.global_position + Vector2(0, -52)
		transition_camera_focus = summon_focus.lerp(torso + Vector2(0, -28), reveal)
		transition_camera_push = 0.06 * reveal
	if opening_vanish_end > 0.0:
		# Hold the last visible focus while normal combat framing takes over.
		transition_camera_blend = 1.0 - smoothstep(opening_vanish_end - CAMERA_RETURN_DURATION, opening_vanish_end, transition_elapsed)

func camera_shake_offset() -> Vector2:
	return Vector2(sin(shake_clock * 71), cos(shake_clock * 53)) * shake

func _release_opening() -> void:
	_clear_entrance()
	boss._idle(1.5)
	boss.sprite.speed_scale = 1
	player.control_enabled = restore_controls
	queue_redraw()

func _clear_entrance() -> void:
	if transitioning:
		shake = 0.0
		entrance_fx.clear()
	transitioning = false
	transition_camera_blend = 0.0
	transition_camera_push = 0.0
	entrance_cover.hide()
	entrance_name.hide()

func _cancel_entrance() -> void:
	if transitioning:
		summon_sound.stop()
		if is_instance_valid(special):
			special.special_audio.stop()
		_clear_entrance()
		level.sync_respawn_camera()
	landing_warning = false

func attack_sweep(at: Vector2, facing: float, heavy: bool) -> void:
	sweeps.append({"at": at, "face": facing, "age": 0.0, "life": 0.18, "heavy": heavy})
	var sound := AudioStreamPlayer2D.new()
	sound.position = at
	sound.stream = preload("res://assets/demons/heavy_slicer/slash.wav")
	sound.volume_db = (-15 if heavy else -21) + preload("res://scripts/combat_audio.gd").BOOST_DB
	sound.bus = preload("res://scripts/combat_audio.gd").bus()
	sound.pitch_scale = 0.8 if heavy else 1.1
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()

func separation(actor: CharacterBody2D) -> float:
	var push := 0.0
	for other: Node in get_tree().get_nodes_in_group("jungle_enemies"):
		if other == actor or other.state in ["dead", "hidden"]:
			continue
		var dx: float = actor.global_position.x - other.global_position.x
		if absf(dx) < 38 and absf(actor.global_position.y - other.global_position.y) < 30:
			push += (1.0 if dx >= 0 else -1.0) * (1.0 - absf(dx) / 38.0)
	return clampf(push, -1, 1)

func fire_arrow(at: Vector2, target: Vector2) -> void:
	_play_combat_clip(preload("res://assets/audio/combat/arrow_release.wav"), at, -12.0)
	var arrow := ARROW.new()
	arrow.fight = self
	arrow.position = at
	arrow.direction = at.direction_to(target)
	add_child(arrow)

func _player_damaged(amount: int) -> void:
	if not active:
		return
	player_health = maxi(0, player_health - amount)
	player.impact_pause = 0.045 if amount >= 2 else 0.025
	damage_flash = 0.22
	event_burst(player.global_position + Vector2(0, -24), "heavy_hit" if amount >= 2 else "hit")
	_play_combat_clip(preload("res://assets/audio/combat/punch.wav"), player.global_position, -10.0)
	if player_health <= 0:
		if not present_loss(&"boss_defeat"):
			get_node("/root/InputDevices").pulse("death")
			finish(false)

func present_loss(kind: StringName) -> bool:
	if not active:
		return FailureController.owns_gameplay()
	var result := FailureController.request(level, kind, player, &"Vikram",
		level.retry_boss_on_failure_page, _prepare_loss, kind == &"boss_fall", _play_loss.bind(kind))
	if result == FailureController.Result.ACCEPTED:
		active = false
		player.control_enabled = false
		player.velocity = Vector2.ZERO
	return result != FailureController.Result.EXISTING_FLOW

func _prepare_loss() -> void:
	_cancel_entrance()
	get_node("/root/InputDevices").pulse("death")
	preload("res://scripts/combat_audio.gd").play_death(self)

func _play_loss(kind: StringName) -> void:
	if kind == &"boss_fall":
		level.play_failure_fall()
	else:
		FailureController.play_death_sprite(player.sprite, &"Death")

func _player_fell() -> void:
	if active:
		finish(false)

func finish(won: bool) -> void:
	if not active:
		return
	active = false
	fight_chant.stop()
	summon_sound.stop()
	_cancel_entrance()
	player.attack_left = 0
	player.combo_queued = false
	player.control_enabled = false
	player.velocity = Vector2.ZERO
	if not won:
		preload("res://scripts/combat_audio.gd").play_death(self)
		player.sprite.play("Idle")
	for actor: Node in get_tree().get_nodes_in_group("jungle_enemies"):
		if actor.state != "dead":
			if won:
				actor.die()
			else:
				actor.sprite.play("idle")
	if won:
		victory_pending = true
		victory_elapsed = 0
		death_settle_elapsed = 0
		boss_death_finished = false
		victory_release = false
		death_origin = boss.position
		player.impact_pause = 0.12
		event_burst(death_origin + Vector2(0, -32), "heavy_hit")
		_play_combat_clip(preload("res://assets/audio/combat/hammer_smash.wav"), death_origin, -6.0)
		shake = 6.5
		return
	shake = 0.0
	boss_lost.emit()

func _update_victory(delta: float) -> void:
	victory_elapsed += delta
	if victory_elapsed >= 0.45:
		player.sprite.play("Idle")
	var before_settle := death_settle_elapsed
	if boss_death_finished:
		death_settle_elapsed += delta
	if boss_death_finished and not victory_release:
		victory_release = true
		event_burst(death_origin, "victory")
		_play_victory_chime()
		shake = 3.0
	if is_instance_valid(boss) and boss_death_finished:
		if before_settle < VICTORY_PORTRAIT_SECONDS and death_settle_elapsed >= VICTORY_PORTRAIT_SECONDS:
			victory_portrait_ready.emit(boss)
		boss.sprite.modulate.a = 1.0 - smoothstep(DEATH_HOLD_SECONDS, DEATH_HOLD_SECONDS + DEATH_FADE_SECONDS, death_settle_elapsed)
		if death_settle_elapsed >= DEATH_HOLD_SECONDS + DEATH_FADE_SECONDS:
			boss.queue_free()
	if victory_elapsed >= VICTORY_MINIMUM_SECONDS and death_settle_elapsed >= DEATH_HOLD_SECONDS + DEATH_FADE_SECONDS + VICTORY_AFTERMATH_SECONDS:
		victory_pending = false
		# Start the cinematic only after the collapse, dissolve and quiet aftermath.
		boss_defeated.emit()

func _play_victory_chime() -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples := PackedByteArray()
	var count := 28665
	samples.resize(count * 2)
	for i: int in range(count):
		var t := float(i) / stream.mix_rate
		var sample := 0.0
		for note: int in range(3):
			var elapsed := t - note * 0.16
			if elapsed >= 0:
				var frequency: float = [523.25, 659.25, 783.99][note]
				sample += sin(TAU * frequency * elapsed) * exp(-elapsed * 3.5) * minf(elapsed * 100, 1) * 0.24
		samples.encode_s16(i * 2, int(clampf(sample, -1, 1) * 28000))
	stream.data = samples
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.volume_db = (-12) + preload("res://scripts/combat_audio.gd").BOOST_DB
	sound.bus = preload("res://scripts/combat_audio.gd").bus()
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()

func _resume_forest() -> void:
	await get_tree().create_timer(2.0).timeout
	for collision: CollisionShape2D in walls.get_children():
		collision.set_deferred("disabled",true)
	player.collision_mask = 1
	player.control_enabled = true
	started = false
	set_process(false)
	level.camera.offset = Vector2.ZERO
	level.camera.limit_left = int(level.left_edge)
	level.camera.limit_right = int(level.right_edge)
	hud.hide()

func _play_summoning_spell(clip: AudioStream) -> void:
	summon_sound.stop()
	summon_sound.stream = clip
	summon_sound.play()

func _process(delta: float) -> void:
	for i: int in range(sweeps.size() - 1, -1, -1):
		sweeps[i].age += delta
		if sweeps[i].age >= sweeps[i].life:
			sweeps.remove_at(i)
	damage_flash = maxf(0, damage_flash - delta)
	player_bar.modulate = Color.WHITE.lerp(Color("ffb18d"), damage_flash / 0.22)
	if hud_size != get_viewport_rect().size:
		_layout_hud()
	if not started and absf(player.global_position.x - boss.global_position.x) < 240:
		start()
	if started:
		boss_bar.value = boss.health if is_instance_valid(boss) else 0
		player_bar.value = player_health
	for i: int in range(rings.size() - 1, -1, -1):
		rings[i].age += delta
		if rings[i].age >= rings[i].life:
			rings.remove_at(i)
	queue_redraw()

func confirmed_hit(actor: CharacterBody2D, at: Vector2, heavy: bool, amount: int = 1) -> void:
	actor.impact_pause = 0.0 if actor.is_stagger_protected() else (0.045 if heavy else 0.025)
	player.impact_pause = maxf(player.impact_pause, 0.035 if heavy else 0.02)
	event_burst(at, "heavy_hit" if heavy else "hit")
	_play_combat_clip(preload("res://assets/audio/combat/punch.wav"), at, -13.0)
	var number := Label.new()
	number.text = "-%d" % amount
	number.position = at + Vector2(-4, -8)
	number.scale = Vector2.ONE * 0.5
	number.add_theme_font_size_override("font_size", 16)
	number.add_theme_color_override("font_color", GOLD)
	number.add_theme_color_override("font_shadow_color", Color.BLACK)
	number.add_theme_constant_override("shadow_offset_y", 1)
	add_child(number)
	var motion := create_tween().set_parallel(true)
	motion.tween_property(number, "position:y", number.position.y - 16, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(number, "modulate:a", 0.0, 0.35).set_delay(0.2)
	motion.chain().tween_callback(number.queue_free)

func _make_impact_sound() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var count := 3307
	var samples := PackedByteArray()
	samples.resize(count * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 37
	for i: int in range(count):
		var t := float(i) / stream.mix_rate
		var envelope := exp(-t * 30.0) * minf(t * 1500, 1)
		var wave := sin(TAU * (105 * t - 180 * t * t)) * 0.65 + noise.randf_range(-1, 1) * exp(-t * 55) * 0.35
		samples.encode_s16(i * 2, int(clampf(wave * envelope, -1, 1) * 24000))
	stream.data = samples
	return stream

func _play_impact(at: Vector2, heavy: bool) -> void:
	if get_child_count() > 55:
		return
	var sound := AudioStreamPlayer2D.new()
	sound.position = at
	sound.stream = impact_sound
	sound.volume_db = (-9 if heavy else -14) + preload("res://scripts/combat_audio.gd").BOOST_DB
	sound.bus = preload("res://scripts/combat_audio.gd").bus()
	sound.pitch_scale = rng.randf_range(0.75, 0.9) if heavy else rng.randf_range(1.05, 1.2)
	sound.max_distance = 1600
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()

func play_arrow_parry(at: Vector2) -> void:
	_play_combat_clip(preload("res://assets/audio/combat/arrow_parry.wav"), at, -8.0)

func _play_combat_clip(clip: AudioStream, at: Vector2, loudness: float) -> void:
	var effect := AudioStreamPlayer2D.new()
	effect.stream = clip
	effect.position = at
	effect.volume_db = loudness + preload("res://scripts/combat_audio.gd").BOOST_DB
	effect.bus = preload("res://scripts/combat_audio.gd").bus()
	add_child(effect)
	effect.finished.connect(effect.queue_free)
	effect.play()

func event_burst(at: Vector2, cue: String) -> void:
	if get_child_count() > 55:
		return
	var tint := GOLD if cue in ["hit", "heavy_hit", "slash", "parry"] else (GOLD if cue in ["arrival", "slam", "victory"] else MINT)
	var heavy := cue in ["arrival", "slam", "death", "heavy_hit", "victory"]
	var particles := CPUParticles2D.new()
	particles.position = at
	particles.amount = 64 if cue == "victory" else (32 if heavy else 16)
	particles.lifetime = 1.3 if cue in ["ritual", "victory"] else (0.65 if heavy else 0.38)
	particles.one_shot = true
	particles.explosiveness = 1
	particles.direction = Vector2.UP
	particles.spread = 100
	particles.initial_velocity_min = 15
	particles.initial_velocity_max = 24 if cue == "ritual" else (85 if heavy else 48)
	particles.gravity = Vector2(0, -12) if cue == "ritual" else Vector2(0, 90)
	particles.scale_amount_min = 1
	particles.scale_amount_max = 2
	particles.color = tint
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([tint, Color(tint, 0)])
	particles.color_ramp = gradient
	add_child(particles)
	particles.finished.connect(particles.queue_free)
	particles.emitting = true
	if cue != "ritual":
		rings.append({"at": at, "age": 0.0, "life": 0.55 if heavy else 0.3, "tint": tint, "radius": 90.0 if cue == "victory" else (48.0 if heavy else 24.0), "cue": cue})
	shake = maxf(shake, 5.0 if heavy else (2.0 if cue in ["hit", "parry"] else 0.3))

func _draw() -> void:
	if landing_warning and is_instance_valid(special):
		LANDING_MARK.draw_on(self, to_local(special.landing_point), special.LANDING_REACH, level.camera.limit_left + 5.0)
	for ring: Dictionary in rings:
		draw_set_transform(Vector2.ZERO)
		var progress: float = ring.age / ring.life
		var tint: Color = ring.tint
		tint.a = 1.0 - progress
		if ring.cue in ["hit", "heavy_hit", "parry"]:
			# Short bright rays mark the actual contact instead of a ground halo.
			for i: int in range(8):
				var direction := Vector2.from_angle(TAU * i / 8.0 + 0.2)
				var reach: float = ring.radius * (0.3 + progress * 0.7)
				draw_line(ring.at + direction * reach * 0.35, ring.at + direction * reach, tint, 1.5 if progress < 0.3 else 0.8)
			continue
		draw_set_transform(ring.at, 0, Vector2(1, 0.3))
		draw_arc(Vector2.ZERO, maxf(1, ring.radius * progress), 0, TAU, 32, tint, 1.3)
	draw_set_transform(Vector2.ZERO)
	for sweep: Dictionary in sweeps:
		var alpha: float = 1.0 - sweep.age / sweep.life
		var center := 0.0 if sweep.face > 0 else PI
		draw_arc(sweep.at, 35 if sweep.heavy else 24, center - 0.95, center + 0.95, 20, Color(1, 0.88, 0.58, alpha), 2.2 if sweep.heavy else 1.2)

func _style(tint: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.corner_radius_top_left = 3
	box.corner_radius_top_right = 3
	box.corner_radius_bottom_left = 3
	box.corner_radius_bottom_right = 3
	return box

func _label(text_value: String, at: Vector2, dimensions: Vector2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.position = at
	label.size = dimensions
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", PIXEL_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.03, 0.9))
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(label)
	return label

func _panel_style() -> StyleBoxFlat:
	var box := _style(Color(0.035, 0.055, 0.052, 0.94))
	box.border_color = Color(0.66, 0.58, 0.37, 0.65)
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	return box

func _build_hud() -> void:
	hud.layer = 40
	add_child(hud)
	entrance_cover.color = Color(0.015, 0.02, 0.018, 0)
	entrance_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(entrance_cover)
	entrance_cover.hide()
	entrance_name = _label("ASHTAKETU", Vector2.ZERO, Vector2.ZERO, 38, Color("eee2c4"))
	entrance_name.hide()
	for panel: Panel in [player_card, boss_card, result_card]:
		panel.add_theme_stylebox_override("panel", _panel_style())
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(panel)
	result_card.hide()
	player_bar.player_style = true
	hud.add_child(boss_bar)
	hud.add_child(player_bar)
	player_card.hide()
	boss_card.hide()
	boss_bar.max_value = ENEMY.BOSS_MAX_HEALTH
	boss_bar.value = ENEMY.BOSS_MAX_HEALTH
	player_bar.max_value = PLAYER_MAX_HEALTH
	player_bar.value = PLAYER_MAX_HEALTH
	result_label = _label("", Vector2.ZERO, Vector2.ZERO, 32, GOLD)
	result_label.add_theme_font_override("font", TITLE_FONT)
	result_label.add_theme_font_size_override("font_size", 42)
	entrance_name.add_theme_font_override("font", TITLE_FONT)
	entrance_name.add_theme_font_size_override("font_size", 46)
	result_label.hide()
	_layout_hud()
	hud.hide()

func _layout_hud() -> void:
	hud_size = get_viewport_rect().size
	var w := hud_size.x
	var h := hud_size.y
	entrance_cover.size = hud_size
	entrance_name.position = Vector2(0, h * 0.28)
	entrance_name.size = Vector2(w, 55)
	var margin := 32.0
	var boss_width := minf(600, w * 0.55)
	var boss_x := (w - boss_width) * 0.5
	boss_bar.position = Vector2(boss_x, h - 148)
	boss_bar.size = Vector2(boss_width, 124)
	player_bar.position = Vector2(margin, margin)
	player_bar.size = HEALTH_BAR.player_hud_size(w)
	var card_width := minf(w - 48, 580)
	result_card.position = Vector2((w - card_width) * 0.5, h * 0.38)
	result_card.size = Vector2(card_width, 112)
	result_label.position = result_card.position + Vector2(12, 30)
	result_label.size = Vector2(card_width - 24, 50)
