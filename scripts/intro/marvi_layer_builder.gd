extends "res://scripts/intro/pabuji_layer_builder.gd"

const Sparkle = preload("res://scripts/intro/sparkle.gd")
const DesertProps = preload("res://scripts/intro/desert_props.gd")
var group_records: Array[Dictionary] = []
var sparkles: Array[Node2D] = []
var props: Node2D

func scene_layers(scene: Dictionary) -> Array:
	var layers: Array = super.scene_layers(scene)
	var templates: Dictionary = settings.get("layer_groups", {})
	for group: Dictionary in scene.get("groups", []):
		var definition: Dictionary = templates.get(str(group.get("template", "")), {})
		layers.append_array(definition.get("layers", []))
	return layers

func build(root: Node2D, scene: Dictionary) -> void:
	group_records.clear()
	sparkles.clear()
	props = null
	var expanded: Dictionary = scene.duplicate(true)
	var retained: Array = expanded.get("retain_paths", [])
	for layer: Dictionary in scene_layers(scene):
		retained.append(str(layer.get("path", "")))
	expanded.retain_paths = retained
	super.build(root, expanded)
	for group: Dictionary in scene.get("groups", []):
		build_group(root, group)
	for sparkle_data: Dictionary in scene.get("sparkles", []):
		var sparkle: Node2D = Sparkle.new()
		root.add_child(sparkle)
		sparkle.configure(sparkle_data)
		sparkles.append(sparkle)
		anchors.append({"name":sparkle.name, "node":sparkle})
	if scene.has("pot_break") or scene.has("rolling_pot"):
		props = DesertProps.new()
		root.add_child(props)
		props.configure(scene)

func build_group(root: Node2D, data: Dictionary) -> void:
	var definition: Dictionary = settings.get("layer_groups", {}).get(str(data.get("template", "")), {})
	var group: Node2D = Node2D.new()
	group.name = str(data.get("id", "LayerGroup"))
	group.z_index = int(data.get("z", 15))
	var pivot: Vector2 = vec(data.get("pivot", [.5,.5])) * SCREEN - SCREEN * .5
	group.position = pivot
	group.scale = Vector2.ONE * float(data.get("scale", 1.0))
	root.add_child(group)
	var ordinal: int = 0
	for layer: Dictionary in definition.get("layers", []):
		var copy: Dictionary = layer.duplicate(true)
		copy.drift = 0.0
		if data.has("tint"):
			copy.tint = str(data.tint)
			copy.depth = "far"
		if not data.get("shadow", true):
			copy.erase("shadow")
			copy.erase("rim")
		var begin: int = records.size()
		build_layer(group, copy)
		for index: int in range(begin, records.size()):
			var record: Dictionary = records[index]
			var node: Node2D = record.node
			node.position -= pivot
			record.base = node.position
			node.z_index = ordinal
		ordinal += 1
	group_records.append({"node":group,"base":pivot,"drift":float(data.get("drift", 0))})
	anchors.append({"name":str(group.name) + "_pivot", "node":group})

func build_layer(root: Node2D, data: Dictionary) -> void:
	if not data.get("scatter_halves", false):
		super.build_layer(root, data)
		return
	for index: int in range(2):
		var part: Dictionary = data.duplicate(true)
		part.erase("scatter_halves")
		part.id = str(data.id) + ("_left" if index == 0 else "_right")
		part.clip_x = [0.0, .5] if index == 0 else [.5, 1.0]
		part.travel = {"from":[0,0], "to":[-120 if index == 0 else 160,0], "t":.2, "duration":2.0, "stepped":true}
		super.build_layer(root, part)

func update(time: float, fraction: float, direction: float, stepped: float) -> void:
	super.update(time, fraction, direction, stepped)
	for record: Dictionary in group_records:
		(record.node as Node2D).position = Vector2(record.base) + Vector2(float(record.drift) * direction * (fraction - .5), 0)
	for record: Dictionary in records:
		var data: Dictionary = record.data
		var node: Node2D = record.node
		if data.has("fade_out"):
			var fade: Dictionary = data.fade_out
			var initial_alpha: float = clampf((time - float(data.fade_in)) / float(data.get("fade_duration", .35)), 0, 1) if data.has("fade_in") else 1.0
			node.modulate.a = initial_alpha * (1.0 - clampf((time - float(fade.get("t", 4.2))) / float(fade.get("duration", .35)), 0, 1))
		if data.has("jitter"):
			var jitter: Dictionary = data.jitter
			var gain: float = 1.0 - smoothstep(float(jitter.get("until", 2)), float(jitter.get("until", 2)) + .4, time)
			if time < float(jitter.get("t", 0)):
				gain = 0.0
			node.position += Vector2(sin(stepped * 71), sin(stepped * 53)) * float(jitter.get("px", 4)) * gain
		if data.has("turn"):
			var turn: Dictionary = data.turn
			var progress: float = clampf((stepped - float(turn.get("t", 5.2))) / float(turn.get("duration", .5)), 0, 1)
			node.rotation_degrees += sin(progress * PI) * float(turn.get("degrees", -4))
		if data.has("pop"):
			var pop: Dictionary = data.pop
			var progress: float = clampf((time - float(pop.get("t", 4.2))) / float(pop.get("duration", .7)), 0, 1)
			node.scale = Vector2.ONE * (1.0 + sin(progress * PI) * float(pop.get("amount", .03)))
	for sparkle: Node2D in sparkles:
		sparkle.update_time(time, stepped)
	if props != null:
		props.update_time(time)
