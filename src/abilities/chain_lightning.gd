class_name ChainLightningAbility
extends Ability
## Volt special (Q, 8 s): hits the nearest target, then chains to nearby targets
## and stuns them. No target = no cooldown spent.

const SHAPE_HITS: int = 16


func _execute() -> void:
	if owner_hero == null:
		return
	var targets: Array[Node] = _find_targets()
	if targets.is_empty():
		return
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	var first := targets[0] as Node3D
	if first != null:
		owner_hero.face_direction(_flat_direction(owner_hero.global_position, first.global_position))
	var from: Vector3 = owner_hero.global_position + Vector3(0.0, 1.2, 0.0)
	var damage: float = float(config["damage"]) * owner_hero.get_fusion_effect("storm_herald", "damage_multiplier", 1.0)
	for target in targets:
		var target_node := target as Node3D
		if target_node == null:
			continue
		var target_position: Vector3 = target_node.global_position + Vector3(0.0, 1.2, 0.0)
		CombatSystem.apply_damage(target, damage, owner_hero, {
			"knockback": float(config["knockback"]),
			"knockback_up": float(config.get("knockback_up", 0.0)),
			"stun": float(config["stun"]),
			"hitstop": float(config["hitstop"]),
			"attack": "special",
		})
		_spawn_lightning(from, target_position)
		from = target_position


func _find_targets() -> Array[Node]:
	var ordered: Array[Node] = []
	if owner_hero == null:
		return ordered
	var space := owner_hero.get_world_3d().direct_space_state
	if space == null:
		return ordered
	var shape := SphereShape3D.new()
	shape.radius = float(config["range"])
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, owner_hero.global_position + Vector3(0.0, 1.0, 0.0))
	query.collision_mask = CollisionLayers.HURTBOX
	query.exclude = [owner_hero.get_rid()]
	var hits: Array = space.intersect_shape(query, SHAPE_HITS)
	var candidates: Array[Node] = []
	for hit: Dictionary in hits:
		var collider: Variant = hit["collider"]
		if not (collider is Node):
			continue
		var node := collider as Node
		if node.has_method("is_dead") and node.is_dead():
			continue
		if node.has_method("get_health") and node is Node3D and not (node in candidates):
			candidates.append(node)
	if candidates.is_empty():
		return ordered
	candidates.sort_custom(func(a: Node, b: Node) -> bool:
		return owner_hero.global_position.distance_squared_to((a as Node3D).global_position) < owner_hero.global_position.distance_squared_to((b as Node3D).global_position)
	)
	ordered.append(candidates[0])
	var remaining: Array[Node] = []
	for i in range(1, candidates.size()):
		remaining.append(candidates[i])
	var max_targets: int = int(config["chain_targets"]) + int(owner_hero.get_upgrade_stat("chain_bonus")) + int(owner_hero.get_fusion_effect("storm_herald", "chain_targets_add", 0.0))
	var chain_range: float = float(config["chain_range"])
	while ordered.size() < max_targets and not remaining.is_empty():
		var last: Vector3 = (ordered[ordered.size() - 1] as Node3D).global_position
		var best_index: int = -1
		var best_distance: float = INF
		for i in range(remaining.size()):
			var distance: float = last.distance_to((remaining[i] as Node3D).global_position)
			if distance <= chain_range and distance < best_distance:
				best_distance = distance
				best_index = i
		if best_index == -1:
			break
		ordered.append(remaining[best_index])
		remaining.remove_at(best_index)
	return ordered


func _spawn_lightning(from: Vector3, to: Vector3) -> void:
	var fx := LightningFx.new()
	fx.name = "ChainBolt"
	fx.top_level = true
	add_child(fx)
	var color: Color = Color.from_string(String(config.get("color", "#19F0D8")), Color.CYAN)
	fx.setup(from, to, color, 0.18)


func _flat_direction(from: Vector3, to: Vector3) -> Vector3:
	var delta: Vector3 = to - from
	delta.y = 0.0
	if delta.length() < 0.001:
		return owner_hero.get_aim_direction()
	return delta.normalized()
