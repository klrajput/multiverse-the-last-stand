class_name CombatSystem
extends RefCounted
## Single entry point for all damage. Handles health, knockback, stun and hit events.

const COMBAT_DATA_PATH: String = "res://data/combat.json"
const FEEL_DATA_PATH: String = "res://data/feel.json"

## T13: clients run predicted movement/abilities locally; when this is false
## CombatSystem only updates nothing (the LAN host owns all damage and health).
static var local_authority: bool = true
static var _combat_data: Dictionary = {}
static var _feel_data: Dictionary = {}


static func apply_damage(target: Node, amount: float, source: Node = null, info: Dictionary = {}) -> float:
	if not local_authority:
		return 0.0
	if target == null or amount <= 0.0:
		return 0.0
	if not target.has_method("get_health"):
		push_error("CombatSystem.apply_damage: target has no get_health(): %s" % str(target))
		return 0.0
	var health: Health = target.get_health()
	if health == null or health.is_dead:
		return 0.0
	if target.has_method("is_invulnerable") and target.is_invulnerable():
		return 0.0

	var combat: Dictionary = _get_combat_data()
	var feel: Dictionary = _get_feel_data()
	var damage_scale: float = float(info.get("damage_scale", 1.0))
	var is_crit: bool = false
	if source != null and is_instance_valid(source) and source.has_method("roll_outgoing_hit"):
		var roll: Dictionary = source.roll_outgoing_hit(amount, info)
		damage_scale *= float(roll.get("damage_scale", 1.0))
		is_crit = bool(roll.get("crit", false))
	if target.has_method("get_incoming_damage_scale"):
		damage_scale *= float(target.get_incoming_damage_scale(source, info))
	var final_amount: float = amount * damage_scale
	if target.has_method("absorb_damage"):
		final_amount = float(target.absorb_damage(final_amount, source, info))
	var dealt: float = health.apply_damage(final_amount)
	if dealt <= 0.0:
		return 0.0

	var knockback: float = float(info.get("knockback", float(combat.get("default_knockback", 0.0))))
	if knockback > 0.0 and source != null and is_instance_valid(source) and source.has_method("get_knockback_multiplier"):
		knockback *= float(source.get_knockback_multiplier())
	if knockback > 0.0 and target.has_method("apply_knockback"):
		var direction: Vector3 = _knockback_direction(target, source)
		var impulse: Vector3 = direction * knockback
		impulse.y = float(info.get("knockback_up", float(combat.get("default_knockback_up", 0.0))))
		target.apply_knockback(impulse)

	var stun: float = float(info.get("stun", float(combat.get("default_stun", 0.0))))
	if stun > 0.0 and target.has_method("apply_stun"):
		target.apply_stun(stun)

	var event_info: Dictionary = info.duplicate()
	event_info["source"] = source
	if not event_info.has("hitstop"):
		var heavy_threshold: float = float(combat.get("heavy_damage_threshold", 20.0))
		event_info["hitstop"] = float(feel.get("hitstop_heavy", 0.06)) if dealt >= heavy_threshold else float(feel.get("hitstop_light", 0.04))
	event_info["is_kill"] = health.is_dead
	event_info["crit"] = is_crit
	if target is Node3D:
		event_info["position"] = (target as Node3D).global_position

	EventBus.instance.damage_dealt.emit(target, dealt, event_info)
	return dealt


static func _knockback_direction(target: Node, source: Node) -> Vector3:
	if source is Node3D and target is Node3D:
		var delta: Vector3 = (target as Node3D).global_position - (source as Node3D).global_position
		delta.y = 0.0
		if delta.length() > 0.001:
			return delta.normalized()
		var forward: Vector3 = -(source as Node3D).global_transform.basis.z
		forward.y = 0.0
		if forward.length() > 0.001:
			return forward.normalized()
	return Vector3.ZERO


static func _get_combat_data() -> Dictionary:
	if _combat_data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(COMBAT_DATA_PATH))
		if parsed is Dictionary:
			_combat_data = parsed
		else:
			push_error("combat_system: failed to parse " + COMBAT_DATA_PATH)
	return _combat_data


static func _get_feel_data() -> Dictionary:
	if _feel_data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FEEL_DATA_PATH))
		if parsed is Dictionary:
			_feel_data = parsed
		else:
			push_error("combat_system: failed to parse " + FEEL_DATA_PATH)
	return _feel_data
