class_name UnstoppableChargeAbility
extends Ability
## Titan ultimate: a telegraphed lane, then an invulnerable charge that flattens
## everything in its path.

var _warning_left: float = 0.0
var _charging: bool = false
var _charge_left: float = 0.0
var _direction: Vector3 = Vector3.FORWARD
var _hit_targets: Array[Node] = []
var _warning_shape: WarningShape


func can_activate() -> bool:
	return owner_hero != null and owner_hero.is_ultimate_charged()


func is_warning_active() -> bool:
	return _warning_left > 0.0


func is_charging() -> bool:
	return _charging


func _reset() -> void:
	_warning_left = 0.0
	_charging = false
	_charge_left = 0.0
	_hit_targets.clear()
	if _warning_shape != null:
		_warning_shape.queue_free()
		_warning_shape = null
	if owner_hero != null:
		owner_hero.cancel_ability_dash()


func _execute() -> void:
	if owner_hero == null:
		return
	owner_hero.spend_ultimate_charge()
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	_direction = owner_hero.get_aim_direction()
	owner_hero.face_direction(_direction)
	_warning_left = float(config["warning_duration"])
	_charging = false
	_charge_left = 0.0
	_hit_targets.clear()
	if _warning_shape != null and is_instance_valid(_warning_shape):
		_warning_shape.queue_free()
	_warning_shape = WarningShape.new()
	_warning_shape.name = "ChargeWarning"
	_warning_shape.top_level = true
	add_child(_warning_shape)
	_warning_shape.global_position = Vector3(owner_hero.global_position.x, 0.0, owner_hero.global_position.z)
	_warning_shape.rotation.y = atan2(-_direction.x, -_direction.z)
	_warning_shape.show_rect(float(config["charge_distance"]), float(config["charge_width"]), _warning_left, Color.from_string(String(config["warning_color"]), Color.ORANGE))


func _update_state(delta: float) -> void:
	if _warning_left > 0.0:
		_warning_left -= delta
		if _warning_left <= 0.0:
			_warning_left = 0.0
			if _warning_shape != null:
				_warning_shape.queue_free()
				_warning_shape = null
			_begin_charge()
	if not _charging:
		return
	_charge_left = maxf(0.0, _charge_left - delta)
	_damage_overlaps()
	if _charge_left <= 0.0:
		_charging = false
		_hit_targets.clear()


func _begin_charge() -> void:
	_charging = true
	_charge_left = float(config["charge_duration"])
	var speed: float = float(config["charge_distance"]) / maxf(float(config["charge_duration"]), 0.01)
	owner_hero.start_ability_dash(_direction, speed, _charge_left, bool(config.get("invulnerable", true)))


func _damage_overlaps() -> void:
	var center: Vector3 = owner_hero.global_position + Vector3(0.0, 1.0, 0.0)
	var targets: Array[Node] = _query_targets(center, float(config["charge_width"]) * 0.75)
	for target in targets:
		if target in _hit_targets:
			continue
		_hit_targets.append(target)
		CombatSystem.apply_damage(target, float(config["damage"]), owner_hero, {
			"knockback": float(config["knockback"]),
			"knockback_up": float(config["knockback_up"]),
			"stun": float(config["stun"]),
			"hitstop": float(config["hitstop"]),
			"attack": "ultimate",
		})
