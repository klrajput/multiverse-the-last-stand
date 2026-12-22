class_name TwinBladesAbility
extends Ability
## Phantom basic: two quick blade strikes in front of the hero.


func _execute() -> void:
	if owner_hero == null:
		return
	var direction: Vector3 = owner_hero.get_aim_direction()
	owner_hero.face_direction(direction)
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	var hits: int = maxi(int(config["hits"]), 1)
	var per_hit: float = float(config["damage"]) / float(hits)
	var center: Vector3 = owner_hero.global_position + direction * float(config["reach"]) + Vector3(0.0, float(config["height_offset"]), 0.0)
	for _i in hits:
		_deal_area_damage(
			center,
			float(config["radius"]),
			per_hit,
			float(config["knockback"]) / float(hits),
			float(config["knockback_up"]) / float(hits),
			float(config["stun"]),
			float(config["hitstop"]),
			"basic"
		)
