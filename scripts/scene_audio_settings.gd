@tool
extends Node
## Scene-owned audio controls. 0 dB preserves the authored mix; -60 mutes.
## Audio files added under res://assets/audio automatically receive a named slider.
@export_enum("All Levels", "Vikram Level", "Hell Level", "Desert Level", "Castle Level") var scene_audio_level: int = 0:
 set(value):
  scene_audio_level = value
  notify_property_list_changed()
@export_storage var additional_sound_volumes_db: Dictionary = {}
@export_group("General")
## Master. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var master_volume_db: float = 0.0
## Sound effects. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var sound_effects_volume_db: float = 0.0
## Ambience music. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var ambience_music_volume_db: float = 0.0
## Jump. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var jump_volume_db: float = 0.0
## Vikram sword lightning. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var vikram_sword_lightning_volume_db: float = 0.0
## Death. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var death_volume_db: float = 0.0
## Grass footsteps. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var grass_footsteps_volume_db: float = 0.0
## Wood footsteps. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var wood_footsteps_volume_db: float = 0.0
## Stone footsteps. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var stone_footsteps_volume_db: float = 0.0
## Other effects. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var other_effects_volume_db: float = 0.0
## Other music. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var other_music_volume_db: float = 0.0
@export_group("Vikram Level")
## Dash. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var dash_volume_db: float = 0.0
## Wind. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var wind_volume_db: float = 0.0
## Forest music. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var forest_music_volume_db: float = 0.0
## Boss chant. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var boss_chant_volume_db: float = 0.0
## Skeleton footsteps. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var skeleton_footsteps_volume_db: float = 0.0
## Special footsteps. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var special_footsteps_volume_db: float = 0.0
## Special sword. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var special_sword_volume_db: float = 0.0
## Tantrik staff. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var tantrik_staff_volume_db: float = 0.0
## Skeleton sword. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var skeleton_sword_volume_db: float = 0.0
## Normal summon. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var normal_summon_volume_db: float = 0.0
## Special summon. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var special_summon_volume_db: float = 0.0
## Special drop. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var special_drop_volume_db: float = 0.0
## Special vanish. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var special_vanish_volume_db: float = 0.0
## Special charge lightning. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var special_charge_lightning_volume_db: float = 0.0
## Damage punch. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var damage_punch_volume_db: float = 0.0
## Heavy impact. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var heavy_impact_volume_db: float = 0.0
## Charge repel. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var charge_repel_volume_db: float = 0.0
## Arrow release. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var arrow_release_volume_db: float = 0.0
## Arrow parry. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var arrow_parry_volume_db: float = 0.0
@export_group("Hell Level")
## First guard sword. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var first_guard_sword_volume_db: float = 0.0
## Second guard sword. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var second_guard_sword_volume_db: float = 0.0
## Third guard sword. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var third_guard_sword_volume_db: float = 0.0
## Thunder. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var thunder_volume_db: float = 0.0
## Lake water. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var lake_water_volume_db: float = 0.0
@export_group("Desert Level")
## Horse footsteps. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var horse_footsteps_volume_db: float = 0.0
## Horse jump neigh. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var horse_jump_neigh_volume_db: float = 0.0
## Horse quicksand neigh. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var horse_quicksand_neigh_volume_db: float = 0.0
@export_group("Castle Level")
## Guard footsteps. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var guard_footsteps_volume_db: float = 0.0
## Lever. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var lever_volume_db: float = 0.0
## Barrel smash. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var barrel_smash_volume_db: float = 0.0
## Guard knockdown. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var guard_knockdown_volume_db: float = 0.0
## Marvi alert groan. Volume offset; 0 keeps the current mix, -60 mutes.
@export_range(-60.0, 24.0, 0.5) var marvi_alert_groan_volume_db: float = 0.0
const PROPERTY_LEVELS := {"master_volume_db": 0, "sound_effects_volume_db": 0, "ambience_music_volume_db": 0, "jump_volume_db": 0, "vikram_sword_lightning_volume_db": 0, "death_volume_db": 0, "grass_footsteps_volume_db": 0, "wood_footsteps_volume_db": 0, "stone_footsteps_volume_db": 0, "other_effects_volume_db": 0, "other_music_volume_db": 0, "dash_volume_db": 1, "wind_volume_db": 1, "forest_music_volume_db": 1, "boss_chant_volume_db": 1, "skeleton_footsteps_volume_db": 1, "special_footsteps_volume_db": 1, "special_sword_volume_db": 1, "tantrik_staff_volume_db": 1, "skeleton_sword_volume_db": 1, "normal_summon_volume_db": 1, "special_summon_volume_db": 1, "special_drop_volume_db": 1, "special_vanish_volume_db": 1, "special_charge_lightning_volume_db": 1, "damage_punch_volume_db": 1, "heavy_impact_volume_db": 1, "charge_repel_volume_db": 1, "arrow_release_volume_db": 1, "arrow_parry_volume_db": 1, "first_guard_sword_volume_db": 2, "second_guard_sword_volume_db": 2, "third_guard_sword_volume_db": 2, "thunder_volume_db": 2, "lake_water_volume_db": 2, "horse_footsteps_volume_db": 3, "horse_jump_neigh_volume_db": 3, "horse_quicksand_neigh_volume_db": 3, "guard_footsteps_volume_db": 4, "lever_volume_db": 4, "barrel_smash_volume_db": 4, "guard_knockdown_volume_db": 4, "marvi_alert_groan_volume_db": 4}

