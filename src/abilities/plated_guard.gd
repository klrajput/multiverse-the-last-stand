class_name PlatedGuardAbility
extends Ability
## Titan defensive: a plated shield that absorbs damage and halves incoming hits.


func _execute() -> void:
	if owner_hero == null:
		return
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	owner_hero.start_guard(float(config["duration"]), float(config["damage_scale"]))
	owner_hero.add_shield(float(config["shield"]), float(config["duration"]))
