extends CanvasLayer
## Serializes failure across level instances. Existing level resets stay in their owners.
signal stage_changed(stage: int)

enum Result { EXISTING_FLOW, ACCEPTED, ALREADY_HANDLED }
enum Stage { IDLE, PREPARING, CAPTURING, HOLDING, PRESENTING, INTERACTIVE, RESOLVING, ERROR, CLEANUP }

const Request := preload("res://scripts/ui/failure_request.gd")
const Snapshot := preload("res://scripts/ui/failure_snapshot.gd")
const PAGE := preload("res://scenes/ui/FailurePage.tscn")
const NAVIGATION := preload("res://scripts/menu/journey_navigation.gd")
const DEATH_HOLD_SECONDS := 1.0
const DEATH_SCENE_SECONDS := 2.0
const DEATH_MUSIC := preload("res://assets/audio/intro/forest_story_bed.ogg")
var _death_music: AudioStreamPlayer
var _death_music_fade: Tween
const CAPTURE_LIMIT_MS := 400
const RECOVERY_LIMIT_MS := 6000

var stage := Stage.IDLE
var active: Request
var enabled := true
var _page: Control
var _next_id := 0
var _attempt := 1
var _owns_pause := false
var _previous_pause := false
var _hidden: Array[WeakRef] = []
var _hud_fades: Dictionary = {}
var _process_modes: Dictionary = {}
var _capture_callback := Callable()
var _destination_callback := Callable()
var _destination_ready := false
var _frame_ready := false
var _waiting_for_match := false
var _was_renderable := false
var _destination_deadline := 0
var _deadline := 0
var _death_hold_left := 0.0
var _death_started := false
var _death_sprite: AnimatedSprite2D
var _death_sprite_mode: Node.ProcessMode
var _death_motion: Tween
var _held_frame: Snapshot.Frame
var _candidate_callback := Callable()
var _candidate: Snapshot.Frame
var _candidate_actor := 0
var _candidate_attempt := 0
var _candidate_scene := 0
var _candidate_tried := false
var _candidate_queued_msec := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 105
	get_viewport().size_changed.connect(_destination_resized)
	enabled = bool(ProjectSettings.get_setting("gameplay/illustrated_failure/enabled", true))
	if OS.is_debug_build() and "--legacy-failure-flow" in OS.get_cmdline_user_args():
		enabled = false

func owns_gameplay() -> bool:
	return active != null

func request(origin: Node, kind: StringName, actor: Node2D, character: StringName,
		recover: Callable, prepare: Callable = Callable(), is_fall: bool = false,
		play_death: Callable = Callable(), book_pose_frame: int = -1) -> Result:
	if not enabled or origin != get_tree().current_scene:
		return Result.EXISTING_FLOW
	if active != null or get_tree().paused:
		# Physics and modal callbacks revalidate on their next live tick.
		return Result.ALREADY_HANDLED
	_page = PAGE.instantiate() as Control
	if _page == null:
		return Result.EXISTING_FLOW
	_next_id += 1
	active = Request.new()
	active.id = _next_id
	active.attempt = _attempt
	active.origin = weakref(origin)
	active.origin_id = origin.get_instance_id()
	active.subject = weakref(actor)
	active.kind = kind
	active.character = character
	active.is_fall = is_fall
	active.recover = recover
	active.prepare = prepare
	active.play_death = play_death
	active.book_pose_frame = book_pose_frame
	active.message = kind
	active.activated_msec = Time.get_ticks_msec()
	_set_stage(Stage.PREPARING)
	_begin.call_deferred(active.id, active.attempt)
	return Result.ACCEPTED

func observe_fall(origin: Node, actor: CharacterBody2D) -> void:
	if not enabled or active != null or get_tree().paused or origin != get_tree().current_scene:
		return
	if actor.is_on_floor():
		_clear_candidate()
		return
	if actor.velocity.y <= 0.0 or not _can_render():
		return
	if not _candidate_matches(origin, actor):
		_clear_candidate()
		_candidate_scene = origin.get_instance_id()
		_candidate_actor = actor.get_instance_id()
		_candidate_attempt = _attempt
	var view := actor.get_viewport()
	var at := Snapshot.subject_point(actor)
	var fraction := (at.y - view.get_visible_rect().position.y) / view.get_visible_rect().size.y
	if _candidate_tried or _candidate_callback.is_valid() or fraction < 0.79 or not Snapshot.readable(view, at):
		return
	_candidate_callback = _record_candidate.bind(weakref(origin), weakref(actor), _attempt)
	_candidate_queued_msec = Time.get_ticks_msec()
	RenderingServer.frame_post_draw.connect(_candidate_callback, CONNECT_ONE_SHOT)

