extends SceneTree
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func run() -> void:
	var level = load("res://Levels/desert_level.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	var herd = level.ending
	check(herd.vocal_cows.size() == 2, "only two cows are vocal")
	herd.moo_delay = 0.0
	herd._process(1.0)
	check(not herd.moo_sound.playing, "tutorial pause prevents moo")
	level.tutorial._finish_closing()
	level.player.global_position = herd.vocal_cows[0].global_position
	herd._process(1.0)
	check(not herd.moo_sound.playing, "riding near cage cannot trigger cows")
	level.player.mounted = false
	level.player.parked_horse_feet = level.player.global_position
	level.player.trapped_horse = AnimatedSprite2D.new()
	level.add_child(level.player.trapped_horse)
	herd._process(1.0)
	check(not herd.moo_sound.playing, "dismounting alone does not trigger cows")
	level.player.parked_horse_feet = level.player.global_position - Vector2(24, -16)
	herd.moo_delay = 0.0
	herd._process(1.0)
	check(not herd.moo_sound.playing, "dismounting elsewhere and gaining height does not unlock moo")
	level.player.parked_horse_feet = level.get_node("FarWater").global_position - Vector2(24, 0)
	herd._process(1.0)
	check(herd.moo_sound.playing and herd.moo_cursor == 1, "nearby cow moos")
	var cooldown: float = herd.moo_delay
	herd._process(20.0)
	check(herd.moo_cursor == 1 and herd.moo_delay == cooldown, "no second moo overlaps the active voice")
	herd.moo_sound.stop()
	herd._process(0.1)
	check(not herd.moo_sound.playing and herd.moo_delay >= 4.9, "quiet gap prevents immediate replay")
	level.player.global_position = herd.vocal_cows[1].global_position
	herd.moo_delay = 0.0
	herd._process(0.1)
	check(herd.moo_sound.playing and herd.moo_cursor == 0, "second selected cow takes next turn")
	herd._complete()
	check(not herd.moo_sound.playing, "completion stops the moo")
	level.queue_free()
	await process_frame
	print("CATTLE MOO: %d failures" % failures)
	quit(failures)
