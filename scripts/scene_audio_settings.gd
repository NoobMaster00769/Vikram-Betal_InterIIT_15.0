@tool
extends Node
## Audio controls for effects and the separate BackgroundMusic node. -60 dB mutes.
## Audio files added under res://assets/audio automatically receive a named slider.
@export_enum("All Levels", "Vikram Level", "Hell Level", "Desert Level", "Castle Level") var scene_audio_level: int = 0:
 set(value):
  scene_audio_level = value
  notify_property_list_changed()
@export_enum("Sound Effects", "Background Music") var audio_category: int = 0
@export_storage var additional_sound_volumes_db: Dictionary = {}
@export_storage var selected_preview_sound_path: String = "res://assets/audio/castle/marvi_jump.wav"
@export_group("Audio Preview")
## Choose a sound, then Play. Preview follows scene sliders and saved game volume.
@export_enum("Select Sound") var preview_sound: int:
 get:
  return _preview_paths().find(selected_preview_sound_path)
 set(value):
  var paths := _preview_paths()
  if value >= 0 and value < paths.size():
   _stop_preview()
   selected_preview_sound_path = paths[value]

## Base level for automatically discovered sounds that have no authored preview preset yet.
@export_range(-60.0, 24.0, 0.5) var new_sound_preview_base_db: float = 0.0
@export_tool_button("Play at Game Volume", "Play") var play_preview_button: Callable = _play_preview
@export_tool_button("Stop Preview", "Stop") var stop_preview_button: Callable = _stop_preview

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
@export_group("Menu")
## Audible menu button tap; use the adjacent Play button to preview.
@export_range(-60.0, 24.0, 0.5) var menu_click_volume_db: float = 0.0
@export_group("Vikram Level")
@export_range(-60.0, 24.0, 0.5) var tantrik_charge_boom_volume_db: float = 0.0
## Ground-contact magical shockwave only.
@export_range(-60.0, 24.0, 0.5) var tantrik_staff_ground_slam_volume_db: float = 0.0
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
const PROPERTY_LEVELS := {"tantrik_charge_boom_volume_db": 1,"tantrik_staff_ground_slam_volume_db": 1,"master_volume_db": 0, "sound_effects_volume_db": 0, "ambience_music_volume_db": 0, "jump_volume_db": 0, "vikram_sword_lightning_volume_db": 0, "death_volume_db": 0, "grass_footsteps_volume_db": 0, "wood_footsteps_volume_db": 0, "stone_footsteps_volume_db": 0, "other_effects_volume_db": 0, "other_music_volume_db": 0, "dash_volume_db": 1, "wind_volume_db": 1, "forest_music_volume_db": 1, "boss_chant_volume_db": 1, "skeleton_footsteps_volume_db": 1, "special_footsteps_volume_db": 1, "special_sword_volume_db": 1, "tantrik_staff_volume_db": 1, "skeleton_sword_volume_db": 1, "normal_summon_volume_db": 1, "special_summon_volume_db": 1, "special_drop_volume_db": 1, "special_vanish_volume_db": 1, "special_charge_lightning_volume_db": 1, "damage_punch_volume_db": 1, "heavy_impact_volume_db": 1, "charge_repel_volume_db": 1, "arrow_release_volume_db": 1, "arrow_parry_volume_db": 1, "first_guard_sword_volume_db": 2, "second_guard_sword_volume_db": 2, "third_guard_sword_volume_db": 2, "thunder_volume_db": 2, "lake_water_volume_db": 2, "horse_footsteps_volume_db": 3, "horse_jump_neigh_volume_db": 3, "horse_quicksand_neigh_volume_db": 3, "guard_footsteps_volume_db": 4, "lever_volume_db": 4, "barrel_smash_volume_db": 4, "guard_knockdown_volume_db": 4, "marvi_alert_groan_volume_db": 4}

