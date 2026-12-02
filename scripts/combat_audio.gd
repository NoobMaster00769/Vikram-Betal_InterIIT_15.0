extends RefCounted
## Shared peak protection and immediate routing for reused audio players.
const BOOST_DB := 0.0
const LIGHTNING_BOOST_DB := 0.0
const AMBIENCE_BOOST_DB := 0.0
const BUS := &"CombatEffects"

static func refresh_route(player: Node) -> void:
 if not player.is_inside_tree():
  return
 for mixer in player.get_tree().get_nodes_in_group("scene_audio_mixers"):
  mixer._track(player)

static func bus() -> StringName:
 if AudioServer.get_bus_index(BUS) == -1:
  AudioServer.add_bus()
  var index := AudioServer.bus_count - 1
  AudioServer.set_bus_name(index, BUS)
  AudioServer.set_bus_send(index, &"Master")
  var limiter := AudioEffectLimiter.new()
  limiter.ceiling_db = -1.0
  AudioServer.add_bus_effect(index, limiter)
 return BUS

static func play_prop_impact(source: Node2D, clip: AudioStream, local_position: Vector2, volume: float) -> void:
 var audio := AudioStreamPlayer2D.new()
 audio.name = "PropImpactSound"
 audio.stream = clip
 audio.position = local_position
 audio.volume_db = volume
 audio.bus = bus()
 source.add_child(audio)
 audio.finished.connect(audio.queue_free)
 audio.play()

static func play_death(source: Node) -> void:
 var tree := source.get_tree()
 if tree == null:
  return
 var audio := AudioStreamPlayer.new()
 audio.name = "SharedDeathSound"
 audio.process_mode = Node.PROCESS_MODE_ALWAYS
 audio.stream = preload("res://assets/audio/combat/human_death.wav")
 audio.volume_db = -6.0 + BOOST_DB
 audio.bus = bus()
 tree.root.add_child(audio)
 audio.finished.connect(audio.queue_free)
 audio.play()
