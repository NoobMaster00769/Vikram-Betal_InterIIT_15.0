extends Node2D
var data: Dictionary = {}
var glow: Sprite2D
var base_scale: Vector2

func configure(config: Dictionary, texture: Texture2D) -> void:
	data = config
	name = str(data.get("id","Aura"))
	var anchor: Array = data.get("anchor",[.62,.5])
	position = Vector2(float(anchor[0])*1920-960,float(anchor[1])*1080-540)
	z_index = int(data.get("z",27))
	glow = Sprite2D.new()
	glow.texture = texture
	var extent: Array = data.get("size",[700,850])
	glow.scale = Vector2(float(extent[0]),float(extent[1]))/texture.get_size()
	base_scale = glow.scale
	glow.modulate = Color(data.get("color","#C42B2B"))
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = blend
	add_child(glow)

func update_time(time: float, stepped: float) -> void:
	var start: float = float(data.get("t",5.5))
	var duration: float = maxf(.01,float(data.get("duration",2.5)))
	var progress: float = smoothstep(start,start+duration,time)
	glow.scale = base_scale*lerpf(1.0,float(data.get("to_scale",1.4)),progress)
	glow.modulate.a = float(data.get("opacity",.45))*(.85+.15*sin(stepped*4.0))*smoothstep(start-.5,start,time)
