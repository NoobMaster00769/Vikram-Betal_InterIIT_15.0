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
	var timing = Subtitles.new()
	root.add_child(timing)
	timing.configure({})
	var short_line: Dictionary = {"text": "Come with me", "hold": 4.5}
	var long_line: Dictionary = {"text": "Come with me through the forest and listen carefully to the story I am about to tell you tonight."}
	check(timing.reading_duration(short_line) < 2.5, "Three words linger too long")
	check(timing.reading_duration(long_line) > timing.reading_duration(short_line) + 3.0, "Long dialogue needs more reading time")
	check(timing.playback_rate([short_line], 3.0) == 1.0, "Short captions unnecessarily slow the scene")
	timing.free()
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
			check(subtitle.get_theme_font("normal_font") == Subtitles.STORY_FONT, "Dialogue must use the menu title font")
			check(subtitle.get_theme_constant("shadow_offset_y") >= 5, "Missing subtitle shadow")
			for scene: Dictionary in data.get("scenes", []):
				var scene_lines: Array = scene.get("subtitles", [])
				var scene_end: float = minf(float(scene.get("duration", 6)), minf(float(scene.get("advance_at", INF)), float(scene.get("finish_at", INF))))
				subtitle.timeline_rate = subtitle.playback_rate(scene_lines, scene_end)
				for index: int in range(scene_lines.size()):
					var line: Dictionary = scene_lines[index]
					if str(line.get("text", "")).is_empty(): continue
					var next_at: float = float(scene_lines[index + 1].get("t", scene_end)) if index + 1 < scene_lines.size() else scene_end
					var available: float = (next_at - float(line.get("t", 0))) / subtitle.timeline_rate
					check(available + 0.001 >= subtitle.reading_duration(line), "Scene interrupts reading: " + filename)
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
					subtitle.update_time(float(line.get("t", 0)) + (subtitle.reading_duration(line) - subtitle.fade_seconds - 0.05) * subtitle.timeline_rate)
					check(subtitle.visible_characters == subtitle.prefix_length + subtitle.line_length and subtitle.modulate.a == 1.0, "Caption not fully readable during hold: " + context)
					subtitle.update_time(float(line.get("t", 0)) + (0.5 + subtitle.reading_duration(line)) * subtitle.timeline_rate)
					check(subtitle.modulate.a == 0, "Caption does not fade out: " + context)
			var font: Font = subtitle.get_theme_font("normal_font")
			check(font.has_char(0x101) and font.has_char(0x15b) and font.has_char(0x2013), "Font missing story accents")
			subtitle.reset([])
			check(subtitle.modulate.a == 0 and subtitle.prefix_length == 0, "Speaker survives scene reset")
			subtitle.free()
	preferences.values.large_subtitles = original_large
	print("Cutscene typography: %d lines checked; %d failures" % [checked_lines, failures])
	quit(1 if failures else 0)
