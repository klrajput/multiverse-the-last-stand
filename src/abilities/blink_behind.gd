class_name BlinkBehindAbility
extends Ability
## Phantom special: teleport behind the nearest target and strike it with i-frames.

var _trail: LightningFx


func _execute() -> void:
	if owner_hero == null:
		return
	var origin: Vector3 = owner_hero.global_position
	var targets: Array[Node] = _query_targets(origin + Vector3(0.0, 1.0, 0.0), float(config["range"]))
	if targets.is_empty():
		return
	targets.sort_custom(func(a: Node, b: Node) -> bool:
		return origin.distance_squared_to((a as Node3D).global_position) < origin.distance_squared_to((b as Node3D).global_position)
	)
	var target: Node3D = targets[0] as Node3D
	var target_position: Vector3 = target.global_position
	var approach: Vector3 = target_position - origin
	approach.y = 0.0
	if approach.length() < 0.001:
		approach = owner_hero.get_aim_direction()
	approach = approach.normalized()
	var limit: float = float(config.get("arena_limit", 18.5))
	var behind: Vector3 = target_position + approach * float(config["behind_offset"])
	behind.x = clampf(behind.x, -limit, limit)
	behind.z = clampf(behind.z, -limit, limit)
	behind.y = owner_hero.global_position.y
	owner_hero.global_position = behind
	owner_hero.face_direction(target_position - behind)
	owner_hero.start_invulnerability(float(config.get("invulnerable", 0.3)))
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	CombatSystem.apply_damage(target, float(config["damage"]), owner_hero, {
		"knockback": float(config["knockback"]),
		"knockback_up": float(config["knockback_up"]),
		"stun": float(config["stun"]),
		"hitstop": float(config["hitstop"]),
		"attack": "special",
	})
	var parent: Node = owner_hero.get_parent()
	if parent != null:
		_trail = LightningFx.new()
		_trail.name = "BlinkTrail"
		_trail.top_level = true
		parent.add_child(_trail)
		_trail.setup(origin + Vector3(0.0, 1.2, 0.0), owner_hero.global_position + Vector3(0.0, 1.2, 0.0), Color.from_string(String(config.get("color", "#FF2E88")), Color.MAGENTA), 0.16)