const CLIPS := {
 "hell_thunder": "thunder",
 "menu_press": "menu_click",
 "tantrik_charge_boom": "tantrik_charge_boom",
 "tantrik_staff_ground_slam": "tantrik_staff_ground_slam",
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
 "forest_story_bed": "forest_music", "scary_temple_ambience": "forest_music"
}
const AMBIENCE := ["thunder", "wind", "lake_water", "boss_chant", "forest_music", "other_music"]
const PLAYER_NAMES := {"DistantThunder": "thunder", "FinalFloorLakeAmbience": "lake_water", "FinalBossChant": "boss_chant", "ForestMusicBed": "forest_music", "WindSound": "wind", "GuardAlertVoice": "marvi_alert_groan", "JumpSound": "jump", "SharedDeathSound": "death"}
var _players: Array[Node] = []
var _routes: Dictionary = {}
var _buses: Array[StringName] = []
var _prefix: String
var _additional_files: Dictionary = {}
var _editor_scan_time := 0.0
var _preview_player: AudioStreamPlayer
var _preview_mix_bus: StringName
var _preview_output_bus: StringName
var _preview_key := ""
var _preview_base_db := 0.0
const PREVIEW_BASE_DB := {
 "menu_click": 6.0,
 "tantrik_charge_boom": -8.0,
 "tantrik_staff_ground_slam": -8.0,
 "jump": -8.0, "vikram_sword_lightning": -8.0, "dash": -18.0, "death": -6.0,
 "grass_footsteps": -15.0, "wood_footsteps": -15.0, "stone_footsteps": -25.0,
 "guard_footsteps": -3.0, "horse_footsteps": -9.0, "skeleton_footsteps": -12.0,
 "special_footsteps": -8.0, "horse_jump_neigh": -13.0, "horse_quicksand_neigh": -10.0,
 "lever": -10.0, "barrel_smash": -8.0, "guard_knockdown": -10.0, "marvi_alert_groan": -8.0,
 "first_guard_sword": 4.0, "second_guard_sword": 4.0, "third_guard_sword": 4.0,
 "tantrik_staff": -8.0, "skeleton_sword": -10.0, "special_sword": -10.0,
 "normal_summon": -8.0, "special_summon": -8.0, "special_drop": -10.0,
 "special_vanish": -10.0, "special_charge_lightning": -10.0, "damage_punch": -10.0,
 "heavy_impact": -8.0, "charge_repel": -24.0, "arrow_release": -12.0, "arrow_parry": -8.0,
 "thunder": -11.0, "wind": -18.0, "lake_water": -18.0, "boss_chant": -14.0, "forest_music": -12.0
}


func _enter_tree() -> void:
 if Engine.is_editor_hint():
  set_process(true)
  return
 if audio_category == 1 and not get_parent().has_meta("persistent_audio"):
  set_process(false)
  return
 _refresh_additional_files()
 process_mode = Node.PROCESS_MODE_ALWAYS
 add_to_group("scene_audio_mixers")
 _prefix = "SceneAudio_%s_" % get_instance_id()
 if not get_tree().node_added.is_connected(_track):
  get_tree().node_added.connect(_track)
 _scan(get_tree().root)

func _scan(node: Node) -> void:
 _track(node)
 for child in node.get_children():
  _scan(child)

func _music_path(path: String) -> bool:
 return path.contains("/intro/") or path.contains("/mixed/") or path.contains("/licensed/") or path.contains("/marvi/") or path.contains("/pabuji/") or path.contains("/music/") or path.contains("/finale/") or path.ends_with("ancient_raga_bed.wav") or path.ends_with("final_boss_chant.mp3") or path.ends_with("the_march_of_devils_dome_loop.wav") or path.ends_with("stealth_in_the_woods.mp3") or path.ends_with("laments_of_the_war.mp3")

# Existing menu and level background tracks only.
func _background_path(path: String) -> bool:
 return path.get_file() in ["darkest_child.mp3", "ancient_raga_bed.wav", "forest_story_bed.ogg", "scary_temple_ambience.mp3", "final_boss_chant.mp3", "the_march_of_devils_dome_loop.wav", "stealth_in_the_woods.mp3", "laments_of_the_war.mp3"]

func _track(node: Node) -> void:
 if node.has_meta("inspector_audio_preview"):
  return
 if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
  # Players often receive their first stream after entering the tree.
  # Keep watching them, and re-evaluate ownership when a stream changes.
  if not _players.has(node):
   _players.append(node)
  _route(node)

func _accepts(player: Node) -> bool:
 if player.stream == null:
  return false
 var path := str(player.get_meta("audio_source_path", player.stream.resource_path))
 var music := _background_path(path) or str(player.name) in ["AncientRagaBed", "ForestMusicBed", "FinalBossChant"]
 if music != (audio_category == 1):
  return false
 if audio_category == 1:
  return true
 # UI and puzzle feedback also need the same mix when opened from the menu.
 var persistent := path.begins_with("res://assets/menu/sounds/") or path.begins_with("res://assets/minigames/") or _music_path(path)
 return persistent == has_meta("persistent_audio")

