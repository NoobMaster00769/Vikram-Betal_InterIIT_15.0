extends SceneTree
var failures: int = 0
const TEST_ARENA := "res://scenes/levels/JungleBossTest.tscn"
const STORY_ARENA := "res://scenes/levels/JungleBossArena.tscn"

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

func wait_for_opening_hidden(fight: Node) -> bool:
	for tick in 120:
		if is_instance_valid(fight.special) and fight.special.state == "hidden":
			return true
		await frames(1)
	check(false, "Opening vanish reaches the hidden state within the timeout")
	return false

func wait_for_beat(fight: Node, time: float) -> void:
	for tick in 450:
		if not fight.transitioning or fight.transition_elapsed >= time:
			return
		await frames(1)
	check(false, "Transition reaches %.2f seconds within the timeout" % time)

func start_opening(fight: Node, near_right_wall: bool) -> void:
	var wall: float = fight.arena_right if near_right_wall else fight.arena_left
	var inward := -1.0 if near_right_wall else 1.0
	fight.player.position = fight.ground_point(wall + inward * 38.0)
	fight.boss.position = fight.ground_point(wall + inward * 100.0)
	fight.guard_waves_cleared = 2
	fight.boss.health = 8
	fight.begin_phase_two()

func check_handoff_view(level: Node, label: String) -> void:
	var fight: Node = level.boss_fight
	var at: Vector2 = fight.special.landing_point
	var view := Rect2(root.get_visible_rect().position, root.get_visible_rect().size)
	var camera_transform: Transform2D = level.get_canvas_transform()
	var room_to_dodge := at + Vector2(90.0 * signf((fight.arena_left + fight.arena_right) * 0.5 - at.x), 0.0)
	check(fight.transition_camera_blend == 0.0 and level.camera.offset == Vector2.ZERO
		and view.has_point(camera_transform * (level.player.global_position + Vector2(0, -26)))
		and (camera_transform * Vector2(level.left_edge, at.y)).x < view.position.x
		and view.has_point(camera_transform * Vector2(maxf(at.x - fight.special.LANDING_REACH, level.camera.limit_left + 5.0), at.y - 8.0))
		and view.has_point(camera_transform * (at + Vector2(fight.special.LANDING_REACH, -8)))
		and view.has_point(camera_transform * room_to_dodge), label)

func press_f3() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_F3
	key.physical_keycode = KEY_F3
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)

func check_debug_shortcut_at_startup() -> void:
	var startup: String = ProjectSettings.get_setting("application/run/main_scene")
	change_scene_to_file(startup)
	await scene_changed
	await press_f3()
	await frames(8)
	if OS.is_debug_build():
		check(current_scene.scene_file_path == TEST_ARENA and current_scene.boss_fight.active
			and current_scene.player.control_enabled, "F3 skips directly from startup to phase one in a debug game")
	else:
		check(current_scene.scene_file_path != TEST_ARENA, "F3 leaves the release game's normal startup in place")

