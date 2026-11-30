extends Node2D
const Guard = preload("res://scripts/level/castle_guard.gd")
const Box = preload("res://scripts/level/castle_box.gd")
const Prompt = preload("res://scripts/level/book_interaction_prompt.gd")
var player: CharacterBody2D
var guards: Array[CharacterBody2D] = []
var boxes: Array[CharacterBody2D] = []
var levers: Array[Node2D] = []
var wells: Array[Rect2] = [Rect2(544,-780,64,60),Rect2(480,-444,64,60),Rect2(400,-268,64,60),Rect2(560,-76,64,60)]
var camera := Camera2D.new()
var prompt: Control
var status: Label
var veil: ColorRect
var retrying: bool = false
var shake: float = 0
var elapsed: float = 0
var particles: Array[Dictionary] = []
var target: Node2D
var cover_index: int = -1
var used: Array[bool] = [false,false]
var sound := AudioStreamPlayer.new()
var camera_position: Vector2
var finished: bool = false
var notice_tween: Tween
var effects_layer := Node2D.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color("11131b"))
	process_physics_priority = 100
	_terrain()
	# Use the authored lever locations, replacing the unfinished legacy instances.
	for path: String in ["Walkable Ground/Lever","Walkable Ground/Lever2"]:
		var old: Node2D = get_node(path)
		var lever := Sprite2D.new()
		var atlas := AtlasTexture.new()
		atlas.atlas = preload("res://assets/TileSets/Hell Tileset/Lever.png")
		atlas.region = Rect2(96,0,32,32)
		lever.texture = atlas
		lever.position = old.position
		lever.z_index = 3
		old.get_parent().remove_child(old)
		old.queue_free()
		add_child(lever)
		levers.append(lever)
	for path: String in ["Walkable Ground/Falling Box","Walkable Ground/Falling Box2"]:
		var old: Node2D = get_node(path)
		var box: CharacterBody2D = Box.new()
		box.position = old.position+Vector2(-97,73)
		if boxes.is_empty():
			box.position.x -= 24
		box.level = self
		box.z_index = 4
		old.get_parent().remove_child(old)
		old.queue_free()
		add_child(box)
		boxes.append(box)
	player = preload("res://scripts/player/marvi.gd").new()
	player.name = "Marvi"
	player.position = Vector2(400,-722)
	player.facing = 1
	player.z_index = 5
	add_child(player)
	player.retry_requested.connect(caught)
	player.impact.connect(func(strength: float): shake = maxf(shake,strength*0.3))
	for spec: Array in [["pagri",380,510,-18],["helmet",640,770,-386],["pagri",320,510,-386],["helmet",500,665,-722],["pagri",330,615,-562]]:
		var guard: CharacterBody2D = Guard.new()
		guard.kind = spec[0]
		guard.point_a = Vector2(spec[1],spec[3])
		guard.point_b = Vector2(spec[2],spec[3])
		guard.position = guard.point_a
		guard.level = self
		guard.z_index = 4
		add_child(guard)
		guards.append(guard)
	$Hide.z_index = 6
	$Hide.collision_enabled = false
	_add_wells()
	add_child(camera)
	camera.zoom = Vector2.ONE*3
	camera.limit_left = 0
	camera.limit_right = 864
	camera.limit_top = -864
	camera.limit_bottom = 16
	camera_position = player.position+Vector2(-25,-70)
	camera.position = camera_position
	camera.make_current()
	add_child(sound)
	effects_layer.name = "CastleParticles"
	effects_layer.z_index = 8
	add_child(effects_layer)
	effects_layer.draw.connect(_draw_effects)
	_ui()
	_notice("MARVI  /  THE SILENT COURTYARD\nReach the lower gate · Shift to sneak · E to interact",7.0)

