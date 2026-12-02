extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame
		await process_frame

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func run_checks() -> void:
	change_scene_to_file("res://scenes/levels/JungleBossTest.tscn")
	await scene_changed
	await frames(30)
	var level: Node = current_scene
	var f: Node = level.boss_fight
	var p: CharacterBody2D = level.player
	var b: CharacterBody2D = f.boss
	check(f.active and f.phase == 1, "Play boots directly into phase one")
	check(f.player_health == 24 and p.sword_damage == 2 and b.health == 20, "Moderate difficulty increases boss health while keeping Vikram's stats")
	check(f.player_bar.max_value == 24 and f.boss_bar.max_value == 20, "Health bars match the tougher boss balance")
	check(f.hud.find_children("*", "Label", true, false).size() == 2, "HUD omits phase and health bar labels")
	check(f.hud.find_children("*", "Button", true, false).is_empty(), "Combat HUD has no restart button")
	var scene_before_restart_key := current_scene.get_instance_id()
	var restart_key := InputEventKey.new()
	restart_key.keycode = KEY_R
	restart_key.pressed = true
	Input.parse_input_event(restart_key)
	await frames(2)
	restart_key.pressed = false
	Input.parse_input_event(restart_key)
	check(current_scene.get_instance_id() == scene_before_restart_key, "R no longer restarts the encounter")
	check(f.hud.find_children("*", "Label", true, false).all(func(label): return not "LMB" in label.text and not "Retry" in label.text), "Top-right control instructions are removed")
	check(f.player_bar.player_style and not f.boss_bar.player_style and not f.player_card.visible and not f.boss_card.visible, "Player and boss health bars have no UI boxes")
	check(p.is_on_floor() and absf(p.position.y + 4) < 0.2, "Changed top ground row has matching collision")
	check(p.collision_mask == 5 and b.collision_mask == 7, "Actors collide with terrain and one another")
	p.invulnerability = 100
	p.position = f.ground_point(b.position.x - 70.0)
	b.summon_clock = 0.0
	var summon_origin := p.position.x
	var summon_hp: int = f.player_health
	await frames(2)
	check(b.state == "summon_strike" and f.basic_count() == 0, "The boss winds up before the guard wave")
	for frame in 150:
		if p.hurt_motion > 0:
			break
		await frames(1)
	check(p.hurt_motion > 0 and f.basic_count() == 0, "The strike pushes Vikram before anything spawns")
	for frame in 30:
		if f.basic_count() > 0:
			break
		await frames(1)
	check(f.basic_count() > 0, "The wave appears as the shove ends")
	check(summon_origin - p.position.x >= 100.0 and summon_origin - p.position.x < 170.0, "Summon recoil creates space with a shorter shove than Ashtaketu transition")
	check(f.player_health == summon_hp, "The summon shove costs no health")
	b.set_physics_process(false)
	check(f.basic_count() == 4, "Wave contains four goons")
	var melee_count := 0
	var ranged_count := 0
	for actor: Node in get_nodes_in_group("jungle_enemies"):
		if actor.kind == "skeleton": melee_count += 1
		if actor.kind == "archer": ranged_count += 1
	check(melee_count == 2 and ranged_count == 2, "The first wave pairs two archers with two guards")
	var formation_ok := true
	for actor: Node in get_nodes_in_group("jungle_enemies"):
		if actor.kind in ["skeleton", "archer"]:
			formation_ok = formation_ok and actor.position.x > p.position.x + 40 and actor.position.x < b.position.x - 25 and absf(actor.position.x - b.position.x) <= 148
			if actor.kind == "archer":
				check(absf(actor.position.x - p.position.x) <= actor.ARCHER_RANGE, "Vikram lands within bow range")
	check(formation_ok, "All goons spawn near the staff, on Vikram's side of the summoner")
	check(b.sprite.scale.x >= 1.3, "Boss art is visibly larger than Vikram")
	f.summon_pair()
	check(f.basic_count() == 4, "A live wave prevents stacking summons")
	var skeleton: CharacterBody2D
	var archer: CharacterBody2D
	for actor: Node in get_nodes_in_group("jungle_enemies"):
		if actor.kind == "skeleton": skeleton = actor
		if actor.kind == "archer": archer = actor
	var rear_x := b.position.x
	b.set_physics_process(true)
	await frames(110)
	check(b.position.x >= rear_x - 1, "Boss stays behind the living summons instead of charging Vikram")
	b.set_physics_process(false)
	archer.position = p.position + Vector2(320, 0)
	archer._idle(0)
	await frames(30)
	check(archer.state == "idle", "Archer approaches outside bow range")
	check(f.boss_bar.get_global_rect().end.x <= root.get_visible_rect().size.x, "Boss HUD stays inside the viewport")
	skeleton.set_physics_process(false)
	archer.set_physics_process(false)
	skeleton.global_position = p.global_position + Vector2(30, 0)
	skeleton._idle(5)
	skeleton.hurt = 0
	await frames(2) # Let PhysicsServer2D publish the teleported hurtbox.
	p.facing = 1
	p.struck.clear()
	p._sword_query()
	check(skeleton.health == 0 and skeleton.state == "dead", "Vikram defeats a goon with one stronger sword hit")
	archer._idle(1)
	archer.take_damage(p.sword_damage)
	check(archer.state == "dead", "Archer is also defeated by the stronger sword damage")
	for actor: Node in get_nodes_in_group("jungle_enemies"):
		if actor.kind in ["skeleton", "archer"] and actor.state != "dead":
			actor.die()
	check(f.guard_waves_cleared == 1, "Only a completely cleared wave advances the phase requirement")
	check(f.wave_rest_left >= 2.4 and f.wave_rest_left <= 2.5, "The 2.5-second wave cooldown starts when the last goon dies")
	f.summon_pair()
	check(f.basic_count() == 0, "Killing a wave cannot immediately spawn another")
	await frames(120)
	f.summon_pair()
	check(f.basic_count() == 0 and f.wave_rest_left > 0, "The shorter wave cooldown still provides a breathing window")
	p.invulnerability = 0
	p.global_position = f.ground_point(f.arena_left + 200)
	b.global_position = p.global_position + Vector2(48, 0)
	b.facing = -1
	await frames(2)
	var heavy_start := p.position.x
	var heavy_hp: int = f.player_health
	b._attack("attack")
	b.sprite.frame = 9
	check(f.player_health == heavy_hp - 2 and absf(p.velocity.x) >= 310, "Boss contact applies heavy damage and a strong knockback impulse")
	check(f.shake >= 4 and p.impact_pause > 0, "Boss damage produces a strong camera impulse and local hit stop")
	Input.action_press("vikram_right")
	Input.action_press("vikram_attack")
	await frames(12)
	Input.action_release("vikram_right")
	Input.action_release("vikram_attack")
	check(p.position.x < heavy_start - 25 and p.attack_left == 0, "Movement and attack inputs cannot cancel heavy hit recoil")
	await frames(60)
	p.invulnerability = 0
	var old_x := p.position.x
	p.take_damage(1, Vector2(-150, -50))
	await frames(5)
	check(p.position.x < old_x - 5, "Knockback survives controller input braking")
	var hp: int = f.player_health
	p.take_damage(2)
	check(f.player_health == hp, "Invulnerability blocks duplicate damage")
	await frames(2)
	check(f.player_bar.trail > f.player_bar.displayed, "Damage trail holds the previous health behind the fill")
	check(f.player_bar.displayed > float(f.player_health) / 24.0, "Player health eases toward its new value instead of stepping between blocks")
	await frames(45)
	check(absf(f.player_bar.displayed - float(f.player_health) / 24.0) < 0.01, "Fluid health fill settles accurately on the real health")
	p.invulnerability = 0
	p.hurt_motion = 0
	p.velocity = Vector2.ZERO
	b.position = f.ground_point(f.arena_right - 60)
	var rear: CharacterBody2D = f.spawn_enemy("skeleton", p.position + Vector2(-38, 0))
	rear.set_physics_process(false)
	rear._idle(10)
	rear.health = 6
	await frames(2)
	p.facing = 1
	p._start_attack(1)
	check(rear.health == 6, "Sword windup does not damage an enemy before the blade arrives")
	p.sprite.frame = 1
	check(rear.health == 4, "The first attack hits an enemy behind Vikram during its visible backswing")
	p._sword_query(p.sword_sweep_rect())
	p.sprite.frame = 2
	check(rear.health == 4, "An enemy is hit only once across multiple frames of the same swing")
	rear.position = p.position + Vector2(38, 0)
	rear.hurt = 0
	await frames(2)
	p.facing = -1
	p._start_attack(2)
	p.sprite.frame = 3
	check(rear.health == 2, "The combo's backswing mirrors correctly when Vikram faces left")
	rear.die()
	p.attack_left = 0
	p.recovering = false
	p.facing = 1
	await frames(45)
	p.impact_pause = 0
	b.global_position = p.global_position + Vector2(30, 0)
	p.facing = 1
	await frames(2)
	Input.action_press("vikram_attack")
	await frames(1)
	Input.action_release("vikram_attack")
	await frames(55)
	check(b.health == 18 and p.attack_left == 0, "Live sword animation hits the boss and returns to idle")
	p.invulnerability = 100
	b.health = 11
	b.hurt = 0
	b.take_damage(100)
	check(f.phase == 1 and b.health == 10 and not f.transitioning, "Rushing boss damage cannot skip the two guard waves or kill the boss early")
	f.begin_phase_two()
	check(f.phase == 1, "Phase two refuses to start before two waves are cleared")
	f.wave_rest_left = 0
	f.summon_pair()
	var second_archers := get_nodes_in_group("jungle_enemies").filter(func(actor): return actor.kind == "archer" and actor.state != "dead")
	check(f.basic_count() == 5 and second_archers.size() == 3 and f.guard_waves_cleared == 1, "The second wave adds a third archer before Ashtaketu")
	if second_archers.size() == 3:
		for i in second_archers.size():
			second_archers[i].global_position = p.global_position + Vector2(100.0 + i * 30.0, 0.0)
			second_archers[i]._idle(0.0)
		check(f.claim_archer_windup(second_archers[0]) and not f.claim_archer_windup(second_archers[1]), "The volley staggers three ready archers")
		f._physics_process(f.ARCHER_WINDUP_GAP)
		check(not f.claim_archer_windup(second_archers[0]) and f.claim_archer_windup(second_archers[1]), "The first archer cannot take the second archer's shot")
		f._physics_process(f.ARCHER_WINDUP_GAP)
		check(not f.claim_archer_windup(second_archers[1]) and f.claim_archer_windup(second_archers[2]), "The third archer gets the last shot")
		f._physics_process(f.ARCHER_WINDUP_GAP)
		check(not f.claim_archer_windup(second_archers[0]), "The complete volley leaves a longer opening to advance")
		f._physics_process(f.ARCHER_VOLLEY_REST)
		check(f.claim_archer_windup(second_archers[0]), "A new volley can start after the opening")
	for actor: Node in get_nodes_in_group("jungle_enemies"):
		if actor.kind in ["skeleton", "archer"] and actor.state != "dead":
			actor.die()
	check(f.guard_waves_cleared == 2, "The second clear unlocks the phase change")
	check(f.phase == 2 and f.transitioning and not is_instance_valid(f.special), "Half health begins a phase transition before revealing the special summon")
	check(not p.control_enabled and not f.entrance_name.visible and f.entrance_cover.color.a == 0, "Transition starts with a clear view and no premature title or blackout")
	var transition_hp: int = f.player_health
	await frames(45)
	check(not f.transition_push_started and f.entrance_cover.color.a == 0, "The summoner visibly winds up before the shove, with no screen dimming")
	await frames(60)
	check(f.entrance_cover.color.a == 0, "Knockback and landing remain completely visible")
	check(f.transition_push_finished and absf(p.position.x - b.position.x) >= 350 and not is_instance_valid(f.special), "Phase attack pushes Vikram farther back before Ashtaketu appears")
	check(f.player_health == transition_hp and p.position.x > f.arena_left and p.position.x < f.arena_right, "Transition knockback stays inside the arena without unavoidable damage")
	await frames(35)
	check(f.transition_ritual_started and f.entrance_cover.color.a > 0 and f.entrance_cover.color.a < 0.18 and not is_instance_valid(f.special), "The summoning buildup fades in gently before the reveal")
	await frames(45)
	check(is_instance_valid(f.special) and f.special.state == "entrance" and f.special.collision_layer == 0, "Ashtaketu emerges gradually before becoming an active combatant")
	check(f.special.sprite.animation == &"vanish" and f.special.art_offset == Vector2.ZERO, "Ashtaketu materializes using her authored animation without sliding out of the floor")
	await frames(80)
	check(f.entrance_name.visible and f.entrance_name.modulate.a > 0.9, "The phase title appears after Ashtaketu arrives")
	await frames(100)
	check(not f.transitioning and p.control_enabled and f.special.collision_layer == 4, "The heavy entrance completes and restores combat")
	check(f.basic_count() == 0, "Ordinary summons stop at phase two")
	f.summon_pair()
	check(f.basic_count() == 0, "Phase two rejects late ordinary summon callbacks")
	var s: CharacterBody2D = f.special
	check(s.max_health == 16, "Ashtaketu survives eight sword hits after the one-third health increase")
	s.state = "attack"
	s._animation_done()
	check(is_equal_approx(s.timer, 1.0), "Ashtaketu recovers after one second while preserving a punish window")
	b.state = "attack"
	b._animation_done()
	check(is_equal_approx(b.timer, 0.8), "Summoner recovers faster between attacks")
	await frames(80)
	s.set_physics_process(false)
	s.global_position = p.global_position + Vector2(48, 0)
	s._idle(20)
	s.hurt = 0
	p.invulnerability = 0
	p.hurt_motion = 0
	p.facing = 1
	await frames(2)
	var special_hp: int = s.health
	p.struck.clear()
	p._sword_query()
	check(s.health == special_hp - 2 and s.state == "hurt", "Vikram's sword damages and staggers the special summon at melee range")
	check(s.knockback_x > 100 and s.impact_pause > 0, "Special summon visibly recoils and holds a hit pose")
	s.impact_pause = 0
	s.hurt = 0
	s.begin_charge()
	s.take_damage(100, Vector2(100, 0))
	check(s.health == special_hp - 2 and s.state == "charge" and s.knockback_x == 0 and s.impact_pause == 0 and s.hurt == 0, "Ashtaketu charge is invulnerable even to lethal damage and ignores hit reactions")
	p.struck.clear()
	p._sword_query()
	check(s.health == special_hp - 2, "Sword collision cannot damage Ashtaketu during charge")
	p.invulnerability = 100
	var repel_hp: int = f.player_health
	check(p.velocity.x < -300 and p.attack_left == 0, "Charge immediately repels a nearby player and interrupts sword spam")
	var repel_from := p.position.x
	await frames(12)
	# The authored terrain wall can be thicker than the arena gate. Measure
	# the actual inner face and player radius instead of assuming a 12px inset.
	var wall_face: float = f.arena_left
	for wall: CollisionShape2D in [level.get_node("TerrainCollision/LeftBoundary"), f.walls.get_node("LeftBoundary")]:
		wall_face = maxf(wall_face, wall.global_position.x + wall.shape.size.x * 0.5)
	var player_radius := 0.0
	for child: Node in p.get_children():
		if child is CollisionShape2D and child.shape is CapsuleShape2D:
			player_radius = child.shape.radius
	var available_recoil := minf(25, maxf(0, repel_from - (wall_face + player_radius + p.safe_margin))) - 1
	check(p.position.x < repel_from - available_recoil and f.player_health == repel_hp, "Charge knockback creates distance up to the arena wall without dealing health damage")
	p.position = s.position + Vector2(45, 0)
	p.hurt_motion = 0
	p.impact_pause = 0
	s.charge_repel_clock = 0
	s._repel_nearby_player()
	check(p.velocity.x > 300 and s.state == "charge", "Charge repels from either side without moving Ashtaketu")
	p.position = s.position + Vector2(120, 0)
	p.velocity = Vector2.ZERO
	p.hurt_motion = 0
	p.impact_pause = 0
	s.charge_repel_clock = 0
	s._repel_nearby_player()
	check(p.velocity == Vector2.ZERO, "Staying outside charge range causes no knockback")
	p.position = s.position + Vector2(-48, 0)
	p.facing = 1
	s.impact_pause = 0
	s.hurt = 0
	s._attack("forward attack")
	var armored_hp: int = s.health
	s.take_damage(1, Vector2(100, 0))
	check(s.health == armored_hp - 1 and s.state == "attack" and s.knockback_x == 0 and s.impact_pause == 0, "Committed Ashtaketu attacks take damage without being knocked back or cancelled")
	var saved_widow_health: int = s.health
	s.health = 30 # Keep this stress check alive long enough to observe a full attack.
	s.set_physics_process(true)
	p.invulnerability = 100
	var widow_struck := false
	for tick: int in range(90):
		if tick % 12 == 0:
			s.take_damage(1, Vector2(100, 0))
		if s.hit_done and s.state == "attack":
			widow_struck = true
		await frames(1)
	check(widow_struck and s.health < 30, "Repeated attack pressure cannot stun-lock Ashtaketu out of performing her attack")
	s.set_physics_process(false)
	s.health = saved_widow_health
	s.impact_pause = 0
	s.hurt = 0
	p.impact_pause = 0
	p.invulnerability = 0
	p.hurt_motion = 0
	s.facing = -1
	var special_hit_hp: int = f.player_health
	s._attack("forward attack")
	s.sprite.frame = 8
	check(f.player_health == special_hit_hp - 2 and p.velocity.x <= -310, "Special forward attack delivers the same heavy knockback as the boss")
	await frames(60)
	s.set_physics_process(true)
	await frames(35)
	p.invulnerability = 100
	s.special_turn = false
	s._idle(20)
	s.begin_charge()
	check(s.sprite.animation == &"charge" and f.rings.all(func(ring): return ring.cue != "charge"), "Authored charge animation remains without the added purple charge effect")
	await frames(70)
	check(s.state == "charge" and not f.landing_warning, "Special holds a readable charge before vanishing")
	for i: int in range(100):
		if s.state == "vanishing": break
		await frames(1)
	var marked: Vector2 = s.landing_point
	check(s.state == "vanishing" and not f.landing_warning, "Vanish snapshots the old player position without a purple ground marker")
	p.global_position.x = clampf(marked.x + 120, f.arena_left + 30, f.arena_right - 30)
	for i: int in range(180):
		if s.state == "landing": break
		await frames(1)
	check(s.state == "landing" and absf(s.position.x - marked.x) < 2 and f.landing_warning, "Ashtaketu reappears at the mark and warns before impact")
	check(absf(s.position.x - p.position.x) > 50, "Moving after the mark dodges the landing")
	await frames(70)
	check(not f.landing_warning, "Landing clears its warning")
	s._attack("forward attack")
	await frames(100)
	check(s.state != "attack", "Forward attack completes and recovers")
	s.set_physics_process(false)
	s._idle(50)
	# A frontal arrow is cut during the active swing; an arrow behind Vikram is not.
	p.invulnerability = 0
	p.facing = 1
	p._start_attack(1)
	p.sprite.frame = 3
	hp = f.player_health
	f.fire_arrow(p.position + Vector2(40, -18), p.position + Vector2(0, -18))
	await frames(30)
	check(f.player_health == hp, "A timed frontal sword swing destroys an incoming arrow")
	await frames(50)
	p.invulnerability = 0
	p._start_attack(1)
	p.sprite.frame = 3
	f.fire_arrow(p.position + Vector2(-24, -18), p.position + Vector2(0, -18))
	await frames(12)
	check(f.player_health == hp - 2, "A rear shot bypasses the parry and deals two damage")
	await frames(60)
	p.attack_left = 0
	p.recovering = false
	# Sweep from an open lane to distinguish range expiry from wall collision.
	p.global_position = f.ground_point(f.arena_left + 28.0)
	await frames(2)
	p.invulnerability = 0
	hp = f.player_health
	f.fire_arrow(p.position + Vector2(305, -18), p.position + Vector2(0, -18))
	await frames(86)
	check(f.player_health == hp, "Arrows expire beyond their extended range")
	# A swept arrow hits the player's body and respects the same damage gate.
	p.invulnerability = 0
	p.velocity = Vector2.ZERO
	hp = f.player_health
	f.fire_arrow(p.position + Vector2(220, -18), p.position + Vector2(0, -18))
	await frames(64)
	check(f.player_health == hp - 2, "An aimed arrow can deal two damage from well beyond its old range")
	await frames(70)
	p.global_position = f.ground_point(f.arena_left + 180.0)
	s.global_position = f.ground_point(f.arena_right - 80.0)
	b.global_position = f.ground_point(f.arena_right - 34.0)
	await frames(3)
	p.invulnerability = 0
	p.impact_pause = 0.0
	hp = f.player_health
	var dash_origin := p.position.x
	p._start_dash(1.0, p.is_on_floor())
	f.fire_arrow(p.position + Vector2(30, -18), p.position + Vector2(0, -18))
	var passing_arrow: Node2D = f.get_child(f.get_child_count() - 1)
	await frames(6)
	check(f.player_health == hp and p.position.x > dash_origin + 20.0 and is_instance_valid(passing_arrow) and passing_arrow.position.x < p.position.x, "Dashing through a live arrow avoids damage and leaves it in flight")
	s.state = "landing"
	s.landing_point = p.global_position - Vector2(54.0, 0.0)
	s.hit_done = false
	s._play("vanish attack")
	s.sprite.frame = 4
	check(f.player_health == hp and p.dash_left > 0.0, "A timed dash protects Vikram inside Ashtaketu's widened landing zone")
	b.hurt = 0
	b.take_damage(100)
	check(not f.active and f.victory_pending and not current_scene.ending_started and not f.result_label.visible , "Final blow begins an unobscured death presentation")
	check(s.state == "dead", "Victory clears the special summon")
	await frames(75)
	check(not current_scene.ending_started and is_instance_valid(b), "Death animation remains visible before the ending")
	for i in 60:
		if current_scene.ending_started:
			break
		await frames(10)
	await frames(50)
	check(is_instance_valid(current_scene.ending_player) and current_scene.ending_player.playing and not f.result_label.visible, "Victory fades into the cutscene after the death aftermath")
	await frames(105)
	check(not f.victory_pending and not f.result_label.visible, "Ending replaces the old victory text")
	await frames(120)
	check(not f.hud.visible, "Combat HUD stays hidden during the ending")
	change_scene_to_file("res://scenes/levels/JungleBossTest.tscn")
	await scene_changed
	await frames(10)
	f = current_scene.boss_fight
	check(f.phase == 1 and f.player_health == 24 and f.boss.health == 20, "Restart resets boss health, phase, and player health")
	f.player.invulnerability = 0
	f.player.take_damage(24)
	check(not f.active and not f.player.control_enabled , "Player defeat ends combat without a restart button")
	check(not f.result_label.visible and current_scene.boss_retrying, "Defeat fades directly to retry without a result banner")
	await scene_changed
	check(current_scene.boss_retry_entry and current_scene.flow_cover.color.a == 1.0 and not current_scene.player.control_enabled, "Retry arena loads behind an opaque fade with movement held")
	await frames(35)
	f = current_scene.boss_fight
	check(f.active and f.player.control_enabled and f.phase == 1 and f.player_health == 24 and f.boss.health == 20, "Automatic retry fades back into a fresh boss fight")
	check(current_scene.tutorial_hud.tome.visible and not current_scene.tutorial_hud.book.visible and not paused, "Retry keeps the guide available without replaying the tutorial")
	f.player.position = f.ground_point(f.arena_left + 38)
	f.boss.position = f.ground_point(f.arena_left + 100)
	f.guard_waves_cleared = 2
	f.boss.health = 8
	f.begin_phase_two()
	await frames(110)
	check(absf(f.player.position.x - f.boss.position.x) >= 350, "Phase transition makes extra room even when Vikram is already against a wall")
	check(f.player.position.x > f.arena_left and f.boss.position.x < f.arena_right, "Wall fallback keeps both actors within arena bounds")
	print("JUNGLE BOSS CHECKS: %d failure(s)" % failures)
	current_scene.queue_free()
	await frames(2)
	quit(1 if failures else 0)

