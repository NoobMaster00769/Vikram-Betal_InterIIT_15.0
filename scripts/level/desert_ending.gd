@tool
extends Node2D
signal finished
@export var rise_duration: float = 0.9
const CAGE_ART = preload("res://assets/desert_ending/cattle_cage_round_hinge.svg")
const HINGE_POSITION := Vector2(8,6)
const OPEN_ANGLE := 90.0
const BAR_SECTION_WIDTH := 21
const CAGE_LEFT := -243.0
const EXTRA_BAR_SECTIONS := 2
const CAGE_EXTENSION := BAR_SECTION_WIDTH * EXTRA_BAR_SECTIONS
const HERD_FLOOR_Y := 0.0
const HERD_SETTLE_TIME := 0.18
var active: bool = false
var completed: bool = false
var cage_window: Control
var cage: TextureRect
var hinge_pin: TextureRect
var sequence: Tween
var cows_through_gate: int = 0
var cows: Array[Node] = []
var gate_sound: AudioStreamPlayer
var rescue_bells: AudioStreamPlayer
var moo_sound: AudioStreamPlayer2D
var vocal_cows: Array[Node] = []
var moo_delay := 1.5
var moo_cursor := 0
var moo_journey_started := false

func _ready() -> void:
 texture_filter = TEXTURE_FILTER_NEAREST
 for child in get_children():
  if child.has_method("release_to"):
   cows.append(child)
 cage_window = Control.new()
 cage_window.name = "CageRiseWindow"
 # The lower beam starts at texture row 50, three pixels above the floor.
 cage_window.position = Vector2(CAGE_LEFT,-53)
 cage_window.size = Vector2(192+CAGE_EXTENSION,60)
 cage_window.clip_contents = false
 cage_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
 cage_window.z_index = 12
 add_child(cage_window)
 _add_cage_piece("GateFrame",Rect2(16,0,38,60),Vector2(16,0))
 for section in EXTRA_BAR_SECTIONS:
  _add_cage_piece("HerdCageBar%d" % section,Rect2(54,0,BAR_SECTION_WIDTH,60),
   Vector2(54+section*BAR_SECTION_WIDTH,0))
 _add_cage_piece("FixedCageBody",Rect2(54,0,138,60),Vector2(54+CAGE_EXTENSION,0))
 cage = _add_cage_piece("Cage",Rect2(0,0,16,60),Vector2.ZERO)
 cage.pivot_offset = HINGE_POSITION
 _add_cage_piece("RoundHinge",Rect2(192,0,18,15),HINGE_POSITION-Vector2(7,7))
 hinge_pin = _add_cage_piece("HingePin",Rect2(210,0,7,7),HINGE_POSITION-Vector2(3.5,3.5))
 hinge_pin.pivot_offset = Vector2(3.5,3.5)
 if not Engine.is_editor_hint():
  gate_sound = AudioStreamPlayer.new()
  gate_sound.name = "CattleCageGateSound"
  gate_sound.stream = preload("res://assets/audio/environment/cage_gate_open.ogg")
  gate_sound.volume_db = -10.0
  gate_sound.bus = preload("res://scripts/combat_audio.gd").bus()
  add_child(gate_sound)
  rescue_bells = AudioStreamPlayer.new()
  rescue_bells.name = "CattleRescueBells"
  rescue_bells.stream = preload("res://assets/audio/desert/rescue_bells.wav")
  rescue_bells.volume_db = -15.0
  rescue_bells.bus = gate_sound.bus
  rescue_bells.finished.connect(rescue_bells.queue_free)
  add_child(rescue_bells)
  moo_sound = AudioStreamPlayer2D.new()
  moo_sound.name = "CattleMoo"
  moo_sound.process_mode = Node.PROCESS_MODE_PAUSABLE
  moo_sound.stream = preload("res://assets/audio/desert/cow_moo.mp3")
  moo_sound.volume_db = -12.0
  moo_sound.max_distance = 480.0
  moo_sound.attenuation = 2.0
  moo_sound.bus = preload("res://scripts/combat_audio.gd").bus()
  add_child(moo_sound)
  if not cows.is_empty():
   vocal_cows.append(cows[0])
   if cows.size() > 1:
    vocal_cows.append(cows[-1])