const CLIPS := {
 "marvi_jump": "jump", "vikram_sword_hit": "vikram_sword_lightning", "vikram_dash": "dash",
 "human_death": "death", "skeleton_death": "death", "special_death": "death",
 "step_grass": "grass_footsteps", "step_wood": "wood_footsteps", "step_stone": "stone_footsteps",
 "step_stone_guard": "guard_footsteps", "step_horse_1": "horse_footsteps", "step_horse_2": "horse_footsteps",
 "skeleton_step": "skeleton_footsteps", "special_step": "special_footsteps",
 "horse_quicksand_neigh": "horse_quicksand_neigh", "horse_jump_neigh": "horse_jump_neigh",
 "lever": "lever", "barrel_smash": "barrel_smash", "guard_knockdown": "guard_knockdown",
 "marvi_caught_groan": "marvi_alert_groan", "blood_king_slash": "first_guard_sword",
 "heavy_slicer_slash": "second_guard_sword", "lord_of_flames_slash_4": "third_guard_sword",
 "tantrik_staff_swing": "tantrik_staff", "skeleton_melee": "skeleton_sword",
 "normal_summon": "normal_summon", "special_summon": "special_summon",
 "special_drop": "special_drop", "special_vanish": "special_vanish", "special_charge": "special_charge_lightning",
 "punch": "damage_punch", "hammer_smash": "heavy_impact", "shield_block": "charge_repel",
 "arrow_release": "arrow_release", "arrow_parry": "arrow_parry", "distant_thunder": "thunder",
 "vikram_wind": "wind", "lake_water": "lake_water", "final_boss_chant": "boss_chant",
 "forest_story_bed": "forest_music"
}
const AMBIENCE := ["thunder", "wind", "lake_water", "boss_chant", "forest_music", "other_music"]
const PLAYER_NAMES := {"DistantThunder": "thunder", "FinalFloorLakeAmbience": "lake_water", "FinalBossChant": "boss_chant", "ForestMusicBed": "forest_music", "WindSound": "wind", "GuardAlertVoice": "marvi_alert_groan", "JumpSound": "jump", "SharedDeathSound": "death"}
var _players: Array[Node] = []
var _routes: Dictionary = {}
var _buses: Array[StringName] = []
var _prefix: String
var _additional_files: Dictionary = {}
var _editor_scan_time := 0.0

func _enter_tree() -> void:
 if Engine.is_editor_hint():
  set_process(true)
  return
 _refresh_additional_files()
 process_mode = Node.PROCESS_MODE_ALWAYS
 _prefix = "SceneAudio_%s_" % get_instance_id()
 get_tree().node_added.connect(_track)
 _scan(get_tree().root)

func _scan(node: Node) -> void:
 _track(node)
 for child in node.get_children():
  _scan(child)

func _track(node: Node) -> void:
 if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
  if not _players.has(node):
   _players.append(node)
  _route(node)

func _effect_key(player: Node) -> String:
 var path: String = player.stream.resource_path
 var clip := path.get_file().get_basename()
 if clip == "lord_of_flames_slash_4" and player.get_parent() != null and player.get_parent().get_script() != null and player.get_parent().get_script().resource_path == "res://scripts/level/jungle_combatant.gd":
  return "special_sword"
 if CLIPS.has(clip):
  return CLIPS[clip]
 if PLAYER_NAMES.has(str(player.name)):
  return PLAYER_NAMES[str(player.name)]
 if not path.is_empty():
  var key := _additional_key(path)
  _additional_files[key] = path
  return key
 return "other_effects"

func _route(player: Node) -> void:
 if player.stream == null:
  return
 var key := _effect_key(player)
 var target := StringName(_prefix + key)
 if AudioServer.get_bus_index(target) == -1:
  AudioServer.add_bus()
  var index := AudioServer.bus_count - 1
  AudioServer.set_bus_name(index, target)
  # Preserve the existing common peak protection, downstream of the sliders.
  AudioServer.set_bus_send(index, preload("res://scripts/combat_audio.gd").bus())
  _buses.append(target)
 if not _routes.has(player):
  _routes[player] = player.bus
 elif not str(player.bus).begins_with(_prefix):
  _routes[player] = player.bus
 player.bus = target
 _update_gain(target)