func check_production_opening() -> void:
	change_scene_to_file(STORY_ARENA)
	await scene_changed
	var level: Node = current_scene
	var f: Node = level.boss_fight
	var arrival := level.get_node("CutscenePlayer")
	arrival.renderer.finish()
	for tick in 180:
		if is_instance_valid(level.tutorial_hud) and level.tutorial_hud.book.visible:
			break
		await frames(1)
	if not is_instance_valid(level.tutorial_hud):
		check(false, "Production arrival reaches the combat guide")
		return
	level.tutorial_hud.book.close_book()
	for tick in 180:
		if f.active:
			break
		await frames(1)
	check(f.active and level.player.control_enabled, "The production arena starts combat after the introduction")
	var p: CharacterBody2D = level.player
	var wide_zoom: Vector2 = level.camera.zoom
	var wide_center: Vector2 = level.camera.get_screen_center_position()
	var fx: Node = f.entrance_fx
	var effect_mixer: Node = level.get_node("AudioSettings")
	start_opening(f, true)
	await wait_for_beat(f, 2.60)
	check(f.transition_camera_blend > 0.0 and absf(level.camera.get_screen_center_position().x - wide_center.x) < 1.0,
		"The ritual begins without shifting the arena off center")
	var bus := AudioServer.get_bus_index(fx.thunder.bus)
	check(fx.thunder.playing and bus >= 0 and str(fx.thunder.bus).ends_with("_thunder"), "Arena thunder starts during the pan on the scene mixer")
	var saved_mix: float = effect_mixer.ambience_music_volume_db
	effect_mixer.ambience_music_volume_db = -60.0
	await frames(2)
	check(AudioServer.is_bus_mute(bus), "The ambience mix can mute arena thunder")
	effect_mixer.ambience_music_volume_db = saved_mix
	var master_gain := AudioServer.get_bus_volume_db(0)
	var master_muted := AudioServer.is_bus_mute(0)
	var preferences: Node = root.get_node("Preferences")
	var saved_values: Dictionary = preferences.values.duplicate()
	preferences.values.volume = 50.0
	preferences.values.muted = true
	preferences.apply()
	check(AudioServer.is_bus_mute(0) and is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)),
		"Game volume and mute apply downstream of the thunder bus")
	preferences.values = saved_values
	AudioServer.set_bus_volume_db(0, master_gain)
	AudioServer.set_bus_mute(0, master_muted)
	await wait_for_beat(f, 3.85)
	check(fx.shadow.visible and not fx.hammer.playing, "The ground shadow sweeps in before the hammer")
	await wait_for_beat(f, 4.04)
	check(f.special.state == "entrance" and fx.hammer.playing and fx.impact_age >= 0.0 and not fx.shadow.visible
		and level.camera.zoom.x > wide_zoom.x, "The hammer and close shot land before the charge")
	var art: AnimatedSprite2D = f.special.sprite
	var art_rect := Rect2(-art.sprite_frames.get_frame_texture(art.animation, art.frame).get_size() * 0.5,
		art.sprite_frames.get_frame_texture(art.animation, art.frame).get_size())
	check(root.get_visible_rect().encloses(art.get_global_transform_with_canvas() * art_rect), "The pushed-in camera contains the full Ashtaketu sprite")
	await wait_for_beat(f, 4.13)
	check(fx.leaves.playing and float(fx.background.sway_materials[3].get_shader_parameter("impact_bend")) > 0.0
		and is_zero_approx(fx.background.sway_materials[2].get_shader_parameter("impact_bend")), "Near branches react first with a leaf rustle")
	await wait_for_beat(f, 4.22)
	check(float(fx.background.sway_materials[2].get_shader_parameter("impact_bend")) > 0.0 and not fx.background.storm_birds.visible,
		"Middle branches react before the far birds lift")
	await wait_for_beat(f, 4.48)
	check(fx.wings.playing and fx.background.storm_birds.is_visible_in_tree(), "Wingbeats and birds rise behind nearer trees")
	await wait_for_beat(f, f.PHASE_CHARGE_TIME + 0.24)
	check(f.special.state == "charge" and f.transition_camera_blend < 1.0 and level.camera.zoom.x > wide_zoom.x,
		"The charge starts as the reveal shot pulls back")
	check(absf(level.camera.get_screen_center_position().x - wide_center.x) < 1.0, "The camera stays horizontally centered during pullback")
	var pause_menu: Node = root.get_node("PauseMenu")
	pause_menu.open()
	var held_time: float = f.transition_elapsed
	var held_frame: int = art.frame
	var held_center: Vector2 = level.camera.get_screen_center_position()
	var held_gain: float = fx.thunder.volume_db
	await frames(24)
	check(paused and f.transition_elapsed == held_time and art.frame == held_frame
		and level.camera.get_screen_center_position() == held_center and fx.thunder.volume_db == held_gain and fx.thunder.stream_paused,
		"Pausing the charge freezes the animation, timeline, camera and thunder")
	pause_menu.resume()
	await wait_for_beat(f, f.PHASE_CHARGE_END + 0.60)
	check(is_zero_approx(f.transition_camera_blend) and not p.control_enabled
		and fx.thunder.volume_db < -35.0, "The camera is wide by the jump and thunder fades during the vanish")
	if not await wait_for_opening_hidden(f):
		return
	check_handoff_view(level, "The production handoff frames Vikram, the marked left-wall target and room to dodge")
	check(f.transition_elapsed >= f.PHASE_CHARGE_END + 0.68 and f.transition_elapsed <= f.PHASE_CHARGE_END + 0.76 and not fx.thunder.playing
		and not fx.background.storm_birds.visible and p.control_enabled and f.landing_warning,
		"The authored vanish hands off after the new charge beat and clears the storm")
	var hp: int = f.player_health
	Input.action_press("vikram_right")
	for tick in 80:
		if not f.landing_warning:
			break
		await frames(1)
	Input.action_release("vikram_right")
	check(f.special.hit_done and not f.landing_warning and f.player_health == hp
		and absf(p.position.x - f.special.landing_point.x) > f.special.LANDING_REACH,
		"Moving only after the production warning safely dodges the opening slam")

