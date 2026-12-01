extends CPUParticles2D
var data: Dictionary = {}
var triggered: bool = false

func configure(config: Dictionary) -> void:
	data = config
	name = str(data.get("id","Ash"))
	var anchor: Array = data.get("anchor",[.62,.55])
	position = Vector2(float(anchor[0])*1920-960,float(anchor[1])*1080-540)
	amount = clampi(int(data.get("amount",48)),1,60)
	lifetime = float(data.get("lifetime",2.8))
	emitting = false
	var image: Image = Image.create(6,4,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(image)
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emission_rect_extents = Vector2(80,180)
	direction = Vector2(1,-.35)
	spread = 25
	gravity = Vector2(18,-8)
	initial_velocity_min = 35
	initial_velocity_max = 160
	angular_velocity_min = -160
	angular_velocity_max = 160
	scale_amount_min = .4
	scale_amount_max = 1.3
	var ramp: Gradient = Gradient.new()
	ramp.colors = PackedColorArray([Color("6e1f30"),Color("130910"),Color(0,0,0,0)])
	color_ramp = ramp
	z_index = 70

func update_time(time: float) -> void:
	var start: float = float(data.get("t",6))
	var end: float = float(data.get("until",9))
	if time >= start and time < end and not triggered:
		triggered = true
		restart()
		emitting = true
	if time >= end: emitting = false
