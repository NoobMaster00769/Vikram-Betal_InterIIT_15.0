@tool
@icon("res://assets/menu/music_icon.svg")
extends "res://scripts/scene_audio_settings.gd"

func _init() -> void:
 audio_category = 1

func _validate_property(property: Dictionary) -> void:
 super._validate_property(property)
 # Only level BGM volume controls are shown here.
 if (int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
  if property.name not in ["forest_music_volume_db", "boss_chant_volume_db"]:
   property.usage = int(property.usage) & ~PROPERTY_USAGE_EDITOR

func _get_property_list() -> Array[Dictionary]:
 return [{"name": "Menu and Tutorial", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP},
 {"name": "additional_sounds/Menu And Tutorial Volume Db", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-60,24,0.5", "usage": PROPERTY_USAGE_EDITOR},
 {"name": "Hell Level", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP},
 {"name": "additional_sounds/Hell March Volume Db", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-60,24,0.5", "usage": PROPERTY_USAGE_EDITOR},
 {"name": "Castle Level", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP},
 {"name": "additional_sounds/Castle Stealth Volume Db", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-60,24,0.5", "usage": PROPERTY_USAGE_EDITOR},
 {"name": "Pabuji Level", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP},
 {"name": "additional_sounds/Pabuji Rescue Volume Db", "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-60,24,0.5", "usage": PROPERTY_USAGE_EDITOR}]

func _path_for_property(property: StringName) -> String:
 if property == &"additional_sounds/Pabuji Rescue Volume Db":
  return "res://assets/audio/desert/laments_of_the_war.mp3"
 if property == &"additional_sounds/Castle Stealth Volume Db":
  return "res://assets/audio/castle/stealth_in_the_woods.mp3"
 if property == &"additional_sounds/Hell March Volume Db":
  return "res://assets/audio/hell/the_march_of_devils_dome_loop.wav"
 if property == &"additional_sounds/Menu And Tutorial Volume Db":
  return "res://assets/menu/sounds/ancient_raga_bed.wav"
 return super._path_for_property(property)
