extends Node2D
var data: Dictionary = {}
var streaks: Array[Sprite2D] = []
var source: Vector2
var target: Vector2
var normal: Vector2
var travel_length: float

func configure(config: Dictionary, texture: Texture2D) -> void:
	data = config
	name = str(data.get("id","EnergyStream"))
	var start: Array = data.get("source",[.36,.66])
	var end: Array = data.get("target",[.62,.22])
	source = Vector2(float(start[0])*1920-960,float(start[1])*1080-540)
	target = Vector2(float(end[0])*1920-960,float(end[1])*1080-540)
	travel_length = maxf(1.0,source.distance_to(target))
	normal = (target-source).normalized().orthogonal()
	z_index = int(data.get("z",65))
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for index: int in range(clampi(int(data.get("amount",28)),1,60)):
		var sprite: Sprite2D = Sprite2D.new()
		sprite.texture = texture
		sprite.scale = Vector2(35+index%5*7,3+index%3)/texture.get_size()
		sprite.rotation = (target-source).angle()
		sprite.material = blend
		sprite.modulate = Color(data.get("color","#C42B2B"))
		add_child(sprite)
		streaks.append(sprite)
	hide()

func update_time(time: float, stepped: float) -> void:
	var start: float = float(data.get("t",5.5))
	var end: float = float(data.get("until",8.2))
	visible = time >= start and time < end
	if not visible: return
	var intensity: float = smoothstep(start,start+.5,time)*lerpf(.3,1.0,clampf((time-start)/maxf(.01,end-start),0,1))
	for index: int in range(streaks.size()):
		var progress: float = fposmod((time-start)*float(data.get("speed",420))/travel_length+float(index)/streaks.size(),1.0)
		streaks[index].position = source.lerp(target,progress)+normal*sin(stepped*5.0+index)*12.0*sin(progress*PI)
		streaks[index].modulate.a = intensity*sin(progress*PI)*.75
