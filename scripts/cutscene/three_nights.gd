extends Node2D
var marks: Array[Sprite2D] = []
var data: Dictionary = {}
var times: Array = []

func configure(config: Dictionary, texture: Texture2D) -> void:
	data = config
	times = data.get("times", [1.0,2.4,3.8])
	name = "ThreeNights"
	z_index = 60
	var anchors: Array = data.get("anchors", [[.44,.20],[.50,.20],[.56,.20]])
	var blend: CanvasItemMaterial = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for anchor: Array in anchors:
		var mark: Sprite2D = Sprite2D.new()
		mark.texture = texture
		mark.material = blend
		mark.modulate = Color(data.get("color", "#3FD0C9"))
		mark.position = Vector2(float(anchor[0])*1920-960,float(anchor[1])*1080-540)
		mark.scale = Vector2(.36,.28)
		add_child(mark)
		marks.append(mark)
	update_time(0)

func update_time(time: float) -> void:
	for index: int in range(marks.size()):
		marks[index].modulate.a = clampf((time-float(times[index]))/.25,0,1)
