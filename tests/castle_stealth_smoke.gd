extends SceneTree
var failures: int = 0
var level: Node2D
var player: CharacterBody2D

func _initialize() -> void:
	call_deferred("run_checks")

func frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame
		await process_frame

func check(value: bool,label: String) -> void:
	if value:
		print("PASS: "+label)
	else:
		failures += 1
		push_error("FAIL: "+label)

func ray_at(x: float,top: float,bottom: float) -> Dictionary:
	return level.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(Vector2(x,top),Vector2(x,bottom),1))

func run_checks() -> void:
	var authored: Node = load("res://Levels/Castle_Level.tscn").instantiate()
	check(authored.has_node("Marvi/BodyCollision") and authored.has_node("Marvi/Animation") and authored.has_node("Guards/BarrelSentry/BodyCollision") and authored.get_node("CastleCollision").get_child_count()>100,"Actors, visuals, body shapes and terrain colliders exist before entering the tree")
	check(authored.get_node("Marvi").scale==Vector2(0.85,0.85) and authored.get_node("Guards").get_children().all(func(g):return g.scale==Vector2(0.85,0.85)),"Marvi and every guard are authored at 85 percent size")
	check(authored.has_node("Barrels/UpperBarrel/BodyCollision") and authored.has_node("Levers/UpperLever/LeverGlow"),"Barrels, their colliders and lever glows are authored scene nodes")
	# These inherited placeholders are normally released when Marvi enters the tree.
	authored.get_node("Marvi").sprite.free()
	authored.get_node("Marvi").sound.free()
	authored.free()
	change_scene_to_file("res://scenes/levels/Level2_Marvi.tscn")
	await scene_changed
	level = current_scene
	level.tutorial.close_book()
	while level.tutorial.closing:
		await process_frame
	await frames(30)
	player = level.player
	check(player.is_on_floor() and absf(player.position.y+723)<2 and absf(player.position.x-400)<1,"Top spawn stands on the painted floor without sideways ejection")
	check(player.run_speed==115 and player.jump_speed==250,"Original movement speeds remain")
	check(level.boxes.size()==3 and level.levers.size()==3,"All three authored lever/barrel pairs are wired")
	var expected: Array[Vector2] = [Vector2(799,-458),Vector2(479,-101),Vector2(368,-640)]
	check(level.boxes[0].position==expected[0] and level.boxes[1].position==expected[1] and level.boxes[2].position==expected[2],"Every hanging barrel keeps its exact authored visual position")
	check(level.get_node_or_null("CourtyardWells")==null and level.wells.size()==5,"Only the authored well and four bundle piles supply cover")
	check(player.z_index>level.get_node("Hide").z_index,"Visible Marvi draws in front of props")
	check(level.guards.all(func(g):return g.z_index>level.get_node("Hide").z_index),"Every guard draws in front of wells and bundles")
	check(player.sprite.sprite_frames.get_frame_count("back_attack")==8 and player.sprite.sprite_frames.get_frame_texture("run",0).atlas.resource_path.ends_with("Extended.png"),"New back attack and regular run use the extended sheet")
	var supported := true
	for sample: Vector2 in [Vector2(180,-790),Vector2(80,-758),Vector2(110,-678),Vector2(280,-646),Vector2(230,-290),Vector2(200,-114),Vector2(120,-482)]:
		var sample_hit := ray_at(sample.x,sample.y-10,sample.y+35)
		if sample_hit.is_empty():
			print("MISSING SAMPLE ",sample)
		supported = supported and not sample_hit.is_empty()
	check(supported,"Marked side platforms and pillars have colliders")
	var divider := level.get_node("CastleCollision/UpperDivider") as CollisionShape2D
	check(divider.shape is RectangleShape2D and divider.owner!=null,"Divider collider remains editable, including saved scene overrides")
	var top_step := ray_at(760,-700,-620)
	var lower_step := ray_at(744,-310,-245)
	check(not top_step.is_empty() and absf(top_step.position.y+635)<2 and not lower_step.is_empty() and absf(lower_step.position.y+266)<2,"Both stair ramps end on their painted runs without overshooting")
	player.set_hidden(true)
	var turns: Dictionary = {}
	var grounded := true
	var climbed := false
	var descended := false
	var stair_guard: CharacterBody2D = level.guards[6]
	for i: int in range(1400):
		await frames(1)
		for guard: CharacterBody2D in level.guards:
			var supported_floor := guard.is_on_floor() or not ray_at(guard.position.x,guard.position.y-2,guard.position.y+8).is_empty()
			grounded = grounded and supported_floor and guard.position.x>=guard.point_a.x-4 and guard.position.x<=guard.point_b.x+4 and guard.sprite.flip_h==(guard.facing>0)
			if not guard.stationary and guard.facing<0:
				turns[guard]=true
		climbed = climbed or stair_guard.position.y<-260
		descended = descended or (climbed and stair_guard.position.y>-220)
	check(grounded,"Guards stay supported inside their patrol ranges and face their travel")
	check(turns.size()==level.guards.filter(func(g):return not g.stationary).size(),"Every mobile patrol turns at its endpoints")
	check(climbed and descended,"Guard walks both up and down the lower stairs")
	var sentry: CharacterBody2D = level.guards[5]
	check(sentry.stationary and sentry.facing==-1 and sentry.position.distance_to(Vector2(368,-563))<0.2,"Intro guard stands still, faces left, directly under the authored barrel")
	# Deliberately put a patrol endpoint beyond the real gap.
	var edge_guard: CharacterBody2D = level.guards[1]
	edge_guard.position=Vector2(760,-387)
	edge_guard.point_b.x=850
	edge_guard.target_b=true
	edge_guard.facing=1
	edge_guard.turn_wait=0
	var gap_safe := true
	for i: int in range(150):
		await frames(1)
		gap_safe = gap_safe and edge_guard.is_on_floor() and edge_guard.position.x<784
	check(gap_safe and edge_guard.facing<0,"Floor probe turns guards before an unplanned gap")
	for guard: CharacterBody2D in level.guards:
		guard.set_physics_process(false)
		guard.suspicion=0
	player.set_hidden(false)
	player.position=Vector2(570,-724)
	player.velocity=Vector2.ZERO
	await frames(10)
	level._choose_interaction()
	check(level.cover_index>=0 and level.cover_names[level.cover_index]=="well","Original well offers its hide interaction")
	level.interact()
	check(player.hidden_in_cover and player.z_index<level.get_node("Hide").z_index,"Hiding alone places Marvi behind props")
	level._choose_interaction()
	level.interact()
	check(not player.hidden_in_cover and player.z_index==7,"Leaving cover restores the forward layer")
	player.position=Vector2(592,-388)
	player.velocity=Vector2.ZERO
	await frames(10)
	level._choose_interaction()
	check(level.cover_index>=0 and level.cover_names[level.cover_index]=="bundles","Authored bundle piles offer cover too")
	var pagri: CharacterBody2D = level.guards[2]
	pagri.position=Vector2(420,-387)
	pagri.facing=1
	player.position=Vector2(400,-388)
	player.velocity=Vector2.ZERO
	await frames(5)
	level._choose_interaction()
	check(level.target==pagri,"Rear approach offers pagri takedown")
	level.interact()
	check(player.sprite.animation==&"back_attack" and not pagri.resting,"Back attack winds up before contact")
	await frames(20)
	check(pagri.resting and pagri.sprite.animation==&"rest" and pagri.sprite.rotation==0,"Attack contact triggers the guard's original first-row rest animation")
	await frames(25)
	check(player.action_left==0,"Full back attack restores movement")
	var helmet: CharacterBody2D = level.guards[3]
	helmet.position=Vector2(600,-723)
	helmet.facing=1
	player.position=Vector2(580,-724)
	await frames(5)
	check(not helmet.can_takedown(player),"Helmet guard remains immune to hand takedowns")
	player.position=sentry.position+Vector2(20,-2)
	player.velocity=Vector2.ZERO
	await frames(5)
	check(player.is_on_floor() and not sentry.can_takedown(player),"The helmet sentry blocks a grounded rear takedown")
	var upper_lever: Sprite2D = level.levers[2]
	check(upper_lever.flip_h and upper_lever.get_node("LeverGlow/Outline").flip_h, "The upper lever and outline start tilted right")
	check(not upper_lever.can_push_from(upper_lever.global_position.x - 19.0), "The upper lever cannot be pushed from the left")
	player.position=level.levers[2].position+Vector2(19,10)
	player.velocity=Vector2.ZERO
	await frames(5)
	level._choose_interaction()
	check(level.target==level.levers[2],"Top lever offers release prompt")
	Input.action_press("vikram_interact")
	await frames(2)
	Input.action_release("vikram_interact")
	check(player.sprite.animation == &"push_start" and player.facing < 0 and upper_lever.flip_h and not level.boxes[2].released,"Marvi pushes the upper lever left from its right side")
	await frames(78)
	var barrel: CharacterBody2D = level.boxes[2]
	check(barrel.released and barrel.broken and sentry.resting,"Top lever drops the barrel and breaks it on the stationary guard")
	check(barrel.get_node("BodyCollision").disabled and barrel.get_node("Debris").visible and not barrel.get_node("Animation").visible,"Broken barrel shows non-solid debris")
	check(sentry.sprite.animation==&"rest" and sentry.sprite.rotation==0 and level.levers[2].get_node("LeverGlow").visible==false,"Barrel knockout uses rest animation and used lever stops glowing")
	level.caught()
	check(player.sprite.animation==&"caught" and player.caught_animation,"Detection starts the supplied final-row caught sequence")
	await frames(45)
	check(player.sprite.frame==7 and level.veil.modulate.a==0,"Caught animation reaches its final pose before the screen fades")
	await frames(60)
	check(not level.retrying and player.position.distance_to(player.spawn_point)<3,"Retry returns Marvi to the upper start")
	check(not level.guards.any(func(g):return g.resting) and not level.boxes[2].released and level.boxes[2].position==expected[2] and level.levers[2].get_node("LeverGlow").visible,"Retry restores barrels, sentry, rest poses and lever glows")
	check(upper_lever.flip_h and upper_lever.texture.region.position == Vector2.ZERO, "Retry restores the upper lever's right-leaning frame")
	check(not barrel.get_node("BodyCollision").disabled and not barrel.get_node("Debris").visible and barrel.get_node("Animation").visible,"Retry restores intact barrel collision and visuals")
	barrel.position = Vector2(752,-70)
	barrel.release()
	await frames(65)
	var rubble: Sprite2D = barrel.get_node("Debris")
	check(barrel.broken and barrel.get_node("BodyCollision").disabled and not level.guards.any(func(g):return g.resting),"A barrel breaks on the castle floor without hitting a guard")
	check(rubble.visible and is_equal_approx(rubble.modulate.a,1.0) and level.particles.is_empty(),"Barrel rubble remains after the impact particles expire")
	barrel.reset_box()
	var wall := StaticBody2D.new()
	var wall_shape := CollisionShape2D.new()
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(16,200)
	wall_shape.shape = wall_rect
	wall.add_child(wall_shape)
	wall.position = Vector2(1040,-400)
	level.add_child(wall)
	barrel.position = Vector2(1000,-425)
	await frames(2)
	barrel.release()
	barrel.velocity.x = 300
	await frames(15)
	check(barrel.broken and barrel.get_node("BodyCollision").disabled,"A sideways impact against a wall breaks the barrel")
	var lever: Sprite2D = level.levers[0]
	var lever_aura: Sprite2D = lever.get_node("LeverGlow")
	var barrel_aura: Sprite2D = level.boxes[0].get_node("BarrelGlow")
	check(is_equal_approx(lever.scale.x,0.55) and lever.texture.atlas.resource_path.ends_with("desert_lever_pull.png"),"All castle levers use the shoulder-height iron artwork")
	level.elapsed = 0.0
	await frames(2)
	var dim_aura := lever_aura.modulate.a
	check(is_equal_approx(dim_aura,barrel_aura.modulate.a),"Paired auras dim together")
	player.set_physics_process(false)
	player.set_hidden(true)
	player.position = Vector2(470,-386)
	await frames(70)
	check(lever_aura.modulate.a>dim_aura+0.5 and is_equal_approx(lever_aura.modulate.a,barrel_aura.modulate.a),"Paired auras brighten together")
	var lower_floor := level.get_viewport().get_canvas_transform()*Vector2(550,-210)
	check(level.lookout_blend==1.0 and level.get_viewport_rect().has_point(lower_floor),"The marked middle platform reveals the floor below")
	player.position = Vector2(470,-563)
	await frames(65)
	check(level.lookout_blend==0.0,"The camera restores normal framing off the lookout platform")
	print("CASTLE CHECKS: "+str(failures)+" failure(s)")
	quit(1 if failures else 0)