func check_interrupted_openings() -> void:
	var preferences: Node = root.get_node("Preferences")
	var saved_motion: bool = preferences.values.reduced_motion
	preferences.values.reduced_motion = true
	change_scene_to_file(TEST_ARENA)
	await scene_changed
	await frames(60)
	var level: Node = current_scene
	var f: Node = level.boss_fight
	var fx: Node = f.entrance_fx
	var wide_center: Vector2 = level.camera.get_screen_center_position()
	var wide_zoom: Vector2 = level.camera.zoom
	start_opening(f, false)
	await wait_for_beat(f, 3.90)
	check(fx.shadow.visible and level.camera.zoom == wide_zoom and level.camera.get_screen_center_position().is_equal_approx(wide_center),
		"Reduced motion holds the wide shot and keeps the short silhouette fade")
	await wait_for_beat(f, 4.14)
	check(fx.hammer.playing and fx.thunder.playing and not fx.background.storm_backlight.visible
		and is_zero_approx(fx.background.sway_materials[3].get_shader_parameter("impact_bend")),
		"Reduced motion keeps the audio and skips the moving background effects")
	await wait_for_beat(f, f.PHASE_CHARGE_END + 0.20)
	var target: Vector2 = f.special.landing_point
	f.special.sprite.pause()
	if not await wait_for_opening_hidden(f):
		preferences.values.reduced_motion = saved_motion
		return
	check(f.transition_elapsed < f.PHASE_CHARGE_END + 1.0 and f.landing_warning and f.player.control_enabled
		and f.special.timer >= f.special.HIDDEN_DURATION - 1.0 / 60.0 and f.special.landing_point == target,
		"An interrupted vanish recovers with the original target and full warning interval")
	check_handoff_view(level, "The fallback also restores a wide shot at the left wall")
	preferences.values.reduced_motion = saved_motion
	change_scene_to_file(TEST_ARENA)
	await scene_changed
	await frames(30)
	level = current_scene
	f = level.boss_fight
	start_opening(f, false)
	await wait_for_beat(f, f.PHASE_CHARGE_END + 0.20)
	var old_thunder: AudioStreamPlayer = f.entrance_fx.thunder
	var old_bus := old_thunder.bus
	root.get_node("PauseMenu").open()
	if OS.is_debug_build():
		await press_f3()
	else:
		root.get_node("PauseMenu").resume()
		change_scene_to_file(TEST_ARENA)
	for tick in 90:
		if not is_instance_valid(f):
			break
		await frames(1)
	check(not is_instance_valid(f) and not is_instance_valid(old_thunder) and AudioServer.get_bus_index(old_bus) < 0,
		"Leaving during vanish removes arena effects, audio and its mixer bus")
	var fresh: Node = current_scene.boss_fight
	check(not paused and fresh.active and fresh.phase == 1 and fresh.player.control_enabled
		and fresh.transition_camera_blend == 0 and not fresh.entrance_fx.thunder.playing,
		"F3 in a paused debug game opens a fresh, immediately playable boss fight")

