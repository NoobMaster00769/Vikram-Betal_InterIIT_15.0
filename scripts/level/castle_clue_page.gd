extends Node2D

const TEXTURE = preload("res://assets/castle/clue_page.svg")
var paper := Sprite2D.new()
var clock := 0.0

func _ready() -> void:
	paper.texture = TEXTURE
	paper.scale = Vector2.ONE*0.3
	add_child(paper)

func _process(delta: float) -> void:
	if visible:
		clock += delta
		paper.position.y = sin(clock*2.5)*1.3