func _effect_key(player: Node) -> String:
 var path: String = str(player.get_meta("audio_source_path", player.stream.resource_path))
 var clip := path.get_file().get_basename()
 if clip == "lord_of_flames_slash_4" and player.get_parent() != null and player.get_parent().get_script() != null and player.get_parent().get_script().resource_path == "res://scripts/level/jungle_combatant.gd":
  return "special_sword"
 if CLIPS.has(clip):
  return CLIPS[clip]
 if str(player.name) == "AncientRagaBed":
  return _additional_key(path)
 if PLAYER_NAMES.has(str(player.name)):
  return PLAYER_NAMES[str(player.name)]
 if not path.is_empty():
  var key := _additional_key(path)
  _additional_files[key] = path
  return key
 return "other_effects"

func _route(player: Node) -> void:
 if not _accepts(player):
  if _routes.has(player) and str(player.bus).begins_with(_prefix):
   player.bus = _routes[player]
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
  _routes[player] = preload("res://scripts/combat_audio.gd").bus() if str(player.bus).begins_with("SceneAudio_") else player.bus
 elif not str(player.bus).begins_with(_prefix):
  _routes[player] = preload("res://scripts/combat_audio.gd").bus() if str(player.bus).begins_with("SceneAudio_") else player.bus
 player.bus = target
 _update_gain(target)

func _process(_delta: float) -> void:
 _update_preview_volume()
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
 var volume: Variant = additional_sound_volumes_db.get(_additional_files[key], 0.0) if _additional_files.has(key) else get(key + "_volume_db")
 var individual := float(volume) if volume != null else 0.0
 var index := AudioServer.get_bus_index(bus_name)
 AudioServer.set_bus_volume_db(index, master_volume_db + category + individual)
 AudioServer.set_bus_mute(index, master_volume_db <= -60.0 or category <= -60.0 or individual <= -60.0)

func _exit_tree() -> void:
 _stop_preview()
 _cleanup_preview_buses()
 if Engine.is_editor_hint():
  return
 remove_from_group("scene_audio_mixers")
 if get_tree().node_added.is_connected(_track):
  get_tree().node_added.disconnect(_track)
 for player in _routes:
  if is_instance_valid(player) and str(player.bus).begins_with(_prefix):
   player.bus = _routes[player]
 for bus_name in _buses:
  var index := AudioServer.get_bus_index(bus_name)
  if index >= 0:
   AudioServer.remove_bus(index)
 # Retained levels must rebuild audio routes when returning from a story.
 # Its buses are gone, so no routing state may survive the detach.
 _players.clear()
 _routes.clear()
 _buses.clear()
 _prefix = ""

func _validate_property(property: Dictionary) -> void:
 var music_properties := ["ambience_music_volume_db", "other_music_volume_db", "forest_music_volume_db", "boss_chant_volume_db"]
 if str(property.name).ends_with("_volume_db") and property.name != "master_volume_db":
  if (property.name in music_properties) != (audio_category == 1):
   property.usage = property.usage & ~PROPERTY_USAGE_EDITOR
 if property.name == "preview_sound":
  var names := PackedStringArray()
  for path: String in _preview_paths():
   names.append(path.trim_prefix("res://assets/audio/").trim_prefix("res://assets/menu/sounds/").get_basename().replace("/", " - ").replace("_", " ").capitalize())
  property.hint_string = ",".join(names)
 var level: int = PROPERTY_LEVELS.get(property.name, 0)
 if scene_audio_level != 0 and level != 0 and level != scene_audio_level:
  property.usage = property.usage & ~PROPERTY_USAGE_EDITOR

func _additional_key(path: String) -> String:
 return "extra_" + path.md5_text()

func _refresh_additional_files() -> void:
 var found: Dictionary = {}
 _collect_audio_files("res://assets/audio", found)
 _collect_audio_files("res://assets/menu/sounds", found)
 _collect_audio_files("res://assets/minigames", found)
 _additional_files = found

func _collect_audio_files(folder: String, found: Dictionary) -> void:
 var dir := DirAccess.open(folder)
 if dir == null:
  return
 for child in dir.get_directories():
  _collect_audio_files(folder.path_join(child), found)
 for entry in dir.get_files():
  # Packed audio appears under its import mapping instead of a raw audio file.
  var file := entry.trim_suffix(".import").trim_suffix(".remap")
  if file.get_extension().to_lower() not in ["wav", "ogg", "mp3"] or CLIPS.has(file.get_basename()):
   continue
  var path := folder.path_join(file)
  if entry == file or ResourceLoader.exists(path):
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
 if path.ends_with("/environment/lava_loop.mp3"):
  return true
 return _music_path(path) or path.contains("/music/") or path.contains("/story/") or path.contains("/ambience/") or path.contains("/intro/")

