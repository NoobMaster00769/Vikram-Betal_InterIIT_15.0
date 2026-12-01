extends Node2D
var data: Dictionary = {}
var branches: Array[Line2D] = []

func configure(config: Dictionary) -> void:
	data = config
	name = str(data.get("id","Cracks"))
	var anchor: Array = data.get("anchor",[.5,.8])
	position = Vector2(float(anchor[0])*1920-960,float(anchor[1])*1080-540)
	z_index = 66
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(data.get("seed",37))
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i: int in range(int(data.get("branches",9))):
		var line: Line2D = Line2D.new()
		line.width = float(data.get("width",2.5))
		line.default_color = Color(data.get("color","#FFD0CA"))
		line.material = blend
		var direction: Vector2 = Vector2.from_angle(TAU*i/float(data.get("branches",9)))
		var point: Vector2 = Vector2.ZERO
		line.add_point(point)
		for segment: int in range(5):
			point += direction*rng.randf_range(20,45)+direction.orthogonal()*rng.randf_range(-18,18)
			line.add_point(point)
		add_child(line)
		branches.append(line)
	update_time(0)

func update_time(time: float) -> void:
	var t: float = float(data.get("t",1.2))
	var duration: float = maxf(.01,float(data.get("duration",1.8)))
	var end: float = float(data.get("until",t+duration+1))
	visible = time >= t and time < end
	var progress: float = clampf((time-t)/duration,0,1)
	scale = Vector2(progress,maxf(.001,progress*float(data.get("flatten",1))))
	modulate.a = 1.0-smoothstep(end-.5,end,time)
