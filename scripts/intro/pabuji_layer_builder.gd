extends "res://scripts/intro/layer_builder.gd"

const LampRow = preload("res://scripts/intro/lamp_row.gd")
const Flame = preload("res://scripts/intro/flame.gd")
var lamp_rows: Array[Node2D] = []
var flames: Array[Node2D] = []

func build(root: Node2D, scene: Dictionary) -> void:
	lamp_rows.clear()
	flames.clear()
	super.build(root, scene)
	for row_data: Dictionary in scene.get("lamp_rows", []):
		var row: Node2D = LampRow.new()
		root.add_child(row)
		row.configure(row_data, radial)
		lamp_rows.append(row)
		for index: int in range(row.lamps.size()):
			anchors.append({"name": str(row.name) + "_%02d" % index, "node": row.lamps[index]})
	for flame_data: Dictionary in scene.get("flames", []):
		var flame: Node2D = Flame.new()
		root.add_child(flame)
		flame.configure(flame_data, radial)
		var follow: String = str(flame_data.get("follow", ""))
		if not follow.is_empty():
			for record: Dictionary in records:
				if str(record.node.name) == follow:
					root.remove_child(flame)
					record.node.add_child(flame)
					flame.position -= Vector2(record.base)
					flame.z_as_relative = false
					break
		flames.append(flame)
		anchors.append({"name": flame.name, "node": flame})
	if scene.has("carry_scene"):
		var path: String = str(scene.carry_scene)
		var packed: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
		if packed != null:
			var carry: Node2D = packed.instantiate() as Node2D
			carry.name = "FrameStoryCarry"
			carry.position = Vector2(-960, -540)
			carry.next_scene_path = ""
			root.add_child(carry)
			carry.hud.visible = false
			carry.set_process_input(false)
		else:
			push_warning("CarryLoop missing; using the Betal eye placeholder.")
			build_glow(root, {"id":"betal_eye_left", "anchor":[0.5,0.4], "size":[30,18], "color":"#3FD0C9"})
			build_glow(root, {"id":"betal_eye_right", "anchor":[0.52,0.4], "size":[30,18], "color":"#3FD0C9"})
			var label: Label = Label.new()
			label.text = "Vikram carries Betal through the night"
			label.position = Vector2(-350, 40)
			label.add_theme_font_size_override("font_size", 30)
			root.add_child(label)
	var enter: Dictionary = scene.get("enter", {})
	if enter.get("mode", "") == "lamp_reveal":
		var marker: Node2D = Node2D.new()
		marker.position = vec(enter.get("anchor", [0.3, 0.4])) * SCREEN - SCREEN * 0.5
		root.add_child(marker)
		anchors.append({"name":"reveal_center", "node":marker})

func build_layer(root: Node2D, data: Dictionary) -> void:
	var count: int = 2 if data.get("split_bob", false) else 1
	for index: int in range(count):
		var part: Dictionary = data.duplicate(true)
		if count == 2:
			part.id = str(data.id) + ("_left" if index == 0 else "_right")
			part.clip_x = [0.0, 0.5] if index == 0 else [0.5, 1.0]
			part.bob.phase = index * PI
		super.build_layer(root, part)
		var record: Dictionary = records[-1]
		var travel: Dictionary = part.get("travel", {})
		record.travel_from = vec(travel.get("from", [0, 0]))
		record.travel_to = vec(travel.get("to", [0, 0]))
		record.rims = []
		record.wind_materials = []
		for child: Node in record.node.get_children():
			if not child is Sprite2D:
				continue
			var sprite: Sprite2D = child as Sprite2D
			if not sprite.material is ShaderMaterial:
				continue
			var mat: ShaderMaterial = sprite.material as ShaderMaterial
			if mat.shader.code.contains("blend_add"):
				record.rims.append(mat)
			if part.has("wind_regions"):
				install_wind(mat, part.wind_regions)
				record.wind_materials.append(mat)

func install_wind(mat: ShaderMaterial, regions: Dictionary) -> void:
	var shader: Shader = Shader.new()
	var declarations: String = "uniform float paper_time = 0.0;\nuniform vec4 head_zone;\nuniform vec4 tail_zone;\nuniform vec4 hoof_zone;\nfloat zone(vec2 p, vec4 r) { vec2 a = smoothstep(r.xy, r.xy + vec2(0.035), p); vec2 b = 1.0 - smoothstep(r.zw - vec2(0.035), r.zw, p); return a.x*a.y*b.x*b.y; }\n"
	shader.code = mat.shader.code.replace("void fragment()", declarations + "void fragment()")
	shader.code = shader.code.replace("vec4 tex = texture(TEXTURE, UV);", "vec2 paper_uv = UV; paper_uv.x += sin(paper_time * 4.5) * 0.0035 * zone(UV, head_zone); paper_uv.x += sin(paper_time * 5.8) * 0.006 * zone(UV, tail_zone); paper_uv.y += pow(max(0.0, sin(paper_time * 2.1)), 8.0) * 0.012 * zone(UV, hoof_zone); vec4 tex = texture(TEXTURE, paper_uv);")
	mat.shader = shader
	for key: String in ["head", "tail", "hoof"]:
		var bounds: Array = regions.get(key, [0, 0, 0, 0])
		mat.set_shader_parameter(key + "_zone", Vector4(float(bounds[0]), float(bounds[1]), float(bounds[2]), float(bounds[3])))

func update(time: float, fraction: float, direction: float, stepped: float) -> void:
	super.update(time, fraction, direction, stepped)
	for record: Dictionary in records:
		var data: Dictionary = record.data
		var node: Node2D = record.node
		if data.has("travel"):
			var travel: Dictionary = data.travel
			var travel_time: float = stepped if travel.get("stepped", false) else time
			var progress: float = clampf((travel_time - float(travel.get("t", 0))) / float(travel.get("duration", 6)), 0, 1)
			node.position += Vector2(record.travel_from).lerp(record.travel_to, progress)
		if data.has("scale_motion"):
			node.scale = Vector2.ONE * lerpf(float(data.scale_motion.get("from", 0.97)), float(data.scale_motion.get("to", 1.03)), fraction)
		if data.has("jolt"):
			var jolt: Dictionary = data.jolt
			var elapsed: float = time - float(jolt.get("t", 1.2))
			var duration: float = float(jolt.get("duration", 0.35))
			if elapsed >= 0 and elapsed < duration:
				node.position.y -= sin(elapsed / duration * PI) * float(jolt.get("px", 14))
			elif elapsed >= duration:
				node.position.x += sin(stepped * 40) * float(jolt.get("tremble", 1.2))
		if data.has("rim_pulse"):
			var cue: Dictionary = data.rim_pulse
			var pulse: float = sin(clampf((time - float(cue.get("t", 2.5))) / float(cue.get("duration", 0.8)), 0, 1) * PI)
			for mat: ShaderMaterial in record.rims:
				mat.set_shader_parameter("opacity", 1.0 + pulse * 1.8)
		for mat: ShaderMaterial in record.wind_materials:
			mat.set_shader_parameter("paper_time", stepped)
	for row: Node2D in lamp_rows:
		row.update_time(time, stepped)
	for flame: Node2D in flames:
		flame.update_time(stepped)
