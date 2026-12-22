class_name StaticDashAbility
extends Ability
## Volt defensive (E, 12 s): fast invulnerable dash that zaps targets it passes.

const SHAPE_HITS: int = 16

var _dashing: bool = false
var _dash_time_left: float = 0.0
var _hit_targets: Array[Node] = []


func _execute() -> void:
	if owner_hero == null:
		return
	var direction: Vector3 = owner_hero.get_move_world_direction()
	if direction.is_zero_approx():
		direction = owner_hero.get_aim_direction()
	direction = direction.normalized()
	owner_hero.face_direction(direction)
	var duration: float = float(config["duration"])
	var speed: float = float(config["distance"]) / maxf(duration, 0.001)
	owner_hero.start_ability_dash(direction, speed, duration, bool(config.get("invulnerable", true)))
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	if owner_hero.get_upgrade_stat("shield_after_dash") > 0.0:
		var shield_amount: float = owner_hero.get_upgrade_stat("dash_shield") * owner_hero.get_fusion_effect("supernova_guard", "shield_multiplier", 1.0)
		owner_hero.add_shield(shield_amount, owner_hero.get_upgrade_stat("dash_shield_duration"))
	_dashing = true
	_dash_time_left = duration
	_hit_targets.clear()


func _reset() -> void:
	_dashing = false
	_dash_time_left = 0.0
	_hit_targets.clear()


func _update_state(delta: float) -> void:
	if not _dashing:
		return
	_dash_time_left = maxf(0.0, _dash_time_left - delta)
	_damage_overlaps()
	if _dash_time_left <= 0.0:
		_dashing = false
		_hit_targets.clear()


func _damage_overlaps() -> void:
	var space := owner_hero.get_world_3d().direct_space_state
	if space == null:
		return
	var shape := SphereShape3D.new()
	shape.radius = float(config["radius"]) * owner_hero.get_fusion_effect("supernova_guard", "radius_multiplier", 1.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, owner_hero.global_position + Vector3(0.0, 1.0, 0.0))
	query.collision_mask = CollisionLayers.HURTBOX
	query.exclude = [owner_hero.get_rid()]
	var hits: Array = space.intersect_shape(query, SHAPE_HITS)
	for hit: Dictionary in hits:
		var collider: Variant = hit["collider"]
		if not (collider is Node):
			continue
		var target := collider as Node
		if target in _hit_targets or not target.has_method("get_health"):
			continue
		if target.has_method("is_dead") and target.is_dead():
			continue
		_hit_targets.append(target)
		CombatSystem.apply_damage(target, float(config["damage"]) * owner_hero.get_fusion_effect("supernova_guard", "damage_multiplier", 1.0), owner_hero, {
			"knockback": float(config["knockback"]),
			"knockback_up": float(config.get("knockback_up", 0.0)),
			"stun": float(config["stun"]),
			"hitstop": float(config["hitstop"]),
			"attack": "defensive",
		})
