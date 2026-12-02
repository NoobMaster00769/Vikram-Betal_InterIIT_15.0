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
		for i: int in range(intro.scenes.size()):
			if str(intro.scenes[i].get("id", "")) != "S6": continue
			intro.load_scene(i)
			var montage_voice: int = intro.score.current
			intro.elapsed = .16
			intro.update_visuals(0)
			check(intro.shot.modulate.a > 0 and intro.shot.modulate.a < 1, name + " eases into each montage portrait")
			intro.load_cut(1)
			intro.elapsed = intro.cut_start + .6
			intro.update_visuals(0)
			check(is_equal_approx(intro.shot.modulate.a, 1.0), name + " reveals the next portrait fully after its fade")
			check(intro.score.current == montage_voice, name + " montage panels never restart the music")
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
	var overlay: Node = Node.new()
	root.add_child(overlay)
	var tail: Node = Score.new()
	overlay.add_child(tail)
	tail.configure({"path": "res://assets/audio/mixed/bow_trap.ogg"})
	tail.sync_scene(0.0)
	await create_timer(.25).timeout
	tail.release_tail(.5)
	overlay.queue_free()
	await process_frame
	check(is_instance_valid(tail) and tail.voices[tail.current].playing, "Removing the trap overlay preserves its fading musical tail")
	await create_timer(.7).timeout
	check(not is_instance_valid(tail), "The released music tail removes itself after fading")
	print("SCORE CONTINUITY CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
