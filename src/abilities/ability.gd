class_name Ability
extends Node
## Shared base for all hero abilities (Volt in T03, all heroes in T07).
## Subclasses implement _execute() and, when needed, _update_state(delta).
## Cooldowns and the 150 ms input buffer live here; tuning comes from heroes.json.

var owner_hero: Hero
var config: Dictionary = {}
var slot: String = ""
const AREA_HITS_LIMIT: int = 32

var cooldown: Cooldown = Cooldown.new()
var buffer_left: float = 0.0


func setup(hero: Hero, ability_config: Dictionary, ability_slot: String) -> void:
	owner_hero = hero
	config = ability_config
	slot = ability_slot


func request_activation(buffer_time: float) -> void:
	buffer_left = maxf(buffer_left, buffer_time)


func update(delta: float) -> void:
	cooldown.tick(delta)
	_update_state(delta)
	if buffer_left > 0.0:
		if is_ready():
			buffer_left = 0.0
			_execute()
		else:
			buffer_left = maxf(0.0, buffer_left - delta)


func is_ready() -> bool:
	return can_activate() and cooldown.is_ready()


func can_activate() -> bool:
	return true


func start_cooldown() -> void:
	var multiplier: float = 1.0
	if owner_hero != null:
		multiplier = owner_hero.get_upgrade_stat("cooldown_multiplier")
	cooldown.start(maxf(float(config["cooldown"]) * multiplier, 0.05))


func reset() -> void:
	cooldown.remaining = 0.0
	cooldown.duration = 0.0
	buffer_left = 0.0
	_reset()


func _reset() -> void:
	pass


func _execute() -> void:
	pass


func _query_targets(center: Vector3, radius: float) -> Array[Node]:
	var targets: Array[Node] = []
	if owner_hero == null:
		return targets
	var space := owner_hero.get_world_3d().direct_space_state
	if space == null:
		return targets
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.collision_mask = CollisionLayers.HURTBOX
	query.exclude = [owner_hero.get_rid()]
	var hits: Array = space.intersect_shape(query, AREA_HITS_LIMIT)
	for hit: Dictionary in hits:
		var collider: Variant = hit["collider"]
		if not (collider is Node):
			continue
		var node := collider as Node
		if node.has_method("is_dead") and node.is_dead():
			continue
		if node is Hero:
			# Survival heroes are never hurt by abilities; in the Arena every fighter is.
			var both_fighters: bool = owner_hero.is_in_group("arena_fighters") and (node as Hero).is_in_group("arena_fighters")
			if not both_fighters:
				continue
		if node.has_method("get_health") and not (node in targets):
			targets.append(node)
	return targets


func _deal_area_damage(center: Vector3, radius: float, damage: float, knockback: float, knockback_up: float, stun: float, hitstop: float, attack_name: String) -> int:
	var targets: Array[Node] = _query_targets(center, radius)
	for target in targets:
		CombatSystem.apply_damage(target, damage, owner_hero, {
			"knockback": knockback,
			"knockback_up": knockback_up,
			"stun": stun,
			"hitstop": hitstop,
			"attack": attack_name,
		})
	return targets.size()


func _update_state(_delta: float) -> void:
	pass