func _process(_delta: float) -> void:
 if Engine.is_editor_hint():
  _editor_scan_time += _delta
  if _editor_scan_time >= 2.0:
   _editor_scan_time = 0.0
   var before := _additional_files.duplicate()
   _refresh_additional_files()
   if before != _additional_files:
    notify_property_list_changed()
  return
 for i in range(_players.size() - 1, -1, -1):
  if not is_instance_valid(_players[i]):
   _routes.erase(_players[i])
   _players.remove_at(i)
  else:
   _route(_players[i])
 for bus_name in _buses:
  _update_gain(bus_name)

func _update_gain(bus_name: StringName) -> void:
 var key := str(bus_name).trim_prefix(_prefix)
 var category := ambience_music_volume_db if _is_ambience(key) else sound_effects_volume_db
 var individual: float = additional_sound_volumes_db.get(_additional_files.get(key, ""), 0.0) if _additional_files.has(key) else get(key + "_volume_db")
 var index := AudioServer.get_bus_index(bus_name)
 AudioServer.set_bus_volume_db(index, master_volume_db + category + individual)
 AudioServer.set_bus_mute(index, master_volume_db <= -60.0 or category <= -60.0 or individual <= -60.0)

func _exit_tree() -> void:
 if Engine.is_editor_hint():
  return
 for player in _routes:
  if is_instance_valid(player) and str(player.bus).begins_with(_prefix):
   player.bus = _routes[player]
 for bus_name in _buses:
  var index := AudioServer.get_bus_index(bus_name)
  if index >= 0:
   AudioServer.remove_bus(index)

func _validate_property(property: Dictionary) -> void:
 var level: int = PROPERTY_LEVELS.get(property.name, 0)
 if scene_audio_level != 0 and level != 0 and level != scene_audio_level:
  property.usage = property.usage & ~PROPERTY_USAGE_EDITOR

func _additional_key(path: String) -> String:
 return "extra_" + path.md5_text()

func _refresh_additional_files() -> void:
 var found: Dictionary = {}
 _collect_audio_files("res://assets/audio", found)
 _additional_files = found

func _collect_audio_files(folder: String, found: Dictionary) -> void:
 var dir := DirAccess.open(folder)
 if dir == null:
  return
 for child in dir.get_directories():
  _collect_audio_files(folder.path_join(child), found)
 for file in dir.get_files():
  if file.get_extension().to_lower() in ["wav", "ogg", "mp3"] and not CLIPS.has(file.get_basename()):
   var path := folder.path_join(file)
   found[_additional_key(path)] = path

func _file_level(path: String) -> int:
 if path.contains("/castle/"):
  return 4
 if path.contains("/hell/"):
  return 2
 if path.contains("/desert/") or path.contains("/pabuji/"):
  return 3
 if path.contains("/combat/") or path.contains("/forest/"):
  return 1
 return 0

func _is_ambience(key: String) -> bool:
 if key in AMBIENCE:
  return true
 var path: String = _additional_files.get(key, "")
 return path.contains("/music/") or path.contains("/story/") or path.contains("/ambience/") or path.contains("/intro/")

func _get_property_list() -> Array[Dictionary]:
 _refresh_additional_files()
 var properties: Array[Dictionary] = []
 var labels := ["General", "Vikram Level", "Hell Level", "Desert Level", "Castle Level"]
 var paths := _additional_files.values()
 paths.sort()
 for level in range(labels.size()):
  if scene_audio_level != 0 and level != 0 and level != scene_audio_level:
   continue
  var added_group := false
  for path: String in paths:
   if _file_level(path) != level:
    continue
   if not added_group:
    properties.append({"name": labels[level] + " - Additional Sounds", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP})
    added_group = true
   var label := path.trim_prefix("res://assets/audio/").get_basename().replace("/", " - ").replace("_", " ").capitalize() + " Volume Db"
   properties.append({"name": "additional_sounds/" + label, "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-60,24,0.5", "usage": PROPERTY_USAGE_EDITOR})
 return properties

func _path_for_property(property: StringName) -> String:
 if not str(property).begins_with("additional_sounds/"):
  return ""
 for path: String in _additional_files.values():
  var label := path.trim_prefix("res://assets/audio/").get_basename().replace("/", " - ").replace("_", " ").capitalize() + " Volume Db"
  if property == "additional_sounds/" + label:
   return path
 return ""

func _get(property: StringName) -> Variant:
 var path := _path_for_property(property)
 if not path.is_empty():
  return additional_sound_volumes_db.get(path, 0.0)
 return null

func _set(property: StringName, value: Variant) -> bool:
 var path := _path_for_property(property)
 if path.is_empty():
  return false
 additional_sound_volumes_db[path] = float(value)
 return true
