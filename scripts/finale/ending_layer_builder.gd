extends "res://scripts/finale/bow_trap_layer_builder.gd"
const Crack = preload("res://scripts/finale/crack_overlay.gd")
const Ash = preload("res://scripts/finale/ash_particles.gd")
var bounds_cache: Dictionary = {}
var cracks: Array[Node2D] = []
var ashes: Array[CPUParticles2D] = []
var streaks: Array[Dictionary] = []
var bursts: Array[CPUParticles2D] = []

func content_bounds(path: String, texture: Texture2D) -> Rect2:
	if bounds_cache.has(path): return bounds_cache[path]
	var source: Image = texture.get_image()
	if source == null: return Rect2(Vector2.ZERO,texture.get_size())
	if source.is_compressed(): source.decompress()
	source.convert(Image.FORMAT_RGBA8)
	var pixels: PackedByteArray = source.get_data()
	var width: int = source.get_width()
	var height: int = source.get_height()
	var left: int = width
	var top: int = height
	var right: int = -1
	var bottom: int = -1
	for y: int in range(height):
		for x: int in range(width):
			var offset: int = (y*width+x)*4
			if pixels[offset+3] > 64 and (int(pixels[offset])+int(pixels[offset+1])+int(pixels[offset+2])) < 650:
				left = mini(left,x)
				right = maxi(right,x)
				top = mini(top,y)
				bottom = maxi(bottom,y)
	var bounds: Rect2 = Rect2(left,top,right-left+1,bottom-top+1) if right >= left else Rect2(Vector2.ZERO,texture.get_size())
	bounds_cache[path] = bounds
	return bounds

func build_layer(root: Node2D, data: Dictionary) -> void:
	super.build_layer(root,data)
	var record: Dictionary = records[-1]
	var node: Node2D = record.node
	var sprite: Sprite2D = record.sprite
	var mode: String = str(data.get("anchor_mode","native"))
	var anchor: Vector2 = vec(data.get("anchor",[.5,.5]))*SCREEN-SCREEN*.5
	if sprite != null and str(data.get("type","cutout")) != "glow":
		var depth: String = str(data.get("depth","subject"))
		var overscan: float = 1.2 if depth in ["backdrop","far","mid"] else 1.1
		var factor: float = maxf(SCREEN.x/sprite.texture.get_width(),SCREEN.y/sprite.texture.get_height())*overscan*float(data.get("scale",1))
		var local_pivot: Vector2 = Vector2.ZERO
		if mode != "native":
			var bounds: Rect2 = content_bounds(str(data.path),sprite.texture)
			var fit: Dictionary = data.get("fit",{})
			if not fit.is_empty():
				factor = minf(float(fit.get("max_w_px",1920))/maxf(1,bounds.size.x),float(fit.get("max_h_px",1080))/maxf(1,bounds.size.y))
			local_pivot = bounds.get_center() if mode == "content_center" else Vector2(bounds.get_center().x,bounds.end.y)
			if bool(data.get("flip_h",false)): local_pivot.x = sprite.texture.get_width()-local_pivot.x
			local_pivot -= sprite.texture.get_size()*.5
		else:
			# Overscan around the bottom edge preserves the native ground line.
			if depth not in ["backdrop","far"]: anchor.y += SCREEN.y*.5*(1.0-overscan)*float(data.get("scale",1))
		for child: Node in node.get_children():
			if child is Sprite2D:
				var copy: Sprite2D = child
				copy.scale = Vector2.ONE*factor
				copy.position -= local_pivot*factor
		node.position = anchor
		record.base = anchor
		record.content_anchor = anchor
		record.materials = []
		for child: Node in node.get_children():
			if child is Sprite2D and child.material is ShaderMaterial:
				var material: ShaderMaterial = child.material
				material.set_shader_parameter("dissolve_noise",noise)
				record.materials.append(material)
	else:
		record.content_anchor = anchor
		record.materials = []
	anchors.append({"name":str(node.name)+"_anchor","node":node})

