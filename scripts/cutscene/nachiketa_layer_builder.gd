extends "res://scripts/intro/marvi_layer_builder.gd"
const VisionWindow = preload("res://scripts/cutscene/vision_window.gd")
const ThreeNights = preload("res://scripts/cutscene/three_nights.gd")
var visions: Array[Node2D] = []
var night_marks: Node2D
var flame_events: Array[Dictionary] = []

func scene_layers(scene: Dictionary) -> Array:
	var layers: Array = super.scene_layers(scene)
	for vision: Dictionary in scene.get("visions", []):
		layers.append_array(vision.get("scene", {}).get("layers", []))
	return layers

func build(root: Node2D, scene: Dictionary) -> void:
	visions.clear()
	flame_events.clear()
	night_marks = null
	super.build(root, scene)
	for vision_data: Dictionary in scene.get("visions", []):
		var vision: Node2D = VisionWindow.new()
		root.add_child(vision)
		vision.configure(vision_data, settings)
		visions.append(vision)
		anchors.append({"name":vision.name,"node":vision})
	if scene.has("three_nights"):
		night_marks = ThreeNights.new()
		root.add_child(night_marks)
		night_marks.configure(scene.three_nights,radial)
		for index: int in range(night_marks.marks.size()):
			anchors.append({"name":"night_%d" % (index+1),"node":night_marks.marks[index]})
	for flame: Node2D in flames:
		flame_events.append({"node":flame,"ignited":false,"flared":false})
	for glow: Dictionary in glow_records:
		glow.initial_scale = glow.node.scale

func build_layer(root: Node2D, data: Dictionary) -> void:
	var copy: Dictionary = data.duplicate(true)
	if copy.get("flip_h", false):
		var anchor: Array = copy.get("anchor", [.5,.5])
		copy.anchor = [1.0-float(anchor[0]),float(anchor[1])]
		if copy.has("pivot"):
			copy.pivot = [1.0-float(copy.pivot[0]),float(copy.pivot[1])]
	var begin: int = records.size()
	super.build_layer(root,copy)
	for index: int in range(begin,records.size()):
		var record: Dictionary = records[index]
		record.sprites = []
		record.hand_materials = []
		for child: Node in record.node.get_children():
			if child is Sprite2D:
				record.sprites.append(child)
				if copy.has("hand_lower") and child.material is ShaderMaterial:
					var mat: ShaderMaterial = child.material as ShaderMaterial
					install_hand_lower(mat,copy.hand_lower)
					record.hand_materials.append(mat)
		if copy.has("repose"):
			var target: Array = copy.repose.get("anchor", [.5,.5])
			var x: float = 1.0-float(target[0]) if copy.repose.get("flip_h",false) else float(target[0])
			record.repose_target = Vector2(x*1920-960,float(target[1])*1080-540)

func install_hand_lower(mat: ShaderMaterial, cue: Dictionary) -> void:
	var shader: Shader = Shader.new()
	shader.code = mat.shader.code.replace("void fragment()", "uniform float hand_drop = 0.0;\nuniform vec4 hand_zone;\nvoid fragment()")
	shader.code = shader.code.replace("vec4 tex = texture(TEXTURE, UV);", "vec2 a = smoothstep(hand_zone.xy,hand_zone.xy+vec2(0.04),UV); vec2 b = 1.0-smoothstep(hand_zone.zw-vec2(0.04),hand_zone.zw,UV); vec2 hand_uv=UV-vec2(0.0,hand_drop*a.x*a.y*b.x*b.y); vec4 tex=texture(TEXTURE,hand_uv);")
	mat.shader = shader
	var bounds: Array = cue.get("region", [.05,.4,.35,.8])
	mat.set_shader_parameter("hand_zone",Vector4(float(bounds[0]),float(bounds[1]),float(bounds[2]),float(bounds[3])))

func update(time: float, fraction: float, direction: float, stepped: float) -> void:
	super.update(time,fraction,direction,stepped)
	for record: Dictionary in records:
		var data: Dictionary = record.data
		var node: Node2D = record.node
		if data.has("repose"):
			var cue: Dictionary = data.repose
			var progress: float = smoothstep(float(cue.get("t",5)),float(cue.get("t",5))+float(cue.get("duration",.8)),time)
			node.position += (Vector2(record.repose_target)-Vector2(record.base))*progress
			var flipped: bool = bool(cue.get("flip_h",false)) if progress >= .5 else bool(data.get("flip_h",false))
			for sprite: Sprite2D in record.sprites:
				sprite.flip_h = flipped
		if data.has("scale_pulse"):
			var pulse: Dictionary = data.scale_pulse
			node.scale = Vector2.ONE * (1.0+(sin(stepped*TAU*float(pulse.get("hz",.8)))+1.0)*.5*float(pulse.get("amount",.03)))
		if data.has("hand_lower"):
			var cue: Dictionary = data.hand_lower
			var amount: float = smoothstep(float(cue.get("t",5.5)),float(cue.get("t",5.5))+float(cue.get("duration",1)),stepped)*float(cue.get("amount",.055))
			for mat: ShaderMaterial in record.hand_materials:
				mat.set_shader_parameter("hand_drop",amount)
	for event: Dictionary in flame_events:
		var flame: Node2D = event.node
		if flame.data.has("ignite_at") and not event.ignited and time >= float(flame.data.ignite_at):
			flame.ignite(float(flame.data.get("ignite_duration",.8)))
			event.ignited = true
		if flame.data.has("flare_at") and not event.flared and time >= float(flame.data.flare_at):
			flame.flare(float(flame.data.get("flare_strength",1.8)),float(flame.data.get("flare_duration",.7)))
			event.flared = true
	for vision: Node2D in visions:
		vision.update_time(time,stepped)
	if night_marks != null:
		night_marks.update_time(time)
	for record: Dictionary in glow_records:
		var data: Dictionary = record.data
		if data.has("dim"):
			var cue: Dictionary = data.dim
			record.node.modulate.a *= lerpf(1.0,float(cue.get("to",.2)),clampf((time-float(cue.get("t",0)))/float(cue.get("duration",7)),0,1))
		if data.has("grow"):
			var cue: Dictionary = data.grow
			record.node.scale = Vector2(record.initial_scale)*lerpf(1.0,float(cue.get("to",2.8)),clampf((time-float(cue.get("t",0)))/float(cue.get("duration",10)),0,1))
