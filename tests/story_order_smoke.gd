extends SceneTree

const ORDER = ["nachiketa", "marvi", "pabuji"]
const CAPTIONS = ["A choice.", "A homeland.", "A promise."]
var failures: int = 0

func _initialize() -> void:
	call_deferred("run_checks")

func read_data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + name + ".json"))

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func run_checks() -> void:
	var stories: Array = read_data("forest_tales").stories
	for i: int in range(3):
		check(stories[i].id == ORDER[i], "Playable tale %d is %s" % [i+1, ORDER[i]])
	for name: String in ["intro_sequence", "betal_tree_encounter"]:
		var montage: Dictionary = {}
		for scene: Dictionary in read_data(name).scenes:
			if scene.id == "S6": montage = scene
		for i: int in range(3):
			var cut: Dictionary = montage.cuts[i]
			check(cut.tale_id == ORDER[i] and cut.text[0].text == CAPTIONS[i], name + " panel %d matches the playable order" % (i+1))
			check(float(cut.cut_fade) >= .3 and not cut.on_enter.has("flash"), name + " panel %d fades without a flash" % (i+1))
	var ending: Dictionary = read_data("boss_defeat").scenes[2]
	var subjects: Array = ending.layers.filter(func(layer: Dictionary) -> bool: return layer.has("tale_id"))
	subjects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.show_at) < float(b.show_at))
	var paths: Array = ["s06c_yama_buffalo.png", "s06b_subject.png", "s06a_subject.png"]
	for i: int in range(3):
		check(subjects[i].tale_id == ORDER[i] and str(subjects[i].path).ends_with(paths[i]), "Outro portrait %d shows %s" % [i+1, ORDER[i]])
		check(ending.text[i].text == CAPTIONS[i], "Outro caption %d matches its portrait" % (i+1))
	check(ending.subtitles[0].text.begins_with("A choice. A homeland. A promise."), "Outro narration follows the same order")
	var expected: Dictionary = {"intro_opening":"Ritual", "betal_tree_encounter":"Night of Chaos", "nachiketa_intro":"Thunderbird", "nachiketa_mid":"Long Note Two", "marvi_intro":"Sovereign", "pabuji_intro":"Eastern Thought", "betal_reveal":"Lightless Dawn", "bow_trap":"Intrepid", "boss_defeat":"At Rest", "credits":"At Rest"}
	for name: String in expected:
		var score: Dictionary = read_data(name).settings.score
		check(score.title == expected[name] and score.artist == "Kevin MacLeod", name + " uses the approved replacement")
	var credits: Dictionary = read_data("credits")
	var credit_text: String = ""
	for block: Dictionary in credits.scenes[0].credits.blocks:
		credit_text += str(block.text) + "\n"
	check(credit_text.find("Nachiketa") < credit_text.find("Marvi") and credit_text.find("Marvi") < credit_text.find("Pabuji"), "Credits list the tales in playable order")
	for title: String in expected.values():
		check(credit_text.contains(title), "Credits attribute " + title)
	check(credit_text.contains("creativecommons.org/licenses/by/4.0/"), "Credits include the music license")
	print("STORY ORDER CHECKS: %d failure(s)" % failures)
	quit(1 if failures else 0)