func _terrain() -> void:
	var body := StaticBody2D.new()
	body.name = "CastleCollision"
	body.collision_layer = 1
	body.collision_mask = 6
	add_child(body)
	var terrain: TileMapLayer = $"Walkable Ground"
	for cell: Vector2i in terrain.get_used_cells():
		var atlas := terrain.get_cell_atlas_coords(cell)
		if terrain.get_cell_source_id(cell)!=0:
			continue
		var top := (atlas.y in [1,13] and atlas.x>=28 and atlas.x<=39) or (atlas.y==25 and atlas.x<=7) or (atlas.y==13 and atlas.x in [66,67,69,70])
		if top:
			var inset := 14.0 if atlas.y in [1,25] else 13.0
			_solid(body,Rect2(Vector2(cell)*16+Vector2(0,inset),Vector2(16,16-inset)))
	_solid(body,Rect2(32,-18,832,14))
	for hill: float in [128,400,528,592]:
		var peak := CollisionPolygon2D.new()
		peak.polygon = PackedVector2Array([Vector2(hill,-18),Vector2(hill+32,-50),Vector2(hill+64,-18)])
		body.add_child(peak)
	for x: float in [24,864]:
		_solid(body,Rect2(x,-864,8,896))
	# Stair artwork rises one pixel per horizontal pixel.
	for start: Vector2 in [Vector2(688,-210),Vector2(688,-562)]:
		var ramp := CollisionPolygon2D.new()
		ramp.polygon = PackedVector2Array([start,start+Vector2(160,-160),start+Vector2(160,-144),start+Vector2(0,16)])
		body.add_child(ramp)

func _add_wells() -> void:
	# Duplicate the map's own well tiles onto the descent route.
	var art := TileMapLayer.new()
	art.name = "CourtyardWells"
	art.tile_set = $Hide.tile_set
	art.z_index = 6
	art.collision_enabled = false
	add_child(art)
	for offset: Vector2i in [Vector2i(-4,21),Vector2i(-9,32),Vector2i(1,44)]:
		for x: int in range(34,38):
			for y: int in range(-48,-45):
				var cell := Vector2i(x,y)
				art.set_cell(cell+offset,$Hide.get_cell_source_id(cell),$Hide.get_cell_atlas_coords(cell))

func _solid(body: StaticBody2D,rect: Rect2) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	body.add_child(shape)

func _ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var grade := ColorRect.new()
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/castle_grade.gdshader")
	grade.material = material
	layer.add_child(grade)
	prompt = Prompt.new()
	layer.add_child(prompt)
	status = Label.new()
	status.position = Vector2(46,38)
	status.add_theme_font_override("font",preload("res://assets/menu/fonts/PixelifySans.ttf"))
	status.add_theme_font_size_override("font_size",26)
	status.add_theme_color_override("font_color",Color("e0c99f"))
	status.add_theme_color_override("font_shadow_color",Color("17131b"))
	status.add_theme_constant_override("shadow_offset_x",2)
	status.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(status)
	veil = ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("17131b")
	veil.modulate.a = 0
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)

func _physics_process(delta: float) -> void:
	elapsed += delta
	shake = move_toward(shake,0,delta*7)
	var stretch: float = get_viewport().get_stretch_transform().get_scale().x
	var pixel_scale := maxf(1,roundf(3*stretch))
	camera.zoom = Vector2.ONE*pixel_scale/maxf(stretch,0.01)
	camera_position = camera_position.lerp(player.position+Vector2(player.facing*25,-65),1-exp(-delta*6))
	camera.position = (camera_position+Vector2(sin(elapsed*90),cos(elapsed*75))*shake).snapped(Vector2.ONE/pixel_scale)
	if retrying:
		return
	_choose_interaction()
	if Input.is_action_just_pressed("vikram_interact") and player.action_left<=0:
		interact()
	if not finished and player.position.x>730 and player.position.y>-32:
		finished = true
		_notice("COURTYARD CLEARED\nMarvi slips beyond the watch.",8)

func _choose_interaction() -> void:
	target = null
	cover_index = -1
	var caption := ""
	if player.hidden_in_cover:
		caption = "Leave cover"
		target = player
	else:
		for i: int in range(wells.size()):
			var feet := Vector2(wells[i].get_center().x,wells[i].end.y)
			if absf(player.position.x-feet.x)<27 and absf(player.position.y-feet.y)<14 and player.is_on_floor():
				cover_index = i
				target = player
				caption = "Hide behind well"
		for i: int in range(levers.size()):
			if not used[i] and player.position.distance_to(levers[i].position+Vector2(0,12))<38 and player.is_on_floor():
				target = levers[i]
				caption = "Release hanging crate"
		for guard: CharacterBody2D in guards:
			if guard.can_takedown(player):
				target = guard
				caption = "Quiet takedown"
	prompt.set_available(target!=null and not retrying and player.action_left<=0)
	if target!=null:
		prompt.set_caption(caption)
		prompt.follow_world(target)

