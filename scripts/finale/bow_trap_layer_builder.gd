extends "res://scripts/finale/reveal_layer_builder.gd"
const Ward = preload("res://scripts/finale/ward_flare.gd")
const StaffClash = preload("res://scripts/finale/staff_clash.gd")
var ward: Node2D
var clash: Node2D

func build_layer(root: Node2D, data: Dictionary) -> void:
	var normalized: Dictionary = data.duplicate(true)
	# Older story sequences use timestamp dictionaries; bow_trap also accepts durations.
	if normalized.get("fade_in") is float or normalized.get("fade_in") is int:
		normalized.enter_fade = normalized.fade_in
		normalized.erase("fade_in")
	if normalized.get("fade_out") is float or normalized.get("fade_out") is int:
		normalized.exit_fade = normalized.fade_out
		normalized.erase("fade_out")
	super.build_layer(root, normalized)

func build(root: Node2D, scene: Dictionary) -> void:
	ward = null
	clash = null
	super.build(root, scene)
	if scene.has("staff_clash"):
		clash = StaffClash.new()
		root.add_child(clash)
		clash.configure(scene.staff_clash)
		anchors.append({"name":"staff_contact", "node":clash})
	if scene.has("ward"):
		ward = Ward.new()
		root.add_child(ward)
		ward.configure(scene.ward, texture_for(str(scene.ward.get("path", "res://assets/intro/g_sigil.png"))), radial)
		anchors.append({"name":"ward_contact", "node":ward})

func update(time: float, fraction: float, direction: float, stepped: float) -> void:
	super.update(time, fraction, direction, stepped)
	for record: Dictionary in records:
		var data: Dictionary = record.data
		var node: Node2D = record.node
		var start: float = float(data.get("show_at", 0))
		var end: float = float(data.get("hide_at", INF))
		node.visible = time >= start and time < end
		var fade_in: float = float(data.get("enter_fade", 0))
		var fade_out: float = float(data.get("exit_fade", 0))
		node.modulate.a = minf(clampf((time-start)/fade_in,0,1) if fade_in > 0 else 1.0, clampf((end-time)/fade_out,0,1) if fade_out > 0 else 1.0)
		node.position += vec(data.get("offset", [0,0])) * SCREEN
		var keys: Array = data.get("keyframes", [])
		if not keys.is_empty():
			var a: Dictionary = keys[0]
			var b: Dictionary = a
			for key: Dictionary in keys:
				b = key
				if float(key.t) >= time: break
				a = key
			var f: float = clampf((time-float(a.t))/maxf(.001,float(b.t)-float(a.t)),0,1)
			if str(b.get("ease", "smooth")) == "smooth": f = f*f*(3.0-2.0*f)
			node.position += Vector2(lerpf(float(a.get("x",0)),float(b.get("x",0)),f),lerpf(float(a.get("y",0)),float(b.get("y",0)),f)) * SCREEN
			node.scale = Vector2.ONE * lerpf(float(a.get("scale",1)),float(b.get("scale",1)),f)
			node.rotation_degrees += lerpf(float(a.get("rot",0)),float(b.get("rot",0)),f)
	for flame: Node2D in flames:
		var cue: Dictionary = flame.data.get("rise_flare", {})
		if not cue.is_empty():
			var gain: float = smoothstep(float(cue.get("t",8.7)),float(cue.get("t",8.7))+.4,time)
			flame.scale *= lerpf(float(cue.get("low",.6)),float(cue.get("high",1.3)),gain)
	if ward != null: ward.update_time(time)
	if clash != null: clash.update_time(time)
	for glow: Dictionary in glow_records:
		var data: Dictionary = glow.data
		if data.has("whisper_rings"):
			var phase: float = fposmod(maxf(0,time-float(data.get("t",0))),1.6)/1.6
			glow.node.scale = vec(data.get("size",[24,14])) / Vector2(128,128) * (1.0 + phase*4)
			glow.node.position.x -= phase*260
			# Restore its anchor before adding the next frame's displacement.
			glow.node.position = vec(data.get("anchor",[.82,.3]))*SCREEN-SCREEN*.5-Vector2(phase*260,0)
			glow.node.modulate.a *= 1.0-phase
