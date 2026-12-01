extends SceneTree
## Exercise the complete authored subtitle set at both accessibility sizes.
const Subtitles = preload("res://scripts/intro/subtitle_player.gd")
var failures: int = 0
var checked_lines: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run_checks() -> void:
	var preferences: Node = root.get_node("Preferences")
	var original_large: bool = preferences.values.large_subtitles
	for large: bool in [false, true]:
		preferences.values.large_subtitles = large
		for filename: String in DirAccess.get_files_at("res://data"):
			if not filename.ends_with(".json"): continue
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + filename))
			var subtitle = Subtitles.new()
			root.add_child(subtitle)
			subtitle.configure(data.get("settings", {}).get("subtitles", {}))
			for scene: Dictionary in data.get("scenes", []):
				for line: Dictionary in scene.get("subtitles", []):
					checked_lines += 1
					subtitle.reset([line])
					var at: float = float(line.get("t", 0)) + 0.1
					subtitle.update_time(at)
					await process_frame
					subtitle.update_time(at)
					var context: String = filename + ": " + str(line.get("text", ""))
					check(subtitle.get_content_height() <= subtitle.size.y, "Clipped caption: " + context)
					check(subtitle.position.y > 90, "Caption overlaps upper letterbox: " + context)
					check(subtitle.position.y + subtitle.size.y <= 982, "Caption overlaps skip hint: " + context)
					var narrator: bool = str(line.get("speaker", "narrator")) == "narrator"
					check((subtitle.prefix_length > 0) != narrator, "Incorrect speaker visibility: " + context)
					check(subtitle.get_theme_color("default_color") == Subtitles.IVORY, "Unreadable dialogue color: " + context)
					subtitle.update_time(float(line.get("t", 0)) + 0.5 + float(line.get("hold", 3)) + float(subtitle.line_length) / float(line.get("characters_per_second", subtitle.speed)))
					check(subtitle.modulate.a == 0, "Caption does not fade out: " + context)
			var font: Font = subtitle.get_theme_font("normal_font")
			check(font.has_char(0x101) and font.has_char(0x15b) and font.has_char(0x2013), "Font missing story accents")
			subtitle.reset([])
			check(subtitle.modulate.a == 0 and subtitle.prefix_length == 0, "Speaker survives scene reset")
			subtitle.free()
	preferences.values.large_subtitles = original_large
	print("Cutscene typography: %d lines checked; %d failures" % [checked_lines, failures])
	quit(1 if failures else 0)
