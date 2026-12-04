extends RefCounted
## Shared strip loader. Imported assets keep their original pixel alignment.
const MOUNTED_TRANSITIONS := [["raise","Raise",12,false],["stop","Stop",12,false],["dismount","MountOff",10,false],["mount","MountOn",10,false],["death","Death",12,false]]
const SLOPE_CLIPS := [[&"idle",0,3],[&"walk",3,8],[&"attack",11,4],[&"attack_down",15,5]]
# Bottom edge of the supporting boot in each 64 px slope cell, relative to the feet.
const SLOPE_SOLES := {
 &"_uphill": [Vector2i(-9,5),Vector2i(-9,5),Vector2i(-9,5),Vector2i(-8,5),Vector2i(0,1),Vector2i(-5,4),Vector2i(-8,4),Vector2i(-4,2),Vector2i(-2,1),Vector2i(-5,4),Vector2i(-8,4),Vector2i(-6,4),Vector2i(-6,4),Vector2i(-10,5),Vector2i(-10,5),Vector2i(-8,4),Vector2i(-8,4),Vector2i(-8,4),Vector2i(-9,5),Vector2i(-8,4)],
 &"_downhill": [Vector2i(6,3),Vector2i(6,3),Vector2i(6,3),Vector2i(4,1),Vector2i(0,-1),Vector2i(4,0),Vector2i(6,3),Vector2i(2,0),Vector2i(-2,-1),Vector2i(4,0),Vector2i(6,3),Vector2i(8,4),Vector2i(8,4),Vector2i(8,4),Vector2i(8,4),Vector2i(8,4),Vector2i(8,4),Vector2i(8,4),Vector2i(8,4),Vector2i(8,4)],
}

static func strip(folder: String, entries: Array, cell: int = 64, cell_height: int = 0) -> SpriteFrames:
 var frames := SpriteFrames.new()
 frames.remove_animation("default")
 for entry in entries:
  var key: StringName = entry[0]
  var height: int = int(entry[4]) if entry.size() > 4 else (cell_height if cell_height > 0 else cell)
  var filename: String = entry[1]
  if filename.get_extension().is_empty():
   filename += ".png"
  var sheet: Texture2D = load(folder.path_join(filename))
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
 var spear := strip("res://assets/Pabuji-Mounted-Spear", [
  ["idle","RiderIdle",6,true],["run","RiderRun",12,true],["recoil","RiderRecoil",25,false],
  ["attack_idle","FrontalIdle",12,false],["attack","FrontalRun",12,false]])
 for animation in spear.get_animation_names():
  frames.add_animation(animation)
  var fps := spear.get_animation_speed(animation)
  frames.set_animation_speed(animation,fps)
  frames.set_animation_loop(animation,spear.get_animation_loop(animation))
  var timing: Array = []
  if animation in [&"attack", &"attack_idle"]:
   timing = [75,70,128,60,60,107,75,92]
  for i in spear.get_frame_count(animation):
   var weight := 1.0 if timing.is_empty() else float(timing[i]) * fps / 1000.0
   frames.add_frame(animation,spear.get_frame_texture(animation,i),weight)
 return frames

static func on_foot() -> SpriteFrames:
 var frames := strip("res://assets/pabuji/updated/on_foot", [["idle","Idle",6,true],["run","Run",12,true],["walk","Walk",10,true],["jump","JumpStanding.svg",12,false],["fall","JumpStanding.svg",12,false],["run_jump","JumpRunning.svg",12,false],["run_fall","JumpRunning.svg",12,false],["attack","Sword-Combo",16,false],["attack_down","Sword-Combo",17,false],["death","Death",12,false,64]],64,48)
 for animation in frames.get_animation_names():
  for index in frames.get_frame_count(animation):
   var frame := frames.get_frame_texture(animation, index) as AtlasTexture
   frame.filter_clip = true
 # Each click plays one complete cut, rather than a whole nine-frame combo for one hit.
 for i in 5:
  frames.remove_frame("attack",4)
 for i in 4:
  frames.remove_frame("attack_down",0)
 for i in 4:
  frames.remove_frame("jump",4)
  frames.remove_frame("fall",0)
  frames.remove_frame("run_jump",4)
  frames.remove_frame("run_fall",0)
 for suffix: StringName in SLOPE_SOLES:
  var sheet := preload("res://assets/pabuji/updated/on_foot/Uphill.png") if suffix == &"_uphill" else preload("res://assets/pabuji/updated/on_foot/Downhill.png")
  for clip in SLOPE_CLIPS:
   var animation := StringName(String(clip[0]) + String(suffix))
   frames.add_animation(animation)
   frames.set_animation_speed(animation, frames.get_animation_speed(clip[0]))
   frames.set_animation_loop(animation, frames.get_animation_loop(clip[0]))
   for index in range(clip[1], clip[1] + clip[2]):
    var frame := AtlasTexture.new()
    frame.atlas = sheet
    frame.region = Rect2(index * 64, 0, 64, 64)
    frame.filter_clip = true
    frames.add_frame(animation, frame)
 return frames

static func foot_bandit(skin: String = "Short-Hair") -> SpriteFrames:
 var frames := strip("res://assets/bandits/%s/on_foot" % skin, [["idle","Idle",6,true],["run","Run",12,true],["attack","Sword-Combo",16,false],["death","Death",12,false,64]],64,48)
 for i in 5:
  frames.remove_frame("attack",4)
 return frames