func discard_fall(actor: Node2D) -> void:
	if _candidate_actor == actor.get_instance_id():
		_clear_candidate()

func _record_candidate(origin_ref: WeakRef, actor_ref: WeakRef, attempt: int) -> void:
	_candidate_callback = Callable()
	var origin: Node = origin_ref.get_ref()
	var actor: CharacterBody2D = actor_ref.get_ref()
	if not is_instance_valid(actor) or origin != get_tree().current_scene or active != null or get_tree().paused:
		return
	if actor.is_on_floor() or attempt != _attempt or not _candidate_matches(origin, actor):
		return
	var view := actor.get_viewport()
	var subject := Snapshot.subject_point(actor)
	var crop := Snapshot.hud_free_crop(get_tree(), view, subject)
	if Snapshot.readable(view, subject) and crop.has_area():
		_candidate_tried = true
		var started := Time.get_ticks_usec()
		_candidate = Snapshot.read(view, crop, subject)
		if OS.is_debug_build():
			print_verbose("Fall candidate attempt=%d scene=%d readback_ms=%.2f" % [
				_attempt, _candidate_scene, (Time.get_ticks_usec() - started) / 1000.0,
			])

func _begin(id: int, attempt: int) -> void:
	if not _matches(id, attempt) or not _origin_current():
		return
	if active.prepare.is_valid():
		active.prepare.call()
	_previous_pause = get_tree().paused
	_owns_pause = true
	_freeze_always_nodes(active.origin.get_ref())
	get_tree().paused = true
	get_node("/root/InputDevices").dismiss_notice()
	_hide_hud()
	_set_stage(Stage.CAPTURING)
	var actor: Node2D = active.subject.get_ref()
	if not is_instance_valid(actor) or not _can_render():
		_show_page(null, "render unavailable")
		return
	if active.is_fall and not Snapshot.readable(actor.get_viewport(), Snapshot.subject_point(actor)):
		var candidate := _candidate if _candidate_matches(active.origin.get_ref(), actor) else null
		_show_page(candidate, "last visible fall frame" if candidate != null else "offscreen fall")
		return
	if active.book_pose_frame >= 0:
		_start_death(id, attempt)
		if is_instance_valid(_death_sprite):
			_death_sprite.frame_changed.connect(_capture_book_pose)
			_deadline = Time.get_ticks_msec() + int(DEATH_SCENE_SECONDS * 1000) + CAPTURE_LIMIT_MS
			return
	_queue_capture()

func _capture_book_pose() -> void:
	if stage != Stage.CAPTURING:
		_death_sprite.frame_changed.disconnect(_capture_book_pose)
		return
	if _death_sprite.frame >= active.book_pose_frame:
		_death_sprite.frame_changed.disconnect(_capture_book_pose)
		_queue_capture()

func _queue_capture() -> void:
	_capture_callback = _capture.bind(active.id, active.attempt)
	_deadline = Time.get_ticks_msec() + CAPTURE_LIMIT_MS
	RenderingServer.frame_post_draw.connect(_capture_callback, CONNECT_ONE_SHOT)

func _capture(id: int, attempt: int) -> void:
	_capture_callback = Callable()
	if not _matches(id, attempt) or stage != Stage.CAPTURING or not _origin_current():
		return
	var actor: Node2D = active.subject.get_ref()
	if not is_instance_valid(actor):
		_show_page(null, "subject removed")
		return
	var view := actor.get_viewport()
	var started := Time.get_ticks_usec()
	var subject := Snapshot.subject_point(actor)
	var crop := Snapshot.crop_for(view, subject)
	var image := Snapshot.read(view, crop, subject)
	active.capture_msec = (Time.get_ticks_usec() - started) / 1000.0
	_show_page(image, "empty capture" if image == null else "")

func _show_page(frame: Snapshot.Frame, fallback: String) -> void:
	_disconnect_capture()
	_clear_candidate()
	_held_frame = frame
	_restore_live_notices()
	_set_stage(Stage.HOLDING, fallback)
	if not _death_started:
		_start_death.call_deferred(active.id, active.attempt)

func _start_death(id: int, attempt: int) -> void:
	if not _matches(id, attempt) or not _origin_current():
		return
	_death_started = true
	_death_hold_left = DEATH_SCENE_SECONDS if active.play_death.is_valid() else DEATH_HOLD_SECONDS
	if active.play_death.is_valid():
		_death_music = AudioStreamPlayer.new()
		_death_music.stream = DEATH_MUSIC
		_death_music.volume_db = -55.0
		add_child(_death_music, false, Node.INTERNAL_MODE_BACK)
		_death_music.play()
		_death_music_fade = create_tween()
		_death_music_fade.tween_property(_death_music, "volume_db", -20.0, 0.9)
		active.play_death.call()

