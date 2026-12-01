extends RefCounted
## Shared strip loader. Imported assets keep their original pixel alignment.
const MOUNTED_TRANSITIONS := [["raise","Raise",12,false],["stop","Stop",12,false],["dismount","MountOff",10,false],["mount","MountOn",10,false],["death","Death",12,false]]

static func strip(folder: String, entries: Array, cell: int = 64, cell_height: int = 0) -> SpriteFrames:
 var frames := SpriteFrames.new()
 frames.remove_animation("default")
 for entry in entries:
  var key: StringName = entry[0]
  var height: int = int(entry[4]) if entry.size() > 4 else (cell_height if cell_height > 0 else cell)
  var sheet: Texture2D = load(folder.path_join(entry[1] + ".png"))
  frames.add_animation(key)
  frames.set_animation_speed(key, float(entry[2]))
  frames.set_animation_loop(key, bool(entry[3]))
  for i in int(sheet.get_width()) / cell:
   var frame := AtlasTexture.new()
   frame.atlas = sheet
   frame.region = Rect2(i * cell, 0, cell, height)
   frames.add_frame(key, frame)
 return frames

static func mounted(folder: String) -> SpriteFrames:
 return strip(folder, MOUNTED_TRANSITIONS + [["idle","Idle",8,true],["run","Run",12,true],["attack","SlashForward",15,false],["attack_down","SlashDown",15,false]])

static func pabuji_mounted() -> SpriteFrames:
 var frames := strip("res://assets/pabuji/updated/mounted", MOUNTED_TRANSITIONS)
 var spear := strip("res://assets/Pabuji-Mounted-Spear", [["idle","Idle",6,true],["run","Run",12,true],["attack_idle","StabForwardIdle",12,false],["attack","StabForwardRun",12,false]])
 for animation in spear.get_animation_names():
  frames.add_animation(animation)
  frames.set_animation_speed(animation,spear.get_animation_speed(animation))
  frames.set_animation_loop(animation,spear.get_animation_loop(animation))
  for i in spear.get_frame_count(animation):
   frames.add_frame(animation,spear.get_frame_texture(animation,i))
 return frames

static func on_foot() -> SpriteFrames:
 var frames := strip("res://assets/pabuji/updated/on_foot", [["idle","Idle",6,true],["run","Run",12,true],["walk","Walk",10,true],["jump","Jump",12,false],["fall","Jump",12,false],["attack","Sword-Combo",16,false],["attack_down","Sword-Combo",17,false],["death","Death",12,false,64]],64,48)
 # Each click plays one complete cut, rather than a whole nine-frame combo for one hit.
 for i in 5:
  frames.remove_frame("attack",4)
 for i in 4:
  frames.remove_frame("attack_down",0)
 for i in 4:
  frames.remove_frame("jump",4)
  frames.remove_frame("fall",0)
 return frames

static func foot_bandit(skin: String = "Short-Hair") -> SpriteFrames:
 var frames := strip("res://assets/bandits/%s/on_foot" % skin, [["idle","Idle",6,true],["run","Run",12,true],["attack","Sword-Combo",16,false],["death","Death",12,false,64]],64,48)
 for i in 5:
  frames.remove_frame("attack",4)
 return frames
