extends AudioStreamPlayer
## One shared jump cue for every playable character and movement mode.
const CLIP := preload("res://assets/audio/castle/marvi_jump.wav")

func _init() -> void:
	name = "JumpSound"
	stream = CLIP
	volume_db = -8.0 + preload("res://scripts/combat_audio.gd").LIGHTNING_BOOST_DB
	bus = preload("res://scripts/combat_audio.gd").bus()
	pitch_scale = 1.0
