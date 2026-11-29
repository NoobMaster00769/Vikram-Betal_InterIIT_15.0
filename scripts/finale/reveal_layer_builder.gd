extends "res://scripts/intro/marvi_layer_builder.gd"
const Aura = preload("res://scripts/cutscene/aura.gd")
const EnergyStream = preload("res://scripts/cutscene/energy_stream.gd")
var auras: Array[Node2D] = []
var streams: Array[Node2D] = []

func build(root: Node2D, scene: Dictionary) -> void:
	auras.clear()
	streams.clear()
	super.build(root,scene)
	for data: Dictionary in scene.get("auras",[]):
		var aura: Node2D = Aura.new()
		root.add_child(aura)
		aura.configure(data,radial)
		auras.append(aura)
		anchors.append({"name":aura.name,"node":aura})
	for data: Dictionary in scene.get("energy_streams",[]):
		var stream: Node2D = EnergyStream.new()
		root.add_child(stream)
		stream.configure(data,radial)
		streams.append(stream)
		for endpoint: String in ["source","target"]:
			var marker: Node2D = Node2D.new()
			marker.position = stream.source if endpoint == "source" else stream.target
			root.add_child(marker)
			anchors.append({"name":stream.name+"_"+endpoint,"node":marker})
	var enter: Dictionary = scene.get("enter",{})
	if enter.get("mode","") == "eye_reveal":
		var marker: Node2D = Node2D.new()
		marker.position = vec(enter.get("anchor",[.31,.28]))*SCREEN-SCREEN*.5
		root.add_child(marker)
		anchors.append({"name":"eye_reveal_center","node":marker})

func update(time: float, fraction: float, direction: float, stepped: float) -> void:
	super.update(time,fraction,direction,stepped)
	for aura: Node2D in auras:
		aura.update_time(time,stepped)
	for stream: Node2D in streams:
		stream.update_time(time,stepped)
	for record: Dictionary in records:
		var data: Dictionary = record.data
		if data.has("rise"):
			var cue: Dictionary = data.rise
			record.node.position.y += float(cue.get("px",40))*(1.0-smoothstep(float(cue.get("t",2)),float(cue.get("t",2))+float(cue.get("duration",1)),time))
		if data.has("flare"):
			var cue: Dictionary = data.flare
			var pulse: float = sin(clampf((time-float(cue.get("t",5.5)))/float(cue.get("duration",.8)),0,1)*PI)
			record.node.modulate.a *= 1.0+pulse*float(cue.get("strength",1.5))
	for record: Dictionary in glow_records:
		var data: Dictionary = record.data
		if data.has("blink_at"):
			var blink: float = clampf((time-float(data.blink_at))/.24,0,1)
			record.node.modulate.a *= 1.0-sin(blink*PI)
