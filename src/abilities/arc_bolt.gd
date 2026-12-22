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
	var projectile: Projectile = _acquire_projectile()
	var start: Vector3 = owner_hero.global_position + Vector3(0.0, float(config["spawn_height"]), 0.0) + direction * float(config["spawn_forward"])
	projectile.launch(owner_hero, start, direction, config)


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
