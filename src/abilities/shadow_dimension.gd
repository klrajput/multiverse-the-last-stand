class_name ShadowDimensionAbility
extends Ability
## Phantom ultimate: telegraphs a shadow circle, then slips into another dimension
## for 2.4 s: invulnerable, faster, and damaging enemies around the hero.

var _warning_left: float = 0.0
var _dimension_left: float = 0.0
var _tick_left: float = 0.0
var _warning_shape: WarningShape
var _aura_shape: WarningShape


func can_activate() -> bool:
	return owner_hero != null and owner_hero.is_ultimate_charged()


func is_warning_active() -> bool:
	return _warning_left > 0.0


func is_dimension_active() -> bool:
	return _dimension_left > 0.0


func _reset() -> void:
	_warning_left = 0.0
	_dimension_left = 0.0
	_tick_left = 0.0
	_clear_shapes()


func _execute() -> void:
	if owner_hero == null:
		return
	owner_hero.spend_ultimate_charge()
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	_warning_left = float(config["warning_duration"])
	_dimension_left = 0.0
	_tick_left = 0.0
	_clear_shapes()
	_warning_shape = WarningShape.new()
	_warning_shape.name = "ShadowWarning"
	_warning_shape.top_level = true
	add_child(_warning_shape)
	_warning_shape.global_position = Vector3(owner_hero.global_position.x, 0.0, owner_hero.global_position.z)
	_warning_shape.show_circle(float(config["radius"]), _warning_left, Color.from_string(String(config["warning_color"]), Color.MAGENTA))
	_aura_shape = WarningShape.new()
	_aura_shape.name = "ShadowAura"
	add_child(_aura_shape)
	_aura_shape.position = Vector3(0.0, 0.05, 0.0)


func _update_state(delta: float) -> void:
	if _warning_left > 0.0:
		_warning_left -= delta
		if _warning_left <= 0.0:
			_warning_left = 0.0
			if _warning_shape != null:
				_warning_shape.queue_free()
				_warning_shape = null
			_dimension_left = float(config["duration"])
			_tick_left = 0.0
			if _aura_shape != null:
				_aura_shape.show_circle(float(config["radius"]), _dimension_left, Color.from_string(String(config["dimension_color"]), Color.MAGENTA))
			if bool(config.get("invulnerable", true)):
				owner_hero.start_invulnerability(_dimension_left)
			owner_hero.start_speed_boost(float(config["speed_multiplier"]), _dimension_left)
	if _dimension_left > 0.0:
		_dimension_left = maxf(0.0, _dimension_left - delta)
		_tick_left -= delta
		var ticks_this_frame: int = 0
		while _tick_left <= 0.0 and ticks_this_frame < 4:
			_tick_left += float(config["tick_interval"])
			_tick_damage()
			ticks_this_frame += 1
		if _dimension_left <= 0.0 and _aura_shape != null:
			_aura_shape.queue_free()
			_aura_shape = null


func _tick_damage() -> void:
	var center: Vector3 = owner_hero.global_position + Vector3(0.0, 1.0, 0.0)
	_deal_area_damage(center, float(config["radius"]), float(config["damage"]), float(config["knockback"]), float(config["knockback_up"]), float(config["stun"]), float(config["hitstop"]), "ultimate")


func _clear_shapes() -> void:
	if _warning_shape != null:
		_warning_shape.queue_free()
		_warning_shape = null
	if _aura_shape != null:
		_aura_shape.queue_free()
		_aura_shape = null
