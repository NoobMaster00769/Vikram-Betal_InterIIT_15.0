extends SceneTree
var failures: int = 0
var signals_seen: Array[String] = []
const Player = preload("res://scenes/cutscene/CutscenePlayer.tscn")
const Flow = preload("res://scripts/finale/finale_flow.gd")

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func wait_seconds(seconds: float) -> void:
	await create_timer(seconds,true).timeout

func run_checks() -> void:
	var p: CanvasLayer = Player.instantiate()
	root.add_child(p)
	p.cue_emitted.connect(func(cue: String) -> void: signals_seen.append(cue))
	p.sequence_finished.connect(func(id: String) -> void: signals_seen.append(id))
	p.play("res://data/boss_defeat.json",{"test":true})
	check(paused and p.renderer.start_data.test,"Optional start data accepted while acquiring pause")
	var r: Node2D = p.renderer
	var font: Font = r.subtitle.get_theme_font("normal_font")
	check(font.has_char(0x101) and font.has_char(0x15b) and font.has_char(0x2013),"Subtitle font supports macrons, accents and en dash")
	r.set_process(false)
	check(r.hit_stop.remaining > 0,"Defeat begins with hit stop")
	for index: int in range(4):
		r.load_scene(index)
		check(not r.builder.records.is_empty(),"Scene %d builds" % (index+1))
		for record: Dictionary in r.builder.records:
			check(record.sprite != null,"Texture loaded: "+str(record.node.name))
		if index == 0:
			r.elapsed = 7.1
			r.update_visuals(0)
			var dissolve_seen: bool = false
			for record: Dictionary in r.builder.records:
				if record.data.has("dissolve"):
					dissolve_seen = float(record.sprite.material.get_shader_parameter("dissolve_progress")) > .4
			check(dissolve_seen,"Tantrik silhouette dissolves during backfire")
			check(r.builder.cracks.size() == 2 and r.builder.ashes.size() == 1,"Ground cracks, character cracks and ash are built")
		if index == 1:
			r.elapsed = 6.2
			r.update_visuals(0)
			for record: Dictionary in r.builder.records:
				if str(record.node.name) == "d_betal_free":
					check(record.node.position.distance_to(Vector2(.8*1920-960,.5*1080-540)) < 10,"Content keyframes use absolute anchors")
		if index == 2:
			for record: Dictionary in r.builder.records:
				if str(record.node.name).begins_with("s06"):
					var bounds: Rect2 = r.builder.bounds_cache[record.data.path]
					check(bounds.size.x*record.sprite.scale.x <= 560.1 and bounds.size.y*record.sprite.scale.y <= 300.1,"Tale fits its content box")
		if index == 3:
			check(str(r.scene_data.text[0].text) == "Katha Chakra" and str(r.scene_data.text[1].text) == "A world in every tale","Ending shows the game title and tagline")
	r.finish()
	await wait_seconds(2.1)
	check(signals_seen == ["music_victory","boss_defeat"],"Required victory cue precedes finish when skipping")
	check(not paused,"Defeat completion restores pause")
	signals_seen.clear()
	var flow: Node = Flow.new()
	flow.cutscene_player = p
	root.add_child(flow)
	var completions: Array[int] = []
	flow.game_complete.connect(func() -> void: completions.append(1))
	flow.on_boss_defeated()
	p.renderer.finish()
	await wait_seconds(2.1)
	check(p.sequence_id == "credits" and p.playing and paused,"Defeat chains directly into paused credits")
	check(p.renderer.credit_roll != null and p.renderer.credit_roll.get_child_count() == 10,"Credits retain story blocks and attribute all replacement music")
	var before: float = p.renderer.credit_roll.position.y
	p.renderer.elapsed = 10
	p.renderer.update_visuals(0)
	check(p.renderer.credit_roll.position.y < before,"Credits scroll upward")
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	await wait_seconds(2.6)
	key.pressed = false
	Input.parse_input_event(key)
	check(completions.size() == 1 and not paused,"Hold-to-skip credits emits game_complete exactly once")
	check(signals_seen == ["music_victory","boss_defeat","credits_complete","credits"],"Both sequences preserve cue and completion order")
	flow.queue_free()
	p.queue_free()
	await process_frame
	change_scene_to_file("res://scenes/levels/JungleBossTest.tscn")
	await scene_changed
	await wait_seconds(.05)
	var level: Node2D = current_scene
	var fight: Node2D = level.boss_fight
	fight.guard_waves_cleared = 2
	fight.boss.take_damage(100)
	check(fight.victory_pending and not level.ending_started and not fight.result_label.visible,"Winning holds the arena for the death presentation")
	check(not level.player.control_enabled and not fight.active,"Victory stops combat before the cinematic fade")
	await wait_seconds(.85)
	check(not level.ending_started and is_instance_valid(fight.boss), "Boss collapse stays visible before the cinematic")
	var victory_deadline := 12.0
	while not level.ending_started and victory_deadline > 0.0:
		await wait_seconds(.1)
		victory_deadline -= .1
	check(level.ending_started and fight.victory_elapsed >= fight.VICTORY_MINIMUM_SECONDS and fight.victory_release, "Collapse, victory release and aftermath complete before the ending fade")
	await wait_seconds(.85)
	check(level.ending_player.playing and level.ending_player.sequence_id == "boss_defeat","Boss victory fade opens the ending")
	level.ending_player.renderer.finish()
	await wait_seconds(2.1)
	check(level.ending_player.sequence_id == "credits","Actual boss victory chains to credits")
	level.ending_player.renderer.finish()
	await wait_seconds(2.1)
	check(current_scene.scene_file_path == "res://scenes/menu/MainMenu.tscn" and not paused,"Completed ending returns to the menu")
	current_scene.queue_free()
	await process_frame
	print("ENDING CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
