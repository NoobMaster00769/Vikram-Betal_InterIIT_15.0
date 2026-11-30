extends Area2D

@export_group("Target AnimatableBody2D")
## Assign the AnimatableBody2D (door, bridge, platform, etc.) that this lever controls.
@export var target_body: AnimatableBody2D
## Name of the function/method to call on the target AnimatableBody2D when pulled.
@export var target_method: StringName = &"toggle"
## Optional arguments to pass into target_method (leave empty if none needed).
@export var method_args: Array = []

@export_group("Lever Visuals & Behavior")
## Input action mapped to E in Project Settings -> Input Map.
@export var interact_action: StringName = &"interact"
## If true, the lever toggles back and forth on each E press; if false, it only triggers once ever.
@export var can_toggle: bool = true
## Animation name on the Lever AnimatedSprite2D when pulled ON (plays once).
@export var anim_on: StringName = &"turn_on"
## Animation name on the Lever AnimatedSprite2D when returned OFF (plays once).
@export var anim_off: StringName = &"turn_off"
## Flip horizontally when toggled if using a single-direction animation.
@export var flip_on_toggle: bool = false
## Only detect bodies in this group (leave blank to allow any body entering Area2D).
@export var player_group: StringName = &"player"

@onready var lever_sprite: AnimatedSprite2D = $AnimatedSprite2D

var is_activated: bool = false
var _player_in_range: bool = false
var _used_once: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_set_non_looping_animations()


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range:
		return

	var pressed_e := false
	if InputMap.has_action(interact_action) and event.is_action_pressed(interact_action):
		pressed_e = true
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		pressed_e = true

	if pressed_e:
		lever()


## Turns the lever, plays the animation once, and triggers the target AnimatableBody2D.
func lever() -> void:
	if not can_toggle and _used_once:
		return

	# Prevent pressing E again while the lever animation is still running
	if lever_sprite and lever_sprite.is_playing():
		return

	is_activated = not is_activated if can_toggle else true
	_used_once = true

	_play_lever_once(is_activated)
	_trigger_target_body()


func _set_non_looping_animations() -> void:
	if not lever_sprite or not lever_sprite.sprite_frames:
		return

	for anim_name in [anim_on, anim_off]:
		if not anim_name.is_empty() and lever_sprite.sprite_frames.has_animation(anim_name):
			lever_sprite.sprite_frames.set_animation_loop(anim_name, false)


func _play_lever_once(active: bool) -> void:
	if not lever_sprite:
		return

	if flip_on_toggle:
		lever_sprite.flip_h = active

	var desired_anim := anim_on if active else anim_off
	if lever_sprite.sprite_frames and lever_sprite.sprite_frames.has_animation(desired_anim):
		lever_sprite.sprite_frames.set_animation_loop(desired_anim, false)
		lever_sprite.stop()
		lever_sprite.play(desired_anim)


func _trigger_target_body() -> void:
	if target_body == null:
		push_warning("Lever: No target_body (AnimatableBody2D) assigned in the Inspector.")
		return

	if target_method.is_empty():
		push_warning("Lever: target_method is empty.")
		return

	if target_body.has_method(target_method):
		target_body.callv(target_method, method_args)
	else:
		push_warning("Lever: '%s' does not have method '%s'." % [target_body.name, target_method])


func _on_body_entered(body: Node2D) -> void:
	if not player_group.is_empty() and not body.is_in_group(player_group):
		return
	_player_in_range = true


func _on_body_exited(body: Node2D) -> void:
	if not player_group.is_empty() and not body.is_in_group(player_group):
		return
	_player_in_range = false
