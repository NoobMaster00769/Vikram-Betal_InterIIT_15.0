extends RichTextLabel

var lines: Array = []
var cursor: int = -1
var speed: float = 38.0
var fade_seconds: float = 0.3
var narrator_color: Color = Color("e8dcc3")
var betal_color: Color = Color("3fd0c9")
var line_length: int = 0
var speaker_colors: Dictionary = {}
var default_font_size: int = 44
var accessibility_size_offset: int = 0

func configure(settings: Dictionary) -> void:
	position = Vector2(240, 838)
	size = Vector2(1440, 142)
	bbcode_enabled = false
	scroll_active = false
	fit_content = false
	# Lay out the full line first so revealing characters cannot recenter or rewrap it.
	visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("normal_font_size", int(settings.get("font_size", 44)))
	add_theme_font_size_override("italics_font_size", int(settings.get("font_size", 44)))
	default_font_size = int(settings.get("font_size", 44))
	if has_node("/root/Preferences") and get_node("/root/Preferences").values.large_subtitles:
		accessibility_size_offset = 10
		add_theme_font_size_override("normal_font_size", int(settings.get("font_size", 44)) + 10)
		add_theme_font_size_override("italics_font_size", int(settings.get("font_size", 44)) + 10)
	add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	add_theme_constant_override("shadow_offset_x", 3)
	add_theme_constant_override("shadow_offset_y", 4)
	speed = float(settings.get("characters_per_second", 38.0))
	fade_seconds = float(settings.get("fade", 0.3))
	narrator_color = Color(settings.get("narrator_color", "#E8DCC3"))
	betal_color = Color(settings.get("betal_color", "#3FD0C9"))
	speaker_colors = settings.get("speaker_colors", {"umar":"#E8A0A0", "marvi":"#E8DCC3"})
	var font_path: String = str(settings.get("font", ""))
	if not font_path.is_empty() and ResourceLoader.exists(font_path):
		var font: Font = load(font_path) as Font
		if font != null:
			add_theme_font_override("normal_font", font)

func reset(scene_lines: Array) -> void:
	lines = scene_lines
	cursor = -1
	text = ""
	line_length = 0
	modulate.a = 0.0

func update_time(time: float) -> void:
	while cursor + 1 < lines.size() and time >= float(lines[cursor + 1].get("t", 0.0)):
		cursor += 1
		var next_line: Dictionary = lines[cursor]
		var content: String = str(next_line.get("text", ""))
		var speaker: String = str(next_line.get("speaker", "narrator"))
		var character: bool = speaker in ["character", "umar", "marvi", "nachiketa", "father", "yama", "vikram", "sorcerer", "ascetic", "betal_whisper"]
		var font_size: int = int(next_line.get("font_size", default_font_size)) + accessibility_size_offset
		add_theme_font_size_override("normal_font_size", font_size)
		add_theme_font_size_override("italics_font_size", font_size)
		bbcode_enabled = character
		if character:
			content = "“" + content + "”"
		line_length = content.length()
		text = "[i]" + content.replace("[", "[lb]") + "[/i]" if character else content
		horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var color: Color = betal_color if speaker == "betal" else narrator_color
		if speaker_colors.has(speaker):
			color = Color(speaker_colors[speaker])
		add_theme_color_override("default_color", color)
	if cursor < 0:
		return
	var line: Dictionary = lines[cursor]
	var elapsed: float = time - float(line.get("t", 0.0))
	var reveal: float = float(line.get("characters_per_second", speed))
	visible_characters = mini(line_length, int(elapsed * reveal))
	var end: float = float(line.get("hold", 3.0)) + float(line_length) / reveal
	modulate.a = float(line.get("alpha", 1.0)) * (1.0 - clampf((elapsed - end) / fade_seconds, 0.0, 1.0))