func _get_property_list() -> Array[Dictionary]:
 if audio_category == 1:
  return []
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
   if _background_path(path) != (audio_category == 1):
    continue
   if _file_level(path) != level:
    continue
   if not added_group:
    properties.append({"name": labels[level] + " - Additional Sounds", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP})
    added_group = true
   var label := path.trim_prefix("res://assets/audio/").trim_prefix("res://assets/menu/sounds/").get_basename().replace("/", " - ").replace("_", " ").capitalize() + " Volume Db"
   properties.append({"name": "additional_sounds/" + label, "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE, "hint_string": "-60,24,0.5", "usage": PROPERTY_USAGE_EDITOR})
 return properties

func _path_for_property(property: StringName) -> String:
 if not str(property).begins_with("additional_sounds/"):
  return ""
 for path: String in _additional_files.values():
  var label := path.trim_prefix("res://assets/audio/").trim_prefix("res://assets/menu/sounds/").get_basename().replace("/", " - ").replace("_", " ").capitalize() + " Volume Db"
  if property == "additional_sounds/" + label:
   return path
 return ""

func _get(property: StringName) -> Variant:
 if property == &"preview_sound":
  return _preview_paths().find(selected_preview_sound_path)
 var path := _path_for_property(property)
 if not path.is_empty():
  return additional_sound_volumes_db.get(path, 0.0)
 return null

func _set(property: StringName, value: Variant) -> bool:
 if property == &"preview_sound":
  var paths := _preview_paths()
  if int(value) >= 0 and int(value) < paths.size():
   _stop_preview()
   selected_preview_sound_path = paths[int(value)]
  return true
 var path := _path_for_property(property)
 if path.is_empty():
  return false
 additional_sound_volumes_db[path] = float(value)
 return true

func _preview_paths() -> Array[String]:
 var found: Dictionary = {}
 _collect_preview_files("res://assets/audio", found)
 _collect_preview_files("res://assets/menu/sounds", found)
 _collect_preview_files("res://assets/minigames", found)
 var paths: Array[String] = []
 for path: String in found:
  if _background_path(path) != (audio_category == 1):
   continue
  var key: String = CLIPS.get(path.get_file().get_basename(), "")
  var level: int = PROPERTY_LEVELS.get(key + "_volume_db", _file_level(path))
  if scene_audio_level == 0 or level == 0 or level == scene_audio_level:
   paths.append(path)
 paths.sort()
 return paths

func _collect_preview_files(folder: String, found: Dictionary) -> void:
 var dir := DirAccess.open(folder)
 if dir == null:
  return
 for child in dir.get_directories():
  _collect_preview_files(folder.path_join(child), found)
 for file in dir.get_files():
  if file.get_extension().to_lower() in ["wav", "mp3", "ogg"]:
   found[folder.path_join(file)] = true

func _play_preview(override_key: String = "") -> void:
 _stop_preview()
 if not is_inside_tree() or not ResourceLoader.exists(selected_preview_sound_path):
  push_warning("Select an imported sound in Audio Preview first.")
  return
 _refresh_additional_files()
 _preview_key = override_key if not override_key.is_empty() else CLIPS.get(selected_preview_sound_path.get_file().get_basename(), _additional_key(selected_preview_sound_path))
 _preview_base_db = PREVIEW_BASE_DB.get(_preview_key, new_sound_preview_base_db)
 if selected_preview_sound_path.ends_with("scary_temple_ambience.mp3"):
  _preview_base_db = -27.0
 if _background_path(selected_preview_sound_path) and not CLIPS.has(selected_preview_sound_path.get_file().get_basename()):
  _preview_base_db = -15.0 if selected_preview_sound_path.get_file() in ["ancient_raga_bed.wav", "darkest_child.mp3"] else -6.0
 elif selected_preview_sound_path.contains("/mixed/"):
  _preview_base_db = -1.0
 elif selected_preview_sound_path.get_file() in ["paper.wav", "select.wav", "tutorial_chime.wav"]:
  _preview_base_db = {"paper.wav": -8.0, "select.wav": -15.0, "tutorial_chime.wav": -21.0}[selected_preview_sound_path.get_file()]
 elif selected_preview_sound_path.get_file() in ["bridge_creak.ogg", "cage_gate_open.ogg", "lava_loop.mp3", "quicksand_step.wav", "quicksand_land.wav", "cow_moo.mp3"]:
  # Bridge and landing levels vary with impact; audition a medium contact.
  _preview_base_db = {"bridge_creak.ogg": -18.0, "cage_gate_open.ogg": -10.0, "lava_loop.mp3": -2.0, "quicksand_step.wav": -8.0, "quicksand_land.wav": -8.5, "cow_moo.mp3": -12.0}[selected_preview_sound_path.get_file()]
 if _preview_key == "stone_footsteps" and scene_audio_level in [2, 4]:
  _preview_base_db = 5.4
 _preview_output_bus = StringName("InspectorPreviewOutput_%s" % get_instance_id())
 _preview_mix_bus = StringName("InspectorPreviewMix_%s" % get_instance_id())
 _ensure_preview_bus(_preview_output_bus, &"Master", false)
 _ensure_preview_bus(_preview_mix_bus, _preview_output_bus, true)
 _apply_preview_output()
 _preview_player = AudioStreamPlayer.new()
 _preview_player.name = "InspectorAudioPreview"
 _preview_player.set_meta("inspector_audio_preview", true)
 _preview_player.stream = load(selected_preview_sound_path).duplicate()
 if _preview_player.stream is AudioStreamMP3 or _preview_player.stream is AudioStreamOggVorbis:
  _preview_player.stream.loop = false
 _preview_player.bus = _preview_mix_bus
 add_child(_preview_player)
 _update_preview_volume()
 _preview_player.play()

func _ensure_preview_bus(bus_name: StringName, send: StringName, limited: bool) -> void:
 if AudioServer.get_bus_index(bus_name) >= 0:
  return
 AudioServer.add_bus()
 var index := AudioServer.bus_count - 1
 AudioServer.set_bus_name(index, bus_name)
 AudioServer.set_bus_send(index, send)
 if limited:
  var limiter := AudioEffectLimiter.new()
  limiter.ceiling_db = -1.0
  AudioServer.add_bus_effect(index, limiter)

func _update_preview_volume() -> void:
 if not is_instance_valid(_preview_player):
  return
 var category := ambience_music_volume_db if _is_ambience(_preview_key) else sound_effects_volume_db
 var individual: float = PREVIEW_BASE_DB.get(_preview_key, 0.0)
 if _additional_files.has(_preview_key):
  individual = additional_sound_volumes_db.get(selected_preview_sound_path, 0.0)
 else:
  individual = get(_preview_key + "_volume_db")
 _preview_player.volume_db = _preview_base_db + master_volume_db + category + individual
 AudioServer.set_bus_mute(AudioServer.get_bus_index(_preview_mix_bus), master_volume_db <= -60.0 or category <= -60.0 or individual <= -60.0)

func _apply_preview_output() -> void:
 # Game preferences are applied after the limiter by the game's Master bus.
 # Mirror that output gain without changing the editor's Master bus.
 var config := ConfigFile.new()
 config.load("user://preferences.cfg")
 var volume := clampf(float(config.get_value("preferences", "volume", 80.0)), 0.0, 100.0)
 var output_index := AudioServer.get_bus_index(_preview_output_bus)
 var master_index := AudioServer.get_bus_index(&"Master")
 AudioServer.set_bus_volume_db(output_index, linear_to_db(maxf(volume / 100.0, 0.0001)) - AudioServer.get_bus_volume_db(master_index))
 AudioServer.set_bus_mute(output_index, bool(config.get_value("preferences", "muted", false)) or volume <= 0.0)

func _stop_preview() -> void:
 if is_instance_valid(_preview_player):
  _preview_player.stop()
  _preview_player.queue_free()
 _preview_player = null

func _cleanup_preview_buses() -> void:
 for bus_name in [_preview_mix_bus, _preview_output_bus]:
  var index := AudioServer.get_bus_index(bus_name)
  if index > 0:
   AudioServer.remove_bus(index)

func _play_preview_for_property(property: StringName) -> void:
 var path := _path_for_property(property)
 var key := str(property).trim_suffix("_volume_db")
 if not path.is_empty():
  selected_preview_sound_path = path
  _play_preview()
  return
 if key in ["master", "sound_effects", "ambience_music", "new_sound_preview_base_db"]:
  _play_preview()
  return
 var wanted := "lord_of_flames_slash_4" if key == "special_sword" else ""
 for clip: String in CLIPS:
  if CLIPS[clip] == key:
   wanted = clip
   break
 var files: Dictionary = {}
 _collect_preview_files("res://assets/audio", files)
 _collect_preview_files("res://assets/menu/sounds", files)
 _collect_preview_files("res://assets/minigames", files)
 for file: String in files:
  if file.get_file().get_basename() == wanted:
   selected_preview_sound_path = file
   _play_preview(key)
   return
 # Generic effects/music sliders audition the selected sample.
 _play_preview()
