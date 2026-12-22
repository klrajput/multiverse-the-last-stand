class_name TitanComboAbility
extends Ability
## Titan basic: three-hit melee combo. Hits 1-2 are light, hit 3 is a heavy finisher.

var _combo_index: int = 0
var _combo_left: float = 0.0


func get_combo_index() -> int:
	return _combo_index


func _reset() -> void:
	_combo_index = 0
	_combo_left = 0.0


func _update_state(delta: float) -> void:
	if _combo_left > 0.0:
		_combo_left = maxf(0.0, _combo_left - delta)
		if _combo_left <= 0.0:
			_combo_index = 0


func _execute() -> void:
	if owner_hero == null:
		return
	var direction: Vector3 = owner_hero.get_aim_direction()
	owner_hero.face_direction(direction)
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	var finisher: bool = _combo_index >= int(config["combo_hits"]) - 1
	var damage: float = float(config["finisher_damage"]) if finisher else float(config["damage"])
	var knockback: float = float(config["finisher_knockback"]) if finisher else float(config["knockback"])
	var knockback_up: float = float(config["finisher_knockback_up"]) if finisher else float(config["knockback_up"])
	var stun: float = float(config["finisher_stun"]) if finisher else float(config["stun"])
	var hitstop: float = float(config["finisher_hitstop"]) if finisher else float(config["hitstop"])
	var center: Vector3 = owner_hero.global_position + direction * float(config["reach"]) + Vector3(0.0, float(config["height_offset"]), 0.0)
	_deal_area_damage(center, float(config["radius"]), damage, knockback, knockback_up, stun, hitstop, "basic")
	if finisher:
		_combo_index = 0
		_combo_left = 0.0
	else:
		_combo_index += 1
		_combo_left = float(config["combo_reset_time"])
