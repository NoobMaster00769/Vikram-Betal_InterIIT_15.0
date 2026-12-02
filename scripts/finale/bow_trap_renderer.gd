extends "res://scripts/cutscene/sequence_renderer.gd"
signal cue_emitted(cue_name: String)
const BowBuilder = preload("res://scripts/finale/bow_trap_layer_builder.gd")
const HitStop = preload("res://scripts/finale/hit_stop.gd")
const NameCard = preload("res://scripts/finale/name_card.gd")
var hit_stop: RefCounted = HitStop.new()
var name_card: Control
var emitted: Dictionary = {}
var events: Array = []
var event_cursor: int = 0
var score_exit_started: bool = false

func _init() -> void:
	builder = BowBuilder.new()
	sequence_path = "res://data/bow_trap.json"

func _ready() -> void:
	var should_start: bool = autoplay
	autoplay = false
	super._ready()
	autoplay = should_start
	name_card = NameCard.new()
	hud.add_child(name_card)
	if should_start: start()

func load_scene(index: int) -> void:
	score_exit_started = false
	events = scenes[index].get("events", []).duplicate(true)
	for layer_data: Dictionary in scenes[index].get("layers", []):
		if not bool(layer_data.get("swap_flash",false)): continue
		var at: float = float(layer_data.get("show_at",0))
		var found: bool = false
		for event: Dictionary in events:
			if str(event.get("type","")) == "flash" and is_equal_approx(float(event.get("t",0)),at): found = true
		if not found: events.append({"t":at,"type":"flash","duration":.15,"color":"#C8A0A0"})
	events.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.t)<float(b.t))
	event_cursor = 0
	hit_stop.remaining = 0
	super.load_scene(index)
	if name_card != null:
		for child: Node in name_card.get_children(): child.free()
		name_card.configure(scene_data.get("name_card", {"enabled":false}), builder.radial, subtitle.get_theme_font("normal_font"))
	# Scene sync starts/seeks the audio after the opening effects were evaluated.
	if score != null: score.set_motion_paused(hit_stop.remaining > 0)

func _process(delta: float) -> void:
	# Consume hit-stop in real time; the existing skip clock remains responsive.
	var motion_delta: float = hit_stop.consume(delta)
	if score != null:
		score.set_motion_paused(hit_stop.remaining > 0)
	if shot != null:
		shot.process_mode = Node.PROCESS_MODE_DISABLED if hit_stop.remaining > 0 else Node.PROCESS_MODE_INHERIT
	if motion_delta <= 0 and active and not finishing:
		skip_elapsed = skip_elapsed + delta if not held_inputs.is_empty() else 0.0
		skip_ring.progress = clampf(skip_elapsed / float(config.get("skip_hold", .6)),0,1)
		if skip_ring.progress >= 1: finish()
		return
	super._process(motion_delta)
	# Let the score settle before the short impact flash hands control to combat.
	if active and not finishing and not score_exit_started and score != null and scene_index == scenes.size()-1 and str(config.get("end_mode", "")) != "fade_black":
		var remaining: float = (float(scene_data.duration) - elapsed) / maxf(.01, scene_playback_rate)
		if remaining <= 1.8:
			score_exit_started = true
			score.fade_out(maxf(.01, remaining))

func update_visuals(delta: float) -> void:
	super.update_visuals(delta)
	if name_card != null: name_card.update_time(elapsed)
	while event_cursor < events.size() and elapsed >= float(events[event_cursor].get("t",0)):
		var event: Dictionary = events[event_cursor]
		event_cursor += 1
		match str(event.get("type", "cue")):
			"hit_stop":
				hit_stop.freeze(float(event.get("duration",.12)))
				if score != null: score.set_motion_paused(true)
				shot.process_mode = Node.PROCESS_MODE_DISABLED
			"cue": emit_once(str(event.name))
			"flash": flash(Color(event.get("color","#C42B2B")),float(event.get("duration",.15)))
			"flames":
				for flame: Node2D in builder.flames: flame.flare(float(event.get("strength",2)),float(event.get("duration",.8)))
	for cue: Dictionary in scene_data.get("cues", []):
		if elapsed >= float(cue.get("t",0)): emit_once(str(cue.name))

func emit_once(cue: String) -> void:
	if emitted.has(cue): return
	emitted[cue] = true
	cue_emitted.emit(cue)

func finish() -> void:
	if finishing: return
	if score != null: score.set_motion_paused(false)
	for scene: Dictionary in scenes:
		for cue: Dictionary in scene.get("cues", []):
			if bool(cue.get("required_on_skip", false)): emit_once(str(cue.name))
	if str(config.get("end_mode","impact_cut")) != "impact_cut":
		super.finish()
		return
	# Snap to the final pose even when skipping from the welcome.
	if scene_index != scenes.size()-1: load_scene(scenes.size()-1)
	elapsed = float(scene_data.duration)
	builder.update(elapsed,1,1,elapsed)
	finishing = true
	if score != null:
		score.set_motion_paused(false)
		score.fade_out(float(config.get("impact_duration",.15)))
	if fade_tween != null: fade_tween.kill()
	if flash_tween != null: flash_tween.kill()
	black.color.a = 0
	flash_rect.color = Color(config.get("impact_color","#FFE4DE"))
	flash_rect.color.a = 0
	fade_tween = create_tween()
	fade_tween.tween_property(flash_rect,"color:a",1.0,float(config.get("impact_duration",.15)))
	fade_tween.tween_callback(func() -> void:
		active = false
		audio.stop()
		intro_finished.emit()
	)
