extends "res://scripts/finale/bow_trap_renderer.gd"
const EndingBuilder = preload("res://scripts/finale/ending_layer_builder.gd")
var start_data: Dictionary = {}
var credit_roll: Control
var credit_data: Dictionary = {}

func _init() -> void:
	builder = EndingBuilder.new()
	sequence_path = "res://data/boss_defeat.json"

func configure_start_data(data: Dictionary) -> void:
	start_data = data.duplicate(true)

func load_scene(index: int) -> void:
	if credit_roll != null:
		credit_roll.free()
		credit_roll = null
	super.load_scene(index)
	credit_data = scene_data.get("credits",{})
	if not credit_data.is_empty(): build_credits()

func build_credits() -> void:
	credit_roll = Control.new()
	credit_roll.name = "CreditRoll"
	credit_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credit_roll.position.y = float(credit_data.get("start_y", 1100))
	hud.add_child(credit_roll)
	var y: float = 0
	for block: Dictionary in credit_data.get("blocks",[]):
		var label: Label = Label.new()
		label.text = str(block.get("text",""))
		label.position = Vector2(250,y)
		label.size = Vector2(1420,float(block.get("height",170)))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",int(block.get("font_size",42)))
		label.add_theme_color_override("font_color",Color("fff1d6"))
		label.add_theme_color_override("font_outline_color",Color("121019"))
		label.add_theme_constant_override("outline_size",3)
		label.add_theme_color_override("font_shadow_color",Color.BLACK)
		label.add_theme_constant_override("shadow_offset_x",3)
		label.add_theme_constant_override("shadow_offset_y",5)
		label.add_theme_font_override("font",subtitle.get_theme_font("normal_font"))
		credit_roll.add_child(label)
		y += float(block.get("height",170))+float(block.get("gap",65))
	# Re-add the transition rects above the scrolling text for the final fade.
	hud.move_child(flash_rect,-1)
	hud.move_child(black,-1)

func update_visuals(delta: float) -> void:
	super.update_visuals(delta)
	if credit_roll != null:
		credit_roll.position.y = float(credit_data.get("start_y",1100))-maxf(0,elapsed-float(credit_data.get("t",0)))*float(credit_data.get("speed",70))
	var shake_ramp: Dictionary = scene_data.get("shake_ramp",{})
	if not shake_ramp.is_empty():
		var gain: float = smoothstep(float(shake_ramp.get("t",1.5)),float(shake_ramp.get("peak",6)),elapsed)
		if elapsed >= float(shake_ramp.get("stop",8.2)): gain = 0
		world.position += Vector2(shake_noise.get_noise_1d(elapsed*45),shake_noise.get_noise_1d(elapsed*45+90))*gain*float(shake_ramp.get("strength",22))

func finish() -> void:
	# Parent emits required cues, then uses the existing fade_black finish path.
	super.finish()