func play_death_sprite(sprite: AnimatedSprite2D, animation: StringName) -> void:
	# Advance the presentation sprite while the actor and level stay paused.
	_death_sprite = sprite
	_death_sprite_mode = sprite.process_mode
	sprite.process_mode = Node.PROCESS_MODE_ALWAYS
	sprite.speed_scale = 1.0
	sprite.stop()
	sprite.play(animation)

func play_death_drop(actor: Node2D, sprite: AnimatedSprite2D, animation: StringName, distance: float) -> void:
	play_death_sprite(sprite, animation)
	_death_motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_death_motion.tween_property(actor, "global_position:y", actor.global_position.y + distance, 0.85)

func _stop_death() -> void:
	if _death_motion != null:
		_death_motion.kill()
		_death_motion = null
	if is_instance_valid(_death_sprite):
		if _death_sprite.frame_changed.is_connected(_capture_book_pose):
			_death_sprite.frame_changed.disconnect(_capture_book_pose)
		_death_sprite.pause()
		_death_sprite.process_mode = _death_sprite_mode
	_death_sprite = null

func _open_page() -> void:
	_stop_death()
	_set_stage(Stage.PRESENTING)
	add_child(_page)
	_page.opened.connect(func(): _set_stage(Stage.INTERACTIVE), CONNECT_ONE_SHOT)
	_page.retry_chosen.connect(_choose)
	var preferences := get_node("/root/Preferences")
	var use_ink := bool(ProjectSettings.get_setting("gameplay/illustrated_failure/ink", true))
	_page.present(active.message, _held_frame, bool(preferences.values.reduced_motion), use_ink)
	_held_frame = null

func _choose() -> void:
	if stage == Stage.ERROR:
		if get_tree().current_scene == null:
			if NAVIGATION.return_to_menu(get_tree()) == OK:
				_cleanup(&"cancelled")
		else:
			_cleanup(&"cancelled")
			get_node("/root/PauseMenu").open()
		return
	if stage != Stage.INTERACTIVE:
		return
	active.outcome = &"retry"
	if is_instance_valid(_death_music):
		_death_music_fade.kill()
		_death_music_fade = create_tween()
		_death_music_fade.tween_property(_death_music, "volume_db", -55.0, 0.45)
		_death_music_fade.tween_callback(_death_music.stop)
	active.recovery_msec = Time.get_ticks_msec()
	_page.begin_retry()
	_set_stage(Stage.RESOLVING)
	_resolve_after_cover(active.id, active.attempt)