func run_checks() -> void:
	if "--entrance-only" in OS.get_cmdline_user_args():
		await check_debug_shortcut_at_startup()
		await check_production_opening()
		await check_interrupted_openings()
		print("ASHTAKETU ENTRANCE CHECKS: %d failure(s)" % failures)
		quit(1 if failures else 0)
		return
	change_scene_to_file("res://scenes/levels/JungleBossTest.tscn")
	await scene_changed
	await frames(30)
	var level: Node = current_scene
	var f: Node = level.boss_fight
	var p: CharacterBody2D = level.player
	var sword: Sprite2D = level.get_node("BG L1/ArenaSword")
	check(absf((sword.get_global_transform_with_canvas().origin - root.get_visible_rect().get_center()).x) < 2.0,
		"The sword is centered in the opening wide shot")
	var b: CharacterBody2D = f.boss
	var original_boss_position := b.position
	var original_boss_facing: float = b.facing
	for side: float in [-1.0, 1.0]:
		var boundary: float = f.arena_left if side < 0.0 else f.arena_right
		b.position.x = boundary - side * b.radius
		b.facing = side
		b._align_art()
		var sprite: AnimatedSprite2D = b.sprite
		var frame_size := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
		var sprite_rect := sprite.get_global_transform_with_canvas() * Rect2(-frame_size * 0.5, frame_size)
		check(sprite_rect.position.x >= root.get_visible_rect().position.x and sprite_rect.end.x <= root.get_visible_rect().end.x,
			"The boss's full sprite fits at wall %s" % side)
	b.position = original_boss_position
	b.facing = original_boss_facing
	b._align_art()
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
	p.invulnerability = 0
	check(f.phase == 2 and f.transitioning and not is_instance_valid(f.special), "Half health begins a phase transition before revealing the special summon")
	check(not p.control_enabled and not f.entrance_name.visible and f.entrance_cover.color.a == 0, "Transition starts with a clear view and no premature title or blackout")
	var transition_hp: int = f.player_health
	await frames(45)
	check(not f.transition_push_started and f.entrance_cover.color.a == 0, "The summoner visibly winds up before the shove, with no screen dimming")
	await frames(60)
	check(f.entrance_cover.color.a == 0, "Knockback and landing remain completely visible")
	check(f.transition_push_finished and p.position.x < b.position.x and not is_instance_valid(f.special), "Phase attack separates Vikram and the summoner before Ashtaketu appears")
	check(absf(p.position.x - (f.arena_left + 44.0)) < 2.0 and absf(b.position.x - (f.arena_right - 64.0)) < 2.0, "The phase strike stages Vikram left and the summoner right")
	check(f.player_health == transition_hp and p.position.x > f.arena_left and p.position.x < f.arena_right, "Transition knockback stays inside the arena without unavoidable damage")
	await frames(35)
	check(f.transition_ritual_started and f.entrance_cover.color.a > 0 and f.entrance_cover.color.a < 0.18 and not is_instance_valid(f.special), "The summoning buildup fades in gently before the reveal")
	await frames(45)
	check(is_instance_valid(f.special) and f.special.state == "entrance" and f.special.collision_layer == 0, "Ashtaketu emerges gradually before becoming an active combatant")
	check(is_equal_approx(f.special.position.x, (f.arena_left + f.arena_right) * 0.5), "Ashtaketu emerges at the exact arena midpoint")
	check(f.special.sprite.animation == &"vanish" and f.special.art_offset == Vector2.ZERO, "Ashtaketu materializes using her authored animation without sliding out of the floor")
	await frames(80)
	check(f.entrance_name.visible and f.entrance_name.modulate.a > 0.9, "The phase title appears after Ashtaketu arrives")
	check(f.special.state == "entrance" and is_equal_approx(f.transition_camera_blend, 1.0), "Ashtaketu gets a close reveal beat before charging")
	await wait_for_beat(f, f.PHASE_CHARGE_TIME + 0.24)
	check(f.special.state == "charge" and f.special.sprite.animation == &"charge" and p.hurt_motion == 0,
		"The opening charge starts during the pullback without repelling the locked player")
	await wait_for_beat(f, f.PHASE_CHARGE_END + 0.20)
	check(f.special.state == "vanishing" and f.transitioning and not p.control_enabled and not f.landing_warning,
		"Vikram stays locked through the jump and the warning is withheld")
	var locked_target: Vector2 = f.special.landing_point
	if not await wait_for_opening_hidden(f):
		quit(1)
		return
	check(not f.transitioning and p.control_enabled and f.landing_warning and f.special.collision_layer == 0 and not f.special.sprite.visible,
		"Full vanish hides Ashtaketu, shows the warning and restores control together")
	check(is_equal_approx(level.get_node("ForestBackground").sway_materials[0].get_shader_parameter("ritual_tint"), 1.0), "The red forest persists after the summon vanishes")
	check(is_equal_approx(f.special.timer, f.special.HIDDEN_DURATION) and f.special.landing_point == locked_target,
		"The locked target receives the full hidden warning interval")
	check_handoff_view(level, "The test arena returns to wide combat framing on the handoff tick")
	while f.special.state in ["hidden", "landing"] and f.landing_warning:
		await frames(1)
	check(f.special.state == "landing" and f.special.sprite.frame >= 4 and f.player_health == transition_hp - 2,
		"A stationary Vikram takes the opening slam on its contact frame")
	check(f.special.global_position.is_equal_approx(locked_target), "Ashtaketu lands directly on the marked spot even if Vikram stays there")
	f.player_health = transition_hp
	await frames(90)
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
	var scenery_material: ShaderMaterial = level.get_node("ForestBackground").sway_materials[0]
	check(scenery_material.get_shader_parameter("ritual_tint") == 1.0, "The forest stays red through the final blow")
	await frames(75)
	check(not current_scene.ending_started and is_instance_valid(b), "Death animation remains visible before the ending")
	var saw_forest_fade := false
	for i in 60:
		if current_scene.ending_started:
			break
		var tint: float = scenery_material.get_shader_parameter("ritual_tint")
		saw_forest_fade = saw_forest_fade or (tint > 0.0 and tint < 1.0)
		await frames(10)
	check(saw_forest_fade and scenery_material.get_shader_parameter("ritual_tint") == 0.0, "Victory gradually restores the green forest before the ending")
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
	start_opening(f, false)
	await wait_for_beat(f, f.PHASE_CHARGE_TIME + 0.25)
	f.player.invulnerability = 0
	f.player.take_damage(24)
	check(not f.active and not f.player.control_enabled and not f.result_label.visible, "Defeat during the charge ends combat without a result banner")
	await frames(2)
	check(not f.transitioning and not f.entrance_fx.thunder.playing and not f.special.special_audio.playing
		and f.transition_camera_blend == 0.0 and f.level.camera.offset == Vector2.ZERO
		and is_zero_approx(f.entrance_fx.background.sway_materials[3].get_shader_parameter("impact_bend")),
		"Defeat during the charge clears the storm, camera override and charge audio")
	var failure_page: Node = root.get_node("FailureController")
	if failure_page.enabled:
		for tick in 420:
			if failure_page.stage == failure_page.Stage.INTERACTIVE:
				break
			await frames(1)
		if failure_page.stage != failure_page.Stage.INTERACTIVE:
			check(false, "Defeat reaches the illustrated retry page")
			quit(1)
			return
		failure_page._page.skip_illustration()
		failure_page._page.retry.pressed.emit()
		for tick in 480:
			if not failure_page.owns_gameplay():
				break
			await frames(1)
	else:
		await scene_changed
		check(current_scene.boss_retry_entry and current_scene.flow_cover.color.a == 1.0 and not current_scene.player.control_enabled,
			"Legacy retry loads behind an opaque fade with movement held")
		await frames(35)
	f = current_scene.boss_fight
	check(f.active and f.player.control_enabled and f.phase == 1 and f.player_health == 24 and f.boss.health == 20,
		"Retry returns to a fresh phase-one fight")
	check(current_scene.tutorial_hud.tome.visible and not current_scene.tutorial_hud.book.visible and not paused, "Retry keeps the guide available without replaying the tutorial")
	start_opening(f, false)
	await frames(110)
	check(is_equal_approx(f.player.position.x, f.arena_left + 44.0) and is_equal_approx(f.boss.position.x, f.arena_right - 64.0),
		"Phase transition moves both characters to their corner marks even when Vikram starts against a wall")
	check(f.player.position.x > f.arena_left and f.boss.position.x < f.arena_right, "Wall fallback keeps both actors within arena bounds")
	print("JUNGLE BOSS CHECKS: %d failure(s)" % failures)
	current_scene.queue_free()
	await frames(2)
	quit(1 if failures else 0)

