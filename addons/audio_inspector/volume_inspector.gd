@tool
extends EditorInspectorPlugin
func _can_handle(object: Object) -> bool:
 return object is Node and object.get_script() != null and object.get_script().resource_path in ["res://scripts/scene_audio_settings.gd", "res://scripts/background_music_settings.gd"]
func _parse_property(_object: Object, type: Variant.Type, name: String, _hint: PropertyHint, _hint_text: String, _usage: int, _wide: bool) -> bool:
 if type != TYPE_FLOAT or not (name.ends_with("_volume_db") or name.begins_with("additional_sounds/") or name == "new_sound_preview_base_db"):
  return false
 add_property_editor(name, VolumePreviewEditor.new())
 return true
class VolumePreviewEditor extends EditorProperty:
 var slider := HSlider.new()
 var number := SpinBox.new()
 var play := Button.new()
 var stop := Button.new()
 var updating := false
 func _init() -> void:
  var row := HBoxContainer.new()
  row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
  slider.min_value = -60.0
  slider.max_value = 24.0
  slider.step = 0.5
  slider.custom_minimum_size.x = 55
  slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
  number.min_value = -60.0
  number.max_value = 24.0
  number.step = 0.5
  number.suffix = " dB"
  number.custom_minimum_size.x = 78
  play.text = "\u25b6"
  play.tooltip_text = "Play this sound at its configured game volume"
  stop.text = "\u25a0"
  stop.tooltip_text = "Stop sound preview"
  for control in [slider, number, play, stop]:
   row.add_child(control)
   add_focusable(control)
  add_child(row)
  slider.value_changed.connect(_value_changed)
  number.value_changed.connect(_value_changed)
  play.pressed.connect(_play)
  stop.pressed.connect(_stop)
 func _value_changed(value: float) -> void:
  if updating:
   return
  updating = true
  slider.value = value
  number.value = value
  updating = false
  emit_changed(get_edited_property(), value)
 func _update_property() -> void:
  var object := get_edited_object()
  if object == null:
   return
  updating = true
  var value: float = object.get(get_edited_property())
  slider.value = value
  number.value = value
  updating = false
 func _play() -> void:
  var object := get_edited_object()
  if object != null:
   object.call("_play_preview_for_property", get_edited_property())
 func _stop() -> void:
  var object := get_edited_object()
  if object != null:
   object.call("_stop_preview")