func interact() -> void:
	if retrying or target == null:
		return
	if target == player:
		player.set_hidden(not player.hidden_in_cover)
		_notice("HIDDEN  ·  Move or press E to leave" if player.hidden_in_cover else "",3)
	elif target in levers:
		var i := levers.find(target)
		used[i] = true
		player.perform_interaction(signf(target.position.x-player.position.x))
		var atlas := target.texture as AtlasTexture
		var tween := create_tween()
		for frame: int in [2,1,0]:
			tween.tween_callback(func(): atlas.region.position.x = frame*32)
			tween.tween_interval(0.09)
		tween.tween_callback(boxes[i].release)
	else:
		player.perform_interaction(signf(target.position.x-player.position.x))
		target.knock_down()
		play_cue("land",-25)

func caught() -> void:
	if retrying:
		return
	retrying = true
	player.control_enabled = false
	player.action_left = 10
	prompt.set_available(false)
	_notice("SPOTTED  /  Back into the shadows",2)
	play_cue("land",-20)
	var tween := create_tween()
	tween.tween_interval(0.45)
	tween.tween_property(veil,"modulate:a",1.0,0.28)
	tween.tween_callback(_reset)
	tween.tween_property(veil,"modulate:a",0.0,0.35)

func _reset() -> void:
	player.position = player.spawn_point
	player.velocity = Vector2.ZERO
	player.set_hidden(false)
	player.action_left = 0
	player.jump_buffer = 0
	player.coyote = 0
	finished = false
	for guard: CharacterBody2D in guards:
		guard.reset_guard()
	for i: int in range(boxes.size()):
		boxes[i].reset_box()
		used[i] = false
		(levers[i].texture as AtlasTexture).region.position.x = 96
	retrying = false
	camera_position = player.position+Vector2(-25,-65)

func _notice(text_value: String,duration: float) -> void:
	if notice_tween != null:
		notice_tween.kill()
	status.text = text_value
	status.modulate.a = 1
	notice_tween = create_tween()
	notice_tween.tween_interval(duration)
	notice_tween.tween_property(status,"modulate:a",0.0,0.6)

func play_cue(cue: String,volume: float) -> void:
	sound.stream = load("res://assets/vikram/%s.wav" % cue)
	sound.volume_db = volume
	sound.play()

func burst(at: Vector2,count: int,tint: Color) -> void:
	for i: int in range(count):
		particles.append({"pos":at,"vel":Vector2(randf_range(-65,65),randf_range(-80,-15)),"life":randf_range(.3,.7),"color":tint})

func _process(delta: float) -> void:
	for i: int in range(particles.size()-1,-1,-1):
		particles[i].life -= delta
		particles[i].pos += particles[i].vel*delta
		particles[i].vel.y += 130*delta
		if particles[i].life<=0:
			particles.remove_at(i)
	effects_layer.queue_redraw()
	var stretch: float = get_viewport().get_stretch_transform().get_scale().x
	player.snap_visual_to_pixels(maxf(1,roundf(3*stretch)))

func _draw_effects() -> void:
	for particle: Dictionary in particles:
		var tint: Color = particle.color
		tint.a = minf(1,particle.life*2)
		effects_layer.draw_rect(Rect2(particle.pos,Vector2.ONE*2),tint)
	# Sparse warm motes, restrained enough to preserve pixel silhouettes.
	for i: int in range(45):
		var at := Vector2(fposmod(i*79.3+sin(elapsed*.15+i)*12,840),-fposmod(i*37.7+elapsed*(2+i%3),850))
		effects_layer.draw_rect(Rect2(at,Vector2.ONE),Color(.85,.68,.4,.08+.1*absf(sin(elapsed+i))))
