extends Node2D
## Prebuilt paper shards and a rolling pot; no texture assets or per-frame spawning.
var shards: Array[Dictionary] = []
var pot: Node2D
var break_at: float = 0.0
var shard_duration: float = 1.5
var shard_anchor: Vector2 = Vector2.ZERO
var gravity: Vector2 = Vector2(0, 550)
var pot_data: Dictionary = {}
var pot_anchor: Vector2 = Vector2.ZERO

func configure(config: Dictionary) -> void:
	name = "DesertProps"
	var broken: Dictionary = config.get("pot_break", {})
	if not broken.is_empty():
		break_at = float(broken.get("t", .8))
		shard_duration = float(broken.get("duration", 1.5))
		var anchor: Array = broken.get("anchor", [.58, .85])
		shard_anchor = Vector2(float(anchor[0]) * 1920 - 960, float(anchor[1]) * 1080 - 540)
		for index: int in range(mini(60, int(broken.get("amount", 18)))):
			var shard: Polygon2D = Polygon2D.new()
			shard.polygon = PackedVector2Array([Vector2(-5,-3),Vector2(7,-1),Vector2(-1,6)])
			shard.color = Color.BLACK
			shard.z_index = 75
			add_child(shard)
			var vx: float = sin(index * 23.7) * 210
			var vy: float = -120.0 - fposmod(index * 83.4, 200)
			shards.append({"node":shard,"velocity":Vector2(vx,vy),"spin":sin(index * 7.9) * 9})
	pot_data = config.get("rolling_pot", {})
	if not pot_data.is_empty():
		pot = Node2D.new()
		pot.name = "LoneRollingPot"
		pot.z_index = 38
		add_child(pot)
		var anchor: Array = pot_data.get("anchor", [.59,.85])
		pot_anchor = Vector2(float(anchor[0]) * 1920 - 960, float(anchor[1]) * 1080 - 540)
		var silhouette: Polygon2D = Polygon2D.new()
		silhouette.polygon = PackedVector2Array([Vector2(-13,-19),Vector2(13,-19),Vector2(9,-11),Vector2(21,1),Vector2(19,15),Vector2(9,21),Vector2(-9,21),Vector2(-19,15),Vector2(-21,1),Vector2(-9,-11)])
		silhouette.color = Color.BLACK
		pot.add_child(silhouette)
	update_time(0)

func update_time(time: float) -> void:
	var age: float = time - break_at
	for record: Dictionary in shards:
		var shard: Polygon2D = record.node
		shard.visible = age >= 0 and age <= shard_duration
		if shard.visible:
			shard.position = shard_anchor + Vector2(record.velocity) * age + gravity * age * age * .5
			shard.rotation = float(record.spin) * age
			shard.modulate.a = 1.0 - clampf((age - shard_duration * .65) / (shard_duration * .35), 0, 1)
	if pot != null:
		var elapsed: float = maxf(0, time - float(pot_data.get("t", 3.6)))
		pot.visible = time >= float(pot_data.get("t", 3.6))
		pot.position = pot_anchor + Vector2(elapsed * float(pot_data.get("speed", 65)), -absf(sin(elapsed * 7)) * 6.0 * exp(-elapsed))
		pot.rotation = elapsed * float(pot_data.get("spin", 4.2))
