extends RichTextLabel
## Shared storybook captions using the menu title font.
const STORY_FONT = preload("res://assets/menu/fonts/GrenzeGotisch.ttf")
const READING_WORDS_PER_SECOND: float = 3.0
const MINIMUM_DISPLAY_SECONDS: float = 1.5
const READING_BUFFER_SECONDS: float = 0.6
const MINIMUM_FULL_TEXT_HOLD: float = 0.7
const INK = Color("121019")
const IVORY = Color("fff1d6")
const SPEAKER_NAMES = {
	"vikram": "Vikram", "betal": "Betal", "betal_whisper": "Betal",
	"umar": "Umar", "marvi": "Marvi", "nachiketa": "Nachiketa",
	"father": "Vajashravasa", "yama": "Yama", "pabuji": "Pabuji",
	"sorcerer": "The Ascetic", "ascetic": "The Ascetic", "messenger": "Messenger",
}

var timeline_rate: float = 1.0
var lines: Array = []
var cursor: int = -1
var speed: float = 38.0
var fade_seconds: float = 0.3
var line_length: int = 0
var prefix_length: int = 0
var default_font_size: int = 44
var accessibility_size_offset: int = 0

func configure(settings: Dictionary) -> void:
	position = Vector2(240, 838)
	size = Vector2(1440, 144)
	bbcode_enabled = false
	scroll_active = false
	fit_content = false
	visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	default_font_size = int(settings.get("font_size", 44))
	if has_node("/root/Preferences") and get_node("/root/Preferences").values.large_subtitles:
		accessibility_size_offset = 10
	add_theme_font_override("normal_font", STORY_FONT)
	add_theme_font_size_override("normal_font_size", default_font_size + accessibility_size_offset)
	add_theme_color_override("default_color", IVORY)
	add_theme_color_override("font_outline_color", INK)
	add_theme_constant_override("outline_size", 6)
	add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	add_theme_constant_override("shadow_offset_x", 3)
	add_theme_constant_override("shadow_offset_y", 5)
	add_theme_constant_override("shadow_outline_size", 3)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed = float(settings.get("characters_per_second", 38.0))
	fade_seconds = float(settings.get("fade", 0.3))
	reset([])

func reading_duration(line: Dictionary) -> float:
	var reveal: float = maxf(1.0, float(line.get("characters_per_second", speed)))
	var content: String = str(line.get("text", "")).strip_edges()
	var word_count: int = content.replace("\n", " ").replace("\t", " ").split(" ", false).size()
	var reveal_seconds: float = float(content.length()) / reveal
	# Reading starts during the reveal; longer sentences earn more screen time.
	var reading_seconds: float = READING_BUFFER_SECONDS + float(word_count) / READING_WORDS_PER_SECOND
	return maxf(MINIMUM_DISPLAY_SECONDS, maxf(reading_seconds, reveal_seconds + MINIMUM_FULL_TEXT_HOLD)) + fade_seconds

func playback_rate(scene_lines: Array, scene_end: float) -> float:
	var rate: float = 1.0
	for index: int in range(scene_lines.size()):
		var line: Dictionary = scene_lines[index]
		if str(line.get("text", "")).is_empty():
			continue
		var next_at: float = float(scene_lines[index + 1].get("t", scene_end)) if index + 1 < scene_lines.size() else scene_end
		var available: float = maxf(0.01, next_at - float(line.get("t", 0.0)))
		rate = minf(rate, available / reading_duration(line))
	return rate

func reset(scene_lines: Array) -> void:
	lines = scene_lines
	cursor = -1
	text = ""
	line_length = 0
	prefix_length = 0
	modulate.a = 0.0

func update_time(time: float) -> void:
	while cursor + 1 < lines.size() and time >= float(lines[cursor + 1].get("t", 0.0)):
		cursor += 1
		var next_line: Dictionary = lines[cursor]
		var speaker: String = str(next_line.get("speaker", "narrator")).strip_edges().to_lower()
		var content: String = str(next_line.get("text", ""))
		line_length = content.length()
		var prefix: String = ""
		if not speaker in ["", "narrator", "narration", "caption"] and not content.is_empty():
			prefix = str(next_line.get("speaker_name", SPEAKER_NAMES.get(speaker, speaker.capitalize()))) + ": "
		prefix_length = prefix.length()
		# Use the text API so dialogue containing BBCode-like brackets stays literal.
		clear()
		add_text(prefix + content)
		var font_size: int = int(next_line.get("font_size", default_font_size)) + accessibility_size_offset
		add_theme_font_size_override("normal_font_size", font_size)
	if cursor < 0:
		return
	# Grow upward for long lines and large subtitles, leaving the skip UI clear.
	size.y = maxf(144.0, float(get_content_height()))
	position.y = 982.0 - size.y
	var line: Dictionary = lines[cursor]
	var elapsed: float = (time - float(line.get("t", 0.0))) / maxf(0.01, timeline_rate)
	var reveal: float = maxf(1.0, float(line.get("characters_per_second", speed)))
	visible_characters = prefix_length + mini(line_length, int(elapsed * reveal))
	var end: float = reading_duration(line) - fade_seconds
	# Keep the lettering opaque while holding, including whispered dialogue.
	modulate.a = (1.0 - clampf((elapsed - end) / maxf(0.01, fade_seconds), 0.0, 1.0)) if line_length > 0 else 0.0