func _process(delta: float) -> void:
 if Engine.is_editor_hint() or completed or vocal_cows.is_empty() or get_tree().paused:
  return
 # Two selected cows share one voice, so herd size cannot increase overlap.
 var cow: Node2D = vocal_cows[moo_cursor]
 var player = get_parent().player
 if not is_instance_valid(player):
  return
 if player.mounted or player.dying or player.dismount_left > 0.0 or player.mount_left > 0.0:
  moo_sound.stop()
  moo_journey_started = false
  moo_delay = 1.5
  return
 if not moo_journey_started:
  # Only a dismount at the final crossing can unlock the mountain herd.
  var crossing = get_parent().get_node("FarWater")
  var crossing_end: float = crossing.global_position.x + crossing.pool_size.x * crossing.global_scale.x
  var dismount_zone := Rect2(crossing.global_position - Vector2(96, 64), Vector2(crossing_end - crossing.global_position.x + 192, 160))
  if not dismount_zone.has_point(player.parked_horse_feet):
   return
  if player.global_position.x < crossing_end + 8.0 or player.global_position.y > crossing.global_position.y - 16.0:
   return
  # Leave the parked horse and gain height on the route up to the bandits.
  var progress: Vector2 = player.global_position - player.parked_horse_feet
  if not is_instance_valid(player.trapped_horse) or progress.x < 16.0 or progress.y > -8.0:
   return
  moo_journey_started = true
 if player.global_position.distance_to(cow.global_position) > moo_sound.max_distance:
  return
 if moo_sound.playing:
  return
 moo_delay = maxf(0.0, moo_delay - delta)
 if moo_delay > 0.0:
  return
 moo_sound.global_position = cow.global_position
 moo_sound.pitch_scale = 0.96 if moo_cursor == 0 else 1.04
 moo_sound.play()
 moo_cursor = (moo_cursor + 1) % vocal_cows.size()
 moo_delay = randf_range(5.0, 9.0)

func _add_cage_piece(piece_name: String, region: Rect2, origin: Vector2) -> TextureRect:
 var image := AtlasTexture.new()
 image.atlas = CAGE_ART
 image.region = region
 image.filter_clip = true
 var piece := TextureRect.new()
 piece.name = piece_name
 piece.texture = image
 piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 piece.position = origin
 piece.size = region.size
 piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
 cage_window.add_child(piece)
 return piece

func activate(player: CharacterBody2D) -> bool:
 var level = get_parent()
 if active or completed or player.dying or not player.control_enabled:
  return false
 active = true
 player.control_enabled = false
 player.velocity = Vector2.ZERO
 player.sprite.play("idle")
 cage_window.show()
 sequence = create_tween()
 var reduced: bool = level.juice.reduced_motion()
 var camera_focus := global_position + Vector2(cage_window.position.x + cage_window.size.x * 0.5 - 55.0, -70)
 if reduced:
  level.camera.position = camera_focus
 else:
  sequence.tween_property(level.camera,"position",camera_focus,0.35).set_trans(Tween.TRANS_SINE)
 var swing_time := 0.25 if reduced else rise_duration
 sequence.tween_callback(_play_gate_sound)
 sequence.tween_property(cage,"rotation_degrees",OPEN_ANGLE,swing_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
 sequence.parallel().tween_property(hinge_pin,"rotation_degrees",OPEN_ANGLE,swing_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
 sequence.tween_callback(_settle)
 if not cows.is_empty():
  # The display offsets inside the cage are only for composition.
  for i in cows.size():
   var settling := sequence if i == 0 else sequence.parallel()
   settling.tween_property(cows[i], "position:y", HERD_FLOOR_Y, HERD_SETTLE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
  sequence.tween_callback(_free_cows)
 else:
  sequence.tween_callback(_free_cows)
 return true

func _play_gate_sound() -> void:
 if is_instance_valid(gate_sound):
  gate_sound.play()

func _settle() -> void:
 var level = get_parent()
 level.juice.add_shake(1.6)
 level.juice.emit_dust(position+Vector2(cage_window.position.x+10,0),9,32)
 level.juice.emit_dust(position+Vector2(86,0),9,32)

func _free_cows() -> void:
 if cows.is_empty():
  _complete()
  return
 # Give the lead cows a small head start so the group streams out together.
 cows.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.x < b.position.x)
 var gate_x := cage_window.position.x
 for i in cows.size():
  var cow = cows[i]
  cow.cleared_gate.connect(_on_cow_cleared_gate, CONNECT_ONE_SHOT)
  var release := create_tween()
  release.tween_interval(i * 0.045)
  # Spread the herd across uneven stopping points beyond the gate.
  var exit_x := gate_x - 46.0 - (cows.size() - 1 - i) * 15.0 + randf_range(-4.0, 4.0)
  # Slightly faster leaders keep the cows from passing through each other.
  var herd_rank := float(i) / maxi(cows.size() - 1, 1)
  var walk_speed := lerpf(27.0, 18.0, herd_rank)
  release.tween_callback(cow.release_to.bind(exit_x, gate_x, walk_speed))

func _on_cow_cleared_gate() -> void:
 cows_through_gate += 1
 if cows_through_gate == mini(2, cows.size()):
  rescue_bells.play()
  _complete()

func carry_rescue_bells(destination: Node) -> void:
 if not is_instance_valid(rescue_bells) or not rescue_bells.playing:
  return
 var playback_position := rescue_bells.get_playback_position()
 rescue_bells.reparent(destination)
 if not rescue_bells.playing:
  rescue_bells.play(playback_position)

func _complete() -> void:
 if completed:
  return
 completed = true
 if is_instance_valid(moo_sound):
  moo_sound.stop()
 finished.emit()
