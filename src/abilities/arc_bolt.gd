class_name ArcBoltAbility
extends Ability
## Volt basic attack: fires a pooled arc bolt projectile along the aim direction.

const POOL_SIZE_LIMIT: int = 8

var _projectiles: Array[Projectile] = []


func _execute() -> void:
	if owner_hero == null:
		return
	var direction: Vector3 = owner_hero.get_aim_direction()
	owner_hero.face_direction(direction)
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	var extra: int = int(owner_hero.get_upgrade_stat("extra_projectiles"))
	var total: int = 1 + maxi(extra, 0)
	var spread: float = deg_to_rad(float(config.get("extra_spread_degrees", 10.0)))
	for i in total:
		var offset_angle: float = (float(i) - float(total - 1) * 0.5) * spread
		var bolt_direction: Vector3 = direction.rotated(Vector3.UP, offset_angle)
		var projectile: Projectile = _acquire_projectile()
		var start: Vector3 = owner_hero.global_position + Vector3(0.0, float(config["spawn_height"]), 0.0) + direction * float(config["spawn_forward"])
		projectile.launch(owner_hero, start, bolt_direction, config)


func active_projectile_count() -> int:
	var count: int = 0
	for projectile in _projectiles:
		if projectile.active:
			count += 1
	return count


func _reset() -> void:
	for projectile in _projectiles:
		projectile.deactivate()


func _acquire_projectile() -> Projectile:
	for projectile in _projectiles:
		if not projectile.active:
			return projectile
	var created := Projectile.new()
	created.name = "ArcBolt%d" % _projectiles.size()
	created.top_level = true
	add_child(created)
	_projectiles.append(created)
	if _projectiles.size() > POOL_SIZE_LIMIT:
		_projectiles.resize(POOL_SIZE_LIMIT)
	return created
