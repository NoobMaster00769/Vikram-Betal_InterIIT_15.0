extends SceneTree
var failures: int = 0
const PLAYER = preload("res://scenes/cutscene/CutscenePlayer.tscn")

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ")+label)
	if not ok: failures += 1

func run_checks() -> void:
	var p: CanvasLayer = PLAYER.instantiate()
	root.add_child(p)
	for name: String in ["pabuji_intro","marvi_intro","nachiketa_intro","nachiketa_mid","betal_reveal","bow_trap","boss_defeat","credits"]:
		p.play("res://data/"+name+".json")
		var r: Node2D = p.renderer
		check(r.score != null and r.score.voices.size() == 2,name+" loads its edited soundtrack")
		for i: int in range(r.scenes.size()):
			r.load_scene(i)
			check(is_equal_approx(r.score.last_marker,float(r.scene_data.score_time)),name+" scene "+str(i+1)+" seeks to its authored musical marker")
			var stream: AudioStream = r.score.voices[0].stream
			var duration: float = float(r.scene_data.get("finish_at",r.scene_data.get("advance_at",r.scene_data.duration)))
			check(stream.get_length() >= float(r.scene_data.score_time)+duration,name+" music covers the complete shot")
			check(r.score.fade_in >= .8 and r.score.crossfade >= .4,name+" uses gradual music fades")
		p.stop()
		await process_frame
	p.play("res://data/boss_defeat.json")
	var r: Node2D = p.renderer
	r.load_scene(0)
	check(not r.score.voices[r.score.current].stream_paused,"Hit stop keeps the musical phrase continuous")
	r._process(.31)
	check(not r.score.voices[r.score.current].stream_paused,"Music resumes after hit stop")
	r.load_scene(3)
	var original_score: Node = r.score
	var original_voice: int = original_score.current
	p.sequence_finished.connect(func(id: String) -> void:
		if id == "boss_defeat": p.play("res://data/credits.json")
	)
	r.finish()
	await create_timer(.75,true).timeout
	check(p.sequence_id == "credits" and p.renderer.score == original_score,"Ending and credits reuse the same live music player")
	check(p.renderer.score.current == original_voice,"Credits never seek or crossfade away from the ending's live phrase")
	check(not p.renderer.score.keep_playing,"Credits release the continuous score at completion")
	var music: Node = p.renderer.score
	p.stop()
	for voice: AudioStreamPlayer in music.voices:
		check(not voice.playing,"Stopping a cutscene stops every score voice")
	p.queue_free()
	await process_frame
	# Let the audio mixing thread release stopped Ogg playback during fast headless runs.
	OS.delay_msec(100)
	await process_frame
	print("CUTSCENE MUSIC CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