func _resolve_after_cover(id: int, attempt: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not _matches(id, attempt) or stage != Stage.RESOLVING:
		return
	if not _origin_current() or not active.recover.is_valid():
		_recovery_error("missing recovery target")
		return
	# Let the adapter set the recovered HUD state before excluding it from the destination.
	_restore_hud()
	var ready: bool = active.recover.call()
	_hide_hud()
	if not ready:
		_recovery_error("level did not confirm recovery")
	elif active.replacement == null:
		_prepare_destination(get_tree().current_scene)

func replace_scene(arena: Node) -> bool:
	if active == null or stage != Stage.RESOLVING or active.replacement != null or not _origin_current():
		return false
	active.replacement = weakref(arena)
	var result := get_tree().change_scene_to_node(arena)
	if result != OK:
		active.replacement = null
		arena.free()
	return result == OK

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _candidate_callback.is_valid() and now - _candidate_queued_msec >= CAPTURE_LIMIT_MS:
		_clear_candidate()
	if active == null:
		var scene := get_tree().current_scene
		if _candidate_scene != 0 and (scene == null or scene.get_instance_id() != _candidate_scene):
			_clear_candidate()
		return
	if _death_started:
		_death_hold_left = maxf(0.0, _death_hold_left - delta)
	if stage == Stage.RESOLVING:
		_update_recovery(delta, now)
	elif not _origin_current() and stage != Stage.ERROR:
		_cleanup(&"cancelled")
	elif stage == Stage.CAPTURING and (now >= _deadline or (_death_started and _death_hold_left <= 0.0)):
		_show_page(null, "capture deadline")
	elif stage == Stage.HOLDING and _death_started and _death_hold_left <= 0.0:
		_open_page()

func _update_recovery(delta: float, now: int) -> void:
	if active.replacement != null:
		var replacement: Node = active.replacement.get_ref()
		var current := get_tree().current_scene
		if (current != null and current != replacement) or (_destination_ready and current == null):
			_cleanup(&"cancelled")
			return
		if not is_instance_valid(replacement):
			_recovery_error("arena replacement did not become ready")
			return
		if not _destination_ready and replacement == current and replacement.boss_retry_ready:
			_prepare_destination(replacement)
			if stage != Stage.RESOLVING:
				return
	elif not _origin_current():
		_cleanup(&"cancelled")
		return

	if not _destination_ready and now - active.recovery_msec >= RECOVERY_LIMIT_MS:
		_recovery_error("recovery deadline")
		return
	var renderable := _can_render() and RenderingServer.render_loop_enabled
	if renderable != _was_renderable:
		_was_renderable = renderable
		_destination_resized()
	if _destination_ready and not _frame_ready and now >= _destination_deadline:
		_page.use_stationary_retry()
	if _page.retry_phase == _page.RetryPhase.DISSOLVE:
		if _frame_ready:
			var progress: float = _page.advance_dissolve(delta)
			_fade_hud(progress)
			if progress < 1.0 or Input.is_action_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				return
			_cleanup(&"retry")
		return
	var scene := get_tree().current_scene
	var subject: Node2D = scene.get("player") if _destination_ready else null
	var bounds := get_viewport().get_visible_rect()
	var focal := Vector2(0.5, 0.61)
	if is_instance_valid(subject) and bounds.has_area():
		focal = (Snapshot.subject_point(subject) - bounds.position) / bounds.size
	_page.advance_retry(delta, _frame_ready and renderable, focal)
	if _page.retry_phase == _page.RetryPhase.MATCHED:
		if not _waiting_for_match:
			_waiting_for_match = true
			_wait_for_destination_frame()
		elif _frame_ready and renderable:
			_show_recovered_hud()
			_page.begin_dissolve()

func _prepare_destination(scene: Node) -> void:
	var camera := get_viewport().get_camera_2d()
	var player := scene.get("player") as Node2D if scene != null else null
	if not is_instance_valid(player) or not player.is_inside_tree() or camera == null or not scene.is_ancestor_of(camera):
		_recovery_error("missing destination player or camera")
		return
	_freeze_always_nodes(scene)
	_hide_hud()
	camera.reset_smoothing()
	camera.force_update_scroll()
	_destination_ready = true
	if DisplayServer.get_name() == "headless":
		_cleanup(&"retry")
		return
	_destination_deadline = Time.get_ticks_msec() + CAPTURE_LIMIT_MS
	_wait_for_destination_frame()

func _destination_resized() -> void:
	if not _destination_ready:
		return
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		var scene := get_tree().current_scene
		if scene != null and scene.has_method("sync_respawn_camera"):
			scene.sync_respawn_camera()
		else:
			camera.force_update_scroll()
	_wait_for_destination_frame()

func _wait_for_destination_frame() -> void:
	_frame_ready = false
	if not _destination_callback.is_valid() and _can_render():
		_destination_callback = _destination_drawn.bind(active.id, active.attempt)
		RenderingServer.frame_post_draw.connect(_destination_callback, CONNECT_ONE_SHOT)

func _destination_drawn(id: int, attempt: int) -> void:
	_destination_callback = Callable()
	_frame_ready = _matches(id, attempt) and stage == Stage.RESOLVING and _can_render()

func _input(_event: InputEvent) -> void:
	if stage == Stage.RESOLVING:
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if active != null and not event.is_echo() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game")):
		if stage == Stage.INTERACTIVE:
			_page.skip_illustration()
		get_viewport().set_input_as_handled()

func _recovery_error(reason: String) -> void:
	if stage == Stage.ERROR:
		return
	active.replacement = null
	_disconnect_destination()
	_set_stage(Stage.ERROR, reason)
	_page.show_recovery_error()

func _cleanup(outcome: StringName) -> void:
	if is_instance_valid(_death_music):
		_death_music_fade.kill()
		remove_child(_death_music)
		_death_music.queue_free()
		_death_music = null
	active.outcome = outcome
	_set_stage(Stage.CLEANUP)
	_disconnect_capture()
	_disconnect_destination()
	_stop_death()
	_death_started = false
	_clear_candidate()
	if is_instance_valid(_page):
		if _page.is_inside_tree():
			remove_child(_page)
		_page.queue_free()
	_page = null
	_held_frame = null
	_fade_hud(1.0)
	_hud_fades.clear()
	_restore_hud()
	for entry: WeakRef in _process_modes:
		var item: Node = entry.get_ref()
		if is_instance_valid(item):
			item.process_mode = _process_modes[entry]
	_process_modes.clear()
	if _owns_pause:
		get_tree().paused = _previous_pause
		_owns_pause = false
	if outcome == &"retry":
		for action in [&"vikram_jump", &"vikram_attack", &"vikram_interact", &"player_dash", &"tutorial_book", &"clue_book", &"ui_accept"]:
			Input.action_release(action)
	var request_completed := active
	request_completed.origin = null
	request_completed.subject = null
	request_completed.replacement = null
	request_completed.recover = Callable()
	request_completed.prepare = Callable()
	request_completed.play_death = Callable()
	active = null
	_attempt += 1
	_set_stage(Stage.IDLE)
	request_completed.completed.emit(outcome)

func _hide_hud() -> void:
	for item in get_tree().get_nodes_in_group(Snapshot.HUD_GROUP):
		if item.visible:
			_hidden.append(weakref(item))
			item.hide()

func _restore_live_notices() -> void:
	for index in range(_hidden.size() - 1, -1, -1):
		var item: Node = _hidden[index].get_ref()
		if is_instance_valid(item) and item.is_inside_tree() and item.is_in_group(Snapshot.LIVE_NOTICE_GROUP):
			_hidden.remove_at(index)
			item.show()

func _restore_hud() -> void:
	for entry: WeakRef in _hidden:
		var item: Node = entry.get_ref()
		if is_instance_valid(item) and item.is_inside_tree() and not item.is_queued_for_deletion():
			item.show()
	_hidden.clear()

func _show_recovered_hud() -> void:
	for entry: WeakRef in _hidden:
		var item := entry.get_ref() as CanvasItem
		if is_instance_valid(item) and item.is_inside_tree() and not item.is_queued_for_deletion():
			_hud_fades[entry] = item.modulate.a
			item.modulate.a = 0.0
			item.show()
	_hidden.clear()

func _fade_hud(progress: float) -> void:
	for entry: WeakRef in _hud_fades:
		var item := entry.get_ref() as CanvasItem
		if is_instance_valid(item):
			item.modulate.a = float(_hud_fades[entry]) * progress

func _freeze_always_nodes(node: Node) -> void:
	if node.is_in_group(Snapshot.LIVE_NOTICE_GROUP):
		return
	if node.process_mode in [Node.PROCESS_MODE_ALWAYS, Node.PROCESS_MODE_WHEN_PAUSED]:
		_process_modes[weakref(node)] = node.process_mode
		node.process_mode = Node.PROCESS_MODE_PAUSABLE
	for child in node.get_children():
		_freeze_always_nodes(child)

func _disconnect_capture() -> void:
	if _capture_callback.is_valid() and RenderingServer.frame_post_draw.is_connected(_capture_callback):
		RenderingServer.frame_post_draw.disconnect(_capture_callback)
	_capture_callback = Callable()

func _disconnect_destination() -> void:
	if _destination_callback.is_valid() and RenderingServer.frame_post_draw.is_connected(_destination_callback):
		RenderingServer.frame_post_draw.disconnect(_destination_callback)
	_destination_callback = Callable()
	_destination_ready = false
	_frame_ready = false
	_waiting_for_match = false
	_was_renderable = false

func _clear_candidate() -> void:
	if _candidate_callback.is_valid() and RenderingServer.frame_post_draw.is_connected(_candidate_callback):
		RenderingServer.frame_post_draw.disconnect(_candidate_callback)
	_candidate_callback = Callable()
	_candidate = null
	_candidate_tried = false
	_candidate_actor = 0
	_candidate_scene = 0
	_candidate_attempt = 0

func _candidate_matches(origin: Node, actor: Node2D) -> bool:
	return _candidate_attempt == _attempt and _candidate_scene == origin.get_instance_id() and _candidate_actor == actor.get_instance_id()

func _origin_current() -> bool:
	var origin: Node = active.origin.get_ref()
	return is_instance_valid(origin) and not origin.is_queued_for_deletion() and origin.is_inside_tree() and origin == get_tree().current_scene

func _matches(id: int, attempt: int) -> bool:
	return active != null and active.id == id and active.attempt == attempt

func _can_render() -> bool:
	return DisplayServer.get_name() != "headless" and DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_MINIMIZED

func _set_stage(next: Stage, detail: String = "") -> void:
	stage = next
	if active != null and OS.is_debug_build():
		print_verbose("Failure %d attempt=%d scene=%d kind=%s stage=%s outcome=%s %s capture_ms=%.2f elapsed_ms=%d" % [
			active.id, active.attempt, active.origin_id, active.kind, Stage.keys()[stage],
			active.outcome, detail, active.capture_msec, Time.get_ticks_msec() - active.activated_msec,
		])
	stage_changed.emit(stage)