func build(root: Node2D, scene: Dictionary) -> void:
	cracks.clear()
	ashes.clear()
	streaks.clear()
	bursts.clear()
	super.build(root,scene)
	for data: Dictionary in scene.get("cracks",[]):
		var crack: Node2D = Crack.new()
		root.add_child(crack)
		crack.configure(data)
		cracks.append(crack)
		anchors.append({"name":crack.name,"node":crack})
	for data: Dictionary in scene.get("ash",[]):
		var ash: CPUParticles2D = Ash.new()
		root.add_child(ash)
		ash.configure(data)
		ashes.append(ash)
	for data: Dictionary in scene.get("slashes",[]):
		var line: Line2D = Line2D.new()
		line.position = vec(data.get("anchor",[.88,.48]))*SCREEN-SCREEN*.5
		line.points = PackedVector2Array([Vector2(-100,75),Vector2(100,-75)])
		line.width = 8
		line.default_color = Color(data.get("color","#C8FFF4"))
		var blend: CanvasItemMaterial = CanvasItemMaterial.new()
		blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		line.material = blend
		line.z_index = 68
		root.add_child(line)
		streaks.append({"node":line,"data":data})
	for data: Dictionary in scene.get("bursts",[]):
		var burst: CPUParticles2D = Ash.new()
		root.add_child(burst)
		burst.configure(data)
		burst.texture = radial
		burst.one_shot = true
		burst.explosiveness = 1
		burst.lifetime = .7
		burst.emission_rect_extents = Vector2(12,12)
		burst.spread = 180
		burst.gravity = Vector2.ZERO
		burst.scale_amount_min = .02
		burst.scale_amount_max = .06
		burst.color_ramp = null
		burst.color = Color(data.get("color","#3FD0C9"))
		var blend: CanvasItemMaterial = CanvasItemMaterial.new()
		blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		burst.material = blend
		bursts.append(burst)

func update(time: float, fraction: float, direction: float, stepped: float) -> void:
	super.update(time,fraction,direction,stepped)
	for record: Dictionary in records:
		var data: Dictionary = record.data
		var node: Node2D = record.node
		var keys: Array = data.get("keyframes",[])
		if not keys.is_empty():
			var a: Dictionary = keys[0]
			var b: Dictionary = a
			for key: Dictionary in keys:
				b = key
				if float(key.t) >= time: break
				a = key
			var f: float = clampf((time-float(a.t))/maxf(.001,float(b.t)-float(a.t)),0,1)
			if str(b.get("ease","smooth")) == "smooth": f = f*f*(3-2*f)
			if str(data.get("anchor_mode","native")) != "native":
				# Parent motion already added keyframe x/y; remove the base anchor.
				node.position -= Vector2(record.content_anchor)+SCREEN*.5
			node.modulate.a *= lerpf(float(a.get("alpha",1)),float(b.get("alpha",1)),f)
		if data.has("dissolve"):
			var cue: Dictionary = data.dissolve
			var progress: float = clampf((time-float(cue.get("t",6)))/maxf(.01,float(cue.get("duration",2.2))),0,1)
			for material: ShaderMaterial in record.materials:
				material.set_shader_parameter("dissolve_progress",progress)
		if data.has("fracture"):
			var cue: Dictionary = data.fracture
			var local: float = time-float(cue.get("t",1.2))
			var duration: float = float(cue.get("flicker_duration",.8))
			if local >= 0 and local < duration: node.modulate.a *= .15 if int(local/duration*10)%2 == 0 else 1.0
			elif local >= duration: node.modulate.a *= 1.0-clampf((local-duration)/float(cue.get("fade",1)),0,1)
	for aura: Node2D in auras:
		if aura.data.has("collapse"):
			var cue: Dictionary = aura.data.collapse
			var gain: float = 1.0-smoothstep(float(cue.get("t",1)),float(cue.get("t",1))+float(cue.get("duration",2)),time)
			aura.glow.scale = aura.base_scale*1.5*maxf(.001,gain)
			aura.glow.modulate.a = gain*.7
	for flame: Node2D in flames:
		if flame.data.has("extinguish_at") and time >= float(flame.data.extinguish_at):
			# Deterministic when scrubbing, independent of the helper's local clock.
			flame.modulate.a *= 1.0-smoothstep(float(flame.data.extinguish_at),float(flame.data.extinguish_at)+float(flame.data.get("extinguish_duration",.6)),time)
			flame.embers.emitting = false
	for crack: Node2D in cracks: crack.update_time(time)
	for ash: CPUParticles2D in ashes: ash.update_time(time)
	for burst: CPUParticles2D in bursts: burst.update_time(time)
	for record: Dictionary in glow_records:
		if record.data.has("until"):
			var end: float = float(record.data.until)
			record.node.modulate.a *= 1.0-smoothstep(end-.3,end,time)
	for record: Dictionary in streaks:
		var data: Dictionary = record.data
		record.node.visible = time >= float(data.get("t",4.4)) and time < float(data.get("t",4.4))+float(data.get("duration",.15))
