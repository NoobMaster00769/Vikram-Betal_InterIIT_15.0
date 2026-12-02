extends SceneTree

const Score = preload("res://scripts/intro/intro_score_player.gd")
const Intro = preload("res://scripts/intro/intro_sequence.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func run_checks() -> void:
	for name: String in ["intro_opening", "intro_sequence", "betal_tree_encounter"]:
		var intro: Node2D = Intro.new()
		intro.autoplay = false
		intro.next_scene_path = ""
		intro.sequence_path = "res://data/" + name + ".json"
		root.add_child(intro)
		intro.start()
		var voice: int = intro.score.current
		intro.load_scene(1)
		check(intro.score.current == voice, name + " keeps music continuous through a normal shot change")
		intro.stop()
		intro.queue_free()
		await process_frame
	var score: Node = Score.new()
	root.add_child(score)
	score.configure({"path": "res://assets/audio/mixed/nachiketa_intro.ogg", "fade_in": 1.5})
	score.sync_scene(0.0)
	await create_timer(.3).timeout
	var original: int = score.current
	var position: float = score.voices[original].get_playback_position()
	score.sync_scene(20.0, true)
	check(score.current == original, "A delayed sequential shot never replaces the live music voice")
	check(score.voices[original].get_playback_position() >= position, "Reading time never rewinds the score")
	score.sync_scene(30.0)
	check(score.current != original, "An explicit scene jump crossfades to its marker")
	await create_timer(1.4).timeout
	check(not score.voices[original].playing, "The outgoing jump voice stops after its fade")
	check(is_equal_approx(score.voices[score.current].volume_linear, db_to_linear(score.target_db)), "A jump restores the intended level")
	score.fade_out(.5)
	await create_timer(.65).timeout
	check(not score.voices[0].playing and not score.voices[1].playing, "Fading out stops both score voices")
	score.stop()
	score.queue_free()
	await process_frame
	print("SCORE CONTINUITY CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
