extends SceneTree
## Run with a rendering driver, without --headless: this compares GPU output.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(128,64)
	view.world_2d = World2D.new()
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var texture := AtlasTexture.new()
	texture.atlas = load("res://assets/pabuji/updated/on_foot/Idle.png")
	texture.region = Rect2(0,0,64,48)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/desert_hit_flash.gdshader")
	for i in 2:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.position = Vector2(32+i*64,32)
		if i == 1:
			sprite.material = material
		view.add_child(sprite)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var pixels := view.get_texture().get_image()
	var samples: int = 0
	var different: int = 0
	for y in 64:
		for x in 64:
			var a := pixels.get_pixel(x,y)
			var b := pixels.get_pixel(x+64,y)
			if a.a > 0.0 or b.a > 0.0:
				samples += 1
				if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)+absf(a.a-b.a) > 0.01:
					different += 1
	var matches: bool = samples > 100 and different == 0
	print(("PASS: " if matches else "FAIL: ") + "Neutral hit shader matches original sprite: %d pixels compared, %d changed" % [samples,different])
	material.set_shader_parameter("flash",1.0)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	pixels = view.get_texture().get_image()
	var brightened: int = 0
	for y in 64:
		for x in 64:
			var a := pixels.get_pixel(x,y)
			var b := pixels.get_pixel(x+64,y)
			if a.a > 0.9 and b.r+b.g+b.b > a.r+a.g+a.b+0.1:
				brightened += 1
	var flashes: bool = brightened > 20
	print(("PASS: " if flashes else "FAIL: ") + "Hit flash still brightens the sprite when requested")
	var mud := ColorRect.new()
	mud.size = Vector2(128,64)
	var mud_material := ShaderMaterial.new()
	mud_material.shader = load("res://shaders/desert_water.gdshader")
	mud_material.set_shader_parameter("pool_size",Vector2(128,64))
	mud.material = mud_material
	view.add_child(mud)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	pixels = view.get_texture().get_image()
	var opaque: bool = true
	for y in [10,32,60]:
		opaque = opaque and pixels.get_pixel(2,y).a > 0.999
	print(("PASS: " if opaque else "FAIL: ") + "Quicksand body is fully opaque at shallow, middle and deep pixels")
	quit(0 if matches and flashes and opaque else 1)
