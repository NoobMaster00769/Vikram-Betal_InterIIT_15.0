extends SceneTree
## Run with the Compatibility renderer to check both book presentations.
const INTRO := "res://scenes/intro/IntroSequence.tscn"
const FOREST := "res://Levels/vikram_main_level.tscn"
const ARENA := "res://scenes/levels/JungleBossTest.tscn"
const MENU := "res://scenes/menu/MainMenu.tscn"
const HUD := preload("res://scripts/level/tutorial_book_hud.gd")
const OUTPUT := "res://output/story_bookends/"

var errors := 0
var opening_frames := 0
var closing_frames := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok:
		errors += 1
	return ok

func wait_until(condition: Callable, seconds: float = 8.0) -> bool:
	var time := 0.0
	while time < seconds:
		if condition.call():
			return true
		await process_frame
		time += root.get_process_delta_time()
	return false

func proof(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and image.save_png(OUTPUT + label + ".png") == OK, label + " frame saved")

func record_bookends() -> void:
	if current_scene == null:
		return
	if current_scene.has_node("OpeningStoryBook"):
		root.get_texture().get_image().save_jpg(OUTPUT + "opening_%03d.jpg" % opening_frames, 0.93)
		opening_frames += 1
	elif current_scene.has_node("ClosingStoryBook"):
		root.get_texture().get_image().save_jpg(OUTPUT + "closing_%03d.jpg" % closing_frames, 0.93)
		closing_frames += 1

func verify_opening() -> void:
	change_scene_to_file(INTRO)
	await scene_changed
	current_scene.finish()
	if not check(await wait_until(func(): return current_scene != null and current_scene.scene_file_path == FOREST),
		"The opening cinematic hands off to the starting bank"):
		return
	var forest := current_scene
	var book := forest.get_node_or_null("OpeningStoryBook")
	if not check(book != null and paused and not forest.tutorial_hud.book.visible,
		"The illustrated book holds the spawn before the starting guide"):
		return
	var page: Control = book.get_child(0)
	check(page.tome_cover.visible and page.tome_cover.texture == HUD.TOME,
		"The opening cover uses the exact HUD tome art")
	check(forest.player.position.is_equal_approx(forest.player.spawn_point) and not forest.travel_health_bar.visible,
		"The opening samples a clean view of Vikram at the spawn point")
	await create_timer(0.16).timeout
	await proof("opening_cover")
	if not check(await wait_until(func(): return page.reveal._drawing), "The quill draws the live spawn portrait"):
		return
	await create_timer(0.65).timeout
	await proof("opening_drawing")
	if not check(await wait_until(func(): return page.retry_phase == page.RetryPhase.BRUSH),
		"The opening uses the Retry brush reveal"):
		return
	check(page.reveal._respawn.get_shader_parameter("screen_mapping") == 1.0
		and is_zero_approx(page.reveal.get_global_transform_with_canvas().get_rotation()),
		"The framed illustration straightens and aligns with the live spawn")
	await create_timer(0.5).timeout
	await proof("opening_brush")
	check(await wait_until(func(): return not forest.has_node("OpeningStoryBook") and forest.tutorial_hud.book.visible),
		"The starting guide opens after the spawn reveal")
	forest.tutorial_hud.book.close_book()
	check(await wait_until(func(): return not paused and forest.travel_health_bar.visible and forest.player.control_enabled),
		"Closing the guide returns normal control and HUD")

func verify_ending() -> void:
	change_scene_to_file(ARENA)
	await scene_changed
	await process_frame
	var arena := current_scene
	var fight: Node2D = arena.boss_fight
	arena.player.global_position.x = fight.boss.global_position.x - 48.0
	fight.guard_waves_cleared = 2
	fight.boss.take_damage(100)
	if not check(await wait_until(func(): return arena._victory_photo != null),
		"Victory captures the battle scene before the boss disappears"):
		return
	var photo: RefCounted = arena._victory_photo
	check(is_instance_valid(fight.boss) and not fight.hud.visible and photo.book_rect.has_area(),
		"The photo includes the fallen boss with the battle HUD hidden")
	photo.texture.get_image().save_png(OUTPUT + "victory_source.png")
	if not check(await wait_until(func(): return is_instance_valid(arena.ending_player) and arena.ending_player.playing),
		"The existing victory cinematic follows the portrait capture"):
		return
	arena.ending_player.renderer.finish()
	if not check(await wait_until(func(): return arena.has_node("ClosingStoryBook")),
		"Credits wait for the book after the victory cinematic"):
		return
	var book := arena.get_node("ClosingStoryBook")
	var page: Control = book.get_child(0)
	check(paused and not arena.ending_player.playing and page.reveal.frame == photo,
		"The book draws the saved victory frame while the arena stays paused")
	await create_timer(0.78).timeout
	await proof("victory_drawing")
	if not check(await wait_until(func(): return is_instance_valid(page) and page.tome_cover.visible and not page.book.visible),
		"The ending shuts the illustrated book before credits"):
		return
	check(page.tome_cover.texture == HUD.TOME and not arena.ending_player.playing,
		"The closed book matches the HUD icon")
	await proof("victory_cover")
	if not check(await wait_until(func(): return arena.ending_player.sequence_id == "credits" and arena.ending_player.playing),
		"The credits roll once the cover has closed"):
		return
	check(paused and not is_instance_valid(book), "Credits inherit the pause without exposing the arena")
	arena.ending_player.renderer.finish()
	check(await wait_until(func(): return current_scene != null and current_scene.scene_file_path == MENU and not paused),
		"Completing the credits returns to the menu")

func run() -> void:
	if not check(DisplayServer.get_name() != "headless", "A rendering window is available"):
		quit(1)
		return
	create_timer(50.0).timeout.connect(func():
		push_error("Story bookends timed out")
		quit(1)
	)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	root.get_node("Preferences").values.reduced_motion = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	if "--record" in OS.get_cmdline_user_args():
		RenderingServer.frame_post_draw.connect(record_bookends)
	await verify_opening()
	await verify_ending()
	print("STORY BOOKENDS: %d failure(s)" % errors)
	quit(1 if errors else 0)
